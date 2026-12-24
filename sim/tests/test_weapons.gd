extends RefCounted
## A perfect set-up must hit, and the odds shown to the crew must be honest.


## A steady ship with an angle worked out for her and tube 1 ready.
func _aimed(seed_value: int, distance: float, angle_on_bow: float, speed: float, course_err: float, speed_err: float) -> SimWorld:
	var w := SimWorld.create("first_contact", {"strays": false, "seed": seed_value})
	w.ships.resize(1)
	w.ships[0].route.clear()
	w.environment.daylight = 0.0
	var s: SimShip = w.ships[0]
	var b := w.boat
	b.telegraph = "stop"
	b.speed = 0.0
	b.heading = 0.0
	b.heading_order = 0.0
	s.x = b.x + sin(deg_to_rad(-20.0)) * distance
	s.y = b.y + cos(deg_to_rad(-20.0)) * distance
	s.base_course = SimUnits.wrap360(160.0 - angle_on_bow)
	s.heading = s.base_course
	s.zigzag = false
	s.base_speed = speed
	s.speed = speed
	var c := w.sensors._mark(w, s, 1.0)
	c.x = s.x
	c.y = s.y
	c.course = SimUnits.wrap360(s.heading + w.rng.randfn(0.0, course_err))
	c.speed = maxf(0.0, speed + w.rng.randfn(0.0, speed_err))
	c.course_err = maxf(course_err, 0.5)
	c.speed_err = maxf(speed_err, 0.05)
	c.range_err = 0.02
	w.assist.plot = false
	w.assist.hydrophone = false
	w.sensors.sweep = false
	w.fire_control.set_target(w, c.id)
	w.command("solve")
	w.tubes.tubes[0].state = "ready"
	return w


## Fires one torpedo at a steady ship. `error` is how far wrong the crew's numbers are, in standard deviations.
func _shot(seed_value: int, distance: float, angle_on_bow: float, speed: float, course_err: float, speed_err: float) -> Array:
	var w := _aimed(seed_value, distance, angle_on_bow, speed, course_err, speed_err)
	if not w.command("fire_on_angle", {"tubes": [1]}).ok:
		return [false, -1.0]
	var chance := 0.0
	for i in 5000:
		w.tick()
		if w.tubes.fired_total == 1 and chance == 0.0:
			chance = w.fire_control.hit_chance(w)
		if w.tubes.fired_total == 1 and w.ordnance.torpedoes.is_empty():
			break
	return [w.ordnance.hits > 0, chance]


func test_a_perfect_set_up_hits() -> String:
	var hits := 0
	for i in 30:
		hits += int(_shot(i + 1, 1500.0, 80.0, 11.0, 0.0, 0.0)[0])
	return "" if hits >= 25 else "only %d of 30 perfect shots hit" % hits


func test_the_odds_are_honest() -> String:
	for setup in [[2200.0, 90.0, 11.0, 12.0, 1.5], [3500.0, 70.0, 12.0, 15.0, 1.2], [1200.0, 40.0, 9.0, 15.0, 2.0]]:
		var hits := 0.0
		var promised := 0.0
		var shots := 0.0
		for i in 80:
			var result := _shot(i + 1, setup[0], setup[1], setup[2], setup[3], setup[4])
			if result[1] >= 0.0:
				shots += 1.0
				hits += float(result[0])
				promised += result[1]
		if shots < 60.0 or absf(hits - promised) / shots > 0.17:
			return "%s: promised %.2f, hit %.2f over %d shots" % [setup, promised / shots, hits / shots, shots]
	return ""


## With nobody looking, the board counts the wait before the shot from the start, so the figure does not sink by itself.
func test_the_board_counts_the_wait() -> String:
	var w := _aimed(3, 1100.0, 70.0, 9.0, 3.0, 0.5)
	w.sensors.contact(w.fire_control.target).last_sight_s = w.clock.time_s() - 4.0
	w.assist.periscope = false
	if not w.command("fire_on_angle", {"tubes": [1]}).ok:
		return "she could not be fired at"
	var first := w.fire_control.hit_chance(w)
	var wait := w.fire_control.time_to_fire(w)
	var last := first
	for i in 5000:
		if w.fire_control.order.is_empty() or w.fire_control.order.started:
			break
		last = w.fire_control.hit_chance(w)
		w.tick()
	return "" if wait > 8.0 and wait < 40.0 and absf(first - last) < 0.04 else "%.2f with %.0f s to go, then %.2f" % [first, wait, last]


func test_a_ship_that_is_late_is_noticed() -> String:
	for slow: bool in [true, false]:
		var w := _aimed(3, 1100.0, 70.0, 9.0, 0.5, 0.05)
		var said: Array = []
		w.event_raised.connect(func(e: Dictionary) -> void:
			if "late on our sights" in e.text:
				said.append(e))
		w.command("fire_on_angle", {"tubes": [1]})
		if slow:
			w.ships[0].base_speed = 4.0
			w.ships[0].speed = 4.0
		for i in 600:
			var c := w.sensors.contact(w.fire_control.target)
			c.last_sight_s = w.clock.time_s()
			c.bearing = w.bearing_to(w.ships[0])
			w.fire_control.step(w)
			w.tick()
		if said.size() != int(slow):
			return "said %d times of a %s ship" % [said.size(), "slow" if slow else "punctual"]
	return ""


## The plot shows our own torpedoes by course and stopwatch, never what really became of them, and never theirs.
func test_our_torpedoes_are_plotted_by_the_stopwatch() -> String:
	var w := SimWorld.create("first_contact", {"seed": 1, "strays": false, "requests": []})
	w.ships.clear()
	w.boat.heading = 90.0
	w.ordnance.launch(w, 1)
	var from := Vector2(w.boat.x, w.boat.y)
	var real: Dictionary = w.ordnance.torpedoes[0]
	real.heading = 97.0
	for i in 5 * 60:
		w.ordnance.step(w, 0.2)
		w.clock.tick_count += 1
	w.ordnance.torpedoes.append(real.merged({"id": "T9", "side": "enemy"}, true))
	var seen: Array = w.snapshot().weapons.running
	if seen.size() != 1:
		return "%d on the plot" % seen.size()
	var t: Dictionary = seen[0]
	var run := Vector2(t.x_m - t.from_x_m, t.y_m - t.from_y_m)
	if absf(run.length() - t.speed_kn * 0.5144 * 60.0) > 5.0 or absf(run.y) > 1.0 or absf(t.course_deg - 90.0) > 0.01:
		return "after a minute it is plotted at %s" % run
	if Vector2(t.from_x_m, t.from_y_m).distance_to(from) > 60.0:
		return "it started somewhere else"
	w.ordnance.watched[0].result = "hit"
	w.ordnance.watched[0].heard_s = w.clock.time_s()
	w.clock.tick_count += 5 * 100
	var later: Dictionary = w.ordnance.crew_view(w)[0]
	return "" if absf(later.x_m - t.x_m) < 0.01 else "it ran on after it hit"
