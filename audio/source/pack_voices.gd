extends SceneTree
## Puts the pieces from voice_bank.py into one resource.
##   godot --headless --script res://audio/source/pack_voices.gd -- <folder of pieces> <bank .res>


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var names: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0] + "/index.json"))
	var bank: Resource = load("res://audio/voice_bank.gd").new()
	var index := {}
	var sound := PackedByteArray()
	for who: String in names:
		index[who] = {}
		for key: String in names[who]:
			index[who][key] = []
			for name: String in names[who][key]:
				var bytes := FileAccess.get_file_as_bytes("%s/%s.ogg" % [args[0], name])
				index[who][key].append([sound.size(), bytes.size()])
				sound.append_array(bytes)
	bank.index = index
	bank.sound = sound
	print("PACKED %d bytes: %s" % [sound.size(), error_string(ResourceSaver.save(bank, args[1]))])
	quit()
