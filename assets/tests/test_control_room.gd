extends RefCounted
## The T-class control room must offer every control, gauge and marker the stations rely on.

const ROOM := "res://assets/boats/t_class/control_room.tscn"
const CONTROLS := ["helm_wheel", "telegraph_port", "telegraph_starboard", "fore_planes", "after_planes", "main_vents", "blow_main",
	"q_tank", "trim_pump", "silent_running", "periscope", "periscope_attack", "periscope_train", "periscope_mark", "hydrophone_train",
	"hydrophone_sweep", "solution_range", "solution_course", "solution_speed", "solution_plot", "solve", "tube_1", "tube_2", "tube_3",
	"tube_4", "tube_5", "tube_6", "tubes_external", "torpedo_depth", "salvo_size", "fire", "fire_now", "chart_table", "handbook",
	"klaxon", "course_order", "depth_order", "propulsion", "compressor", "damage_board", "lighting", "pump_tube_space",
	"pump_torpedo_stowage", "pump_accommodation", "pump_control_room", "pump_engine_room", "pump_motor_room", "pump_after_ends"]
const GAUGES := ["boat.depth_m", "boat.heading_deg", "boat.rudder_deg", "boat.fore_planes_deg", "boat.after_planes_deg", "boat.pitch_deg",
	"boat.speed_kn", "boat.rpm", "systems.battery", "systems.hp_air", "systems.air_quality", "hydrophone.bearing_deg",
	"solution.director_angle_deg", "clock.hour", "clock.minute"]
const MARKERS := ["Stn_helm", "Stn_planes", "Stn_ballast", "Stn_hydrophone", "Stn_periscope", "Stn_fruit_machine", "Stn_chart",
	"Stn_torpedo", "Spawn_1", "Spawn_2", "Spawn_3", "Crew_1", "Crew_6"]


func test_everything_is_there() -> String:
	var room: Node3D = load(ROOM).instantiate()
	var controls := {}
	var gauges := {}
	var names := {}
	var problems := PackedStringArray()
	for node: Node3D in room.find_children("*", "Node3D", true, false):
		names[str(node.name)] = true
		if node.has_meta("control_id"):
			var id: String = node.get_meta("control_id")
			if controls.has(id):
				problems.append("two controls called " + id)
			controls[id] = node
			var area := node.get_node_or_null("Point") as Area3D
			if area == null or area.collision_layer != 4:
				problems.append(id + " cannot be pointed at")
			if not node.get_meta("axis") is Vector3:
				problems.append(id + " has no axis")
		if node.has_meta("gauge"):
			gauges[node.get_meta("gauge")] = true
	for id: String in CONTROLS:
		if not controls.has(id):
			problems.append("no control " + id)
	for path: String in GAUGES:
		if not gauges.has(path):
			problems.append("no gauge " + path)
	for id: String in MARKERS:
		if not names.has(id):
			problems.append("no marker " + id)
	if room.find_children("eyepiece*", "Marker3D", true, false).size() < 2:
		problems.append("no eyepieces")
	room.free()
	return ", ".join(problems)


func test_every_surface_is_painted() -> String:
	var room: Node3D = load(ROOM).instantiate()
	var bare := PackedStringArray()
	for mesh: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.mesh.surface_get_material(i)
			if paint == null or not paint.resource_path.begins_with("res://assets/"):
				bare.append("%s:%d" % [mesh.name, i])
	room.free()
	return "" if bare.is_empty() else "no shared material on " + ", ".join(bare.slice(0, 8))


## A body the size of a player must be able to stand at each station and spawn.
func test_people_fit() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var room: Node3D = load(ROOM).instantiate()
	tree.root.add_child(room)
	await tree.physics_frame
	await tree.physics_frame
	var body := CapsuleShape3D.new()
	body.radius = 0.2
	body.height = 1.6
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = body
	ask.collision_mask = 1
	var stuck := PackedStringArray()
	for id in ["Stn_ballast", "Stn_periscope", "Stn_fruit_machine", "Stn_chart", "Stn_torpedo", "Spawn_1", "Spawn_2", "Spawn_3"]:
		var marker := room.find_child(id, true, false) as Node3D
		ask.transform = Transform3D(Basis.IDENTITY, marker.global_position + Vector3(0, 0.86, 0))
		if not room.get_world_3d().direct_space_state.intersect_shape(ask).is_empty():
			stuck.append(id)
	room.free()
	return "" if stuck.is_empty() else "no room to stand at " + ", ".join(stuck)
