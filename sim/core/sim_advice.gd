class_name SimAdvice
extends SimObject
## Works out the warnings, how much danger the crew has reason to think they are in, and the plain
## evidence in front of them. It uses only what the crew knows and never suggests what to do.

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
	if not w.ordnance.incoming(w).is_empty():
		level = "under_attack"
		summary = "There is a torpedo in the water, and it is not ours."
		last_hunt_s = t
	elif not w.ordnance.charges.is_empty() or t - w.last_blast_s < 45.0 or (w.boat.surfaced() and _being_shot_at(w)):
		level = "under_attack"
		summary = "We are under attack."
		last_hunt_s = t
	elif t - w.last_ping_s < 60.0 or close_hunter:
		level = "hunted"
		summary = "They are searching with asdic." if t - w.last_ping_s < 60.0 else "A warship is coming straight at us, fast."
		last_hunt_s = t
	elif t - last_hunt_s < 300.0:
		level = "hunted"
		summary = "They were hunting for us a few minutes ago. We have not heard them give up."
	elif not w.air.in_sight(w).is_empty():
		level = "possible"
		summary = "There is an aircraft about."
	elif warship:
		level = "possible"
		summary = "There is a warship about. Nothing yet to show what it knows."
	else:
		level = "none"
		summary = "All quiet." if w.sensors.contacts.is_empty() else "Nothing we have seen or heard is coming for us."
	if level in ["hunted", "under_attack"] and not before in ["hunted", "under_attack"]:
		w.raise("spotted", "alarm", "That is meant for us." if level == "under_attack" else ("Asdic, sir. They are pinging." if t - w.last_ping_s < 60.0 else "I think she is on to us, sir."), {})


func _being_shot_at(w: SimWorld) -> bool:
	return w.ships.any(func(s: SimShip) -> bool: return w.clock.time_s() - s.gun_flash_s < 40.0)


## Only what the evidence supports: an unidentified contact is not called a warship.
func is_warship(w: SimWorld, c: Dictionary) -> bool:
	var spec := w.sensors.apparent(w, c)
	if c.identity < 0.62 and c.last_sight_s < 0.0 and spec.noise.kind in ["steam_recip", "motor_ship"]:
		return false  # by ear alone a trawler is just another steamer
	return c.identity >= 0.2 and spec.type != "merchant"


## Whether the course we are on runs into water too shallow for us within the next mile or so.
func _shoal_ahead(w: SimWorld, under: bool) -> bool:
	var b := w.boat
	if b.speed < 0.5 or b.bottomed:
		return false
	var way := deg_to_rad(b.heading)
	for out: float in [500.0, 1000.0, 1700.0]:
		if w.chart_depth(b.x + sin(way) * out, b.y + cos(way) * out) < b.depth + (12.0 if under else 5.0):
			return true
	return false


func _check_warnings(w: SimWorld) -> void:
	var b := w.boat
	var under := not b.surfaced()
	var safe: float = b.spec().test_depth_m
	_warn(w, "battery_low", b.battery < 0.2, b.battery, "Battery is low, sir.")
	_warn(w, "air_foul", b.air < 0.3, b.air, "The air is getting foul.")
	_warn(w, "too_deep", b.depth > safe + 1.0, b.depth, "We are below our tested depth.")
	_warn(w, "shallow", w.chart_depth(b.x, b.y) - b.depth < (12.0 if under else 8.0), w.chart_depth(b.x, b.y) - b.depth, "The bottom is close.")
	_warn(w, "shoal_ahead", _shoal_ahead(w, under), b.depth, "Shoal water ahead by the chart.")
	_warn(w, "noisy", b.noise_level() > 0.45 and level != "none" and under, b.noise_level(), "We are easy to hear.")
	var trim := b.weight_excess() if under else 0.0
	_warn(w, "trim_heavy", under and b.main_ballast > 0.98 and trim > 4.0, trim, "She is heavy.")
	_warn(w, "trim_light", under and b.main_ballast > 0.98 and trim < -4.0, trim, "She is light.")
	_warn(w, "hp_air_low", b.hp_air < 0.25, b.hp_air, "High-pressure air is low.")
	_warn(w, "battery_gas", w.battery.gas > SimBattery.EXPLOSIVE, w.battery.gas, "Gas is building up over the battery.")
	_warn(w, "grouped_down", not b.surfaced() and b.telegraph == "full" and w.battery.grouping == "down", 0.0, "Grouped down: she cannot give full speed.")
	_warn(w, "periscope_exposed", w.sensors.exposed_s > 25.0 and w.environment.daylight > 0.3, w.sensors.exposed_s, "Periscope has been up a long time.")
	_warn(w, "solution_stale", w.fire_control.stale(w) and (not w.tubes.ready_tubes().is_empty() or not w.fire_control.order.is_empty()), 0.0, "The firing angle is out of date.")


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


## What the crew has to go on, stated plainly. No ranking, no suggestion, nothing they could not know.
func evidence_view(w: SimWorld) -> Dictionary:
	var facts: Array = []
	var b := w.boat
	var t := w.clock.time_s()
	for c in w.sensors.contacts:
		if c.status == "lost" or c.status == "sunk":
			continue
		var name := "Contact %s" % c.id
		var louder: float = c.loudness - c.loud_slow
		_fact(facts, "identity", c.id, "%s: %s." % [name, w.sensors.describe(w, c)], c.identity)
		_fact(facts, "bearing", c.id, "%s: bearing %s%s." % [name, "steady" if absf(c.bearing_rate) < 0.5 else ("drawing right" if c.bearing_rate > 0.0 else "drawing left"), ", getting louder" if louder > 0.8 else (", getting fainter" if louder < -0.8 else "")], c.bearing_rate)
		var away := w.sensors.range_to(w, c)
		_fact(facts, "range", c.id, "%s: about %d yards, give or take %d." % [name, roundi(SimUnits.yards(away) / 100.0) * 100, maxi(100, roundi(SimUnits.yards(away * c.range_err) / 100.0) * 100)], away)
		_fact(facts, "speed", c.id, "%s: about %d knots." % [name, roundi(c.speed)] if c.speed_err < 3.5 else "%s: speed not known." % name, c.speed)
		if t - c.last_s > 30.0:
			_fact(facts, "age", c.id, "%s: last seen or heard %d minutes ago." % [name, maxi(1, roundi((t - c.last_s) / 60.0))], t - c.last_s)
	_fact(facts, "battery", "boat", "Battery lasts %d hours at this speed." % roundi(minf(99.0, b.battery / maxf(b.battery_load, 0.0001))) if b.propulsion == "motor" else "Running on the main engines.", b.battery)
	_fact(facts, "air", "boat", "Good air for %d hours." % roundi(maxf(0.0, b.air - 0.25) * b.spec().air_endurance_h), b.air)
	_fact(facts, "water", "boat", "%d feet of water under the keel." % roundi(SimUnits.feet(maxf(0.0, w.chart_depth(b.x, b.y) - b.depth))), w.chart_depth(b.x, b.y) - b.depth)
	_fact(facts, "noise", "boat", b.noise_causes[0].text + "." if b.noise_level() > 0.3 else "We are making little noise.", b.noise_level())
	_fact(facts, "tubes", "boat", "%d tubes loaded, %d spare torpedoes." % [w.tubes.loaded_tubes().size(), w.tubes.reloads], w.tubes.loaded_tubes().size())
	if b.measured_layer:
		_fact(facts, "layer", "sea", "Colder water below %d feet." % roundi(SimUnits.feet(w.environment.layer_depth_m)), w.environment.layer_depth_m)
	_fact(facts, "light", "sea", "Full daylight." if w.environment.daylight > 0.8 else ("Dark." if w.environment.daylight < 0.15 else "Half light."), w.environment.daylight)
	var coming := w.ordnance.incoming(w)
	if not coming.is_empty():
		var bearing := w.bearing_to_point(coming[0].x, coming[0].y)
		_fact(facts, "torpedo", "enemy", "Torpedo running, bearing %03d." % (roundi(bearing) % 360), bearing)
	if t - w.last_ping_s < 600.0:
		_fact(facts, "asdic", "enemy", "Asdic heard %s." % _ago(t - w.last_ping_s), t - w.last_ping_s)
	if t - w.last_blast_s < 1800.0:
		_fact(facts, "charges", "enemy", "Last depth charge %s." % _ago(t - w.last_blast_s), t - w.last_blast_s)
	return {"facts": facts}


func _fact(facts: Array, id: String, about: String, text: String, value: float) -> void:
	facts.append({"id": id, "about": about, "text": text, "value": value})


func _ago(seconds: float) -> String:
	return "just now" if seconds < 60.0 else "%d minutes ago" % roundi(seconds / 60.0)
