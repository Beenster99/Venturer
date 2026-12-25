extends RefCounted
## Patrols and campaigns saved by a released version must open in this one and play on. The files in `saves` were made by
## the version in their names (0.3.0 is commit d1cb1e0, 0.4.0 is 12eebf8, 0.6.1 is d58f944) and are never made again. Each release adds its own.

const FOLDER := "res://sim/tests/saves/"


func _read(name: String) -> Dictionary:
	var f := FileAccess.open_compressed(FOLDER + name, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	return f.get_var() if f != null else {}


func test_a_patrol_from_0_3_0_plays_on() -> String:
	var kept := _read("patrol_0_3_0.save")
	if kept.is_empty():
		return "the save is missing"
	var c := SimCampaign.from_save(kept.campaign)
	var w := SimWorld.from_save(kept.state)
	if c == null or w == null:
		return "it was refused"
	if w.stats.fired < 1 or w.ordnance.charges.is_empty() or w.ships.size() < 3:
		return "the attack is not as it was left"
	var before := w.clock.time_s()
	var crew := SimTestCrew.new(w, "adaptive")
	crew.stay_s = 1200.0
	while w.outcome.is_empty() and w.clock.time_s() < before + 6.0 * 3600.0:
		for i in 5:
			w.tick()
		crew.step()
		if w.tick_second % 60 == 0:
			w.snapshot()
			w.scene_state()
	if w.clock.time_s() < before + 300.0:
		return "it ended at once: %s" % [w.outcome]
	if SimWorld.from_save(w.save_state()) == null:
		return "it cannot be saved again"
	if w.outcome.is_empty():
		w._finish("escaped", "Home safe", [])
	var count := c.log.size()
	return "" if not c.come_home(w).is_empty() and c.log.size() == count + 1 else "the campaign did not take the patrol in"


func test_a_campaign_from_0_3_0_plays_on() -> String:
	var c := SimCampaign.from_save(_read("campaign_0_3_0.save"))
	if c == null:
		return "it was refused"
	if c.log.size() != 3 or c.date() != "1942-04-29" or c.boat().is_empty():
		return "it is not as it was left: %s, %d patrols" % [c.date(), c.log.size()]
	c.snapshot()
	c.command("wait", {"days": 30})
	if c.requests.is_empty():
		return "the staff asks nothing of an older campaign"
	if not c.command("sail", {"area": "off_norway"}).ok:
		return "she cannot sail"
	var w := SimWorld.create(c.patrol.area, c.patrol_options())
	for i in 3000:
		w.tick()
	w._finish("escaped", "Home safe", [])
	return "" if not c.come_home(w).is_empty() and SimCampaign.from_save(c.save_state()) != null else "it did not go on"


## Two men are ashore with their charges when she was saved. They finish the work, come back, and it is remembered.
func test_a_landing_from_0_4_0_is_finished() -> String:
	var kept := _read("patrol_0_4_0.save")
	var c := SimCampaign.from_save(kept.campaign)
	var w := SimWorld.from_save(kept.state)
	if c == null or w == null or w.requests.canoe.get("state", "") != "ashore":
		return "the landing is not as it was left"
	var crew := SimErrandCrew.new(w)
	crew.stage = "away"
	while w.outcome.is_empty() and w.clock.time_s() < 15.0 * 3600.0:
		for i in 5:
			w.tick()
		crew.step()
	if w.outcome.is_empty():
		w._finish("escaped", "Home safe", [])
	var r: Dictionary = w.requests.list.filter(func(one: Dictionary) -> bool: return one.kind == "raid")[0]
	var went := SimSequels.how_it_went(w, r)
	if c.come_home(w).is_empty() or SimStaff.find(c, r.id).result != r.result:
		return "the campaign did not take the patrol in"
	return "" if went in ["done", "not_done", "left"] else went


func test_a_campaign_from_0_4_0_plays_on() -> String:
	var c := SimCampaign.from_save(_read("campaign_0_4_0.save"))
	if c == null or c.log.size() != 2 or SimStaff.party(c).get("kind", "") != "raid":
		return "it is not as it was left"
	var before := c.next_request
	c.command("disembark")
	for i in 60:
		c.command("wait", {"days": 1})
	c.snapshot()
	if c.next_request < before + 4 or c.requests.all(func(r: Dictionary) -> bool: return r.get("after") == null) and c.stories.is_empty():
		return "nothing follows from anything in an older campaign"
	return "" if c.command("sail", {"area": "off_norway"}).ok and SimWorld.create(c.patrol.area, c.patrol_options()) != null else "she cannot sail"


## A tube is half loaded and guns ashore guard what the staff wants shelled. None of what 0.7.0 brought was in the save.
func test_a_patrol_from_0_6_1_plays_on() -> String:
	var kept := _read("patrol_0_6_1.save")
	var c := SimCampaign.from_save(kept.campaign)
	var w := SimWorld.from_save(kept.state)
	if c == null or w == null:
		return "it was refused"
	if not w.assist.get("initiative", false):
		return "the sailors have lost their initiative"
	var guns := w.shore.landmarks.filter(func(m: Dictionary) -> bool: return m.kind == "battery")
	if w.tubes.loading == 0 or guns.size() != 1 or guns[0].request != w.requests.list[0].id:
		return "it is not as it was left: loading %d, guns %s" % [w.tubes.loading, guns]
	var crew := SimErrandCrew.new(w)
	var until := w.clock.time_s() + 2.0 * 3600.0
	while w.outcome.is_empty() and w.clock.time_s() < until:
		for i in 5:
			w.tick()
		crew.step()
		if w.tick_second % 60 == 0:
			w.snapshot()
			w.scene_state()
			w.command("torpedo_service", {"tube": 2})
	if w.tubes.loading != 0 or SimWorld.from_save(w.save_state()) == null:
		return "the tube was never loaded, or it cannot be saved again"
	if w.outcome.is_empty():
		w._finish("escaped", "Home safe", [])
	return "" if not c.come_home(w).is_empty() else "the campaign did not take the patrol in"


func test_a_campaign_from_0_6_1_plays_on() -> String:
	var c := SimCampaign.from_save(_read("campaign_0_6_1.save"))
	if c == null or c.log.size() != 2:
		return "it is not as it was left"
	c.command("wait", {"days": 10})
	if not c.command("sail", {"area": "off_norway"}).ok:
		return "she cannot sail"
	var w := SimWorld.create(c.patrol.area, c.patrol_options())
	for i in 3000:
		w.tick()
	w._finish("escaped", "Home safe", [])
	return "" if not c.come_home(w).is_empty() and SimCampaign.from_save(c.save_state()) != null else "it did not go on"


func test_a_save_that_makes_no_sense_is_refused() -> String:
	var good: Dictionary = _read("patrol_0_3_0.save").state
	for spoil: Callable in [func(s: Dictionary) -> void: s.format = 99, func(s: Dictionary) -> void: s.erase("ships"), func(s: Dictionary) -> void: s.ships[0].spec_id = "a ship of another version",
			func(s: Dictionary) -> void: s.parts.boat.spec_id = "a boat of another version", func(s: Dictionary) -> void: s.world = 3]:
		var bad: Dictionary = good.duplicate(true)
		spoil.call(bad)
		if SimWorld.from_save(bad) != null:
			return "a spoilt save was opened"
	return "" if SimWorld.from_save({}) == null and SimCampaign.from_save({"format": 1}) == null else "an empty save was opened"
