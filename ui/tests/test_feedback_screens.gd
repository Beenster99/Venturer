extends RefCounted
## What the first players asked for on the screens.


## Every compartment of every class has its own place inside her outline, in order from bow to stern.
func test_rooms_lie_inside_the_boat() -> String:
	for boat_id: String in ["t_class", "u_class", "s_class", "v_class"]:
		var section := BoatSection.new(boat_id)
		section.size = Vector2(1400, 300)
		section.rooms = Library.boat(boat_id).compartments
		var places := section.boxes()
		var last := 0.0
		for room: Dictionary in section.rooms:
			if not places.has(room.id): return "%s has no %s" % [boat_id, room.id]
			var box: Rect2 = places[room.id]
			if box.size.x < 60.0 or box.size.y < 24.0: return "%s, %s is too small: %s" % [boat_id, room.id, box]
			if room.id == BoatSection.TOWER: continue
			if box.position.x < last: return "%s, %s is out of order" % [boat_id, room.id]
			last = box.end.x
		section.free()
	return ""


func test_a_salvo_is_told_once() -> String:
	var running: Array = []
	for i in 3:
		running.append({"fired_s": 100.0 + i * 4.0, "result": "running", "from_x_m": 0.0, "from_y_m": 0.0, "x_m": 10.0, "y_m": 10.0})
	running.append({"fired_s": 20.0, "result": "missed", "from_x_m": 0.0, "from_y_m": 0.0, "x_m": 10.0, "y_m": 10.0})
	running.append({"fired_s": 30.0, "result": "running"})      # From a patrol saved before the positions were told
	var told := ChartPanel.Sheet.salvoes(running)
	if told.size() != 2 or told[0].size() != 3: return "one salvo and one torpedo: %s" % [told]
	var words := ChartPanel.Sheet.salvo_words(told[0], 160.0)
	return "" if words.begins_with("3 torpedoes, ") else words


## One press works a lever a step on, and the words beside it say what that step is.
func test_a_lever_says_what_a_press_does() -> String:
	var gun := ControlGuide.label({"id": "gun_pipe", "name": "Gun", "detail": "The gun's crew is below. 90 rounds left"})
	if gun.uses[0][1] != "Call the gun’s crew": return str(gun.uses)
	var dry := ControlGuide.label({"id": "pump_messes", "name": "Bilge pump, messes", "detail": "The room is dry"})
	return "" if dry.uses.is_empty() else "a dry room has nothing to pump"


## What the rules tell of a real shot is what the chart draws, and it moves along its course.
func test_a_real_torpedo_runs_on_the_chart() -> String:
	var world := SimWorld.create("first_contact", {"seed": 3})
	for tube in [1, 2]: world.ordnance.launch(world, tube)
	for i in 100: world.tick()
	var early := ChartPanel.Sheet.salvoes(world.snapshot().weapons.running)
	if not world.snapshot().weapons.running[0].has("x_m"): return ""      # Rules from before the positions were told
	if early.size() != 1 or early[0].size() != 2: return "two torpedoes in one salvo: %s" % [world.snapshot().weapons.running]
	for i in 200: world.tick()
	var late := ChartPanel.Sheet.salvoes(world.snapshot().weapons.running)
	var t: Dictionary = early[0][0]
	var start := Vector2(t.from_x_m, t.from_y_m)
	var went := start.distance_to(Vector2(t.x_m, t.y_m))
	var further := start.distance_to(Vector2(late[0][0].x_m, late[0][0].y_m))
	return "" if went > 1.0 and further > went * 1.5 else "it should run on: %.0f m, then %.0f m" % [went, further]


## A bearing on something ashore runs from where it was taken. Two of them end just past where they cross.
func test_bearings_ashore_are_drawn_from_where_they_were_taken() -> String:
	var mark := {"id": "m1", "kind": "battery", "place": null, "error_m": 0.0, "lines": [{"x_m": 100.0, "y_m": 200.0, "bearing_deg": 90.0}]}
	var one: Array = ChartPanel.Sheet.mark_lines(mark)[0]
	if one[0] != Vector2(100, 200): return "from where it was taken: %s" % [one]
	if absf(one[1].y - 200.0) > 1.0 or one[1].x < 10000.0: return "due east, and a long way: %s" % [one]
	mark.lines.append({"x_m": 3100.0, "y_m": -2800.0, "bearing_deg": 0.0})
	mark.merge({"place": {"x_m": 3100.0, "y_m": 200.0}, "error_m": 150.0}, true)
	for line: Array in ChartPanel.Sheet.mark_lines(mark):
		var past: float = line[0].distance_to(line[1]) - line[0].distance_to(Vector2(3100, 200))
		if past < 150.0 or past > 600.0: return "a little past the place: %.0f m" % past
	return "" if ChartPanel.Sheet.mark_lines({"kind": "lighthouse", "lines": []}).is_empty() else "nothing to draw"


## Speech under an open sheet has to fit between it and the edge of the screen, in every size the settings allow.
func test_speech_fits_under_a_sheet() -> String:
	var before := {}
	for key: String in ["accessibility/text_size", "accessibility/subtitle_size"]: before[key] = Settings._values.get(key)
	var words := Subtitles.new()
	var wrong := ""
	for sizes: Array in [[0.85, 0.8], [1.0, 1.0], [1.5, 1.0], [1.0, 2.0], [1.5, 2.0]]:
		Settings._values["accessibility/text_size"] = sizes[0]
		Settings._values["accessibility/subtitle_size"] = sizes[1]
		for said: String in ["She is heavy.", "Now I see her. Contact B: Orsa-class torpedo boat, by the look of her, and she is turning towards us."]:
			var line := Subtitles.make_line("First lieutenant", said)
			var room := Vector2(930.0, Subtitles.strip() - Subtitles.CLEAR * 2.0)
			words._fit(line, room)
			var text := line.get_child(0) as RichTextLabel
			var letters := text.get_theme_font_size("normal_font_size")
			var font := VTheme.font("sans_bold")
			var tall := font.get_multiline_string_size("First lieutenant: " + said, HORIZONTAL_ALIGNMENT_LEFT, text.custom_minimum_size.x, letters).y + 12.0
			if tall > room.y: wrong = "%.0f high in %.0f, at %s" % [tall, room.y, sizes]
			if text.custom_minimum_size.x + 32.0 > room.x: wrong = "too wide at %s" % [sizes]
			if letters < mini(Subtitles.font_size(), 24): wrong = "too small to read at %s: %d" % [sizes, letters]
			line.free()
		if Subtitles.strip() > 300.0: wrong = "the sheet keeps most of the screen"
	words.free()
	for key: String in before:
		if before[key] == null: Settings._values.erase(key)
		else: Settings._values[key] = before[key]
	return wrong


## What holds a control up takes the place of what it is for, and no key is offered where nothing can be done.
func test_a_control_says_what_holds_it_up() -> String:
	var held := ControlGuide.label({"id": "tube_door_1", "name": "No. 1 tube rear door", "verb": "", "detail": "Empty", "next": "No spares are left."})
	if held.detail != "No spares are left." or not held.uses.is_empty() or not held.at_once: return str(held)
	if not ControlGuide.label({"id": "tube_1", "name": "Tube 1", "verb": "", "detail": "Loaded"}).uses.is_empty(): return "a switch that cannot be used offers a key"
	var free := ControlGuide.label({"id": "tube_door_1", "name": "No. 1 tube rear door", "verb": "Hold to load", "detail": "Empty"})
	return "" if free.detail != "" and not free.at_once and free.uses[0][1] == "Hold to load" else str(free)


## The Tab screen says why an empty tube stays empty, and how a player can load it.
func test_an_empty_tube_says_why() -> String:
	var world := SimWorld.create("first_contact", {"seed": 3, "strays": false})
	world.command("tube_ready", {"tube": 1, "ready": true})
	for i in 2000: world.tick()
	world.command("fire", {"tubes": [1]})
	for i in 200: world.tick()
	var s := world.snapshot()
	var job := func() -> Dictionary:
		var found := Sitrep.jobs(s).filter(func(j: Dictionary) -> bool: return j.text.contains("spare torpedoes") or j.text.contains("loaded."))
		return {} if found.is_empty() else found[0]
	s.weapons.tubes[0].state = "empty"
	s.systems.silent_running = false
	s.boat.pitch_deg = 0.0
	if job.call().is_empty() or job.call().order == null or job.call().text.contains("sailors"): return "in ordinary routine: %s" % [job.call()]
	s.boat.pitch_deg = -9.0
	if not job.call().text.contains("level"): return "tilted: " + job.call().text
	s.boat.pitch_deg = 0.0
	s.systems.silent_running = true
	if not job.call().text.contains("drain") or job.call().order != null: return "silent: %s" % [job.call()]
	# Half loaded, with a player at it: the step she is at
	s.weapons.tubes[0].merge({"state": "loading", "stage": "rig", "hands": 1, "progress": 0.4, "seconds_left": 60.0}, true)
	if not job.call().text.contains(HandWork.ELSEWHERE.rig): return "the step: " + job.call().text
	s.systems.silent_running = false
	s.boat.pitch_deg = 9.0
	if job.call().text.contains(HandWork.ELSEWHERE.rig) or not job.call().text.contains("tilted"): return "tilted on the way: " + job.call().text
	return ""


## A job in strokes shows a mark for each. A control without them looks as it always did.
func test_strokes_are_marked() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var label := ControlLabel.new()
	tree.root.add_child(label)
	var job := {"id": "reload_tackle", "name": "Loading tackle", "verb": "Heave", "detail": "Spare coming up"}
	label.show_info(ControlGuide.label(job))
	var wrong := "marks without strokes" if label.find_child("Strokes*", true, false) else ""
	label.show_info(ControlGuide.label(job.merged({"steps": {"done": 2, "of": 5}})))
	var marks := label.find_children("Strokes*", "", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	if marks.size() != 1 or marks[0].done != 2 or marks[0].of != 5: wrong = "two of five strokes: %s" % [marks]
	label.queue_free()
	return wrong
