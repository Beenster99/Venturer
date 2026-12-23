class_name SimOrdnance
extends SimObject
## Torpedoes and depth charges in the water.

const REVERBERATION_S := 25.0

var torpedoes: Array = []
var charges: Array = []
var watched: Array = []      ## what the crew is timing with a stopwatch
var next_id := 1
var reverb_until := 0.0      ## nobody hears well until then
var hits := 0


func launch(w: SimWorld, tube_id: int) -> void:
	var kind := w.tubes.torpedo_for(tube_id)
	var stern: bool = w.tubes.tube_spec(tube_id).facing == "stern"
	var course := SimUnits.wrap360(w.boat.heading + (180.0 if stern else 0.0) + w.rng.randfn(0.0, kind.gyro_error_deg))
	var ahead: float = w.boat.spec().length_m * 0.5
	var rad := deg_to_rad(w.boat.heading + (180.0 if stern else 0.0))
	var fails: bool = w.rng.randf() < kind.failure_chance + (1.0 - w.boat.condition("tubes")) * 0.2
	var id := "T%d" % next_id
	next_id += 1
	torpedoes.append({"id": id, "x": w.boat.x + sin(rad) * ahead, "y": w.boat.y + cos(rad) * ahead, "heading": course,
		"depth": w.boat.depth, "set_depth": maxf(0.5, w.tubes.run_depth + w.rng.randfn(0.0, kind.depth_error_m)), "kind": kind.id,
		"run": 0.0, "fails": fails, "seen_by": [], "from_x": w.boat.x, "from_y": w.boat.y})
	var expected: float = w.fire_control.run_seconds()
	watched.append({"id": id, "fired_s": w.clock.time_s(), "run_s": expected, "result": "running"})
	w.raise("torpedo_fired", "notice", "%s fired." % w.tubes.tube_spec(tube_id).name, {"tube": tube_id, "torpedo": id})


## Drops one charge near (x, y), set for the depth the enemy guesses.
func drop(w: SimWorld, x: float, y: float, weapon: String, setting: float, delay: float) -> void:
	charges.append({"id": "D%d" % next_id, "x": x, "y": y, "depth": -delay * SimData.weapon(weapon).sink_mps, "set": setting, "kind": weapon, "splashed": false})
	next_id += 1


func step(w: SimWorld, dt: float) -> void:
	if not torpedoes.is_empty():
		_run_torpedoes(w, dt)
	if not charges.is_empty():
		_sink_charges(w, dt)


func step_second(w: SimWorld) -> void:
	for t in torpedoes:
		for s: SimShip in w.ships:
			if not s.sunk and not s.id in t.seen_by:
				var gap := Vector2(s.x - t.x, s.y - t.y).length()
				var chance: float = 0.0
				if gap < 800.0:
					chance = (0.14 if s.is_escort() else 0.05) * s.spec().sensors.lookout * w.environment.daylight * (1.0 - w.environment.sea_state * 0.12)
				if s.is_escort() and gap < 1500.0 and s.speed < 15.0:
					chance += 0.06  # torpedoes are loud, for a ship that is listening
				if chance > 0.0 and w.rng.randf() < chance:
					t.seen_by.append(s.id)
					s.dodge_torpedo(w, t)
	for r in watched:
		if r.result == "running" and w.clock.time_s() > r.fired_s + r.run_s + 40.0:
			r.result = "missed"
			w.raise("torpedo_missed", "notice", "No explosion. That one missed.", {"torpedo": r.id, "range_m": null, "bearing_deg": null})


func _run_torpedoes(w: SimWorld, dt: float) -> void:
	for i in range(torpedoes.size() - 1, -1, -1):
		var t: Dictionary = torpedoes[i]
		var kind := SimData.weapon(t.kind)
		var step_m: float = kind.speed_kn * SimUnits.KN_TO_MPS * dt
		var dir := Vector2(sin(deg_to_rad(t.heading)), cos(deg_to_rad(t.heading)))
		t.depth = move_toward(t.depth, t.set_depth, 1.2 * dt)
		t.run += step_m
		var hit: SimShip = null
		if t.run > kind.arming_run_m:
			for s: SimShip in w.ships:
				if not s.sunk and s.crossed_by(t.x, t.y, dir * step_m) and t.depth < s.spec().draught_m * (1.0 - s.sinking) + 0.4:
					hit = s
					break
		t.x += dir.x * step_m
		t.y += dir.y * step_m
		if hit != null and not t.fails:
			torpedoes.remove_at(i)
			_hit(w, t, hit, kind)
		elif t.run > kind.range_m or (t.fails and t.run > 600.0) or w.chart_depth(t.x, t.y) < 3.0:
			torpedoes.remove_at(i)


func _hit(w: SimWorld, t: Dictionary, s: SimShip, kind: Dictionary) -> void:
	hits += 1
	for r in watched:
		if r.id == t.id:
			r.result = "hit"
	var distance := w.distance_to(s)
	w.raise("torpedo_hit", "notice", "Torpedo hit!", {"torpedo": t.id, "range_m": distance, "bearing_deg": w.bearing_to(s)})
	reverb_until = maxf(reverb_until, w.clock.time_s() + 12.0)
	s.hurt(w, w.rng.randf_range(0.6, 1.5) * kind.warhead_kg / 365.0 * pow(6500.0 / s.spec().displacement_t, 0.35), "torpedo")
	w.alarm_everyone(t.from_x, t.from_y, lerpf(900.0, 450.0, w.environment.daylight), 15000.0)


func _sink_charges(w: SimWorld, dt: float) -> void:
	for i in range(charges.size() - 1, -1, -1):
		var c: Dictionary = charges[i]
		var kind := SimData.weapon(c.kind)
		c.depth += kind.sink_mps * dt
		if not c.splashed and c.depth >= 0.0:
			c.splashed = true
			w.raise("charge_splash", "warning", "", {"bearing_deg": w.bearing_to_point(c.x, c.y), "strength": clampf(300.0 / maxf(w.distance_to_point(c.x, c.y), 1.0), 0.0, 1.0)})
		if c.depth >= c.set or c.depth >= w.chart_depth(c.x, c.y):
			charges.remove_at(i)
			_explode(w, c, kind)


func _explode(w: SimWorld, c: Dictionary, kind: Dictionary) -> void:
	var boat := w.boat
	var rad := deg_to_rad(boat.heading)
	var axis := Vector2(sin(rad), cos(rad))
	var offset := Vector2(c.x - boat.x, c.y - boat.y)
	var half: float = boat.spec().length_m * 0.5
	var along := clampf(offset.dot(axis), -half, half)
	var level: float = (offset - axis * along).length() - boat.spec().beam_m * 0.5
	var above: float = boat.depth - 3.0 - c.depth
	var distance := maxf(0.5, Vector2(maxf(level, 0.0), above).length())
	var shock := boat.blast(w, distance, kind.lethal_m, along / half)
	reverb_until = maxf(reverb_until, w.clock.time_s() + REVERBERATION_S)
	w.stats.closest_charge_m = minf(w.stats.closest_charge_m, distance)
	w.raise("charge_explosion", "alarm" if shock > 0.15 else "warning", "", {"bearing_deg": w.bearing_to_point(c.x, c.y), "distance_m": distance, "above_m": above, "shock": shock})


func crew_view(w: SimWorld) -> Array:
	return watched.filter(func(r: Dictionary) -> bool: return r.fired_s > w.clock.time_s() - 900.0).duplicate(true)
