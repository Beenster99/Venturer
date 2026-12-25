extends "res://stations/tests/test_whole_boat.gd"
## The jobs of a quiet stretch, by the hands of a player: listening to one ship, and looking a torpedo over.


func test_he_listens_and_he_checks_a_torpedo() -> String:
	await _open()
	var world: SimWorld = Net._world
	var problems := []
	world.command("silent_running", {"on": true})
	var ship: SimShip = world.ships[0]
	for other: SimShip in world.ships:
		other.x = world.boat.x + 30000.0
	ship.x = world.boat.x + 1500.0
	ship.y = world.boat.y + 300.0
	var set_: BoatControl = stations.controls.hydrophone_train
	player._claim(set_)
	if not player._slate.on:
		problems.append("the headphones do not go on")
	world.command("hydrophone_train", {"bearing_deg": world.bearing_to(ship)})
	Engine.time_scale = 4.0
	for i in 14:
		await _wait(1.0)
		world.command("hydrophone_train", {"bearing_deg": world.bearing_to(ship)})
	if player._slate.watch.known.is_empty() or player._slate.watch.known[0].rpm <= 0.0:
		problems.append("he has not counted her: %s" % [player._slate.watch.known])
	if player._slate.lines(world.clock.time_s()).is_empty():
		problems.append("the slate is empty")
	player._take_off_phones()
	# To the tubes. One press is one heave; a key that is held goes on to the end of the step, and then waits for a new press.
	Engine.time_scale = 1.0
	var door: BoatControl = stations.controls.tube_door_2
	world.boat.pitch = 0.0
	var at := func() -> Dictionary: return ControlTable.tube(Net.snapshot, 2)
	var tail: TorpedoTail = stations._tails.filter(func(t: TorpedoTail) -> bool: return t.tube == 2)[0]
	player.focused = door
	player._use()
	player._unuse()
	await _wait(1.0)
	var there: float = at.call().progress
	if at.call().state != "service" or there < 0.05 or there > 0.2 or not tail.visible:
		problems.append("one press: %s, torpedo shown %s" % [at.call(), tail.visible])
	await _wait(3.0)
	if absf(at.call().progress - there) > 0.001:
		problems.append("it goes on without him, from %.3f to %.3f" % [there, at.call().progress])
	if player.stations.control_at(tail._reach) != door:
		problems.append("the torpedo that is out cannot be taken hold of")
	for step: Array in [["check", 4.0], ["home", 4.5], ["", 4.5]]:
		player.focused = door
		player._use()
		await _wait(step[1])
		if player.mode != LocalPlayer.Mode.WALK or step[0] != "" and at.call().stage != step[0]:
			problems.append("a held key does not stop at '%s': %s" % [step[0], at.call()])
			player._release()
		await _wait(0.5)
	if at.call().state != "loaded" or not at.call().checked or not tail._chalk.visible:
		problems.append("done, it says %s" % [at.call()])
	Engine.time_scale = 1.0
	await _close()
	return "; ".join(problems)


func test_walking() -> String: return ""
func test_doors() -> String: return ""
func test_periscope() -> String: return ""
func test_turn_goes_on() -> String: return ""
func test_sailors_make_way() -> String: return ""
func test_every_control() -> String: return ""
func test_poses() -> String: return ""
func test_looking_at_a_control_picks_it() -> String: return ""


func test_a_bearing_on_something_ashore() -> String:
	await _open()
	var world: SimWorld = Net._world
	var problems := []
	world.shore.landmarks.clear()
	world.shore.landmarks.append(
		{"key": "lighthouse", "kind": "lighthouse", "x": world.boat.x, "y": world.boat.y - 5000.0, "heading": 0.0, "top": 60.0, "told": true, "alert_s": -INF, "next_s": 0.0, "flash_s": -INF, "request": ""})
	var mark: Dictionary = world.shore.landmarks[0]
	for ship: SimShip in world.ships:
		ship.x += 60000.0
	world.environment.daylight = 1.0
	world.environment.visibility_m = 20000.0
	world.command("periscope", {"raise": "attack"})
	await _wait(1.0)
	world.sensors.eye_height = 1.0
	world.sensors.scope = "attack"
	var said := []
	var hear := func(text: String) -> void: said.append(text)
	Net.notice.connect(hear)
	player.mode = LocalPlayer.Mode.PERISCOPE
	for step in 2:
		world.sensors.scope_bearing = world.bearing_to_point(mark.x, mark.y)
		world.sensors.eye_height = 1.0
		ControlTable.mark(Net.snapshot)
		await _wait(0.5)
		world.boat.x += 3000.0
	Net.notice.disconnect(hear)
	player.mode = LocalPlayer.Mode.WALK
	if said.size() != 2 or not said[0].contains("on the lighthouse. Take another") or not said[1].contains("lines cross"):
		problems.append("he is told %s, refused %s" % [said, refusals])
	var marks: Array = Net.snapshot.sea.get("marks", [])
	if marks.size() != 1 or marks[0].lines.size() != 2:
		problems.append("the chart has %s" % [marks])
	await _close()
	return "; ".join(problems)
func test_what_is_seen_at_the_helm_answers() -> String: return ""
