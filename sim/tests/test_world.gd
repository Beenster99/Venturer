extends RefCounted
## The rules hold together: views are plain data, saves resume exactly, orders are checked.


func _world(options: Dictionary = {}) -> SimWorld:
	return SimWorld.create("first_contact", {"strays": false, "seed": 7}.merged(options, true))


func _run(w: SimWorld, seconds: float) -> void:
	for i in int(seconds / SimClock.TICK):
		w.tick()


func _odd_value(value: Variant, path: String) -> String:
	if value is Dictionary:
		for key in value:
			var found := _odd_value(value[key], path + "." + str(key))
			if found != "":
				return found
	elif value is Array:
		for i in value.size():
			var found := _odd_value(value[i], "%s[%d]" % [path, i])
			if found != "":
				return found
	elif value is float and not is_finite(value):
		return path + " is not a finite number"
	elif not (value == null or value is bool or value is int or value is float or value is String):
		return path + " is " + type_string(typeof(value))
	return ""


func test_views_are_plain_data() -> String:
	var w := _world()
	for i in 20:
		_run(w, 60.0)
		for view in [w.snapshot(), w.scene_state()]:
			var odd := _odd_value(view, "view")
			if odd != "":
				return odd
	for section in SimWorld.SECTIONS:
		if not w.snapshot().has(section):
			return "missing section " + section
	return ""


func test_snapshot_hides_the_truth() -> String:
	var w := _world()
	_run(w, 300.0)
	return "a ship id leaked" if "\"target\"" in JSON.stringify(w.snapshot(["contacts", "solution", "threat", "evidence"])) else ""


func test_every_section_survives_a_whole_engagement() -> String:
	for policy in SimTestCrew.LEANINGS:
		var w := _world({"seed": 9})
		var crew := SimTestCrew.new(w, policy)
		while w.outcome.is_empty() and w.clock.time_s() < 3000.0:
			_run(w, 1.0)
			crew.step()
			if w.tick_second % 20 == 0:
				w.snapshot()
				w.scene_state()
	return ""


func test_save_resumes_exactly() -> String:
	var w := _world()
	w.command("silent_running", {"on": true})
	_run(w, 900.0)
	var copy := SimWorld.from_save(bytes_to_var(var_to_bytes(w.save_state())))
	_run(w, 900.0)
	_run(copy, 900.0)
	return "" if var_to_bytes(w.save_state()) == var_to_bytes(copy.save_state()) else "the resumed engagement went a different way"


func test_every_boat_dives_holds_and_surfaces() -> String:
	for id in SimData.ids("boats"):
		var w := _world({"boat": id})
		w.ships.clear()
		w.command("surface")
		_run(w, 240.0)
		if not w.boat.surfaced():
			return "%s did not surface, depth %.1f" % [id, w.boat.depth]
		w.command("propulsion", {"mode": "diesel"})
		w.command("telegraph", {"order": "full"})
		_run(w, 300.0)
		if absf(w.boat.speed - w.boat.spec().speeds.surfaced.full) > 0.5:
			return "%s made %.1f knots surfaced" % [id, w.boat.speed]
		w.command("crash_dive")
		_run(w, 75.0)
		if w.boat.depth < w.boat.spec().periscope_depth_m - 1.0:
			return "%s is still at %.1f m 75 s after a crash dive" % [id, w.boat.depth]
		w.command("q_tank", {"flood": false})
		w.command("telegraph", {"order": "slow"})
		for depth in [w.boat.spec().periscope_depth_m, 50.0, w.boat.spec().periscope_depth_m]:
			w.command("depth", {"depth_m": depth})
			_run(w, 420.0)
			var worst := 0.0
			for i in 120:
				_run(w, 1.0)
				worst = maxf(worst, absf(w.boat.depth - depth))
			if worst > 1.3:
				return "%s wandered %.1f m from %.0f m" % [id, worst, depth]
		w.command("helm", {"heading_deg": 180.0})
		_run(w, 560.0)
		if absf(SimUnits.wrap180(w.boat.heading - 180.0)) > 2.0:
			return "%s steered %.1f instead of 180" % [id, w.boat.heading]
	return ""


func test_battery_matches_the_record() -> String:
	var w := _world()
	for pair in [[2.5, 48.0], [9.0, 1.0]]:
		var hours: float = 1.0 / w.boat.battery_drain(pair[0])
		if absf(hours / pair[1] - 1.0) > 0.12:
			return "%.1f knots lasts %.1f hours" % [pair[0], hours]
	return ""


func test_orders_are_checked() -> String:
	var w := _world()
	for bad in [["warp", {}], ["telegraph", {"order": "ludicrous"}], ["depth", {"depth_m": INF}], ["fire", {"tubes": ["x"]}], ["helm", {}], ["tube_load", {"tube": 9}], ["tube_ready", {"tube": 12, "ready": true}]]:
		var result := w.command(bad[0], bad[1])
		if result.ok or result.reason == "":
			return "%s was accepted" % bad[0]
	return ""


func test_time_needs_everyone() -> String:
	var c := SimClock.new()
	c.set_players([1, 2])
	c.vote(1, 30)
	if c.multiplier != 1:
		return "one player sped up time alone"
	c.vote(2, 60)
	if c.multiplier != 30:
		return "two votes gave x%d" % c.multiplier
	c.vote(2, 5)
	return "" if c.multiplier == 5 else "one player could not slow time"


func test_terrain_is_repeatable() -> String:
	var a := SimTerrain.create("first_contact", 5)
	var b := SimTerrain.create("first_contact", 5)
	if a.depth_m(1234.0, -987.0) != b.depth_m(1234.0, -987.0) or a.features(Rect2(-4000, -4000, 8000, 8000)) != b.features(Rect2(-4000, -4000, 8000, 8000)):
		return "the same seed gave a different seabed"
	return "" if a.features(Rect2(-4000, -4000, 8000, 8000)).size() > 5 else "the seabed is bare"


func test_ships_keep_sailing_for_a_crew_that_stays() -> String:
	var w := _world()
	var before := w.ships.size()
	w.boat.telegraph = "stop"
	for i in int(6 * 3600):
		w.clock.tick_count += 5
		w._sail_on_time()
	if w.ships.size() < before + 3:
		return "only %d more ships in six hours" % (w.ships.size() - before)
	for s: SimShip in w.ships.slice(before):
		if w.distance_to(s) < 12000.0:
			return "%s appeared %.0f m away" % [s.id, w.distance_to(s)]
		if s.ward != "" and w.ship(s.ward) == null:
			return s.id + " has nobody to guard"
	return ""


func test_going_home_early_earns_nothing() -> String:
	var early := _world()
	early.head_home()
	var late := _world()
	late.clock.tick_count = int(3 * 3600 / SimClock.TICK)
	late.head_home()
	return "" if early.outcome.score == late.outcome.score and early.outcome.score <= SimWorld.BOAT_HOME else "%.1f against %.1f" % [early.outcome.score, late.outcome.score]


func test_no_depth_charge_is_reported_before_one_falls() -> String:
	var w := _world()
	_run(w, 60.0)
	for f in w.snapshot(["evidence"]).evidence.facts:
		if f.about == "enemy":
			return f.text
	return ""


## A contact brings everybody back to real time once. What the crew does about her, and how fast, is then its own affair.
func test_a_contact_slows_time_once_and_no_more() -> String:
	var w := _world()
	w.ships.clear()
	w.traffic.clear()
	w.air.setup(w, {})
	w.sensors.contacts.clear()
	var c := {"id": "Z", "ship": "x", "status": "tracked", "last_s": 0.0, "x": w.boat.x + 6000.0, "y": w.boat.y, "course": 0.0, "course_err": 10.0, "identity": 0.1, "last_sight_s": -9999.0}
	var steps: Array = []
	var look := func(what: String) -> void:
		c.last_s = w.clock.time_s()
		w.clock.vote(1, mini(5, w.clock.max_multiplier))
		w._limit_time()
		steps.append([what, w.clock.multiplier, w.clock.max_multiplier])
	w.clock.max_multiplier = 60
	var apparent: Array = w.sensors.contacts
	apparent.append(c)
	w._add_ship({"id": "x", "ship": "cargo_steamer", "bearing_deg": 90.0, "range_m": 6000.0})
	look.call("new")
	look.call("the same")
	c.course = 270.0
	look.call("turned to us")
	look.call("still coming")
	c.x = w.boat.x + 2500.0
	look.call("close")
	look.call("still close")
	c.x = w.boat.x + 20000.0
	look.call("far")
	var got: Array = steps.map(func(one: Array) -> Array: return [one[1], one[2]])
	if got != [[1, 5], [5, 5], [1, 5], [5, 5], [1, 5], [5, 5], [5, 15]]:
		return str(steps)
	w.clock.tick_count += 5 * 200
	w._limit_time()
	return "" if w.clock.max_multiplier == 60 else "a ship nobody hears holds time at %d" % w.clock.max_multiplier


func test_a_warship_close_by_keeps_real_time() -> String:
	var w := _world()
	w.ships.clear()
	w.sensors.contacts.clear()
	w.air.setup(w, {})
	w._add_ship({"id": "x", "ship": "z_1936a", "bearing_deg": 90.0, "range_m": 3500.0})
	w.sensors.contacts.append({"id": "Z", "ship": "x", "status": "tracked", "last_s": w.clock.time_s(), "x": w.boat.x + 3500.0, "y": w.boat.y, "course": 0.0, "course_err": 10.0, "identity": 0.9, "last_sight_s": 1.0})
	w._limit_time()
	return "" if w.clock.max_multiplier == 1 else "x%d beside a destroyer" % w.clock.max_multiplier


func test_a_boat_lying_low_may_wait_faster_until_the_next_ping() -> String:
	var w := _world()
	w.ships.clear()
	w.sensors.contacts.clear()
	w.air.setup(w, {})
	w._add_ship({"id": "x", "ship": "z_1936a", "bearing_deg": 90.0, "range_m": 3500.0})
	w.sensors.contacts.append({"id": "Z", "ship": "x", "status": "tracked", "last_s": w.clock.time_s(), "x": w.boat.x + 3500.0, "y": w.boat.y, "course": 0.0, "course_err": 10.0, "identity": 0.9, "last_sight_s": 1.0})
	w.boat.depth = 70.0
	w.boat.noise_db = 90.0
	w.advice.level = "hunted"
	w.advice.last_hunt_s = w.clock.time_s() - 100.0
	w._limit_time()
	if w.clock.max_multiplier != 5:
		return "x%d while hidden" % w.clock.max_multiplier
	w.advice.level = "possible"
	w.sensors.contacts[0].x = w.boat.x + 6000.0
	w._limit_time()
	if w.clock.max_multiplier != 15:
		return "x%d while hidden and nobody near" % w.clock.max_multiplier
	w.sensors.contacts[0].x = w.boat.x + 3500.0
	w.advice.level = "hunted"
	w.boat.noise_db = 118.0
	w._limit_time()
	if w.clock.max_multiplier != 1:
		return "x%d while noisy" % w.clock.max_multiplier
	w.boat.noise_db = 90.0
	w._limit_time()
	w.clock.vote(1, 5)
	w.last_ping_s = w.clock.time_s()
	w._limit_time()
	return "" if w.clock.multiplier == 1 else "a ping did not bring back real time"


## An escort that has lost us several times gives each new hunt less, until she sees us with her own eyes.
func test_a_hunter_who_keeps_losing_us_tires_of_it() -> String:
	var w := _world()
	var s := SimShip.new()
	s.setup("x", "z_1936a")
	s.state = "listen"
	s.last_contact = w.clock.time_s()
	var fresh := s._zeal()
	w.clock.tick_count += 5 * 60
	s._touch(w)
	if s._zeal() != fresh:
		return "a minute's silence put her off"
	w.clock.tick_count += 5 * 400
	s._touch(w)
	var once := s._zeal()
	s._give_up(w)
	if not (s._zeal() < once and once < fresh) or s.hunting():
		return "%.2f, %.2f, %.2f" % [fresh, once, s._zeal()]
	s.dodge_torpedo(w, {"heading": 0.0, "from_x": 0.0, "from_y": 0.0})
	return "" if s._zeal() == fresh else "a torpedo did not wake her up"


func test_a_wish_for_more_than_is_allowed_is_brought_down() -> String:
	var c := SimClock.new()
	c.set_players([1, 2])
	c.vote(1, 15)
	c.limit(5, "Contact B is close")
	if c.votes != {1: 5} or c.multiplier != 1:
		return "asked for %s at x%d" % [c.votes, c.multiplier]
	c.vote(2, 5)
	if c.multiplier != 5:
		return "both agreed and it runs at x%d" % c.multiplier
	c.limit(1, "We are being hunted")
	c.vote(1, 1)
	c.limit(60, "")
	c.vote(1, 30)
	c.limit(1, "Aircraft in sight")
	return "" if c.votes.is_empty() and c.multiplier == 1 else "still asked for %s" % c.votes
