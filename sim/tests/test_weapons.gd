extends RefCounted
## A perfect set-up must hit, and the odds shown to the crew must be honest.


## Fires one torpedo at a steady ship. `error` is how far wrong the crew's numbers are, in standard deviations.
func _shot(seed_value: int, distance: float, angle_on_bow: float, speed: float, course_err: float, speed_err: float) -> Array:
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
