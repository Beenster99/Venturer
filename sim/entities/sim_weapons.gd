class_name SimWeapons
extends SimObject
## Torpedo tubes, reloads and the deck gun.

## Work by hand goes by strokes: one order is one heave, and each stage takes so many. {stage: [ends at, strokes]}
const LOADING := {"drain": [0.15, 1], "open": [0.2, 1], "rig": [0.5, 5], "haul": [0.9, 5], "shut": [1.0, 1]}
const SERVICE := {"draw": [0.3, 3], "check": [0.7, 3], "home": [1.0, 3]}
const LOOKED_AT := ["gyro", "depth", "pistol"]   ## in this order, one to a stroke
const DRAIN_S := 5.0         ## a tube runs dry by itself once its valve is open
const LOUD_S := 3.0          ## how long a stroke can be heard
const HOME_S := 75.0         ## the sailors' pace with a torpedo that somebody left lying
const CHECKED := 0.7
const ALONE := 0.85          ## only the stations read this, until they show strokes in place of minutes
const LEFT_LYING_S := 120.0
const UPKEEP_S := 21600.0
## Hidden faults: how many torpedoes in a hundred have each. The others are a little better than the books say, so that all
## together they run and fail as the books say.
const WEAK_PERCENT := {"gyro": 8, "depth": 6, "pistol": 4}
const WEAK_GYRO := 2.5
const WEAK_DEPTH := 3.0
const WEAK_PISTOL := 0.6
const SOUND_GYRO := 0.839
const SOUND_DEPTH := 0.822
const TUNED_GYRO := 0.7

var tubes: Array = []       ## {id, state, progress, helpers, weapon, weak, checked, found}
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
var fish_no := 0             ## counts the torpedoes that have been in a tube
var upkeep_s := 0.0          ## quiet time since the sailors last looked a torpedo over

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


func is_loading(w: SimWorld) -> bool:
	return loading != 0 and (_sailors_load(w) or _loud(w, tube(loading)))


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
		elif t.state == "loading":
			if t.get("draining", false):
				_move_on(w, t, minf(1.0 / DRAIN_S * LOADING.drain[0], LOADING.drain[0] - t.progress))
			if t.state != "loading" or absf(w.boat.pitch) >= 8.0 or not _sailors_load(w):
				continue
			_move_on(w, t, w.boat.crew_factor() * (1.0 - w.boat.compartments.tube_space.smoke * 0.6) * w.boat.condition("tubes") * w.skill("torpedoes", 0.25) / _boat.reload_time_s)
	_look_after_torpedoes(w)
	_work_gun(w)


# --- upkeep -----------------------------------------------------------------

## The torpedo in a tube, with whatever is wrong with it. Nobody aboard knows of a fault until it has been checked.
func fish(w: SimWorld, t: Dictionary) -> Dictionary:
	if not t.has("weak"):
		fish_no += 1
		var draw := RandomNumberGenerator.new()
		draw.seed = hash([w.seed_value, "torpedo", fish_no])
		var luck := draw.randi_range(0, 99)
		t.merge({"weak": "", "checked": false, "found": "", "seen_to": false}, true)
		for fault: String in WEAK_PERCENT:
			if luck >= 0 and luck < WEAK_PERCENT[fault]:
				t.weak = fault
			luck -= WEAK_PERCENT[fault]
	return t


## A fresh torpedo goes in.
func put_in(t: Dictionary, weapon: String) -> void:
	t.weapon = weapon
	for key: String in ["weak", "checked", "found", "seen_to", "touched_s", "going_home", "looked", "draining", "loud_until"]:
		t.erase(key)


## How this one runs: {gyro, depth: times the usual error, fails: chance}
func running_of(w: SimWorld, t: Dictionary) -> Dictionary:
	fish(w, t)
	var fails: float = torpedo_for(t.id).failure_chance - WEAK_PERCENT.pistol * 0.01 * WEAK_PISTOL
	return {"gyro": WEAK_GYRO * SOUND_GYRO if t.weak == "gyro" else (TUNED_GYRO if t.checked else SOUND_GYRO),
		"depth": WEAK_DEPTH * SOUND_DEPTH if t.weak == "depth" else SOUND_DEPTH, "fails": fails + (WEAK_PISTOL if t.weak == "pistol" else 0.0)}


func in_service() -> int:
	for t in tubes:
		if t.state == "service":
			return t.id
	return 0


## One stroke by a player at a torpedo drawn back for a check. The first draws it out of its tube.
func service(w: SimWorld, id: int, stage: String, player: int) -> Dictionary:
	var t := tube(id)
	if t.is_empty():
		return SimCommands.no("There is no such tube.")
	if tube_spec(id).kind == "external":
		return SimCommands.no("Nobody can get at an external tube.")
	if t.state in ["ready", "opening"]:
		return SimCommands.no("Shut the bow cap first." if tube_spec(id).facing == "bow" else "Shut the cap first.")
	if not t.state in ["loaded", "service"]:
		return SimCommands.no("There is no torpedo in it.")
	if loading != 0:
		return SimCommands.no("The gear is in use. They are loading a tube.")
	if in_service() != 0 and in_service() != id:
		return SimCommands.no("%s's torpedo is still out." % tube_spec(in_service()).name)
	if _is_past(SERVICE, stage, service_stage(t) if t.state == "service" else "", w, t):
		return SimCommands.OK
	if absf(w.boat.pitch) >= 8.0:
		return SimCommands.no("She is not level enough to move a torpedo.")
	if fish(w, t).checked and t.state == "loaded":
		return SimCommands.no("That torpedo has been checked.")
	var now := service_stage(t) if t.state == "service" else "draw"
	if stage != "" and stage != now:
		return SimCommands.no(NOT_NOW)
	if not w.may_stroke(player):
		return SimCommands.OK
	if t.state == "loaded":
		t.state = "service"
		t.progress = 0.0
		t.going_home = false
		t.looked = 0
	_worked(w, t, player)
	t.touched_s = w.clock.time_s()
	if now == "check":
		t.looked = mini(int(t.get("looked", 0)) + 1, 3)
		t.progress = lerpf(SERVICE.draw[0], SERVICE.check[0], t.looked / 3.0)
		if t.weak == LOOKED_AT[t.looked - 1]:
			t.found = t.weak
			t.weak = ""
			w.raise("torpedo_checked", "info", "", {"tube": t.id, "found": t.found})
		if t.looked == 3:
			t.checked = true
			if t.found == "":
				w.raise("torpedo_checked", "info", "", {"tube": t.id, "found": ""})
		return SimCommands.OK
	t.loud_until = w.clock.time_s() + LOUD_S
	t.progress = _after_a_stroke(SERVICE, now, t.progress)
	_if_home(t)
	return SimCommands.OK


func _if_home(t: Dictionary) -> void:
	if t.progress >= 1.0:
		t.state = "loaded"
		t.progress = 1.0


func _look_after_torpedoes(w: SimWorld) -> void:
	var hunted: bool = w.advice.level in ["hunted", "under_attack"]
	var out := in_service()
	if out != 0:
		var t := tube(out)
		if not hunted and w.clock.time_s() - t.touched_s > LEFT_LYING_S:
			if not t.going_home:
				# As far as it was drawn out, it has to go back. What was not checked stays unchecked.
				t.going_home = true
				t.progress = maxf(CHECKED, 1.0 - t.progress)
			if absf(w.boat.pitch) < 8.0:
				t.progress += w.boat.crew_factor() * (1.0 - w.boat.compartments.tube_space.smoke * 0.6) / HOME_S
				_if_home(t)
		return
	if w.advice.level != "none" or w.boat.silent or loading != 0:
		return
	upkeep_s += 1.0
	if upkeep_s >= UPKEEP_S:
		upkeep_s = 0.0
		for t in tubes:
			if t.state == "loaded" and tube_spec(t.id).kind == "internal" and not fish(w, t).checked and not t.seen_to:
				t.weak = ""
				t.seen_to = true
				return


static func service_stage(t: Dictionary) -> String:
	return _stage(SERVICE, t.progress)


## The stage that a piece of work has come to.
static func _stage(work: Dictionary, progress: float) -> String:
	for stage: String in work:
		if progress < work[stage][0] - 0.0001:
			return stage
	return work.keys()[-1]


static func _begins(work: Dictionary, stage: String) -> float:
	var at: int = work.keys().find(stage)
	return 0.0 if at == 0 else work.values()[at - 1][0]


## A stroke never reaches into the next stage.
static func _after_a_stroke(work: Dictionary, stage: String, progress: float) -> float:
	var end: float = work[stage][0]
	var left: float = end - progress - (end - _begins(work, stage)) / work[stage][1]
	return end if left < 0.0001 else end - left


## {done, of}: strokes of the present stage. What the sailors did counts as well.
static func _strokes(work: Dictionary, stage: String, progress: float) -> Dictionary:
	var start := _begins(work, stage)
	var of: int = work[stage][1]
	return {"done": clampi(floori((progress - start) / (work[stage][0] - start) * of + 0.01), 0, of), "of": of}


## A torpedo of a ton and a half is on the move. Checking it makes no noise, and nor does letting it lie.
func moving_a_torpedo(w: SimWorld) -> bool:
	var t := tube(in_service())
	return not t.is_empty() and service_stage(t) != "check" and (_loud(w, t) or _sailors_at(w, t))


## Whether the sailors are moving the work at this tube on by themselves.
func _sailors_at(w: SimWorld, t: Dictionary) -> bool:
	if absf(w.boat.pitch) >= 8.0:
		return false
	if t.state == "loading":
		return _sailors_load(w) and not t.get("draining", false)
	return t.state == "service" and t.going_home and w.clock.time_s() - t.touched_s > LEFT_LYING_S and not w.advice.level in ["hunted", "under_attack"]


# --- loading ----------------------------------------------------------------

const NOT_NOW := "That is not the next thing to do."


## Loading: drain the tube, open the rear door, rig the gear, haul the torpedo in, shut the door behind it.
static func stage_of(t: Dictionary) -> String:
	return _stage(LOADING, t.progress if t.state == "loading" else 0.0)


## One stroke by a player at a tube that is empty or being loaded.
func work(w: SimWorld, id: int, stage: String, player: int) -> Dictionary:
	var t := tube(id)
	if t.is_empty():
		return SimCommands.no("There is no such tube.")
	if _is_past(LOADING, stage, stage_of(t) if t.state in ["empty", "loading"] else "", w, t):
		return SimCommands.OK
	if t.state in ["empty", "loading"] and stage != "" and stage != stage_of(t):
		return SimCommands.no(NOT_NOW)
	if absf(w.boat.pitch) >= 8.0:
		return SimCommands.no("She is not level enough to move a torpedo.")
	if t.get("draining", false):
		return SimCommands.OK
	if not w.may_stroke(player, false):
		return SimCommands.OK
	if t.state != "loading":
		var begun := SimCommands.load_tube(w, id)
		if not begun.ok:
			return begun
	w.may_stroke(player)
	_worked(w, t, player)
	var now := stage_of(t)
	if now == "drain":
		t.draining = true
		return SimCommands.OK
	t.loud_until = w.clock.time_s() + LOUD_S
	_move_on(w, t, _after_a_stroke(LOADING, now, t.progress) - t.progress)
	return SimCommands.OK


## A tube being loaded comes further on, whoever does it.
func _move_on(w: SimWorld, t: Dictionary, step: float) -> void:
	var stage := stage_of(t)
	t.progress += step
	w.boat.trim_moment += step * 0.05
	if stage_of(t) != stage or t.progress >= 0.9999:
		t.draining = false
		if t.progress < 0.9999:
			w.raise("tube_stage", "info", "", {"tube": t.id, "stage": stage_of(t)})
	if t.progress >= 0.9999:
		t.state = "loaded"
		t.progress = 1.0
		loading = 0
		w.raise("tube_loaded", "notice", "%s tube loaded." % tube_spec(t.id).name, {"tube": t.id})


## The sailors leave the gear alone in silent running. A player may work it in spite of that.
func _sailors_load(w: SimWorld) -> bool:
	return w.assist.tubes and not w.boat.silent


## A held key sends a stroke or two too many, for the stage just finished or the job just done. Those are let pass without a word.
func _is_past(stages: Dictionary, stage: String, now: String, w: SimWorld, t: Dictionary) -> bool:
	if stage == "":
		return false
	if now != "":
		return stages.keys().find(stage) < stages.keys().find(now)
	return stage == stages.keys()[-1] and t.state in ["loaded", "ready", "opening"] and w.clock.time_s() < t.get("loud_until", -INF)


func _loud(w: SimWorld, t: Dictionary) -> bool:
	return t.get("loud_until", -INF) > w.clock.time_s()


func _worked(w: SimWorld, t: Dictionary, player: int) -> void:
	t.helpers[player] = w.clock.time_s() + 1.5


## Players who have worked at this tube in the last couple of seconds.
func helping(w: SimWorld, t: Dictionary) -> int:
	return t.helpers.values().filter(func(until: float) -> bool: return until > w.clock.time_s()).size()


func _work_gun(w: SimWorld) -> void:
	if gun_manned and (not w.boat.surfaced() or not w.boat.works("gun")):
		gun_manned = false
		gun_firing = false
	var gun := SimData.weapon(_boat.gun.id)
	gun_progress = move_toward(gun_progress, 1.0 if gun_manned else 0.0, 1.0 / gun.man_s)
	if w.gunnery.manned("deck"):
		return  # a player is laying it, and they load for him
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
		w.gunnery.strike_ship(w, target)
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
		w.gunnery.strike_shore(w, r, Vector2(r.target.x, r.target.y))
	else:
		w.raise("shore_shell", "info", "", {"request": r.id, "bearing_deg": SimUnits.wrap360(bearing + w.rng.randfn(0.0, 0.8)), "range_m": distance + w.rng.randfn(60.0, 90.0), "hit": false})
	w.gunnery.rouse_shore(w, r)
	w.alarm_everyone(w.boat.x, w.boat.y, 200.0, 12000.0)


func snapshot(w: SimWorld) -> Dictionary:
	var list: Array = []
	for t in tubes:
		var s := tube_spec(t.id)
		var seconds := 0.0
		if t.state == "opening":
			seconds = (1.0 - t.progress) * _boat.tube_ready_s
		elif t.state == "loading":
			seconds = (1.0 - t.progress) * _boat.reload_time_s
		elif t.state == "service":
			seconds = (1.0 - t.progress) * HOME_S
		var stage: Variant = stage_of(t) if t.state in ["empty", "loading"] else (service_stage(t) if t.state == "service" else null)
		var strokes := {"done": 0, "of": 0} if stage == null else _strokes(SERVICE if t.state == "service" else LOADING, stage, t.progress if t.state != "empty" else 0.0)
		list.append({"id": t.id, "checked": t.get("checked", false) and t.state != "empty", "found": t.get("found", "") if t.state != "empty" else "", "looked": int(t.get("looked", 0)) if t.state == "service" else 0, "name": s.name, "kind": s.kind, "facing": s.facing, "state": t.state, "progress": t.progress,
			"seconds_left": seconds, "stage": stage if t.state != "empty" else null, "strokes": strokes.done, "strokes_of": strokes.of, "draining": t.get("draining", false), "sailors": _sailors_at(w, t), "hands": helping(w, t), "torpedo": torpedo_for(t.id).id, "run_depth_m": run_depth})
	return {"tubes": list, "reloads": reloads, "reload_types": stock.duplicate(), "running": w.ordnance.crew_view(w),
		"gun": {"manned": gun_manned, "ready": gun_progress >= 1.0, "rounds": gun_rounds, "target": gun_target, "firing": gun_firing}, "guns": w.gunnery.snapshot(w)}
