extends RefCounted
## Patrol areas, coasts, seasons, the exercise area and refusing old saves.


func _norway(options: Dictionary = {}) -> SimWorld:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sim/tests/situations/off_norway.json"))
	return SimWorld.create("off_norway", {"seed": 4, "scenario_data": data}.merged(options))


func test_every_area_builds_through_its_dates() -> String:
	for id in SimWorld.scenario_ids():
		var data := SimData.scenario(id)
		for date in data.dates:
			var w := SimWorld.create(id, {"seed": 3, "date": date})
			for i in 300:
				w.tick()
			if w.clock.snapshot().date != date or not w.boat.alive:
				return "%s on %s went wrong" % [id, date]
			if not data.area.has_all(["lon", "lat", "theatre"]):
				return "%s has no place on the map" % id
	return ""


func test_ships_keep_off_the_shore() -> String:
	for seed_value in [1, 2, 3]:
		var w := _norway({"seed": seed_value})
		for i in 5 * 3600 * 3:
			w.tick()
			if i % 50 == 0:
				for s: SimShip in w.ships:
					if w.terrain.depth_m(s.x, s.y) < 8.0:
						return "%s is ashore after %d s" % [s.id, w.clock.time_s()]
			if not w.outcome.is_empty():
				break
	return ""


func test_boat_runs_aground_and_backs_off() -> String:
	var w := _norway()
	w.ships.clear()
	w.traffic.clear()
	var land := w.terrain._coast.place(0.0, 0.0)
	var inward := land.normalized()
	var at := 0.0
	while w.terrain.depth_m(inward.x * at, inward.y * at) > 25.0:
		at += 20.0
	at -= 600.0
	w.boat.x = inward.x * at
	w.boat.y = inward.y * at
	w.boat.heading = rad_to_deg(atan2(inward.x, inward.y))
	w.boat.heading_order = w.boat.heading
	w.boat.depth = w.boat.spec().draught_m
	w.boat.depth_order = w.boat.depth
	w.boat.main_ballast = 0.0
	w.boat.main_vents_open = false
	w.boat.telegraph = "slow"
	var told := []
	w.event_raised.connect(func(e: Dictionary) -> void: told.append(e.type))
	for i in 5 * 1800:
		w.tick()
		if "aground" in told:
			break
	if "aground" not in told:
		return "she sailed over the land"
	if w.terrain.land_m(w.boat.x, w.boat.y) > 0.0:
		return "she is on dry land"
	var from := Vector2(w.boat.x, w.boat.y)
	w.boat.telegraph = "slow_astern"
	for i in 5 * 300:
		w.tick()
	return "" if from.distance_to(Vector2(w.boat.x, w.boat.y)) > 40.0 else "she cannot back off (%s kn)" % w.boat.speed


func test_seasons_differ_and_run_smoothly() -> String:
	var january := SimWorld.climate("first_contact", 1)
	var july := SimWorld.climate("first_contact", 7)
	if january.sea_state[0] <= july.sea_state[1] or january.visibility_m[1] >= july.visibility_m[1]:
		return "winter is no rougher than summer"
	for month in range(1, 13):
		var c := SimWorld.climate("first_contact", month)
		if not c.has_all(["weather", "sea_state", "visibility_m", "layer_depth_m", "water_depth_m"]):
			return "month %d is incomplete" % month
	return "" if absf(SimWorld._moonlight(Time.get_unix_time_from_datetime_string("1942-03-03T00:00:00")) - 1.0) < 0.03 else "the full moon of March 1942 is missing"


func test_exercise_area_is_harmless() -> String:
	var w := SimWorld.create("training", {"seed": 2})
	var target: SimShip = w.ships[0]
	target.hurt(w, 5.0, "torpedo")
	target.alarm(w, 0.0, 0.0, 10.0)
	for i in 5 * 5400:
		w.tick()
	if target.health < 1.0 or target.alarmed_at >= 0.0 or w.ships.size() != 1:
		return "the exercise was taken seriously"
	return "" if w.distance_to(target) < 12000.0 and w.boat.hull >= 1.0 else "the target ship wandered off, or the boat was hurt"


func test_old_saves_are_refused() -> String:
	var save := SimWorld.create("training", {"seed": 2}).save_state()
	if SimWorld.from_save(save) == null or not SimWorld.from_save(save).training:
		return "a good save was refused or lost something"
	save.format = 1
	return "" if SimWorld.from_save(save) == null and SimWorld.from_save({}) == null else "an unreadable save was accepted"
