class_name SimData
extends RefCounted
## Reads the boats, ships, weapons and scenarios in res://data. Treat what it returns as read-only.

const ROOT := "res://data/"
static var _cache := {}


static func boat(id: String) -> Dictionary:
	return record("boats", id)


## A boat as she has been fitted out. `fit` {name, refits: ids}; empty for a boat fresh from the builders.
static func fitted(id: String, fit: Dictionary) -> Dictionary:
	if fit.is_empty():
		return boat(id)
	var key := "%s %s" % [id, fit]
	if not _cache.has(key):
		var spec := boat(id).duplicate(true)
		spec.name = fit.get("name", spec.name)
		for refit: String in fit.get("refits", []):
			for change: Array in record("campaign", "refits")[refit].changes:
				_change(spec, change)
		_cache[key] = spec
	return _cache[key]


## One change to a boat: ["set" | "add" | "scale" | "append" | "remove", "path.to.field", value].
static func _change(spec: Dictionary, change: Array) -> void:
	var path: PackedStringArray = change[1].split(".")
	var at: Variant = spec
	for i in path.size() - 1:
		at = at[int(path[i])] if at is Array else at[path[i]]
	var last: String = path[-1]
	match change[0]:
		"set": at[last] = change[2].duplicate(true) if change[2] is Dictionary else change[2]
		"add": at[last] += change[2]
		"scale": at[last] *= change[2]
		"append": at[last].append(change[2].duplicate(true))
		"remove": at[last].remove_at(int(change[2]))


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


## For a file that holds a list.
static func record_list(kind: String, id: String) -> Array:
	var path := ROOT + kind + "/" + id + ".json"
	if not _cache.has(path):
		_cache[path] = JSON.parse_string(FileAccess.get_file_as_string(path))
	return _cache[path]


static func record(kind: String, id: String) -> Dictionary:
	var path := ROOT + kind + "/" + id + ".json"
	if not _cache.has(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not parsed is Dictionary:
			push_error("Missing or invalid data file: " + path)
			return {}
		_cache[path] = parsed
	return _cache[path]
