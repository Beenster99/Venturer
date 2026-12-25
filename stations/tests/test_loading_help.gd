extends RefCounted
## Whoever looks at a tube is told how to load it, or what is in the way. Read from the real rules in all four boats.

const BOATS := ["t_class", "u_class", "s_class", "v_class"]


func _world(boat: String) -> SimWorld:
	var world := SimWorld.create("first_contact", {"seed": 5, "strays": false, "requests": [], "boat": boat})
	for t: Dictionary in world.tubes.tubes:
		if t.id == 2:
			t.state = "empty"
	return world


func _door(state: Dictionary) -> Dictionary:
	return HandWork.now(ControlTable.find("tube_door_2"), state)


func _drain(state: Dictionary) -> Dictionary:
	return HandWork.now(ControlTable.find("tube_drain_2"), state)


func _lever(state: Dictionary) -> Dictionary:
	return HandWork.now(ControlTable.find("tube_2"), state)


func _run(world: SimWorld, seconds: int) -> void:
	for i in int(seconds / SimClock.TICK):
		world.tick()


func test_every_boat_says_how_and_why_not() -> String:
	var problems := []
	for boat: String in BOATS:
		var world := _world(boat)
		var want := func(what: String, at: Dictionary, verb: String, part: String) -> void:
			if at.get("verb") != verb or part not in at.get("next", ""):
				problems.append("%s, %s: %s" % [boat, what, at])
		var s := world.snapshot()
		if s.boat.class_id != boat:
			return "this is %s, not %s" % [s.boat.class_id, boat]
		want.call("empty, drain", _drain(s), "Open the drain", "Step 1 of 5")
		want.call("empty, door", _door(s), "", "open its drain")
		want.call("empty, lever", _lever(s), "Load it", "The sailors take about")
		var quiet := s.duplicate(true)
		quiet.systems.silent_running = true
		want.call("silent, drain", _drain(quiet), "Open the drain", "Step 1 of 5")
		want.call("silent, lever", _lever(quiet), "", "do not load in silent routine")
		var tilted := s.duplicate(true)
		tilted.boat.pitch_deg = -9.0
		want.call("tilted", _door(tilted), "", "within 8 degrees")
		var bare := s.duplicate(true)
		bare.weapons.reloads = 0
		want.call("no spares", _door(bare), "", "no spare torpedoes")
		if not ControlTable.words(ControlTable.find("tube_2"), null, bare, false).ends_with("No spares left"):
			problems.append("%s: the lever does not say that there are no spares" % boat)
		var busy := s.duplicate(true)
		ControlTable.tube(busy, 3).merge({"state": "loading", "seconds_left": 240.0, "progress": 0.5, "hands": 0}, true)
		want.call("another first", _door(busy), "", "No. 3 comes first")
		var out := s.duplicate(true)
		ControlTable.tube(out, 3).state = "service"
		want.call("gear in use", _door(out), "", "No. 3")
		for t: Dictionary in s.weapons.tubes:
			if t.kind != "internal":
				var after := s.duplicate(true)
				ControlTable.tube(after, t.id).state = "empty"
				if ControlTable.find("tube_%d" % t.id).is_empty():
					continue
				want.call("outside", HandWork.now(ControlTable.find("tube_%d" % t.id), after), "", "cannot be loaded at sea")
	return "; ".join(problems)


## What the words promise is what the rules do: a refusal where they say no, and a start where they say yes.
func test_the_words_agree_with_the_rules() -> String:
	var problems := []
	for boat: String in BOATS:
		var world := _world(boat)
		if not world.command("tube_load", {"tube": 2}).get("ok", false):
			problems.append("%s: says it can be loaded, and it cannot" % boat)
			continue
		_run(world, 5)
		var s := world.snapshot()
		if _drain(s).verb != "Open the drain" or "Step 1" not in _door(s).next or "minutes more" not in _lever(s).next:
			problems.append("%s, loading: %s, %s" % [boat, _door(s), _lever(s)])
		world.command("silent_running", {"on": true})
		var before: float = ControlTable.tube(world.snapshot(), 2).progress
		_run(world, 10)
		s = world.snapshot()
		if ControlTable.tube(s, 2).progress > before or "stopped for silent routine" not in _lever(s).next:
			problems.append("%s, silent half way: %s" % [boat, _lever(s)])
	return "; ".join(problems)


## No line grows too long for the small label under the aiming point.
func test_the_lines_are_short() -> String:
	var problems := []
	for boat: String in BOATS:
		for silent in [false, true]:
			for pitch in [0.0, 12.0]:
				for state: String in ["empty", "loading", "service", "loaded", "ready"]:
					var s := _world(boat).snapshot()
					s.systems.silent_running = silent
					s.boat.pitch_deg = pitch
					ControlTable.tube(s, 2).merge({"state": state, "stage": {"loading": "rig", "service": "draw"}.get(state), "seconds_left": 700.0, "progress": 0.22}, true)
					for id: String in ["tube_2", "tube_1", "tube_door_1", "tube_door_2", "tube_drain_2", "reload_tackle"]:
						var line := ControlTable.next_step(ControlTable.find(id), s)
						if line.length() > 165 and line not in problems:
							problems.append(line)
	return "too long: " + "; ".join(problems) if not problems.is_empty() else ""
