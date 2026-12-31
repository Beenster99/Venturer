extends RefCounted
## Stage 2: the route, the machinery, loading by hand, and trouble that spreads between compartments.


func _world() -> SimWorld:
	var data: Dictionary = SimData.scenario("first_contact").duplicate(true)
	data.ships = []
	data.traffic = []
	return SimWorld.create("first_contact", {"strays": false, "seed": 3, "scenario_data": data})


func _run(w: SimWorld, seconds: float) -> void:
	for i in int(seconds / SimClock.TICK):
		w.tick()


func _surface(w: SimWorld) -> void:
	w.command("surface")
	_run(w, 240.0)


func test_follows_a_route_and_stops_at_the_end() -> String:
	var w := _world()
	var seen: Array = []
	w.event_raised.connect(func(e: Dictionary) -> void:
		if e.type == "waypoint_reached":
			seen.append(e.last))
	w.command("telegraph", {"order": "half"})
	if w.command("route_follow", {"on": true}).ok:
		return "followed a route that is not there"
	w.command("route_set", {"points": [0, 1500, 1500, 1500]})
	w.command("route_follow", {"on": true})
	_run(w, 1500.0)
	if seen != [false, true]:
		return "reached %s" % [seen]
	w.command("route_set", {"points": [0, 0]})
	w.command("route_follow", {"on": true})
	w.command("helm", {"heading_deg": 90.0})
	var r: Dictionary = w.snapshot(["route"]).route
	if r.following or r.points.size() != 1:
		return "a helm order should stop following and keep the route"
	w.command("route_set", {"points": []})
	return "" if w.route.points.is_empty() and not w.command("route_set", {"points": [1, 2, 3]}).ok else "odd list accepted"


func test_two_players_can_change_the_route_at_once() -> String:
	var w := _world()
	w.command("route_set", {"points": [0, 3000, 2000, 3000]})
	w.command("route_follow", {"on": true})
	# One moves the second point while another adds a third and a fourth.
	var orders := [["route_move", {"x": 2010.0, "y": 2990.0, "to_x": 2500.0, "to_y": 3500.0}], ["route_add", {"x": 4000.0, "y": 0.0}], ["route_add", {"x": 5000.0, "y": 0.0}], ["route_remove", {"x": 4000.0, "y": 0.0}]]
	for i in orders.size():
		if not w.command(orders[i][0], orders[i][1], 1 + i % 2).ok:
			return "%s was refused" % orders[i][0]
	if w.route.points != [[0.0, 3000.0], [2500.0, 3500.0], [5000.0, 0.0]] or not w.route.following:
		return "the route became %s" % [w.route.points]
	for order: String in ["route_move", "route_remove"]:
		var late := w.command(order, {"x": 2000.0, "y": 3000.0}.merged({"to_x": 0.0, "to_y": 0.0} if order == "route_move" else {}), 2)
		if late.ok or late.reason != "Somebody has moved that point.":
			return "%s found a point that has gone" % order
	for i in 9:
		w.command("route_add", {"x": 100.0 * i, "y": 9000.0})
	if w.command("route_add", {"x": 0.0, "y": 0.0}).ok or w.route.points.size() != 12:
		return "%d points on the route" % w.route.points.size()
	while not w.route.points.is_empty():
		w.command("route_remove", {"x": w.route.points[0][0], "y": w.route.points[0][1]})
	return "" if not w.route.following else "following a route that is not there"


func test_engines_worked_by_hand_charge_and_drive() -> String:
	var w := _world()
	w.boat.battery = 0.4
	if w.command("diesel", {"side": "port", "on": true}).ok:
		return "a diesel started under water"
	_surface(w)
	w.command("diesel", {"side": "port", "on": true})
	w.command("engine_clutch", {"side": "port", "in": true})
	w.command("main_motor", {"side": "port", "mode": "charge"})
	w.command("main_motor", {"side": "starboard", "mode": "off"})
	w.command("telegraph", {"order": "half"})
	_run(w, 200.0)
	var before := w.boat.battery
	var one := w.boat.speed
	_run(w, 600.0)
	if w.boat.battery <= before or w.snapshot(["machinery"]).machinery.charge_per_h <= 0.0:
		return "no charge from the port engine"
	w.command("propulsion", {"mode": "diesel"})
	_run(w, 300.0)
	if w.boat.speed < one + 2.0:
		return "two shafts gave %.1f knots against %.1f on one" % [w.boat.speed, one]
	w.command("dive")
	_run(w, 120.0)
	return "" if w.machinery.diesels_running() == 0 and w.boat.speed > 3.0 else "the diesels ran on under water"


## The sailors take their nine minutes. Players who work at it are done in well under half a minute, with or without them.
func test_a_tube_needs_hands() -> String:
	var times: Array = []
	for hands in [0, 1, 2]:
		var w := _world()
		w.tubes.tube(1).state = "empty"
		w.command("assist", {"job": "tubes", "on": hands == 0})
		w.command("tube_load", {"tube": 1})
		_run(w, 30.0)
		if hands > 0 and w.tubes.tube(1).progress > 0.0:
			return "it loaded itself"
		var t := 0
		while w.tubes.tube(1).state == "loading" and t < 3000:
			for player in hands:
				w.command("tube_work", {"tube": 1, "stage": w.tubes.stage_of(w.tubes.tube(1))}, player + 1)
			_run(w, 1.0)
			t += 1
		times.append(t)
	return "" if times[0] > 400 and times[0] < 700 and times[1] < 25 and times[2] < times[1] else "took %s seconds" % [times]


## Four to eight turns of the spanner for a usual leak, twelve for the worst there is.
func test_a_leak_is_tightened_stroke_by_stroke() -> String:
	var took := []
	for size: float in [0.02, 0.05, 0.08, 0.25]:
		var w := _world()
		w.assist.repair = false
		w.boat.compartments.motor_room.leak = size
		var strokes := 0
		while w.boat.compartments.motor_room.leak > 0.0 and strokes < 30:
			w.command("tighten", {"compartment": "motor_room"})
			w.command("tighten", {"compartment": "motor_room"})   # one heave at a time
			strokes += 1
			_run(w, 0.8)
		if not w.command("tighten", {"compartment": "motor_room"}).ok:
			return "a turn too many is refused"
		_run(w, 5.0)
		if w.command("tighten", {"compartment": "motor_room"}).ok:
			return "tightened what does not leak"
		took.append(strokes)
	return "" if took[0] >= 4 and took[2] <= 8 and took[3] >= 11 and took[3] <= 12 else "took %s" % [took]


func test_a_player_with_an_extinguisher() -> String:
	var took := []
	for size: float in [0.15, 0.95]:
		var w := _world()
		w.assist.repair = false
		w.command("silent_running", {"on": true})
		w.boat.compartments.motor_room.fire = size
		var seconds := 0
		while w.boat.compartments.motor_room.fire > 0.0 and seconds < 60:
			w.command("lend_hand", {"target": "motor_room"})
			_run(w, 1.0)
			seconds += 1
		took.append(seconds)
	return "" if took[0] >= 6 and took[0] <= 10 and took[1] >= 12 and took[1] <= 17 else "took %s seconds" % [took]


func test_fire_is_held_by_doors_and_put_out_by_hands() -> String:
	var w := _world()
	w.assist.repair = false
	w.rooms.ignite(w, "motor_room", 0.2)
	_run(w, 240.0)
	var c: Dictionary = w.boat.compartments.motor_room
	if c.fire <= 0.2 or w.boat.compartments.engine_room.smoke <= 0.0 or c.power:
		return "the fire did not spread smoke or trip the breaker: %s" % [c]
	for id in w.rooms.doors:
		w.command("door", {"door": id, "shut": true})
	var held: float = w.boat.compartments.after_ends.smoke
	_run(w, 60.0)
	if w.boat.compartments.after_ends.smoke > held + 0.001:
		return "smoke went through a shut door"
	w.command("repair", {"target": "motor_room", "teams": 3})
	_run(w, 400.0)
	if c.fire > 0.0:
		return "three parties could not put it out"
	return "" if w.command("breaker", {"compartment": "motor_room", "on": true}).ok and w.boat.powered("motors") else "no power after the fire"


func test_a_flood_stays_where_the_doors_are_shut() -> String:
	var spread: Array = []
	for shut in [false, true]:
		var w := _world()
		w.assist.repair = false
		for id in w.rooms.doors:
			w.rooms.doors[id].shut = shut
		w.boat.compartments.stowage.water = 60.0
		_run(w, 120.0)
		spread.append(w.boat.compartments.tube_space.water)
	return "" if spread[0] > 5.0 and spread[1] == 0.0 else "water in the tube space: %s" % [spread]


func test_whole_boat_survives_a_save() -> String:
	var w := _world()
	w.rooms.ignite(w, "engine_room", 0.2)
	w.command("route_set", {"points": [500, 4000]})
	w.command("route_follow", {"on": true})
	w.command("door", {"door": "stowage_messes", "shut": true})
	_run(w, 60.0)
	var again := SimWorld.from_save(bytes_to_var(var_to_bytes(w.save_state())))
	_run(w, 200.0)
	_run(again, 200.0)
	return "" if str(w.snapshot()) == str(again.snapshot()) else "the saved copy went its own way"


func test_crews_of_two_and_three_keep_up() -> String:
	for count in [2, 3]:
		var w := SimWorld.create("training", {"seed": 5})
		w.rooms.ignite(w, "messes", 0.12)
		w.boat.compartments.stowage.leak = 0.03
		w.tubes.tube(1).state = "empty"
		var crew := SimDayCrew.new(w, count)
		for i in 3600:
			for n in 5:
				w.tick()
			crew.step()
		if w.boat.compartments.messes.fire > 0.0 or w.boat.compartments.stowage.leak > 0.0:
			return "%d players left a fire or a leak for an hour" % count
		if w.tubes.tube(1).state == "empty":
			return "%d players never got round to loading" % count
		if not crew.problems.is_empty():
			return "%d players got stuck: %s" % [count, crew.problems]
	return ""


func test_an_empty_air_bottle_does_not_trap_her() -> String:
	for air: float in [1.0, 0.0]:
		var w := _world()
		w.command("depth", {"depth_m": 45.0})
		for i in 5 * 500:
			w.tick()
		w.boat.hp_air = air
		w.command("silent_running", {"on": false})
		var answer := w.command("surface")
		if not answer.ok:
			return "refused with %s air: %s" % [air, answer.reason]
		for i in 5 * 900:
			w.tick()
		if not w.boat.surfaced() or w.boat.main_ballast > 0.0:
			return "with %s air she is still at %.1f m, ballast %.2f" % [air, w.boat.depth, w.boat.main_ballast]
		if air - w.boat.hp_air > 0.12:
			return "surfacing cost %.2f of the air" % (air - w.boat.hp_air)
	return ""


func test_the_bridge_hatch_opens_only_on_top() -> String:
	var w := _world()
	var order := {"door": "conning_tower_bridge", "shut": false}
	if w.snapshot().damage.doors.conning_tower_bridge != true or w.command("door", order).ok:
		return "the hatch opened under water"
	_surface(w)
	if not w.command("door", order).ok or w.snapshot().damage.doors.conning_tower_bridge:
		return "the hatch stayed shut on the surface"
	w.command("dive")
	_run(w, 60.0)
	return "" if w.snapshot().damage.doors.conning_tower_bridge else "she dived with the hatch open"


func test_a_forgotten_hatch_floods_the_tower() -> String:
	var w := _world()
	_surface(w)
	w.command("door", {"door": "conning_tower_bridge", "shut": false})
	w.command("door", {"door": "control_room_conning_tower", "shut": true})
	w.command("assist", {"job": "repair", "on": false})
	w.command("klaxon")
	_run(w, 120.0)
	var tower: float = w.boat.compartments.conning_tower.water
	if tower < 8.0:
		return "only %.1f t came down an open hatch" % tower
	if w.boat.compartments.control_room.water > 0.1:
		return "the lower hatch did not hold"
	return "" if w.command("klaxon").ok == false else "the klaxon answered under water"


func test_binoculars_find_a_ship_sooner() -> String:
	var waited := {true: 0, false: 0}
	for helped: bool in waited:
		for seed_value in range(1, 9):
			var w := SimWorld.create("training", {"seed": seed_value})
			_surface(w)
			w.sensors.contacts.clear()
			var ship: SimShip = w.ships[0]
			ship.x = w.boat.x
			ship.y = w.boat.y + 5000.0
			while w.sensors.contact_for(ship.id).get("last_sight_s", -1.0) < 0.0 and waited[helped] < 2000:
				if helped:
					w.command("look_out", {"bearing_deg": w.bearing_to(ship)})
				_run(w, 1.0)
				waited[helped] += 1
	return "" if waited[true] < waited[false] * 0.7 else "it took %d s with binoculars and %d s without" % [waited[true], waited[false]]


## Stopped under water she settles on the bottom. An order must bring her off again, with air to blow or without.
func test_she_comes_off_the_bottom_when_told() -> String:
	for order: String in ["surface", "periscope_depth", "surface without air"]:
		var w := _world()
		w.seabed.depth_m = 45.0
		w.seabed.relief_m = 0.0
		w.seabed.slope_m_per_km = 0.0
		w.terrain = SimTerrain.new(w.seabed, 1)
		w.command("telegraph", {"order": "stop"})
		w.boat.speed = 0.0
		w.boat.depth = 45.0
		_run(w, 60.0)
		if not w.boat.bottomed:
			return "she is not on the bottom but at %.0f m" % w.boat.depth
		if order == "surface without air":
			w.boat.hp_air = 0.0
		w.command("telegraph", {"order": "slow"})
		w.command(order.get_slice(" ", 0))
		_run(w, 900.0)
		if absf(w.boat.depth - w.boat.depth_order) > 2.0:
			return "%s: still at %.0f m after a quarter of an hour" % [order, w.boat.depth]
	return ""


## Going astern turns the work of the planes round, and the men on them know it.
func test_she_keeps_her_depth_going_astern() -> String:
	var data: Dictionary = SimData.scenario("first_contact").duplicate(true)
	data.ships = []
	data.traffic = []
	var w := SimWorld.create("first_contact", {"seed": 3, "strays": false, "scenario_data": data})
	w.command("depth", {"depth_m": 30.0})
	_run(w, 500.0)
	w.command("telegraph", {"order": "slow_astern"})
	_run(w, 900.0)
	if absf(w.boat.depth - 30.0) > 5.0:
		return "at %.0f m going astern at 30" % w.boat.depth
	w.command("surface")
	_run(w, 500.0)
	return "" if w.boat.surfaced() else "told to surface going astern, she is at %.0f m" % w.boat.depth


## With no way on her the planes do nothing. The pump holds her near her depth, and she still comes up when told.
func test_a_stopped_boat_holds_her_depth_and_can_surface() -> String:
	for boat: String in SimData.ids("boats"):
		var data: Dictionary = SimData.scenario("first_contact").duplicate(true)
		data.ships = []
		data.traffic = []
		var w := SimWorld.create("first_contact", {"seed": 3, "boat": boat, "strays": false, "scenario_data": data})
		w.command("depth", {"depth_m": 30.0})
		_run(w, 500.0)
		w.command("telegraph", {"order": "stop"})
		for i in 6:
			_run(w, 600.0)
			if absf(w.boat.depth - 30.0) > 8.0:
				return "%s: at %.0f m after %d minutes stopped at 30" % [boat, w.boat.depth, (i + 1) * 10]
		w.command("surface")
		w.command("telegraph", {"order": "stop"})
		_run(w, 400.0)
		if not w.boat.surfaced():
			return "%s: told to surface and stop, she lies at %.0f m" % [boat, w.boat.depth]
	return ""


## Running on to a rising bottom is a mistake that costs something, not the boat.
func test_touching_the_bottom_does_not_break_her_up() -> String:
	for order: String in ["slow", "half", "full"]:
		var data: Dictionary = SimData.scenario("first_contact").duplicate(true)
		data.ships = []
		data.traffic = []
		data.seabed = {"depth_m": 45, "relief_m": 6, "least_m": 30}
		var w := SimWorld.create("first_contact", {"seed": 3, "strays": false, "scenario_data": data})
		var bottom := w.chart_depth(w.boat.x, w.boat.y)
		w.boat.depth = bottom - 1.0
		w.command("depth", {"depth_m": bottom + 20.0})
		w.command("telegraph", {"order": order})
		w.boat.speed = w.boat.speed_for(order)
		var hull := w.boat.hull
		_run(w, 120.0)
		if not w.boat.alive or w.boat.hull < hull - 0.4:
			return "%s: hull %.2f from %.2f" % [order, w.boat.hull, hull]
	return ""


## A crew that only sits there is not left to drown by its own sailors.
func test_sailors_see_to_what_nobody_has_ordered() -> String:
	var w := _world()
	w.command("silent_running", {"on": true})
	w.command("depth", {"depth_m": 60.0})
	_run(w, 200.0)
	w.boat.compartments.engine_room.leak = 0.05
	w.boat.compartments.engine_room.water = 8.0
	_run(w, 30.0)
	if w.boat.compartments.engine_room.teams > 0 or w.boat.compartments.engine_room.pump:
		return "they did not wait for an order"
	_run(w, 30.0)
	if w.boat.compartments.engine_room.teams == 0 or not w.boat.compartments.engine_room.pump:
		return "nobody went to the leak"
	w.command("bilge_pump", {"compartment": "engine_room", "on": false})
	w.command("repair", {"target": "engine_room", "teams": 0})
	_run(w, 120.0)
	return "" if w.boat.compartments.engine_room.teams == 0 and not w.boat.compartments.engine_room.pump else "they went back though called off"


func test_a_falling_boat_is_caught() -> String:
	var w := _world()
	w.terrain = SimTerrain.new({"depth_m": 600.0, "relief_m": 0.0}, 1)
	w.command("silent_running", {"on": true})
	w.command("telegraph", {"order": "stop"})
	w.command("depth", {"depth_m": 70.0})
	_run(w, 240.0)
	w.boat.compartments.engine_room.water = 40.0
	var deepest := 0.0
	for i in 60:
		_run(w, 10.0)
		deepest = maxf(deepest, w.boat.depth)
	return "" if w.boat.alive and deepest > w.boat.spec().test_depth_m else "alive %s, went to %.0f m" % [w.boat.alive, deepest]


func test_sailors_without_initiative_wait_for_orders() -> String:
	var w := _world()
	w.command("assist", {"job": "initiative", "on": false})
	w.boat.compartments.engine_room.leak = 0.03
	w.boat.compartments.engine_room.water = 8.0
	w.boat.equipment.steering.condition = 0.0
	_run(w, 150.0)
	var room: Dictionary = w.boat.compartments.engine_room
	if room.teams > 0 or room.pump or w.boat.equipment.steering.teams > 0:
		return "they went without an order"
	w.command("assist", {"job": "initiative", "on": true})
	_run(w, 20.0)
	if room.teams > 0:
		return "the time before counted"
	_run(w, 40.0)
	return "" if room.teams > 0 and room.pump else "they still wait"


func test_sailors_without_initiative_let_her_fall_but_finish_catching_her() -> String:
	for off_from: String in ["start", "blowing"]:
		var w := _world()
		w.terrain = SimTerrain.new({"depth_m": 600.0, "relief_m": 0.0}, 1)
		w.assist.repair = false
		if off_from == "start":
			w.command("assist", {"job": "initiative", "on": false})
		w.command("telegraph", {"order": "stop"})
		w.command("depth", {"depth_m": 70.0})
		_run(w, 240.0)
		w.boat.compartments.engine_room.water = 40.0
		var blew := false
		for i in 600:
			_run(w, 1.0)
			if w.boat.saving_s < 0.0 and not blew:
				blew = true
				w.command("assist", {"job": "initiative", "on": false})
				if w.boat.saving_s >= 0.0:
					return "they let go of the valves"
			if blew and w.boat.saving_s == 0.0:
				break
		if off_from == "start" and (blew or w.boat.alive):
			return "they blew without an order"
		if off_from == "blowing" and not (blew and w.boat.alive and w.boat.depth < 80.0):
			return "she was not caught: %.0f m, alive %s" % [w.boat.depth, w.boat.alive]
	return ""


## The speed ordered is the speed she makes, at every speed of the clock, along a route as well as off one.
func test_she_makes_the_speed_ordered_at_every_speed_of_the_clock() -> String:
	for multiplier: int in SimClock.STEPS:
		for order: String in ["silent", "slow", "half"]:
			var w := _world()
			w.boat.speed = 5.5
			w.command("route_set", {"points": [[w.boat.x + 40000.0, w.boat.y]]})
			w.command("route_follow", {"on": true})
			w.command("telegraph", {"order": order})
			w.command("time_vote", {"multiplier": multiplier})
			if w.clock.multiplier != multiplier:
				return "the clock runs at %d and not %d" % [w.clock.multiplier, multiplier]
			var until := w.clock.time_s() + 300.0
			while w.clock.time_s() < until:
				w.advance(0.05)
			var from := Vector2(w.boat.x, w.boat.y)
			var began := w.clock.time_s()
			while w.clock.time_s() < began + 300.0:
				w.advance(0.05)
			var made := from.distance_to(Vector2(w.boat.x, w.boat.y)) / (w.clock.time_s() - began) / SimUnits.KN_TO_MPS
			var view: Dictionary = w.snapshot(["boat"]).boat
			var meant: float = w.boat.spec().speeds.submerged[order]
			if view.telegraph != order or absf(view.ordered_speed_kn - meant) > 0.01 or absf(view.speed_kn - meant) > 0.1 or absf(made - meant) > 0.15:
				return "%s at %dx: meant %.1f, shows %.2f, made %.2f" % [order, multiplier, meant, view.speed_kn, made]
	return ""


func test_the_ordered_speed_of_each_order() -> String:
	var w := _world()
	for order: String in SimCommands.TELEGRAPH:
		w.command("telegraph", {"order": order})
		_run(w, 60.0)
		var shown: float = w.snapshot(["boat"]).boat.ordered_speed_kn
		var meant: float = w.boat.spec().speeds.submerged.get(order, 0.0)
		if absf(shown - meant) > 0.01:
			return "%s: %.2f and not %.2f" % [order, shown, meant]
	return ""


## A boat lying on the surface with empty tanks, at one of the telegraph's orders.
func _on_top(boat: String, order: String) -> SimWorld:
	var data: Dictionary = SimData.scenario("first_contact").duplicate(true)
	data.ships = []
	data.traffic = []
	var w := SimWorld.create("first_contact", {"strays": false, "seed": 3, "scenario_data": data, "boat": boat})
	var b := w.boat
	b.main_ballast = 0.0
	b.main_vents_open = false
	b.rising = false
	b.auto_depth = true
	b.depth = b.spec().draught_m
	b.depth_order = b.depth
	b.was_surfaced = true
	w.command("telegraph", {"order": order})
	_run(w, 60.0)
	return w


## Whoever only opens the main vents gets under as well, under way or stopped.
func test_open_vents_alone_take_every_boat_to_periscope_depth() -> String:
	for boat: String in SimData.ids("boats"):
		for order: String in ["half", "silent", "stop"]:
			var w := _on_top(boat, order)
			if not w.boat.surfaced():
				return "%s is not on the surface" % boat
			w.command("main_vents", {"open": true})
			var seconds := 0
			while absf(w.boat.depth - w.boat.spec().periscope_depth_m) > 1.0 and seconds < 480:
				_run(w, 1.0)
				seconds += 1
			if seconds > (480 if order == "stop" else 120) - 1:
				return "%s at %s: %.1f m after %d s" % [boat, order, w.boat.depth, seconds]
			_run(w, 120.0)
			if w.boat.surfaced() or absf(w.boat.depth - w.boat.spec().periscope_depth_m) > 2.5:
				return "%s at %s does not stay there: %.1f m" % [boat, order, w.boat.depth]
	return ""


func test_open_vents_leave_an_ordered_depth_and_hand_planes_alone() -> String:
	var w := _on_top("t_class", "slow")
	w.command("planes", {"fore_deg": 0.0, "after_deg": 0.0})
	var order := w.boat.depth_order
	w.command("main_vents", {"open": true})
	if w.boat.auto_depth or w.boat.depth_order != order:
		return "the sailors took the planes back"
	w = _on_top("t_class", "slow")
	w.command("dive")
	w.command("depth", {"depth_m": 40.0})
	w.command("main_vents", {"open": true})
	return "" if w.boat.depth_order == 40.0 else "ordered %.1f m" % w.boat.depth_order


## With the vents shut again half way she lies low, steadily, neither diving nor bobbing. Either order still works from there.
func test_vents_shut_again_leave_her_lying_low() -> String:
	for boat: String in SimData.ids("boats"):
		for full: float in [0.3, 0.8, 0.86]:
			var w := _on_top(boat, "half")
			w.command("main_vents", {"open": true})
			while w.boat.main_ballast < full:
				w.tick()
			w.command("main_vents", {"open": false})
			var changes := 0
			var was := w.boat.surfaced()
			for i in 5 * 200:
				w.tick()
				changes += int(w.boat.surfaced() != was)
				was = w.boat.surfaced()
			if changes > 1 or w.boat.depth_order > w.boat.spec().draught_m or absf(w.boat.main_ballast - full) > 0.02:
				return "%s with tanks %.2f full: %d changes, %.1f m" % [boat, full, changes, w.boat.depth]
			w.command("dive" if full < 0.8 else "surface")
			_run(w, 200.0)
			var meant: float = w.boat.spec().periscope_depth_m if full < 0.8 else w.boat.spec().draught_m
			if absf(w.boat.depth - meant) > 1.0:
				return "%s went to %.1f m and not %.1f" % [boat, w.boat.depth, meant]
	return ""
