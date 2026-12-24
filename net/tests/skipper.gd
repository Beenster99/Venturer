class_name TestSkipper
extends SimWorld
## Lets one of the rules' own simulated crews do the thinking for pretend players who work the real controls. It looks like
## the world to that crew, but an order given to it is only written down in `wants`, for somebody to walk over and carry out.

const LASTING := ["helm", "telegraph", "depth", "surface", "dive", "crash_dive", "propulsion", "silent_running", "signal_lamp"]
const DEPTHS := ["depth", "surface", "dive", "crash_dive"]
const PASSING := ["folboat_launch", "pick_up", "gun", "gun_target", "report_contact", "look", "end_patrol"]
const FORGET_MS := 2500

var real: SimWorld
var crew: Errand
var wants := {}              ## order: {args, at_ms}


func _init(world: SimWorld = null) -> void:
	real = world
	if real == null:
		return
	_borrow()
	crew = Errand.new(self)
	crew.skipper = self


func _borrow() -> void:
	for part: String in _PARTS + ["ships", "environment", "terrain", "stats", "outcome", "assist", "seabed", "skills", "stakes", "training", "theatre"]:
		set(part, real.get(part))


func think() -> void:
	_borrow()
	crew.step()
	for name: String in wants.keys():
		if name in PASSING and Time.get_ticks_msec() - wants[name].at_ms > FORGET_MS:
			wants.erase(name)


func snapshot(sections: Array = SECTIONS) -> Dictionary:
	return real.snapshot(sections)


func command(name: String, args: Dictionary = {}, _player: int = 0) -> Dictionary:
	if name not in LASTING and name not in PASSING:
		return SimCommands.OK
	if name in DEPTHS:
		for other: String in DEPTHS:
			if other != name:
				wants.erase(other)
	wants[name] = {"args": args.duplicate(), "at_ms": Time.get_ticks_msec()}
	match name:
		"folboat_launch":
			return SimCommands.OK if real.requests.snapshot().folboat != "aboard" else SimCommands.no("not yet")
		"report_contact":
			var told: bool = real.requests.list.any(func(r: Dictionary) -> bool: return r.kind == "report" and r.result != null)
			return SimCommands.OK if told else SimCommands.no("not yet")
	return SimCommands.OK


## The crew that carries out what the staff asks. Attacks are left to the pretend players themselves.
class Errand extends SimErrandCrew:
	var skipper: TestSkipper
	var attacking := false
	var _escort_seen_s := -1.0e9

	func step() -> void:
		var due := world.clock.time_s() >= _next_s
		super()
		if due and world.boat.bottomed and not world.boat.surfaced():
			world.command("depth", {"depth_m": maxf(world.boat.depth - 15.0, 14.0)}, player)      # she does not steam through the mud
			world.command("telegraph", {"order": "slow"}, player)
		if due:
			attacking = aim in ["attack", "defend"] and not _prey().is_empty()

	func _engineering() -> void:
		pass   # the sailors see to it

	## Sent to land, fetch or find somebody, she lets passing ships go: a fight brings hunters down on the errand.
	func _change(to: String) -> void:
		var after_ships: bool = _s.get("requests", {}).get("list", []).any(func(r: Dictionary) -> bool: return r.kind in ["ship", "uboat", "report", "line", "harbour"])
		super("hide" if to == "attack" and not after_ships else to)

	## Looks for the men from the surface, but where an escort has been about she waits for the dark, dived.
	func _search(r: Dictionary) -> void:
		var escort := _live_contacts().any(func(c: Dictionary) -> bool: return _escort_odds(c) > 0.5 and c.range_m < 11000.0)
		if escort:
			_escort_seen_s = _now
		if _s.environment.daylight < 0.05 or _now - _escort_seen_s > 6.0 * 3600.0:
			world.command("silent_running", {"on": false}, player)
			super(r)
			return
		if world.boat.surfaced():
			world.command("dive", {}, player)
		# Deep and quiet nobody finds her, and the clock may run faster. Over the place she stops and listens.
		world.command("depth", {"depth_m": 40.0}, player)
		world.command("silent_running", {"on": true}, player)
		world.command("telegraph", {"order": "stop" if _go_to(r.place.x_m, r.place.y_m, 500.0) else "slow"}, player)

	## Nobody lies close under an enemy shore all afternoon. She waits two miles off for the dark.
	func _to_the_beach(r: Dictionary) -> void:
		var out := Vector2(r.place.x_m, r.place.y_m) + _seaward * STAND_OFF_M
		if stage == "going" and _s.environment.daylight >= 0.05 and world.distance_to_point(out.x, out.y) < 4500.0:
			if world.boat.surfaced():
				world.command("dive", {}, player)
			world.command("telegraph", {"order": "stop"}, player)
			return
		super(r)

	func _work_periscope(_choice: String) -> void:
		pass

	func _consider_firing() -> void:
		salvoes = int(world.stats.fired > 0)

	func _look_in(r: Dictionary) -> void:
		var at := Vector2(r.place.x_m, r.place.y_m) + _seaward * 2600.0
		if world.boat.surfaced() and world.distance_to_point(at.x, at.y) < 9000.0:
			world.command("dive", {}, player)
		if not world.boat.surfaced():
			world.command("depth", {"depth_m": world.boat.spec().periscope_depth_m}, player)
		world.command("telegraph", {"order": "half" if world.boat.surfaced() else "slow"}, player)
		var there := _go_to(at.x, at.y, 400.0)
		if world.distance_to_point(r.place.x_m, r.place.y_m) < 5000.0 and _s.environment.daylight > 0.3:
			world.command("look", {"bearing_deg": world.bearing_to_point(r.place.x_m, r.place.y_m)}, player)
		if there and _since == 0.0:
			_since = _now
			_say("off the anchorage")
		if there and _now - _since > 3600.0:
			_turn_for_home()
