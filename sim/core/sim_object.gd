class_name SimObject
extends RefCounted
## Base for anything that is saved with the engagement. Every script variable is stored,
## except those starting with "_", which are rebuilt from data files by _restored().


func to_state() -> Dictionary:
	var state := {}
	for property in get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not property.name.begins_with("_"):
			var value: Variant = get(property.name)
			state[property.name] = value.duplicate(true) if value is Dictionary or value is Array else value
	return state


func from_state(state: Dictionary) -> void:
	for key in state:
		var value: Variant = state[key]
		set(key, value.duplicate(true) if value is Dictionary or value is Array else value)
	_restored()


func _restored() -> void:
	pass
