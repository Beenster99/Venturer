class_name SimAir
extends SimObject
## Patrol aircraft. They fly by day only, on their own timetable, and attack only what they have seen:
## a boat on the surface, or a periscope left up in calm water. A boat that is under before they
## arrive is safe unless she dived late.

const PATROL_M := 450.0
const LOW_M := 45.0
const BOMBS_HOLD_S := 60.0    ## longer than this after she went under, they keep the bombs for later
const CIRCLE_S := 700.0

var planes: Array = []        ## {id, type, x, y, height, heading, speed, state, goal_x, goal_y, saw_s, seen_s, told, bombs, until_s}
var plan := {}                ## the scenario's "aircraft" block, or empty
var next_s := INF
var count := 0


func setup(w: SimWorld, data: Dictionary) -> void:
	plan = data.duplicate(true)
	next_s = w._pick(plan.first_h) * 3600.0 if not plan.is_empty() else INF


func step(w: SimWorld, dt: float) -> void:
	for p in planes:
		var error := SimUnits.wrap180(_course(w, p) - p.heading)
		p.heading = SimUnits.wrap360(p.heading + clampf(error, -4.0 * dt, 4.0 * dt))
		var ahead: float = p.speed * SimUnits.KN_TO_MPS * dt
		p.x += sin(deg_to_rad(p.heading)) * ahead
		p.y += cos(deg_to_rad(p.heading)) * ahead
		if p.state == "falling":
			p.height = maxf(0.0, p.height - 22.0 * dt)
			continue
		p.height = move_toward(p.height, LOW_M if p.state == "attack" else PATROL_M, 7.0 * dt)
		if p.state == "attack" and Vector2(p.goal_x - p.x, p.goal_y - p.y).length() < ahead * 0.5 + 12.0:
			_over_the_spot(w, p)


func step_second(w: SimWorld) -> void:
	var t := w.clock.time_s()
	if t >= next_s:
		next_s += w._pick(plan.every_h) * 3600.0
		if w.environment.daylight > 0.6 and not "snow" in w.environment.weather:
			_arrive(w)
	for i in range(planes.size() - 1, -1, -1):
		var p: Dictionary = planes[i]
		if p.state == "falling":
			p.seen_s = t
			if p.height <= 0.0:
				planes.remove_at(i)
			continue
		p.shaken = maxf(0.0, p.get("shaken", 0.0) - 0.02)
		_look(w, p)
		_be_seen(w, p)
		if p.state == "circle" and t > p.until_s:
			p.state = "leave"
		var gone := Vector2(p.x, p.y).length() > 42000.0
		if gone and p.state in ["leave", "patrol"] and w.distance_to_point(p.x, p.y) > 25000.0:
			planes.remove_at(i)


func _arrive(w: SimWorld) -> void:
	count += 1
	var from := deg_to_rad(w.rng.randf_range(0.0, 360.0))
	var side := w.rng.randf_range(-9000.0, 9000.0)
	var x := sin(from) * 40000.0
	var y := cos(from) * 40000.0
	planes.append({"id": "aircraft %d" % count, "type": plan.type, "x": x, "y": y, "height": PATROL_M,
		"heading": SimUnits.bearing(cos(from) * side - x, -sin(from) * side - y), "speed": float(plan.speed_kn), "state": "patrol",
		"goal_x": 0.0, "goal_y": 0.0, "saw_s": -INF, "seen_s": -INF, "told": false, "bombs": int(plan.bombs), "until_s": 0.0})


func _course(_w: SimWorld, p: Dictionary) -> float:
	var gap := Vector2(p.goal_x - p.x, p.goal_y - p.y)
	match p.state:
		"attack":
			return SimUnits.bearing(gap.x, gap.y)
		"circle":
			return SimUnits.bearing(gap.x, gap.y) + clampf(90.0 - (gap.length() - 2000.0) * 0.03, 20.0, 150.0)
	return p.heading


func _look(w: SimWorld, p: Dictionary) -> void:
	if p.state == "leave":
		return
	var boat := w.boat
	var distance := w.distance_to_point(p.x, p.y)
	var chance := 0.0
	if boat.surfaced():
		chance = 0.05 * clampf(1.25 - distance / minf(8500.0, w.environment.visibility_m * 0.8), 0.0, 1.0)
	elif w.sensors.eye_height > 0.15 and w.sensors.scope != "":
		chance = 0.05 * clampf(1.15 - distance * (0.4 + w.environment.sea_state * 0.35) / 2200.0, 0.0, 1.0)
	chance *= w.environment.daylight * (4.0 if p.state != "patrol" else 1.0)
	if chance <= 0.0 or w.rng.randf() >= chance:
		return
	var t := w.clock.time_s()
	if t - p.saw_s > 300.0:
		w.enemy_has_us(null, "aircraft")
		w.signals.append({"at_s": t + w.rng.randf_range(120.0, 300.0), "from": p.id, "x": boat.x, "y": boat.y, "error_m": 900.0})
	p.saw_s = t
	p.goal_x = boat.x
	p.goal_y = boat.y
	if p.bombs > 0:
		p.state = "attack"
	elif p.state == "patrol":
		_circle(w, p)


func _over_the_spot(w: SimWorld, p: Dictionary) -> void:
	if w.clock.time_s() - p.saw_s < BOMBS_HOLD_S:
		var spread := 28.0
		if w.gunnery.manned("light"):
			spread = lerpf(28.0, 75.0, p.get("shaken", 0.0))  # as well as the gunner makes him duck
		elif w.boat.spec().has("light_gun") and w.gunnery.light_answers(w):
			spread = 55.0  # she is shooting back
			if w.rng.randf() < 0.3:
				p.bombs = 0
				p.state = "leave"
				w.raise("aircraft_driven_off", "notice", "She has turned away, trailing smoke!", {"bearing_deg": w.bearing_to_point(p.x, p.y)})
				return
		elif w.gunnery.light_answers(w):
			spread = 36.0  # a machine gun puts him off a little
		p.bombs -= 1
		var setting: float = SimData.weapon(plan.weapon).settings_m[0]
		w.ordnance.drop(w, p.goal_x + w.rng.randfn(0.0, spread), p.goal_y + w.rng.randfn(0.0, spread), plan.weapon, setting, 2.0)
	_circle(w, p)


## A bullet or a shell in her. One that is badly hurt goes home, and one hurt worse does not get there.
func struck(w: SimWorld, p: Dictionary, damage: float) -> void:
	var before: float = p.get("hurt", 0.0)
	p.hurt = before + damage
	if p.hurt >= 1.0 and p.state != "falling":
		p.state = "falling"
		p.bombs = 0
		w.raise("aircraft_shot_down", "notice", "She is on fire! She's going in!", {"bearing_deg": w.bearing_to_point(p.x, p.y), "range_m": w.distance_to_point(p.x, p.y)})
	elif before < 0.45 and p.hurt >= 0.45 and p.state != "leave":
		p.bombs = 0
		p.state = "leave"
		w.raise("aircraft_driven_off", "notice", "She has turned away, trailing smoke!", {"bearing_deg": w.bearing_to_point(p.x, p.y)})


func _circle(w: SimWorld, p: Dictionary) -> void:
	p.state = "circle"
	p.until_s = w.clock.time_s() + CIRCLE_S


## Lookouts on the bridge usually see an aircraft first. Under water nobody hears it.
func _be_seen(w: SimWorld, p: Dictionary) -> void:
	var distance := w.distance_to_point(p.x, p.y)
	var chance := 0.0
	if w.boat.surfaced():
		chance = 0.09 * clampf(1.3 - distance / minf(12000.0, w.environment.visibility_m), 0.0, 1.0)
		if w.sensors.watched_way(w, w.bearing_to_point(p.x, p.y)):
			chance *= 3.0
	elif w.sensors.scope == "search" and w.sensors.eye_height > 0.4:
		chance = 0.03 * clampf(1.2 - distance / 6000.0, 0.0, 1.0)
	chance *= w.environment.daylight
	var t := w.clock.time_s()
	if chance > 0.0 and (t - p.seen_s < 5.0 or w.rng.randf() < chance):
		if t - p.seen_s > 300.0:
			var bearing := w.bearing_to_point(p.x, p.y)
			w.raise("aircraft_sighted", "alarm", "Aircraft! Bearing %03d." % (roundi(bearing) % 360), {"bearing_deg": bearing, "range_m": distance})
		p.seen_s = t


## An echo gives warning but no bearing worth having.
func on_radar(w: SimWorld, reach_m: float) -> void:
	var t := w.clock.time_s()
	for p in planes:
		var distance := w.distance_to_point(p.x, p.y)
		if distance < reach_m and t - p.seen_s > 300.0 and t - p.get("echo_s", -INF) > 300.0 and w.rng.randf() < 0.1:
			p.echo_s = t
			w.raise("aircraft_echo", "alarm", "Radar: aircraft, about %d miles." % maxi(1, roundi(distance / 1852.0)), {"range_m": snappedf(distance, 500.0)})


func in_sight(w: SimWorld) -> Array:
	return planes.filter(func(p: Dictionary) -> bool: return w.clock.time_s() - p.seen_s < 5.0)


## What the crew can see of them.
func snapshot(w: SimWorld) -> Array:
	return in_sight(w).map(func(p: Dictionary) -> Dictionary: return {"id": p.id, "type": p.type, "bearing_deg": w.bearing_to_point(p.x, p.y),
		"range_m": snappedf(w.distance_to_point(p.x, p.y), 500.0), "elevation_deg": rad_to_deg(atan2(p.height, maxf(50.0, w.distance_to_point(p.x, p.y))))})


func scene(w: SimWorld) -> Array:
	return planes.map(func(p: Dictionary) -> Dictionary: return {"id": p.id, "type": p.type, "x_m": p.x, "y_m": p.y, "height_m": p.height,
		"heading_deg": p.heading, "speed_kn": p.speed, "smoking": p.get("hurt", 0.0) >= 0.45, "falling": p.state == "falling", "seen": w.clock.time_s() - p.seen_s < 5.0})
