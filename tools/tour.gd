extends Node
## Lead's tool: starts a real patrol and photographs every compartment as a player standing there would see it.
## tools/tour.sh <folder> [boat]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	await get_tree().process_frame
	reparent(get_tree().root)
	Settings.set_value("gameplay/harbour_films", false)
	Net.host_game(true)
	Game.start_patrol({"seed": 1, "scenario_id": "first_contact", "boat_id": args[1] if args.size() > 1 else "t_class"})
	while Game.state != &"PATROL":
		await get_tree().process_frame
	print("TOUR loaded at %.0f s" % (Time.get_ticks_msec() / 1000.0))
	var interior := get_tree().root.find_child("Interior", true, false) as Node3D
	var eye := Camera3D.new()
	eye.fov = 75.0
	get_tree().root.add_child(eye)
	var rooms := interior.get_node("Rooms") as BoatRooms
	var begins: float = rooms.compartments[0].z - 5.0
	for room: Dictionary in rooms.compartments:
		var middle: float = (begins + float(room.z)) * 0.5
		# Stand near the door of the end rooms, where a player can stand: the hull narrows beyond.
		if room == rooms.compartments[0]:
			middle = maxf(middle, float(room.z) - 2.0)
		elif room == rooms.compartments[-1]:
			middle = minf(middle, begins + 2.0)
		begins = room.z
		eye.global_position = Vector3(0.0, 1.62, middle)
		for look: String in ["fore", "aft"]:
			eye.rotation = Vector3(-0.08, 0.0 if look == "fore" else PI, 0.0)
			eye.make_current()
			for i in 16:  # BoatRooms lights one new lamp a frame
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [args[0], room.name, look], 0.9)
			print("TOUR %s %s: %.1f million triangles, %s seen" % [room.name, look,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, rooms.rooms_seen(eye.position).keys()])
	get_tree().quit()
