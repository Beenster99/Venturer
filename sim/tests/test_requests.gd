extends RefCounted
## Requests can be done, half done, done otherwise or ignored, and what waits on the beach is not known beforehand.


func _world(kind: String, options: Dictionary = {}) -> SimWorld:
	var w := SimWorld.create(options.get("area", "off_naples"), {"seed": options.get("seed", 2), "date": "1942-10-10", "strays": false, "requests": [{"id": "Q1", "kind": kind, "people": 2, "due_h": 2.0, "real": true}]})
	if options.get("empty", true):
		w.ships = w.ships.filter(func(s: SimShip) -> bool: return s.anchored)
		w.traffic.clear()
		w.air.setup(w, {})
	return w


func _run(w: SimWorld, seconds: float) -> void:
	for i in int(seconds * 5.0):
		w.tick()


## Puts the boat on the surface, stopped, a mile off the beach on a dark night.
func _off_the_beach(w: SimWorld, meets: String) -> Dictionary:
	_run(w, 1.0)
	var r: Dictionary = w.requests.list[0]
	r.meets = meets
	r.guard = 0.0
	if meets == "friends":
		r.shows = r.letter
	w.clock.start_unix += 9 * 3600
	w._sunlight()
	w.environment.sea_state = 1.0
	w.weather.climate = {}
	var way := deg_to_rad(w.terrain.coast().bearing_deg + 180.0)
	w.boat.x = r.x + sin(way) * 1300.0
	w.boat.y = r.y + cos(way) * 1300.0
	w.boat.speed = 0.0
	w.command("surface")
	_run(w, 240.0)
	w.command("telegraph", {"order": "stop"})
	_run(w, 120.0)
	return r


func _bring_back(w: SimWorld, most_s: int) -> bool:
	for i in most_s:
		_run(w, 1.0)
		for o: Dictionary in w.snapshot(["sea"]).sea.objects:
			if o.kind == "folboat" and o.alongside and w.requests.canoe.get("state", "") == "returning" and w.flotsam.picking == "":
				w.command("pick_up", {"object": o.id})
		if w.requests.canoe.is_empty() and w.requests.preparing == "":
			return true
	return false


func test_two_agents_are_landed() -> String:
	var w := _world("landing")
	var seen: Array = []
	w.event_raised.connect(func(e: Dictionary) -> void:
		if e.type in ["shore_light", "folboat", "request_received"]:
			seen.append(e.type + e.get("state", "")))
	if w.command("folboat_launch", {"request": "Q1"}).ok:
		return "a folboat was launched under water"
	var r := _off_the_beach(w, "friends")
	if w.snapshot(["requests"]).requests.party == null:
		return "nobody is aboard"
	var said := w.command("folboat_launch", {"request": "Q1"})
	if not said.ok:
		return said.reason
	if not _bring_back(w, 6000):
		return "the folboat did not come back: %s" % [w.requests.canoe]
	var view: Dictionary = w.snapshot(["requests"]).requests
	if view.party != null or view.list[0].result == null:
		return "not landed: %s" % [view]
	if not ["request_received", "shore_light", "folboataway", "folboataboard"].all(func(t: String) -> bool: return t in seen):
		return "events %s" % [seen]
	w.command("end_patrol")
	return "" if w.outcome.achievements.any(func(a: Dictionary) -> bool: return a.points == 30.0) else "the landing counted for nothing"


func test_nobody_and_enemies_on_the_beach() -> String:
	var w := _world("fetch")
	_off_the_beach(w, "nobody")
	w.command("folboat_launch", {"request": "Q1"})
	if not _bring_back(w, 6000):
		return "the folboat did not come back"
	if w.requests.list[0].result != null:
		return "brought off people who were not there"
	w = _world("landing")
	_off_the_beach(w, "enemy")
	w.command("folboat_launch", {"request": "Q1"})
	if _bring_back(w, 6000) or w.requests.canoe.state != "lost":
		return "the enemy let them go"
	return "" if w.outcome.is_empty() and w.command("end_patrol").ok else "the patrol could not go on"


## The boat may leave them and come back, or not come back.
func test_the_folboat_waits_for_a_boat_that_dived() -> String:
	var w := _world("landing")
	_off_the_beach(w, "friends")
	w.command("folboat_launch", {"request": "Q1"})
	_run(w, 300.0)
	w.command("dive")
	_run(w, 120.0)
	w.command("telegraph", {"order": "stop"})  # or she would run ashore in that time
	_run(w, 4080.0)
	if w.requests.canoe.is_empty() or w.requests.canoe.state != "returning":
		return "they did not wait: %s" % [w.requests.canoe]
	w.command("surface")
	_run(w, 200.0)
	w.command("telegraph", {"order": "stop"})
	w.command("signal_lamp", {"on": true})  # they are a mile or so off by now, and cannot see her without
	if not _bring_back(w, 3000):
		return "they could not find her again: %.0f m off, %s" % [w.distance_to_point(w.flotsam.canoe().get("x", 0.0), w.flotsam.canoe().get("y", 0.0)), w.requests.canoe]
	w = _world("landing")
	_off_the_beach(w, "friends")
	w.command("folboat_launch", {"request": "Q1"})
	_run(w, 300.0)
	if not w.command("end_patrol").ok:
		return "the crew may not leave"
	return "" if w.outcome.achievements.any(func(a: Dictionary) -> bool: return a.points < 0.0) else "leaving them behind counted for nothing"


func test_ignoring_a_request_costs_nothing() -> String:
	for kind: String in ["landing", "look", "uboat"]:
		var w := _world(kind)
		_run(w, 30.0)
		w.command("end_patrol")
		if w.outcome.achievements.size() != 1 or w.outcome.result != "escaped" or w.snapshot(["requests"]).requests.list[0].result != null:
			return "%s: %s" % [kind, w.outcome.achievements]
	return ""


func test_an_anchorage_is_reported_as_it_is_seen() -> String:
	var w := _world("look")
	_run(w, 1.0)
	var r: Dictionary = w.requests.list[0]
	var there := w.ships.filter(func(s: SimShip) -> bool: return s.anchored)
	if there.is_empty():
		return "nothing lies there with this seed"
	var way := deg_to_rad(w.terrain.coast().bearing_deg + 180.0)
	w.boat.x = r.x + sin(way) * 3000.0
	w.boat.y = r.y + cos(way) * 3000.0
	w.environment.visibility_m = 15000.0
	w.weather.climate = {}
	w.assist.periscope = false
	w.command("periscope", {"raise": "search"})
	for i in 240:
		w.sensors.scope_wanted_bearing = w.bearing_to(there[int(i / 30.0) % there.size()])
		w.sensors.scope_bearing = w.sensors.scope_wanted_bearing
		if i % 10 == 9:
			w.command("observe")
		_run(w, 1.0)
	if r.result == null or r.told.is_empty():
		return "saw nothing: %.0f s, %s" % [r.looked_s, r.facts]
	if there.any(func(s: SimShip) -> bool: return s.speed > 0.1):
		return "a ship at anchor is under way"
	there[0].alarm(w, w.boat.x, w.boat.y, 300.0)
	_run(w, 30.0)
	return "" if w.scene_state().anchorage != null and there[0].anchored else "she slipped at once"


## The U-boat that is expected is a real one, on her way.
func test_an_expected_uboat_comes() -> String:
	var w := _world("uboat", {"empty": false, "area": "off_lister"})
	_run(w, 3600.0)
	return "" if w.ships.any(func(s: SimShip) -> bool: return s is SimUboat and s.id.begins_with("expected")) else "she never sailed"


func test_nobody_is_sent_where_the_night_is_light() -> String:
	var data := SimData.scenario("vestfjord")
	if SimRequests.possible("landing", data, "1942-06-15") or not SimRequests.possible("landing", data, "1942-12-15") or not SimRequests.possible("look", data, "1942-06-15"):
		return "dark hours %.1f and %.1f" % [SimRequests.dark_hours(67.4, "1942-06-15"), SimRequests.dark_hours(67.4, "1942-12-15")]
	return "" if not SimRequests.possible("landing", SimData.scenario("first_contact"), "1942-01-15") else "a landing with no coast"


func test_a_patrol_with_a_request_is_saved() -> String:
	var w := _world("landing")
	_off_the_beach(w, "friends")
	w.command("folboat_launch", {"request": "Q1"})
	_run(w, 900.0)
	var twin := SimWorld.from_save(bytes_to_var(var_to_bytes(w.save_state())))
	_run(w, 1500.0)
	_run(twin, 1500.0)
	return "" if hash(w.save_state()) == hash(twin.save_state()) and not w.requests.canoe.is_empty() else "the resumed patrol went another way"


func test_the_staff_asks_and_the_crew_does_as_it_likes() -> String:
	var c := SimCampaign.create({"seed": 1, "date": "1942-02-01", "theatre": "norway"})
	var found := {}
	for i in 90:
		c.command("wait", {"days": 1})
		for r: Dictionary in c.snapshot().requests:
			found[r.kind] = true
			if r.kind == "landing" and r.area == "off_norway" and not found.has("ready") and not r.passed and c.day_of(r.window[0]) <= c.day + c.passage_days(r.area):
				found.ready = r.id
		if found.has("ready"):
			break
	if not found.has("ready"):
		return "no landing was asked for in %s" % [found]
	if c.command("disembark").ok or not c.command("embark", {"request": found.ready}).ok or c.command("embark", {"request": found.ready}).ok:
		return "the party came aboard wrongly"
	if not c.command("disembark").ok or not c.command("embark", {"request": found.ready}).ok:
		return "the party would not leave and come back"
	c.command("sail", {"area": "off_norway"})
	var w := SimWorld.create(c.patrol.area, c.patrol_options())
	if w.requests.party.get("request", "") != found.ready:
		return "they are not aboard at sea"
	_run(w, 5.0)
	w.requests._settle(w, w.requests.request(found.ready), "Two agents put ashore.", 30.0)
	w.requests.party = {}
	w._finish("escaped", "Home safe", [])
	var back := c.come_home(w)
	var after: Array = c.snapshot().requests.filter(func(r: Dictionary) -> bool: return r.id == found.ready)
	return "" if back.requests.size() == 1 and (after.is_empty() or after[0].result != null and not after[0].aboard) else "the staff was not told: %s" % [back.requests]
