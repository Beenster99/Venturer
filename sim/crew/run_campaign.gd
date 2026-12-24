extends SceneTree
## Plays whole campaigns with a simulated crew that reads the reports, mends its boat and goes where it likes.
##   godot --headless --script res://sim/crew/run_campaign.gd -- [seed=1] [patrols=12] [date=1940-07-01] [boat=t_class] [theatre=mediterranean] [difficulty=normal]


func _initialize() -> void:
	var options := {"seed": "1", "patrols": "12", "date": "1940-07-01", "boat": "t_class", "theatre": "mediterranean", "difficulty": "normal"}
	for arg in OS.get_cmdline_user_args():
		if "=" in arg:
			options[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	var c := SimCampaign.create({"seed": int(options.seed), "date": options.date, "boat": options.boat, "theatre": options.theatre, "difficulty": options.difficulty})
	var luck := RandomNumberGenerator.new()
	luck.seed = int(options.seed) * 31
	while c.state == "in_port" and c.log.size() < int(options.patrols):
		_in_port(c, luck)
		if c.state != "in_port":
			continue
		var area := _choose(c, luck)
		if area == "" or not c.command("sail", {"area": area}).ok:
			c.command("wait", {"days": 10})
			continue
		var world := SimWorld.create(c.patrol.area, c.patrol_options())
		var crew := SimTestCrew.new(world, "adaptive")
		crew.stay_s = 10800.0
		while world.outcome.is_empty() and world.clock.time_s() < 30.0 * 3600.0:
			for i in 5:
				world.tick()
			crew.step()
		if world.outcome.is_empty():
			world._finish("escaped", "Home safe", [])
		var back := c.come_home(world)
		var checked: Array = back.reports_checked.map(func(r: Dictionary) -> String: return "+" if r.checked == "borne_out" else "-")
		print("PATROL %2d | %s to %s | %-14s | %-9s | %4.1f h | %-60s | hull %.2f | found %d | reports %s | standing %.1f | skill %.2f tired %.2f | aboard %s" % [back.number, back.sailed, back.home, back.area, back.class_id,
			world.clock.time_s() / 3600.0, back.text.left(60), back.hull, world.stats.detected, "".join(checked), c.standing, c.crew.handling, c.tired, c.boat().get("torpedoes", {})])
	print("CAMPAIGN seed %s: ended %s, %d patrols, %d boats lost, %d ships sunk, %d tons, standing %.1f" % [options.seed, c.date(), c.log.size(), c.log.filter(func(e: Dictionary) -> bool: return e.lost).size(),
		c.log.reduce(func(sum: int, e: Dictionary) -> int: return sum + e.sunk.size(), 0), c.log.reduce(func(sum: int, e: Dictionary) -> int: return sum + e.tonnage, 0), c.standing])
	quit()


func _in_port(c: SimCampaign, luck: RandomNumberGenerator) -> void:
	var view := c.snapshot()
	var ready: Array = view.boats.filter(func(b: Dictionary) -> bool: return b.state == "ready")
	if view.boat == null or (luck.randf() < 0.15 and not ready.is_empty()):
		c.command("take_boat", {"boat": ready[luck.randi() % ready.size()].id})
	for r: Dictionary in view.refits:
		if r.available and not r.fitted and luck.randf() < 0.3:
			c.command("refit", {"refit": r.id})
			break
	view = c.snapshot()
	var days: int = maxi(8, view.boat.repair_days)
	if view.boat.ready_on != null:
		days = maxi(days, c.day_of(view.boat.ready_on) - c.day)
	c.command("wait", {"days": mini(days, 60)})


## Where a report says something will pass when we could be there, or else anywhere open.
func _choose(c: SimCampaign, luck: RandomNumberGenerator) -> String:
	var view := c.snapshot()
	var here: Array = view.areas.filter(func(a: Dictionary) -> bool: return a.open and a.theatre == view.theatre)
	for a: Dictionary in here:
		var arrive := c.date_on(c.day + a.passage_days)
		if view.reports.any(func(r: Dictionary) -> bool: return r.area == a.id and r.window[0] <= arrive and r.window[1] >= arrive and r.grade.left(1) in ["A", "B"]):
			return a.id
	return here[luck.randi() % here.size()].id if not here.is_empty() else ""
