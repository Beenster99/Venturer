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
	if not _bring_back(w, 4500):
		return "they could not find her again: surfaced %s, depth %.1f, speed %.1f, %s, %.0f m off, %s" % [w.boat.surfaced(), w.boat.depth, w.boat.speed, w.flotsam.canoe(), w.distance_to_point(w.flotsam.canoe().get("x", 0.0), w.flotsam.canoe().get("y", 0.0)), w.requests.canoe]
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
	w.requests.settle(w, w.requests.request(found.ready), "Two agents put ashore.", 30.0)
	w.requests.party = {}
	w._finish("escaped", "Home safe", [])
	var back := c.come_home(w)
	var after: Array = c.snapshot().requests.filter(func(r: Dictionary) -> bool: return r.id == found.ready)
	return "" if back.requests.size() == 1 and (after.is_empty() or after[0].result != null and not after[0].aboard) else "the staff was not told: %s" % [back.requests]


# --- the later ones ---------------------------------------------------------

func _asked(kind: String, options: Dictionary = {}) -> SimWorld:
	var data: Dictionary = SimData.scenario("off_naples").duplicate(true)
	data.ships = []
	data.traffic = []
	for key in ["years", "aircraft"]:
		data.erase(key)
	data.boat.surfaced = true
	var one := {"id": "Q1", "kind": kind}
	one.merge(options, true)
	var w := SimWorld.create("off_naples", {"seed": 5, "strays": false, "date": "1943-01-20", "scenario_data": data, "requests": [one]})
	w.weather.climate = {}
	w.environment.sea_state = 1.0
	return w


func _put(w: SimWorld, x: float, y: float) -> void:
	w.boat.x = x
	w.boat.y = y
	w.boat.speed = 0.0
	w.command("telegraph", {"order": "stop"})


func test_every_kind_can_be_asked_and_saved() -> String:
	for kind: String in SimRequests.KINDS:
		var date := "1942-03-20"
		var w := SimWorld.create("vestfjord", {"seed": 8, "date": date, "requests": [{"id": "Q1", "kind": kind, "level": 5}]})
		if not SimErrands.table().has(kind) or w.requests.list.size() != 1:
			return "%s cannot be asked" % kind
		_run(w, 20.0)
		var again := SimWorld.from_save(bytes_to_var(var_to_bytes(w.save_state())))
		_run(w, 5.0)
		_run(again, 5.0)
		if str(again.snapshot(["requests"])) != str(w.snapshot(["requests"])):
			return "%s comes back different from a save" % kind
		if w.requests.list[0].text == "":
			return "%s says nothing" % kind
	return ""


func test_airmen_are_found_and_brought_aboard() -> String:
	var w := _asked("rescue")
	_run(w, 5.0)
	var o := w.flotsam.object(w.requests.list[0].raft)
	if Vector2(o.x - w.requests.list[0].place.x_m, o.y - w.requests.list[0].place.y_m).length() < 1.0:
		return "the position given is exact"
	o.people = 4
	o.who = "airmen"
	o.seen_s = 0.0
	_put(w, o.x + 30.0, o.y)
	if not w.command("pick_up", {"object": o.id}).ok:
		return "cannot be picked up"
	_run(w, 200.0)
	return "" if "4 of them alive" in str(w.requests.list[0].result) else str(w.requests.list[0].result)


func test_a_target_ashore_is_shelled() -> String:
	var w := _asked("shell")
	_run(w, 2.0)
	var r: Dictionary = w.requests.list[0]
	w.command("gun", {"man": true})
	if w.command("gun_target", {"contact": "Q1", "fire": true}).ok:
		return "the gun was laid on something nobody has seen"
	var out := deg_to_rad(w.terrain.coast().bearing_deg + 180.0)
	_put(w, r.target.x + sin(out) * 1500.0, r.target.y + cos(out) * 1500.0)
	w.clock.start_unix += 3600 * 12 - int(w.clock.time_of_day_h() * 3600.0)
	_run(w, 90.0)
	if not w.snapshot(["requests"]).requests.list[0].target.seen or not w.command("gun_target", {"contact": "Q1", "fire": true}).ok:
		return "not seen from 1500 m at noon"
	var before := w.tubes.gun_rounds
	_run(w, 1200.0)
	if r.target.health > 0.0:
		return "still there after %d rounds: %.2f" % [before - w.tubes.gun_rounds, r.target.health]
	return "" if "destroyed" in r.result and w.scene_state().shore_targets[0].health == 0.0 else "%s" % r.result


func test_a_light_is_shown_at_the_right_time_and_place() -> String:
	var w := _asked("beacon")
	_run(w, 2.0)
	var r: Dictionary = w.requests.list[0]
	w.clock.tick_count += int(r.window.from_s - w.clock.time_s()) * 5
	_run(w, 61.0)
	if w.environment.daylight > 0.1:
		return "it is daylight: %.2f at %.1f h" % [w.environment.daylight, w.clock.time_of_day_h()]
	_put(w, r.x, r.y)
	w.command("signal_lamp", {"on": true})
	_run(w, 1800.0)
	w.command("signal_lamp", {"on": false})
	_run(w, 1900.0)
	return "" if r.result != null and "30 minutes" in r.result and r.points > 15.0 and r.points < 25.0 else "%s %.1f" % [r.result, r.points]


func test_saboteurs_go_in_and_come_back() -> String:
	var w := _asked("raid")
	var r: Dictionary = w.requests.list[0]
	r.meets = ""
	r.guard = 0.0
	_off_the_beach(w, "")
	var types: Array = []
	w.event_raised.connect(func(e: Dictionary) -> void: types.append(e.type))
	for seed_value in 1:
		if not w.command("folboat_launch", {"request": "Q1"}).ok:
			return "they may not go"
	if not _bring_back(w, 12000):
		return "they did not come back: %s" % w.requests.canoe
	if not "shore_explosion" in types or not "blown up, and the men came back" in str(r.result):
		return "%s, exploded: %s, %s" % [r.result, "shore_explosion" in types, r.facts]
	return "" if w.command("folboat_launch", {"request": "Q1"}).ok == false else "they went twice"


func test_a_beach_is_surveyed_in_two_halves() -> String:
	var w := _asked("survey")
	var r: Dictionary = w.requests.list[0]
	r.guard = 0.0
	r.meets = ""
	_off_the_beach(w, "")
	w.command("folboat_launch", {"request": "Q1"})
	if not _bring_back(w, 7000) or r.result != "The beach was sounded.":
		return "sounding: %s" % r.result
	r.looked_s = SimErrands.PHOTOGRAPH_S
	SimErrands.surveyed(w, w.requests, r)
	return "" if r.result == "The beach was photographed and sounded." and r.points > 30.0 else "%s" % r.result


func test_a_great_ship_is_reported() -> String:
	var w := SimWorld.create("vestfjord", {"seed": 8, "date": "1942-03-20", "strays": false, "requests": [{"id": "Q1", "kind": "report", "level": 4, "real": true, "due_h": 1.5}]})
	_run(w, 5.0)
	if w.command("report_contact", {"contact": "A"}).ok:
		return "something nobody has seen was reported"
	w.ships.clear()
	w.traffic = w.traffic.filter(func(s: Dictionary) -> bool: return s.ships.any(func(q: Dictionary) -> bool: return "wanted" in q.id))
	_run(w, 900.0)
	var great: SimShip = null
	for s: SimShip in w.ships:
		if s.spec().type == "warship":
			great = s
	if great == null or w.ships.size() < 3:
		return "she did not come: %d ships" % w.ships.size()
	w.ships = [great]
	w.boat.x = great.x + 4000.0
	w.boat.y = great.y
	w.command("surface")
	w.environment.visibility_m = 15000.0
	for i in 40:
		_run(w, 5.0)
		for c: Dictionary in w.sensors.contacts:
			if c.last_sight_s > 0.0 and w.command("report_contact", {"contact": c.id}).ok:
				return "" if "reported at" in str(w.requests.list[0].result) else "base heard nothing: %s" % w.requests.list[0].result
	return "she was never seen"


func test_a_ship_at_anchor_is_sunk_there() -> String:
	var w := SimWorld.create("vestfjord", {"seed": 9, "date": "1942-03-20", "requests": [{"id": "Q1", "kind": "harbour", "level": 5}]})
	_run(w, 5.0)
	var great := w.ship("at anchor 0")
	if great == null:
		return "she is not there with this seed"
	if great.spec().type != "warship" or not great.anchored:
		return "%s, anchored %s" % [great.spec_id, great.anchored]
	great.alarm(w, 0.0, 0.0, 500.0)
	_run(w, 1500.0)
	if great.anchored:
		return "she waits to be attacked again"
	great.hurt(w, 1000.0, "torpedo")
	_run(w, 5400.0)
	return "" if "was sunk" in str(w.requests.list[0].result) else "%s" % w.requests.list[0].result


## Whatever is asked, the crew has time to look about before anybody can shoot at it.
func test_no_guard_starts_on_top_of_the_boat() -> String:
	var near := 0
	var all := 0
	for kind: String in ["look", "landing", "rescue", "shell", "raid", "harbour"]:
		for i in 12:
			var w := SimWorld.create(["off_norway", "off_naples"][i % 2], {"seed": i + 1, "date": "1942-10-10", "strays": false, "requests": [{"id": "Q1", "kind": kind, "level": 5}]})
			for s: SimShip in w.ships:
				if "guard" in s.id or s.id.begins_with("searching"):
					all += 1
					near += int(w.distance_to(s) < 10500.0)
	return "" if all > 20 and near <= all / 20 else "%d of %d guards start near" % [near, all]


## A search has to be made on the surface. Nobody who could shoot is in sight when it begins, and the traffic still comes.
func test_a_search_does_not_begin_in_sight_of_the_enemy() -> String:
	for area: String in ["first_contact", "off_norway", "off_naples"]:
		for i in 6:
			var asked := [{"id": "Q1", "kind": "rescue", "level": 1}]
			var w := SimWorld.create(area, {"seed": i + 1, "date": "1942-10-10", "strays": false, "requests": asked})
			var plain := SimWorld.create(area, {"seed": i + 1, "date": "1942-10-10", "strays": false, "requests": []})
			if w.ships.size() < plain.ships.size():
				return "somebody is missing"
			for s: SimShip in w.ships:
				if s.is_hunter() and w.distance_to(s) < 12000.0:
					return "%s %d: %s at %d m" % [area, i + 1, s.id, w.distance_to(s)]
	return ""


## The first dinghies lie well away from where a convoy is about to pass.
func test_an_easy_search_is_off_the_beaten_track() -> String:
	var near := 0
	for area: String in ["first_contact", "off_norway", "off_naples", "north_of_crete"]:
		for i in 8:
			var w := SimWorld.create(area, {"seed": i + 1, "date": "1941-10-20", "strays": false, "requests": [{"id": "Q1", "kind": "rescue", "level": 1}]})
			var r: Dictionary = w.requests.list[0]
			near += int(SimErrands._off_every_track(w, Vector2(r.x, r.y)) < 6000.0)
			if w.terrain.depth_m(r.x, r.y) < 35.0:
				return "%s %d: in shallow water" % [area, i + 1]
	return "" if near <= 3 else "%d of 32 lie in somebody's way" % near
