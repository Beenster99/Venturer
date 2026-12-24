class_name SimPatrolLine
extends RefCounted
## Several of our boats across the way of one great ship. Each has a stretch of sea of its own, out of sight of the next,
## and knows of the others only what they say on the wireless: late, now and then wrong, and sometimes nothing at all.
## The ship passes one end of the line first. The boat there may see her, miss her, hurt her, or only think that it did.
## Whoever finds her can tell the rest, and what becomes of her afterwards is partly their doing.
## Works on one dictionary of SimRequests.list, as SimErrands does.

const APART_M := 34000.0
const LANE_OFF := [7000.0, 11000.0]     ## how far out she goes by when she does not come through the middle


# --- before the patrol ------------------------------------------------------

## Which ship, when and how, and what the first boat will make of her. The same patrol always gets the same.
static func plan(r: Dictionary, data: Dictionary, date: String, rng: RandomNumberGenerator) -> bool:
	var theatre: String = data.get("area", {}).get("theatre", "")
	var great := quarry(theatre, date.left(7))
	if great.is_empty():
		return false
	var luck := rng.randi()
	if not r.get("ship", "") in great:
		r.ship = great[luck % great.size()]
	r.due_h = r.get("due_h", rng.randf_range(3.5, 7.0))
	r.real = r.get("real", rng.randf() < r.get("sure", 0.88))
	var warship: bool = SimData.ship(r.ship).type == "warship"
	var escorts := SimErrands.serving("escort", theatre, date.left(7))
	var fast := escorts.filter(func(id: String) -> bool: return SimData.ship(id).max_speed_kn >= 25.0)
	if warship and not fast.is_empty():
		escorts = fast
	r.screen = []
	for i in rng.randi_range(2, 3):
		if not escorts.is_empty():
			r.screen.append(escorts[rng.randi() % escorts.size()])
	# Through the middle, or further out, where the crew only meets her if it moves.
	r.shift_m = 0.0
	if rng.randf() < 0.35:
		var lane: Dictionary = data.lanes[SimRequests.lane_of(r, data)]
		var course := deg_to_rad((lane.bearing_deg[0] + lane.bearing_deg[1]) * 0.5 + 180.0)
		var seaward := deg_to_rad(data.get("seabed", {}).get("coast", {}).get("bearing_deg", 0.0) + 180.0)
		r.shift_m = rng.randf_range(LANE_OFF[0], LANE_OFF[1]) * (1.0 if sin(seaward - course) > 0.0 else -1.0)
	# What the boat at the near end does about it.
	var chance := rng.randf()
	r.first = "nothing" if chance < 0.25 else ("sees" if chance < 0.6 else ("thinks" if chance < 0.78 else "hits"))
	if not r.real:
		r.first = "mistake" if chance < 0.4 else "nothing"
	if r.first == "hits":
		r.hurt = true
	return true


## What a line of boats is worth laying for: a great warship, or the largest merchantmen where there are none.
static func quarry(theatre: String, month: String) -> Array:
	var great := SimErrands.serving("warship", theatre, month)
	return great if not great.is_empty() else SimErrands.serving("merchant", theatre, month).filter(func(id: String) -> bool: return SimData.ship(id).worth > 20.0)


# --- at the start -----------------------------------------------------------

static func begin(w: SimWorld, r: Dictionary, asked: Dictionary, data: Dictionary, rng: RandomNumberGenerator) -> void:
	var from: float = (data.lanes[SimRequests.lane_of(asked, data)].bearing_deg[0] + data.lanes[SimRequests.lane_of(asked, data)].bearing_deg[1]) * 0.5
	var way := Vector2(sin(deg_to_rad(from)), cos(deg_to_rad(from)))
	var names: Array = asked.get("friends", SimSequels.NAMES)
	var pick := rng.randi() % names.size()
	r.wanted = "wanted %s " % r.id
	r.ship_name = SimErrands.the(SimData.ship(asked.ship))
	r.friends = []
	for i in 2:
		var at := way * APART_M * (1.0 if i == 0 else -1.0)
		r.friends.append({"name": names[(pick + i) % names.size()], "x": at.x, "y": at.y})
	r.reported_s = -1.0
	r.last_s = -1.0
	var due: float = asked.due_h * 3600.0
	var knots: float = SimData.ship(asked.ship).cruise_speed_kn
	var there: float = maxf(120.0, due - APART_M / (knots * SimUnits.KN_TO_MPS))
	r.news = _first_boat(w, r, asked, there, knots, SimUnits.wrap360(from + 180.0), rng)
	if not asked.real:
		r.news.append(stood_down(asked, r.ship_name, rng))
	r.text = "%s is expected to come this way %s. Three boats lie across her road, about eighteen miles apart: %s to the %s, ourselves, and %s to the %s. She may pass any of us. Whoever finds her should tell the others." % [SimErrands.capital(r.ship_name),
		SimErrands.hour_words(w, due), r.friends[0].name, compass(from), r.friends[1].name, compass(from + 180.0)]


## What the boat at the near end sends, as {at_s, who, text, place}. Written now, heard when it is sent.
static func _first_boat(w: SimWorld, r: Dictionary, asked: Dictionary, there: float, knots: float, course: float, rng: RandomNumberGenerator) -> Array:
	var who: String = r.friends[0].name
	var error := rng.randf_range(1200.0, 3000.0)
	var wrong: bool = rng.randf() < 0.25  # the plot was a poor one
	var steering := SimUnits.wrap360(snappedf(course + rng.randfn(0.0, 35.0 if wrong else 6.0), 5.0))
	var speed := maxf(5.0, roundf(knots + rng.randfn(0.0, 5.0 if wrong else 1.5)))
	var big := "a large warship" if SimData.ship(asked.ship).type == "warship" else "a large merchant ship"
	var place := {"x_m": r.friends[0].x + rng.randfn(0.0, error), "y_m": r.friends[0].y + rng.randfn(0.0, error), "error_m": error * 1.6, "seen_s": there, "course_deg": steering, "speed_kn": speed}
	var sighting := "%s with escorts at %s, steering %03d, %d knots." % [SimErrands.capital(big), SimErrands.hour_words(w, there, true), roundi(steering) % 360, roundi(speed)]
	var later := there + rng.randf_range(150.0, 700.0)
	match asked.first:
		"sees":
			return [{"at_s": later, "who": who, "text": sighting + (" Could not get near her." if rng.randf() < 0.7 else ""), "place": place}]
		"hits":
			return [{"at_s": later, "who": who, "text": sighting, "place": place}, {"at_s": later + rng.randf_range(600.0, 1800.0), "who": who, "text": "Attacked her. One hit, we think. She is still under way.", "place": null}]
		"thinks":
			return [{"at_s": later + 600.0, "who": who, "text": sighting + " Attacked. Heard one explosion.", "place": place}]
		"mistake":
			return [{"at_s": later, "who": who, "text": "Smoke and two masts at %s, steering about %03d. May be what we are waiting for." % [SimErrands.hour_words(w, there, true), roundi(steering) % 360], "place": place}]
	return []


static func compass(deg: float) -> String:
	return ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][roundi(SimUnits.wrap360(deg) / 45.0) % 8]


# --- at sea -----------------------------------------------------------------

## Signals about one request: {at_s, who, text, place}. They are heard in their order, once the aerial is near enough to the surface.
static func hear(w: SimWorld, r: Dictionary) -> void:
	var news: Array = r.get("news", [])
	if not news.is_empty() and w.clock.time_s() >= news[0].at_s and w.boat.depth < w.boat.spec().periscope_depth_m + 3.0 and w.tick_second % 15 == 7:
		var one: Dictionary = news.pop_front()
		w.wireless._receive(w, {"text": one.text, "place": one.place}, "Signal from %s. " % one.who)


## What base says some hours later about a ship that never sailed, so that nobody waits all night for her.
static func stood_down(asked: Dictionary, name: String, rng: RandomNumberGenerator) -> Dictionary:
	return {"at_s": asked.due_h * 3600.0 + rng.randf_range(4000.0, 9000.0), "who": "base", "text": "%s has not sailed. An aircraft has seen her in harbour." % SimErrands.capital(name), "place": null}


static func step_second(w: SimWorld, q: SimRequests, r: Dictionary) -> void:
	var t := w.clock.time_s()
	hear(w, r)
	if r.get("done", false):
		return
	var her := ship(w, r)
	if her == null:
		return
	if her.sunk:
		r.done = true
		q.settle(w, r, "%s was sunk." % SimErrands.capital(r.ship_name), 30.0)
		r.news.append({"at_s": t + w.rng.randf_range(600.0, 1500.0), "who": r.friends[1].name, "text": "Heard you from here. Well done.", "place": null})
		return
	# Once she has gone by, she is the last boat's affair.
	if r.last_s < 0.0:
		var onward := Vector2(r.friends[1].x, r.friends[1].y).normalized()
		if Vector2(her.x, her.y).dot(onward) > 15000.0 and w.distance_to(her) > 9000.0:
			r.last_s = t + (APART_M - 15000.0) / maxf(2.0, her.speed * SimUnits.KN_TO_MPS) + w.rng.randf_range(300.0, 1200.0)
	elif t >= r.last_s and w.distance_to(her) > 12000.0:
		r.done = true
		_last_boat(w, q, r, her)


## A boat that was told what is coming has had time to get into her way, and a lame ship is easier to hit.
static func _last_boat(w: SimWorld, q: SimRequests, r: Dictionary, her: SimShip) -> void:
	var told: bool = r.reported_s >= 0.0 and r.reported_s < r.last_s - 1200.0
	var lame := her.health < 0.8
	var ours := her.hurt_by_us()
	var chance := 0.12 + 0.28 * float(told) + 0.2 * float(lame)
	var who: String = r.friends[1].name
	var t := w.clock.time_s()
	var name: String = r.ship_name
	if w.rng.randf() < chance:
		if w.rng.randf() < 0.45 + 0.3 * float(lame):
			her.sunk = true  # out of our sight, and not our own doing
			her.sunk_by_others = true
			r.news.append({"at_s": t, "who": who, "text": "She has gone. Two hits, and we watched her sink.%s" % (" We were in the right place, thanks to you." if told else ""), "place": null})
			q.settle(w, r, "%s sank %s%s." % [who, name, " after our signal" if told else ""], 20.0 if told else (12.0 if ours else 0.0))
		else:
			her.others_harm += maxf(0.0, her.health - 0.55)
			her.health = minf(her.health, 0.55)
			r.news.append({"at_s": t, "who": who, "text": "One hit. She has slowed down, but her destroyers will not let us near her again.", "place": null})
			q.settle(w, r, "%s hit %s%s." % [who, name, " after our signal" if told else ""], 14.0 if told else 0.0)
	elif w.rng.randf() < 0.6:
		r.news.append({"at_s": t, "who": who, "text": "She went by out of range. We could do nothing." if told else "Nothing seen here.", "place": null})


static func ship(w: SimWorld, r: Dictionary) -> SimShip:
	for s: SimShip in w.ships:
		if s.id.begins_with(r.wanted) and not "escort" in s.id:
			return s
	return null


## Base passes on what we send, so the others have it too.
static func reported(w: SimWorld, q: SimRequests, r: Dictionary, sure: bool, words: String) -> void:
	if r.reported_s >= 0.0:
		return
	r.reported_s = w.clock.time_s()
	q.note(w, r, "%s The other boats have it now." % words)
	if r.points < 10.0:
		r.points = 14.0 if sure else 8.0
		r.result = words


static func friends_view(r: Dictionary) -> Array:
	return r.get("friends", []).map(func(f: Dictionary) -> Dictionary: return {"name": f.name, "x_m": f.x, "y_m": f.y})
