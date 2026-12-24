class_name SimWireless
extends SimObject
## Signals from base, and what else the crew is told at sea. Each says what somebody believes he saw, with the time he
## saw it. Some are wrong, and one received late is stale. Base sends on a timetable; a boat too deep hears nothing until
## she comes up, and then gets the lot.

const WRONG := 0.3
const DAY_REACH_M := 45000.0

var next_s := INF
var waiting: Array = []       ## sent, but we were too deep
var received: Array = []      ## {id, t, text, place}
var next_id := 1
var on := false
var sent_s := -INF            ## when we last sent something
var reported: Array = []      ## contacts we have told base about


func setup(w: SimWorld, wanted: bool) -> void:
	on = wanted
	if on:
		next_s = w.rng.randf_range(1800.0, 12000.0)


func step_second(w: SimWorld) -> void:
	if not on:
		return
	var t := w.clock.time_s()
	if t >= next_s:
		next_s = t + w.rng.randf_range(7000.0, 17000.0)
		var message := _compose(w)
		if not message.is_empty():
			waiting.append(message)
	if not waiting.is_empty() and w.boat.depth < w.boat.spec().periscope_depth_m + 3.0 and w.tick_second % 15 == 0:
		_receive(w, waiting.pop_front(), "Signal from base. ")


func _receive(w: SimWorld, message: Dictionary, opening: String) -> void:
	message.id = "W%d" % next_id
	next_id += 1
	message.t = w.clock.time_s()
	message.erase("what")
	received.append(message)
	w.raise("wireless", "notice", opening + message.text, {"signal": message.id})


func _compose(w: SimWorld) -> Dictionary:
	var luck := w.rng.randf()
	if luck < 0.18 and not w.weather.climate.is_empty():
		return _forecast(w)
	if luck < 0.18 + WRONG * 0.8:
		return _mistake(w)
	var real := _something_real(w)
	return real if not real.is_empty() else (_mistake(w) if luck < 0.6 else {})


func _forecast(w: SimWorld) -> Dictionary:
	var word: String = w.weather.word_next if w.rng.randf() < 0.75 else w.weather.climate.weather[0]
	return {"text": "Forecast for your area: %s, sea %s." % [word if word != "" else "no change", "rising" if w.weather.to.get("sea_state", 0.0) > w.environment.sea_state + 0.3 else "much as now"], "place": null}


## Ships that somebody could have seen: at sea now, big enough to be worth a signal.
func _something_real(w: SimWorld) -> Dictionary:
	var worth := w.ships.filter(func(s: SimShip) -> bool:
		return not s.sunk and not s.submerged() and s.spec().type in ["merchant", "warship", "submarine"] and not s.spec().has("protected") and w.distance_to(s) > 9000.0 and Vector2(s.x, s.y).length() < DAY_REACH_M)
	if worth.is_empty():
		return {}
	var s: SimShip = worth[w.rng.randi() % worth.size()]
	var ago := w.rng.randf_range(1200.0, 5400.0)
	var back: float = s.speed * SimUnits.KN_TO_MPS * ago
	var rad := deg_to_rad(s.base_course)
	var with := w.ships.filter(func(o: SimShip) -> bool: return not o.sunk and Vector2(o.x - s.x, o.y - s.y).length() < 4000.0).size()
	var kind: String = {"warship": "a large warship", "submarine": "a submarine on the surface, not one of ours"}.get(s.spec().type, "a ship alone" if with < 2 else ("two ships" if with == 2 else "a convoy, perhaps %d ships" % maxi(2, with + w.rng.randi_range(-1, 1))))
	return _seen_at(w, kind, s.x - sin(rad) * back, s.y - cos(rad) * back, s.base_course + w.rng.randfn(0.0, 12.0), s.speed + w.rng.randfn(0.0, 1.5), ago)


## Fishing boats taken for a convoy, a rain cloud, a wrong square on the chart.
func _mistake(w: SimWorld) -> Dictionary:
	var way := w.rng.randf_range(0.0, TAU)
	var far := w.rng.randf_range(9000.0, 26000.0)
	var kind: String = ["two ships", "a convoy, perhaps %d ships" % w.rng.randi_range(3, 5), "a ship alone", "a submarine on the surface, not one of ours", "a large warship"][mini(w.rng.randi() % 7, 4) if w.rng.randf() < 0.4 else w.rng.randi() % 3]
	return _seen_at(w, kind, sin(way) * far, cos(way) * far, w.rng.randf_range(0.0, 360.0), w.rng.randf_range(7.0, 12.0), w.rng.randf_range(1200.0, 5400.0))


func _seen_at(w: SimWorld, kind: String, x: float, y: float, course: float, knots: float, ago: float) -> Dictionary:
	var error := w.rng.randf_range(1500.0, 4500.0)
	x += w.rng.randfn(0.0, error * 0.6)
	y += w.rng.randfn(0.0, error * 0.6)
	course = SimUnits.wrap360(snappedf(course, 10.0))
	var seen := w.clock.time_s() - ago
	var at := fposmod(w.clock.time_of_day_h() - ago / 3600.0, 24.0)
	var sources := ["Another submarine reports", "Coast watcher reports" if w.theatre == "norway" else "Direction finding places"]
	if w.environment.daylight > 0.3:
		sources.append("Aircraft reports")
	var from_us: String = sources[w.rng.randi() % sources.size()]
	return {"what": kind, "text": "%s %s at %02d%02d, steering about %03d, %d knots." % [from_us, kind, int(at), int(fposmod(at, 1.0) * 60.0), roundi(course) % 360, maxi(4, roundi(knots))],
		"place": {"x_m": x, "y_m": y, "error_m": error * 1.6, "seen_s": seen, "course_deg": course, "speed_kn": maxf(4.0, knots)}}


## Our own signal. Base is glad of it, and so is every direction finder in range.
func report(w: SimWorld, id: String) -> String:
	var c := w.sensors.contact(id)
	if c.is_empty() or c.last_sight_s <= 0.0:
		return "Nobody has seen her. There is nothing to report yet."
	if not w.boat.surfaced():
		return "Surface first. The aerial has to be clear of the water."
	if w.clock.time_s() < sent_s + 300.0:
		return "The last signal is hardly away."
	sent_s = w.clock.time_s()
	if not id in reported:
		reported.append(id)
	w.raise("wireless_sent", "notice", "Signal sent.", {"contact": id})
	if w.rng.randf() < 0.4:
		w.signals.append({"at_s": w.clock.time_s() + w.rng.randf_range(200.0, 900.0), "from": "", "x": w.boat.x + w.rng.randfn(0.0, 2500.0), "y": w.boat.y + w.rng.randfn(0.0, 2500.0), "error_m": 4000.0})
	SimErrands.reported(w, w.requests, c)
	return ""


## A frightened man will say something. It is not always so.
func prisoner_talks(w: SimWorld) -> void:
	var real := _something_real(w)
	var told := real if not real.is_empty() and w.rng.randf() < 0.6 else _mistake(w)
	told.text = "He says they were to meet %s, steering about %03d. He marks a place on the chart." % [told.what, roundi(told.place.course_deg) % 360]
	_receive(w, told, "One of the prisoners talks. ")


func snapshot() -> Array:
	return received.map(func(m: Dictionary) -> Dictionary: return m.duplicate(true))
