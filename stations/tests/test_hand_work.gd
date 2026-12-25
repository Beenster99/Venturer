extends RefCounted
## Jobs by hand in strokes, with the real rules: every step can be found from any fitting, each stroke moves something,
## and nothing asks for a key to be held for long.

const BOATS := ["t_class", "u_class", "s_class", "v_class"]
const MOST_S := 50.0             ## one player, one tube, without the walking


func _world(boat: String) -> SimWorld:
	var world := SimWorld.create("first_contact", {"seed": 5, "strays": false, "requests": [], "boat": boat})
	world.tubes.tube(2).state = "empty"
	return world


func _run(world: SimWorld, seconds: float) -> void:
	for i in roundi(seconds / SimClock.TICK):
		world.tick()


func _now(world: SimWorld, id: String) -> Dictionary:
	return HandWork.now(ControlTable.find(id), world.snapshot())


## Does what the labels say at whichever fitting offers it, at the pace of a held key. {seconds, strokes, stages, problem}
func _work(world: SimWorld, fittings: Array, until: Callable, player := 1) -> Dictionary:
	var out := {"seconds": 0.0, "strokes": {}, "problem": ""}
	while not until.call() and out.seconds < 200.0:
		var job := {}
		for id: String in fittings:
			var here := _now(world, id)
			if here.has("order"):
				job = here
				break
			if here.get("next", "") == "":
				out.problem = "%s says nothing" % id
		if job.has("order"):
			var answer: Dictionary = world.command(job.order[0], job.order[1], player)
			if not answer.get("ok", false):
				out.problem = "%s refused: %s" % [job.order, answer]
				return out
			out.strokes[job.stage] = out.strokes.get(job.stage, 0) + 1
		_run(world, HandWork.STROKE_S)
		out.seconds += HandWork.STROKE_S
	if not until.call():
		out.problem = "not done after %.0f s: %s" % [out.seconds, ControlTable.tube(world.snapshot(), 2)]
	return out


func test_one_player_loads_a_tube() -> String:
	var problems := []
	for boat: String in BOATS:
		for silent in [false, true]:
			var world := _world(boat)
			world.command("silent_running", {"on": silent})
			var spares: int = world.tubes.reloads
			var done := _work(world, ["tube_drain_2", "tube_door_2", "reload_tackle"], func() -> bool: return world.tubes.tube(2).state == "loaded")
			if done.problem != "" or done.seconds > MOST_S or world.tubes.reloads != spares - 1:
				problems.append("%s, silent %s: %s, spares %d" % [boat, silent, done, world.tubes.reloads])
			for stage: String in HandWork.LOADING:
				if done.strokes.get(stage, 0) not in range(1, HandWork.LOADING[stage][2] + 1):
					problems.append("%s: %d strokes for %s" % [boat, done.strokes.get(stage, 0), stage])
	return "; ".join(problems)


func test_two_players_share_one_tube() -> String:
	var world := _world("t_class")
	world.command("silent_running", {"on": true})
	var seconds := 0.0
	while world.tubes.tube(2).state != "loaded" and seconds < 100.0:
		for player in [1, 2]:
			for id: String in ["tube_drain_2", "tube_door_2", "reload_tackle"]:
				var job := _now(world, id)
				if job.has("order"):
					world.command(job.order[0], job.order[1], player)
					break
		_run(world, HandWork.STROKE_S)
		seconds += HandWork.STROKE_S
	return "" if seconds < 25.0 else "two of them took %.0f s" % seconds


func test_a_torpedo_is_checked_in_strokes() -> String:
	var world := _world("t_class")
	world.tubes.tube(2).state = "loaded"
	world.tubes.put_in(world.tubes.tube(2), "mk8") if world.tubes.tube(2).weapon == "" else null
	var done := _work(world, ["tube_door_2"], func() -> bool: return world.tubes.tube(2).get("checked", false) and world.tubes.tube(2).state == "loaded")
	return "" if done.problem == "" and done.seconds < 15.0 else str(done)


func test_a_leak_and_a_fire() -> String:
	var problems := []
	for leak: float in [0.02, 0.25]:
		var world := _world("t_class")
		world.boat.compartments.stowage.leak = leak
		var done := _work(world, ["leak_stowage_1"], func() -> bool: return world.boat.compartments.stowage.leak <= 0.0)
		if done.problem != "" or done.strokes.leak > 13:
			problems.append("leak %.2f: %s" % [leak, done])
	for fire: float in [0.3, 0.9]:
		var world := _world("t_class")
		world.boat.compartments.stowage.fire = fire
		var done := _work(world, ["extinguisher_stowage"], func() -> bool: return world.boat.compartments.stowage.fire <= 0.0)
		if done.problem != "" or done.seconds > 18.0:
			problems.append("fire %.1f: %s" % [fire, done])
	return "; ".join(problems)


## A key held over a slow line sends a stroke too many, and two hands meet on one step. Neither may scold or undo anything.
func test_a_stroke_too_many_does_no_harm() -> String:
	var world := _world("t_class")
	world.command("silent_running", {"on": true})
	var late: Array = _now(world, "tube_drain_2").order
	world.command(late[0], late[1], 1)
	_run(world, 8.0)
	var before: float = world.tubes.tube(2).progress
	var answer: Dictionary = world.command(late[0], late[1], 2)
	_run(world, 1.0)
	if not answer.get("ok", false) or not is_equal_approx(world.tubes.tube(2).progress, before):
		return "a late stroke: %s, from %.2f to %.2f" % [answer, before, world.tubes.tube(2).progress]
	return ""
