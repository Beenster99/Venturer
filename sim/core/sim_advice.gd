class_name SimAdvice
extends SimObject
## Works out the warnings, how much danger the crew has reason to think they are in, and the
## points for and against each response. It uses only what the crew knows and never picks one.

var level := "none"
var summary := "All quiet."
var warnings := {}           ## code -> {id, since_s, value}
var last_hunt_s := -999.0


func step_second(w: SimWorld) -> void:
	_judge_threat(w)
	_check_warnings(w)


func _judge_threat(w: SimWorld) -> void:
	var t := w.clock.time_s()
	var before := level
	var warship := false
	var close_hunter := false
	for c in w.sensors.contacts:
		if c.status == "tracked" and is_warship(w, c):
			warship = true
			if w.sensors.behaviour(w, c) == "attacking" and w.sensors.range_to(w, c) < 1500.0:
				close_hunter = true
	if not w.ordnance.charges.is_empty() or t - w.last_blast_s < 45.0 or (w.boat.surfaced() and _being_shot_at(w)):
		level = "under_attack"
		summary = "We are under attack."
		last_hunt_s = t
	elif t - w.last_ping_s < 60.0 or close_hunter:
		level = "hunted"
		summary = "They are searching with asdic." if t - w.last_ping_s < 60.0 else "A warship is coming straight at us, fast."
		last_hunt_s = t
	elif t - last_hunt_s < 300.0:
		level = "hunted"
		summary = "They were on to us a few minutes ago."
	elif warship:
		level = "possible"
		summary = "There is a warship about. No sign it knows we are here."
	else:
		level = "none"
		summary = "All quiet." if w.sensors.contacts.is_empty() else "No sign of danger."
	if level in ["hunted", "under_attack"] and not before in ["hunted", "under_attack"]:
		w.raise("spotted", "alarm", "They know we are here." if level == "under_attack" or t - w.last_ping_s < 60.0 else "I think she is on to us, sir.", {})


func _being_shot_at(w: SimWorld) -> bool:
	return w.ships.any(func(s: SimShip) -> bool: return w.clock.time_s() - s.gun_flash_s < 40.0)


## Only what the evidence supports: an unidentified contact is not called a warship.
func is_warship(w: SimWorld, c: Dictionary) -> bool:
	return c.identity >= 0.2 and w.ship(c.ship).spec().type != "merchant"


func _check_warnings(w: SimWorld) -> void:
	var b := w.boat
	var under := not b.surfaced()
	var safe: float = b.spec().test_depth_m
	_warn(w, "battery_low", b.battery < 0.2, b.battery, "Battery is low, sir.")
	_warn(w, "air_foul", b.air < 0.3, b.air, "The air is getting foul.")
	_warn(w, "too_deep", b.depth > safe + 1.0, b.depth, "We are below our tested depth.")
	_warn(w, "shallow", under and w.chart_depth(b.x, b.y) - b.depth < 12.0, w.chart_depth(b.x, b.y) - b.depth, "The bottom is close.")
	_warn(w, "noisy", b.noise_level() > 0.45 and level != "none" and under, b.noise_level(), "We are easy to hear.")
	var trim := b.weight_excess() if under else 0.0
	_warn(w, "trim_heavy", under and b.main_ballast > 0.98 and trim > 4.0, trim, "She is heavy.")
	_warn(w, "trim_light", under and b.main_ballast > 0.98 and trim < -4.0, trim, "She is light.")
	_warn(w, "hp_air_low", b.hp_air < 0.25, b.hp_air, "High-pressure air is low.")
	_warn(w, "periscope_exposed", w.sensors.exposed_s > 25.0 and w.environment.daylight > 0.3, w.sensors.exposed_s, "Periscope has been up a long time.")
	_warn(w, "solution_stale", w.fire_control.stale(w) and w.stance in ["attack", "defend"], 0.0, "The firing angle is out of date.")


func _warn(w: SimWorld, code: String, on: bool, value: float, text: String) -> void:
	if on:
		if not warnings.has(code):
			warnings[code] = {"id": code, "since_s": w.clock.time_s(), "value": value}
			w.raise("warning", "warning", text, {"code": code})
		warnings[code].value = value
	elif warnings.has(code) and w.clock.time_s() - warnings[code].since_s > 8.0:
		warnings.erase(code)


func threat_view(w: SimWorld) -> Dictionary:
	return {"level": level, "hearing_asdic": w.clock.time_s() - w.last_ping_s < 10.0, "charges_in_water": not w.ordnance.charges.is_empty(), "summary": summary}


func decision_view(w: SimWorld) -> Dictionary:
	var target := {}
	var hunter := {}
	for c in w.sensors.contacts:
		if not c.status in ["tracked", "fading"]:
			continue
		if is_warship(w, c):
			if hunter.is_empty() or w.sensors.range_to(w, c) < w.sensors.range_to(w, hunter):
				hunter = c
		elif target.is_empty() or c.identity > target.identity:
			target = c
	var active: bool = not target.is_empty() or not hunter.is_empty()
	var view := {"active": active, "contact": null, "stance": w.stance if w.stance != "" else null, "options": {}}
	if not active:
		return view
	view.contact = hunter.id if target.is_empty() or (level in ["hunted", "under_attack"] and not hunter.is_empty()) else target.id
	view.options = {"attack": _attack(w, target, hunter), "defend": _defend(w, hunter), "run": _run(w, hunter), "hide": _hide(w, hunter)}
	for key in view.options:
		var o: Dictionary = view.options[key]
		var balance: int = o["for"].size() - o.against.size()
		o.outlook = "good" if balance >= 1 else ("fair" if balance == 0 else "poor")
	return view


func _pair(good: Array, bad: Array) -> Dictionary:
	return {"for": good, "against": bad}


func _add(when: bool, list: Array, text: String) -> void:
	if when:
		list.append(text)


func _attack(w: SimWorld, target: Dictionary, hunter: Dictionary) -> Dictionary:
	var good: Array = []
	var bad: Array = []
	var c := target if not target.is_empty() else hunter
	var gap := w.sensors.range_to(w, c)
	_add(level == "none" or level == "possible", good, "They do not seem to know we are here")
	_add(gap < 4000.0, good, "The target may be in torpedo range")
	_add(c.identity > 0.6 and target.size() > 0, good, "The target is worth a torpedo")
	_add(target.is_empty(), bad, "There is no cargo ship to aim at")
	_add(gap > 7000.0, bad, "She is a long way off")
	_add(c.course_err > 25.0, bad, "We do not know her course well enough yet")
	_add(w.tubes.loaded_tubes().size() < 3, bad, "Few tubes are loaded")
	_add(not hunter.is_empty() and w.sensors.range_to(w, hunter) < 2500.0, bad, "A warship is close, and firing gives us away")
	return _pair(good, bad)


func _defend(w: SimWorld, hunter: Dictionary) -> Dictionary:
	var good: Array = []
	var bad: Array = []
	if hunter.is_empty():
		return _pair([], ["There is no warship to fight"])
	var gap := w.sensors.range_to(w, hunter)
	_add(level in ["hunted", "under_attack"], good, "They have found us, so there is less to lose")
	_add(hunter.speed < 9.0, good, "She is moving slowly, which makes an easier shot")
	_add(w.boat.battery < 0.25 or w.boat.air < 0.35, good, "We cannot stay down much longer")
	_add(level in ["none", "possible"], bad, "She has not found us")
	_add(gap > 3000.0, bad, "She is too far off for a good shot")
	_add(hunter.speed > 15.0, bad, "She is fast and hard to hit")
	_add(w.boat.depth > w.boat.spec().periscope_depth_m + 15.0, bad, "We would have to come up to fire")
	_add(w.tubes.loaded_tubes().size() < 2, bad, "Few tubes are loaded")
	return _pair(good, bad)


func _run(w: SimWorld, hunter: Dictionary) -> Dictionary:
	var good: Array = []
	var bad: Array = []
	var dark: bool = w.environment.daylight < 0.25
	var gap := w.sensors.range_to(w, hunter) if not hunter.is_empty() else 99999.0
	_add(gap > 6000.0, good, "We have a head start")
	_add(dark, good, "It is dark enough to run on the surface")
	_add(w.boat.battery > 0.6, good, "The battery can stand it")
	_add(w.boat.battery < 0.3 and not dark, bad, "The battery will not last at speed")
	_add(gap < 3000.0, bad, "She is close enough to hear us speed up")
	_add(not dark, bad, "In daylight we would have to stay under")
	_add(not hunter.is_empty() and hunter.speed_err < 3.0 and hunter.speed > 15.0, bad, "She is faster than we are")
	return _pair(good, bad)


func _hide(w: SimWorld, hunter: Dictionary) -> Dictionary:
	var good: Array = []
	var bad: Array = []
	var water := w.chart_depth(w.boat.x, w.boat.y)
	_add(water > w.boat.spec().test_depth_m + 15.0, good, "There is deep water under us")
	_add(w.boat.battery > 0.45 and w.boat.air > 0.5, good, "We have battery and air to wait")
	_add(w.boat.measured_layer, good, "There is a colder layer to hide beneath")
	_add(w.environment.sea_state > 3.5, good, "The rough sea covers our noise")
	_add(w.boat.battery < 0.25, bad, "The battery is low")
	_add(w.boat.air < 0.35, bad, "The air is foul")
	_add(water < 60.0, bad, "The water is shallow")
	_add(w.boat.water_t() > 15.0, bad, "We are taking in water")
	_add(hunter.is_empty(), bad, "Waiting lets the target get away")
	return _pair(good, bad)
