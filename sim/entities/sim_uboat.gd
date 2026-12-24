class_name SimUboat
extends SimShip
## An enemy submarine. On the surface she is a small ship with sharp lookouts and deaf ears. Once she
## has reason to she dives, and then listens and either stalks what she heard or slips away. Like every
## other ship she acts only on what she has seen, heard or been told.

const KNOWS_WE_ARE_SHALLOW_S := 240.0
const FAN_DEG := 2.2

var depth_order := 0.0
var bow_tubes := 0
var spares := 0
var reload_s := 0.0
var bold := true             ## this captain hunts; another would rather slip away
var quiet_since := -1.0
var fired_s := -99999.0
var homeward := false        ## at the end of a long patrol: tired eyes, few torpedoes, and her thoughts on port


func setup(new_id: String, kind: String) -> void:
	super(new_id, kind)
	bow_tubes = int(_spec.weapons.torpedoes.bow_tubes)
	spares = int(_spec.weapons.torpedoes.spares)


func going_home(rng: RandomNumberGenerator) -> void:
	homeward = true
	bow_tubes = rng.randi_range(0, 2)
	spares = 0
	temper.eyes *= 0.6


func submerged() -> bool:
	return depth > _spec.submerged.awash_m


func top_speed() -> float:
	return minf(super(), _spec.submerged.max_speed_kn) if depth > 1.0 else super()


func noise_db() -> float:
	if sunk or not submerged():
		return super()
	return _spec.submerged.base_db + _spec.submerged.per_knot_db * speed


func sound_kind() -> String:
	return "electric" if submerged() else super()


func hunting() -> bool:
	return state in ["stalk", "evade"]


func hears_torpedoes() -> bool:
	return submerged()


func step(dt: float) -> void:
	super(dt)
	var pace: float = _spec.submerged.dive_mps * (1.0 if depth_order > depth else 0.6)
	if sinking > 0.0 and submerged():
		depth += 1.4 * dt
	else:
		depth = move_toward(depth, depth_order, pace * dt)


func step_second(w: SimWorld) -> void:
	if sunk:
		return
	if _sink_or_settle(w):
		depth = minf(depth, w.chart_depth(x, y))
		return
	_follow_route()
	_look(w)
	if submerged():
		_listen_for_boat(w)
	if sigma >= 0.0:
		datum_x += datum_vx
		datum_y += datum_vy
		sigma += 0.8
	reload_s = maxf(0.0, reload_s - 1.0)
	if bow_tubes == 0 and spares > 0 and reload_s <= 0.0:
		bow_tubes = mini(2, spares)
		spares -= bow_tubes
	_command(w)
	_keep_off_shore(w)
	if depth < 1.0:
		_shoot(w)


# --- senses -----------------------------------------------------------------

## Under water she has only her own periscope, and it shows her nothing but a boat on the surface.
func _look(w: SimWorld) -> void:
	if depth < 1.0:
		super(w)
	elif w.boat.surfaced() and absf(depth - _spec.submerged.periscope_m) < 2.0:
		var distance := w.distance_to(self)
		if w.rng.randf() < 0.06 * clampf(1.2 - distance / w.sight_range(6000.0, 900.0), 0.0, 1.0):
			last_visual = w.clock.time_s()
			alarm(w, w.boat.x, w.boat.y, 40.0 + distance * 0.05)
			w.enemy_has_us(self, "sight")


func _sighted(w: SimWorld) -> void:
	var way := w.boat.speed * SimUnits.KN_TO_MPS * 0.8
	datum_vx = sin(deg_to_rad(w.boat.heading)) * way + w.rng.randfn(0.0, 0.3)
	datum_vy = cos(deg_to_rad(w.boat.heading)) * way + w.rng.randfn(0.0, 0.3)


func _react(w: SimWorld, _heard: bool) -> void:
	if state == "steady" or state == "surfacing":
		if Vector2(datum_x - x, datum_y - y).length() < 7000.0:
			bold = bow_tubes > 0 and w.rng.randf() < _spec.hunt.boldness * (0.5 if homeward else 1.0)
			_enter(w, "stalk" if bold else "evade")


func dodge_torpedo(w: SimWorld, t: Dictionary) -> void:
	var comb := SimUnits.wrap360(t.heading + 180.0)
	heading_order = comb if absf(SimUnits.wrap180(comb - heading)) < 90.0 else float(t.heading)
	speed_order = _spec.max_speed_kn
	alarm(w, t.from_x, t.from_y, 350.0)
	_enter(w, "dodge", 50.0)
	depth_order = _deep(w)


# --- decisions --------------------------------------------------------------

func _deep(w: SimWorld) -> float:
	return clampf(_spec.submerged.deep_m, 0.0, maxf(0.0, w.chart_depth(x, y) - 15.0))


func _command(w: SimWorld) -> void:
	var t := w.clock.time_s()
	match state:
		"steady":
			depth_order = 0.0
			speed_order = base_speed
			heading_order = base_course
			if zigzag:
				heading_order += [0.0, 20.0, 0.0, -20.0][int((t + 130.0) / 300.0) % 4]
		"dodge":
			if _elapsed(w) > state_for:
				_enter(w, "stalk" if bold and bow_tubes > 0 else "evade")
		"stalk":
			_stalk(w)
		"evade":
			depth_order = _deep(w)
			speed_order = _spec.submerged.quiet_kn if depth > depth_order - 8.0 else 5.0
			heading_order = SimUnits.bearing(x - datum_x, y - datum_y) if sigma >= 0.0 else base_course
			if t - last_contact > _spec.hunt.patience_s and _elapsed(w) > 600.0:
				_enter(w, "surfacing")
		"surfacing":
			# Listens at periscope depth first, then comes up and carries on with her passage.
			depth_order = _spec.submerged.periscope_m if _elapsed(w) < 420.0 else 0.0
			speed_order = _spec.submerged.quiet_kn
			heading_order = base_course
			if depth <= 0.0 and depth_order == 0.0:
				sigma = -1.0
				alert = 0.4
				alarmed_at = -1.0
				_enter(w, "steady")


func _stalk(w: SimWorld) -> void:
	var t := w.clock.time_s()
	depth_order = _spec.submerged.periscope_m
	if bow_tubes == 0 and spares == 0 or sigma < 0.0 or t - last_contact > _spec.hunt.patience_s * 0.6 or t - state_since > _spec.hunt.patience_s * 2.0:
		_enter(w, "evade")
		return
	var kind := SimData.weapon(_spec.weapons.torpedoes.weapon)
	var gap := Vector2(datum_x - x, datum_y - y)
	var fast: float = kind.speed_kn * SimUnits.KN_TO_MPS
	var run_s := gap.length() / fast
	var ahead := gap + Vector2(datum_vx, datum_vy) * run_s
	heading_order = SimUnits.bearing(ahead.x, ahead.y)
	speed_order = _spec.submerged.quiet_kn if gap.length() < 2200.0 else _spec.submerged.stalk_kn
	var shallow := w.boat.surfaced() or t - last_visual < KNOWS_WE_ARE_SHALLOW_S
	var sure := heard_now or t - last_visual < 20.0
	var lined_up := absf(SimUnits.wrap180(heading_order - heading)) < 5.0
	if bow_tubes > 0 and shallow and sure and lined_up and submerged() and depth < 12.0 and t - fired_s > 90.0 and gap.length() > 500.0 and gap.length() < 2400.0 and sigma < 60.0 + gap.length() * 0.1:
		_fire(w, heading_order)


func _fire(w: SimWorld, course: float) -> void:
	fired_s = w.clock.time_s()
	var count := mini(bow_tubes, 3)
	bow_tubes -= count
	reload_s = _spec.weapons.torpedoes.reload_s
	for i in count:
		var fan := (i - (count - 1) * 0.5) * FAN_DEG
		w.ordnance.launch_enemy(w, self, SimUnits.wrap360(course + fan), 3.0 if w.boat.surfaced() else 8.5)
