class_name SimErrandCrew
extends SimTestCrew
## A simulated crew that tries to do what the staff asked, and leaves off whenever the evidence turns against it.
## It judges the beach as players might: it waits a while for a light, and a wrong letter is a reason to go home.

const STAND_OFF_M := 1300.0

var stage := "going"         ## going, waiting, away, done
var log_lines: Array = []
var wanted := ""             ## the request it has come for, when there are several
var careful := true          ## goes in only for the right letter
var _since := 0.0
var _moving_s := 0.0
var _backing_until := -1.0
var _round_it := 0.0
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
	if _off_the_rocks():
		return
	var hunter := _hunter()
	var threat: bool = _s.threat.level in ["hunted", "under_attack"] or not _s.aircraft.is_empty() or not hunter.is_empty() and hunter.range_m < 4500.0
	var asked: Array = _s.requests.list
	if threat or asked.is_empty() or stage == "done":
		super()
		return
	_next_s = _now + 1.0
	_engineering()
	var r: Dictionary = asked[0]
	for one: Dictionary in asked:
		if one.id == wanted:
			r = one
	if r.kind in ["ship", "uboat", "report", "line"]:
		_lie_in_wait(r)
		return
	if r.place == null or r.result != null and stage != "away" and r.kind not in ["survey", "shell", "harbour"]:
		_turn_for_home()
		return
	match r.kind:
		"look":
			_look_in(r)
		"rescue":
			_search(r)
		"shell":
			_bombard(r)
		"beacon":
			_show_a_light(r)
		"harbour":
			if world.stats.fired > 0 or stage == "waiting" and _now - _since > 5400.0:
				_turn_for_home()
			elif world.distance_to_point(r.place.x_m, r.place.y_m) > 3600.0:
				_look_in(r)
			else:
				if stage == "going":
					stage = "waiting"
					_since = _now
				super()
		"survey":
			if _s.environment.daylight > 0.3 and not r.facts.any(func(f: String) -> bool: return "photographed" in f):
				_look_in(r)
			elif stage != "away" and world.requests.party.is_empty():
				_turn_for_home()
			else:
				_since = maxf(_since, 1.0)
				_to_the_beach(r)
		_:
			_to_the_beach(r)


## Engines ahead and no way on her means that she is aground: astern for a while, and round it.
func _off_the_rocks() -> bool:
	if _now < _backing_until:
		_next_s = _now + 1.0
		if _now > _backing_until - 400.0:
			world.command("telegraph", {"order": "half"}, player)
			world.command("helm", {"heading_deg": _round_it}, player)
		return true
	if absf(world.boat.speed) > 0.3 or world.boat.telegraph in ["stop", "silent", "slow_astern"]:
		_moving_s = _now
	elif _now - _moving_s > 90.0:
		_moving_s = _now
		_round_it = SimUnits.wrap360(world.boat.heading + 80.0)
		_backing_until = _now + 600.0
		world.command("telegraph", {"order": "slow_astern"}, player)
	return false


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
		var right: bool = r.kind in ["survey", "raid"]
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
		if _now - _since > (9000.0 if r.kind != "raid" else 13000.0):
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


## Has the ordinary crew hunt whatever comes by, and tells base about a great ship before anything else.
func _lie_in_wait(r: Dictionary) -> void:
	if r.kind in ["report", "line"] and r.result == null:
		for c: Dictionary in _s.contacts:
			if "Heavy cruiser" in c.description or "Battleship" in c.description or "Light cruiser" in c.description:
				if not world.boat.surfaced():
					world.command("surface", {}, player)
				if world.command("report_contact", {"contact": c.id}, player).ok:
					_say("reported %s" % c.description)
				return
	if r.result != null and not (r.kind == "line" and "reported" in r.result) or _now > 13.0 * 3600.0:
		_turn_for_home()
		return
	super.step()


## Out from the place given, in a widening square, as anybody would.
func _search(r: Dictionary) -> void:
	for o: Dictionary in _s.sea.objects:
		if o.kind == "raft":
			if o.alongside:
				world.command("telegraph", {"order": "stop"}, player)
				if o.picking_up <= 0.0:
					world.command("pick_up", {"object": o.id}, player)
			else:
				world.command("helm", {"heading_deg": o.bearing_deg}, player)
				world.command("telegraph", {"order": "half" if o.range_m > 500.0 else "slow"}, player)
			return
	if not world.boat.surfaced():
		world.command("surface", {}, player)
	world.command("propulsion", {"mode": "diesel"}, player)
	world.command("telegraph", {"order": "half"}, player)
	var step_of := int(_since)
	var ring := 1500.0 * (1 + step_of / 4)
	var corner: Vector2 = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)][step_of % 4]
	if _go_to(r.place.x_m + corner.x * ring * 0.7, r.place.y_m + corner.y * ring * 0.7, 400.0):
		_since += 1.0
	if _since > 14.0:
		_say("not found")
		_turn_for_home()


## In at dusk or by day, near enough for the gun, and out again before anybody comes.
func _bombard(r: Dictionary) -> void:
	var off := Vector2(r.place.x_m, r.place.y_m) + _seaward * 2600.0
	var near := world.distance_to_point(off.x, off.y) < 500.0
	if stage == "going":
		if world.boat.surfaced() and world.distance_to_point(off.x, off.y) < 7000.0:
			world.command("dive", {}, player)
		world.command("telegraph", {"order": "half" if world.boat.surfaced() else "slow"}, player)
		if _go_to(off.x, off.y, 500.0) or near:
			stage = "waiting"
			_since = _now
			world.command("surface", {}, player)
			_say("off the target")
		return
	world.command("telegraph", {"order": "slow"}, player)
	world.command("helm", {"heading_deg": world.bearing_to_point(r.place.x_m, r.place.y_m) + 90.0}, player)
	if world.boat.surfaced():
		world.command("gun", {"man": true}, player)
		if r.target.seen:
			world.command("gun_target", {"contact": r.id, "fire": true}, player)
	if r.target.state == "destroyed" or _s.weapons.gun.rounds == 0 or _now - _since > 2400.0:
		_say("%s, %d rounds left" % [r.target.state, _s.weapons.gun.rounds])
		_turn_for_home()


func _show_a_light(r: Dictionary) -> void:
	if world.boat.surfaced() and _now < r.window.from_s - 600.0 and world.distance_to_point(r.place.x_m, r.place.y_m) < 7000.0:
		world.command("dive", {}, player)
	world.command("telegraph", {"order": "half" if world.boat.surfaced() else "slow"}, player)
	_go_to(r.place.x_m, r.place.y_m, 300.0)
	if _now > r.window.from_s - 400.0:
		if not world.boat.surfaced():
			world.command("surface", {}, player)
		elif _now > r.window.from_s:
			world.command("signal_lamp", {"on": true}, player)
	if _now > r.window.to_s + 10.0:
		_turn_for_home()
