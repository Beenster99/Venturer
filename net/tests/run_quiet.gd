extends SceneTree
## How much there is to do while the boat hides after an attack. One simulated player listens by hand, another looks
## after the torpedoes and stops whenever a hunter near is slow enough to hear him; the simulated crew fights the boat.
##   godot --headless --script res://net/tests/run_quiet.gd -- [runs=12] [minutes=45] [boat=t_class] [only=first_contact]

const NEAR_M := 2500.0
const LISTENS_KN := 10.5        ## slower than this she hears us at work; at 10.5 knots her own water drowns a loading tube beyond 600 m

var _seeds := 12
var _minutes := 45.0
var _boat := "t_class"
var _names := ["first_contact", "north_of_crete"]
var _lines := []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		match arg.get_slice("=", 0):
			"runs": _seeds = int(arg.get_slice("=", 1))
			"minutes": _minutes = float(arg.get_slice("=", 1))
			"boat": _boat = arg.get_slice("=", 1)
			"only": _names = [arg.get_slice("=", 1)]
	for kind in ["boats", "ships", "weapons", "scenarios"]:
		for id in SimData.ids(kind):
			SimData.record(kind, id)
	_lines.resize(_names.size() * _seeds)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_hunt, _lines.size(), 3, true))
	for line: Variant in _lines:
		if line != null:
			print(line)
	quit()


func _hunt(index: int) -> void:
	var name: String = _names[index / _seeds]
	var world := SimWorld.create(name, {"seed": index % _seeds + 1, "boat": _boat, "strays": false, "requests": []})
	var crew := SimTestCrew.new(world, "attack")
	var watch := ListeningWatch.new()
	var began := -1.0
	var second := -1.0
	var silence := 0.0          # the listener has nobody to hear
	var longest_silence := 0.0
	var changes := 0
	var was := {}
	var waiting := 0.0          # the man at the tubes stands still, or has none left
	var longest_wait := 0.0
	var none_left := -1.0
	var worked := 0.0
	var left := 0
	var loaded := 0
	while world.outcome.is_empty() and world.boat.alive and world.clock.time_s() < 20000.0:
		world.tick()
		crew.step()
		var now := world.clock.time_s()
		if now < second:
			continue
		second = now + 1.0
		if began < 0.0:
			if crew.fired_at < 0.0 or world.advice.threat_view(world).level not in ["hunted", "under_attack"]:
				continue
			began = now
			left = world.tubes.snapshot(world).tubes.filter(func(t: Dictionary) -> bool: return t.kind == "internal" and t.state in ["ready", "loaded"]).size()
		if now - began > _minutes * 60.0:
			break
		# The listener goes to the loudest he has not listened to for the longest time, and stays half a minute.
		var heard: Dictionary = world.sensors.hydrophone_view(world)
		var ships: Array = heard.sounds.filter(func(s: Dictionary) -> bool: return s.kind != "asdic_ping" and s.peak > 0.10)
		silence = silence + 1.0 if ships.is_empty() else 0.0
		longest_silence = maxf(longest_silence, silence)
		if not ships.is_empty():
			var at: Dictionary = ships[int(now / 30.0) % ships.size()]
			world.command("hydrophone_sweep", {"on": false})
			world.command("hydrophone_train", {"bearing_deg": at.bearing_deg})
			watch.hear(heard, now)
			var one := watch.entry(watch.on)
			if not one.is_empty():
				if one.change != 0 and one.change != was.get(watch.on, 0):
					changes += 1
				was[watch.on] = one.change
		# The other man at the tubes.
		var risky: bool = world.clock.time_s() > world.ordnance.reverb_until and world.ships.any(func(s: SimShip) -> bool: return s.is_escort() and not s.sunk and s.speed < LISTENS_KN and world.distance_to(s) < NEAR_M)
		var tube := {}
		for t: Dictionary in world.tubes.snapshot(world).tubes:
			if t.state == "ready":      # nobody means to fire now, so he shuts the bow cap
				world.command("tube_ready", {"tube": t.id, "ready": false})
			if t.kind == "internal" and (t.state == "service" or t.state == "loaded" and not t.checked) and (tube.is_empty() or t.state == "service"):
				tube = t
		var busy := false
		if not tube.is_empty() and (not risky or tube.get("stage") == "check"):
			busy = world.command("torpedo_service", {"tube": tube.id}).get("ok", false)
		if tube.is_empty() and none_left < 0.0 and now > began + 5.0:
			none_left = now - began
		if tube.is_empty() or not busy and world.tubes.loading != 0:      # with none to look over, or the gear in use, he loads
			var at := world.tubes.loading
			if at == 0:
				for t: Dictionary in world.tubes.snapshot(world).tubes:
					if at == 0 and t.kind == "internal" and t.state == "empty" and world.command("tube_load", {"tube": t.id}).get("ok", false):
						at = t.id
			if at != 0 and not risky:
				busy = world.command("lend_hand", {"target": "tube_%d" % at}).get("ok", false)
		worked += float(busy)
		waiting = 0.0 if busy else waiting + 1.0
		longest_wait = maxf(longest_wait, waiting)
	loaded = world.tubes.snapshot(world).tubes.filter(func(t: Dictionary) -> bool: return t.kind == "internal" and t.state in ["ready", "loaded"]).size()
	if began < 0.0:
		_lines[index] = "NONE %s %d: no hunt in %.0f min, fired %s, %s" % [name, index % _seeds + 1, world.clock.time_s() / 60.0, crew.fired_at, world.outcome.keys()]
	else:
		_lines[index] = "HUNT %s %d: %.0f min%s | listener: longest with nothing to hear %.1f min, %d changes of speed | %d torpedoes left in the tubes: worked %.1f min, longest wait %.1f min, all looked over after %s, %d loaded at the end" % [name, index % _seeds + 1,
			(world.clock.time_s() - began) / 60.0, "" if world.boat.alive else " LOST", longest_silence / 60.0, changes, left, worked / 60.0, longest_wait / 60.0, "%.0f min" % (none_left / 60.0) if none_left >= 0.0 else "never", loaded]
