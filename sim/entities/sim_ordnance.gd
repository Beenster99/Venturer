class_name SimOrdnance
extends SimObject
## Torpedoes and depth charges in the water.

const REVERBERATION_S := 25.0
const TORPEDO_DB := 121.0

var torpedoes: Array = []    ## ours and theirs; `side` tells which, `heard` whether we know of theirs
var charges: Array = []
var watched: Array = []      ## what the crew is timing with a stopwatch
var next_id := 1
var reverb_until := 0.0      ## nobody hears well until then
var hits := 0
var charges_dropped := 0


func launch(w: SimWorld, tube_id: int) -> void:
	var kind := w.tubes.torpedo_for(tube_id)
	var stern: bool = w.tubes.tube_spec(tube_id).facing == "stern"
	var runs := w.tubes.running_of(w, w.tubes.tube(tube_id))
	var course := SimUnits.wrap360(w.boat.heading + (180.0 if stern else 0.0) + w.rng.randfn(0.0, kind.gyro_error_deg * runs.gyro))
	var ahead: float = w.boat.spec().length_m * 0.5
	var rad := deg_to_rad(w.boat.heading + (180.0 if stern else 0.0))
	var fails: bool = w.rng.randf() < runs.fails + (1.0 - w.boat.condition("tubes")) * 0.2
	var id := "T%d" % next_id
	next_id += 1
	torpedoes.append({"id": id, "x": w.boat.x + sin(rad) * ahead, "y": w.boat.y + cos(rad) * ahead, "heading": course,
		"depth": w.boat.depth, "set_depth": maxf(0.5, w.tubes.run_depth + w.rng.randfn(0.0, kind.depth_error_m * runs.depth)), "kind": kind.id,
		"run": 0.0, "fails": fails, "seen_by": [], "from_x": w.boat.x, "from_y": w.boat.y, "side": "ours", "heard": true})
	var expected: float = w.fire_control.run_seconds()
	watched.append({"id": id, "fired_s": w.clock.time_s(), "run_s": expected, "result": "running",
		"x": w.boat.x + sin(rad) * ahead, "y": w.boat.y + cos(rad) * ahead, "course": SimUnits.wrap360(rad_to_deg(rad)), "kind": kind.id, "heard_s": -1.0})
	w.raise("torpedo_fired", "notice", "%s fired." % w.tubes.tube_spec(tube_id).name, {"tube": tube_id, "torpedo": id})


func launch_enemy(w: SimWorld, from: SimShip, course: float, set_depth: float) -> void:
	var kind := SimData.weapon(from.spec().weapons.torpedoes.weapon)
	var rad := deg_to_rad(from.heading)
	torpedoes.append({"id": "T%d" % next_id, "x": from.x + sin(rad) * from.length() * 0.5, "y": from.y + cos(rad) * from.length() * 0.5,
		"heading": SimUnits.wrap360(course + w.rng.randfn(0.0, kind.gyro_error_deg)), "depth": from.depth + 2.0,
		"set_depth": maxf(0.5, set_depth + w.rng.randfn(0.0, kind.depth_error_m)), "kind": kind.id, "run": 0.0,
		"fails": w.rng.randf() < kind.failure_chance, "seen_by": [], "from_x": from.x, "from_y": from.y, "side": "enemy", "heard": false})
	next_id += 1


## Weapons the crew has reason to know about.
func known_torpedoes() -> Array:
	return torpedoes.filter(func(t: Dictionary) -> bool: return t.heard)


## Enemy torpedoes the crew has heard and that have not yet run past, nearest first.
func incoming(w: SimWorld) -> Array:
	var list := torpedoes.filter(func(t: Dictionary) -> bool:
		return t.side == "enemy" and t.heard and Vector2(w.boat.x - t.x, w.boat.y - t.y).dot(Vector2(sin(deg_to_rad(t.heading)), cos(deg_to_rad(t.heading)))) > -60.0)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return w.distance_to_point(a.x, a.y) < w.distance_to_point(b.x, b.y))
	return list


## Somebody hears the propellers or sees the track, more surely the closer it comes.
func _notice(w: SimWorld, t: Dictionary) -> void:
	var gap := w.distance_to_point(t.x, t.y)
	var chance := 0.0
	if w.boat.surfaced():
		chance = 0.14 * SimData.weapon(t.kind).wake * w.environment.daylight * clampf(1.4 - gap / 900.0, 0.0, 1.0)
	elif w.boat.works("hydrophone"):
		var excess := w.sensors.excess_db(w, TORPEDO_DB, gap, w.bearing_to_point(t.x, t.y))
		chance = 0.5 / (1.0 + exp(-(excess - 2.0) / 1.5))
	if w.rng.randf() < chance:
		var told := not incoming(w).is_empty()
		t.heard = true
		if not told:
			var bearing := w.bearing_to_point(t.x, t.y)
			w.raise("torpedo_incoming", "alarm", "%s, bearing %03d!" % ["Torpedo track" if w.boat.surfaced() else "Torpedo running", roundi(bearing) % 360], {"bearing_deg": bearing})


## Drops one charge near (x, y), set for the depth the enemy guesses.
func drop(w: SimWorld, x: float, y: float, weapon: String, setting: float, delay: float) -> void:
	charges_dropped += 1
	charges.append({"id": "D%d" % next_id, "x": x, "y": y, "depth": -delay * SimData.weapon(weapon).sink_mps, "set": setting, "kind": weapon, "splashed": false})
	next_id += 1


func step(w: SimWorld, dt: float) -> void:
	if not torpedoes.is_empty():
		_run_torpedoes(w, dt)
	if not charges.is_empty():
		_sink_charges(w, dt)


func step_second(w: SimWorld) -> void:
	for t in torpedoes:
		if t.side == "enemy":
			if not t.heard:
				_notice(w, t)
			continue
		for s: SimShip in w.ships:
			if not s.sunk and not s.id in t.seen_by:
				var gap := Vector2(s.x - t.x, s.y - t.y).length()
				var chance: float = 0.0
				if gap < 800.0 and not s.submerged():
					chance = (0.14 if s.is_escort() else 0.05) * s.spec().sensors.get("track_lookout", s.spec().sensors.lookout) * w.environment.daylight * (1.0 - w.environment.sea_state * 0.12) * (1.5 - gap / 800.0)
				if gap < 1500.0 and s.hears_torpedoes():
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
		if t.run > kind.arming_run_m and t.side == "ours":
			for s: SimShip in w.ships:
				if not s.sunk and s.crossed_by(t.x, t.y, dir * step_m) and t.depth > s.depth - 1.5 and t.depth < s.depth + s.spec().draught_m * (1.0 - s.sinking) + 0.4:
					hit = s
					break
		if t.side == "enemy" and t.run > kind.arming_run_m and not t.fails and _strikes_boat(w, t, dir * step_m):
			torpedoes.remove_at(i)
			_hit_boat(w, t, kind)
			continue
		t.x += dir.x * step_m
		t.y += dir.y * step_m
		if hit != null and not t.fails:
			torpedoes.remove_at(i)
			_hit(w, t, hit, kind)
		elif t.run > kind.range_m or (t.fails and t.run > 600.0) or w.chart_depth(t.x, t.y) < 3.0:
			torpedoes.remove_at(i)


func _strikes_boat(w: SimWorld, t: Dictionary, move: Vector2) -> bool:
	var boat := w.boat
	var spec := boat.spec()
	if t.depth > boat.depth + 0.4 or t.depth < boat.depth - spec.draught_m - 2.5:
		return false
	var rad := deg_to_rad(boat.heading)
	var axis := Vector2(sin(rad), cos(rad))
	for f in [0.0, 0.5, 1.0]:
		var p: Vector2 = Vector2(t.x - boat.x, t.y - boat.y) + move * f
		if absf(p.dot(axis)) < spec.length_m * 0.5 and absf(p.dot(Vector2(axis.y, -axis.x))) < spec.beam_m * 0.5 + 0.8:
			return true
	return false


func _hit_boat(w: SimWorld, t: Dictionary, kind: Dictionary) -> void:
	var bearing := w.bearing_to_point(t.x, t.y)
	reverb_until = maxf(reverb_until, w.clock.time_s() + REVERBERATION_S)
	w.raise("charge_explosion", "alarm", "", {"bearing_deg": bearing, "distance_m": 0.5, "above_m": 0.0, "shock": 1.0})
	# Few submarines lived through a torpedo. A glancing or half-spent one is the only chance.
	w.boat._strike(w, w.rng.randf_range(0.75, 1.6) * kind.warhead_kg / 280.0, w.rng.randf_range(-1.0, 1.0), 1.0)
	if not w.boat.alive:
		w.boat.lost_reason = "A torpedo broke her back."


func _hit(w: SimWorld, t: Dictionary, s: SimShip, kind: Dictionary) -> void:
	hits += 1
	for r in watched:
		if r.id == t.id:
			r.result = "hit"
			r.heard_s = w.clock.time_s()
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


## Our own torpedoes as the plot has them: course as aimed, speed as set, and the stopwatch. Nobody can see whether one has
## strayed or stopped, so nothing here gives that away.
func crew_view(w: SimWorld) -> Array:
	var list: Array = []
	for r: Dictionary in watched:
		if r.fired_s <= w.clock.time_s() - 900.0:
			continue
		var one := {"id": r.id, "fired_s": r.fired_s, "run_s": r.run_s, "result": r.result}
		if r.has("course"):
			var kind := SimData.weapon(r.kind)
			var ran_s: float = (r.heard_s if r.heard_s >= 0.0 else w.clock.time_s()) - r.fired_s
			var run := minf(ran_s * kind.speed_kn * SimUnits.KN_TO_MPS, kind.range_m)
			one.merge({"from_x_m": r.x, "from_y_m": r.y, "course_deg": r.course, "speed_kn": kind.speed_kn, "range_m": kind.range_m,
				"x_m": r.x + sin(deg_to_rad(r.course)) * run, "y_m": r.y + cos(deg_to_rad(r.course)) * run})
		list.append(one)
	return list
