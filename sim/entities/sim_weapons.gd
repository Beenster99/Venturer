class_name SimWeapons
extends SimObject
## Torpedo tubes, reloads and the deck gun.

var tubes: Array = []       ## {id, state, progress, depth}
var reloads := 0
var stock: Array = []        ## what the spare torpedoes are, next to be loaded first
var loading := 0            ## tube id being loaded, 0 for none
var run_depth := 3.0
var gun_manned := false
var gun_progress := 0.0
var gun_rounds := 0
var gun_target := ""
var gun_firing := false
var gun_wait := 0.0
var fired_total := 0

var _boat := {}
var spec_id := "t_class"
var fit := {}


## `load` {weapon id: count} is what she sails with; without it every place is filled with her usual torpedoes.
func setup(id: String, fitting: Dictionary = {}, load: Dictionary = {}) -> void:
	spec_id = id
	fit = fitting
	_restored()
	gun_rounds = _boat.gun.rounds
	var left := load.duplicate() if not load.is_empty() else full_load(_boat)
	for t in _boat.tubes:
		var weapon := _take(left, t.kind == "external")
		tubes.append({"id": int(t.id), "state": "loaded" if weapon != "" else "empty", "progress": 1.0 if weapon != "" else 0.0, "helpers": {}, "weapon": weapon})
	while stock.size() < int(_boat.reloads):
		var weapon := _take(left, false)
		if weapon == "":
			break
		stock.append(weapon)
	reloads = stock.size()


static func full_load(boat: Dictionary) -> Dictionary:
	var outside: int = boat.tubes.filter(func(t: Dictionary) -> bool: return t.kind == "external").size()
	var load := {boat.torpedo: boat.tubes.size() - outside + int(boat.reloads)}
	if outside > 0:
		load[boat.external_torpedo] = outside
	return load


## The best left of the kind that fits. External tubes take only their own type.
func _take(left: Dictionary, outside: bool) -> String:
	for id: String in ([_boat.external_torpedo] if outside else [_boat.torpedo, "mk4"]):
		if left.get(id, 0) > 0:
			left[id] -= 1
			return id
	return ""


## {weapon id: count} of what is still aboard.
func aboard() -> Dictionary:
	var count := {}
	for id: String in tubes.filter(func(t: Dictionary) -> bool: return t.state != "empty").map(func(t: Dictionary) -> String: return t.weapon) + stock:
		count[id] = count.get(id, 0) + 1
	return count


func _restored() -> void:
	_boat = SimData.fitted(spec_id, fit)
	if stock.is_empty() and reloads > 0:  # a save from before torpedoes differed
		for i in reloads:
			stock.append(_boat.torpedo)
	for t in tubes:
		if not t.has("weapon"):
			t.weapon = _boat.torpedo if tube_spec(t.id).kind == "internal" else _boat.external_torpedo


func is_loading() -> bool:
	return loading != 0


func tube(id: int) -> Dictionary:
	for t in tubes:
		if t.id == id:
			return t
	return {}


func tube_spec(id: int) -> Dictionary:
	return _boat.tubes[id - 1]  # numbered from 1 without gaps


func tubes_facing(way: String) -> Array:
	return tubes.filter(func(t: Dictionary) -> bool: return tube_spec(t.id).facing == way).map(func(t: Dictionary) -> int: return t.id)


func torpedo_for(id: int) -> Dictionary:
	var weapon: String = tube(id).weapon
	return SimData.weapon(weapon if weapon != "" else (_boat.torpedo if tube_spec(id).kind == "internal" else _boat.external_torpedo))


func ready_tubes() -> Array:
	return tubes.filter(func(t: Dictionary) -> bool: return t.state == "ready").map(func(t: Dictionary) -> int: return t.id)


func loaded_tubes() -> Array:
	return tubes.filter(func(t: Dictionary) -> bool: return t.state in ["ready", "loaded", "opening"]).map(func(t: Dictionary) -> int: return t.id)


func step_second(w: SimWorld) -> void:
	var fit: float = w.boat.condition("tubes") * w.boat.crew_factor()
	for t in tubes:
		if t.state == "opening":
			t.progress += maxf(fit, 0.1) / _boat.tube_ready_s
			if t.progress >= 1.0:
				t.state = "ready"
				t.progress = 1.0
				w.raise("tube_ready", "info", "%s tube ready." % tube_spec(t.id).name, {"tube": t.id})
		elif t.state == "loading" and not w.boat.silent and absf(w.boat.pitch) < 8.0:
			var stage := stage_of(t)
			var hands := (1.0 if w.assist.tubes else 0.0) + 0.6 * mini(helping(w, t), 2)
			var step: float = hands * w.boat.work_rate("tube_space") * w.boat.condition("tubes") * w.skill("torpedoes", 0.25) / _boat.reload_time_s
			t.progress += step
			w.boat.trim_moment += step * 0.05
			if stage_of(t) != stage and t.progress < 1.0:
				w.raise("tube_stage", "info", "", {"tube": t.id, "stage": stage_of(t)})
			if t.progress >= 1.0:
				t.state = "loaded"
				t.progress = 1.0
				loading = 0
				w.raise("tube_loaded", "notice", "%s tube loaded." % tube_spec(t.id).name, {"tube": t.id})
	_work_gun(w)


## Loading by hand: drain the tube, rig the gear, haul the torpedo in, shut the door behind it.
func stage_of(t: Dictionary) -> String:
	return "drain" if t.progress < 0.15 else ("rig" if t.progress < 0.35 else ("haul" if t.progress < 0.85 else "shut"))


## Players lending a hand at this tube in the last couple of seconds.
func helping(w: SimWorld, t: Dictionary) -> int:
	return t.helpers.values().filter(func(until: float) -> bool: return until > w.clock.time_s()).size()


func _work_gun(w: SimWorld) -> void:
	if gun_manned and (not w.boat.surfaced() or not w.boat.works("gun")):
		gun_manned = false
		gun_firing = false
	var gun := SimData.weapon(_boat.gun.id)
	gun_progress = move_toward(gun_progress, 1.0 if gun_manned else 0.0, 1.0 / gun.man_s)
	if not gun_firing or gun_progress < 1.0 or gun_rounds <= 0:
		return
	gun_wait -= 1.0
	var ashore := SimErrands.gun_target(w, gun_target)
	if not ashore.is_empty():
		if gun_wait <= 0.0:
			_shell_the_shore(w, gun, ashore)
		return
	var contact := w.sensors.contact(gun_target)
	if gun_wait > 0.0 or contact.is_empty() or contact.last_sight_s < w.clock.time_s() - 20.0:
		return
	var target := w.ship(contact.ship)
	if target == null or target.sunk:
		gun_firing = false
		return
	var distance := w.distance_to(target)
	if distance > gun.range_m:
		return
	gun_wait = 60.0 / gun.rate_per_min
	gun_rounds -= 1
	var bearing := w.bearing_to(target)
	w.raise("gun_fired", "info", "", {"bearing_deg": bearing, "range_m": distance, "by": "us"})
	var chance: float = 0.42 * exp(-distance / gun.effective_m) * (1.0 - w.environment.sea_state * 0.1) * lerpf(0.5, 1.0, w.environment.daylight)
	chance *= clampf(target.length() / 100.0, 0.6, 1.3)
	if w.rng.randf() < chance:
		target.hurt(w, gun.damage * pow(5000.0 / target.spec().displacement_t, 0.4), "gun")
		w.raise("gun_hit", "notice", "Hit!", {"bearing_deg": bearing, "range_m": distance, "by": "us"})
	target.alarm(w, w.boat.x, w.boat.y, 100.0)
	w.alarm_everyone(w.boat.x, w.boat.y, 200.0, 12000.0)


## A building does not move, so the gun finds the range, but it is small and the boat is not still.
func _shell_the_shore(w: SimWorld, gun: Dictionary, r: Dictionary) -> void:
	var distance := w.distance_to_point(r.target.x, r.target.y)
	if distance > gun.range_m or r.target.health <= 0.0:
		return
	gun_wait = 60.0 / gun.rate_per_min
	gun_rounds -= 1
	var bearing := w.bearing_to_point(r.target.x, r.target.y)
	w.raise("gun_fired", "info", "", {"bearing_deg": bearing, "range_m": distance, "by": "us"})
	if w.rng.randf() < 0.6 * exp(-distance / gun.effective_m) * (1.0 - w.environment.sea_state * 0.1) * lerpf(0.5, 1.0, w.environment.daylight):
		w.raise("gun_hit", "notice", "Hit!", {"bearing_deg": bearing, "range_m": distance, "by": "us"})
		w.raise("shore_shell", "info", "", {"request": r.id, "bearing_deg": bearing, "range_m": distance, "hit": true})
		SimErrands.shell_hit(w, r, gun.damage)
	else:
		w.raise("shore_shell", "info", "", {"request": r.id, "bearing_deg": SimUnits.wrap360(bearing + w.rng.randfn(0.0, 0.8)), "range_m": distance + w.rng.randfn(60.0, 90.0), "hit": false})
	if w.clock.time_s() - r.alert_s > 3600.0:
		r.alert_s = w.clock.time_s()
		w.signals.append({"at_s": w.clock.time_s() + w.rng.randf_range(120.0, 500.0), "from": "", "x": w.boat.x, "y": w.boat.y, "error_m": 900.0})
	w.alarm_everyone(w.boat.x, w.boat.y, 200.0, 12000.0)


func snapshot(w: SimWorld) -> Dictionary:
	var list: Array = []
	for t in tubes:
		var s := tube_spec(t.id)
		var seconds := 0.0
		if t.state == "opening":
			seconds = (1.0 - t.progress) * _boat.tube_ready_s
		elif t.state == "loading":
			seconds = (1.0 - t.progress) * _boat.reload_time_s / maxf(0.6, (1.0 if w.assist.tubes else 0.0) + 0.6 * mini(helping(w, t), 2))
		list.append({"id": t.id, "name": s.name, "kind": s.kind, "facing": s.facing, "state": t.state, "progress": t.progress,
			"seconds_left": seconds, "stage": stage_of(t) if t.state == "loading" else null, "hands": helping(w, t), "torpedo": torpedo_for(t.id).id, "run_depth_m": run_depth})
	return {"tubes": list, "reloads": reloads, "reload_types": stock.duplicate(), "running": w.ordnance.crew_view(w),
		"gun": {"manned": gun_manned, "ready": gun_progress >= 1.0, "rounds": gun_rounds, "target": gun_target, "firing": gun_firing}}
