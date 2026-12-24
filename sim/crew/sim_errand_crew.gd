class_name SimErrandCrew
extends SimTestCrew
## A simulated crew that tries to do what the staff asked, and leaves off whenever the evidence turns against it.
## It judges the beach as players might: it waits a while for a light, and a wrong letter is a reason to go home.

const STAND_OFF_M := 1300.0

var stage := "going"         ## going, waiting, away, done
var log_lines: Array = []
var careful := true          ## goes in only for the right letter
var _since := 0.0
var _seaward := Vector2.ZERO


func _init(for_world: SimWorld) -> void:
	super(for_world, "adaptive")
	stay_s = 1.0e9
	var way := deg_to_rad(world.terrain.coast().bearing_deg + 180.0) if world.terrain.has_coast() else 0.0
	_seaward = Vector2(sin(way), cos(way))


func step() -> void:
	if world.clock.time_s() < _next_s or not world.outcome.is_empty():
		return
	_now = world.clock.time_s()
	_s = world.snapshot()
	var hunter := _hunter()
	var threat: bool = _s.threat.level in ["hunted", "under_attack"] or not _s.aircraft.is_empty() or not hunter.is_empty() and hunter.range_m < 4500.0
	var asked: Array = _s.requests.list
	if threat or asked.is_empty() or stage == "done":
		super()
		return
	_next_s = _now + 1.0
	_engineering()
	var r: Dictionary = asked[0]
	if r.place == null or r.result != null and stage != "away":
		_turn_for_home()
		return
	if r.kind == "look":
		_look_in(r)
	else:
		_to_the_beach(r)


func _say(text: String) -> void:
	log_lines.append("%.1f h: %s" % [_now / 3600.0, text])


func _turn_for_home() -> void:
	stage = "done"
	stay_s = 0.0
	_say("done")
	world.command("signal_lamp", {"on": false}, player)
	world.command("periscope", {"raise": "none"}, player)
	if world.boat.surfaced():
		world.command("dive", {}, player)


func _go_to(x: float, y: float, near: float) -> bool:
	var gap := world.distance_to_point(x, y)
	if gap < near:
		world.command("telegraph", {"order": "stop"}, player)
		return true
	world.command("helm", {"heading_deg": world.bearing_to_point(x, y)}, player)
	return false


## By day under water, at night on the surface.
func _to_the_beach(r: Dictionary) -> void:
	var dark: bool = _s.environment.daylight < 0.05
	var at := Vector2(r.place.x_m, r.place.y_m) + _seaward * STAND_OFF_M
	if stage == "going":
		var far: bool = world.distance_to_point(at.x, at.y) > 5000.0
		if world.boat.surfaced() and not dark and not far:
			world.command("dive", {}, player)
		elif not world.boat.surfaced() and dark:
			world.command("surface", {}, player)
		world.command("propulsion", {"mode": "diesel" if world.boat.surfaced() and far else "motor"}, player)
		world.command("telegraph", {"order": "half" if world.boat.surfaced() else "slow"}, player)
		if _go_to(at.x, at.y, 250.0) and dark:
			stage = "waiting"
			_since = _now
			_say("off the beach")
	elif stage == "waiting":
		world.command("telegraph", {"order": "stop"}, player)
		if not dark:
			_say("it is getting light")
			_turn_for_home()
			return
		if not world.boat.surfaced():
			world.command("surface", {}, player)
			return
		var right := false
		var wrong := false
		for fact: String in r.facts:
			right = right or fact.ends_with("the letter %s." % r.letter)
			wrong = wrong or "the letter" in fact and not fact.ends_with("the letter %s." % r.letter)
		if wrong or not right and _now - _since > 4200.0 and careful:
			_say("wrong letter" if wrong else "no light")
			_turn_for_home()
		elif right or not careful:
			var said := world.command("folboat_launch", {"request": r.id}, player)
			if said.ok:
				stage = "away"
				_since = _now
				_say("folboat ordered away")
			elif _now - _since > 7200.0:
				_say(said.reason)
				_turn_for_home()
	elif stage == "away":
		world.command("telegraph", {"order": "stop"}, player)
		if not world.boat.surfaced():
			world.command("surface", {}, player)
		if world.requests.snapshot().folboat == "aboard":
			_say("folboat back, or never left")
			_turn_for_home()
			return
		for o: Dictionary in _s.sea.objects:
			if o.kind == "folboat" and o.alongside and o.picking_up <= 0.0 and _now - _since > 600.0:
				world.command("pick_up", {"object": o.id}, player)
		if _now - _since > 9000.0:
			_say("no folboat")
			_turn_for_home()


func _look_in(r: Dictionary) -> void:
	var at := Vector2(r.place.x_m, r.place.y_m) + _seaward * 2600.0
	if world.boat.surfaced() and world.distance_to_point(at.x, at.y) < 9000.0:
		world.command("dive", {}, player)
	if not world.boat.surfaced():
		world.command("depth", {"depth_m": world.boat.spec().periscope_depth_m}, player)
	world.command("telegraph", {"order": "half" if world.boat.surfaced() else "slow"}, player)
	var there := _go_to(at.x, at.y, 400.0)
	if world.distance_to_point(r.place.x_m, r.place.y_m) < 5000.0 and _s.environment.daylight > 0.3:
		var up := int(_now) % 90 < 25
		world.command("periscope", {"raise": "search" if up else "none"}, player)
		world.sensors.scope_wanted_bearing = world.bearing_to_point(r.place.x_m, r.place.y_m) + sin(_now * 0.3) * 12.0
		if up and int(_now) % 5 == 0:
			world.command("observe", {}, player)
	if there and _since == 0.0:
		_since = _now
		_say("off the anchorage")
	if there and _now - _since > 3600.0:
		_turn_for_home()
