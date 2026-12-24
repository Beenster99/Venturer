extends SceneTree
## Long patrols with nobody looking, to find crashes, impossible values, stuck states and memory that keeps growing.
## Half the time a sensible crew plays; the rest of the time somebody gives any order in the book, with any argument.
## Every four hours of the patrol all is put back in order, and the boat must then surface, dive and move as told.
##   godot --headless --script res://sim/crew/run_soak.gd -- [area=off_norway] [boat=t_class] [hours=24] [seed=1] [date=] [fuzz=1]

var _wrong := {}
var _luck := RandomNumberGenerator.new()


func _initialize() -> void:
	var o := {"area": "off_norway", "boat": "t_class", "hours": "24", "seed": "1", "date": "", "fuzz": "1"}
	for arg in OS.get_cmdline_user_args():
		if "=" in arg:
			o[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	_luck.seed = int(o.seed)
	var options := {"seed": int(o.seed), "boat": o.boat, "date": o.date}
	var w := SimWorld.create(o.area, options)
	var crew := SimTestCrew.new(w, "adaptive")
	crew.stay_s = 1.0e9
	var memory: Array = []
	var saves: Array = []
	var slowest := 0
	var mended := 0
	var orders := 0
	var patrols := 1
	for second in int(o.hours) * 3600:
		var from := Time.get_ticks_usec()
		for i in 5:
			w.tick()
		slowest = maxi(slowest, Time.get_ticks_usec() - from)
		if not w.boat.alive or w.boat.hull < 0.25 or not w.outcome.is_empty():
			if not w.outcome.is_empty():
				# Start again where she was; one world per patrol, as in the game.
				patrols += 1
				options.seed += 100
				w = SimWorld.create(o.area, options)
				crew = SimTestCrew.new(w, "adaptive")
				crew.stay_s = 1.0e9
			else:
				_mend(w)
				mended += 1
		var wild: bool = o.fuzz == "1" and int(second / 1800.0) % 2 == 1
		if not wild:
			crew.step()
		elif second % 7 == 0:
			_any_order(w)
			orders += 1
		if second % 20 == 0:
			_check(w)
		if second % 14400 == 14399:
			_can_she_still(w)
			memory.append(snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1))
			var save := w.save_state()
			saves.append(var_to_bytes(save).size() / 1024)
			w = SimWorld.from_save(bytes_to_var(var_to_bytes(save)))
			crew = SimTestCrew.new(w, "adaptive")
			crew.stay_s = 1.0e9
	print("SOAK %s %s seed %s: %s h in %d patrols, mended %d, wild orders %d, slowest second %.1f ms, memory MB %s, save kB %s, ships %d | %s" % [o.area, o.boat, o.seed, o.hours, patrols, mended, orders, slowest / 1000.0, memory, saves, w.ships.size(), "nothing wrong" if _wrong.is_empty() else str(_wrong)])
	quit()


func _say(what: String) -> void:
	_wrong[what] = _wrong.get(what, 0) + 1


func _mend(w: SimWorld) -> void:
	w.boat.hull = 1.0
	for c: Dictionary in w.boat.compartments.values():
		c.merge({"water": 0.0, "leak": 0.0, "fire": 0.0, "smoke": 0.0, "power": true}, true)
	for e: Dictionary in w.boat.equipment.values():
		e.condition = 1.0


func _any_order(w: SimWorld) -> void:
	var names: Array = SimCommands.CATALOGUE.keys()
	var name: String = names[_luck.randi() % names.size()]
	if name == "end_patrol" and _luck.randf() < 0.95:
		return
	var args := {}
	for key: String in SimCommands.CATALOGUE[name].args:
		var rule: Dictionary = SimCommands.CATALOGUE[name].args[key]
		match rule.kind:
			"number": args[key] = _luck.randf_range(maxf(rule.min, -20000.0), minf(rule.max, 20000.0))
			"bool": args[key] = _luck.randf() < 0.5
			"choice": args[key] = rule.options[_luck.randi() % rule.options.size()]
			"list":
				var list: Array = []
				for i in 2 * _luck.randi_range(0, 3):
					list.append(_luck.randf_range(-9000.0, 9000.0))
				args[key] = list if key == "points" else [_luck.randi_range(1, 8)]
			"text":
				var known: Array = ["", "A", "B", "nothing"] + w.boat.compartments.keys() + w.boat.equipment.keys() + w.rooms.doors.keys() + w.sensors.contacts.map(func(c: Dictionary) -> String: return c.id) + w.flotsam.objects.map(func(f: Dictionary) -> String: return f.id) + w.requests.list.map(func(r: Dictionary) -> String: return r.id)
				args[key] = known[_luck.randi() % known.size()]
	var said: Dictionary = w.command(name, args, _luck.randi_range(1, 3))
	if not said.has("ok") or not said.ok and said.reason == "":
		_say("%s refused with no reason" % name)


func _check(w: SimWorld) -> void:
	var b := w.boat
	for key: String in ["x", "y", "depth", "heading", "speed", "battery", "air", "hp_air", "fuel", "hull", "pitch", "roll", "trim_t"]:
		if not is_finite(b.get(key)):
			_say("boat %s is not a number" % key)
	for key: String in ["battery", "air", "hp_air", "fuel", "hull", "main_ballast"]:
		if b.get(key) < -0.001 or b.get(key) > 1.001:
			_say("boat %s out of 0 to 1" % key)
	if absf(b.speed) > 25.0 or b.depth < 0.0 or b.depth > w.chart_depth(b.x, b.y) + 1.5 and w.chart_depth(b.x, b.y) > b.spec().draught_m:
		_say("boat speed %.0f, depth %.0f of %.0f" % [b.speed, b.depth, w.chart_depth(b.x, b.y)])
	for s: SimShip in w.ships:
		if not is_finite(s.x) or not is_finite(s.y) or not is_finite(s.speed) or absf(s.speed) > 40.0:
			_say("%s: speed %.0f" % [s.spec_id, s.speed])
		if not s.sunk and s.sinking <= 0.0 and w.terrain.land_m(s.x, s.y) > 3.0:
			_say("%s is on land (%s)" % [s.spec_id, "at anchor" if s.anchored else s.state])
	var bad := _odd(w.snapshot(), "")
	if bad == "":
		bad = _odd(w.scene_state(), "scene")
	if bad != "":
		_say("not a number: " + bad)
	if w.sensors.contacts.size() > 120 or w.ships.size() > 90 or w.signals.size() > 60 or w.ordnance.torpedoes.size() > 40:
		_say("a list keeps growing: %d contacts, %d ships, %d signals" % [w.sensors.contacts.size(), w.ships.size(), w.signals.size()])


func _odd(v: Variant, where: String) -> String:
	if v is float and is_nan(v):
		return where
	if v is Dictionary:
		for key: Variant in v:
			var found := _odd(v[key], where + "." + str(key))
			if found != "":
				return found
	elif v is Array:
		for one: Variant in v:
			var found := _odd(one, where + "[]")
			if found != "":
				return found
	return ""


## A sound boat with full stores and nobody about must do as she is told, whatever was done to her before.
func _can_she_still(w: SimWorld) -> void:
	_mend(w)
	w.command("cancel_fire")
	var b := w.boat
	b.battery = 0.9
	b.air = 0.9
	b.hp_air = 1.0
	w.ships.clear()
	w.sensors.contacts.clear()
	w.fire_control.target = ""
	w.air.planes.clear()
	w.air.next_s = maxf(w.air.next_s, w.clock.time_s() + 4000.0)
	w.ordnance.charges.clear()
	w.ordnance.torpedoes.clear()
	for key: String in ["helm", "depth", "trim", "engines", "repair"]:
		w.command("assist", {"job": key, "on": true})
	for step: Array in [["surface", {}, "surface"], ["telegraph", {"order": "half"}, "move"], ["dive", {}, "dive"], ["surface", {}, "surface again"]]:
		var said: Dictionary = w.command(step[0], step[1])
		if not said.ok and not (step[0] == "surface" and b.surfaced()):
			_say("cannot %s: %s" % [step[2], said.reason])
		if step[0] != "telegraph" and b.telegraph in ["stop", "silent"]:
			w.command("telegraph", {"order": "slow"})
		for i in 5 * 900:
			w.tick()
		var fine: bool = {"surface": b.surfaced() or b.depth_rate < -0.05, "surface again": b.surfaced() or b.depth_rate < -0.05, "move": absf(b.speed) > 2.0, "dive": not b.surfaced() and b.depth < b.spec().periscope_depth_m + 12.0}[step[2]]
		if not fine and b.alive and w.chart_depth(b.x, b.y) > b.spec().periscope_depth_m + 15.0:
			_say("will not %s: depth %.0f of %.0f, speed %.1f, telegraph %s, %s, ballast %.1f vents %s rising %s bottomed %s, trim %.0f water %.0f" % [step[2], b.depth, w.chart_depth(b.x, b.y), b.speed, b.telegraph, b.propulsion, b.main_ballast, b.main_vents_open, b.rising, b.bottomed, b.trim_t, b.water_t()] + ("" if fine or b.speed > 1.0 else " motors %s powered %s grouped %s in %.0f s, sides %s" % [b.condition("motors"), b.powered("motors"), w.battery.grouping, w.battery.regroup_s, w.machinery.snapshot(w)]))
