extends RefCounted
## The valves the engines breathe through, how the battery is grouped, and the gas it gives off.


func _world(battery := 0.7) -> SimWorld:
	var data: Dictionary = SimData.scenario("first_contact").duplicate(true)
	data.ships = []
	data.traffic = []
	var w := SimWorld.create("first_contact", {"strays": false, "seed": 3, "scenario_data": data})
	w.boat.battery = battery
	return w


func _run(w: SimWorld, seconds: float) -> void:
	for i in int(seconds / SimClock.TICK):
		w.tick()


func _on_diesels(w: SimWorld) -> void:
	w.command("surface")
	_run(w, 260.0)
	w.command("propulsion", {"mode": "diesel_charge"})
	w.command("telegraph", {"order": "slow"})
	_run(w, 60.0)


func _seconds_to_dive(w: SimWorld) -> float:
	var from := w.clock.time_s()
	w.command("dive")
	while w.boat.surfaced() and w.clock.time_s() - from < 200.0:
		w.tick()
	return w.clock.time_s() - from


func test_sailors_shut_the_valves_before_the_vents_open() -> String:
	var running := _world()
	_on_diesels(running)
	if running.machinery.open_valves() != 3:
		return "%d valves open with both engines running" % running.machinery.open_valves()
	var slow := _seconds_to_dive(running)
	_run(running, 60.0)
	if running.machinery.open_valves() > 0 or running.boat.compartments.engine_room.water > 0.0:
		return "she dived with a valve open"
	var ready := _world()
	_on_diesels(ready)
	ready.command("propulsion", {"mode": "motor"})
	_run(ready, 20.0)
	var quick := _seconds_to_dive(ready)
	return "" if slow - quick > 3.0 and slow - quick < 12.0 else "%.0f s from diesels, %.0f s from motors" % [slow, quick]


func test_a_valve_left_open_floods_the_engine_room() -> String:
	var w := _world()
	_on_diesels(w)
	w.assist.engines = false
	_seconds_to_dive(w)
	_run(w, 30.0)
	var wet: float = w.boat.compartments.engine_room.water
	if wet < 0.5 or wet > 8.0:
		return "%.1f t came in before a sailor shut them" % wet
	return "" if w.machinery.open_valves() == 0 and w.boat.alive else "nobody shut them"


func test_engines_breathe_through_the_tower() -> String:
	var w := _world()
	_on_diesels(w)
	w.command("door", {"door": "conning_tower_bridge", "shut": false})
	w.command("engine_valve", {"valve": "induction", "open": false})
	w.boat.compartments.wardroom.smoke = 0.8
	_run(w, 60.0)
	if w.machinery.diesels_running() != 2 or not w.snapshot(["machinery"]).machinery.by_tower:
		return "she should run on air from the bridge hatch"
	if w.boat.compartments.wardroom.smoke > 0.1:
		return "the draught did not clear the smoke"
	w.command("door", {"door": "conning_tower_bridge", "shut": true})
	_run(w, 3.0)
	if w.machinery.diesels_running() > 0:
		return "the engines run on nothing"
	w.command("engine_valve", {"valve": "induction", "open": true})
	w.command("propulsion", {"mode": "diesel"})
	_run(w, 60.0)
	return "" if w.machinery.diesels_running() == 2 else "they will not start again"


func test_grouping() -> String:
	var w := _world(0.9)
	w.command("telegraph", {"order": "slow"})
	_run(w, 120.0)
	var thrifty := w.boat.battery_load
	w.command("battery_group", {"to": "up"})
	_run(w, 120.0)
	if w.battery.grouping != "up" or w.boat.battery_load < thrifty * 1.1:
		return "grouped up at slow speed costs nothing"
	var speeds: Array = []
	for ready: bool in [true, false]:
		var s := _world(0.9)
		s.command("telegraph", {"order": "slow"})
		_run(s, 60.0)
		if ready:
			s.command("battery_group", {"to": "up"})
			_run(s, 60.0)
		s.command("telegraph", {"order": "full"})
		_run(s, 20.0)
		speeds.append(s.boat.speed)
		_run(s, 280.0)
		if s.boat.speed < 8.4:
			return "full ahead gives %.1f knots" % s.boat.speed
		s.command("battery_group", {"to": "down"})
		_run(s, 200.0)
		if s.boat.speed > 6.0 or not s.advice.warnings.has("grouped_down"):
			return "%.1f knots grouped down, and nobody is told" % s.boat.speed
	return "" if speeds[0] > speeds[1] + 0.8 else "being ready gains nothing: %s" % [speeds]


func test_gas_from_a_full_charge() -> String:
	var left := {}
	for fans: bool in [true, false]:
		var w := _world(0.93)
		_on_diesels(w)
		for i in 90:
			w.command("battery_fans", {"on": fans})
			w.boat.battery = 0.95
			_run(w, 60.0)
		left[fans] = w.battery.gas
		if not fans:
			if not w.advice.warnings.has("battery_gas"):
				return "gas at %.2f and no warning" % w.battery.gas
			w.boat.hull = 1.0
			for i in 60:
				w.battery.spark(w, 1.0)
			if w.boat.hull > 0.97 or w.boat.compartments.messes.fire <= 0.0:
				return "it did not go off"
			w.command("dive")
			_run(w, 120.0)
			w.command("battery_fans", {"on": true})
			w.battery.gas = 0.6
			_run(w, 5.0)
			if not w.boat.noise_causes.any(func(c: Dictionary) -> bool: return c.id == "battery_fans"):
				return "nobody can hear the fans"
			_run(w, 900.0)
			if w.battery.gas > 0.2:
				return "the fans do not clear it: %.2f" % w.battery.gas
	return "" if left[true] < 0.45 and left[false] > left[true] + 0.3 else "gas %s" % left
