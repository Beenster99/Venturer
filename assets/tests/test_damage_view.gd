extends RefCounted
## Flooding and fire in the rooms of all four classes: nothing is made for a healthy boat, unseen rooms draw nothing, water stands at the right height.

const BOATS := ["t_class", "u_class", "v_class", "s_class"]


func test_damage_in_all_classes() -> String:
	for id: String in BOATS:
		var wrong: String = await _one(id)
		if wrong != "":
			return "%s: %s" % [id, wrong]
	return ""


func _one(id: String) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var stage := Node3D.new()
	tree.root.add_child(stage)
	var boat: Node3D = load("res://assets/boats/%s/interior.tscn" % id).instantiate()
	stage.add_child(boat)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.make_current()
	var view: DamageView = load("res://assets/damage/damage_view.tscn").instantiate()
	stage.add_child(view)
	view.setup(boat)
	var wrong := await _look(tree, boat, camera, view)
	stage.queue_free()
	await tree.process_frame
	return wrong


func _look(tree: SceneTree, boat: Node3D, camera: Camera3D, view: DamageView) -> String:
	var rooms: BoatRooms = boat.get_node("Rooms")
	var ids: Array = rooms.compartments.map(func(c: Dictionary) -> String: return c.name)
	for id: String in ids:
		var spot: Dictionary = view._spots.rooms.get(id, {})
		if spot.is_empty() or spot.jets.is_empty() or spot.drips.is_empty() or spot.fires.is_empty():
			return "no places for leaks or fires in " + id
	view.show_damage(_all(ids, {}), {}, true)
	if view.is_processing() or view.get_child_count() > 0:
		return "a healthy boat costs work"
	# Eye in the control room, trouble there and in the tube space.
	var here: Dictionary = view._spots.rooms.control_room
	var far: String = ids[0]
	camera.position = Vector3(0.3, 1.5, (here.z0 + here.z1) * 0.5)
	for i in 3:
		await tree.process_frame
	view.show_damage(_all(ids, {"control_room": {"water": 0.4, "leak_tps": 0.1, "fire": 0.0, "smoke": 0.3}, far: {"water": 0.5, "fire": 0.4}}),
		{"roll_deg": 5.0, "pitch_deg": 0.0}, true)
	for i in 3:
		await tree.process_frame
	if view._sick.size() != 2:
		return "expected two rooms in trouble, got %d" % view._sick.size()
	if not view._sick.control_room.visible:
		return "the flooded room one stands in is not drawn"
	if view._sick[far].visible and not far in rooms._seen:
		return "a room out of sight is drawn"
	var mid := Vector3(0.0, 0.5, (here.z0 + here.z1) * 0.5)
	var h := view.water_top(mid)
	if h < 0.3 or h > 1.4:
		return "water at 0.4 stands at %.2f m" % h
	if view.water_top(mid + Vector3.RIGHT) <= view.water_top(mid + Vector3.LEFT):
		return "listing to starboard, the water should stand higher to starboard"
	if view.water_top(Vector3(0, 0.5, view._spots.rooms.motor_room.z0 + 1.0)) > -9.0:
		return "a dry room has water"
	if view.leak_at("control_room").is_empty() or view.leak_at("motor_room").size() > 0 or view.fire_at("control_room") != Vector3.INF or view.fire_at(far) == Vector3.INF:
		return "leaks or fires are said to be in the wrong rooms"
	view.wade(mid, 1.0)
	view.blow(0.8)
	await tree.process_frame
	# All mended and pumped out: everything goes again.
	view.show_damage(_all(ids, {}), {}, true)
	for i in 4:
		await tree.process_frame
	if view.is_processing() or not view._sick.is_empty():
		return "the mended boat still costs work"
	return ""


func _all(ids: Array, ill: Dictionary) -> Dictionary:
	var list: Array = []
	for id: String in ids:
		list.append({"id": id, "water": 0.0, "leak_tps": 0.0, "fire": 0.0, "smoke": 0.0, "power": true}.merged(ill.get(id, {}), true))
	return {"compartments": list, "doors": {}}
