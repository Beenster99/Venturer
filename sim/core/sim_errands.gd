class_name SimErrands
extends RefCounted
## The requests that only a crew with something to show for itself is sent: a dinghy to find, one ship to stop, a target
## ashore to shell, a light to show, a great ship to report or to catch at anchor. Works on the dictionaries in
## SimRequests.list. What they ask grows with `level`, 1 to 5: better guarded coasts, stronger escorts, shorter hours.

const RAFT_FLARE_M := 5000.0
const TOUGHNESS := 0.3            ## what a building stands, in the units of a shell's `damage`
const BATTERY_M := 7000.0
const BEACON_M := 600.0
const BEACON_S := 3600.0
const PHOTOGRAPH_S := 120.0
const FAR_M := 19000.0
const OFF_THE_TRACK_M := [9000.0, 6000.0, 3000.0, 0.0]   ## by level: how far a dinghy lies from where ships are going to pass
const CLEAR_M := 12000.0          ## no guard starts nearer to the boat than this, if there is water for it
const HURT := 0.42                ## what is wrong with a ship that somebody has hit before
const STEAM_S := 1800.0           ## smoke shows over an anchorage this long before a great ship leaves it


static func table() -> Dictionary:
	return SimData.record("sea", "requests").kinds


static func serving(type: String, theatre: String, month: String) -> Array:
	return Array(SimData.ids("ships")).filter(func(id: String) -> bool:
		var spec := SimData.ship(id)
		return spec.type == type and not spec.has("protected") and not spec.has("disguise") and SimSensors.serves(spec, theatre, month))


# --- before the patrol ------------------------------------------------------

## Fills in what the request leaves open: which ship, when, and with whom. The same patrol always gets the same.
static func planned(asked: Array, data: Dictionary, date: String, seed_value: int) -> Array:
	var ready: Array = []
	for one: Dictionary in asked:
		var r := one.duplicate(true)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_value, r.id, r.kind, "plan"])
		var level := clampi(int(r.get("level", 1)), 1, 5)
		r.level = level
		if r.kind in ["uboat", "ship", "report"]:
			if not r.has("due_h"):
				r.due_h = rng.randf_range(2.0, 7.0)
				r.real = r.get("real", rng.randf() < r.get("sure", 0.8))
		if r.kind in ["ship", "report"]:
			var month := date.left(7)
			var theatre: String = data.get("area", {}).get("theatre", "")
			var most_wanted := serving("warship" if r.kind == "report" else "merchant", theatre, month)
			if r.kind == "ship":
				most_wanted = most_wanted.filter(func(id: String) -> bool: return SimData.ship(id).worth > 20.0)
			if most_wanted.is_empty():
				continue
			var luck := rng.randi()
			if not r.get("ship", "") in most_wanted:
				r.ship = most_wanted[luck % most_wanted.size()]
			var escorts := serving("escort", theatre, month)
			var fast := escorts.filter(func(id: String) -> bool: return SimData.ship(id).max_speed_kn >= 25.0)
			if r.kind == "report" and not fast.is_empty():
				escorts = fast
			r.screen = []
			for i in (rng.randi_range(level / 2, (level + 1) / 2) if r.kind == "ship" else rng.randi_range(2, 3)):
				if not escorts.is_empty():
					r.screen.append(escorts[rng.randi() % escorts.size()])
			if r.get("hurt", false) or r.get("screen_less", 0) > 0:
				r.screen = r.screen.slice(0, maxi(1, r.screen.size() - 1))
			if r.kind == "ship" and rng.randf() < 0.15 * (level - 2):
				r.double_h = maxf(0.05, r.due_h - 1.4 + rng.randf_range(0.7, 1.6) * (1.0 if rng.randf() < 0.5 else -1.0))
		if r.kind == "line" and not SimPatrolLine.plan(r, data, date, rng):
			continue
		ready.append(r)
	return ready


## A ship expected, as a sailing for SimWorld.
static func sailing(r: Dictionary, lane: Dictionary) -> Dictionary:
	var name := "wanted %s" % r.id
	var first := lane.duplicate(true)
	first.merge({"id": name, "ship": r.ship, "range_m": SimTraffic.BEYOND_THE_HORIZON})
	first.erase("speed_kn")
	if r.get("hurt", false):
		first.hurt = HURT
	if r.get("shift_m", 0.0) != 0.0:
		first.pass_m = [first.pass_m[0] * 0.3 + r.shift_m, first.pass_m[1] * 0.3 + r.shift_m]
	var ships: Array = [first]
	for i: int in r.screen.size():
		ships.append({"id": "%s escort %d" % [name, i + 1], "ship": r.screen[i], "near": name, "ward": name, "bearing_deg": SimTraffic.STATIONS[i % SimTraffic.STATIONS.size()], "range_m": [900, 1500]})
	return {"first_h": maxf(0.05, r.due_h - 1.4), "every_h": 1.0e6, "ships": ships}


## "the heavy cruiser Admiral Hipper", "an ore steamer"
static func the(spec: Dictionary) -> String:
	var name: String = spec.name
	if ", " in name:
		return "the %s %s" % [name.get_slice(", ", 1), name.get_slice(", ", 0)]
	name = name.left(1).to_lower() + name.substr(1)
	return ("the " if spec.type == "warship" else ("an " if name.left(1) in "aeiou" else "a ")) + name


# --- at the start -----------------------------------------------------------

## Fills in one of these requests. False if nothing here suits it.
static func begin(w: SimWorld, r: Dictionary, asked: Dictionary, data: Dictionary, beach: Dictionary, rng: RandomNumberGenerator) -> bool:
	match r.kind:
		"ship", "report":
			var steer := SimUnits.wrap360(w._pick(data.lanes[SimRequests.lane_of(asked, data)].bearing_deg) + 180.0)
			var when := "about %s, steering about %03d" % [hour_words(w, asked.due_h * 3600.0), roundi(steer / 10.0) * 10 % 360]
			r.wanted = "wanted %s " % r.id
			r.ship_name = the(SimData.ship(asked.ship))
			if r.kind == "ship":
				var with: String = ["alone as far as we know", "with one escort", "with two escorts", "with three escorts"][mini(asked.screen.size(), 3)]
				r.text = "%s is expected to pass through your area %s, %s. Her cargo matters more than most. We want her stopped.%s" % [capital(r.ship_name), when, with, " Another just like her is on that coast, alone." if asked.get("double_h", 0.0) > 0.0 else ""]
			else:
				r.text = "%s may pass through your area %s, with destroyers. The fleet has to know that she is out. A signal from you, with her course and speed, is worth more to us than anything else you could do." % [capital(r.ship_name), when]
			if not asked.get("real", true) and rng.randf() < 0.7:
				r.news = [SimPatrolLine.stood_down(asked, r.ship_name, rng)]
		"line":
			SimPatrolLine.begin(w, r, asked, data, rng)
		"rescue":
			put_back(w)
			return _ditch(w, r, rng)
		"shell":
			var choice: Array = SimData.record("sea", "requests").shore_targets[w.theatre]
			var what: Array = choice[rng.randi() % choice.size()]
			for one: Array in choice:
				if one[0] == asked.get("target", ""):
					what = one
			_build(r, what, beach, 60.0)
			r.battery = rng.randf() < 0.2 * (r.level - 1)
			r.text = "There is a %s on the shore where your chart is marked. The gun could put it out of use.%s" % [what[1], " A coastal battery has been reported near it." if r.battery and rng.randf() < 0.7 else ""]
		"beacon":
			var spot: Vector2 = Vector2(beach.x, beach.y) + beach.out * rng.randf_range(3200.0, 5200.0)
			r.x = spot.x
			r.y = spot.y
			r.place = {"x_m": spot.x, "y_m": spot.y, "error_m": BEACON_M}
			var from := _night_hour(w, rng)
			r.window = {"from_s": from, "to_s": from + BEACON_S}
			r.text = "A raiding force will close the coast tonight and has nothing to steer by. From %s to %s it will look for a light at the position marked. The signal lamp will do, with a shade on it towards the land." % [hour_words(w, from, true), hour_words(w, from + BEACON_S, true)]
		"survey":
			w.requests.party = {"request": r.id, "people": 1}
			r.text = "An army may need to know the beach marked on your chart. We should like it photographed by daylight from within two miles, and the water off it sounded by night. The man for that has come aboard, with his lead line and a swimming suit."
		"raid":
			var target: Array = SimData.record("sea", "requests").raid_target
			_build(r, target, beach, 150.0)
			w.requests.party = {"request": r.id, "people": 2}
			r.text = "A %s runs close behind the beach marked on your chart. Two men and their charges are aboard. They need the folboat, about an hour and a quarter ashore, and a boat to come back to." % target[1]
		"harbour":
			_great_ship_at_anchor(w, r, beach, asked, rng)
	return true


static func capital(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


static func hour_words(w: SimWorld, in_s: float, exactly: bool = false) -> String:
	var h := w.clock.time_of_day_h() + in_s / 3600.0
	var hour := fposmod(h, 24.0)
	if exactly:
		return "%02d%02d" % [int(hour), int(fposmod(hour, 1.0) * 60.0)]
	return "%02d00 %s" % [roundi(hour) % 24, "today" if h < 23.5 else "tomorrow"]


## The start of a dark hour, not at once and not too near the dawn, in seconds from now on a quarter of an hour.
static func _night_hour(w: SimWorld, rng: RandomNumberGenerator) -> float:
	var dark := SimRequests.dark_hours(w.environment.latitude, Time.get_date_string_from_unix_time(w.clock.start_unix))
	var now := w.clock.time_of_day_h()
	var night := 24.0 - dark * 0.5 + 0.4
	var last := night + dark - 2.0
	if now < 12.0:
		night -= 24.0
		last -= 24.0
		if now + 1.5 > last:
			night += 24.0
			last += 24.0
	var start := rng.randf_range(maxf(night, now + 1.5), maxf(maxf(night, now + 1.5) + 0.1, minf(last, maxf(night, now + 1.5) + 3.0)))
	return maxf(0.0, (ceilf(start * 4.0) * 0.25 - now) * 3600.0)


static func _build(r: Dictionary, what: Array, beach: Dictionary, inland: float) -> void:
	var at: Vector2 = Vector2(beach.x, beach.y) - beach.out * (inland + 20.0)
	r.target = {"kind": what[0], "name": what[1], "x": at.x, "y": at.y, "heading": SimUnits.bearing(beach.out.x, beach.out.y), "health": 1.0, "seen": false}


static func _ditch(w: SimWorld, r: Dictionary, rng: RandomNumberGenerator) -> bool:
	var at := Vector2.ZERO
	var best := -1.0
	var wanted: float = OFF_THE_TRACK_M[clampi(int(r.level) - 1, 0, OFF_THE_TRACK_M.size() - 1)]
	for attempt in 60:
		var way := rng.randf_range(0.0, TAU)
		var spot := Vector2(sin(way), cos(way)) * rng.randf_range(6000.0, 11000.0 + r.level * 800.0)
		if w.terrain.depth_m(spot.x, spot.y) <= 35.0:
			continue
		var clear := minf(_off_every_track(w, spot), wanted)
		if clear > best:
			best = clear
			at = spot
		if best >= wanted:
			break
	var error: float = 1800.0 + 250.0 * r.level
	r.place = {"x_m": at.x + rng.randfn(0.0, error * 0.5), "y_m": at.y + rng.randfn(0.0, error * 0.5), "error_m": error}
	r.x = at.x
	r.y = at.y
	var people := rng.randi_range(2, 6) if rng.randf() < 0.85 else 0
	r.raft = w.flotsam.float_raft(at, people, "airmen" if people > 0 else "nobody", rng.randf_range(0.0, 360.0))
	r.text = "A bomber came down in the sea near the position marked, %d hours before you had this. Her crew was seen to get into a dinghy. They have some red flares." % rng.randi_range(2, 9)
	if rng.randf() < 0.18 * (r.level - 1):
		_watched(w, at, Vector2(0.0, 1.0), rng, 1, "searching %s" % r.id, 1500.0)
	return true


## How near anybody now at sea who could do harm will come to a place, if they hold on as they mean to.
static func _off_every_track(w: SimWorld, spot: Vector2) -> float:
	var least := INF
	for s: SimShip in w.ships:
		if s.anchored or s.spec().has("protected"):
			continue
		var from := Vector2(s.x, s.y)
		var points: Array = s.route.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
		if points.is_empty():
			points = [from + Vector2(sin(deg_to_rad(s.base_course)), cos(deg_to_rad(s.base_course))) * 60000.0]
		for to: Vector2 in points:
			least = minf(least, Geometry2D.get_closest_point_to_segment(spot, from, to).distance_to(spot))
			from = to
	return least


## The last ship added is on her beat, but nobody begins a patrol under her guns: she starts well off, and comes back to it.
static func start_clear(w: SimWorld) -> void:
	var s: SimShip = w.ships[-1]
	var gap := w.distance_to(s)
	if gap >= CLEAR_M:
		return
	var rad := deg_to_rad(s.base_course)
	var along := Vector2(sin(rad), cos(rad)) * (1.0 if sin(rad) * (s.x - w.boat.x) + cos(rad) * (s.y - w.boat.y) >= 0.0 else -1.0)
	for i in 60:
		if w.distance_to(s) >= CLEAR_M or w.terrain.depth_m(s.x + along.x * 250.0, s.y + along.y * 250.0) < 15.0:
			break
		s.x += along.x * 250.0
		s.y += along.y * 250.0


## A search is made on the surface, so whoever is passing at the start of one is still some way off. They come on as they would have.
static func put_back(w: SimWorld) -> void:
	for s: SimShip in w.ships:
		var ward: SimShip = w.ship(s.ward) if s.ward != "" else null
		var lead: SimShip = ward if ward != null else s
		var rad := deg_to_rad(lead.base_course)
		var back := -Vector2(sin(rad), cos(rad))
		var from := Vector2(lead.x - w.boat.x, lead.y - w.boat.y)
		if s.anchored or s.spec().has("protected") or s.spec().type == "submarine" or s.route_loops or s.has_meta("back") or from.length() >= FAR_M:
			continue
		if from.dot(back) < 0.0:
			back = -back  # she has gone by already, and is further on her way
		var gap := 0.0
		while (from + back * gap).length() < FAR_M:
			gap += 500.0
		s.set_meta("back", back * gap)
	for s: SimShip in w.ships:
		if s.has_meta("back"):
			var move: Vector2 = s.get_meta("back")
			s.remove_meta("back")
			if w.terrain.depth_m(s.x + move.x, s.y + move.y) > 15.0:
				s.x += move.x
				s.y += move.y


## Escorts going up and down off a place.
static func _watched(w: SimWorld, at: Vector2, out: Vector2, rng: RandomNumberGenerator, count: int, name: String, off: float) -> void:
	var slow := serving("escort", w.theatre, w.month()).filter(func(id: String) -> bool: return SimData.ship(id).max_speed_kn < 20.0)
	if slow.is_empty():
		return
	for i in count:
		var spot := at + out * (off + i * 1300.0)
		w._add_ship({"id": "%s %d" % [name, i + 1], "ship": slow[rng.randi() % slow.size()], "bearing_deg": SimUnits.bearing(spot.x, spot.y), "range_m": spot.length(),
			"course_deg": SimUnits.bearing(out.y, -out.x), "beat_m": rng.randf_range(5000.0, 9000.0), "speed_kn": rng.randf_range(6.0, 9.0), "zigzag": false})
		start_clear(w)


## The better the crew, the worse the coasts they are sent to.
static func guard_coast(w: SimWorld, r: Dictionary, beach: Dictionary, rng: RandomNumberGenerator, watch: float) -> void:
	r.guard = maxf(r.guard, rng.randf_range(0.0, 0.15 * (r.level - 1)))
	if rng.randf() < 0.11 * (r.level - 1) + 0.25 * watch:
		_watched(w, Vector2(beach.x, beach.y), beach.out, rng, 1, "coast guard %s" % r.id, rng.randf_range(4200.0, 6000.0))


static func _great_ship_at_anchor(w: SimWorld, r: Dictionary, beach: Dictionary, asked: Dictionary, rng: RandomNumberGenerator) -> void:
	var great := serving("warship", w.theatre, w.month())
	var plain := great.is_empty()
	if plain:
		great = serving("merchant", w.theatre, w.month()).filter(func(id: String) -> bool: return SimData.ship(id).worth > 25.0)
	var asked_ship: String = asked.get("ship", "")
	var kind: String = asked_ship if asked_ship in great else great[rng.randi() % great.size()]
	r.ship_name = "a loaded supply ship" if plain else the(SimData.ship(kind))
	r.wanted = "at anchor 0"
	var there: bool = rng.randf() < asked.get("sure", 0.8)
	w.requests.anchorage = {"x_m": beach.x, "y_m": beach.y}
	var berths: Array = ([kind] if there else [])
	if plain and there:
		berths.append(kind)
	var fast := serving("escort", w.theatre, w.month()).filter(func(id: String) -> bool: return SimData.ship(id).max_speed_kn >= 25.0)
	if there and not fast.is_empty() and rng.randf() < 0.6:
		berths.append(fast[rng.randi() % fast.size()])
	w.requests.moor(w, berths, beach, rng, 0, HURT if asked.get("hurt", false) else 0.0)
	# Whoever keeps watch in these waters is needed at the anchorage, so there are not two watches to get by.
	w.ships = w.ships.filter(func(s: SimShip) -> bool: return not s.id.begins_with("patrol "))
	_watched(w, Vector2(beach.x, beach.y), beach.out, rng, int(rng.randf() < 0.65), "anchorage guard", 4200.0)
	r.text = "%s been lying in the anchorage marked on your chart. She will not stay there for ever. The approach is narrow water, and may well be watched. We would give a great deal to be rid of her." % (capital(r.ship_name) + " has")
	# Some do not wait to be found. Whoever is outside then sees her smoke first, and has a chase before him.
	r.sails_s = rng.randf_range(2.0, 6.5) * 3600.0 if there and not plain and not asked.get("hurt", false) and rng.randf() < 0.45 else INF


# --- at sea -----------------------------------------------------------------

static func step_second(w: SimWorld, q: SimRequests, r: Dictionary) -> void:
	if r.kind in ["ship", "report"]:
		SimPatrolLine.hear(w, r)
	match r.kind:
		"ship", "harbour":
			if r.get("done", false):
				return
			if w.stats.sunk.any(func(id: String) -> bool: return id.begins_with(r.wanted)):
				r.done = true
				q.settle(w, r, "%s was sunk." % capital(r.ship_name), 24.0 if r.kind == "harbour" else 16.0)
			elif r.kind == "harbour":
				q.look_in(w, r)
				_leaving(w, q, r)
		"line":
			SimPatrolLine.step_second(w, q, r)
		"rescue":
			_raft_flares(w, r)
		"shell":
			q.shore_watch(w, r)
			_target_in_sight(w, q, r)
			_battery(w, r)
		"beacon":
			_beacon(w, q, r)
		"survey":
			q.shore_watch(w, r)
			_photograph(w, q, r)
		"raid":
			q.shore_watch(w, r)
			if r.get("blast_s", INF) <= w.clock.time_s():
				_blast(w, q, r)


## A great ship raises steam and goes, whoever is watching. Afterwards somebody on the coast says that she has.
static func _leaving(w: SimWorld, q: SimRequests, r: Dictionary) -> void:
	var her := SimPatrolLine.ship(w, r)
	if her == null or her.doomed():
		return
	var t := w.clock.time_s()
	var gap := w.distance_to(her)
	if not her.anchored:
		if not r.get("gone", false):
			r.gone = true
			r.told_s = t + w.rng.randf_range(1500.0, 3600.0)
		elif t >= r.told_s:
			r.told_s = INF
			w.wireless.waiting.append(w.wireless._seen_at(w, "%s under way from her anchorage" % r.ship_name, her.x, her.y, her.base_course, her.speed, w.rng.randf_range(300.0, 900.0)))
		return
	if t > r.sails_s - STEAM_S and not r.get("smoke", false) and gap < minf(12000.0, w.environment.visibility_m) and w.environment.daylight > 0.15 and q.eyes_on(w, her.x, her.y):
		r.smoke = true
		q.note(w, r, "Smoke over the anchorage, bearing %03d, and more of it than there was." % (roundi(w.bearing_to(her)) % 360))
	if t < r.sails_s:
		return
	her.weigh(w)
	for s: SimShip in w.ships:
		if s.anchored and s.is_escort():
			s.anchored = false
			s.ward = her.id


## They burn one when they think somebody is near, which may not be us.
static func _raft_flares(w: SimWorld, r: Dictionary) -> void:
	var o := w.flotsam.object(r.raft)
	if r.result != null or o.is_empty() or o.people == 0 or w.clock.time_s() < r.get("flare_s", 0.0):
		return
	var gap := w.distance_to_point(o.x, o.y)
	if not w.boat.surfaced() or gap > minf(RAFT_FLARE_M, w.environment.visibility_m) or gap < 400.0:
		return
	r.flare_s = w.clock.time_s() + w.rng.randf_range(500.0, 900.0)
	w.raise("sighting", "notice", "A red flare low over the water, bearing %03d." % (roundi(w.bearing_to_point(o.x, o.y)) % 360), {"kind": "flare", "red": true, "bearing_deg": w.bearing_to_point(o.x, o.y), "range_m": gap})


static func raft_aboard(w: SimWorld, q: SimRequests, o: Dictionary) -> void:
	for r: Dictionary in q.list:
		if r.kind == "rescue" and r.get("raft", "") == o.id:
			q.settle(w, r, "The dinghy was found, with nobody in it." if o.people == 0 else "The bomber's crew was found, %d of them alive." % o.people, 6.0 if o.people == 0 else 14.0)


static func _target_in_sight(w: SimWorld, q: SimRequests, r: Dictionary) -> void:
	if r.target.seen or w.distance_to_point(r.target.x, r.target.y) > w.sight_range(8000.0, 1500.0) or not q.eyes_on(w, r.target.x, r.target.y) or w.rng.randf() > 0.1:
		return
	r.target.seen = true
	q.note(w, r, "The %s is in sight, bearing %03d." % [r.target.name, roundi(w.bearing_to_point(r.target.x, r.target.y)) % 360])


## Whether the gun can be laid on it. {} if there is no such target or nobody has seen it.
static func gun_target(w: SimWorld, id: String) -> Dictionary:
	var r := w.requests.request(id)
	return r if not r.is_empty() and r.kind == "shell" and r.target.seen else {}


static func shell_hit(w: SimWorld, r: Dictionary, damage: float) -> void:
	var t: Dictionary = r.target
	var before: float = t.health
	t.health = maxf(0.0, t.health - damage / TOUGHNESS)
	if before > 0.55 and t.health <= 0.55 and t.health > 0.0:
		w.requests.settle(w, r, "The %s was hit and set on fire." % t.name, 12.0)
	elif t.health <= 0.0 and before > 0.0:
		w.requests.settle(w, r, "The %s was destroyed." % t.name, 24.0)
		w.tubes.gun_firing = false


## Guns ashore need a while to wake up, and then have the range.
static func _battery(w: SimWorld, r: Dictionary) -> void:
	if not r.battery or r.alert_s < 0.0:
		return
	var t := w.clock.time_s()
	var gap := w.distance_to_point(r.x, r.y)
	if t < r.get("battery_s", r.alert_s + 150.0) or not w.boat.surfaced() or gap > BATTERY_M * lerpf(0.45, 1.0, w.environment.daylight):
		return
	r.battery_s = t + 14.0
	var bearing := w.bearing_to_point(r.x, r.y)
	w.raise("gun_fired", "warning", "", {"bearing_deg": bearing, "range_m": gap, "by": "enemy"})
	if w.rng.randf() < 0.13 * exp(-gap / 4500.0) * lerpf(0.5, 1.0, w.environment.daylight):
		w.raise("gun_hit", "alarm", "We are hit!", {"bearing_deg": bearing, "range_m": gap, "by": "enemy"})
		w.boat._strike(w, w.rng.randf_range(0.06, 0.14), w.rng.randf_range(-1.0, 1.0), 0.5)
	else:
		w.raise("shell_splash", "warning", "", {"bearing_deg": bearing, "range_m": w.rng.randf_range(20.0, 220.0), "by": "enemy"})


## Lying where she should with the lamp lit. The shade keeps it from the shore, and mostly from whoever is inshore of her.
static func shaded(w: SimWorld) -> bool:
	return w.requests.list.any(func(r: Dictionary) -> bool: return r.kind == "beacon" and r.received_s >= 0.0 and w.distance_to_point(r.x, r.y) < 1500.0)


static func _beacon(w: SimWorld, q: SimRequests, r: Dictionary) -> void:
	var t := w.clock.time_s()
	if r.result != null or t < r.window.from_s:
		return
	if t <= r.window.to_s:
		if w.sensors.lamp and w.boat.surfaced() and w.distance_to_point(r.x, r.y) < BEACON_M * 1.5:
			r.looked_s += 1.0
			if r.looked_s == 1500.0:
				q.note(w, r, "At %s engines were heard to seaward, a good many of them, going slowly in." % q.clock_words(w))
		return
	var share: float = r.looked_s / BEACON_S
	if share > 0.1:
		q.settle(w, r, "The raiding force had our light for %d minutes." % roundi(r.looked_s / 60.0), 32.0 * clampf(share * 1.25, 0.0, 1.0))


static func _photograph(w: SimWorld, q: SimRequests, r: Dictionary) -> void:
	if r.looked_s >= PHOTOGRAPH_S or w.environment.daylight < 0.3 or w.distance_to_point(r.x, r.y) > minf(3700.0, w.environment.visibility_m) or w.boat.surfaced() or not q.eyes_on(w, r.x, r.y):
		return
	r.looked_s += 1.0
	if r.looked_s >= PHOTOGRAPH_S:
		q.note(w, r, "The beach was photographed through the periscope at %s." % q.clock_words(w))
		surveyed(w, q, r)


static func surveyed(w: SimWorld, q: SimRequests, r: Dictionary) -> void:
	var seen: bool = r.looked_s >= PHOTOGRAPH_S
	var sounded: bool = r.get("sounded", false)
	q.settle(w, r, "The beach was %s." % ("photographed and sounded" if seen and sounded else ("photographed" if seen else "sounded")), 12.0 * float(seen) + 18.0 * float(sounded) + 6.0 * float(seen and sounded))


## The charges have a delay on them, so the raiders are on the water when they go off.
static func _blast(w: SimWorld, q: SimRequests, r: Dictionary) -> void:
	r.blast_s = INF
	r.target.health = 0.0
	r.guard = 1.0
	r.alert_s = w.clock.time_s()
	w.signals.append({"at_s": w.clock.time_s() + w.rng.randf_range(90.0, 400.0), "from": "", "x": r.x, "y": r.y, "error_m": 2500.0})
	var gap := w.distance_to_point(r.target.x, r.target.y)
	if gap < 15000.0:
		var bearing := w.bearing_to_point(r.target.x, r.target.y)
		w.raise("shore_explosion", "warning", "An explosion ashore, bearing %03d." % (roundi(bearing) % 360), {"request": r.id, "bearing_deg": bearing, "range_m": gap})
	q.settle(w, r, "The %s was blown up." % r.target.name, 28.0)


## A signal has gone to base about a ship. Tells whether it was the one they had asked for.
static func reported(w: SimWorld, q: SimRequests, c: Dictionary) -> void:
	for r: Dictionary in q.list:
		if r.kind in ["report", "line"] and r.received_s >= 0.0 and String(c.ship).begins_with(r.wanted) and not "escort" in String(c.ship) and c.last_sight_s > 0.0:
			var sure: bool = c.identity >= 0.62
			var points := 32.0 if sure else 20.0
			if r.kind == "line":
				SimPatrolLine.reported(w, q, r, sure, "%s was reported at %s, steering %03d at %d knots." % [capital(r.ship_name) if sure else "A great ship", q.clock_words(w), roundi(c.course) % 360, roundi(c.speed)])
				continue
			if points > r.points:
				q.settle(w, r, "%s was reported at %s, steering %03d at %d knots." % [capital(r.ship_name) if sure else "A great ship", q.clock_words(w), roundi(c.course) % 360, roundi(c.speed)], points)


## What was hurt and not finished, once the patrol is over.
static func at_the_end(w: SimWorld, r: Dictionary) -> void:
	if r.kind in ["ship", "harbour", "line"] and not r.get("done", false):
		for s: SimShip in w.ships:
			if s.id.begins_with(r.wanted) and not "escort" in s.id and s.hurt_by_us():
				r.result = "%s was damaged." % capital(r.ship_name)
				r.points = maxf(r.points, 7.0)


# --- views ------------------------------------------------------------------

static func target_view(r: Dictionary) -> Variant:
	if not r.has("target"):
		return null
	var h: float = r.target.health
	return {"kind": r.target.kind, "name": r.target.name, "seen": r.target.seen, "state": null if not r.target.seen else ("destroyed" if h <= 0.0 else ("on fire" if h <= 0.55 else ("hit" if h < 1.0 else "whole")))}


static func scene_targets(q: SimRequests) -> Array:
	return q.list.filter(func(r: Dictionary) -> bool: return r.has("target")).map(func(r: Dictionary) -> Dictionary:
		return {"id": r.id, "kind": r.target.kind, "x_m": r.target.x, "y_m": r.target.y, "heading_deg": r.target.heading, "health": r.target.health})
