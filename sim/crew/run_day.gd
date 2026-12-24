extends SceneTree
## Runs whole days with crews of two and three, and reports whether they kept up.
##   godot --headless --script res://sim/crew/run_day.gd -- [crew=2] [seed=1] [runs=1] [hours=24] [scenario=first_contact] [boat=t_class] [mishaps=6]
## Mishaps are small breakdowns dropped in at random, so a quiet day still has something to put right.


func _initialize() -> void:
	var options := {"scenario": "first_contact", "crew": "2", "seed": "1", "runs": "1", "hours": "24", "boat": "t_class", "mishaps": "6"}
	for arg in OS.get_cmdline_user_args():
		if "=" in arg:
			options[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	for i in int(options.runs):
		_day(int(options.seed) + i, int(options.crew), float(options.hours), options.boat, int(options.mishaps), options.scenario)
	quit()


func _day(seed_value: int, count: int, hours: float, boat: String, mishaps: int, scenario: String) -> void:
	var options := {"seed": seed_value, "boat": boat}
	var trial := "res://sim/tests/situations/%s.json" % scenario
	if FileAccess.file_exists(trial):
		options.scenario_data = JSON.parse_string(FileAccess.get_file_as_string(trial))
	var world := SimWorld.create(scenario, options)
	for id in [1, 2, 3]:
		world.tubes.tube(id).state = "empty"
	var crew := SimDayCrew.new(world, count)
	var hand := SimStandIn.new(world, ["sensors"])
	var luck := RandomNumberGenerator.new()
	luck.seed = seed_value * 7919
	var due: Array = []
	for i in mishaps:
		due.append(luck.randf_range(1800.0, hours * 3600.0 - 3600.0))
	due.sort()
	while world.outcome.is_empty() and world.clock.time_s() < hours * 3600.0:
		for i in 5:
			world.tick()
		if not due.is_empty() and world.clock.time_s() > due[0]:
			due.pop_front()
			_mishap(world, luck)
		crew.step()
		hand.step()
	_report(world, crew, count, seed_value)


func _mishap(world: SimWorld, luck: RandomNumberGenerator) -> void:
	var rooms: Array = world.boat.compartments.keys()
	var room: String = rooms[luck.randi() % rooms.size()]
	match luck.randi() % 4:
		0: world.rooms.ignite(world, ["engine_room", "motor_room", "messes"][luck.randi() % 3], 0.12)
		1: world.boat.compartments[room].leak = 0.03
		2: world.rooms.cut_power(world, room)
		3:
			var gear: Array = world.boat.equipment.keys()
			world.boat.wear(world, gear[luck.randi() % gear.size()], 0.7)


func _report(world: SimWorld, crew: SimDayCrew, count: int, seed_value: int) -> void:
	crew.waits.sort()
	var busy: Array = crew.people.map(func(p: Dictionary) -> String: return "%d%%" % roundi(p.worked_s / world.clock.time_s() * 100.0))
	var typical: float = crew.waits[crew.waits.size() / 2] if not crew.waits.is_empty() else 0.0
	var worst: float = crew.waits[int(crew.waits.size() * 0.95)] if not crew.waits.is_empty() else 0.0
	print("DAY seed %d crew %d: %.1f h%s | busy %s | urgent jobs %d, waited %.0f s typically, %.0f s at worst (95%%) | lowest battery %.2f air %.2f hp air %.2f | end battery %.2f hull %.2f | charging %.1f h | tubes loaded %d | contacts %d" % [
		seed_value, count, world.clock.time_s() / 3600.0, " LOST: " + world.boat.lost_reason if not world.boat.alive else "", " ".join(busy), crew.waits.size(), typical, worst,
		crew.lowest.battery, crew.lowest.air, crew.lowest.hp_air, world.boat.battery, world.boat.hull, crew.charged_h, world.tubes.loaded_tubes().size(), world.sensors.contacts.size()])
	print("  done %s" % [crew.done])
	print("  longest wait, s %s" % [crew.longest_wait])
	if not crew.jobs.is_empty() or not crew.problems.is_empty():
		print("  left over %s %s" % [crew.jobs.keys(), crew.problems])
