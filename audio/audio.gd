extends Node
## STUB by lead. Owned by the audio thread. Creates the buses and applies volumes.

const BUSES: Array[String] = ["Hydrophone", "Engines", "Voices", "Effects", "Music", "VoiceChat"]


func _ready() -> void:
	for bus in BUSES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for key: String in Settings.items:
		_apply(key, Settings.get_value(key))
	Events.setting_changed.connect(_apply)


func _apply(key: String, value: Variant) -> void:
	if Settings.items[key].has("bus"):
		var bus := AudioServer.get_bus_index(Settings.items[key].bus)
		AudioServer.set_bus_volume_db(bus, linear_to_db(value))
		AudioServer.set_bus_mute(bus, value <= 0.001)


## Short interface sounds: "click", "hover", "back", "page", "warning".
func ui(_sound: String) -> void:
	pass
