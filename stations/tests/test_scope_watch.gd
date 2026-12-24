extends "res://stations/tests/test_stations.gd"
## A player alone marks a ship and leaves the periscope up: a sailor keeps it on her while they work the board.


func test_sailor_keeps_her_in_sight() -> String:
	await _open()
	var world: SimWorld = Net._world
	var ship: SimShip = world.ships[0]
	ship.x = world.boat.x + 1500.0
	ship.y = world.boat.y + 2500.0
	var bearing := SimUnits.bearing(1500.0, 2500.0)
	Net.set_station("attack")
	Net.send_command("periscope", {"raise": "attack"})
	Net.send_command("periscope_train", {"bearing_deg": bearing})
	Engine.time_scale = 6.0
	for i in 60:
		await _wait(1.0)
		if Net.snapshot.periscope.on_contact != null:
			break
	ControlTable.mark(Net.snapshot)
	await _wait(1.0)
	var target: Variant = Net.snapshot.solution.contact
	var start: float = Net.snapshot.periscope.bearing_deg
	# She draws across the sea far enough to leave the glass if nobody turns it.
	for i in 40:
		ship.x -= 45.0
		await _wait(1.0)
	var scope: Dictionary = Net.snapshot.periscope
	var turned := absf(wrapf(scope.bearing_deg - start, -180.0, 180.0))
	Net.send_command("periscope", {"raise": "none"})
	await _wait(12.0)
	var down: bool = not Net.snapshot.periscope.usable
	Engine.time_scale = 1.0
	await _close()
	if target == null:
		return "she was never marked"
	if scope.on_contact != target or turned < 20.0:
		return "the periscope turned %.0f degrees and is on %s, not %s" % [turned, scope.on_contact, target]
	return "" if down else "the sailor would not let the periscope go down"


func test_every_control() -> String:
	return ""


func test_walking() -> String:
	return ""


func test_periscope() -> String:
	return ""
