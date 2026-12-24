extends RefCounted
## The war between patrols: dates, reports that can be wrong, and what carries over.


func _campaign(options: Dictionary = {}) -> SimCampaign:
	return SimCampaign.create({"seed": 5}.merged(options, true))


func _home(c: SimCampaign, area: String, change := Callable()) -> Dictionary:
	var sailed := c.command("sail", {"area": area})
	if not sailed.ok:
		return {"refused": sailed.reason}
	var w := SimWorld.create(c.patrol.area, c.patrol_options())
	for i in 50:
		w.tick()
	if change.is_valid():
		change.call(w)
	if w.outcome.is_empty():
		w._finish("escaped", "Home safe", [])
	return c.come_home(w)


func test_the_view_has_every_field() -> String:
	var c := _campaign()
	var view := c.snapshot()
	for key: String in ["date", "day", "state", "theatre", "port", "theatres", "areas", "reports", "boat", "boats", "refits", "crew", "depot", "next_delivery", "standing", "patrol", "log"]:
		if not view.has(key):
			return "no %s" % key
	if view.date != "1940-07-01" or view.state != "in_port" or view.areas.size() < 7 or view.boats.size() != 8:
		return "a strange beginning: %s, %s, %d areas, %d boats" % [view.date, view.state, view.areas.size(), view.boats.size()]
	for a: Dictionary in view.areas:
		if a.open != (a.closed_reason == "") or (a.open and a.known.is_empty()) or a.passage_days < 1 or a.passage_days > 14 or a.dark_h < 0.0 or a.dark_h > 24.0:
			return "area %s" % a
	if not view.areas.any(func(a: Dictionary) -> bool: return a.open and a.theatre == "norway") or not view.areas.any(func(a: Dictionary) -> bool: return a.open and a.theatre == "mediterranean"):
		return "a theatre is shut"
	return "" if view.boats.filter(func(b: Dictionary) -> bool: return b.state == "ready").size() == 3 else "T and U class boats should be to hand"


func test_time_moves_and_the_war_ends() -> String:
	var c := _campaign()
	var events := {}
	c.event_raised.connect(func(e: Dictionary) -> void: events[e.type] = events.get(e.type, 0) + 1)
	for i in 40:
		c.command("wait", {"days": 60})
	if c.state != "over" or c.date() != SimCampaign.LAST_DAY or c.command("wait", {"days": 1}).ok:
		return "it is %s and the war is %s" % [c.date(), c.state]
	if events.get("war_over", 0) != 1 or events.get("enemy_change", 0) < 12 or events.get("boat_available", 0) < 2 or events.get("report_received", 0) < 100:
		return "events %s" % events
	return ""


func test_reports_are_sometimes_wrong_and_grades_mean_something() -> String:
	var tally := {}
	var right := 0
	var all := 0
	for seed_value in range(1, 7):
		var c := _campaign({"seed": seed_value})
		var plans := {}
		for i in 500:
			c.command("wait", {"days": 1})
			for p: Dictionary in c.intelligence.plans:
				plans[p.id] = p
			for r: Dictionary in c.intelligence.reports:
				if r.dated == c.date():
					var true_one := plans.values().any(func(p: Dictionary) -> bool: return p.area == r.area and p.kind == r.kind and p.day >= r.days[0] and p.day <= r.days[1])
					var t: Array = tally.get_or_add(r.grade.left(1), [0, 0])
					t[0] += int(true_one)
					t[1] += 1
					right += int(true_one)
					all += 1
	var share := float(right) / all
	if share < 0.5 or share > 0.85:
		return "%.2f of %d reports are right" % [share, all]
	var a: float = float(tally.A[0]) / tally.A[1]
	var d: float = float(tally.D[0]) / tally.D[1]
	return "" if a > 0.85 and a < 1.0 and d < 0.6 and a - d > 0.3 else "by source: %s" % tally


func test_a_planned_ship_really_passes() -> String:
	var c := _campaign({"date": "1942-04-01", "theatre": "norway"})
	var days := c.passage_days("off_norway")
	c.intelligence.plans = [{"id": 900, "area": "off_norway", "kind": "warship", "day": days, "hour": 13.0, "lane": "north", "column": [["prinz_eugen", 1]], "screen": [["z_1936a", 1]], "speed_kn": [17, 20], "told": 2}]
	c.command("sail", {"area": "off_norway"})
	var w := SimWorld.create(c.patrol.area, c.patrol_options())
	for i in 5 * 3600 * 4:
		w.tick()
		if w.ships.any(func(s: SimShip) -> bool: return s.id.begins_with("planned 900")):
			return "" if absf(w.clock.time_s() / 3600.0 - 2.75) < 0.1 else "she came at %.1f h" % (w.clock.time_s() / 3600.0)
	return "she never came"


func test_damage_torpedoes_and_experience_carry_over() -> String:
	var c := _campaign()
	var before: float = c.crew.engines
	var back := _home(c, "first_contact", func(w: SimWorld) -> void:
		w.boat.hull = 0.7
		w.boat.equipment.gyro.condition = 0.4
		w.boat.compartments.messes.leak = 0.02
		w.command("tube_ready", {"tube": 1, "ready": true})
		w.fire_tube(1)
		w.tubes.tube(1).state = "ready"
		w.fire_tube(1))
	var b: Dictionary = c.snapshot().boat
	if b.hull > 0.71 or b.repair_days < 14 or not "messes" in b.leaks or back.torpedoes_fired != 1:
		return "she came home as %s" % b
	if c.crew.engines <= before or c.log.size() != 1 or c.date() != back.date or back.date <= back.sailed:
		return "the patrol left no mark"
	var again := c.command("sail", {"area": "first_contact"})
	if not again.ok:
		return "a damaged boat may sail if her crew wants to: %s" % again.reason
	var w := SimWorld.create(c.patrol.area, c.patrol_options())
	if w.boat.hull > 0.71 or w.boat.equipment.gyro.condition > 0.41 or w.boat.compartments.messes.leak <= 0.0 or absf(w.skills.engines - (c.crew.engines - c.tired * 0.25)) > 0.001:
		return "the sea mended her"
	w._finish("escaped", "Home safe", [])
	c.come_home(w)
	c.command("wait", {"days": b.repair_days})
	return "" if c.snapshot().boat.repair_days == 0 else "still broken after %d days" % b.repair_days


func test_losing_the_boat_is_not_the_end() -> String:
	var c := _campaign()
	c.crew.handling = 0.9
	var was: String = c.boat_id
	var back := _home(c, "off_naples", func(w: SimWorld) -> void: w.boat._lose(w, "Test."); w._judge())
	if not back.lost or c.state != "in_port" or c.snapshot().boat != null or c.crew.handling > 0.6:
		return "after losing her: %s" % back
	if c.command("sail", {"area": "off_naples"}).ok or c.command("take_boat", {"boat": was}).ok:
		return "sailed in a lost boat"
	var ready: Array = c.snapshot().boats.filter(func(b: Dictionary) -> bool: return b.state == "ready")
	if ready.is_empty() or not c.command("take_boat", {"boat": ready[0].id}).ok:
		return "no other boat"
	c.command("wait", {"days": 60})
	c.command("wait", {"days": 60})
	return "" if c.boats.size() == 8 and not c.boats.any(func(b: Dictionary) -> bool: return b.lost) else "she was never replaced"


func test_every_refit_works_at_sea() -> String:
	var refits := SimData.record("campaign", "refits")
	for class_id: String in ["t_class", "s_class", "u_class", "v_class"]:
		for id: String in refits:
			if not class_id in refits[id].boats:
				continue
			if refits[id].gains.is_empty() or refits[id].costs.is_empty():
				return "%s has no price" % id
			var c := _campaign({"date": "1944-02-01"})
			c.standing = 60.0
			var boat: Dictionary = c.boats.filter(func(b: Dictionary) -> bool: return b.class_id == class_id and b.id != c.boat_id)[0]
			c.command("take_boat", {"boat": boat.id})
			var fitted := c.command("refit", {"refit": id})
			if not fitted.ok or c.command("sail", {"area": "gulf_of_genoa"}).ok:
				return "%s for %s: %s" % [id, class_id, fitted.reason]
			c.command("wait", {"days": 40})
			c.command("sail", {"area": "gulf_of_genoa"})
			var w := SimWorld.create(c.patrol.area, c.patrol_options())
			for i in 100:
				w.tick()
			w.snapshot()
			if w.boat.spec().hash() == SimData.boat(class_id).hash() or w.tubes.loaded_tubes().size() != w.boat.spec().tubes.size():
				return "%s changes nothing in a %s" % [id, class_id]
			var other := SimWorld.from_save(w.save_state())
			if other.boat.spec().hash() != w.boat.spec().hash() or other.tubes.aboard() != w.tubes.aboard():
				return "%s is lost in a save" % id
	return ""


func test_radar_finds_ships_and_can_be_heard() -> String:
	var sail := func(date: String, on: bool) -> SimWorld:
		var w := SimWorld.create("off_norway", {"strays": false, "seed": 3, "date": date, "boat": "t_class", "campaign": {"fit": {"name": "Test", "refits": ["radar_291w"]}, "hull": 1.0, "equipment": {}, "leaks": {}, "torpedoes": {}, "gun_rounds": 9}})
		w.ships.clear()
		w.traffic.clear()
		w.environment.daylight = 0.0
		w.environment.moon = 0.0
		w._add_ship({"id": "m", "ship": "m35", "bearing_deg": 0.0, "range_m": 4400.0, "course_deg": 0.0, "speed_kn": 0.5})
		w.command("surface")
		for i in 5 * 240:
			w.tick()
		w.sensors.contacts.clear()
		w.command("radar", {"on": on})
		return w
	var w: SimWorld = sail.call("1942-07-14", true)
	for i in 5 * 60:
		w.tick()
	if not w.sensors.contacts.any(func(c: Dictionary) -> bool: return "radar" in c.sources) or w.snapshot(["systems"]).systems.radar.on != true:
		return "nothing on the radar"
	w.ships[0].alert = 0.0
	for i in 4000:
		w.sensors._work_radar(w)
	var heard := int(w.ships[0].alert > 0.3)
	var later: SimWorld = sail.call("1944-07-14", true)
	later.ships[0].alert = 0.0
	for i in 4000:
		later.sensors._work_radar(later)
	return "" if heard == 0 and later.ships[0].alert > 0.3 else "heard in 1942: %d, in 1944: %s" % [heard, later.ships[0].alert]


func test_choosing_torpedoes() -> String:
	var c := _campaign()
	var room: Dictionary = c.snapshot().boat.torpedo_room
	if room.inside != 12 or room.outside != 4:
		return "room for %s" % room
	if c.command("load", {"torpedoes": {"mk4": 13}}).ok or c.command("load", {"torpedoes": {"mk8_2star": 999}}).ok or c.command("load", {"torpedoes": {"soup": 1}}).ok:
		return "she took an impossible load"
	var total := func() -> int:
		var sum := 0
		for load: Dictionary in [c.depots[c.theatre], c.boat().torpedoes]:
			for id: String in load:
				sum += int(load[id])
		return sum
	var before: int = total.call()
	if not c.command("load", {"torpedoes": {"mk4": 9, "mk8_star_e": 4}}).ok or total.call() != before:
		return "torpedoes came from nowhere"
	c.command("sail", {"area": "off_naples"})
	var w := SimWorld.create(c.patrol.area, c.patrol_options())
	if w.tubes.aboard() != {"mk4": 9, "mk8_star_e": 4} or w.tubes.reloads != 3:
		return "aboard: %s" % w.tubes.aboard()
	return "" if w.fire_control._kind(w).id == "mk4" else "the angle is for another torpedo"


func test_a_campaign_survives_saving() -> String:
	var a := _campaign()
	_home(a, "off_naples")
	a.command("wait", {"days": 9})
	var b := SimCampaign.from_save(bytes_to_var(var_to_bytes(a.save_state())))
	for c: SimCampaign in [a, b]:
		c.command("wait", {"days": 40})
		c.command("sail", {"area": "off_naples"})
	if a.snapshot().hash() != b.snapshot().hash() or a.patrol_options().hash() != b.patrol_options().hash():
		return "they part ways"
	return "" if SimCampaign.from_save({"format": 99}) == null else "read a save it cannot know"


func test_orders_that_cannot_be() -> String:
	var c := _campaign()
	for order: Array in [["sail", {"area": "off_norway"}], ["sail", {"area": "training"}], ["sail", {"area": "gulf_of_genoa"}], ["sail", {}], ["wait", {"days": 0}], ["wait", {"days": "x"}],
			["take_boat", {"boat": "s_class_1"}], ["refit", {"refit": "radar_291w"}], ["refit", {"refit": "four_inch_gun"}], ["unfit", {"refit": "oerlikon"}], ["nonsense", {}]]:
		var r := c.command(order[0], order[1])
		if r.ok or r.reason == "":
			return "%s was carried out" % [order]
	c.command("move", {"theatre": "norway"})
	return "" if c.theatre == "norway" and c.command("sail", {"area": "off_norway"}).ok else "she did not move"


func test_a_ship_going_down_counts_when_we_leave() -> String:
	for hurt: Dictionary in [{"health": 0.0, "sinking": 0.01}, {"health": 0.2, "sinking": 0.0}]:
		var w := SimWorld.create("off_lister", {"seed": 4, "date": "1941-08-10"})
		w.ships.clear()
		w.traffic.clear()
		w._add_ship({"id": "prey", "ship": "ore_steamer", "bearing_deg": 0.0, "range_m": 9000.0, "course_deg": 90.0, "speed_kn": 0.0})
		w.ships[0].health = hurt.health
		w.ships[0].sinking = hurt.sinking
		if not w.command("end_patrol").ok or w.outcome.result != "victory" or w.outcome.stats.sunk != ["prey"]:
			return "%s: %s" % [hurt, w.outcome]
	return ""


## The debug menu can make a new crew the best there is, and the log says that it was done.
func test_the_level_can_be_set_for_testing() -> String:
	var c := _campaign({"date": "1940-08-01"})
	if c.snapshot().debugged or c.snapshot().standing.level != 1:
		return "a new campaign starts at level %s" % c.snapshot().standing.level
	if not c.command("debug_level", {"level": 1.0}).ok:
		return "refused"
	var view := c.snapshot()
	if not view.debugged or view.standing.level != view.standing.levels or view.standing.next_at != null or c.crew.values().min() < 1.0:
		return "%s %s" % [view.standing, c.crew]
	if view.boats.any(func(b: Dictionary) -> bool: return "more to show" in b.reason):
		return "a boat is still kept from them"
	c.command("debug_level", {"level": 1.0, "any_date": true})
	if c.snapshot().boats.any(func(b: Dictionary) -> bool: return b.state == "not_yet") or c.snapshot().refits.any(func(r: Dictionary) -> bool: return not r.available):
		return "something is still not to be had"
	if not SimCampaign.from_save(c.save_state()).debugged:
		return "forgotten when saved"
	c.command("debug_level", {"level": 0.0})
	return "" if c.level() == 1 and not c.command("debug_level", {"level": 2.0}).ok else "cannot be put back"


## New crews are asked for simple things. The rest comes as they show what they can do, and none of it goes away.
func test_what_is_asked_grows_with_the_level() -> String:
	var kinds := {}
	for level: float in [0.0, 1.0]:
		var c := _campaign({"date": "1942-01-01", "theatre": "norway"})
		c.command("debug_level", {"level": level})
		c.requests.clear()
		var seen := {}
		for i in 8:
			c.command("wait", {"days": 50})
			for r: Dictionary in c.requests:
				seen[r.kind] = seen.get(r.kind, 0) + 1
				if r.after == null and int(SimErrands.table()[r.kind].level) > c.level():  # what follows from their own work may ask more
					return "%s was asked of a crew at level %d" % [r.kind, c.level()]
		kinds[level] = seen
	if kinds[0.0].size() < 3 or kinds[1.0].size() < 9 or not kinds[1.0].has("harbour"):
		return str(kinds)
	return ""


func test_any_request_can_be_had_for_testing() -> String:
	for kind: String in SimRequests.KINDS:
		var c := _campaign({"date": "1942-02-20", "theatre": "norway"})
		var said := c.command("debug_request", {"kind": kind})
		if not said.ok:
			return "%s: %s" % [kind, said.reason]
		var r: Dictionary = c.requests[-1]
		if SimErrands.table()[kind].get("passengers", false) and not c.command("embark", {"request": r.id}).ok:
			return "%s: nobody comes aboard" % kind
		if not c.command("sail", {"area": r.area}).ok:
			return "cannot sail for %s" % kind
		var w := SimWorld.create(r.area, c.patrol_options())
		if w.requests.request(r.id).is_empty():
			return "%s is forgotten at sea" % kind
	return ""
