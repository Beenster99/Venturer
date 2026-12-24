class_name CampaignKeeper
extends Node
## The host's hold on the campaign, and everybody's view of it. The host runs it and saves it, and shares
## what the staff has told the crew through the lobby's options. Friends read the same pages from there.

signal changed

const ENGINE := "SimCampaign"

static var engine_script: Script       ## Set by tests and pictures to use something else

var id := ""                    ## The save this campaign writes to. Empty when no campaign is running here
var debrief_waiting := false    ## The crew has just come home and has not read the debrief

var _engine: Object             ## The host's campaign
var _difficulty := "normal"
var _news: Array = []           ## [{date, text}], what the last days in port brought
var _seen: Dictionary = {}


func _ready() -> void:
	UI.crew.options_changed.connect(_on_options)


static func script_of_engine() -> Script:
	if engine_script == null:
		for entry in ProjectSettings.get_global_class_list():
			if entry["class"] == ENGINE:
				engine_script = load(entry.path)
	return engine_script


static func available() -> bool:
	return script_of_engine() != null


## Whether the crew is on a campaign, on any machine.
func running() -> bool:
	return not view().is_empty()


## What the crew knows. The same on every machine.
func view() -> Dictionary:
	return _seen


func news() -> Array:
	return UI.crew.options().get("campaign_news", [])


func debrief() -> Dictionary:
	return UI.crew.options().get("campaign_debrief", {})


# --- The host's part ----------------------------------------------------------------------------

func begin(options: Dictionary) -> void:
	var engine: Object = script_of_engine().call("create", options)
	_take_up(engine, Crypto.new().generate_random_bytes(6).hex_encode(), options.get("difficulty", "normal"))
	_gather({})
	save()


## Opens a saved campaign and gathers the crew. False when this version cannot read it.
func open(about: Dictionary) -> bool:
	var state: Variant = PatrolStore.read(about.id).get("campaign")
	var engine: Object = script_of_engine().call("from_save", state) if state is Dictionary and available() else null
	if engine == null:
		return false
	_take_up(engine, about.id, about.get("options", {}).get("difficulty", "normal"))
	var options := {}
	if about.get("at_sea", false):
		UI.keeper.resuming = about.id
		options = about.options.duplicate()
		options.resume_title = "%s, %s" % [about.date_text, Units.clock(about.hour)]
	_gather(options)
	return true


func let_go() -> void:
	_engine = null
	id = ""
	debrief_waiting = false
	_seen = {}


func _take_up(engine: Object, save_id: String, difficulty: String) -> void:
	_engine = engine
	id = save_id
	_difficulty = difficulty
	_news = []
	_engine.connect("event_raised", _on_event)


func _gather(more: Dictionary) -> void:
	_seen = _engine.call("snapshot")
	var options := {"solo": false, "boat_id": _seen.boat.class_id, "scenario_id": _first_area(), "difficulty": _difficulty, "date": _seen.date, "campaign": _seen, "campaign_news": []}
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
	var answer: Dictionary = _engine.call("command", command, args)
	if not answer.ok:
		UI.notice(answer.reason, "caution")
		return false
	share()
	save()
	return true


func share(more := {}) -> void:
	var before: String = _seen.get("theatre", "")
	_seen = _engine.call("snapshot")
	var changes := {"campaign": _seen, "campaign_news": _news, "boat_id": _seen.boat.class_id, "date": _seen.date}
	if before != "" and before != _seen.theatre:
		changes.scenario_id = _first_area()
	changes.merge(more, true)
	UI.crew.set_options(changes)
	changed.emit()


## Leaves port for the area on the chart. Returns what the patrol starts with, or empty if she cannot sail.
func sail() -> Dictionary:
	var area: String = UI.crew.options().get("scenario_id", "")
	# Already at sea when a patrol could not be loaded and the crew is trying again
	if _seen.get("state") != "at_sea" and not _order_quietly("sail", {"area": area}):
		return {}
	var set_out: Dictionary = _engine.call("patrol_options")
	var out := {"scenario_id": _seen.patrol.area, "boat_id": _seen.boat.class_id, "date": set_out.get("date", _seen.patrol.arrives), "difficulty": _difficulty, "campaign_options": set_out}
	if set_out.has("seed"): out.seed = set_out.seed
	return out


## Sailing is not saved until the patrol itself is, so that the save never says "at sea" without a patrol to go back to.
func _order_quietly(command: String, args: Dictionary) -> bool:
	var answer: Dictionary = _engine.call("command", command, args)
	if not answer.ok:
		UI.notice(answer.reason, "caution")
		return false
	share()
	return true


## The patrol has ended, whichever way. Writes it into the log.
func come_home() -> void:
	if not running():
		return
	debrief_waiting = true
	if _engine == null:
		return
	_news = []
	var told: Dictionary = _engine.call("come_home", Net.call("get_world"))
	share({"campaign_debrief": told})
	save()


## The campaign beside the patrol now at sea, if there is one.
func save(patrol := {}, about := {}) -> bool:
	if _engine == null:
		return false
	var kept := patrol.duplicate()
	kept.campaign = _engine.call("save_state")
	var words := {"id": id, "campaign": true, "at_sea": not patrol.is_empty(), "title": "Campaign", "date_text": Units.date(_seen.date), "hour": 0.0, "elapsed_s": 0.0,
		"saved_at": Time.get_unix_time_from_system(), "boat": boat_name(_seen.boat.name), "port": _seen.port.name, "patrols": _seen.log.size(),
		"crew": PackedStringArray(UI.crew.roster().map(func(p: Dictionary) -> String: return p.name)), "options": {"difficulty": _difficulty}}
	words.merge(about, true)
	words.merge({"id": id, "title": "Campaign"}, true)
	return PatrolStore.write(kept, words) != ""


func _on_event(event: Dictionary) -> void:
	var text := news_text(event, _engine.call("snapshot"))
	if text != "":
		_news.append({"date": day_date(_engine.call("snapshot"), int(event.get("t", 0))), "text": text})


func _on_options() -> void:
	if UI.crew.is_host():
		return
	_seen = UI.crew.options().get("campaign", {})
	changed.emit()


# --- Words --------------------------------------------------------------------------------------

static func news_text(event: Dictionary, seen: Dictionary) -> String:
	match event.type:
		"report_received":
			return "A report has come in about %s." % area_name(seen, event.get("report", {}).get("area", ""))
		"boat_ready": return "She is out of dock."
		"boat_available":
			var found: Array = seen.get("boats", []).filter(func(b: Dictionary) -> bool: return b.id == event.get("boat"))
			return "%s can be taken over from the flotilla." % (boat_name(found[0].name) if not found.is_empty() else "Another boat")
		"repairs_done": return "The repairs are finished."
		"delivery": return "Torpedoes have been delivered."
		"enemy_change": return event.get("text", "")
		"war_over": return "The war in Europe is over."
	return ""


static func area_name(seen: Dictionary, area_id: String) -> String:
	for area: Dictionary in seen.get("areas", []):
		if area.id == area_id: return area.name
	return Library.scenario(area_id).title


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
