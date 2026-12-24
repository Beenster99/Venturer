class_name PatrolStore
extends RefCounted
## Saved patrols on this computer, one file each. The host keeps the patrol; friends need no file.
## A file holds a short description, read for the list, and then the whole patrol.

const FOLDER := "user://patrols"
const MARK := "VENTURER PATROL"
const FORMAT := 1
const KEEP := 12                ## Older ones make way for new ones


## Writes one patrol and returns its id, or "" if it could not be written. The same patrol replaces its earlier save.
static func write(patrol: Dictionary, about: Dictionary) -> String:
	if patrol.is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var id: String = about.id
	var path := "%s/%s.patrol" % [FOLDER, id]
	# Written beside the old save and then swapped, so that a crash or a full disk never costs the old one
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		return ""
	file.store_pascal_string(MARK)
	file.store_32(FORMAT)
	file.store_var(about)
	file.store_var(patrol)
	var well := file.get_error() == OK
	file.close()
	if not well or DirAccess.rename_absolute(path + ".new", path) != OK:
		DirAccess.remove_absolute(path + ".new")
		return ""
	var all := list().filter(func(a: Dictionary) -> bool: return not a.get("campaign", false))   # A campaign is never cleared away
	for old: Dictionary in all.slice(KEEP):
		remove(old.id)
	return id


## [{id, title, date_text, hour, elapsed_s, saved_at, boat, crew, options}], newest first.
static func list() -> Array:
	var out: Array = []
	if not DirAccess.dir_exists_absolute(FOLDER):
		return out
	for name in DirAccess.get_files_at(FOLDER):
		if name.ends_with(".patrol"):
			var file := _open(name.trim_suffix(".patrol"))
			if file:
				var about: Variant = file.get_var()
				if about is Dictionary and about.has("id"):
					out.append(about)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.saved_at > b.saved_at)
	return out


static func has_any() -> bool:
	return not list().is_empty()


## The patrol as Net gave it, or empty if the file cannot be read.
static func read(id: String) -> Dictionary:
	var file := _open(id)
	if file == null:
		return {}
	file.get_var()
	var patrol: Variant = file.get_var()
	return patrol if patrol is Dictionary else {}


## Whether this version of the game can open it.
static func readable(id: String) -> bool:
	var kept := read(id)
	if kept.has("campaign"):
		if not CampaignKeeper.available() or CampaignKeeper.script_of_engine().call("from_save", kept.campaign) == null:
			return false
		if not kept.has("state"):
			return true
	var state: Variant = kept.get("state")
	return state is Dictionary and SimWorld.from_save(state) != null


static func remove(id: String) -> void:
	DirAccess.remove_absolute("%s/%s.patrol" % [FOLDER, id.validate_filename()])


static func _open(id: String) -> FileAccess:
	var file := FileAccess.open("%s/%s.patrol" % [FOLDER, id.validate_filename()], FileAccess.READ)
	if file == null or file.get_length() < 32 or file.get_pascal_string() != MARK or file.get_32() != FORMAT:
		return null
	return file
