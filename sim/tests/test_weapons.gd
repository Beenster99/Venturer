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


## Somebody orders fire on the angle, then the boat turns away and all forget it. The tubes must not empty at an old plot later.
func test_a_forgotten_firing_order_lapses() -> String:
	var w := _aimed(3, 1100.0, 70.0, 9.0, 0.5, 0.05)
	w.assist.periscope = false
	w.assist.plot = false
	if not w.command("fire_on_angle", {"tubes": [1]}).ok:
		return "she could not be fired at"
	var control := w.fire_control
	control.input_at = w.clock.time_s()
	control.speed = 0.0    # by our figures she lies still, a little off the angle, so the order would stand for ever
	control.angle = SimUnits.wrap180(control.target_rel(w) + 30.0)
	var said: Array = []
	w.event_raised.connect(func(e: Dictionary) -> void:
		if "Hold fire" in e.text:
			said.append(w.clock.time_s()))
	control.order.armed_s = w.clock.time_s()
	w.clock.tick_count += int(590.0 / SimClock.TICK)
	var before: bool = not control.order.is_empty()
	w.clock.tick_count += int(30.0 / SimClock.TICK)
	control.angle = control.target_rel(w)    # and now the boat turns through the angle
	control.step(w)
	if not before or not control.order.is_empty() or w.stats.fired > 0:
		return "the order stood after ten minutes: %s" % control.order
	return "" if said.size() == 1 else "the crew was told %d times" % said.size()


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


func _quiet() -> SimWorld:
	var w := SimWorld.create("first_contact", {"seed": 1, "strays": false, "requests": []})
	w.ships.clear()
	w.traffic.clear()
	w.sensors.contacts.clear()
	w.air.setup(w, {})
	return w


func _work(w: SimWorld, tube: int, seconds: int, players: int = 1) -> void:
	for i in seconds:
		for player in players:
			w.command("torpedo_service", {"tube": tube}, player + 1)
		for k in 5:
			w.tick()


func test_a_torpedo_is_drawn_checked_and_sent_home() -> String:
	var w := _quiet()
	var t := w.tubes.fish(w, w.tubes.tube(1))
	t.weak = "gyro"
	var told := []
	w.event_raised.connect(func(e: Dictionary) -> void:
		if e.type == "torpedo_checked":
			told.append([e.tube, e.found, e.text]))
	w.command("silent_running", {"on": true})
	_work(w, 1, 15)
	var view: Dictionary = w.snapshot().weapons.tubes[0]
	if view.state != "service" or view.stage != "draw" or view.checked or view.found != "" or "gyro" in str(view):
		return "at 15 s: %s" % view
	if not w.boat.noise_causes.any(func(c: Dictionary) -> bool: return c.id == "torpedo_service"):
		return "moving it makes no noise"
	if w.command("tube_ready", {"tube": 1, "ready": true}).ok or w.command("torpedo_service", {"tube": 2}).ok:
		return "ready with its torpedo out, or two out at once"
	for i in 5 * 20:
		w.tick()
	if absf(w.tubes.tube(1).progress - view.progress) > 0.05 or w.boat.noise_causes.any(func(c: Dictionary) -> bool: return c.id == "torpedo_service"):
		return "it moves or sounds by itself"
	_work(w, 1, 30)
	view = w.snapshot().weapons.tubes[0]
	if view.stage != "check" or not view.checked or view.found != "gyro" or told != [[1, "gyro", ""]]:
		return "at 45 s: %s, %s" % [view, told]
	_work(w, 1, 45)
	view = w.snapshot().weapons.tubes[0]
	if view.state != "loaded" or not w.command("tube_ready", {"tube": 1, "ready": true}).ok:
		return "never home: %s" % view
	return "" if w.tubes.running_of(w, w.tubes.tube(1)).gyro < 0.75 else "it runs no truer"


func test_a_torpedo_left_lying_is_run_home_by_the_sailors() -> String:
	var w := _quiet()
	_work(w, 1, 15)
	w.advice.last_hunt_s = w.clock.time_s()
	for i in 5 * 200:
		w.tick()
		w.advice.last_hunt_s = w.clock.time_s()
	if w.tubes.tube(1).state != "service":
		return "they moved it while we were hunted"
	w.advice.last_hunt_s = -INF
	for i in 5 * 60:
		w.tick()
	var view: Dictionary = w.snapshot().weapons.tubes[0]
	return "" if view.state == "loaded" and not view.checked else str(view)


## Hidden faults are not to change how torpedoes do on the whole.
func test_torpedoes_on_the_whole_run_as_the_books_say() -> String:
	var w := _quiet()
	var many := 6000
	var gyro := 0.0
	var depth := 0.0
	var fails := 0.0
	var weak := 0
	var t := w.tubes.tube(1)
	for i in many:
		w.tubes.put_in(t, "mk8_2star")
		var runs := w.tubes.running_of(w, t)
		gyro += runs.gyro * runs.gyro
		depth += runs.depth * runs.depth
		fails += runs.fails
		weak += int(t.weak != "")
	var book: float = SimData.weapon("mk8_2star").failure_chance
	if absf(gyro / many - 1.0) > 0.06 or absf(depth / many - 1.0) > 0.08 or absf(fails / many - book) > 0.006 or weak < many / 8 or weak > many / 4:
		return "gyro %.3f depth %.3f fails %.4f weak %d" % [gyro / many, depth / many, fails / many, weak]
	return ""


func test_sailors_look_a_torpedo_over_now_and_then() -> String:
	var w := _quiet()
	w.tubes.fish(w, w.tubes.tube(1)).weak = "pistol"
	w.tubes.upkeep_s = SimWeapons.UPKEEP_S - 5.0
	for i in 5 * 10:
		w.tick()
	var t := w.tubes.tube(1)
	return "" if t.weak == "" and not t.checked and w.snapshot().weapons.tubes[0].found == "" else str(t)


func test_a_player_loads_in_silent_running() -> String:
	var w := _quiet()
	var t := w.tubes.tube(1)
	t.state = "empty"
	w.command("silent_running", {"on": true})
	if not w.command("tube_load", {"tube": 1}).ok:
		return "refused"
	var sounds := func() -> bool: return w.boat.noise_causes.any(func(c: Dictionary) -> bool: return c.id == "loading")
	for i in 5 * 30:
		w.tick()
	if t.progress > 0.0 or sounds.call():
		return "the sailors load in silent running"
	var seconds := 0
	while t.state == "loading" and seconds < 1500:
		w.command("lend_hand", {"target": "tube_1"})
		for i in 5:
			w.tick()
		if seconds == 60 and not sounds.call():
			return "it makes no noise"
		seconds += 1
	return "" if seconds > 540 and seconds < 720 else "it took %d s" % seconds
