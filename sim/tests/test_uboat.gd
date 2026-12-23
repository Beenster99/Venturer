extends RefCounted
## The U-boat dives, listens, fires back and can be hit, and all of it survives a save.

const SITUATION := "res://sim/tests/situations/uboat.json"


func _world(seed_value: int = 5) -> SimWorld:
	return SimWorld.create("uboat", {"seed": seed_value, "scenario_data": JSON.parse_string(FileAccess.get_file_as_string(SITUATION))})


func _run(w: SimWorld, seconds: float) -> void:
	for i in int(seconds / SimClock.TICK):
		w.tick()


func test_alarmed_uboat_dives_within_a_minute() -> String:
	var w := _world()
	var u: SimUboat = w.ships[0]
	_run(w, 30.0)
	if u.depth != 0.0:
		return "she began under water"
	u.alarm(w, u.x + 1500.0, u.y, 100.0)
	_run(w, 60.0)
	return "" if u.submerged() and not w.sensors.can_see(w, u) else "still up, %.1f m down" % u.depth


func test_goes_back_to_her_passage_when_left_alone() -> String:
	var w := _world()
	var u: SimUboat = w.ships[0]
	w.boat.x -= 30000.0
	u.alarm(w, u.x + 1500.0, u.y, 100.0)
	_run(w, 6000.0)
	return "" if u.state == "steady" and u.depth == 0.0 else "%s at %.0f m" % [u.state, u.depth]


func _torpedo_at(boat_depth: float) -> Array:
	var w := _world()
	var u: SimUboat = w.ships[0]
	var b := w.boat
	b.depth = boat_depth
	b.depth_order = boat_depth
	b.telegraph = "stop"
	b.speed = 0.0
	u.x = b.x + 900.0
	u.y = b.y
	u.heading = 270.0
	u.depth = 8.5
	var told := [false]
	w.event_raised.connect(func(e: Dictionary) -> void: told[0] = told[0] or e.type == "torpedo_incoming")
	for i in 3:
		w.ordnance.launch_enemy(w, u, 270.0, 8.5)
		w.ordnance.torpedoes[-1].fails = false
	_run(w, 75.0)
	return [b.hull, told[0]]


func test_torpedo_hits_a_shallow_boat_and_runs_over_a_deep_one() -> String:
	var shallow := _torpedo_at(12.2)
	var deep := _torpedo_at(45.0)
	if shallow[0] >= 1.0:
		return "it missed a stopped boat at periscope depth"
	if not shallow[1]:
		return "nobody heard it coming"
	return "" if deep[0] >= 1.0 else "it hit a boat at 45 m"


func test_our_torpedo_needs_the_right_depth() -> String:
	for down in [[8.5, 11.0, true], [8.5, 3.0, false], [60.0, 11.0, false], [0.0, 3.0, true]]:
		var w := _world()
		var u: SimUboat = w.ships[0]
		u.x = w.boat.x
		u.y = w.boat.y + 700.0
		u.heading = 90.0
		u.speed = 0.0
		u.base_speed = 0.0
		u.state = "dodge"
		u.state_for = 999.0
		u.speed_order = 0.0
		u.depth = down[0]
		u.depth_order = down[0]
		w.boat.heading = 0.0
		w.boat.heading_order = 0.0
		w.tubes.run_depth = down[1]
		w.ordnance.launch(w, 1)
		w.ordnance.torpedoes[0].fails = false
		w.ordnance.torpedoes[0].heading = 0.0
		w.ordnance.torpedoes[0].seen_by.append(u.id)
		_run(w, 45.0)
		if (u.health < 1.0) != down[2]:
			return "boat %.0f m down, torpedo at %.0f m: %s" % [down[0], down[1], "hit" if u.health < 1.0 else "missed"]
	return ""


func test_save_resumes_exactly() -> String:
	var w := _world()
	w.ships[0].alarm(w, w.boat.x, w.boat.y, 200.0)
	_run(w, 200.0)
	var again := SimWorld.from_save(w.save_state())
	if not again.ships[0] is SimUboat:
		return "came back as an ordinary ship"
	_run(w, 400.0)
	_run(again, 400.0)
	return "" if str(w.scene_state()) == str(again.scene_state()) else "the saved copy went its own way"
