class_name CampaignKeeper
extends Node
## The host's hold on the campaign, and everybody's view of it. The host runs it and saves it, and shares
## what the staff has told the crew through the lobby's options. Friends read the same pages from there.

signal changed

var id := ""                    ## The save this campaign writes to. Empty when no campaign is running here
var debrief_waiting := false    ## The crew has just come home and has not read the debrief

var _engine: SimCampaign        ## The host's campaign
var _difficulty := "normal"
var _level_asked := ""          ## The save whose host has already been asked about the debug menu's level
var _news: Array = []           ## [{date, text}], what the last days in port brought
var _reported: Array = []       ## Areas that reports have come in about in those days
var _seen: Dictionary = {}


func _ready() -> void:
	UI.crew.options_changed.connect(_on_options)


## Whether the crew is on a campaign, on any machine.
func running() -> bool:
	return not view().is_empty()


## What the crew knows. The same on every machine.
func view() -> Dictionary:
	return _seen


func has_boat() -> bool:
	return _seen.get("boat") != null


## The class of the boat we have. Between a lost boat and the next there is none, and the last one stands in.
func boat_class() -> String:
	if has_boat(): return _seen.boat.class_id
	return _seen.log[-1].class_id if not _seen.log.is_empty() else "t_class"


func her_name() -> String:
	return boat_name(_seen.boat.name) if has_boat() else "No boat"


func news() -> Array:
	return UI.crew.options().get("campaign_news", [])


func debrief() -> Dictionary:
	return UI.crew.options().get("campaign_debrief", {})


# --- The host's part ----------------------------------------------------------------------------

func begin(options: Dictionary) -> void:
	_take_up(SimCampaign.create(options), Crypto.new().generate_random_bytes(6).hex_encode(), options.get("difficulty", "normal"))
	_gather({})
	save()


## Opens a saved campaign and gathers the crew. False when this version cannot read it.
func open(about: Dictionary) -> bool:
	var state: Variant = PatrolStore.read(about.id).get("campaign")
	var engine: SimCampaign = SimCampaign.from_save(state) if state is Dictionary else null
	if engine == null:
		return false
	_take_up(engine, about.id, about.get("options", {}).get("difficulty", "normal"))
	var options := {}
	if about.get("at_sea", false):
		UI.keeper.resuming = about.id
		options = about.options.duplicate()
		options.resume_log = about.get("log", [])
		options.resume_track = about.get("track", {})
		options.resume_title = "%s, %s" % [about.date_text, Units.clock(about.hour)]
	_gather(options)
	return true


func let_go() -> void:
	_engine = null
	id = ""
	debrief_waiting = false
	_seen = {}


func _take_up(engine: SimCampaign, save_id: String, difficulty: String) -> void:
	_engine = engine
	id = save_id
	_difficulty = difficulty
	_news = []
	_reported = []
	_engine.event_raised.connect(_on_event)


func _gather(more: Dictionary) -> void:
	_seen = _engine.snapshot()
	var options := {"solo": false, "boat_id": boat_class(), "scenario_id": _first_area(), "difficulty": _difficulty, "date": _seen.date, "campaign": _seen, "campaign_news": []}
	options.merge(more, true)
	UI.crew.host(options)
	UI.push(LobbyScreen.new())


## Where the chart lies open before anybody has chosen: the last area the crew went to, or the nearest that is open.
func _first_area() -> String:
	var here: Array = _seen.areas.filter(func(a: Dictionary) -> bool: return a.theatre == _seen.theatre and a.open)
	var last: Array = here.filter(func(a: Dictionary) -> bool: return not _seen.log.is_empty() and a.id == _seen.log[-1].area)
	if not last.is_empty(): return last[0].id
	here.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.passage_days < b.passage_days)
	return here[0].id if not here.is_empty() else _seen.areas[0].id


## Gives an order in port, tells the crew what came of it, and saves. Returns whether it was done.
func order(command: String, args := {}) -> bool:
	if _engine == null:
		return false
	_news = []
	_reported = []
	var answer: Dictionary = _engine.command(command, args)
	if not answer.ok:
		UI.notice(answer.reason, "caution")
		return false
	share()
	save()
	return true


## The debug menu's highest level. A campaign that has been played is changed only after the host has agreed.
func offer_highest_level() -> void:
	if _engine == null or not Settings.get_value("debug/highest_level") or _level_asked == id or _seen.get("debugged", false) or _seen.state != "in_port":
		return
	_level_asked = id
	if _seen.log.is_empty() and _seen.day == 0:
		_raise_level()
		return
	UI.confirm("Raise this campaign to the highest level?", "The debug menu is set to do this. It stays that way in this save.", "Raise it", "Leave it as it is", _raise_level)


func _raise_level() -> void:
	if order("debug_level", {"level": 1.0, "any_date": Settings.get_value("debug/any_date")}):
		UI.notice("This campaign is now at the highest level, set by the debug menu.")


func share(more := {}) -> void:
	var before := _seen
	_seen = _engine.snapshot()
	var lines := _news.duplicate()
	if not _reported.is_empty():
		var names := PackedStringArray(_reported.map(func(area: String) -> String: return in_words(area_name(_seen, area))))
		lines.append({"date": "", "text": "Reports have come in about %s." % SavesScreen.names_in_words(names)})
	var changes := {"campaign": _seen, "campaign_news": lines, "boat_id": boat_class(), "date": _seen.date}
	if not before.is_empty() and before.theatre != _seen.theatre:
		changes.scenario_id = _first_area()
	changes.merge(more, true)
	UI.crew.set_options(changes)
	changed.emit()
	_show_a_move(before)


## Leaves port for the area on the chart. Returns what the patrol starts with, or empty if she cannot sail.
func sail() -> Dictionary:
	var area: String = UI.crew.options().get("scenario_id", "")
	# Already at sea when a patrol could not be loaded and the crew is trying again
	if _seen.get("state") != "at_sea" and not _order_quietly("sail", {"area": area}):
		return {}
	var set_out: Dictionary = _engine.patrol_options()
	var out := {"scenario_id": _seen.patrol.area, "boat_id": boat_class(), "date": set_out.get("date", _seen.patrol.arrives), "difficulty": _difficulty, "campaign_options": set_out}
	if set_out.has("seed"): out.seed = set_out.seed
	return out


## Sailing is not saved until the patrol itself is, so that the save never says "at sea" without a patrol to go back to.
func _order_quietly(command: String, args: Dictionary) -> bool:
	var answer: Dictionary = _engine.command(command, args)
	if not answer.ok:
		UI.notice(answer.reason, "caution")
		return false
	share()
	return true


## The patrol has ended, whichever way. Writes it into the log.
func come_home(world: Object = Net.get_world()) -> void:
	if not running():
		return
	debrief_waiting = true
	if _engine == null:
		return
	_news = []
	_reported = []
	var told: Dictionary = _engine.come_home(world)
	share({"campaign_debrief": told})
	save()


## The campaign beside the patrol now at sea, if there is one.
func save(patrol := {}, about := {}) -> bool:
	if _engine == null:
		return false
	var kept := patrol.duplicate()
	kept.campaign = _engine.save_state()
	var words := {"id": id, "campaign": true, "at_sea": not patrol.is_empty(), "title": "Campaign", "date_text": Units.date(_seen.date), "hour": 0.0, "elapsed_s": 0.0,
		"saved_at": Time.get_unix_time_from_system(), "boat": her_name(), "port": _seen.port.name, "patrols": _seen.log.size(),
		"crew": PackedStringArray(UI.crew.roster().map(func(p: Dictionary) -> String: return p.name)), "options": {"difficulty": _difficulty}}
	words.merge(about, true)
	words.merge({"id": id, "title": "Campaign", "boat": her_name()}, true)
	return PatrolStore.write(kept, words) != ""


func _on_event(event: Dictionary) -> void:
	if event.type == "day_passed":
		return
	if event.type == "report_received":
		if event.area not in _reported:
			_reported.append(event.area)
		return
	var seen := _engine.snapshot()
	var text := news_text(event, seen)
	if text != "":
		var item := {"date": day_date(seen, int(event.get("t", 0))), "text": text}
		if item not in _news:
			_news.append(item)


func _on_options() -> void:
	if UI.crew.is_host():
		return
	var before := _seen
	_seen = UI.crew.options().get("campaign", {})
	changed.emit()
	_show_a_move(before)


## The boat has gone to the other theatre: the whole crew sees the voyage, each on their own screen.
func _show_a_move(before: Dictionary) -> void:
	if before.is_empty() or _seen.is_empty() or before.get("theatre") == _seen.get("theatre") or UI.in_patrol:
		return
	UI.show_voyage(SeaRoad.between(before.port, _seen.port, "move", before.date, SeaRoad.days_between(before.date, _seen.date)))


# --- Words --------------------------------------------------------------------------------------

static func news_text(event: Dictionary, seen: Dictionary) -> String:
	match event.type:
		"boat_ready": return "She is out of dock."
		"boat_available":
			var found: Array = seen.get("boats", []).filter(func(b: Dictionary) -> bool: return b.id == event.get("boat"))
			return "%s can be taken over from the flotilla." % (boat_name(found[0].name) if not found.is_empty() else "Another boat")
		"repairs_done": return "The repairs are finished."
		"delivery": return "Torpedoes have been delivered."
		"enemy_change": return event.get("text", "")
		"request_received":
			var asked: Array = seen.get("requests", []).filter(func(r: Dictionary) -> bool: return r.id == event.get("request", event.get("id")))
			return "A request has come in about %s." % in_words(area_name(seen, asked[0].area)) if not asked.is_empty() else "A request has come in."
		"war_over": return "The war in Europe is over."
	return ""


static func area_name(seen: Dictionary, area_id: String) -> String:
	for area: Dictionary in seen.get("areas", []):
		if area.id == area_id: return area.name
	return Library.scenario(area_id).title


## A name in the middle of a sentence: "the Bay of Naples", "the waters off Trondheim".
static func in_words(name: String) -> String:
	if name.begins_with("Off ") or name.begins_with("North of "):
		return "the waters " + name[0].to_lower() + name.substr(1)
	return "the " + name.trim_prefix("The ") if name.begins_with("The ") else name


static func boat_name(name: String) -> String:
	return name.replace("H.M.", "HM")


## The date of a numbered day of the campaign.
static func day_date(seen: Dictionary, day: int) -> String:
	return Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(seen.date) + (day - int(seen.day)) * 86400)


## The staff's opinion of a report, in words. Only what the grade says, and nothing surer.
static func grade_words(grade: String) -> String:
	var source: String = {"A": "a reliable source", "B": "a source that is usually right", "C": "a source that is sometimes right", "D": "a source that is often wrong"}.get(grade.left(1), "a source of unknown worth")
	var worth: String = {"1": "confirmed by another", "2": "probably true", "3": "possibly true", "4": "doubtful"}.get(grade.substr(1, 1), "not judged")
	return "The staff grade it %s: %s, %s." % [grade, source, worth]


static func condition_words(value: float) -> String:
	if value > 0.97: return "Sound"
	if value > 0.8: return "Worn"
	if value > 0.5: return "Damaged"
	return "Badly damaged" if value > 0.05 else "Out of action"


static func skill_words(value: float) -> String:
	return "New to it" if value < 0.15 else "Learning" if value < 0.35 else "Practised" if value < 0.6 else "Experienced" if value < 0.85 else "As good as any in the flotilla"


static func days(count: int) -> String:
	return "1 day" if count == 1 else "%d days" % count
