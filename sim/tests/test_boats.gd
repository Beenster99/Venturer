extends RefCounted
## Every class of submarine in data/boats has to work, and each has to be a different boat to handle.

const Shots := preload("res://sim/crew/run_shots.gd")
const CLASSES := ["t_class", "s_class", "u_class", "v_class"]
const ROOMS := ["tube_space", "stowage", "messes", "wardroom", "control_room", "conning_tower", "engine_room", "motor_room", "after_ends"]


func _world(boat: String, changes := {}) -> SimWorld:
	var data: Dictionary = SimData.scenario("first_contact").duplicate(true)
	data.ships = []
	data.traffic = []
	data.merge(changes, true)
	return SimWorld.create("first_contact", {"strays": false, "seed": 3, "scenario_data": data, "boat": boat})


func _run(w: SimWorld, seconds: float) -> void:
	for i in int(seconds / SimClock.TICK):
		w.tick()


func test_the_data_is_complete() -> String:
	for id: String in CLASSES:
		var b := SimData.boat(id)
		if b.compartments.map(func(c: Dictionary) -> String: return c.id) != ROOMS:
			return "%s: compartments" % id
		for pair: Array in b.doors + b.openings:
			if not (pair[0] in ROOMS and pair[1] in ROOMS):
				return "%s: %s leads nowhere" % [id, pair]
		for pair: Array in [["messes", "wardroom"], ["wardroom", "control_room"], ["control_room", "engine_room"], ["engine_room", "motor_room"]]:
			if not (pair in b.doors or pair in b.openings):
				return "%s: no way from %s to %s" % [id, pair[0], pair[1]]
		if SimData.weapon(b.gun.id).is_empty() or SimData.weapon(b.torpedo).is_empty():
			return "%s: weapons" % id
		for t: Dictionary in b.tubes:
			if t.kind == "external" and not b.has("external_torpedo"):
				return "%s: nothing to put in tube %d" % [id, t.id]
		var volume := 0.0
		for c: Dictionary in b.compartments:
			volume += c.volume_t
		if volume < b.displacement_submerged_t * 0.5 or volume > b.displacement_submerged_t * 0.8:
			return "%s: %d t of rooms in a boat of %d t" % [id, volume, b.displacement_submerged_t]
	return ""


func test_each_dives_holds_her_depth_and_comes_up() -> String:
	for id: String in CLASSES:
		var w := _world(id)
		var b := w.boat.spec()
		w.command("surface")
		_run(w, 260.0)
		if not w.boat.surfaced():
			return "%s did not come up" % id
		w.command("telegraph", {"order": "half"})
		_run(w, 200.0)
		w.command("dive")
		var under := 0.0
		while w.boat.surfaced() and under < 200.0:
			_run(w, 1.0)
			under += 1.0
		if under > 75.0:
			return "%s took %d s to go under" % [id, under]
		w.command("depth", {"depth_m": b.test_depth_m - 15.0})
		w.command("telegraph", {"order": "slow"})
		_run(w, 700.0)
		if absf(w.boat.depth - (b.test_depth_m - 15.0)) > 2.0 or w.boat.hull < 0.99:
			return "%s is at %.1f m, hull %.2f" % [id, w.boat.depth, w.boat.hull]
		w.command("depth", {"depth_m": b.periscope_depth_m})
		_run(w, 700.0)
		if absf(w.boat.depth - b.periscope_depth_m) > 1.0:
			return "%s will not keep periscope depth: %.1f m" % [id, w.boat.depth]
	return ""


func test_each_reaches_her_speeds() -> String:
	for id: String in CLASSES:
		var w := _world(id)
		var speeds: Dictionary = w.boat.spec().speeds
		w.command("telegraph", {"order": "full"})
		_run(w, 300.0)
		if absf(w.boat.speed - speeds.submerged.full) > 0.6:
			return "%s makes %.1f knots under water" % [id, w.boat.speed]
		w.command("surface")
		_run(w, 260.0)
		w.command("propulsion", {"mode": "diesel"})
		_run(w, 400.0)
		if absf(w.boat.speed - speeds.surfaced.full) > 0.6:
			return "%s makes %.1f knots on the surface" % [id, w.boat.speed]
	return ""


func test_a_diesel_electric_boat_drives_by_her_motors() -> String:
	var speeds := {}
	for id: String in ["t_class", "u_class"]:
		var w := _world(id)
		w.boat.battery = 0.5
		w.command("surface")
		_run(w, 260.0)
		w.command("propulsion", {"mode": "diesel"})
		w.command("telegraph", {"order": "half"})
		_run(w, 300.0)
		var m: Dictionary = w.snapshot(["machinery"]).machinery
		if m.drive != ("electric" if id == "u_class" else "direct"):
			return "%s says her drive is %s" % [id, m.drive]
		if w.command("engine_clutch", {"side": "port", "in": true}).ok != (id == "t_class"):
			return "%s: wrong about her clutches" % id
		var level := w.boat.battery
		w.command("diesel", {"side": "port", "on": false})
		w.command("main_motor", {"side": "starboard", "mode": "charge"})
		w.command("main_motor", {"side": "port", "mode": "drive"})
		_run(w, 600.0)
		if id == "u_class" and w.boat.battery <= level:
			return "one engine will not charge her while she runs"
		w.command("diesel", {"side": "port", "on": true})
		w.command("propulsion", {"mode": "diesel"})
		w.rooms.cut_power(w, "motor_room")
		w.assist.repair = false
		_run(w, 200.0)
		speeds[id] = w.boat.speed
	return "" if speeds.t_class > 8.0 and speeds.u_class < 2.0 else "without motors: %s" % speeds


func test_motors_left_on_charge_still_use_the_battery() -> String:
	var w := _world("u_class")
	w.command("main_motor", {"side": "port", "mode": "charge"})
	w.command("main_motor", {"side": "starboard", "mode": "charge"})
	w.command("telegraph", {"order": "full"})
	var level := w.boat.battery
	_run(w, 600.0)
	return "" if level - w.boat.battery > 0.1 or w.boat.speed < 1.0 else "full speed for nothing"


func test_every_boat_can_hit() -> String:
	for id: String in CLASSES:
		for stern: bool in [false, true]:
			if stern and id != "s_class" or not stern and id != "u_class":  # the rest differ only in how they handle
				continue
			var seen: Array = []
			for seed_value in range(1, 9):
				var shot := Shots.attack("first_contact", seed_value, 1200.0, 3, 0.0, id, stern)
				if not shot.is_empty() and not shot.alarmed:
					seen.append(shot)
			var what := id + (" astern" if stern else "")
			if seen.size() < 3:
				return "%s: only %d unseen attacks" % [what, seen.size()]
			var sum := Shots.tally(seen)
			if sum.salvo_hit < (0.4 if stern else 0.7) or absf(sum.shown - sum.hit) > 0.45:
				return "%s: %.2f of salvoes hit, one torpedo %.2f against %.2f shown" % [what, sum.salvo_hit, sum.hit, sum.shown]
	return ""


func test_the_angle_belongs_to_one_end() -> String:
	var w := SimWorld.create("first_contact", {"strays": false, "seed": 2, "boat": "s_class"})
	var ship: SimShip = w.ships[0]
	ship.x = w.boat.x - sin(deg_to_rad(w.boat.heading)) * 900.0
	ship.y = w.boat.y - cos(deg_to_rad(w.boat.heading)) * 900.0
	w.sensors._see(w, ship, 0.5)
	w.command("tube_ready", {"tube": 1, "ready": true})
	_run(w, 15.0)
	w.command("solution_target", {"contact": w.sensors.id_for(ship.id)})
	w.fire_control.set_inputs(w, 900.0, w.boat.heading + 90.0, 0.5)
	w.command("solve")
	if w.snapshot(["solution"]).solution.facing != "stern" or absf(w.fire_control.angle) < 150.0:
		return "she lies astern, and the angle is %.0f" % w.fire_control.angle
	return "a bow tube fired on the stern tube's angle" if w.command("fire_on_angle", {"tubes": [1]}).ok else ""


## Whoever is at the engineering station and however she was sent under, a boat in trim stops where she was told to.
func test_a_dive_from_full_ahead_ends_at_the_depth_ordered() -> String:
	for boat: String in SimData.ids("boats"):
		for order: String in ["dive", "crash_dive"]:
			for sailors: bool in [true, false]:
				var w := SimWorld.create("first_contact", {"seed": 1, "boat": boat, "strays": false, "requests": []})
				w.ships.clear()
				w.traffic.clear()
				w.air.setup(w, {})
				var wanted: float = w.boat.spec().test_depth_m - 13.0
				w.command("surface")
				_seconds(w, 300)
				w.command("telegraph", {"order": "full"})
				w.command("assist", {"job": "engines", "on": sailors})
				_seconds(w, 60)
				w.command(order)
				_seconds(w, 25)
				w.command("telegraph", {"order": "slow"})
				w.command("depth", {"depth_m": wanted})
				w.command("silent_running", {"on": true})
				var deepest := 0.0
				for i in 700:
					_seconds(w, 1)
					deepest = maxf(deepest, w.boat.depth)
				if deepest > wanted + 5.0 or w.boat.depth < wanted - 5.0:
					return "%s, %s: %.0f m ordered, went to %.0f and is at %.0f" % [boat, order, wanted, deepest, w.boat.depth]
	return ""


func test_a_q_tank_flooded_by_hand_is_blown_by_hand() -> String:
	var w := SimWorld.create("first_contact", {"seed": 1, "strays": false, "requests": []})
	w.ships.clear()
	w.command("q_tank", {"flood": true})
	w.command("depth", {"depth_m": 40.0})
	_seconds(w, 60)
	if w.boat.q_tank < 1.0:
		return "somebody blew it"
	w.command("q_tank", {"flood": false})
	_seconds(w, 20)
	return "" if w.boat.q_tank == 0.0 else "it would not blow"


func _seconds(w: SimWorld, count: int) -> void:
	for i in count * 5:
		w.tick()
