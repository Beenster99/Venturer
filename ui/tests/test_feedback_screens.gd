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
