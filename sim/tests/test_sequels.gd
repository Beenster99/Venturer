extends RefCounted
## What a crew did, half did or left alone changes what it is asked next. And several boats can lie in wait for one ship.


func _campaign(options: Dictionary = {}) -> SimCampaign:
	return SimCampaign.create({"seed": 5, "date": "1942-10-01", "theatre": "norway"}.merged(options, true))


func _run(w: SimWorld, seconds: float) -> void:
	for i in int(seconds * 5.0):
		w.tick()


## A patrol for one request, with nobody else at sea.
func _patrol(c: SimCampaign, r: Dictionary) -> SimWorld:
	c.command("embark", {"request": r.id})
	c.command("sail", {"area": r.area})
	var w := SimWorld.create(c.patrol.area, c.patrol_options().merged({"strays": false}))
	w.ships.clear()
	w.traffic.clear()
	w.air.setup(w, {})
	_run(w, 1.0)
	return w


func test_a_campaign_goes_back_to_the_same_coast() -> String:
	var a := SimTerrain.create("off_norway", SimTerrain.seed_for([5, "off_norway", "land"], 1))
	var b := SimTerrain.create("off_norway", SimTerrain.seed_for([5, "off_norway", "land"], 9))
	var other := SimTerrain.create("off_norway", SimTerrain.seed_for([6, "off_norway", "land"], 1))
	var differs := false
	for i in 200:
		var at := a.coast().place(i * 80.0 - 8000.0, -3000.0 + i * 20.0)
		if a.depth_m(at.x, at.y) != b.depth_m(at.x, at.y) or a.land_m(at.x, at.y) != b.land_m(at.x, at.y):
			return "the coast moved between two patrols"
		differs = differs or a.depth_m(at.x, at.y) != other.depth_m(at.x, at.y)
	if not differs:
		return "two campaigns have the same coast"
	return "" if SimTerrain.seed_for([5, "x"], 1) < 1 << 53 else "the seed is too large for a plain number"


func test_agents_are_fetched_from_the_beach_they_were_landed_on() -> String:
	var c := _campaign()
	c.requests.clear()
	SimStaff._ask(c, "off_norway", "landing", [c.day, c.day + 20], {"people": 2})
	var r: Dictionary = c.requests[-1]
	var w := _patrol(c, r)
	var there := w.requests.request(r.id)
	there.meets = "friends"
	w.requests.settle(w, there, "Two agents put ashore.", 30.0)
	var at := Vector2(there.x, there.y)
	w._finish("escaped", "Home safe", [])
	c.come_home(w)
	# The table has more than one turn to give the story. This is the one looked at here.
	c.following.clear()
	c.stories.clear()
	for f: Dictionary in SimData.record("sea", "requests").follows.landing.done:
		if f.kind != "fetch":
			c.stories.append(f.why)
	var more := {}
	for i in 40:
		r.id = "Q%d" % (900 + i)
		SimSequels._follow(c, r, "done", {"spot": [at.x, at.y]})
		if not c.following.is_empty():
			more = c.following[0]
			break
	if more.is_empty() or more.kind != "fetch":
		return "nothing came of it: %s" % more
	c.requests.clear()
	c.asked_last.clear()
	for i in 60:
		if c.requests.any(func(q: Dictionary) -> bool: return q.after == r.id):
			break
		c.command("wait", {"days": 1})
	var found := c.requests.filter(func(q: Dictionary) -> bool: return q.after == r.id)
	if found.is_empty() or not "The agents you landed" in found[0].text:
		return "they were not heard from again"
	while c.day + c.passage_days("off_norway") < found[0].days[0]:
		c.command("wait", {"days": 1})
	w = _patrol(c, found[0])
	there = w.requests.request(found[0].id)
	return "" if not there.is_empty() and Vector2(there.x, there.y).distance_to(at) < 1.0 and there.people == 2 else "it was another beach"


## Every turn in the table can happen and reads as a finished text.
func test_every_turn_can_be_told() -> String:
	var words := {"landing": ["done", "alone", "not_done", "left", "caught"], "fetch": ["done", "left", "not_done"], "look": ["seen", "empty", "not_done"], "rescue": ["done", "not_done"], "uboat": ["done", "not_done"],
		"ship": ["done", "hurt", "not_done", "not_there"], "shell": ["done", "half", "not_done"], "beacon": ["done", "not_done"], "survey": ["done", "photographed", "sounded", "left", "not_done"],
		"raid": ["done", "left", "not_done"], "report": ["done", "not_done"], "line": ["done", "hurt", "seen", "not_done"], "harbour": ["done", "hurt", "gone", "seen", "not_done"]}
	var follows: Dictionary = SimData.record("sea", "requests").follows
	for kind: String in follows:
		for word: String in follows[kind]:
			if word != "left_alone" and not word in words[kind]:
				return "nothing can end as %s %s" % [kind, word]
			for f: Dictionary in follows[kind][word]:
				if f.kind == kind:
					return "%s is followed by itself" % kind
				var c := _campaign({"date": "1942-12-01"})
				c.command("debug_level", {"level": 1.0})
				for other: Dictionary in follows[kind][word]:
					if other.why != f.why:
						c.stories.append(other.why)
				for i in 60:
					SimSequels._follow(c, {"id": "Q%d" % i, "kind": kind, "area": "off_norway"}, word, {"ship": "admiral_hipper", "spot": [1.0, 2.0], "target": "store"})
					if not c.following.is_empty():
						break
				if c.following.is_empty():
					return "%s %s never leads to %s" % [kind, word, f.kind]
				var next: Dictionary = c.following[0]
				c.requests.clear()
				SimStaff._ask(c, next.area, next.kind, [c.day, c.day + 5], next)
				var text: String = c.requests[-1].text
				if "{" in text or "  " in text or not text.begins_with(next.why) or not text.ends_with(".") or text.length() < next.why.length() + 40:
					return text
	return ""


func test_no_work_comes_twice_running_unless_the_crew_asks() -> String:
	for theatre: String in ["norway", "mediterranean"]:
		var c := _campaign({"theatre": theatre, "date": "1941-06-01"})
		c.command("debug_level", {"level": 0.6})
		var asked: Array = []
		c.event_raised.connect(func(e: Dictionary) -> void:
			if e.type == "request_received" and e.theatre == theatre:
				asked.append(SimStaff.find(c, e.request).kind))
		for i in 200:
			c.command("wait", {"days": 2})
		for i in range(1, asked.size()):
			if asked[i] == asked[i - 1]:
				return "%s twice running in the %s" % [asked[i], theatre]
		if asked.size() < 25:
			return "only %d requests in %s" % [asked.size(), theatre]
	return ""


func test_the_crew_can_ask_for_work() -> String:
	var c := _campaign()
	if c.command("volunteer", {"kind": "harbour"}).ok or c.command("volunteer", {"kind": "tea"}).ok:
		return "a new crew was promised the hardest work"
	c.asked_last.norway = "landing"
	if not c.command("volunteer", {"kind": "landing"}).ok or c.snapshot().volunteered != "landing":
		return "the staff would not listen"
	for i in 40:
		c.command("wait", {"days": 1})
		if c.volunteered == "":
			return "" if c.requests.any(func(r: Dictionary) -> bool: return r.kind == "landing" and r.dated == c.date()) else "something else came"
	return "nothing came in forty days"


func test_a_new_level_soon_brings_its_own_work() -> String:
	var c := _campaign()
	c.command("debug_level", {"level": 0.4})
	for i in 50:
		c.command("wait", {"days": 1})
	for kind: String in ["fetch", "ship", "shell", "beacon", "survey"]:
		if c.asked_times.get(kind, 0) == 0:
			return "%s was not asked in fifty days" % kind
	return ""


func test_a_stirred_coast_is_watched() -> String:
	var c := _campaign()
	c.watched.off_norway = 0.8
	SimStaff._ask(c, "off_norway", "landing", [c.day, c.day + 9], {})
	if not "on the alert" in c.requests[-1].text:
		return "nobody says so"
	c.command("wait", {"days": 60})
	return "" if c.watched.get("off_norway", 0.0) < 0.3 else "it never calms down"


# --- several boats ----------------------------------------------------------

func test_base_says_so_when_a_ship_has_not_sailed() -> String:
	var w := _line({"real": false, "due_h": 0.5})
	w.traffic.clear()
	w.command("periscope_depth")
	_run(w, 11200.0)
	return "" if w.wireless.received.any(func(m: Dictionary) -> bool: return "has not sailed" in m.text) else "the boats were left waiting"


func _line(options: Dictionary = {}) -> SimWorld:
	var asked := {"id": "Q1", "kind": "line", "due_h": 2.0, "real": true, "ship": "admiral_hipper", "level": 5}
	asked.merge(options, true)
	var w := SimWorld.create("off_norway", {"seed": 3, "date": "1942-10-10", "strays": false, "requests": [asked]})
	w.ships.clear()
	w.traffic = w.traffic.filter(func(s: Dictionary) -> bool: return s.ships[0].id.begins_with("wanted"))
	w.air.setup(w, {})
	return w


func test_three_boats_wait_for_one_ship() -> String:
	var w := _line()
	_run(w, 3.0)
	var r: Dictionary = w.snapshot().requests.list[0]
	if r.friends.size() != 2 or r.friends[0].name == r.friends[1].name or not r.friends[0].name in r.text:
		return str(r)
	# Whatever the first boat has to say is heard, unless we are too deep for it.
	w.requests.list[0].news = [{"at_s": 10.0, "who": "Umber", "text": "Nothing yet.", "place": null}]
	w.command("depth", {"depth_m": 45.0})
	_run(w, 400.0)
	if w.wireless.received.any(func(m: Dictionary) -> bool: return m.text == "Nothing yet."):
		return "a signal was heard at 45 metres"
	w.command("periscope_depth")
	_run(w, 500.0)
	return "" if w.wireless.received.any(func(m: Dictionary) -> bool: return m.text == "Nothing yet.") else "the signal was lost"


## What we sent and what we did are worth something, and what others sank is not ours.
func test_the_last_boat_does_better_when_told() -> String:
	var sunk := {true: 0, false: 0}
	for told: bool in [true, false]:
		for i in 60:
			var w := _line()
			_run(w, 1.0)
			w.rng.seed = 100 + i
			var r: Dictionary = w.requests.list[0]
			w._add_ship({"id": "wanted Q1  1", "ship": "admiral_hipper", "bearing_deg": 215.0, "range_m": 30000.0, "course_deg": 215.0, "speed_kn": 20.0})
			r.last_s = 5000.0
			if told:
				SimPatrolLine.reported(w, w.requests, r, true, "She was reported.")
			SimPatrolLine._last_boat(w, w.requests, r, w.ships[-1])
			if w.ships[-1].sunk or w.ships[-1].health < 1.0:
				sunk[told] += 1
				if w._achievements().any(func(a: Dictionary) -> bool: return a.text.begins_with("Sank") or a.text.begins_with("Damaged")):
					return "we were given a ship that others hit"
				if (r.points > 0.0) != told:
					return "%s points for a crew that %s" % [r.points, "told them" if told else "said nothing"]
	return "" if sunk[true] > sunk[false] * 1.8 and sunk[false] > 0 else str(sunk)


func test_a_line_is_saved_and_reported() -> String:
	var w := _line()
	_run(w, 1.0)
	w._add_ship({"id": "wanted Q1  1", "ship": "admiral_hipper", "bearing_deg": 30.0, "range_m": 9000.0, "course_deg": 215.0, "speed_kn": 20.0})
	SimErrands.reported(w, w.requests, {"ship": "wanted Q1  1", "last_sight_s": 1.0, "identity": 0.9, "course": 215.0, "speed": 20.0})
	var again := SimWorld.from_save(bytes_to_var(var_to_bytes(w.save_state())))
	var r: Dictionary = again.requests.list[0]
	return "" if r.reported_s >= 0.0 and r.points == 14.0 and r.friends.size() == 2 and "reported" in r.result else str(r)


func test_a_ship_hit_before_is_lame_and_not_our_doing() -> String:
	var w := _line({"hurt": true})
	for i in 200:
		_run(w, 30.0)
		var her := SimPatrolLine.ship(w, w.requests.list[0])
		if her != null:
			return "" if her.health < 0.7 and her.top_speed() < 25.0 and not her.hurt_by_us() else "%s %s" % [her.health, her.top_speed()]
	return "she never came"


func test_a_ship_at_anchor_may_raise_steam_and_go() -> String:
	var w := SimWorld.create("off_norway", {"seed": 4, "date": "1942-10-10", "strays": false, "requests": [{"id": "Q1", "kind": "harbour", "level": 5, "ship": "admiral_hipper", "sure": 1.0}]})
	_run(w, 1.0)
	var r: Dictionary = w.requests.list[0]
	var her := SimPatrolLine.ship(w, r)
	r.sails_s = 1900.0
	var out := deg_to_rad(w.terrain.coast().bearing_deg + 180.0)
	w.boat.x = r.x + sin(out) * 6000.0
	w.boat.y = r.y + cos(out) * 6000.0
	w.command("surface")
	_run(w, 300.0)
	if not r.facts.any(func(f: String) -> bool: return "Smoke" in f):
		return "no smoke was seen"
	_run(w, 2600.0)
	if her.anchored or her.speed < 5.0:
		return "she did not go"
	return "" if SimSequels.how_it_went(w, r) in ["gone", "seen"] else SimSequels.how_it_went(w, r)
