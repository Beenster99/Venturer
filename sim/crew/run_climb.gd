extends SceneTree
## A crew's whole career as it would read it: what it is asked, what it goes for, what came of that, and what is asked next.
##   godot --headless --script res://sim/crew/run_climb.gd -- [seed=1] [patrols=14] [date=1942-02-01] [theatre=norway] [level=0] [paper] [quiet]
## With `paper` nobody goes to sea: every patrol gets an outcome out of the table, and the standing that usually goes with it.


func _initialize() -> void:
	var options := {"seed": "1", "patrols": "14", "date": "1942-02-01", "theatre": "norway", "level": "0"}
	var flags := OS.get_cmdline_user_args()
	for arg in flags:
		if "=" in arg:
			options[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	var c := SimCampaign.create({"seed": int(options.seed), "date": options.date, "theatre": options.theatre})
	if float(options.level) > 0.0:
		c.command("debug_level", {"level": float(options.level), "any_date": true})
	var luck := RandomNumberGenerator.new()
	luck.seed = int(options.seed) * 77
	var gone := {}
	var last := ""
	var repeats := 0
	c.event_raised.connect(func(e: Dictionary) -> void:
		if e.type == "request_received" and e.theatre == c.theatre and not "quiet" in flags:
			print("   %s  %s%s" % [c.date(), "  -> " if c.requests[-1].after != null else "", e.text]))
	while c.state == "in_port" and gone.size() < int(options.patrols):
		if c.boat().is_empty():
			var ready: Array = c.snapshot().boats.filter(func(b: Dictionary) -> bool: return b.state == "ready")
			c.command("take_boat", {"boat": ready[0].id})
		var open := c.requests.filter(func(r: Dictionary) -> bool:
			var arrive: int = c.day + c.passage_days(r.area)
			return r.result == null and not gone.has(r.id) and c.theatre_of(r.area) == c.theatre and r.days[0] <= arrive and r.days[1] >= arrive and c.closed_reason(r.area, c.date_on(arrive)) == "" and (r.kind != last or r.after != null))
		if open.is_empty() or c.boat().ready_day > c.day or c._repair_days(c.boat()) > 4:
			c.command("wait", {"days": 2})
			continue
		var r: Dictionary = open[luck.randi() % open.size()]
		for one: Dictionary in open:
			if one.after != null:
				r = one  # they like to see a thing through
		gone[r.id] = true
		repeats += int(r.kind == last)
		last = r.kind
		c.command("embark", {"request": r.id})
		if not c.command("sail", {"area": r.area}).ok:
			continue
		if "paper" in flags:
			_on_paper(c, r, luck)
		else:
			_at_sea(c, r)
	print("CLIMB seed %s: %s, %d patrols, %d kinds, same kind twice running %d, level %d, standing %.1f" % [options.seed, c.date(), gone.size(), c.asked_times.size(), repeats, c.level(), c.standing])
	quit()


func _on_paper(c: SimCampaign, r: Dictionary, luck: RandomNumberGenerator) -> void:
	var words: Array = SimData.record("sea", "requests").follows.get(r.kind, {}).keys().filter(func(w: String) -> bool: return w != "left_alone")
	if luck.randf() < 0.5 and "done" in words:
		words = ["done"]
	var word: String = words[luck.randi() % words.size()] if not words.is_empty() else "done"
	r.result = word
	r.aboard = false
	r.settled = true
	c.did_last = [r.kind]
	print("%s  LEVEL %d  %s at %s: %s" % [c.date(), c.level(), r.kind.to_upper(), r.area, word])
	SimSequels._follow(c, r, word, {"ship": r.ship if r.ship != "" else "prinz_eugen", "spot": [0.0, 0.0], "target": "store"})
	c.standing += 1.6 if word == "done" else 0.8
	c.patrols += 1
	c._pass_days(int(c.patrol.passage), false)
	c.patrol = {}
	c.state = "in_port"


func _at_sea(c: SimCampaign, r: Dictionary) -> void:
	var started := c.date()
	var level := c.level()
	var world := SimWorld.create(c.patrol.area, c.patrol_options())
	var crew := SimErrandCrew.new(world)
	crew.wanted = r.id
	while world.outcome.is_empty() and world.clock.time_s() < 16.0 * 3600.0:
		for i in 5:
			world.tick()
		crew.step()
	if world.outcome.is_empty():
		world._finish("escaped", "Home safe", [])
	var there := world.requests.request(r.id)
	var word := SimSequels.how_it_went(world, there) if not there.is_empty() else "never there"
	var back := c.come_home(world)
	print("%s  LEVEL %d  %s at %s: %s, %s. %s %s hull %.2f, standing %.1f" % [started, level, r.kind.to_upper(), r.area, word, r.result, back.text, "LOST" if back.lost else "", back.hull, c.standing])
