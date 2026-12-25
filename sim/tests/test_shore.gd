extends RefCounted
## What stands on the coast, and bearings on it.


func _off(kind: String, metres: float) -> Array:
	for number in range(1, 40):
		var w := SimWorld.create("north_of_crete", {"seed": number, "requests": []})
		var found := w.shore.landmarks.filter(func(m: Dictionary) -> bool: return m.kind == kind)
		if found.is_empty():
			continue
		var m: Dictionary = found[0]
		w.ships.clear()
		w.traffic.clear()
		w.air.setup(w, {})
		w.environment.daylight = 1.0
		w.environment.visibility_m = 20000.0
		_stand(w, m, 0.0, metres)
		w.boat.depth = w.boat.spec().draught_m
		w.boat.main_ballast = 0.0
		w.boat.main_vents_open = false
		w.boat.was_surfaced = true
		w.sensors.scope = ""
		if w.shore.can_see(w, m) and w.boat.surfaced():
			return [w, m]
	return []


func _stand(w: SimWorld, m: Dictionary, turn: float, metres: float) -> void:
	var out := deg_to_rad(m.heading + turn)
	w.boat.x = m.x + sin(out) * metres
	w.boat.y = m.y + cos(out) * metres


func _observe(w: SimWorld, m: Dictionary, beside: float = 0.5) -> Dictionary:
	w.command("bridge_sight", {"bearing_deg": SimUnits.wrap360(w.bearing_to_point(m.x, m.y) + beside)})
	return w.command("observe")


func test_the_same_things_stand_on_the_same_coast() -> String:
	var place := ["off_norway", "land"]
	var a := SimWorld.create("off_norway", {"seed": SimTerrain.seed_for(place, 1), "requests": []})
	var b := SimWorld.create("off_norway", {"seed": SimTerrain.seed_for(place, 2), "requests": []})
	var where := func(w: SimWorld) -> Array: return w.shore.scene().map(func(m: Dictionary) -> Array: return [m.kind, m.x, m.y])
	if where.call(a) != where.call(b) or a.shore.landmarks.size() < 2 or a.shore.landmarks.size() > 4:
		return "the coast has changed: %s, %s" % [where.call(a), where.call(b)]
	for m: Dictionary in a.shore.landmarks:
		if a.terrain.land_m(m.x, m.y) <= 0.0:
			return "%s stands in the sea" % m.kind
	if not SimWorld.create("off_norway", {"seed": 3, "strays": false}).shore.landmarks.is_empty():
		return "an empty coast is not empty"
	return ""


func test_two_bearings_show_where_it_stands() -> String:
	var found := _off("watch_tower", 5000.0)
	if found.is_empty():
		return "no tower in sight of the sea"
	var w: SimWorld = found[0]
	var m: Dictionary = found[1]
	var told := []
	w.event_raised.connect(func(e: Dictionary) -> void: told.append(e))
	if not w.snapshot().sea.marks.is_empty() or _observe(w, m, 3.0).ok:
		return "known before anybody has looked at it"
	if not _observe(w, m).ok or told[-1].type != "shore_bearing" or told[-1].text != "" or told[-1].lines != 1:
		return "no bearing: %s" % [told]
	_observe(w, m)
	var mark: Dictionary = w.snapshot().sea.marks[0]
	if mark.lines.size() != 1 or mark.place != null or absf(SimUnits.wrap180(mark.lines[0].bearing_deg - w.bearing_to_point(m.x, m.y))) > 3.5:
		return "two bearings from one spot: %s" % mark
	for turn: float in [8.0, 16.0, 24.0, 32.0, -8.0, -16.0, -24.0, -32.0]:
		_stand(w, m, turn, 5000.0)
		if w.shore.can_see(w, m):
			_observe(w, m)
	mark = w.snapshot().sea.marks[0]
	if mark.lines.size() < 2 or mark.place == null:
		return "never fixed: %s" % mark
	var off := Vector2(mark.place.x_m - m.x, mark.place.y_m - m.y).length()
	return "" if off < maxf(4.0 * mark.error_m, 60.0) else "%.0f m out and thought to be %.0f" % [off, mark.error_m]


## What is said of the error has to be true: over many trials, about as far out as it says, wide angle or thin.
func test_the_error_of_a_fix_is_honest() -> String:
	var draw := RandomNumberGenerator.new()
	draw.seed = 5
	for apart: float in [600.0, 1500.0, 5000.0]:
		var ratio := 0.0
		var said := 0.0
		var many := 0
		for i in 400:
			var lines := []
			for x: float in [-apart * 0.5, apart * 0.5]:
				lines.append({"x_m": x, "y_m": 0.0, "bearing_deg": SimUnits.wrap360(SimUnits.bearing(-x, 6000.0) + draw.randfn(0.0, 0.7)), "err": 0.7})
			var fix := SimShore.crossing(lines)
			if fix.is_empty():
				continue
			many += 1
			said += fix.error_m
			ratio += pow(fix.at.distance_to(Vector2(0.0, 6000.0)) / fix.error_m, 2.0)
		if many < 300 or sqrt(ratio / many) < 0.6 or sqrt(ratio / many) > 1.6:
			return "%.0f m apart: %d fixes, said %.0f, ratio %.2f" % [apart, many, said / maxi(many, 1), sqrt(ratio / maxi(many, 1))]
	return "" if SimShore.crossing([{"x_m": 0.0, "y_m": 0.0, "bearing_deg": 350.0, "err": 0.7}, {"x_m": 900.0, "y_m": 0.0, "bearing_deg": 10.0, "err": 0.7}]).is_empty() else "lines that part have crossed"


func test_a_battery_wakes_fires_and_gives_over() -> String:
	var found := _off("battery", 4500.0)
	if found.is_empty():
		return "no battery in sight of the sea"
	var w: SimWorld = found[0]
	var m: Dictionary = found[1]
	var told := []
	w.event_raised.connect(func(e: Dictionary) -> void:
		if e.type in ["sighting", "gun_fired"]:
			told.append([e.type, e.get("kind", ""), w.clock.time_s()]))
	for s in 3000:
		w.environment.daylight = 1.0
		w.shore.step_second(w)
		w.clock.tick_count += 5
	var flares := told.filter(func(e: Array) -> bool: return e[1] == "flare")
	var shots := told.filter(func(e: Array) -> bool: return e[0] == "gun_fired")
	if flares.is_empty() or shots.size() < 5 or shots[0][2] - flares[0][2] < 149.0:
		return "%d flares, %d shots" % [flares.size(), shots.size()]
	var fired := shots.size()
	_stand(w, m, 0.0, 7500.0)
	for s in 100:
		w.shore.step_second(w)
		w.clock.tick_count += 5
	shots = told.filter(func(e: Array) -> bool: return e[0] == "gun_fired")
	return "" if shots.size() == fired else "it fires beyond its reach"


func test_a_mark_is_kept_in_the_save() -> String:
	var found := _off("lighthouse", 6000.0)
	if found.is_empty():
		return "no lighthouse in sight of the sea"
	var w: SimWorld = found[0]
	_observe(w, found[1])
	var back := SimWorld.from_save(w.save_state())
	if back.snapshot().sea.marks != w.snapshot().sea.marks or back.scene_state().landmarks != w.scene_state().landmarks or w.snapshot().sea.marks.size() != 1:
		return "the marks are lost"
	var old := w.save_state()
	old.parts.erase("shore")
	var older := SimWorld.from_save(old)
	return "" if older.shore.laid and older.shore.landmarks.all(func(m: Dictionary) -> bool: return m.kind != "battery") else "an older save has guns beside the boat"


func test_beaches_lie_clear_of_batteries_and_a_request_brings_its_own() -> String:
	var own := 0
	for number in 40:
		for kind: String in ["landing", "shell"]:
			var w := SimWorld.create("off_norway", {"seed": number + 1, "requests": [{"id": "Q1", "kind": kind, "level": 5}]})
			if w.requests.list.is_empty():
				continue
			var r: Dictionary = w.requests.list[0]
			var near := w.shore.landmarks.filter(func(m: Dictionary) -> bool: return m.kind == "battery" and Vector2(m.x - r.x, m.y - r.y).length() < SimShore.CLEAR_M)
			if near.size() != int(r.get("battery", false)):
				return "seed %d, %s: %d batteries by the beach" % [number + 1, kind, near.size()]
			own += near.size()
	return "" if own > 5 else "no request has guns beside it"


func test_a_bearing_through_the_periscope_and_a_ship_that_comes_first() -> String:
	var found := _off("watch_tower", 4000.0)
	var w: SimWorld = found[0]
	var m: Dictionary = found[1]
	w.boat.depth = w.boat.spec().periscope_depth_m
	w.sensors.scope_bearing = w.bearing_to_point(m.x, m.y)
	if w.command("observe").ok:
		return "a bearing with the periscope down"
	w.sensors.scope = "attack"
	w.sensors.eye_height = 1.2
	w.sensors.high_power = true
	if not w.shore.can_see(w, m) or not w.command("observe").ok or w.shore.marks.size() != 1:
		return "no bearing through the periscope"
	w._add_ship({"id": "in the way", "ship": "cargo_steamer", "range_m": 2000, "bearing_deg": 0, "course_deg": 90, "speed_kn": 8})
	var s: SimShip = w.ships[-1]
	var way := deg_to_rad(w.sensors.scope_bearing + 1.0)
	s.x = w.boat.x + sin(way) * 2000.0
	s.y = w.boat.y + cos(way) * 2000.0
	w.shore.marks.clear()
	return "" if w.command("observe").ok and w.shore.marks.is_empty() and w.sensors.contacts.size() == 1 else "the ship on the crosswire does not come first"


## Whoever comes up again within reach of guns that are awake has time to go down, and the first shot is only a warning.
func test_guns_warn_before_they_hit_and_need_to_see() -> String:
	var found := _off("battery", 3500.0)
	if found.is_empty():
		return "no battery in sight of the sea"
	var w: SimWorld = found[0]
	var m: Dictionary = found[1]
	var told := []
	w.event_raised.connect(func(e: Dictionary) -> void:
		if e.type in ["gun_fired", "gun_hit"]:
			told.append([e.type, w.clock.time_s()]))
	for go in 40:
		told.clear()
		w.boat.depth = 40.0
		m.alert_s = w.clock.time_s()
		var up := 0.0
		for s in 500:
			if s == 300:
				w.boat.depth = w.boat.spec().draught_m
				up = w.clock.time_s()
			w.shore.step_second(w)
			w.clock.tick_count += 5
		if told.size() < 3 or told[0][1] - up < 40.0 or told[1][0] != "gun_fired":
			return "came up at %.0f: %s" % [up, told.slice(0, 4)]
	told.clear()
	w.environment.visibility_m = 2000.0
	for s in 300:
		w.shore.step_second(w)
		w.clock.tick_count += 5
	return "" if told.is_empty() else "it fires into the fog"
