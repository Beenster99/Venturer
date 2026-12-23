extends Node
## Loads every JSON file under res://data once. Files are keyed by folder and file name:
## Data.boats["t_class"], Data.ships["orsa"], Data.weapons["mk8"], Data.scenarios["first_contact"].

var boats: Dictionary = {}
var ships: Dictionary = {}
var weapons: Dictionary = {}
var scenarios: Dictionary = {}


func _init() -> void:
	reload()


func reload() -> void:
	boats = load_folder("res://data/boats")
	ships = load_folder("res://data/ships")
	weapons = load_folder("res://data/weapons")
	scenarios = load_folder("res://data/scenarios")


static func load_folder(path: String) -> Dictionary:
	var out := {}
	for file in DirAccess.get_files_at(path):
		if file.ends_with(".json"):
			var parsed: Variant = load_json(path.path_join(file))
			if parsed is Dictionary:
				var id := file.get_basename()
				parsed["id"] = id
				out[id] = parsed
	return out


static func load_json(path: String) -> Variant:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		push_error("%s:%d %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	return json.data
