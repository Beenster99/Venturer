class_name Library
extends RefCounted
## What the menus, handbook and hints know. Words live in help/content; figures always come from the
## simulation's data, so the two can never disagree.

const CONTENT := "res://help/content/"

static var _json_cache: Dictionary = {}


static func _json(path: String) -> Variant:
	if not _json_cache.has(path):
		_json_cache[path] = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
	return _json_cache[path]


## One record from the simulation's data: kind is "boats", "ships", "weapons" or "scenarios".
static func data(kind: String, id: String) -> Dictionary:
	var found: Variant = _json("res://data/%s/%s.json" % [kind, id])
	return found if found is Dictionary else {}


static func data_ids(kind: String) -> PackedStringArray:
	var out := PackedStringArray()
	var folder := "res://data/" + kind
	if DirAccess.dir_exists_absolute(folder):
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".json"):
				out.append(file.trim_suffix(".json"))
	return out


static func boat(id: String) -> Dictionary:
	var out := data("boats", id).duplicate()
	out.display_name = str(out.get("name", "H.M. Submarine")).replace("H.M.", "HM")
	return out


## Words for a patrol area. Its place, dates and rules come from the simulation's data.
static func scenario(id: String, date := "") -> Dictionary:
	var source := data("scenarios", id)
	var on: String = date if date != "" else source.get("date", "1942-09-14")
	var then := SimTraffic.period(source, on)
	var brief: String = then.get("brief", source.get("brief", ""))
	var out: Dictionary = {"title": source.get("title", "Patrol"), "summary": brief, "orders": brief + "\n\nHow you go about it is left to you.", "chart": "sicily_channel", "known": then.get("known", {})}
	out.merge((_json(CONTENT + "scenarios.json") as Dictionary).get(id, {}), true)
	out.id = id
	out.date = on
	out.date_text = Units.date(out.date)
	return out


## Every area the boat can be sent to: [{id, title, lon, lat, theatre, months}]. months holds one date in each month
## when the ships found there really served there.
static func areas() -> Array:
	var out: Array = []
	for id in data_ids("scenarios"):
		var source := data("scenarios", id)
		if source.has("area") and not source.get("training", false):
			var dates: Array = source.get("dates", [source.date, source.date])
			out.append({"id": id, "title": scenario(id).title, "lon": source.area.lon, "lat": source.area.lat, "theatre": source.area.get("theatre", ""),
				"months": _months(dates[0], dates[1])})
	return out


static func _months(first: String, last: String) -> PackedStringArray:
	var out := PackedStringArray()
	var year := int(first.get_slice("-", 0))
	var month := int(first.get_slice("-", 1))
	while "%04d-%02d" % [year, month] <= last.left(7):
		var date := "%04d-%02d-14" % [year, month]
		out.append(first if date < first else (last if date > last else date))
		month += 1
		if month > 12:
			month = 1
			year += 1
	return out


static func chart(id: String) -> Dictionary:
	return (_json(CONTENT + "charts.json") as Dictionary).get(id, {})


## The campaign's own records: "theatres", "flotilla" and so on.
static func record(id: String) -> Dictionary:
	return data("campaign", id)


static func sea_roads() -> Dictionary:
	return _json(CONTENT + "sea_roads.json")


static func tips() -> Array:
	return (_json(CONTENT + "tips.json") as Dictionary).get("tips", [])


static func station_name(id: String) -> String:
	return {"": "Anywhere", "sensors": "Hydrophone and chart", "attack": "Periscope and torpedoes", "engineering": "Engineering", "helm": "Helm", "planes": "Diving planes", "ballast": "Ballast and trim", "hydrophone": "Hydrophone",
		"periscope": "Periscope", "fruit_machine": "Torpedo calculator", "chart": "Chart table", "torpedo": "Torpedo control",
		"motor_room": "Motor room", "engine_room": "Engine room", "tube_space": "Tube space", "stowage": "Torpedo stowage", "after_ends": "After ends", "gun": "Deck gun", "damage": "Damage control", "command": "Command"}.get(id, id.capitalize())


static func ping_words(ms: float) -> String:
	if ms < 80: return "Good connection"
	if ms < 180: return "Fair connection"
	return "Poor connection, %d ms" % roundi(ms)


## Replace {key:action} with the button the player would press now.
static func fill_keys(text: String) -> String:
	var out := text
	var at := out.find("{key:")
	while at >= 0:
		var end := out.find("}", at)
		out = out.left(at) + Settings.key_name(out.substr(at + 5, end - at - 5)) + out.substr(end + 1)
		at = out.find("{key:")
	return out


## Replace {depth:metres} with the depth in the player's units.
static func fill_figures(text: String) -> String:
	var out := text
	for found in RegEx.create_from_string("\\{depth:([0-9.]+)\\}").search_all(text):
		out = out.replace(found.get_string(), Units.depth(float(found.get_string(1))))
	return out


## What the training trip explains at each station, and the order the list shows them in.
static func training() -> Dictionary:
	return _json(CONTENT + "training.json")


## [{title, lines}] built from the CREDITS.md in each area.
static func credits() -> Array:
	var out: Array = [{"title": "Venturer", "lines": ["Made for a small crew of friends.", "Built with Claude, using Godot Engine and Jolt Physics."]}]
	var titles := {"ui": "Lettering", "help": "Handbook sources", "world": "Sea, sky and ships", "assets": "Models and materials", "audio": "Sound",
		"player": "Crew figures", "net": "Playing together", "stations": "Stations", "sim": "Naval data"}
	for area: String in titles:
		var path := "res://%s/CREDITS.md" % area
		if not FileAccess.file_exists(path):
			continue
		var lines: Array = []
		# Only the rows of each table, without its heading or the file names meant for developers
		var in_table := false
		for raw in FileAccess.get_file_as_string(path).split("\n"):
			var line := raw.strip_edges()
			if line.begins_with("|--") or line.begins_with("| --"):
				in_table = true
			elif not line.begins_with("|"):
				in_table = false
			elif in_table:
				var cells := Array(line.trim_prefix("|").trim_suffix("|").split("|")).map(_credit_words)
				lines.append(". ".join(cells.filter(func(c: String) -> bool: return c != "")) + ".")
		if not lines.is_empty():
			out.append({"title": titles[area], "lines": lines})
	var engine: Array = ["Godot Engine, © its contributors, MIT licence."]
	for part: Dictionary in Engine.get_copyright_info():
		if part.name in ["Jolt Physics", "ENet", "FreeType", "HarfBuzz", "AMD FidelityFX Super Resolution"]:
			engine.append("%s, © %s" % [part.name, ", ".join(part.parts[0].copyright)])
	out.append({"title": "Engine", "lines": engine})
	return out


static func _credit_words(cell: String) -> String:
	var out := RegEx.create_from_string("\\[([^\\]]+)\\]\\([^)]+\\)").sub(cell.replace("**", ""), "$1", true)
	out = RegEx.create_from_string("\\s*\\([^()]*`[^()]*\\)|,? ?(in|by|kept in) `[^`]*`|`[^`]*`").sub(out, "", true)
	return out.strip_edges().trim_suffix(",").trim_suffix(".").strip_edges()
