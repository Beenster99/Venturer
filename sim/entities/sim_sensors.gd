class_name SimSensors
extends SimObject
## Everything the crew sees and hears, and the plot they build from it.
## A contact holds estimates only. The link to the real ship ("ship") never leaves the host.

const LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ"
const FADING_S := 75.0
const LOST_S := 420.0
const HELD_DEG := 6.0        ## trained by hand this close to her, the bearing settles finer
const LISTENER_S := 60.0     ## a player who trained the hydrophone this lately is still listening
const CERTAIN := 0.85        ## below this she is only what she looks like

var hydrophone_bearing := 0.0
var hydrophone_wanted := 0.0
var sweep := true
var trained_s := -INF        ## when a player last trained it by hand
var dwell_s := 0.0
var scope := ""              ## "", "search" or "attack"
var scope_wanted := ""
var watchers := {}           ## player -> {bearing, until_s}: who is searching with binoculars, and which way
var radar := false           ## switched on; it works only on the surface
var lamp := false            ## the signal lamp on the bridge is lit
var scope_height := 0.0
var scope_bearing := 0.0
var scope_wanted_bearing := 0.0
var high_power := false
var eye_height := -10.0
var exposed_s := 0.0
var contacts: Array = []
var named := 0
var own_noise := 0.0

var _matches := {}


func contact(id: String) -> Dictionary:
	for c in contacts:
		if c.id == id:
			return c
	return {}


func contact_for(ship_id: String) -> Dictionary:
	for c in contacts:
		if c.ship == ship_id:
			return c
	return {}


func id_for(ship_id: String) -> String:
	return contact_for(ship_id).get("id", "")


func step(w: SimWorld, dt: float) -> void:
	hydrophone_bearing = _turn(hydrophone_bearing, hydrophone_wanted, 24.0 * dt)
	scope_bearing = _turn(scope_bearing, scope_wanted_bearing, 40.0 * dt)
	var up := scope_wanted != "" and scope_wanted == scope and w.boat.works(scope + "_periscope")
	scope_height = move_toward(scope_height, 1.0 if up else 0.0, dt / 6.0)
	if scope_height <= 0.0:
		scope = scope_wanted
	var mast := 1.2 if scope == "search" else 0.9
	eye_height = w.boat.spec().periscope_depth_m - w.boat.depth + mast - (1.0 - scope_height) * 9.0 if scope != "" else -10.0
	exposed_s = exposed_s + dt if eye_height > 0.1 and not w.boat.surfaced() else 0.0


func _turn(from: float, to: float, most: float) -> float:
	return SimUnits.wrap360(from + clampf(SimUnits.wrap180(to - from), -most, most))


func step_second(w: SimWorld) -> void:
	own_noise = _own_masking(w)
	for c in contacts:
		_reckon(w, c)
	_work_hydrophone(w)
	_work_lookouts(w)
	_work_radar(w)
	for c in contacts:
		_review(w, c)


# --- hydrophones ------------------------------------------------------------

func _own_masking(w: SimWorld) -> float:
	return maxf(0.0, w.boat.noise_db - 104.0) * 0.9


## How far a sound stands out from the background, in decibels, trained straight at it.
func excess_db(w: SimWorld, source_db: float, distance: float, bearing: float) -> float:
	var background: float = w.boat.spec().hydrophone.threshold_db + own_noise + (w.environment.sea_state - 2.0) * 1.2
	if w.clock.time_s() < w.ordnance.reverb_until:
		background += 16.0
	if absf(SimUnits.wrap180(bearing - w.boat.heading - 180.0)) < w.boat.spec().hydrophone.stern_blind_deg:
		background += 9.0
	if w.below_layer(w.boat.depth):
		background += 5.0
	background += (1.0 - w.boat.condition("hydrophone")) * 14.0
	background -= (w.skills.listening - 0.5) * 3.0
	return source_db - 15.0 * log(maxf(distance, 10.0)) / log(10.0) - background


func _beam_loss(w: SimWorld, off_deg: float) -> float:
	return minf(26.0, 12.0 * pow(off_deg / w.boat.spec().hydrophone.beam_deg, 2.0))


func player_listens(w: SimWorld) -> bool:
	return not sweep and w.clock.time_s() - trained_s < LISTENER_S


func _listening(w: SimWorld) -> bool:
	return w.boat.works("hydrophone") and w.boat.depth > w.boat.spec().draught_m - 1.0


func _work_hydrophone(w: SimWorld) -> void:
	if not _listening(w):
		return
	var strongest := 0.0
	for s: SimShip in w.ships:
		if s.sunk or s.sinking > 0.6:
			continue
		var bearing := w.bearing_to(s)
		var excess := excess_db(w, s.noise_db(), w.distance_to(s), bearing)
		if excess < -4.0:
			continue
		var known := contact_for(s.id)
		if sweep:
			var chance := (0.16 if known.is_empty() else 0.3) / (1.0 + exp(-excess / 1.5))
			if w.rng.randf() < chance * w.boat.crew_factor():
				_hear(w, s, excess, 3.0)
				if excess > strongest:
					strongest = excess
					hydrophone_wanted = bearing
					dwell_s = 5.0
		else:
			var off := absf(SimUnits.wrap180(bearing - hydrophone_bearing))
			var heard := excess - _beam_loss(w, off)
			if heard > -1.0 and w.rng.randf() < 0.55 / (1.0 + exp(-heard)):
				_hear(w, s, heard, 1.0 if off < HELD_DEG else 1.6)
	if sweep:
		dwell_s -= 1.0
		if dwell_s <= 0.0:
			hydrophone_wanted = SimUnits.wrap360(hydrophone_wanted + 9.0)


func _hear(w: SimWorld, s: SimShip, excess: float, bearing_err: float) -> void:
	var c := _get_or_make(w, s, "sound", bearing_err)
	c.last_sound_s = w.clock.time_s()
	c.listen_s += 3.0
	c.loudness = lerpf(c.loudness, excess, 0.2)
	c.loud_slow = lerpf(c.loud_slow, excess, 0.012)
	_count_turns(w, c, s)
	var known: float = c.listen_s
	_measure(w, c, s, bearing_err, maxf(0.2, 0.55 * exp(-known / 420.0)), maxf(14.0, 70.0 * exp(-known / 330.0)), maxf(1.1, 4.5 * exp(-known / 150.0)), 0.07)
	_learn(w, c, minf(0.45, 0.1 + known / 700.0), 0.03)


## The operator counts her propeller. Working up or easing down is a sign to weigh, not proof of what she knows.
## A sailor comes back to her now and then, and is sure only after a while. When a player is listening nobody reports it for him:
## he can hear it himself, and has to say so.
func _count_turns(w: SimWorld, c: Dictionary, s: SimShip) -> void:
	var counted: float = c.get("turns", -1.0)
	if counted < 0.0 or c.listen_s < 45.0:
		c.turns = s.speed if counted < 0.0 else lerpf(counted, s.speed, 0.3)
		return
	var change := s.speed - counted
	if absf(change) < maxf(1.0, counted * 0.1):
		c.turns = lerpf(counted, s.speed, 0.004)
		c.erase("doubt_until_s")
		return
	if player_listens(w):
		c.turns = s.speed
		c.erase("doubt_until_s")
		return
	if not c.has("doubt_until_s"):
		c.doubt_until_s = w.clock.time_s() + w.rng.randf_range(10.0, 16.0)
	if w.clock.time_s() < c.doubt_until_s:
		return
	c.erase("doubt_until_s")
	c.turns = s.speed
	if change > 0.0:
		c.wary = true
	w.raise("propeller_change", "notice", "Contact %s: her propellers are %s." % [c.id, "speeding up" if change > 0.0 else "slowing down"],
			{"contact": c.id, "bearing_deg": c.bearing, "change": "faster" if change > 0.0 else "slower"})


# --- periscope and lookouts -------------------------------------------------

## Somebody is searching that way with binoculars.
func watched_way(w: SimWorld, bearing: float) -> bool:
	return watchers.values().any(func(v: Dictionary) -> bool: return v.until_s > w.clock.time_s() and absf(SimUnits.wrap180(bearing - v.bearing)) < 20.0)


func can_see(w: SimWorld, s: SimShip) -> bool:
	if s.sunk or s.submerged():
		return false
	var eye := 5.5 if w.boat.surfaced() else eye_height
	if eye < 0.15:
		return false
	var horizon: float = 3570.0 * (sqrt(eye) + sqrt(s.spec().mast_height_m))
	var reach := w.sight_range(15000.0, 3400.0) * (1.0 if w.boat.surfaced() else (0.95 if high_power else 0.7))
	reach *= clampf(sqrt(s.length() / 100.0), 0.45, 1.35)
	if s.spec().get("lit", false) and w.environment.daylight < 0.5:
		reach = maxf(reach, minf(13000.0, w.environment.visibility_m))  # lit from end to end, for everyone to see
	if w.boat.surfaced() and watched_way(w, w.bearing_to(s)):
		reach *= 1.2
	return w.distance_to(s) < minf(horizon, reach * w.skill("lookout", 0.08))


func half_field() -> float:
	return 4.5 if high_power else 16.0


func on_crosswire(w: SimWorld) -> SimShip:
	var best: SimShip = null
	var closest := 4.0 if high_power else 9.0
	for s: SimShip in w.ships:
		var off := absf(SimUnits.wrap180(w.bearing_to(s) - scope_bearing))
		if off < closest and can_see(w, s):
			closest = off
			best = s
	return best


func _work_lookouts(w: SimWorld) -> void:
	var on_top := w.boat.surfaced()
	lamp = lamp and on_top
	if not on_top and eye_height < 0.15:
		return
	if not on_top and w.assist.periscope:
		_sailor_scope(w)
	for s: SimShip in w.ships:
		if not can_see(w, s):
			continue
		if on_top:
			if w.rng.randf() < (0.6 if watched_way(w, w.bearing_to(s)) else 0.2):
				_see(w, s, 1.5)
		elif absf(SimUnits.wrap180(w.bearing_to(s) - scope_bearing)) < half_field() and w.rng.randf() < 0.6:
			_see(w, s, 0.8)
	if on_top and w.assist.periscope and int(w.clock.time_s()) % 40 == 0:
		for s: SimShip in w.ships:
			if can_see(w, s):
				_mark(w, s, 1.5)


## Good for range and poor for bearing. From the autumn of 1942 the Germans carry receivers that hear it.
func _work_radar(w: SimWorld) -> void:
	radar = radar and w.boat.surfaced() and w.boat.spec().has("radar")
	if not radar or not w.boat.powered("hydrophone"):
		return
	var set: Dictionary = w.boat.spec().radar
	for s: SimShip in w.ships:
		if s.sunk or s.submerged():
			continue
		var distance := w.distance_to(s)
		var reach: float = set.ship_m * clampf(sqrt(s.length() / 100.0), 0.55, 1.4)
		if distance < reach and w.rng.randf() < 0.12:
			var c := _get_or_make(w, s, "radar", 7.0)
			_measure(w, c, s, 7.0, 0.05, 50.0, 4.0, 0.5)
		if w.month() >= "1942-09" and s.spec().nationality == "German" and s.is_hunter() and distance < 14000.0 and w.rng.randf() < 0.0012:
			s.alarm(w, w.boat.x, w.boat.y, 2500.0)
	w.air.on_radar(w, set.aircraft_m)


func _sailor_scope(w: SimWorld) -> void:
	var newest := {}
	for c in contacts:
		if c.status != "sunk" and (newest.is_empty() or c.last_s > newest.last_s):
			newest = c
	if newest.is_empty() or exposed_s > 40.0:
		scope_wanted_bearing = SimUnits.wrap360(scope_wanted_bearing + 14.0)
	else:
		scope_wanted_bearing = newest.bearing


func _see(w: SimWorld, s: SimShip, bearing_err: float) -> void:
	var c := _get_or_make(w, s, "sight", bearing_err)
	c.last_sight_s = w.clock.time_s()
	c.wary = _looks_alarmed(w, s)
	_measure(w, c, s, bearing_err, 0.28, 40.0, 4.0, 0.3)
	_learn(w, c, 0.5, 0.05)


## Turning about, putting on speed, hands running to the guns: an eye on her can tell that she knows something.
func _looks_alarmed(w: SimWorld, s: SimShip) -> bool:
	return s.alarmed_at >= 0.0 and w.clock.time_s() - s.alarmed_at > 20.0 and w.clock.time_s() - s.alarmed_at < 2400.0


## A deliberate look: bearing, range by the ship's height, and the angle on her bow.
func observe(w: SimWorld) -> Dictionary:
	if w.boat.surfaced() and scope == "":
		var nearest: SimShip = null
		var closest := 12.0
		for s: SimShip in w.ships:
			var off := absf(SimUnits.wrap180(w.bearing_to(s) - scope_bearing))
			if off < closest and can_see(w, s):
				closest = off
				nearest = s
		return _mark(w, nearest, 1.4) if nearest != null else {}
	var target := on_crosswire(w)
	if target == null:
		return {}
	return _mark(w, target, 1.0 if high_power else 1.7)


func _mark(w: SimWorld, s: SimShip, care: float) -> Dictionary:
	var c := _get_or_make(w, s, "sight", 0.4)
	var now := w.clock.time_s()
	c.last_sight_s = now
	c.wary = _looks_alarmed(w, s)
	if now - c.last_mark_s > 8.0:
		c.marks += 1
	var practice := maxf(0.5, pow(0.78, c.marks - 1))
	var speed_err := 3.0
	if c.first_mark_s >= 0.0 and now - c.first_mark_s > 40.0:
		speed_err = maxf(0.6, 90.0 / (now - c.first_mark_s) + 0.3)
	var course_err := 14.0 * practice * care
	if s.spec().type != "merchant":
		# A warship turns and changes speed too often to be pinned down like a cargo ship.
		speed_err = maxf(speed_err, 2.6)
		course_err = maxf(course_err, 13.0)
	_measure(w, c, s, 0.4, 0.11 * practice * care, course_err, speed_err * care, 1.0)
	c.last_mark_s = now
	if c.first_mark_s < 0.0:
		c.first_mark_s = now
	# Only a close look settles what she is.
	var clear: bool = w.distance_to(s) < minf(5500.0, w.environment.visibility_m * 0.55) * (w.sight_range(1.0, 0.35) if w.environment.visibility_m > 1.0 else 1.0) or s.spec().get("lit", false) and w.environment.daylight < 0.5
	_learn(w, c, minf(0.55 + 0.15 * c.marks, 1.0 if clear else CERTAIN - 0.02), 1.0)
	return c


# --- the plot ---------------------------------------------------------------

func _get_or_make(w: SimWorld, s: SimShip, source: String, bearing_err: float) -> Dictionary:
	var now := w.clock.time_s()
	var c := contact_for(s.id)
	if c.is_empty():
		var letter := LETTERS[named % LETTERS.length()] + (str(named / LETTERS.length() + 1) if named >= LETTERS.length() else "")
		named += 1
		c = {"id": letter, "ship": s.id, "status": "tracked", "sources": [], "first_s": now, "last_s": now,
			"last_sound_s": -9999.0, "last_sight_s": -9999.0, "last_mark_s": -9999.0, "first_mark_s": -1.0, "marks": 0, "listen_s": 0.0,
			"bearing": w.bearing_to(s), "bearing_err": bearing_err, "bearing_rate": 0.0, "x": 0.0, "y": 0.0, "range_err": 0.7,
			"course": 0.0, "course_err": 110.0, "speed": 9.0, "speed_err": 5.0, "identity": 0.05, "loudness": 0.0, "loud_slow": 0.0,
			"luck_r": w.rng.randfn(0.0, 0.8), "luck_c": w.rng.randfn(0.0, 0.8), "luck_s": w.rng.randfn(0.0, 0.8), "placed": false,
			"course_shown": false, "wary": false, "taken_for": _first_glance(w, s)}
		contacts.append(c)
		var text: String = {"sound": "Propellers heard, bearing %03d.", "sight": "Ship in sight, bearing %03d.", "radar": "Radar contact, bearing about %03d."}[source]
		w.raise("contact_new", "notice", text % (roundi(c.bearing) % 360), {"contact": letter, "bearing_deg": c.bearing})
		w.stats.first_contact_s = minf(w.stats.first_contact_s, now)
	elif c.status == "lost":
		w.raise("contact_regained", "notice", "Contact %s again, bearing %03d." % [c.id, roundi(w.bearing_to(s)) % 360], {"contact": c.id, "bearing_deg": w.bearing_to(s)})
	if c.status != "sunk":
		c.status = "tracked"
	c.last_s = now
	if not source in c.sources:
		c.sources.append(source)
	return c


## Folds a measurement into the plot. Each contact has its own run of luck, so an estimate is
## steadily wrong until better information arrives, the way a real plot is.
func _measure(w: SimWorld, c: Dictionary, s: SimShip, bearing_err: float, range_err: float, course_err: float, speed_err: float, weight: float) -> void:
	var bearing := w.bearing_to(s) + w.rng.randfn(0.0, bearing_err * 0.5)
	if c.placed:
		# A rough bearing hardly moves a plot that rests on a good one. One far outside its error means the plot is wrong.
		var off := SimUnits.wrap180(bearing - c.bearing)
		var known: float = c.bearing_err
		if absf(off) < (known + bearing_err) * 1.5:
			var share := known * known / (known * known + bearing_err * bearing_err)
			bearing = c.bearing + off * share
			bearing_err = maxf(0.3, bearing_err * sqrt(share))
	var distance := w.distance_to(s)
	c.luck_r = c.luck_r * 0.999 + w.rng.randfn(0.0, 0.03)
	c.luck_c = c.luck_c * 0.999 + w.rng.randfn(0.0, 0.03)
	c.luck_s = c.luck_s * 0.999 + w.rng.randfn(0.0, 0.03)
	c.bearing_err = bearing_err
	c.range_err = minf(c.range_err, range_err) if range_err < c.range_err else lerpf(c.range_err, range_err, 0.02)
	c.course_err = course_err if course_err < c.course_err else lerpf(c.course_err, course_err, 0.02)
	c.speed_err = speed_err if speed_err < c.speed_err else lerpf(c.speed_err, speed_err, 0.02)
	var guess := maxf(150.0, distance * (1.0 + clampf(c.luck_r * c.range_err, -0.65, 1.2)))
	var old := range_to(w, c)
	var shown: float = guess if not c.placed else lerpf(old, guess, weight)
	c.placed = true
	c.x = w.boat.x + sin(deg_to_rad(bearing)) * shown
	c.y = w.boat.y + cos(deg_to_rad(bearing)) * shown
	c.bearing = SimUnits.wrap360(bearing)
	var course: float = s.heading + c.luck_c * c.course_err
	c.course = SimUnits.wrap360(c.course + SimUnits.wrap180(course - c.course) * (weight if c.course_shown else 1.0))
	c.course_shown = true
	c.speed = lerpf(c.speed, clampf(s.speed + c.luck_s * c.speed_err, 0.0, 32.0), weight)


func range_to(w: SimWorld, c: Dictionary) -> float:
	return Vector2(c.x - w.boat.x, c.y - w.boat.y).length()


func _reckon(w: SimWorld, c: Dictionary) -> void:
	if c.status == "sunk":
		return
	var way: float = c.speed * SimUnits.KN_TO_MPS
	c.x += sin(deg_to_rad(c.course)) * way
	c.y += cos(deg_to_rad(c.course)) * way
	var before: float = c.bearing
	c.bearing = SimUnits.bearing(c.x - w.boat.x, c.y - w.boat.y)
	c.bearing_rate = lerpf(c.bearing_rate, SimUnits.wrap180(c.bearing - before) * 60.0, 0.08)
	var distance := maxf(200.0, range_to(w, c))
	c.range_err = minf(1.0, c.range_err + (0.15 + c.speed_err * 0.5) / distance * 0.5)
	c.course_err = minf(110.0, c.course_err + 0.03)
	c.speed_err = minf(6.0, c.speed_err + 0.003)
	var astray: float = c.speed_err * SimUnits.KN_TO_MPS + way * minf(1.0, deg_to_rad(c.course_err)) * 0.5
	c.bearing_err = minf(60.0, c.bearing_err + rad_to_deg(astray / distance))


func _learn(w: SimWorld, c: Dictionary, most: float, pace: float) -> void:
	if c.identity >= most:
		return
	var before: float = c.identity
	c.identity = minf(1.0, lerpf(c.identity, most, pace) + 0.001)
	if before < 0.62 and c.identity >= 0.62:
		w.raise("contact_identified", "notice", "Contact %s: %s." % [c.id, describe(w, c)], {"contact": c.id, "bearing_deg": c.bearing})
	if c.identity >= CERTAIN and c.taken_for != "":
		var wrong: String = SimData.ship(c.taken_for).name
		c.taken_for = ""
		if before >= 0.62:
			w.raise("contact_identified", "notice", "Contact %s is not what we took her for (%s). She is this: %s." % [c.id, wrong, describe(w, c)], {"contact": c.id, "bearing_deg": c.bearing, "corrected": true})


## What a hurried eye makes of her, "" when it is right.
func _first_glance(w: SimWorld, s: SimShip) -> String:
	if s.spec().get("lit", false) and w.environment.daylight < 0.5:
		return ""
	var luck := w.rng.randf()
	var likely: Dictionary = s.spec().get("mistaken_for", {})
	for id: String in likely:
		if serves(SimData.ship(id), w.theatre, w.month()):
			luck -= likely[id]
			if luck < 0.0:
				return id
	return ""


## The ship she appears to be. A trap is a coaster until her screens come down.
func apparent(w: SimWorld, c: Dictionary) -> Dictionary:
	var s := w.ship(c.ship)
	if s.spec().has("disguise") and not s.unmasked:
		return SimData.ship(s.spec().disguise)
	return SimData.ship(c.taken_for) if c.get("taken_for", "") != "" else s.spec()


func describe(w: SimWorld, c: Dictionary) -> String:
	var spec := apparent(w, c)
	if c.identity >= 0.62:
		return spec.name if c.identity >= CERTAIN else "%s, by the look of her" % spec.name
	if c.last_sight_s > 0.0:
		if spec.type == "submarine":
			return "Submarine, class uncertain"
		if spec.length_m < 60.0:
			return "Small vessel, type uncertain"
		return "Merchant ship, type uncertain" if spec.type == "merchant" else "Warship, class uncertain"
	if c.identity < 0.2:
		return "Faint propellers"
	# By ear: what kind of engine, and how big. Not what flag she flies.
	match String(w.ship(c.ship).spec().noise.kind):
		"turbine": return "Fast, light propellers, probably a warship"
		"diesel":
			if spec.length_m < 30.0:
				return "A small motor, starting and stopping"
			if w.ship(c.ship).spec().noise.blades >= 4:
				return "Slow, heavy propellers, probably a large ship"
			return "Light propellers, perhaps a submarine" if spec.type == "submarine" else "Quick diesel propellers, a small warship perhaps"
	return "One slow, light propeller, a small vessel" if spec.length_m < 80.0 else "Slow, heavy propellers, probably a large ship"


## The ships it might be. What she appears to be stands out as evidence builds, and appearances can deceive.
func matches(w: SimWorld, c: Dictionary) -> Array:
	var truth := apparent(w, c)
	var key: String = "%s %s %.3f" % [c.ship, truth.id, c.identity]
	if _matches.has(key):
		return _matches[key].duplicate(true)
	if _matches.size() > 200:
		_matches.clear()
	var weights := {}
	var total := 0.0
	for id in SimData.ids("ships"):
		var other := SimData.ship(id)
		var weight: float = other.commonness
		if id != truth.id:
			if not serves(other, w.theatre, w.month()):
				continue
			weight *= pow(1.0 - minf(c.identity, 1.0), 1.2)
			if other.type != truth.type:
				weight *= pow(maxf(0.0, 1.0 - c.identity * 1.7), 1.5)
			if other.noise.kind != truth.noise.kind:
				weight *= maxf(0.1, 1.0 - c.identity)
			# Some ships are easily taken for others, and a trap is meant to be.
			if c.identity < CERTAIN and other.get("mistaken_for", {}).has(truth.id):
				weight = maxf(weight, other.commonness * other.mistaken_for[truth.id] * 0.4)
			if other.get("disguise", "") == truth.id:
				weight = maxf(weight, other.commonness * 0.7)
		weights[id] = weight
		total += weight
	var list: Array = []
	for id in weights:
		if weights[id] / total > 0.03:
			list.append({"ship_id": id, "likelihood": weights[id] / total})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.likelihood > b.likelihood)
	_matches[key] = list
	return list.duplicate(true)


## Whether a ship of this kind could be met there in that month.
static func serves(spec: Dictionary, theatre: String, month: String) -> bool:
	return theatre in ["", "home"] or spec.get("serves", []).any(func(s: Array) -> bool: return s[0] == theatre and month >= s[1] and month <= s[2])


func _review(w: SimWorld, c: Dictionary) -> void:
	if c.status == "sunk":
		return
	var age: float = w.clock.time_s() - c.last_s
	if w.ship(c.ship).sunk:
		c.status = "sunk"
	elif age > LOST_S and c.status != "lost":
		c.status = "lost"
		w.raise("contact_lost", "notice", "Contact %s lost." % c.id, {"contact": c.id, "bearing_deg": c.bearing})
	elif age > FADING_S and c.status == "tracked":
		c.status = "fading"


func behaviour(w: SimWorld, c: Dictionary) -> String:
	if c.course_err > 45.0 or c.status != "tracked":
		return "unknown"
	if c.speed < 1.0:
		return "stopped"
	var towards := absf(SimUnits.wrap180(c.course - c.bearing - 180.0))
	if towards < 25.0 and c.speed > 14.0 and range_to(w, c) < 2500.0:
		return "attacking"
	if towards < 40.0:
		return "closing"
	if towards > 130.0:
		return "opening"
	return "steady"


# --- snapshots --------------------------------------------------------------

func hydrophone_view(w: SimWorld) -> Dictionary:
	var sounds: Array = []
	if _listening(w):
		for s: SimShip in w.ships:
			if s.sunk:
				continue
			var kind: String = "breaking_up" if s.sinking > 0.0 else s.sound_kind()
			var source := 122.0 if s.sinking > 0.0 else s.noise_db()
			var before := sounds.size()
			_add_sound(w, sounds, w.bearing_to(s), w.distance_to(s), source, kind, s.speed * s.spec().noise.rpm_per_kn, s.spec().noise.blades)
			if sounds.size() > before:
				sounds[-1].merge({"key": s.sound_key(w), "trait": s.oddity if s.oddity != "" else "even"})
			if sounds.size() > before and kind == s.spec().noise.kind and s.spec().noise.has("voice"):
				sounds[-1].voice = s.spec().noise.voice
			if s.pinging:
				before = sounds.size()
				_add_sound(w, sounds, w.bearing_to(s), w.distance_to(s), 128.0, "asdic_ping", 0.0, 0)
				if sounds.size() > before:
					sounds[-1].merge({"key": s.sound_key(w) + "p", "trait": "even"})
		for t in w.ordnance.torpedoes:
			var before := sounds.size()
			_add_sound(w, sounds, w.bearing_to_point(t.x, t.y), w.distance_to_point(t.x, t.y), SimOrdnance.TORPEDO_DB, "torpedo", 1200.0, 4)
			if sounds.size() > before:
				sounds[-1].merge({"key": "t%d" % (hash([w.seed_value, t.id]) % 1000000), "trait": "even"})
	return {"works": w.boat.works("hydrophone"), "bearing_deg": hydrophone_bearing, "auto_sweep": sweep, "own_noise": clampf(own_noise / 18.0, 0.0, 1.0), "sounds": sounds}


func _add_sound(w: SimWorld, sounds: Array, bearing: float, distance: float, source_db: float, kind: String, rpm: float, blades: int) -> void:
	var excess := excess_db(w, source_db, distance, bearing) + 3.0
	if excess <= 0.0:
		return
	var here := excess - _beam_loss(w, absf(SimUnits.wrap180(bearing - hydrophone_bearing)))
	sounds.append({"bearing_deg": bearing, "strength": clampf(here / 24.0, 0.0, 1.0), "peak": clampf(excess / 24.0, 0.0, 1.0), "kind": kind, "rpm": rpm, "blades": blades})


func periscope_view(w: SimWorld) -> Dictionary:
	var target := on_crosswire(w) if w.boat.surfaced() or (scope != "" and eye_height > 0.15) else null
	var risk: float = exposed_s / 40.0 + absf(w.boat.speed) * 0.09 - w.environment.sea_state * 0.12 + maxf(0.0, eye_height - 0.8) * 0.4 + (w.environment.daylight - 1.0) * 0.6
	return {"lamp": lamp, "raised": scope if scope != "" and scope_wanted != "" else null, "height": scope_height, "bearing_deg": scope_bearing, "zoom": 6.0 if high_power else 1.5,
		"eye_height_m": eye_height, "exposed_s": exposed_s, "usable": eye_height > 0.15 and scope != "", "detect_risk": "low" if risk < 0.35 else ("fair" if risk < 0.9 else "high"),
		"on_contact": null if target == null or id_for(target.id) == "" else id_for(target.id)}


func contacts_view(w: SimWorld) -> Array:
	var list: Array = []
	for c in contacts:
		var distance := range_to(w, c)
		var louder: float = c.loudness - c.loud_slow
		list.append({"id": c.id, "status": c.status, "sources": c.sources.duplicate(), "first_s": c.first_s, "last_s": c.last_s, "age_s": w.clock.time_s() - c.last_s,
			"bearing_deg": c.bearing, "bearing_err_deg": c.bearing_err, "range_m": distance, "range_err_m": distance * c.range_err,
			"course_deg": c.course, "course_err_deg": c.course_err, "speed_kn": c.speed, "speed_err_kn": c.speed_err, "x_m": c.x, "y_m": c.y,
			"bearing_rate_dpm": c.bearing_rate, "identity": c.identity, "description": describe(w, c), "matches": matches(w, c),
			"behaviour": behaviour(w, c), "wary": c.wary, "trend": "louder" if louder > 0.8 else ("fainter" if louder < -0.8 else "steady")})
	return list
