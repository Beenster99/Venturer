extends "res://stations/tests/test_stations.gd"
## Men on a raft are taken off by hand: the heaving line on the bridge, with the boat lying still alongside.


func test_the_heaving_line_brings_them_aboard() -> String:
	await _open()
	var world: SimWorld = Net._world
	var line: BoatControl = stations.controls.get("heaving_line")
	if line == null:
		await _close()
		return "there is no heaving line on the bridge"
	var problems := []
	if ControlTable.raft(Net.snapshot).is_empty() and line.words(false) != "No raft in sight":
		problems.append("with no raft the line says \"%s\"" % line.words(false))
	world.command("surface")
	world.command("telegraph", {"order": "stop"})
	for i in 5 * 900:
		world.tick()
	Engine.time_scale = 6.0
	if not world.boat.surfaced() or absf(world.boat.speed) > 2.0:
		problems.append("the boat is not lying still on the surface: %.1f m, %.1f knots" % [world.boat.depth, world.boat.speed])
	world.flotsam.objects = [{"id": "F9", "kind": "raft", "x": world.boat.x + 40.0, "y": world.boat.y + 40.0, "heading": 0.0,
		"people": 3, "who": "airmen", "seen_s": world.clock.time_s(), "told_near": true}]
	await _wait(1.0)
	if line.words(false) != "The raft is alongside":
		problems.append("with the raft alongside the line says \"%s\"" % line.words(false))
	var refused := [""]
	var note := func(_order: String, why: String) -> void: refused[0] = why
	Net.command_refused.connect(note)
	line.tap()
	await _wait(8.0)
	if not line.words(false).begins_with("Hauling"):
		problems.append("after throwing it the line says \"%s\" (%s)" % [line.words(false), refused[0]])
	Net.command_refused.disconnect(note)
	for i in 220:
		if not world.flotsam.rescued.is_empty():
			break
		await _wait(1.0)
	if world.flotsam.rescued.is_empty():
		problems.append("nobody came aboard")
	Engine.time_scale = 1.0
	await _close()
	return "; ".join(problems)


func test_every_boat_has_one_within_reach() -> String:
	var problems := []
	for boat_id: String in ["t_class", "s_class", "u_class", "v_class"]:
		var bridge: Node3D = load("res://assets/boats/%s/bridge.tscn" % boat_id).instantiate()
		HeavingLine.hang(bridge)
		var coil := bridge.get_node_or_null("HeavingLine") as Node3D
		if coil == null or absf(coil.position.x - 1.07) > 0.05:
			problems.append("%s has its line at %s" % [boat_id, coil.position if coil != null else "no place"])
		bridge.free()
	return ", ".join(problems)


func test_every_control() -> String:
	return ""


func test_walking() -> String:
	return ""


func test_periscope() -> String:
	return ""


func test_poses() -> String:
	return ""
