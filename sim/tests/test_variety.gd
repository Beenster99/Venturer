extends RefCounted
## What makes one patrol unlike another, and what the crew is and is not told about it.

const HOURS := 3600.0


func _empty(area: String = "off_lister", options: Dictionary = {}) -> SimWorld:
	var w := SimWorld.create(area, {"seed": 5, "date": "1942-06-10"}.merged(options, true))
	w.ships.clear()
	w.traffic.clear()
	w.wireless.on = false
	w.flotsam.objects.clear()
	w.flotsam.fields.clear()
	w.air.plan = {}
	w.air.next_s = INF
	w.environment.daylight = 1.0
	w.environment.visibility_m = 14000.0
	w.weather.climate = {}
	return w


func _run(w: SimWorld, seconds: float) -> void:
	for i in int(seconds * 5.0):
		w.tick()


func test_the_weather_moves_and_the_glass_goes_first() -> String:
	var changed := 0
	var warned := 0
	var turns := 0
	for seed_value in range(1, 31):
		var w := SimWorld.create("off_norway", {"seed": seed_value, "date": "1941-11-05"})
		w.ships.clear()
		w.traffic.clear()
		var start: float = w.environment.sea_state
		var least := INF
		var most := -INF
		for i in 12 * 720:
			w.tick_second = i * 5
			w.clock.tick_count = i * 25
			var before: float = w.environment.visibility_m
			w.weather.step_second(w)
			least = minf(least, w.environment.sea_state)
			most = maxf(most, w.environment.sea_state)
			if absf(w.environment.visibility_m - before) > 260.0:
				return "seed %d: visibility jumped by %.0f m" % [seed_value, w.environment.visibility_m - before]
			if w.environment.visibility_m < 700.0 or w.environment.sea_state < 0.0 or w.environment.sea_state > 6.5 or w.weather.glass < 960.0 or w.weather.glass > 1040.0:
				return "seed %d: impossible weather %s" % [seed_value, w.environment]
			if i > 0 and w.clock.time_s() >= w.weather.starts_s and w.clock.time_s() < w.weather.starts_s + 5.0 and absf(w.weather.to.sea_state - w.weather.from.sea_state) > 0.8:
				turns += 1
				warned += int(w.weather.tendency() == ("falling" if w.weather.to.sea_state > w.weather.from.sea_state else "rising"))
		changed += int(most - least > 0.5 or absf(w.environment.sea_state - start) > 0.5)
	if changed < 20:
		return "the sea changed in only %d of 30 patrols" % changed
	return "" if turns > 9 and warned >= turns * 0.6 else "the glass gave warning of %d of %d changes" % [warned, turns]


func test_exercise_weather_stays_put() -> String:
	var w := SimWorld.create("training", {"seed": 3})
	var before: Dictionary = w.environment.duplicate()
	for i in 720:
		w.tick_second = i * 5
		w.weather.step_second(w)
	return "" if w.environment.sea_state == before.sea_state and w.flotsam.fields.is_empty() and not w.wireless.on else "the exercise area is not calm"


func test_patrols_differ_in_what_sails() -> String:
	var kinds := {}
	var convoy_at_once := 0
	for seed_value in range(1, 41):
		var w := SimWorld.create("off_lister", {"seed": seed_value, "date": "1942-06-10"})
		var same := SimWorld.create("off_lister", {"seed": seed_value, "date": "1942-06-10"})
		if w.ships.map(func(s: SimShip) -> String: return s.id) != same.ships.map(func(s: SimShip) -> String: return s.id) or w.traffic != same.traffic:
			return "the same patrol came out differently"
		convoy_at_once += int(w.ships.any(func(s: SimShip) -> bool: return s.spec().type == "merchant" and not s.loiter))
		for s: SimShip in w.ships:
			kinds[s.spec_id] = true
		for t: Dictionary in w.traffic:
			for s: Dictionary in t.ships:
				kinds[s.ship] = true
	if convoy_at_once < 8 or convoy_at_once > 28:
		return "a convoy waits at the start of %d of 40 patrols" % convoy_at_once
	return "" if kinds.has_all(["fishing_boat", "coaster", "decoy_steamer", "hospital_ship", "neutral_steamer", "type_viic"]) else "only %s" % [kinds.keys()]


func test_a_hospital_ship_shows_at_night_and_costs_dear() -> String:
	var w := _empty()
	w.environment.daylight = 0.0
	w.environment.moon = 0.0
	w._add_ship({"id": "h", "ship": "hospital_ship", "bearing_deg": 0.0, "range_m": 9000.0, "course_deg": 90.0, "speed_kn": 12.0, "zigzag": false})
	w._add_ship({"id": "c", "ship": "cargo_steamer", "bearing_deg": 40.0, "range_m": 9000.0, "course_deg": 90.0, "speed_kn": 9.0})
	w.boat.depth = w.boat.spec().draught_m
	w.boat.main_ballast = 0.0
	if not w.sensors.can_see(w, w.ships[0]) or w.sensors.can_see(w, w.ships[1]):
		return "her lights make no difference"
	w.ships[0].alarm(w, 0.0, 0.0, 200.0)
	if not w.signals.is_empty():
		return "a hospital ship may not report us"
	w.ships[0].health = 0.0
	w.ships[0].sinking = 0.1
	w.ships.remove_at(1)
	w.sensors.contacts.clear()
	if not w.command("end_patrol").ok:
		return "could not go home"
	return "" if w.outcome.result == "escaped" and w.outcome.achievements[0].points < -30.0 else "%s" % w.outcome


func test_first_looks_can_be_wrong_and_a_close_one_settles_it() -> String:
	var wrong := 0
	for seed_value in range(1, 41):
		var w := _empty("off_lister", {"seed": seed_value})
		w._add_ship({"id": "n", "ship": "neutral_steamer", "bearing_deg": 0.0, "range_m": 8500.0, "course_deg": 90.0, "speed_kn": 9.0, "zigzag": false})
		var s: SimShip = w.ships[0]
		w.sensors._mark(w, s, 1.0)
		for i in 5:
			w.sensors.contacts[0].last_mark_s = -100.0
			w.sensors._mark(w, s, 1.0)
		var c: Dictionary = w.sensors.contacts[0]
		var said := w.sensors.describe(w, c)
		if not "by the look of her" in said:
			return "sure of her from far off: %s" % said
		wrong += int(not "Neutral" in said)
		s.x = 0.0
		s.y = 1800.0
		c.last_mark_s = -100.0
		w.sensors._mark(w, s, 1.0)
		if w.sensors.describe(w, c) != "Neutral steamer":
			return "still wrong from close by: %s" % w.sensors.describe(w, c)
	return "" if wrong > 6 and wrong < 28 else "%d of 40 first looks were wrong" % wrong


func test_a_trap_looks_like_a_coaster_until_she_shows_her_guns() -> String:
	var shown := 0
	for seed_value in range(1, 9):
		var w := _empty("off_lister", {"seed": seed_value})
		w._add_ship({"id": "q", "ship": "decoy_steamer", "bearing_deg": 0.0, "range_m": 5000.0, "course_deg": 180.0, "speed_kn": 7.0, "zigzag": false})
		var s: SimShip = w.ships[0]
		w.sensors._mark(w, s, 1.0)
		for i in 6:
			w.sensors.contacts[0].last_mark_s = -100.0
			w.sensors._mark(w, s, 1.0)
		var c: Dictionary = w.sensors.contacts[0]
		if not w.sensors.describe(w, c).begins_with("Coaster") or w.advice.is_warship(w, c):
			return "the crew sees through her at once: %s" % w.sensors.describe(w, c)
		if not w.sensors.matches(w, c).any(func(m: Dictionary) -> bool: return m.ship_id == "coaster"):
			return "she is not listed as a coaster"
		w.boat.depth = w.boat.spec().draught_m
		w.boat.main_ballast = 0.0
		w.boat.main_vents_open = false
		w.boat.telegraph = "stop"
		_run(w, 900.0)
		shown += int(s.unmasked and w.sensors.describe(w, c).begins_with("Submarine trap"))
	return "" if shown >= 5 else "she opened fire in %d of 8" % shown


func test_a_fishing_boat_may_or_may_not_talk() -> String:
	var told := 0
	for seed_value in range(1, 41):
		var w := _empty("off_lister", {"seed": seed_value})
		w._add_ship({"id": "f", "ship": "fishing_boat", "bearing_deg": 0.0, "range_m": 900.0, "loiter": true, "speed_kn": 2.0})
		w.ships[0].alarm(w, w.boat.x, w.boat.y, 100.0)
		w.ships[0].alarm(w, w.boat.x, w.boat.y, 90.0)
		if w.signals.size() > 1:
			return "she told it twice"
		if not w.signals.is_empty() and w.signals[0].at_s - w.clock.time_s() < 500.0:
			return "the news travels too fast"
		told += w.signals.size()
	return "" if told > 4 and told < 24 else "%d of 40 told" % told


func test_men_can_be_taken_off_a_raft_and_left_again() -> String:
	var w := _empty()
	w.flotsam.objects.append({"id": "F1", "kind": "raft", "x": 10.0, "y": 120.0, "heading": 0.0, "people": 3, "who": "sailors", "seen_s": -INF, "told_near": false})
	if w.command("pick_up", {"object": "F1"}).ok:
		return "picked up something nobody has seen"
	w.boat.depth = w.boat.spec().draught_m
	w.boat.main_ballast = 0.0
	w.boat.main_vents_open = false
	w.boat.was_surfaced = true
	w.boat.telegraph = "stop"
	w.boat.speed = 0.0
	w.boat.propulsion = "motor"
	w.environment.sea_state = 1.0
	_run(w, 60.0)
	if w.snapshot(["sea"]).sea.objects.is_empty():
		return "nobody saw the raft"
	var asked := w.command("pick_up", {"object": "F1"})
	if not asked.ok:
		return asked.reason
	_run(w, 40.0)
	w.boat.telegraph = "full"
	_run(w, 60.0)
	if w.flotsam.picking != "" or not w.flotsam.rescued.is_empty():
		return "she cannot break it off"
	w.boat.telegraph = "stop"
	w.boat.speed = 0.0
	w.flotsam.objects[0].x = w.boat.x
	w.flotsam.objects[0].y = w.boat.y + 60.0
	if not w.command("pick_up", {"object": "F1"}).ok:
		return "could not begin again"
	_run(w, 170.0)
	if w.flotsam.rescued.size() != 1 or w.wireless.received.size() != 1:
		return "rescued %s, told %s" % [w.flotsam.rescued, w.wireless.received]
	var back := SimWorld.from_save(w.save_state())
	return "" if back.flotsam.rescued.size() == 1 and back.snapshot(["sea"]).sea == w.snapshot(["sea"]).sea else "lost in the save"


func test_mines_depend_on_depth_and_only_reports_are_charted() -> String:
	var struck := {}
	for depth: float in [12.0, 45.0]:
		var hits := 0
		var scrapes := [0]
		for seed_value in range(1, 21):
			var w := _empty("off_norway", {"seed": seed_value})
			w.boat.heading = 0.0
			w.boat.heading_order = 0.0
			w.boat.depth = depth
			w.boat.depth_order = depth
			var row: Array = []
			for i in 41:
				row.append([(i - 20) * 9.0, 60.0, 8.0, true])
			w.flotsam.fields.append({"rows": row})
			w.event_raised.connect(func(e: Dictionary) -> void: scrapes[0] += int(e.type == "wire_scrape"))
			_run(w, 60.0)
			hits += int(w.boat.hull < 0.99)
		struck[depth] = [hits, scrapes[0]]
	if struck[12.0][0] < 12 or struck[45.0][0] > 0 or struck[45.0][1] < 15:
		return "%s" % struck
	var charted := 0
	var laid := 0
	var wrong := 0
	for seed_value in range(1, 61):
		var w := SimWorld.create("off_naples", {"seed": seed_value, "date": "1942-06-10"})
		laid += int(not w.flotsam.fields.is_empty())
		charted += int(not w.flotsam.fields.is_empty() and not w.flotsam.reported.is_empty())
		wrong += int(w.flotsam.fields.is_empty() and not w.flotsam.reported.is_empty())
		for f: Dictionary in w.flotsam.fields:
			if f.rows.any(func(m: Array) -> bool: return Vector2(m[0], m[1]).length() < 2500.0):
				return "a patrol begins in a minefield"
	return "" if laid > 12 and charted < laid and charted > laid * 0.5 and wrong > 3 else "laid %d, charted %d, false %d" % [laid, charted, wrong]


func test_wireless_waits_for_a_shallow_boat_and_is_sometimes_wrong() -> String:
	var w := _empty()
	w.wireless.on = true
	w.wireless.next_s = INF
	w.wireless.waiting.append({"text": "Test.", "place": null})
	w.boat.depth = 50.0
	w.boat.depth_order = 50.0
	_run(w, 40.0)
	if not w.wireless.received.is_empty():
		return "heard base at 50 m"
	w.boat.depth = w.boat.spec().periscope_depth_m
	w.boat.depth_order = w.boat.depth
	_run(w, 40.0)
	if w.wireless.received.size() != 1:
		return "heard nothing at periscope depth"
	var right := 0
	var all := 0
	for seed_value in range(1, 121):
		var v := _empty("off_lister", {"seed": seed_value})
		v._add_ship({"id": "far", "ship": "ore_steamer", "bearing_deg": 0.0, "range_m": 15000.0, "course_deg": 90.0, "speed_kn": 9.0})
		var m := v.wireless._compose(v)
		if m.is_empty() or m.place == null:
			continue
		all += 1
		var ago: float = v.clock.time_s() - m.place.seen_s
		var then := Vector2(v.ships[0].x - 9.0 * SimUnits.KN_TO_MPS * ago, v.ships[0].y)
		right += int(Vector2(m.place.x_m, m.place.y_m).distance_to(then) < m.place.error_m * 2.0)
	return "" if right > all * 0.5 and right < all * 0.9 else "%d of %d signals were right" % [right, all]


func test_captains_differ() -> String:
	var hunts: Array = []
	var waited := 0
	for seed_value in range(1, 13):
		var w := _empty("off_norway", {"seed": seed_value})
		w.boat.depth = 50.0
		w.boat.depth_order = 50.0
		w.boat.telegraph = "silent"
		w._add_ship({"id": "m", "ship": "m35", "bearing_deg": 0.0, "range_m": 2500.0, "course_deg": 180.0, "speed_kn": 8.0})
		w.ships[0].alarm(w, 0.0, 0.0, 300.0)
		w.ships[0].charges = 4
		var gave_up := 0.0
		for i in 5400:
			for k in 5:
				w.tick()
			if w.ships[0].state == "wait":
				waited += 1
				break
			if w.ships[0].state == "steady" and i > 120:
				gave_up = i
				break
		hunts.append(gave_up)
	hunts = hunts.filter(func(h: float) -> bool: return h > 0.0)
	hunts.sort()
	return "" if hunts.size() > 3 and hunts.back() > hunts[0] * 1.5 else "they gave up after %s s, %d lay in wait" % [hunts, waited]


func test_any_order_can_be_dropped_halfway() -> String:
	var w := _empty()
	w.command("surface")
	_run(w, 12.0)
	if w.boat.surfaced():
		return "she came up too fast for the test"
	if not w.command("crash_dive").ok:
		return "cannot change her mind on the way up"
	_run(w, 90.0)
	if w.boat.depth < w.boat.spec().periscope_depth_m:
		return "she went on up to %.0f m" % w.boat.depth
	w.command("surface")
	_run(w, 150.0)
	if not w.boat.surfaced():
		return "she would not come up"
	w.command("dive")
	_run(w, 6.0)
	if not w.command("surface").ok:
		return "cannot break off a dive"
	_run(w, 150.0)
	if not w.boat.surfaced():
		return "she dived all the same"
	w.command("route_set", {"points": [1000.0, 1000.0]})
	w.command("route_follow", {"on": true})
	w.command("helm", {"heading_deg": 200.0})
	if w.route.following or w.route.points.is_empty():
		return "a new course should leave the route on the chart"
	w.command("gun", {"man": true})
	_run(w, 5.0)
	w.command("crash_dive")
	_run(w, 5.0)
	return "" if not w.tubes.gun_manned else "the gun's crew was left on deck"
