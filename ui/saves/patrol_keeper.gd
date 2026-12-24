class_name PatrolKeeper
extends Node
## Saves the host's patrol: when asked, every few minutes, and when the host leaves or closes the game.
## Also remembers which saved patrol the crew in the lobby is about to carry on with.

const EVERY_S := 180.0
const LOG_KEPT := 15

var patrol_id := ""             ## The save this patrol writes to
var resuming := ""              ## The save the lobby will carry on from

var _since := 0.0
var _over := false
var _warned := false


func _process(delta: float) -> void:
	if not can_save():
		return
	_since += delta
	if _since >= EVERY_S and not save():
		if not _warned:
			UI.notice("The patrol could not be saved. Check that the disk has room.", "caution")
		_warned = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_on_leaving()


func patrol_begun() -> void:
	patrol_id = UI.campaign.id if UI.campaign.id != "" else resuming if resuming != "" else Crypto.new().generate_random_bytes(6).hex_encode()
	resuming = ""
	_since = 0.0
	_over = false
	_warned = false


## The patrol has ended by itself, so there is nothing to go back to.
func patrol_over() -> void:
	_over = true
	if UI.campaign.running():
		UI.campaign.come_home()
	elif UI.crew.is_host() and patrol_id != "":
		PatrolStore.remove(patrol_id)


func patrol_left() -> void:
	patrol_id = ""


func can_save() -> bool:
	return UI.in_patrol and not _over and patrol_id != "" and UI.crew.is_host() and Net.has_method("save_patrol") \
		and not Library.data("scenarios", Game.session.get("scenario_id", "")).get("training", false)


func save() -> bool:
	_since = 0.0
	if not can_save():
		return false
	var patrol: Dictionary = Net.call("save_patrol")
	if UI.campaign.id != "":
		return not patrol.is_empty() and UI.campaign.save(patrol, _about())
	return PatrolStore.write(patrol, _about()) != ""


## True when the patrol is safe to leave, because it was saved.
func save_on_leaving() -> bool:
	return save()


## Gathers the crew for a saved patrol. The lobby then puts to sea with it.
func open_lobby(about: Dictionary) -> void:
	resuming = about.id
	var options: Dictionary = about.get("options", {}).duplicate()
	options.merge({"solo": false, "resume_title": "%s, %s" % [about.date_text, Units.clock(about.hour)], "resume_log": about.get("log", []), "resume_track": about.get("track", {})}, true)
	UI.crew.host(options)
	UI.push(LobbyScreen.new())


func _about() -> Dictionary:
	var words := Library.scenario(Game.session.get("scenario_id", "first_contact"), Game.session.get("date", ""))
	var crew := PackedStringArray()
	for player: Dictionary in UI.crew.roster():
		crew.append(player.name)
	var clock: Dictionary = Net.snapshot.get("clock", {})
	var kept := {}
	for key: String in ["scenario_id", "boat_id", "date", "difficulty"]:
		if Game.session.has(key): kept[key] = Game.session[key]
	return {"id": patrol_id, "title": words.title, "date_text": Units.date(clock.get("date", words.date)), "hour": clock.get("time_of_day_h", 0.0), "elapsed_s": clock.get("time_s", 0.0),
		"saved_at": Time.get_unix_time_from_system(), "boat": Library.boat(Game.session.get("boat_id", "t_class")).display_name,
		"crew": crew, "options": kept, "log": ContactLog.entries.slice(-LOG_KEPT), "track": PatrolTrack.to_save(), "state": _state_words()}


## One line for the list of saves.
static func _state_words() -> String:
	var held: int = Net.snapshot.get("contacts", []).filter(func(c: Dictionary) -> bool: return c.status not in ["sunk", "lost"]).size()
	var words := PackedStringArray([Recap.steering(Net.snapshot), "%s." % ("No contacts" if held == 0 else "1 contact" if held == 1 else "%d contacts" % held)])
	words.append("Damaged." if DamagePanel.troubles(Net.snapshot.get("damage", {})).size() > 0 or Net.snapshot.get("damage", {}).get("hull", 1.0) < 0.995 else "Nothing damaged.")
	return " ".join(words)
