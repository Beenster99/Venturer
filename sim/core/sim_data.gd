class_name SimData
extends RefCounted
## Reads the boats, ships, weapons and scenarios in res://data. Treat what it returns as read-only.

const ROOT := "res://data/"
static var _cache := {}


static func boat(id: String) -> Dictionary:
	return record("boats", id)


static func ship(id: String) -> Dictionary:
	return record("ships", id)


static func weapon(id: String) -> Dictionary:
	return record("weapons", id)


static func scenario(id: String) -> Dictionary:
	return record("scenarios", id)


static func ids(kind: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in ResourceLoader.list_directory(ROOT + kind):
		if file.ends_with(".json"):
			found.append(file.get_basename())
	found.sort()
	return found


static func record(kind: String, id: String) -> Dictionary:
	var path := ROOT + kind + "/" + id + ".json"
	if not _cache.has(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not parsed is Dictionary:
			push_error("Missing or invalid data file: " + path)
			return {}
		_cache[path] = parsed
	return _cache[path]
