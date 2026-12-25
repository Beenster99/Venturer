extends RefCounted
## The sheet on Tab: what it tells, what its buttons do, and what it must never do.


func _all(page: Dictionary) -> Array:
	var out: Array = []
	for group: Array in page.orders:
		for one: Array in group[1]:
			if one[4]: out.append([one[1], one[2]])
	for job: Dictionary in page.jobs:
		if job.order != null: out.append([job.order[1], job.order[2]])
	return out


## Every button on the page is an order the rules accept, on the surface and under water, with the boat whole and with her hurt.
func test_every_button_works() -> String:
	for hurt: bool in [false, true]:
		for under: bool in [false, true]:
			var world := SimWorld.create("first_contact", {"seed": 3, "strays": false})
			world.command("periscope_depth" if under else "surface")
			for i in 1500: world.tick()
			if hurt:
				world.boat.compartments.stowage.merge({"leak": 0.02, "water": 8.0}, true)
				world.boat.compartments.wardroom.merge({"power": false}, true)
				world.boat.equipment.diesels.condition = 0.6
				world.ordnance.launch(world, 1)
				for i in 20: world.tick()
			var page := {"jobs": Sitrep.jobs(world.snapshot()), "orders": Sitrep.orders(world.snapshot())}
			if hurt and page.jobs.is_empty(): return "a hurt boat has jobs waiting"
			var before := world.boat.depth
			for order: Array in _all(page):
				var answer := world.command(order[0], order[1])
				if not answer.get("ok", false): return "%s %s was refused at %.0f m: %s" % [order[0], order[1], before, answer]
	return ""


func test_no_button_chooses_for_the_crew() -> String:
	var world := SimWorld.create("first_contact", {"seed": 3})
	for order: Array in _all({"jobs": Sitrep.jobs(world.snapshot()), "orders": Sitrep.orders(world.snapshot())}):
		if order[0] in ["fire", "gun", "gun_target", "gun_trigger", "solve", "tube_ready", "report_contact", "set_course_home"]:
			return "%s is for the crew to decide at its station" % order[0]
	return ""


## The buttons for the common orders belong to a calm patrol alone. The jobs aboard are told on every one.
func test_orders_only_when_calm() -> String:
	var world := SimWorld.create("first_contact", {"seed": 3, "strays": false})
	world.boat.compartments.wardroom.merge({"power": false}, true)
	var before := Game.session
	var wrong := ""
	for difficulty: String in ["calm", "normal", "hard", ""]:
		Game.session = {} if difficulty == "" else {"difficulty": difficulty}
		var page := Sitrep.page(world.snapshot())
		var body := VBoxContainer.new()
		Sitrep.write(body, page, func(_c: String, _a: Dictionary) -> void: pass)
		var shown := body.find_child("Give_Stop", true, false) != null
		if shown != (difficulty == "calm"): wrong = "orders on %s: %s" % [difficulty, shown]
		if page.jobs.is_empty() or body.find_child("Job_*", true, false) == null: wrong = "no jobs on %s" % difficulty
		body.free()
	Game.session = before
	return wrong


## With the buttons gone, the dial and the vents have to do as the handbook says.
func test_dive_and_surface_from_the_stations() -> String:
	var world := SimWorld.create("first_contact", {"seed": 3, "strays": false})
	world.command("surface")
	for i in 3000:      # No longer than it takes: there are ships about that would shell her
		world.tick()
		if world.boat.surfaced(): break
	if not world.boat.surfaced(): return "she starts on the surface"
	world.command("main_vents", {"open": true})
	world.command("telegraph", {"order": "half"})
	var answer := world.command("depth", {"depth_m": 12.2})
	if not answer.get("ok", false): return str(answer)
	for i in 1200: world.tick()
	return "" if absf(world.boat.depth - 12.2) < 2.0 else "she is at %.1f m" % world.boat.depth


func test_a_whole_boat_has_no_jobs() -> String:
	var world := SimWorld.create("first_contact", {"seed": 3, "strays": false})
	for i in 20: world.tick()
	var jobs := Sitrep.jobs(world.snapshot())
	return "" if jobs.is_empty() else str(jobs)


func test_a_job_with_a_party_has_no_button() -> String:
	var world := SimWorld.create("first_contact", {"seed": 3, "strays": false})
	world.boat.compartments.stowage.merge({"leak": 0.05, "water": 8.0}, true)
	for i in 5: world.tick()
	world.command("repair", {"target": "stowage", "teams": 1})
	for i in 5: world.tick()
	var leak: Dictionary = Sitrep.jobs(world.snapshot())[0]
	if not "leaking" in leak.text: return "the leak comes first: %s" % leak.text
	return "" if leak.order == null and "A party is at it" in leak.text else str(leak)


static func _heard(at: float, time: float, loud: float) -> Dictionary:
	return {"clock": {"time_s": time}, "boat": {"surfaced": false}, "contacts": [],
		"hydrophone": {"works": true, "bearing_deg": at, "sounds": [{"bearing_deg": 200.0, "strength": loud, "peak": 0.9, "kind": "turbine"}]}}


## The rules tell the peak and the bearing of a sound for the needle's sake. The picture may show only what was listened to.
func test_nothing_unheard_is_drawn() -> String:
	HydrophoneLog.start()
	for i in 30: HydrophoneLog.follow(_heard(10.0 + i, i * 1.0, 0.0))
	var filled := 0
	for i in HydrophoneLog.BINS:
		if HydrophoneLog.bins[i] != null:
			filled += 1
			if i * 3.0 < 6.0 or i * 3.0 > 42.0: return "nobody listened on %d" % (i * 3)
			if HydrophoneLog.bins[i].v > 0.0: return "nothing was heard on %d" % (i * 3)
	if filled < 9: return "the sweep leaves a mark all along: %d" % filled
	HydrophoneLog.follow(_heard(200.0, 31.0, 0.7))      # A jump: what lies between was not heard
	if HydrophoneLog.bins[HydrophoneLog.bin_of(120.0)] != null: return "120 was jumped over"
	if HydrophoneLog.bins[HydrophoneLog.bin_of(200.0)].v < 0.6: return "200 was heard"
	HydrophoneLog.follow(_heard(0.0, 5.0, 0.0))         # Another patrol
	return "" if HydrophoneLog.rows.size() == 1 else "a new patrol starts a new sheet"


## A torpedo drawn back for a check can't be fired, so no board may call its tube loaded, nor tell what the check found.
func test_a_tube_drawn_back_is_told() -> String:
	var board := TorpedoPanel.new()
	board._body = VBoxContainer.new()
	board.add_child(board._body)
	board._fill({"reloads": 2}, [{"id": 3, "name": "No. 3 tube", "kind": "internal", "state": "service", "run_depth_m": 3.0, "progress": 0.4, "checked": true, "found": "gyro"}])
	var words := PackedStringArray()
	for l: Node in board.find_children("*", "Label", true, false): words.append((l as Label).text)
	var act := board.find_child("Order_3", true, false) as Button
	var wrong := ""
	if not "Drawn back" in words: wrong = "it should say so: %s" % ", ".join(words)
	elif not act.disabled: wrong = "nothing can be ordered for it"
	elif "gyro" in " ".join(words).to_lower(): wrong = "what was found is for the player at the door to tell"
	elif BoatPicture.TUBE_WORDS.service != "drawn back": wrong = "the picture of the boat says the same"
	board.free()
	return wrong
