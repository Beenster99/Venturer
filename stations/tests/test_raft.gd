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


## Two agents go ashore by the canoe on the bridge, and the heaving line takes the canoe back.
func test_the_canoe_goes_ashore_and_comes_back() -> String:
	var staff: Object = load("res://sim/tests/test_requests.gd").new()
	var world: SimWorld = staff._world("landing")
	staff._off_the_beach(world, "friends")
	Net.world_factory = func(_options: Dictionary) -> Object: return world
	await _open()
	Net.world_factory = Callable()
	var bag: BoatControl = stations.controls.get("folboat")
	var line: BoatControl = stations.controls.heaving_line
	var problems := []
	if bag == null:
		problems.append("there is no canoe on the bridge")
	else:
		if bag.words(false) != "Stowed. For the landing":
			problems.append("the canoe says \"%s\"" % bag.words(false))
		bag.tap()
		await _wait(1.0)
		if not bag.words(false).begins_with("Getting it up"):
			problems.append("after the order the canoe says \"%s\"" % bag.words(false))
		var tapped := false
		for i in 6000:
			for tick in 5:
				world.tick()
			if i % 20 != 0:
				continue
			await tree.process_frame
			var ours := ControlTable.raft(world.snapshot(["sea"]))
			if not tapped and ours.get("kind", "") == "folboat" and ours.alongside and world.requests.canoe.get("state", "") == "returning":
				await _wait(0.5)
				if not line.words(false).begins_with("Our canoe is alongside"):
					problems.append("with the canoe alongside the line says \"%s\"" % line.words(false))
				line.tap()
				await _wait(0.5)
				tapped = true
			if tapped and world.requests.canoe.is_empty():
				break
		await _wait(0.5)
		if world.requests.list[0].result == null:
			problems.append("they were not landed: %s" % [world.requests.canoe])
		if bag.words(false) != "Stowed. No errand ashore":
			problems.append("afterwards the canoe says \"%s\"" % bag.words(false))
	await _close()
	return "\n     ".join(problems)


func test_every_boat_has_one_within_reach() -> String:
	var problems := []
	for boat_id: String in ["t_class", "s_class", "u_class", "v_class"]:
		var bridge: Node3D = load("res://assets/boats/%s/bridge.tscn" % boat_id).instantiate()
		HeavingLine.hang(bridge)
		var coil := bridge.get_node_or_null("HeavingLine") as Node3D
		if coil == null or absf(coil.position.x - 1.07) > 0.05:
			problems.append("%s has its line at %s" % [boat_id, coil.position if coil != null else "no place"])
		CanoeBag.stow(bridge)
		if bridge.get_node_or_null("CanoeBag") == null:
			problems.append(boat_id + " has no canoe")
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
