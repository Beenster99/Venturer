class_name SimFlotsam
extends SimObject
## What else is in the water: rafts, wreckage, drifting mines and moored minefields. A minefield is a real row of
## mines on wires. The chart shows only what has been reported, and reports can be wrong.

const FIND := {"raft": [2600.0, 500.0], "wreckage": [1800.0, 300.0], "mine": [650.0, 60.0], "folboat": [2000.0, 420.0]}   ## seen from the bridge by day and by night
const NEAR_M := 700.0
const ALONGSIDE_M := 90.0
const HAUL_S := 150.0

var objects: Array = []       ## {id, kind, x, y, heading, people, who, seen_s, told_near}
var fields: Array = []        ## {rows: [[x, y, depth, live]]}
var reported: Array = []      ## {points: [[x, y]], text}
var picking := ""             ## the raft being brought alongside
var haul := 0.0
var rescued: Array = []       ## {who, people}
var next_id := 1


func setup(w: SimWorld, data: Dictionary, plan: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.seed_value, "flotsam"])
	if rng.randf() < plan.get("raft", 0.0):
		var who: String = ["airmen", "airmen", "sailors", "nobody"][rng.randi() % 4]
		_add("raft", rng, 9000.0, 0 if who == "nobody" else rng.randi_range(2, 6), who)
	if rng.randf() < plan.get("wreckage", 0.0):
		_add("wreckage", rng, 9000.0, 0, "")
	if rng.randf() < plan.get("drifting_mines", 0.0):
		for i in rng.randi_range(3, 7):
			_add("mine", rng, 9000.0, 0, "")
	var shore: Variant = data.get("seabed", {}).get("coast", {}).get("bearing_deg", data.get("seabed", {}).get("shoals_towards_deg"))
	if shore != null and rng.randf() < plan.get("minefield", 0.0):
		_lay(w, rng, float(shore))
	elif shore != null and rng.randf() < plan.get("false_field", 0.0):
		_mark(rng, _somewhere(rng, float(shore)), float(shore), 1200.0)


func _add(kind: String, rng: RandomNumberGenerator, out: float, people: int, who: String) -> void:
	var bearing := rng.randf_range(0.0, TAU)
	var far := lerpf(2500.0, out, sqrt(rng.randf()))
	objects.append({"id": "F%d" % next_id, "kind": kind, "x": sin(bearing) * far, "y": cos(bearing) * far, "heading": rng.randf_range(0.0, 360.0), "people": people, "who": who, "seen_s": -INF, "told_near": false})
	next_id += 1


## Between the open sea and the coastal route, off to one side, never where the patrol begins.
func _somewhere(rng: RandomNumberGenerator, shore: float) -> Vector2:
	var way := deg_to_rad(shore + rng.randf_range(-65.0, 65.0))
	return Vector2(sin(way), cos(way)) * rng.randf_range(6000.0, 10000.0)


func _lay(w: SimWorld, rng: RandomNumberGenerator, shore: float) -> void:
	var middle := _somewhere(rng, shore)
	var along := deg_to_rad(shore + 90.0 + rng.randf_range(-15.0, 15.0))
	var line := Vector2(sin(along), cos(along))
	var out := Vector2(line.y, -line.x)
	var rows: Array = []
	for row in rng.randi_range(2, 3):
		var depth: float = [4.0, 12.0, 25.0, 40.0][rng.randi() % 4]
		for i in 56:
			var spot := middle + out * (row - 1) * 260.0 + line * ((i - 28) * 88.0 + rng.randf_range(-18.0, 18.0))
			if w.terrain.depth_m(spot.x, spot.y) > depth + 12.0:
				rows.append([spot.x, spot.y, depth + rng.randf_range(-1.5, 1.5), true])
	if rows.is_empty():
		return
	fields.append({"rows": rows})
	if rng.randf() < 0.75:
		_mark(rng, middle, shore, 700.0)


func _mark(rng: RandomNumberGenerator, middle: Vector2, shore: float, wrong_m: float) -> void:
	var along := deg_to_rad(shore + 90.0)
	var line := Vector2(sin(along), cos(along)) * rng.randf_range(2400.0, 3600.0)
	var out := Vector2(line.y, -line.x).normalized() * rng.randf_range(700.0, 1300.0)
	var at := middle + Vector2(rng.randfn(0.0, wrong_m), rng.randfn(0.0, wrong_m))
	var points: Array = []
	for corner: Vector2 in [line + out, line - out, -line - out, -line + out]:
		points.append([at.x + corner.x, at.y + corner.y])
	reported.append({"points": points, "text": ["Mines reported here. Position doubtful.", "Minelayer seen at work here some weeks ago.", "Mined area, from a captured chart."][rng.randi() % 3]})


## Our own folding canoe, on its way to a beach and back.
func float_canoe(w: SimWorld, people: int) -> void:
	objects.append({"id": "F%d" % next_id, "kind": "folboat", "x": w.boat.x, "y": w.boat.y, "heading": w.boat.heading, "people": people, "who": "folboat", "seen_s": w.clock.time_s(), "told_near": true, "speed": 0.0})
	next_id += 1


## A dinghy somebody has asked us to look for. Returns its id.
func float_raft(at: Vector2, people: int, who: String, heading: float) -> String:
	objects.append({"id": "F%d" % next_id, "kind": "raft", "x": at.x, "y": at.y, "heading": heading, "people": people, "who": who, "seen_s": -INF, "told_near": false})
	next_id += 1
	return objects[-1].id


func canoe() -> Dictionary:
	for o: Dictionary in objects:
		if o.kind == "folboat":
			return o
	return {}


func object(id: String) -> Dictionary:
	for o: Dictionary in objects:
		if o.id == id:
			return o
	return {}


func step_second(w: SimWorld) -> void:
	var drift := deg_to_rad(w.environment.wind_deg + 180.0)
	var pace: float = w.environment.wind_kn * 0.012 * SimUnits.KN_TO_MPS
	for o: Dictionary in objects:
		if o.kind != "folboat":  # they paddle
			o.x += sin(drift) * pace
			o.y += cos(drift) * pace
		_look(w, o)
	_touch_mines(w)
	if picking != "":
		_haul_in(w)


func _look(w: SimWorld, o: Dictionary) -> void:
	var on_top := w.boat.surfaced()
	if not on_top and w.sensors.eye_height < 0.15:
		return
	var gap := w.distance_to_point(o.x, o.y)
	var reach: float = w.sight_range(FIND[o.kind][0], FIND[o.kind][1]) * (1.0 if on_top else 0.55) * (1.0 - w.environment.sea_state * 0.09)
	if gap > reach:
		return
	var bearing := w.bearing_to_point(o.x, o.y)
	if on_top and w.sensors.watched_way(w, bearing):
		reach *= 1.2
	elif not on_top and absf(SimUnits.wrap180(bearing - w.sensors.scope_bearing)) > w.sensors.half_field():
		return
	if w.rng.randf() > 0.12:
		return
	var first: bool = o.seen_s < 0.0
	o.seen_s = w.clock.time_s()
	if first:
		var said: String = {"raft": "Something small in the water, bearing %03d.", "wreckage": "Wreckage and oil, bearing %03d.", "mine": "Mine! Floating, bearing %03d.", "folboat": "Folboat in sight, bearing %03d."}[o.kind]
		w.raise("sighting", "alarm" if o.kind == "mine" else "notice", said % (roundi(bearing) % 360), {"kind": o.kind, "object": o.id, "bearing_deg": bearing, "range_m": gap})
	elif o.kind == "raft" and not o.told_near and gap < minf(NEAR_M, reach):
		o.told_near = true
		w.raise("sighting", "notice", _words(o, gap), {"kind": "raft", "object": o.id, "bearing_deg": bearing, "range_m": gap})


func _words(o: Dictionary, _gap: float) -> String:
	match o.kind:
		"mine": return "A mine, awash."
		"folboat": return "Our folboat."
		"wreckage": return "Planks, a hatch cover and oil. Whatever it was went down some days ago."
	if not o.told_near:
		return "Something small in the water. Too far to make out."
	return "A raft with nobody on it." if o.people == 0 else "A raft with %d men on it. One of them is waving." % o.people


# --- picking up -------------------------------------------------------------

func pick_up(w: SimWorld, id: String) -> String:
	var o := object(id)
	if o.is_empty() or not o.kind in ["raft", "folboat"] or o.seen_s < 0.0:
		return "There is nothing there to pick up."
	if not w.boat.surfaced():
		return "Surface first."
	if w.distance_to_point(o.x, o.y) > ALONGSIDE_M + w.boat.spec().length_m * 0.5:
		return "It is too far off. Bring her closer."
	if absf(w.boat.speed) > 2.5:
		return "She is going too fast to take anyone aboard."
	picking = id
	haul = 0.0
	w.raise("order_ack", "notice", "Casing party on deck. Stand by with a line.", {"command": "pick_up"})
	return ""


## It takes some minutes, on the surface with the way off her, and can be broken off at any time.
func _haul_in(w: SimWorld) -> void:
	var o := object(picking)
	if o.is_empty() or not w.boat.surfaced() or absf(w.boat.speed) > 3.0 or w.distance_to_point(o.x, o.y) > ALONGSIDE_M * 2.0 + w.boat.spec().length_m * 0.5:
		picking = ""
		return
	haul += 1.0
	if haul < HAUL_S:
		return
	picking = ""
	objects.erase(o)
	if o.kind == "folboat":
		w.requests.canoe_aboard(w)
		return
	SimErrands.raft_aboard(w, w.requests, o)
	if o.people == 0:
		w.raise("picked_up", "notice", "Nobody. Only a water breaker and a torn blanket.", {"object": o.id, "people": 0, "who": o.who})
		return
	rescued.append({"who": o.who, "people": o.people})
	w.raise("picked_up", "notice", "%d men aboard. %s" % [o.people, "Airmen, ours, and very cold." if o.who == "airmen" else "Enemy sailors. Put a guard on them."], {"object": o.id, "people": o.people, "who": o.who})
	if o.who == "sailors":
		w.wireless.prisoner_talks(w)


# --- mines ------------------------------------------------------------------

func _touch_mines(w: SimWorld) -> void:
	var b := w.boat
	var half: float = b.spec().length_m * 0.5
	var side: float = b.spec().beam_m * 0.5
	var rad := deg_to_rad(b.heading)
	var axis := Vector2(sin(rad), cos(rad))
	for field: Dictionary in fields:
		for m: Array in field.rows:
			if not m[3] or absf(m[0] - b.x) > 60.0 or absf(m[1] - b.y) > 60.0:
				continue
			var off := Vector2(m[0] - b.x, m[1] - b.y)
			if absf(off.dot(axis)) > half or absf(off.dot(Vector2(axis.y, -axis.x))) > side + 1.5:
				continue
			m[3] = false
			if m[2] > b.depth + 0.5:
				continue  # she passed over it
			if m[2] > b.depth - 9.0:
				_strike(w, off.dot(axis) / half)
			else:
				w.raise("wire_scrape", "alarm", "Something is scraping along the side. It sounds like a wire.", {})
	if b.depth < 7.0:
		for o: Dictionary in objects:
			var off := Vector2(o.x - b.x, o.y - b.y)
			if o.kind == "mine" and absf(off.dot(axis)) < half and absf(off.dot(Vector2(axis.y, -axis.x))) < side + 1.0:
				objects.erase(o)
				_strike(w, off.dot(axis) / half)
				return


func _strike(w: SimWorld, where: float) -> void:
	if w.rng.randf() < 0.2:
		w.raise("wire_scrape", "alarm", "Something heavy knocked against the hull and slid away.", {})
		return
	w.ordnance.reverb_until = maxf(w.ordnance.reverb_until, w.clock.time_s() + SimOrdnance.REVERBERATION_S)
	w.raise("charge_explosion", "alarm", "Mine!", {"bearing_deg": w.boat.heading, "distance_m": 1.0, "above_m": 0.0, "shock": 1.0})
	w.boat._strike(w, w.rng.randf_range(0.3, 0.75), where, 1.0)
	if not w.boat.alive:
		w.boat.lost_reason = "She struck a mine."


# --- views ------------------------------------------------------------------

func seen_view(w: SimWorld) -> Array:
	var list: Array = []
	for o: Dictionary in objects:
		var gap := w.distance_to_point(o.x, o.y)
		if o.seen_s >= 0.0 and w.clock.time_s() - o.seen_s < 1800.0:
			list.append({"id": o.id, "kind": o.kind, "bearing_deg": w.bearing_to_point(o.x, o.y), "range_m": snappedf(gap, 50.0), "text": _words(o, gap),
				"alongside": gap < ALONGSIDE_M + w.boat.spec().length_m * 0.5, "picking_up": clampf(haul / HAUL_S, 0.0, 1.0) if picking == o.id else 0.0})
	return list


func scene(w: SimWorld) -> Array:
	return objects.map(func(o: Dictionary) -> Dictionary: return {"id": o.id, "kind": o.kind, "x_m": o.x, "y_m": o.y, "heading_deg": o.heading, "people": o.people, "speed_kn": o.get("speed", 0.0) / SimUnits.KN_TO_MPS, "seen": w.clock.time_s() - o.seen_s < 10.0})


## Moored mines near enough to matter to somebody drawing the sea.
func scene_mines(w: SimWorld) -> Array:
	var list: Array = []
	for field: Dictionary in fields:
		for m: Array in field.rows:
			if absf(m[0] - w.boat.x) < 500.0 and absf(m[1] - w.boat.y) < 500.0:
				list.append({"x_m": m[0], "y_m": m[1], "depth_m": m[2]})
	return list
