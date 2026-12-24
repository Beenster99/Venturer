class_name LastSession
extends Node
## Notices when the game did not close properly, and can write a short report about it. While the game
## runs it keeps a small file; closing takes the file away, so one that is found at the start was left behind.

const FOLDER := "user://sessions"
const LOGS := "user://logs"
const REPORT := "user://problem-report.txt"
const BEAT_S := 4.0            ## How often the file is refreshed
const MOST_LINES := 60

signal ended_badly              ## What happened is in `last`

var last := {}                  ## {version, began, beat, place, area, boat, sea_s, card, quality}, or empty
var folder := FOLDER
var _path := ""
var _began := 0.0
var _since := 0.0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	begin()


func begin() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	_began = Time.get_unix_time_from_system()
	var left := _found()
	_path = "%s/%d.json" % [folder, OS.get_process_id()]
	_beat()
	if left.is_empty():
		return
	# Another copy of the game may be running on this computer. Its file changes, one that was left behind does not.
	await get_tree().create_timer(BEAT_S * 1.5, true, false, true).timeout
	var newest := {}
	for name: String in left:
		var now := _read(folder.path_join(name))
		if now.get("beat") != left[name].get("beat"):
			continue
		DirAccess.remove_absolute(folder.path_join(name))
		if float(left[name].get("beat", 0.0)) > float(newest.get("beat", 0.0)):
			newest = left[name]
	if not newest.is_empty():
		last = newest
		ended_badly.emit()


func _process(delta: float) -> void:
	_since += delta
	if _since >= BEAT_S:
		_beat()


func _exit_tree() -> void:
	close()


## The game is closing as it should.
func close() -> void:
	if _path != "":
		DirAccess.remove_absolute(_path)
		_path = ""


## The save that patrol left, if there is one.
func save_left() -> Dictionary:
	for about: Dictionary in PatrolStore.list():
		if float(about.saved_at) >= float(last.get("began", INF)) and float(about.saved_at) <= float(last.get("beat", 0.0)) + 60.0:
			return about
	return {}


func _beat() -> void:
	_since = 0.0
	if _path == "":
		return
	var at_sea: bool = UI.in_patrol
	var place := "on patrol" if at_sea else "loading" if UI._loading else "in the menus"
	var file := FileAccess.open(_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"version": Version.number, "began": _began, "beat": Time.get_unix_time_from_system(), "place": place,
			"area": Game.session.get("scenario_id", "") if at_sea else "", "boat": Game.session.get("boat_id", "") if at_sea else "",
			"crew": UI.crew.roster().size() if at_sea else 1, "sea_s": Net.snapshot.get("clock", {}).get("time_s", 0.0) if at_sea else 0.0}))


func _found() -> Dictionary:
	var out := {}
	for name in DirAccess.get_files_at(folder):
		if name.ends_with(".json"):
			out[name] = _read(folder.path_join(name))
	return out


static func _read(path: String) -> Dictionary:
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return read if read is Dictionary else {}


# --- The report ---------------------------------------------------------------------------------

func report() -> String:
	var ran := roundi((float(last.get("beat", 0.0)) - float(last.get("began", 0.0))) / 60.0)
	var out := PackedStringArray(["Venturer %s, problem report" % last.get("version", Version.number), "",
		"The game stopped %s, after about %d %s." % [last.get("place", "at an unknown point"), ran, "minute" if ran == 1 else "minutes"]])
	if last.get("area", "") != "":
		out.append("Patrol: %s, %s, %d at sea, %d in the crew" % [last.area, last.boat, roundi(float(last.get("sea_s", 0.0)) / 60.0), int(last.get("crew", 1))])
		out[-1] = out[-1].replace(" at sea", " minutes at sea")
	out.append("Card: %s, quality %s at %d%%" % [UI.tuner.card(), Settings.get_value("graphics/preset"), roundi(Settings.get_value("graphics/render_scale") * 100.0)])
	out.append("System: %s %s" % [OS.get_name(), OS.get_version()])
	out.append("")
	var lines := faults(_last_log())
	out.append("The game's own notes of what went wrong:" if not lines.is_empty() else "The game noted nothing that went wrong before it stopped.")
	for line in lines:
		out.append("  " + line)
	return "\n".join(out) + "\n"


func write_report() -> bool:
	var file := FileAccess.open(REPORT, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(report())
	return true


## The log of the run before this one. The engine renames it when a new run starts.
static func _last_log() -> String:
	var names := Array(DirAccess.get_files_at(LOGS)).filter(func(n: String) -> bool: return n.ends_with(".log") and n != "godot.log")
	names.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(LOGS.path_join(a)) > FileAccess.get_modified_time(LOGS.path_join(b)))
	return FileAccess.get_file_as_string(LOGS.path_join(names[0])) if not names.is_empty() else ""


## Only the lines about faults, each once, and without anything that tells whose computer it was.
static func faults(log: String) -> PackedStringArray:
	var out := PackedStringArray()
	var wanted := RegEx.create_from_string("^(SCRIPT ERROR|USER ERROR|ERROR|Parse Error|handle_crash|CrashHandler|Program crashed|\\[\\d+\\] |at: |\\s+at: )")
	var kept := false       # A warning is no fault, and the line that says where it arose goes with it
	for line in log.split("\n"):
		kept = wanted.search(line) != null and (kept or not line.strip_edges().begins_with("at: "))
		if not kept:
			continue
		line = without_names(line.strip_edges()).left(200)
		if line not in out:
			out.append(line)
	return out.slice(maxi(out.size() - MOST_LINES, 0))


static func without_names(line: String) -> String:
	# Folders outside the game, addresses, and whatever stands in quotes, where a name may be
	for rule: Array in [["(?i)\\b[a-z]:[\\\\/][^\\s'\"()]*(?: [^\\s'\"()]*[\\\\/][^\\s'\"()]*)*", "<folder>"], ["(?<![\\w:/])/(?:[^\\s'\"():]+/)+[^\\s'\"():]*", "<folder>"], ["\\\\\\\\[^\\s]+", "<folder>"],
			["\\buser://\\S*", "<folder>"], ["\\b\\d{1,3}(?:\\.\\d{1,3}){3}(?::\\d+)?\\b", "<address>"], ["(?i)\\b(?:[0-9a-f]{0,4}:){3,}[0-9a-f]{0,4}\\b", "<address>"]]:
		line = RegEx.create_from_string(rule[0]).sub(line, rule[1], true)
	var names := PackedStringArray([Settings.get_value("multiplayer/player_name"), OS.get_environment("USERNAME"), OS.get_environment("USER"), OS.get_environment("COMPUTERNAME")])
	names.append_array(PackedStringArray(PatrolStore.list().reduce(func(all: Array, a: Dictionary) -> Array: return all + Array(a.crew), [])))
	for name in names:
		if name.length() > 1:
			line = line.replacen(name, "<name>")
	return line
