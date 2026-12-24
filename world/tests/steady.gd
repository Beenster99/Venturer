extends Node
## Does the menu's sky hold still? Draws the harbour a sixtieth of a second at a time and keeps the pictures,
## so that world/tests/steady.py can measure what jumps from one to the next.
## godot --path . --fixed-fps 60 --resolution 1280x720 res://world/tests/steady.tscn -- out_dir [frames] [preset] [degrees turned each frame]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	get_node("/root/Settings").call("set_value", "graphics/preset", args[2] if args.size() > 2 else "ultra")
	var harbour: Node3D = load("res://world/harbour.tscn").instantiate()
	add_child(harbour)
	var turn := float(args[3]) if args.size() > 3 else 0.0
	var frames := int(args[1]) if args.size() > 1 else 16
	if args.size() > 3:
		# Every turn ends facing the same way, so its last picture can be laid over that of a camera held still.
		harbour.set_process(false)
		harbour.sea.camera.rotation.y -= deg_to_rad(turn) * frames
	for i in 10:
		await RenderingServer.frame_post_draw
	for i in frames:
		harbour.sea.camera.rotation.y += deg_to_rad(turn)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args[0].path_join("%03d.png" % i))
	get_tree().quit()
