class_name SimWeapons
extends SimObject
## Torpedo tubes, reloads and the deck gun.

const SERVICE_S := 75.0      ## to draw a torpedo back, check it and run it home, for one pair of hands
const ALONE := 0.85          ## how fast one player loads a tube by himself, beside the sailors
const DRAWN := 0.3
const CHECKED := 0.7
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
	return loading != 0 and _loading_hands(w, tube(loading)) > 0.0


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
		elif t.state == "loading" and absf(w.boat.pitch) < 8.0:
			var stage := stage_of(t)
			var step: float = _loading_hands(w, t) * w.boat.crew_factor() * (1.0 - w.boat.compartments.tube_space.smoke * 0.6) * w.boat.condition("tubes") * w.skill("torpedoes", 0.25) / _boat.reload_time_s
			t.progress += step
			w.boat.trim_moment += step * 0.05
			if stage_of(t) != stage and t.progress < 1.0:
				w.raise("tube_stage", "info", "", {"tube": t.id, "stage": stage_of(t)})
			if t.progress >= 1.0:
				t.state = "loaded"
				t.progress = 1.0
				loading = 0
				w.raise("tube_loaded", "notice", "%s tube loaded." % tube_spec(t.id).name, {"tube": t.id})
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
	for key: String in ["weak", "checked", "found", "seen_to", "touched_s", "going_home"]:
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


## Sent once a second by a player at the tube.
func service(w: SimWorld, id: int, player: int) -> Dictionary:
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
	if absf(w.boat.pitch) >= 8.0:
		return SimCommands.no("She is not level enough to move a torpedo.")
	if fish(w, t).checked and t.state == "loaded":
		return SimCommands.no("That torpedo has been checked.")  # whoever is still holding on does not start all over again
	if t.state == "loaded":
		t.state = "service"
		t.progress = 0.0
		t.going_home = false
	t.helpers[player] = w.clock.time_s() + 1.6
	t.touched_s = w.clock.time_s()
	return SimCommands.OK


func _look_after_torpedoes(w: SimWorld) -> void:
	var hunted: bool = w.advice.level in ["hunted", "under_attack"]
	var out := in_service()
	if out != 0:
		var t := tube(out)
		var hands := helping(w, t)
		if hands == 0 and not hunted and w.clock.time_s() - t.touched_s > LEFT_LYING_S:
			if not t.going_home:
				# As far as it was drawn out, it has to go back. What was not checked stays unchecked.
				t.going_home = true
				t.progress = maxf(CHECKED, 1.0 - t.progress)
			hands = 1
		if hands > 0 and absf(w.boat.pitch) < 8.0:
			var before: float = t.progress
			t.progress += (1.0 + 0.6 * (mini(hands, 2) - 1)) * w.boat.crew_factor() * (1.0 - w.boat.compartments.tube_space.smoke * 0.6) / SERVICE_S
			if before < 0.5 and t.progress >= 0.5:
				t.found = t.weak
				t.weak = ""
				t.checked = true
				w.raise("torpedo_checked", "info", "", {"tube": t.id, "found": t.found})
			if t.progress >= 1.0:
				t.state = "loaded"
				t.progress = 1.0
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
	return "draw" if t.progress < DRAWN else ("check" if t.progress < CHECKED else "home")


## A torpedo of a ton and a half is on the move. Checking it makes no noise, and nor does letting it lie.
func moving_a_torpedo(w: SimWorld) -> bool:
	var t := tube(in_service())
	return not t.is_empty() and service_stage(t) != "check" and (helping(w, t) > 0 or t.going_home and not w.advice.level in ["hunted", "under_attack"])


# --- loading ----------------------------------------------------------------

## Loading by hand: drain the tube, rig the gear, haul the torpedo in, shut the door behind it.
func stage_of(t: Dictionary) -> String:
	return "drain" if t.progress < 0.15 else ("rig" if t.progress < 0.35 else ("haul" if t.progress < 0.85 else "shut"))


## Players lending a hand at this tube in the last couple of seconds.
## The sailors leave the gear alone in silent running. A player may work it in spite of that.
func _loading_hands(w: SimWorld, t: Dictionary) -> float:
	var hands := mini(helping(w, t), 2)
	if w.assist.tubes and not w.boat.silent:
		return 1.0 + 0.6 * hands
	return [0.0, ALONE, 1.4][hands]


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
			seconds = (1.0 - t.progress) * _boat.reload_time_s / maxf(ALONE, _loading_hands(w, t))
		elif t.state == "service":
			seconds = (1.0 - t.progress) * SERVICE_S
		var checked: bool = t.get("checked", false) and t.state != "empty"
		list.append({"id": t.id, "checked": checked, "found": t.get("found", "") if checked else "", "name": s.name, "kind": s.kind, "facing": s.facing, "state": t.state, "progress": t.progress,
			"seconds_left": seconds, "stage": stage_of(t) if t.state == "loading" else (service_stage(t) if t.state == "service" else null), "hands": helping(w, t), "torpedo": torpedo_for(t.id).id, "run_depth_m": run_depth})
	return {"tubes": list, "reloads": reloads, "reload_types": stock.duplicate(), "running": w.ordnance.crew_view(w),
		"gun": {"manned": gun_manned, "ready": gun_progress >= 1.0, "rounds": gun_rounds, "target": gun_target, "firing": gun_firing}, "guns": w.gunnery.snapshot(w)}
