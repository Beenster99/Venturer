extends "res://stations/tests/test_stations.gd"
## A player at the guns: he takes one, trains it, sets the range, loads, fires, corrects from the splash, and leaves it.


func _steer_to(gunner: Gunner, bearing: float, high: float, seconds: float) -> void:
	for i in int(seconds / 0.05):
		if not gunner.is_at_one():
			return
		var off := SimUnits.wrap180(bearing - Net._world.boat.heading - gunner._train_to)
		var up := high - gunner._elevation_to
		var fine: float = 0.055 * Gunner.FOV[gunner.gun][int(gunner.zoomed)] / 48.0
		gunner.steer(clampf(off, -3.0, 3.0) / fine, clampf(up, -3.0, 3.0) / fine)
		await _wait(0.05)


func _surface(world: SimWorld) -> void:
	world.command("surface")
	for i in int(300.0 / SimClock.TICK):
		world.tick()
	world.command("telegraph", {"order": "stop"})


func _target(world: SimWorld, away: float) -> SimShip:
	for other: SimShip in world.ships:      # nobody else near, to shoot back or ram
		other.x += 40000.0
	for ship: SimShip in world.ships:
		if ship.spec().displacement_t > 1500.0:
			ship.x = world.boat.x + away
			ship.y = world.boat.y
			ship.heading = 0.0
			ship.speed = 0.0
			return ship
	return null


func test_a_player_works_the_deck_gun() -> String:
	await _open()
	var world: SimWorld = Net._world
	_surface(world)
	var problems := []
	await _wait(0.5)
	var gunner := player.gunner
	gunner.take("deck")
	player._go(LocalPlayer.Mode.GUN)
	await _wait(0.6)
	if Gunner.holder("deck") != Net.local_peer_id():
		await _close()
		return "he did not get the gun: %s" % [refusals]
	var ship := _target(world, 1500.0)
	if ship == null:
		await _close()
		return "there is no ship to fire at"
	var spots := []
	var watch := func(e: Dictionary) -> void:
		if e.type == "shell_fall":
			spots.append(e)
	Net.sim_event.connect(watch)
	gunner.range_m = 1500.0
	Engine.time_scale = 4.0
	for shot in 6:
		ship.speed = 0.0
		await _steer_to(gunner, world.bearing_to(ship), 0.0, 4.0)
		if not gunner.is_at_one():
			problems.append("he lost the gun before shot %d: %s, depth %.1f" % [shot, Gunner.state("deck"), world.boat.depth])
			break
		if shot == 0 and absf(gunner.train - Gunner.state("deck").train_deg) > 2.0:
			problems.append("the sight shows %.1f degrees and the gun points %.1f" % [gunner.train, Gunner.state("deck").train_deg])
		gunner.press()          # empty: he loads her
		gunner.release()
		for i in 100:
			if Gunner.state("deck").loaded:
				break
			await _wait(0.5)
		gunner.press()
		gunner.release()
		await _wait(0.4)
		if gunner.lands_in <= 0.0 and spots.size() <= shot:
			problems.append("shot %d did not go off" % shot)
		await _wait(6.0)
	Engine.time_scale = 1.0
	Net.sim_event.disconnect(watch)
	print("    fell: ", spots.map(func(e: Dictionary) -> String: return "%s at %.0f m" % [e.fall, e.range_m]))
	if spots.size() < 6:
		problems.append("only %d of 6 shells came down" % spots.size())
	for e: Dictionary in spots:
		if absf(e.range_m - 1500.0) > 450.0:
			problems.append("set to 1500 m, she shot to %.0f" % e.range_m)
	if spots.filter(func(e: Dictionary) -> bool: return e.fall == "wide").size() > 1:
		problems.append("shells fell wide with the cross on her")
	player.leave_station()
	await _wait(0.5)
	if Gunner.holder("deck") != 0 or player.mode != LocalPlayer.Mode.WALK:
		problems.append("he did not leave the gun")
	await _close()
	return "; ".join(problems + refusals.map(func(r: Array) -> String: return "refused: %s" % [r]))


## With somebody at it a gun stays on its aim while the boat rolls; left alone it goes with her.
func test_a_held_gun_keeps_its_aim_on_a_rolling_boat() -> String:
	var hull := Node3D.new()
	var gun := Node3D.new()
	var elevate := Node3D.new()
	elevate.name = "elevate"
	(Engine.get_main_loop() as SceneTree).root.add_child(hull)
	hull.add_child(gun)
	gun.add_child(elevate)
	hull.rotation = Vector3(deg_to_rad(4.0), deg_to_rad(-30.0), deg_to_rad(12.0))
	var mount := GunMount.new()
	mount.id = "light"
	mount.node = gun
	mount._elevate = elevate
	var problem := ""
	for aim: Vector2 in [Vector2(90, 0), Vector2(-120, 20), Vector2(0, 5)]:
		mount.lay(aim.x, aim.y, true)
		var points := -elevate.global_basis.z
		var want := Basis(Vector3.UP, deg_to_rad(-30.0 - aim.x)) * Basis(Vector3.RIGHT, deg_to_rad(aim.y)) * Vector3.FORWARD
		if rad_to_deg(points.angle_to(want)) > 0.2:
			problem = "held on %s it points %.1f degrees off while she rolls" % [aim, rad_to_deg(points.angle_to(want))]
		mount.lay(aim.x, aim.y)
		if absf(gun.rotation.y + deg_to_rad(aim.x)) > 0.001 and absf(absf(gun.rotation.y + deg_to_rad(aim.x)) - TAU) > 0.001:
			problem = "left alone it does not go with the boat"
	hull.free()
	return problem


## Every shot is one kick that can be seen, the light gun's at its weapon's own rate, on the guns all four boats carry.
func test_the_guns_kick() -> String:
	var problems := []
	var fx := SeaFx.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(fx)
	for boat: String in ["t_class", "s_class", "u_class", "v_class"]:
		var hull := BoatView.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(hull)
		hull.setup(boat, fx)
		for id: String in ["deck", "light"]:
			var mount := GunMount.of(hull.inside, id)
			if mount == null or mount._elevate == null or id == "deck" and mount._recoil == null:
				problems.append("%s: the %s gun has no barrel that moves" % [boat, id])
				continue
			var weapon := "oerlikon_20mm" if hull.model.top_gun_stays() else "vickers_k"
			var state := {"firing": id == "light", "weapon": weapon, "in_drum": 1}
			var barrel := mount._recoil if mount._recoil != null else mount._elevate
			var from := barrel.position.z
			var back := 0.0
			var jump := 0.0
			var rounds := 0
			if id == "deck":
				mount.fired()
			for i in 120:
				mount.lay(0.0, 0.0)
				rounds += mount.step(1.0 / 60.0, state)
				back = maxf(back, barrel.position.z - from)
				jump = maxf(jump, rad_to_deg(mount._elevate.rotation.x))
			if back < (0.25 if id == "deck" else 0.02) or jump < 0.2:
				problems.append("%s: the %s gun runs back %.3f m and jumps %.2f degrees" % [boat, id, back, jump])
			var due: float = SimData.weapon(weapon).rate_per_min / 30.0
			if id == "light" and absf(rounds - due) > 1.5:
				problems.append("%s: %d kicks in two seconds for %.0f rounds" % [boat, rounds, due])
			state.firing = false
			for i in 60:
				mount.lay(0.0, 0.0)
				mount.step(1.0 / 60.0, state)
			if absf(barrel.position.z - from) > 0.001 or absf(mount._elevate.rotation.x) > 0.001:
				problems.append("%s: the %s gun does not come back to rest" % [boat, id])
		hull.free()
	fx.free()
	return "; ".join(problems)


func test_a_player_works_the_light_gun() -> String:
	await _open()
	var world: SimWorld = Net._world
	_surface(world)
	var problems := []
	await _wait(0.5)
	var gunner := player.gunner
	gunner.take("light")
	player._go(LocalPlayer.Mode.GUN)
	await _wait(0.6)
	await _steer_to(gunner, world.boat.heading + 120.0, 30.0, 3.0)
	if absf(Gunner.state("light").train_deg - 120.0) > 2.0 or absf(Gunner.state("light").elevation_deg - 30.0) > 2.0:
		problems.append("laid on 120 and 30, she points %.0f and %.0f" % [Gunner.state("light").train_deg, Gunner.state("light").elevation_deg])
	var before: int = Gunner.state("light").rounds
	gunner.press()
	await _wait(1.5)
	if not Gunner.state("light").firing:
		problems.append("she does not fire")
	gunner.release()
	await _wait(0.4)
	if Gunner.state("light").firing or Gunner.state("light").rounds >= before:
		problems.append("she does not stop, or used nothing")
	world.gunnery.in_drum = 0
	Engine.time_scale = 4.0
	await _wait(12.0)
	if Gunner.state("light").in_drum <= 0:
		problems.append("the drum was not changed")
	# She dives, and he comes away from the gun by himself.
	world.command("crash_dive")
	await _wait(8.0)
	Engine.time_scale = 1.0
	if gunner.is_at_one() or player.mode == LocalPlayer.Mode.GUN:
		problems.append("he is still at the gun of a diving boat")
	await _close()
	return "; ".join(problems)


func test_every_control() -> String:
	return ""


func test_walking() -> String:
	return ""


func test_periscope() -> String:
	return ""


func test_poses() -> String:
	return ""
