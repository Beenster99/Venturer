extends RefCounted
## Patrols and campaigns saved by a released version must open in this one and play on. The files in `saves` were made by
## the version in their names (0.3.0 is commit d1cb1e0) and are never made again. Each release adds its own.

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


func test_a_save_that_makes_no_sense_is_refused() -> String:
	var good: Dictionary = _read("patrol_0_3_0.save").state
	for spoil: Callable in [func(s: Dictionary) -> void: s.format = 99, func(s: Dictionary) -> void: s.erase("ships"), func(s: Dictionary) -> void: s.ships[0].spec_id = "a ship of another version",
			func(s: Dictionary) -> void: s.parts.boat.spec_id = "a boat of another version", func(s: Dictionary) -> void: s.world = 3]:
		var bad: Dictionary = good.duplicate(true)
		spoil.call(bad)
		if SimWorld.from_save(bad) != null:
			return "a spoilt save was opened"
	return "" if SimWorld.from_save({}) == null and SimCampaign.from_save({"format": 1}) == null else "an empty save was opened"
