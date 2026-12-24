extends RefCounted
## Patrol areas, coasts, seasons, the exercise area and refusing old saves.


func _norway(options: Dictionary = {}) -> SimWorld:
	return SimWorld.create("off_norway", {"strays": false, "seed": 4}.merged(options, true))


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


func test_the_enemy_changes_with_the_years() -> String:
	for id: String in SimWorld.scenario_ids():
		var data := SimData.scenario(id)
		if data.get("training", false):
			continue
		var next: String = data.dates[0]
		for p: Dictionary in data.years:
			if p.from != next:
				return "%s: nothing is said about %s" % [id, next]
			next = Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(p.to) + 86400)
			if not p.known.has_all(["traffic", "escorts", "aircraft", "water"]):
				return "%s from %s: the staff knows too little" % [id, p.from]
			for date: String in [p.from, p.to]:
				var then := SimTraffic.on_date(data, date)
				var groups: Array = [then.ships] + then.traffic.map(func(s: Dictionary) -> Array: return s.ships)
				if then.traffic.size() < 2:
					return "%s is empty on %s" % [id, date]
				for group: Array in groups:
					for s: Dictionary in group:
						if not SimSensors.serves(SimData.ship(s.ship), data.area.theatre, date.left(7)):
							return "%s: %s was not there on %s" % [id, s.ship, date]
				if p.known.aircraft.begins_with("None") != then.get("aircraft", {}).is_empty():
					return "%s on %s: the staff is wrong about aircraft" % [id, date]
		if Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(data.dates[1]) + 86400) != next:
			return "%s: the periods end on the wrong day" % id
	return ""


func test_convoys_differ_between_years() -> String:
	var seen := {}
	for date: String in ["1940-08-10", "1942-07-10", "1944-02-10"]:
		var hunters := 0
		for seed_value in range(1, 13):
			var w := SimWorld.create("off_lister", {"seed": seed_value, "date": date})
			hunters += w.ships.filter(func(s: SimShip) -> bool: return s.is_escort()).size()
			for i in 5 * 60:
				w.tick()
			if w.ships.any(func(s: SimShip) -> bool: return w.terrain.depth_m(s.x, s.y) < 8.0):
				return "a ship starts on land on %s" % date
		seen[date] = hunters
	return "" if seen["1940-08-10"] < seen["1942-07-10"] and seen["1942-07-10"] < seen["1944-02-10"] else "escorts by year %s" % seen


func test_radar_finds_a_boat_in_the_dark() -> String:
	var found := {}
	for date: String in ["1942-11-14", "1944-11-14"]:
		var n := 0
		for seed_value in range(1, 9):
			var w := SimWorld.create("off_norway", {"strays": false, "seed": seed_value, "date": date})
			w.ships.clear()
			w.traffic.clear()
			w.environment.moon = 0.0
			w.environment.daylight = 0.0
			w.environment.sea_state = 2.0
			w._add_ship({"id": "m", "ship": "m35", "bearing_deg": 0.0, "range_m": 2900.0, "course_deg": 90.0, "speed_kn": 2.0})
			w.boat.depth = w.boat.spec().draught_m
			for i in 120:
				w.ships[0]._look(w)
			n += int(w.ships[0].alert > 0.3)
		found[date] = n
	return "" if found["1942-11-14"] <= 2 and found["1944-11-14"] >= 6 else "found by %s" % found


func test_half_a_screen_stays_with_its_convoy() -> String:
	var w := SimWorld.create("off_lister", {"strays": false, "seed": 3, "date": "1944-02-10"})
	w.ships.clear()
	w.traffic.clear()
	w.boat.depth = 40.0
	w._add_ship({"id": "convoy", "ship": "ore_steamer", "bearing_deg": 0.0, "range_m": 3000.0, "course_deg": 90.0, "speed_kn": 8.0})
	for i in 4:
		w._add_ship({"id": "escort %d" % i, "ship": "m35", "ward": "convoy", "bearing_deg": 20.0 * i, "range_m": 1500.0 + 200.0 * i, "course_deg": 90.0, "speed_kn": 8.0})
	for s: SimShip in w.ships:
		s.alarm(w, w.boat.x, w.boat.y, 200.0)
	var attacking := 0
	var crowded := 0
	for i in 5 * 900:
		w.tick()
		var screen: Array = w.ships.filter(func(s: SimShip) -> bool: return s.is_escort())
		crowded += int(screen.filter(func(s: SimShip) -> bool: return s.hunting()).size() > 2)
		attacking = maxi(attacking, screen.filter(func(s: SimShip) -> bool: return s.hunting()).size())
	if crowded > 5 * 15:
		return "more than two hunted for %d s" % (crowded / 5.0)
	return "" if attacking > 0 else "nobody hunted"


func test_great_ships_only_where_they_were() -> String:
	for case: Array in [["vestfjord", "1943-04-10", ["scharnhorst", "tirpitz"]], ["vestfjord", "1943-11-10", ["scharnhorst"]], ["vestfjord", "1944-03-10", []], ["off_norway", "1942-07-10", ["admiral_hipper", "tirpitz"]]]:
		var data := SimTraffic.on_date(SimData.scenario(case[0]), case[1])
		var met := []
		for group: Array in [data.ships] + data.traffic.map(func(s: Dictionary) -> Array: return s.ships):
			for s: Dictionary in group:
				if SimData.ship(s.ship).type == "warship" and not s.ship in met:
					met.append(s.ship)
		met.sort()
		if met != case[2]:
			return "%s on %s: %s" % [case[0], case[1], met]
	return ""


func test_a_close_charge_opens_the_nearest_rooms() -> String:
	var near := 0
	var far := 0
	for seed_value in range(1, 41):
		var w := SimWorld.create("off_naples", {"seed": seed_value})
		w.boat.blast(w, 7.0, 7.0, 1.0)
		near += int(w.boat.compartments.tube_space.leak > 0.0)
		far += int(w.boat.compartments.after_ends.leak > 0.0)
	return "" if near > 30 and far < 10 else "bow %d, stern %d of 40" % [near, far]


## Sliding on too slowly to feel it must not leave the crew wondering why she does not move.
func test_a_boat_that_slides_on_gently_is_told_so() -> String:
	for order: String in ["half", "slow"]:
		var w := _norway()
		w.ships.clear()
		w.traffic.clear()
		var inward := w.terrain._coast.place(0.0, 0.0).normalized()
		var at := 0.0
		while w.terrain.depth_m(inward.x * at, inward.y * at) > w.boat.spec().draught_m + 0.3:
			at += 1.0
		w.boat.x = inward.x * at
		w.boat.y = inward.y * at
		w.boat.heading = rad_to_deg(atan2(inward.x, inward.y))
		w.boat.heading_order = w.boat.heading
		w.boat.depth = w.boat.spec().draught_m
		w.boat.depth_order = w.boat.depth
		w.boat.main_ballast = 0.0
		w.boat.main_vents_open = false
		w.boat.speed = 0.0
		w.boat.telegraph = order
		var told := []
		w.event_raised.connect(func(e: Dictionary) -> void:
			if e.type == "aground":
				told.append(w.clock.time_s()))
		for i in 5 * 240:
			w.tick()
		if told.size() < 3 or told.size() > 5 or not w.snapshot().boat.aground:
			return "%s: told %s, %.1f kn, %s" % [order, told, w.boat.speed, w.boat.aground]
		w.boat.telegraph = "stop"
		var before := told.size()
		for i in 5 * 120:
			w.tick()
		if told.size() != before or not w.boat.aground:
			return "stopped, and still told, or no longer aground"
		w.boat.telegraph = "slow_astern"
		for i in 5 * 200:
			w.tick()
		if w.boat.aground or told.size() != before:
			return "%s: off again and still aground (%.1f kn)" % [order, w.boat.speed]
	return ""
