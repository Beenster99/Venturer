class_name SimShore
extends SimObject
## What stands on the coast without being on the chart: batteries, signal stations, lighthouses and watch towers.
## Nobody aboard knows where they are. Bearings from two places show it, as well as the angle between them allows.
## A coast is the same for a whole campaign, and so is what stands on it.

const KINDS := ["battery", "signal_station", "lighthouse", "watch_tower"]
const TALL_M := {"battery": 5.0, "signal_station": 14.0, "lighthouse": 24.0, "watch_tower": 16.0}
const SEEN_M := {"battery": [7500.0, 700.0], "signal_station": [11000.0, 1100.0], "lighthouse": [16000.0, 2200.0], "watch_tower": [11000.0, 1100.0]}  ## by day, by night
const SAID := {"battery": "Guns ashore, bearing %03d.", "signal_station": "A signal station ashore, bearing %03d.", "lighthouse": "A lighthouse ashore, bearing %03d.", "watch_tower": "A tower ashore, bearing %03d."}
const REACH_M := 7000.0      ## how far a battery fires by day; less than half of it by night
const CLEAR_M := 5000.0      ## nobody is sent to a beach this near a battery
const APART_M := 3000.0
const ON_THE_WIRE_DEG := 1.5
const SAME_SPOT_M := 300.0
const LINES := 12
const MOST := 4

var laid := false
var landmarks: Array = []    ## {key, kind, x, y, heading, top, told, alert_s, next_s, flash_s, request}
var marks: Array = []        ## {id, key, kind, lines: [{x_m, y_m, bearing_deg, err}]}: all that the crew knows
var shelled_s := -INF


func setup(w: SimWorld, lively: bool) -> void:
	laid = true
	var coast: CoastShape = w.terrain.coast()
	if coast == null or not lively:
		return
	var draw := RandomNumberGenerator.new()
	draw.seed = hash([SimTerrain.land_seed(w.seed_value), "landmarks"])
	var kinds: Array = ["watch_tower", "signal_station", "lighthouse", "watch_tower"]
	for i in range(kinds.size() - 1, 0, -1):
		var other := draw.randi_range(0, i)
		var kept: String = kinds[i]
		kinds[i] = kinds[other]
		kinds[other] = kept
	if draw.randf() < 0.65:
		kinds[0] = "battery"
	var wanted := draw.randi_range(2, 4)
	for kind: String in kinds:
		if landmarks.size() >= wanted:
			return
		for attempt in 40:
			var at := _ground(w, coast, draw.randf_range(-15000.0, 15000.0), draw.randf_range(50.0, 100.0), kind == "lighthouse")
			if at == Vector2.INF or attempt < 30 and not _open_to_the_sea(w, at, kind) or landmarks.any(func(m: Dictionary) -> bool: return Vector2(m.x, m.y).distance_to(at) < APART_M):
				continue
			_put(w, kind, at)
			break


## The battery a request speaks of stands a little way along from what it guards.
func guard(w: SimWorld, r: Dictionary) -> void:
	var coast: CoastShape = w.terrain.coast()
	if coast == null or landmarks.any(func(m: Dictionary) -> bool: return m.request == r.id):
		return
	var others := landmarks.filter(func(m: Dictionary) -> bool: return m.kind != "battery")
	if landmarks.size() >= MOST and not others.is_empty():
		landmarks.erase(others[-1])
	var along := coast.along(r.x, r.y)
	var side := 1.0 if hash(r.id) % 2 == 0 else -1.0
	for off: float in [600.0, -600.0, 900.0, -900.0, 400.0, -400.0]:
		var at := _ground(w, coast, along + off * side, 90.0, false)
		if at != Vector2.INF and at.distance_to(Vector2(r.x, r.y)) < 2500.0 and _alone(at):
			_put(w, "battery", at, r.id)
			return
	var back := deg_to_rad(coast.bearing_deg)
	var last: Vector2 = Vector2(r.x, r.y) + Vector2(sin(back), cos(back)) * 350.0
	landmarks = landmarks.filter(func(m: Dictionary) -> bool: return Vector2(m.x, m.y).distance_to(last) > 300.0)
	_put(w, "battery", last, r.id)


## A battery on a beach where a request already sends people was not there when the staff chose it.
func clear_of(requests: Array) -> void:
	landmarks = landmarks.filter(func(m: Dictionary) -> bool:
		return m.kind != "battery" or m.request != "" or not requests.any(func(r: Dictionary) -> bool: return r.place != null and Vector2(r.x - m.x, r.y - m.y).length() < CLEAR_M))


func near_guns(at: Vector2) -> bool:
	return landmarks.any(func(m: Dictionary) -> bool: return m.kind == "battery" and Vector2(m.x, m.y).distance_to(at) < CLEAR_M)


## The first land met coming in from the sea, and a little way up it. A lighthouse may stand on a rock.
func _ground(w: SimWorld, coast: CoastShape, along: float, inland: float, rock: bool) -> Vector2:
	for i in 300:
		var at := coast.place(along, -6000.0 + i * 40.0)
		if w.terrain.depth_m(at.x, at.y) > 0.0:
			continue
		if rock and w.terrain.land_m(at.x, at.y) > 0.0:
			return at
		var up := coast.place(along, -6000.0 + i * 40.0 + inland)
		if w.terrain.land_m(up.x, up.y) > 2.0 and w.terrain.land_m(coast.place(along, -5700.0 + i * 40.0).x, coast.place(along, -5700.0 + i * 40.0).y) > 0.0:
			return up
	return Vector2.INF


func _alone(at: Vector2) -> bool:
	return landmarks.all(func(m: Dictionary) -> bool: return Vector2(m.x, m.y).distance_to(at) > 300.0)


## Low enough to be a likely place, and not behind an island for whoever looks from three miles out through a periscope.
func _open_to_the_sea(w: SimWorld, at: Vector2, kind: String) -> bool:
	var ground := w.terrain.land_m(at.x, at.y)
	if ground > 60.0 or ground < 6.0:
		return false
	var top: float = ground + float(TALL_M[kind])
	var open := 0
	for turn: float in [-35.0, 0.0, 35.0]:
		var way := deg_to_rad(w.terrain.coast().bearing_deg + 180.0 + turn)
		open += int(_clear(w, at + Vector2(sin(way), cos(way)) * 5500.0, 1.2, at, top))
	return open >= 2


static func _clear(w: SimWorld, from: Vector2, eye: float, to: Vector2, top: float) -> bool:
	var steps := int(from.distance_to(to) / 150.0)
	for i in range(1, steps - 1):
		var at := from.lerp(to, float(i) / steps)
		if w.terrain.land_m(at.x, at.y) > lerpf(eye, top, float(i) / steps):
			return false
	return true


func _put(w: SimWorld, kind: String, at: Vector2, request: String = "") -> void:
	landmarks.append({"key": "%s %d %d" % [kind, roundi(at.x), roundi(at.y)], "kind": kind, "x": at.x, "y": at.y, "heading": SimUnits.wrap360(w.terrain.coast().bearing_deg + 180.0),
		"top": w.terrain.land_m(at.x, at.y) + float(TALL_M[kind]), "told": false, "alert_s": -INF, "next_s": 0.0, "flash_s": -INF, "request": request})


# --- seeing -----------------------------------------------------------------

func can_see(w: SimWorld, m: Dictionary) -> bool:
	var eye: float = 5.5 if w.boat.surfaced() else w.sensors.eye_height
	if eye < 0.15:
		return false
	var gap := w.distance_to_point(m.x, m.y)
	var reach: float = w.sight_range(SEEN_M[m.kind][0], SEEN_M[m.kind][1]) * (1.0 if w.boat.surfaced() or w.sensors.high_power else 0.7)
	if w.clock.time_s() - m.flash_s < 20.0:
		reach = maxf(reach, minf(9000.0, w.environment.visibility_m))  # her own guns give her away
	if gap > minf(reach, 3570.0 * (sqrt(eye) + sqrt(m.top))):
		return false
	return _clear(w, Vector2(w.boat.x, w.boat.y), eye, Vector2(m.x, m.y), m.top)  # islands and headlands stand in the way


func on_crosswire(w: SimWorld) -> Dictionary:
	var best := {}
	var closest := ON_THE_WIRE_DEG
	for m: Dictionary in landmarks:
		var off := absf(SimUnits.wrap180(w.bearing_to_point(m.x, m.y) - w.sensors.scope_bearing))
		if off < closest and can_see(w, m):
			closest = off
			best = m
	return best


## A bearing from where we are now, ruled on the chart. {} when there is nothing ashore on the crosswire.
func take_bearing(w: SimWorld) -> Dictionary:
	if not w.boat.surfaced() and w.sensors.scope == "":
		return {}
	var m := on_crosswire(w)
	if m.is_empty():
		return {}
	var err := 0.7 if w.boat.surfaced() or w.sensors.high_power else 1.1
	var known := marks.filter(func(one: Dictionary) -> bool: return one.key == m.key)
	var mark: Dictionary = known[0] if not known.is_empty() else {"id": "S%d" % (marks.size() + 1), "key": m.key, "kind": m.kind, "lines": []}
	if known.is_empty():
		marks.append(mark)
	mark.lines = mark.lines.filter(func(l: Dictionary) -> bool: return w.distance_to_point(l.x_m, l.y_m) > SAME_SPOT_M)
	if mark.lines.size() >= LINES:
		mark.lines.pop_front()
	var line := {"x_m": w.boat.x, "y_m": w.boat.y, "bearing_deg": SimUnits.wrap360(w.bearing_to_point(m.x, m.y) + w.rng.randfn(0.0, err)), "err": err}
	mark.lines.append(line)
	m.told = true
	w.raise("shore_bearing", "info", "", {"mark": mark.id, "kind": mark.kind, "bearing_deg": line.bearing_deg, "lines": mark.lines.size()})
	return line


## Where the lines cross, each counting for more the nearer it was taken. {} when they do not cross. {at, error_m}
static func crossing(lines: Array) -> Dictionary:
	if lines.size() < 2:
		return {}
	var at := Vector2.ZERO
	var error := 0.0
	var spreads: Array = lines.map(func(_l: Dictionary) -> float: return 1.0)
	for turn in 4:
		var a := 0.0
		var b := 0.0
		var d := 0.0
		var e := Vector2.ZERO
		for i in lines.size():
			var l: Dictionary = lines[i]
			var way := deg_to_rad(l.bearing_deg)
			var across := Vector2(cos(way), -sin(way))
			var weight: float = 1.0 / (spreads[i] * spreads[i])
			a += across.x * across.x * weight
			b += across.x * across.y * weight
			d += across.y * across.y * weight
			e += across * across.dot(Vector2(l.x_m, l.y_m)) * weight
		var whole := a * d - b * b
		if whole < 1.0e-7 * (a + d) * (a + d):
			return {}  # as good as parallel
		at = Vector2(d * e.x - b * e.y, a * e.y - b * e.x) / whole
		error = sqrt((a + d) / whole)
		for i in lines.size():
			spreads[i] = maxf(100.0, at.distance_to(Vector2(lines[i].x_m, lines[i].y_m))) * deg_to_rad(lines[i].err)
	for l: Dictionary in lines:
		var way := deg_to_rad(l.bearing_deg)
		if (at - Vector2(l.x_m, l.y_m)).dot(Vector2(sin(way), cos(way))) < 0.0:
			return {}  # they part, and would only meet behind us
	return {"at": at, "error_m": error} if error < 15000.0 else {}


# --- time -------------------------------------------------------------------

func step_second(w: SimWorld) -> void:
	var look: bool = int(w.clock.time_s()) % 10 == 0 and w.boat.surfaced() and w.environment.daylight > 0.5
	for m: Dictionary in landmarks:
		if look and not m.told and w.rng.randf() < 0.1 and can_see(w, m):
			m.told = true
			var bearing := w.bearing_to_point(m.x, m.y)
			w.raise("sighting", "notice", SAID[m.kind] % (roundi(bearing) % 360), {"kind": "landmark", "landmark": m.kind, "bearing_deg": bearing, "range_m": w.distance_to_point(m.x, m.y)})
		if m.kind == "battery":
			_work_battery(w, m)


## Guns ashore need a while to wake up, and then have the range.
func _work_battery(w: SimWorld, m: Dictionary) -> void:
	var t := w.clock.time_s()
	if not w.boat.surfaced():
		m.next_s = maxf(m.next_s, t + 45.0)  # the guns have to be laid afresh if she comes up again
		return
	var gap := w.distance_to_point(m.x, m.y)
	if gap > REACH_M:
		return
	if m.request != "":
		m.alert_s = maxf(m.alert_s, w.requests.request(m.request).get("alert_s", -INF))
	if t - m.alert_s > 3600.0:
		var sight := w.sight_range(6500.0, 1100.0)
		if m.request != "" or gap > sight or w.rng.randf() > 0.004 * clampf(1.2 - gap / sight, 0.0, 1.0):
			return
		if not _clear(w, Vector2(w.boat.x, w.boat.y), 3.0, Vector2(m.x, m.y), m.top):
			return
		m.alert_s = t
		w.signals.append({"at_s": t + w.rng.randf_range(120.0, 600.0), "from": "", "x": w.boat.x, "y": w.boat.y, "error_m": 900.0})
		var from := w.bearing_to_point(m.x, m.y)
		w.raise("sighting", "warning", "A flare ashore, bearing %03d." % (roundi(from) % 360), {"kind": "flare", "bearing_deg": from, "range_m": gap})
	if t < maxf(m.next_s, m.alert_s + 150.0) or gap > minf(REACH_M * lerpf(0.45, 1.0, w.environment.daylight), w.environment.visibility_m):
		return
	if not _clear(w, Vector2(w.boat.x, w.boat.y), 3.0, Vector2(m.x, m.y), m.top):
		return  # nobody fires at what is behind an island or lost in the fog
	var ranging: bool = t - m.flash_s > 120.0  # the first shot is for the range, and a warning to whoever forgot the guns
	m.next_s = t + 14.0
	m.flash_s = t
	shelled_s = t
	var bearing := w.bearing_to_point(m.x, m.y)
	w.raise("gun_fired", "warning", "", {"bearing_deg": bearing, "range_m": gap, "by": "enemy"})
	if not ranging and w.rng.randf() < 0.13 * exp(-gap / 4500.0) * lerpf(0.5, 1.0, w.environment.daylight):
		w.raise("gun_hit", "alarm", "We are hit!", {"bearing_deg": bearing, "range_m": gap, "by": "enemy"})
		w.boat._strike(w, w.rng.randf_range(0.06, 0.14), w.rng.randf_range(-1.0, 1.0), 0.5)
	else:
		w.raise("shell_splash", "warning", "", {"bearing_deg": bearing, "range_m": w.rng.randf_range(20.0, 220.0), "by": "enemy"})


# --- views ------------------------------------------------------------------

func snapshot() -> Array:
	return marks.map(func(mark: Dictionary) -> Dictionary:
		var found := crossing(mark.lines)
		return {"id": mark.id, "kind": mark.kind, "lines": mark.lines.map(func(l: Dictionary) -> Dictionary: return {"x_m": l.x_m, "y_m": l.y_m, "bearing_deg": l.bearing_deg}),
			"place": null if found.is_empty() else {"x_m": found.at.x, "y_m": found.at.y}, "error_m": null if found.is_empty() else snappedf(found.error_m, 1.0)})


func scene() -> Array:
	return landmarks.map(func(m: Dictionary) -> Dictionary:
		return {"key": m.key, "kind": m.kind, "x": m.x, "y": m.y, "heading_deg": m.heading, "gun_flash_s": maxf(m.flash_s, -99.0)})


## The staff is glad to know where guns are. It is worth no more than a mention.
func achievements() -> Array:
	return marks.filter(func(mark: Dictionary) -> bool: return mark.kind == "battery" and crossing(mark.lines).get("error_m", INF) < 300.0).map(func(_m: Dictionary) -> Dictionary:
		return {"text": "Fixed the place of a battery ashore", "points": 1.0})
