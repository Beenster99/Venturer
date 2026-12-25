class_name SimRequests
extends SimObject
## What the staff would like done, if the crew cares to: people landed on a beach or fetched off it, a look into an
## anchorage, a U-boat met on her passage. A request is a signal somebody sent and nothing more. It is never accepted or
## refused, ignoring it costs nothing, and it can be done half, differently, or not at all.
##
## Nobody aboard knows who waits on the beach. Friends show the letter agreed, and an enemy who has caught them may not.

const PREPARE_S := 240.0          ## getting the folding canoe up through the hatch and into the water
const MOST_SEA := 3.5
const MOST_KN := 1.5
const PADDLE_MPS := 1.5
const ASHORE_S := 600.0
const WAIT_S := 5400.0            ## how long the paddlers lie off for a boat that has gone
const LAUNCH_WITHIN_M := 5000.0
const LIGHT_M := 5500.0           ## a shaded torch on a dark night
const LETTERS := ["A", "K", "R", "U", "V", "N", "D"]
const KINDS := ["look", "landing", "rescue", "uboat", "fetch", "ship", "shell", "beacon", "survey", "raid", "report", "line", "harbour"]  ## in data/sea/requests.json
const SURVEY_S := 1800.0
const RAID_S := 4500.0
const FUSE_S := 420.0
const SINGLE := 0.5               ## how often a patrol outside a campaign has one

var list: Array = []              ## see _new
var preparing := ""               ## the request the canoe is being got ready for
var ready_s := 0.0
var canoe := {}                   ## {request, state, people, home_x, home_y, until_s}; it lies in flotsam.objects while afloat
var party := {}                   ## {request, people} aboard, waiting to be landed
var anchorage: Variant = null     ## {x_m, y_m}
var left_behind := 0


## One or no request for a patrol that has no staff ashore. The same patrol always has the same one.
static func for_patrol(data: Dictionary, seed_value: int, date: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, date, "requests"])
	if rng.randf() > SINGLE:
		return []
	var kinds: Array = KINDS.filter(func(k: String) -> bool: return possible(k, data, date))
	if kinds.is_empty():
		return []
	var kind: String = kinds[rng.randi() % kinds.size()]
	var needed := int(SimErrands.table()[kind].level)
	return [{"id": "Q1", "kind": kind, "tell_h": rng.randf_range(0.0, 2.5) if kind in ["look", "rescue", "shell"] else 0.0, "level": rng.randi_range(needed, 5), "people": rng.randi_range(1, 3)}]


## Whether that could be asked for there. Beaches and anchorages need a coast.
static func possible(kind: String, data: Dictionary, date: String) -> bool:
	var needs: Dictionary = SimErrands.table()[kind]
	if kind == "line":
		return not data.get("lanes", {}).is_empty() and not SimPatrolLine.quarry(data.area.theatre, date.left(7)).is_empty()
	if kind in ["uboat", "ship", "report"]:
		return not data.get("lanes", {}).is_empty() and not SimErrands.serving({"uboat": "submarine", "ship": "merchant", "report": "warship"}[kind], data.area.theatre, date.left(7)).is_empty()
	return not needs.get("coast", false) or data.get("seabed", {}).has("coast") and (not needs.get("night", false) or dark_hours(data.get("environment", {}).get("latitude", data.area.lat), date) > 4.0)


## Hours when nobody can see a boat close inshore. In a northern summer there are none, and nobody is sent.
static func dark_hours(latitude: float, date: String) -> float:
	var year_day := (int(date.get_slice("-", 1)) - 1) * 30.4 + float(date.get_slice("-", 2))
	var tilt := deg_to_rad(-23.44 * cos(TAU * (year_day + 10.0) / 365.0))
	var lat := deg_to_rad(latitude)
	var hour := (sin(deg_to_rad(-7.5)) - sin(lat) * sin(tilt)) / (cos(lat) * cos(tilt))
	return 24.0 - 2.0 * rad_to_deg(acos(clampf(hour, -1.0, 1.0))) / 15.0


## The U-boats expected, as sailings for SimWorld. A false report has none.
static func sailings(requests: Array, data: Dictionary) -> Array:
	var found: Array = []
	for r: Dictionary in requests:
		if r.kind == "uboat" and r.get("real", false):
			var lane: Dictionary = data.lanes[lane_of(r, data)].duplicate(true)
			lane.merge({"id": "expected %s" % r.id, "ship": "type_viic", "range_m": SimTraffic.BEYOND_THE_HORIZON, "speed_kn": [10, 12], "homeward": true, "zigzag": false})
			found.append({"first_h": maxf(0.05, r.due_h - 1.2), "every_h": 1.0e6, "ships": [lane]})
		elif r.kind in ["ship", "report", "line"] and r.get("real", false):
			found.append(SimErrands.sailing(r, data.lanes[lane_of(r, data)]))
		if r.get("double_h", 0.0) > 0.0:
			var alike: Dictionary = data.lanes[lane_of(r, data)].duplicate(true)
			alike.merge({"id": "alike %s" % r.id, "ship": r.ship, "range_m": SimTraffic.BEYOND_THE_HORIZON})
			found.append({"first_h": r.double_h, "every_h": 1.0e6, "ships": [alike]})
	return found


static func lane_of(r: Dictionary, data: Dictionary) -> String:
	var names: Array = data.lanes.keys()
	return r.lane if r.get("lane", "") in names else names[hash(r.id) % names.size()]


func setup(w: SimWorld, data: Dictionary, asked: Array) -> void:
	for r: Dictionary in asked:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([w.seed_value, r.id, r.kind])
		var made := _new(w, data, r, rng)
		if not made.is_empty():
			if r.get("why", "") != "":
				made.text = r.why + " " + made.text
			list.append(made)


func _new(w: SimWorld, data: Dictionary, asked: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var r := {"id": asked.id, "kind": asked.kind, "text": "", "tell_s": float(asked.get("tell_h", 0.0)) * 3600.0, "received_s": -1.0, "place": null, "letter": null, "facts": [], "result": null, "points": 0.0,
		"x": 0.0, "y": 0.0, "meets": "", "level": int(asked.get("level", 1)), "window": null, "guard": 0.0, "alert_s": -INF, "shown_s": -INF, "looked_s": 0.0, "told": []}
	if asked.kind == "uboat":
		var steer := SimUnits.wrap360(w._pick(data.lanes[lane_of(asked, data)].bearing_deg) + 180.0)
		var due: float = asked.due_h * 3600.0
		var hour := fposmod(w.clock.time_of_day_h() + due / 3600.0, 24.0)
		var day := "today" if w.clock.time_of_day_h() + due / 3600.0 < 24.0 else "tomorrow"
		r.text = "A U-boat is expected to pass through your area about %02d00 %s, steering about %03d. We would be glad if she did not arrive." % [roundi(hour) % 24, day, roundi(steer / 10.0) * 10 % 360]
		return r
	if asked.kind in ["ship", "report", "rescue", "line"]:
		return r if SimErrands.begin(w, r, asked, data, {}, rng) else {}
	var beach := _same_beach(w, asked)
	if beach.is_empty():
		beach = _beach(w, rng)
	if beach.is_empty():
		return {}
	r.x = beach.x
	r.y = beach.y
	var error := 300.0
	r.place = {"x_m": beach.x + rng.randfn(0.0, error * 0.5), "y_m": beach.y + rng.randfn(0.0, error * 0.5), "error_m": error}
	r.guard = maxf(rng.randf(), maxf(asked.get("watch", 0.0), asked.get("stir", 0.0)))
	if asked.kind not in ["look", "harbour"]:
		SimErrands.guard_coast(w, r, beach, rng, maxf(asked.get("watch", 0.0), asked.get("stir", 0.0)))
	if asked.kind in ["shell", "beacon", "survey", "raid", "harbour"]:
		if asked.kind in ["survey", "raid"] and rng.randf() < 0.06 * r.level:
			r.meets = "enemy"
		return r if SimErrands.begin(w, r, asked, data, beach, rng) else {}
	if asked.kind == "look":
		r.text = "We have no photograph of the anchorage marked on your chart. What lies there?"
		anchorage = {"x_m": beach.x, "y_m": beach.y}
		_moor(w, data, beach, rng, asked.get("ship", ""))
		return r
	r.letter = LETTERS[rng.randi() % LETTERS.size()]
	var luck := rng.randf()
	# With every level there is a little less to be sure of.
	var odds: Array = asked.get("odds", [0.84 - 0.05 * r.level, 0.13 + 0.01 * r.level])
	r.meets = "friends" if luck < odds[0] else ("nobody" if luck < odds[0] + odds[1] else "enemy")
	if not asked.get("in_time", true):
		r.meets = "nobody"  # their friends come on the nights agreed, and on no others
	# An enemy who has made them talk shows the right letter. Mostly he has only guessed.
	r.shows = r.letter if r.meets == "friends" or rng.randf() < 0.3 else LETTERS[(LETTERS.find(r.letter) + rng.randi_range(1, LETTERS.size() - 1)) % LETTERS.size()]
	if asked.kind == "landing":
		var people := int(asked.get("people", 2))
		party = {"request": r.id, "people": people}
		r.text = "%s to be put ashore by night on the beach marked on your chart. Friends there will show the letter %s." % ["One agent is" if people == 1 else ("Two agents are" if people == 2 else "Three agents are"), r.letter]
	else:
		r.people = int(asked.people) if asked.has("spot") else rng.randi_range(1, 3)
		r.text = "Some of our people hope to be on the beach marked on your chart after dark. They will show the letter %s. The folboat can bring off three." % r.letter
	return r


## The beach of an earlier patrol, if this is the same coast.
func _same_beach(w: SimWorld, asked: Dictionary) -> Dictionary:
	var coast: CoastShape = w.terrain.coast()
	if coast == null or not asked.has("spot"):
		return {}
	var seaward := deg_to_rad(coast.bearing_deg + 180.0)
	var out := Vector2(sin(seaward), cos(seaward))
	var at := Vector2(asked.spot[0], asked.spot[1])
	return {"x": at.x, "y": at.y, "out": out} if _water_enough(w, at, out) and w.terrain.depth_m(at.x - out.x * 45.0, at.y - out.y * 45.0) <= 0.5 else {}


func _water_enough(w: SimWorld, at: Vector2, out: Vector2) -> bool:
	return [1100.0, 1500.0, 2200.0, 3500.0, 5000.0].all(func(off: float) -> bool: return w.terrain.depth_m(at.x + out.x * off, at.y + out.y * off) > 22.0)


## A stretch of real shore with water enough for a boat a mile off. {x, y, out: which way the sea lies}
func _beach(w: SimWorld, rng: RandomNumberGenerator) -> Dictionary:
	var coast: CoastShape = w.terrain.coast()
	if coast == null:
		return {}
	var seaward := deg_to_rad(coast.bearing_deg + 180.0)
	var out := Vector2(sin(seaward), cos(seaward))
	for attempt in 60:
		var along := rng.randf_range(-11000.0, 11000.0)
		for i in 400:
			var at := coast.place(along, -6000.0 + i * 25.0)
			if w.terrain.depth_m(at.x, at.y) > 0.5:
				continue
			var inland := at - out * 200.0
			if w.terrain.land_m(inland.x, inland.y) <= 0.0:
				break  # a skerry, not the shore
			if _water_enough(w, at, out) and (attempt > 45 or not w.shore.near_guns(at)):
				return {"x": at.x + out.x * 20.0, "y": at.y + out.y * 20.0, "out": out}
			break
	return {}


## What lies at anchor. Real ships, for whoever looks, or for a torpedo.
func _moor(w: SimWorld, data: Dictionary, beach: Dictionary, rng: RandomNumberGenerator, surely: String = "") -> void:
	var kinds := {"merchant": [], "escort": [], "warship": []}
	for id: String in SimData.ids("ships"):
		var spec := SimData.ship(id)
		if kinds.has(spec.type) and not spec.has("protected") and not spec.has("disguise") and SimSensors.serves(spec, w.theatre, w.month()):
			kinds[spec.type].append(id)
	var wanted: Array = []
	if rng.randf() > 0.15:
		for i in rng.randi_range(1, 3):
			wanted.append(kinds.merchant[rng.randi() % kinds.merchant.size()])
		if rng.randf() < 0.4 and not kinds.escort.is_empty():
			wanted.append(kinds.escort[rng.randi() % kinds.escort.size()])
	if surely != "" and rng.randf() < 0.8:
		wanted = [surely] + wanted.slice(1)
	moor(w, wanted, beach, rng, 1)
	var side := Vector2(beach.out.y, -beach.out.x)
	if not kinds.escort.is_empty() and rng.randf() < 0.55:
		var off: Vector2 = Vector2(beach.x, beach.y) + beach.out * 4200.0
		var guard: Array = kinds.escort.filter(func(id: String) -> bool: return SimData.ship(id).max_speed_kn < 20.0)
		if not guard.is_empty():
			w._add_ship({"id": "anchorage guard", "ship": guard[rng.randi() % guard.size()], "bearing_deg": SimUnits.bearing(off.x, off.y), "range_m": off.length(), "course_deg": SimUnits.bearing(side.x, side.y), "beat_m": 6000.0, "speed_kn": 7.0, "zigzag": false})
			SimErrands.start_clear(w)


## Anchors them side by side off the beach, the first where the water is deepest.
func moor(w: SimWorld, wanted: Array, beach: Dictionary, rng: RandomNumberGenerator, first: int, harm: float = 0.0) -> void:
	var side := Vector2(beach.out.y, -beach.out.x)
	for i in wanted.size():
		var spot: Vector2 = Vector2(beach.x, beach.y)
		for attempt in 20:
			spot = Vector2(beach.x, beach.y) + beach.out * rng.randf_range(650.0, 1500.0) + side * ((i - wanted.size() * 0.5) * 520.0 + rng.randf_range(-90.0, 90.0))
			if w.terrain.depth_m(spot.x, spot.y) > 13.0:
				break
		if w.terrain.depth_m(spot.x, spot.y) <= 13.0:
			continue
		w._add_ship({"id": "at anchor %d" % (i + first), "ship": wanted[i], "bearing_deg": SimUnits.bearing(spot.x, spot.y), "range_m": spot.length(), "course_deg": rng.randf_range(0.0, 360.0), "speed_kn": 0.0, "zigzag": false, "anchored": true, "hurt": harm if i == 0 else 0.0})


func request(id: String) -> Dictionary:
	for r: Dictionary in list:
		if r.id == id:
			return r
	return {}


# --- at sea -----------------------------------------------------------------

func step_second(w: SimWorld) -> void:
	for r: Dictionary in list:
		if r.received_s < 0.0:
			_receive(w, r)
			continue
		match r.kind:
			"landing", "fetch":
				_shore_light(w, r)
				shore_watch(w, r)
			"look":
				shore_watch(w, r)
				look_in(w, r)
			"uboat":
				if r.result == null and w.stats.sunk.any(func(id: String) -> bool: return w.ship(id).spec().type == "submarine"):
					settle(w, r, "A U-boat was sunk here.", 12.0)
			_:
				SimErrands.step_second(w, self, r)
	if preparing != "":
		_prepare(w)
	if not canoe.is_empty():
		_paddle(w)


func _receive(w: SimWorld, r: Dictionary) -> void:
	var t := w.clock.time_s()
	if t < r.tell_s or w.boat.depth > w.boat.spec().periscope_depth_m + 3.0:
		return
	r.received_s = t
	w.raise("request_received", "notice", ("Signal from base. " if r.tell_s > 0.0 else "") + r.text, {"request": r.id})


func note(w: SimWorld, r: Dictionary, text: String) -> void:
	r.facts.append(text)
	w.raise("request_news", "info", text, {"request": r.id})


func settle(w: SimWorld, r: Dictionary, text: String, points: float) -> void:
	r.result = text
	r.points = points * (1.0 + 0.08 * (r.get("level", 1) - 1))  # harder ones count for more
	w.raise("request_news", "notice", text, {"request": r.id})


func clock_words(w: SimWorld) -> String:
	var hour := w.clock.time_of_day_h()
	return "%02d%02d" % [int(hour), int(fposmod(hour, 1.0) * 60.0)]


## Whether somebody aboard can look that way: a man on the bridge, or an eye at a raised periscope turned to it.
func eyes_on(w: SimWorld, x: float, y: float) -> bool:
	if w.boat.surfaced():
		return true
	return w.sensors.eye_height > 0.15 and w.sensors.scope != "" and absf(SimUnits.wrap180(w.bearing_to_point(x, y) - w.sensors.scope_bearing)) < w.sensors.half_field()


## They flash for a few minutes in every quarter of an hour, all night.
func _lit(w: SimWorld, r: Dictionary) -> bool:
	if r.kind not in ["landing", "fetch"] or r.meets == "nobody" or r.result != null or w.environment.daylight > 0.05 or not canoe.is_empty() and canoe.state == "ashore":
		return false
	return fposmod(w.clock.time_s() + hash(r.id) % 900, 900.0) < 300.0


func _shore_light(w: SimWorld, r: Dictionary) -> void:
	if not _lit(w, r) or w.clock.time_s() - r.shown_s < 1500.0 or w.distance_to_point(r.x, r.y) > minf(LIGHT_M, w.environment.visibility_m) or not eyes_on(w, r.x, r.y) or w.rng.randf() > 0.08:
		return
	r.shown_s = w.clock.time_s()
	var bearing := w.bearing_to_point(r.x, r.y)
	w.raise("shore_light", "notice", "A light ashore, bearing %03d. It is flashing the letter %s." % [roundi(bearing) % 360, r.shows], {"request": r.id, "bearing_deg": bearing, "letter": r.shows})
	r.facts.append("At %s a light ashore was flashing the letter %s." % [clock_words(w), r.shows])


## Some beaches are watched well and some hardly at all. A sentry who sees a submarine tells everybody.
func shore_watch(w: SimWorld, r: Dictionary) -> void:
	if not w.boat.surfaced() or w.clock.time_s() - r.alert_s < 3600.0:
		return
	var gap := w.distance_to_point(r.x, r.y)
	var reach := w.sight_range(6500.0, 1100.0)
	if w.sensors.lamp and not SimErrands.shaded(w):
		reach = maxf(reach, 5000.0)
	if gap > reach or w.rng.randf() > 0.006 * r.guard * clampf(1.2 - gap / reach, 0.0, 1.0):
		return
	r.alert_s = w.clock.time_s()
	w.signals.append({"at_s": w.clock.time_s() + w.rng.randf_range(120.0, 600.0), "from": "", "x": w.boat.x, "y": w.boat.y, "error_m": 900.0})
	w.raise("sighting", "warning", "A flare ashore, bearing %03d." % (roundi(w.bearing_to_point(r.x, r.y)) % 360), {"kind": "flare", "bearing_deg": w.bearing_to_point(r.x, r.y), "range_m": gap})


## What can be made out at an anchorage goes into the report as it is made out.
func look_in(w: SimWorld, r: Dictionary) -> void:
	var gap := w.distance_to_point(r.x, r.y)
	if gap > w.sight_range(9000.0, 1300.0) or not eyes_on(w, r.x, r.y):
		return
	r.looked_s += clampf(1.6 - gap / 6000.0, 0.2, 1.0)
	var here := w.ships.filter(func(s: SimShip) -> bool: return s.id.begins_with("at anchor"))
	for s: SimShip in here:
		var c := w.sensors.contact_for(s.id)
		if not c.is_empty() and c.identity >= 0.62 and c.last_sight_s > 0.0 and not s.id in r.told:
			r.told.append(s.id)
			note(w, r, "At anchor: %s." % w.sensors.describe(w, c))
	var points: float = 10.0 + 15.0 * (float(r.told.size()) / here.size() if not here.is_empty() else 1.0)
	if r.result == null and r.looked_s > 90.0:
		settle(w, r, _counted(r), points)
	elif r.result != null and points * (1.0 + 0.08 * (r.get("level", 1) - 1)) > r.points + 0.1:
		settle(w, r, _counted(r), points)


func _counted(r: Dictionary) -> String:
	return "We looked into the anchorage and could make out %s." % ("nothing at anchor" if r.told.is_empty() else ("one ship" if r.told.size() == 1 else "%d ships" % r.told.size()))


# --- the folboat ------------------------------------------------------------

func launch(w: SimWorld, id: String) -> String:
	var r := request(id)
	if r.is_empty() or r.received_s < 0.0 or not SimErrands.table()[r.kind].get("folboat", false):
		return "Nobody has asked us for that."
	if not canoe.is_empty():
		return "The folboat is away already." if canoe.state != "lost" else "We have no folboat left."
	var takes: bool = SimErrands.table()[r.kind].get("passengers", false)
	if r.result != null and r.kind != "survey" or r.get("sounded", false) or takes and party.get("request", "") != id:
		return "There is nobody to put ashore." if takes else "That is done."
	if not w.boat.surfaced():
		return "Surface first."
	if absf(w.boat.speed) > MOST_KN:
		return "Take the way off her first."
	if inshore_sea(w) > MOST_SEA:
		return "There is too much sea. She would fill before they were clear of us."
	if w.distance_to_point(r.x, r.y) > LAUNCH_WITHIN_M:
		return "It is too far to paddle. Bring her closer in."
	preparing = id
	ready_s = 0.0
	w.raise("order_ack", "notice", "Casing party on deck. Folboat up.", {"command": "folboat_launch"})
	return ""


## The sea close under the land. With the wind off the shore it is much quieter there.
static func inshore_sea(w: SimWorld) -> float:
	if not w.terrain.has_coast():
		return w.environment.sea_state
	return maxf(0.0, w.environment.sea_state - 0.5 - 1.0 * maxf(0.0, cos(deg_to_rad(w.environment.wind_deg - w.terrain.coast().bearing_deg))))


func _prepare(w: SimWorld) -> void:
	if w.boat.depth > w.boat.spec().awash_depth_m + 3.0 or absf(w.boat.speed) > 4.0:
		preparing = ""
		w.raise("order_ack", "notice", "Folboat struck down below again.", {"command": "folboat_launch"})
		return
	if not w.boat.surfaced() or absf(w.boat.speed) > MOST_KN + 1.0:
		return  # wet to the waist, they wait for her to steady
	ready_s += 1.0
	if ready_s < PREPARE_S:
		return
	var people: int = party.people if party.get("request", "") == preparing else 0
	canoe = {"request": preparing, "state": "away", "people": people, "home_x": w.boat.x, "home_y": w.boat.y, "until_s": INF}
	preparing = ""
	if people > 0:
		party = {}
	w.flotsam.float_canoe(w, people + 1)
	w.raise("folboat", "notice", "Folboat away.", {"request": canoe.request, "state": "away"})


func _paddle(w: SimWorld) -> void:
	var r := request(canoe.request)
	var o := w.flotsam.canoe()
	var t := w.clock.time_s()
	match canoe.state:
		"away":
			if _paddle_to(w, o, r.x, r.y):
				canoe.state = "ashore"
				canoe.until_s = t + float({"survey": SURVEY_S, "raid": RAID_S}.get(r.kind, ASHORE_S))
				o.seen_s = -INF
				if r.meets == "enemy" or t - r.alert_s < 3600.0 and w.rng.randf() < 0.4:
					_caught(w, r, o)
		"ashore":
			if t >= canoe.until_s:
				_on_the_beach(w, r, o)
		"returning":
			var gap := w.distance_to_point(o.x, o.y)
			var sees: float = 3000.0 if w.sensors.lamp else w.sight_range(2500.0, 700.0)
			var close: float = w.boat.spec().length_m * 0.5 + 20.0
			if w.boat.surfaced() and gap < sees:
				if gap > close:
					_paddle_to(w, o, w.boat.x, w.boat.y)
				else:
					o.speed = 0.0
			elif _paddle_to(w, o, canoe.home_x, canoe.home_y) and canoe.until_s == INF:
				canoe.until_s = t + WAIT_S
			if t > canoe.until_s and w.flotsam.picking != o.id:
				canoe.state = "lost"  # they give her up and make for the shore
				left_behind = 1 + int(canoe.people)
				w.flotsam.objects.erase(o)


func _paddle_to(w: SimWorld, o: Dictionary, x: float, y: float) -> bool:
	var gap := Vector2(x - o.x, y - o.y)
	var pace: float = PADDLE_MPS * (1.0 - 0.11 * minf(inshore_sea(w), 5.0))
	if gap.length() <= pace:
		o.speed = 0.0
		return true
	o.speed = pace
	o.heading = SimUnits.bearing(gap.x, gap.y)
	o.x += gap.normalized().x * pace
	o.y += gap.normalized().y * pace
	return false


func _on_the_beach(w: SimWorld, r: Dictionary, o: Dictionary) -> void:
	canoe.state = "returning"
	canoe.until_s = INF
	o.seen_s = -INF
	if r.kind == "landing":
		# With nobody to meet them they look about, and decide for themselves.
		if r.meets == "friends" or w.rng.randf() < 0.6:
			canoe.landed = canoe.people
			canoe.people = 0
	elif r.kind == "survey":
		canoe.sounded = true
	elif r.kind == "raid":
		if w.clock.time_s() - r.alert_s > 3600.0 and w.rng.randf() < 0.9:
			canoe.laid = true
			r.blast_s = w.clock.time_s() + FUSE_S
	elif r.meets == "friends":
		canoe.people = r.people
	o.people = 1 + int(canoe.people)


func _caught(w: SimWorld, r: Dictionary, o: Dictionary) -> void:
	canoe.state = "lost"
	left_behind = int(o.people)
	w.flotsam.objects.erase(o)
	r.alert_s = w.clock.time_s()
	w.signals.append({"at_s": w.clock.time_s() + w.rng.randf_range(60.0, 300.0), "from": "", "x": canoe.home_x, "y": canoe.home_y, "error_m": 1800.0})
	if w.boat.surfaced() and w.distance_to_point(r.x, r.y) < 7000.0:
		w.raise("folboat", "alarm", "Shots ashore! Bearing %03d." % (roundi(w.bearing_to_point(r.x, r.y)) % 360), {"request": r.id, "state": "lost", "bearing_deg": w.bearing_to_point(r.x, r.y)})
		r.facts.append("At %s shots were heard from the beach." % clock_words(w))


## They come up the casing and say how it went. Only now does anybody aboard know.
func canoe_aboard(w: SimWorld) -> void:
	var r := request(canoe.request)
	var back := canoe
	canoe = {}
	var text := "Folboat back aboard. "
	if back.state == "away":  # called back before they were in
		if back.people > 0:
			party = {"request": r.id, "people": back.people}
		w.raise("folboat", "notice", "Folboat back aboard.", {"request": r.id, "state": "aboard"})
		return
	if r.kind == "survey":
		party = {}
		text += "They have their soundings."
		r.sounded = true
		SimErrands.surveyed(w, self, r)
	elif r.kind == "raid":
		party = {}
		if back.has("laid"):
			text += "All three are back."
			w.raise("folboat", "notice", text, {"request": r.id, "state": "aboard"})
			settle(w, r, "The %s was blown up, and the men came back." % r.target.name if r.target.health <= 0.0 else "The charges are laid at the %s, and the men are back." % r.target.name, 42.0)
			return
		text += "They could not get near it."
		r.facts.append("At %s the folboat came back. There were too many sentries." % clock_words(w))
	elif r.kind == "landing":
		if back.has("landed"):
			settle(w, r, "%s put ashore%s." % [["One agent", "Two agents", "Three agents"][clampi(int(back.landed) - 1, 0, 2)], "" if r.meets == "friends" else ", with nobody there to meet them"], 30.0 if r.meets == "friends" else 18.0)
			text += "All ashore."
		else:
			party = {"request": r.id, "people": back.people}
			r.facts.append("At %s the folboat came back. Nobody was on the beach, and the agents would not stay." % clock_words(w))
			text += "Nobody was there, and they would not stay."
	elif back.people > 0:
		settle(w, r, "%s brought off the beach." % (["One of our people", "Two of our people", "Three of our people"][clampi(int(back.people) - 1, 0, 2)]), 32.0)
		text += "She has %d with her." % back.people
	else:
		r.facts.append("At %s the folboat came back. Nobody was on the beach." % clock_words(w))
		text += "Nobody was there."
	w.raise("folboat", "notice", text, {"request": r.id, "state": "aboard"})


## What it was worth in the end, for the patrol's report.
func achievements(w: SimWorld) -> Array:
	var found: Array = []
	for r: Dictionary in list:
		SimErrands.at_the_end(w, r)
		if not canoe.is_empty() and canoe.request == r.id and canoe.has("landed") and r.result == null:
			r.result = "The agents were put ashore, but the folboat was not brought back."
			r.points = 18.0
		if r.result != null and r.points > 0.0:
			found.append({"text": String(r.result).trim_suffix("."), "points": r.points})
	if not canoe.is_empty():
		found.append({"text": "Left the folboat and her crew behind", "points": -8.0})
	return found


# --- views ------------------------------------------------------------------

func snapshot() -> Dictionary:
	var known: Array = []
	for r: Dictionary in list:
		if r.received_s >= 0.0:
			known.append({"id": r.id, "kind": r.kind, "text": r.text, "received_s": r.received_s, "place": r.place.duplicate() if r.place != null else null, "letter": r.letter, "facts": r.facts.duplicate(), "result": r.result,
				"level": r.get("level", 1), "window": r.get("window"), "friends": SimPatrolLine.friends_view(r), "target": SimErrands.target_view(r)})
	return {"list": known, "party": null if party.is_empty() else party.duplicate(),
		"folboat": "getting ready" if preparing != "" else ("aboard" if canoe.is_empty() else "away"), "ready": clampf(ready_s / PREPARE_S, 0.0, 1.0) if preparing != "" else 0.0}


func lights(w: SimWorld) -> Array:
	var found: Array = []
	for r: Dictionary in list:
		if r.received_s >= 0.0 and _lit(w, r) and w.distance_to_point(r.x, r.y) < 9000.0:
			found.append({"id": r.id, "x_m": r.x, "y_m": r.y, "letter": r.shows, "since_s": w.clock.time_s() - fposmod(w.clock.time_s() + hash(r.id) % 900, 900.0)})
	return found
