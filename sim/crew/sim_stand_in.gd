class_name SimStandIn
extends RefCounted
## Sailors who run a station nobody is at. They know only the snapshot and use the same orders as a
## player. They follow the crew's declared stance and never fire unless a player gives the order.
##
##   var hand := SimStandIn.new(world, ["helm", "engineering"])
##   hand.step()        # once a simulated second, or more often; it paces itself

const PACE_S := 3.0
const SECTIONS := ["clock", "boat", "systems", "damage", "contacts", "weapons", "solution", "periscope", "threat", "environment", "noise"]

var world: SimWorld
var stations: Array = []
var stance := ""             ## leave empty to follow the crew's declared stance
var player := 0

var _next_s := -1.0
var _s := {}
var _now := 0.0
var _look_at := 0.0
var _looking_since := -1.0
var _dodge_until := -1.0
var _dodge_course := 0.0
var _sprint_until := -1.0
var _side := 0.0
var _catching := false
var _firing := -1.0
var _firing_since := 0.0
var _said := {}


func _init(for_world: SimWorld, at_stations: Array = ["helm", "sensors", "attack", "engineering"]) -> void:
	world = for_world
	stations = at_stations


func step() -> void:
	_now = world.clock.time_s()
	if _now < _next_s or not world.outcome.is_empty():
		return
	_next_s = _now + PACE_S
	_s = world.snapshot(SECTIONS)
	var choice := stance if stance != "" else world.stance
	if "engineering" in stations:
		_engineering()
	if "sensors" in stations and not world.assist.hydrophone:
		_order("hydrophone_sweep", {"on": true})
	if "attack" in stations:
		_attack_station(choice)
	if "helm" in stations:
		_helm(choice)


## Gives an order once, not every few seconds.
func _order(name: String, args: Dictionary = {}) -> bool:
	var key := name + (str(args.get("compartment", args.get("target", args.get("tube", "")))))
	if _said.has(key) and _said[key][0] == args and _now - _said[key][1] < 30.0:
		return true
	var ok: bool = world.command(name, args, player).ok
	if ok:
		_said[key] = [args.duplicate(), _now]
	return ok


# --- the picture ------------------------------------------------------------

func _live_contacts() -> Array:
	return _s.contacts.filter(func(c: Dictionary) -> bool: return c.status in ["tracked", "fading"])


func _fighting_odds(c: Dictionary) -> float:
	var odds := 0.0
	for m in c.matches:
		if SimData.ship(m.ship_id).type != "merchant":
			odds += m.likelihood
	return odds


func _hunter() -> Dictionary:
	var best := {}
	for c in _live_contacts():
		if _fighting_odds(c) > 0.55 and (best.is_empty() or c.range_m < best.range_m):
			best = c
	return best


func _prey() -> Dictionary:
	var best := {}
	for c in _live_contacts():
		if _fighting_odds(c) < 0.45 and (best.is_empty() or c.identity > best.identity):
			best = c
	return best


func _threatened() -> bool:
	return _s.threat.level in ["hunted", "under_attack"]


# --- engineering ------------------------------------------------------------

func _engineering() -> void:
	var y: Dictionary = _s.systems
	if y.q_tank > 0.9 and _s.boat.depth_m > _s.boat.periscope_depth_m - 1.0:
		_order("q_tank", {"flood": false})
	var water := 0.0
	for c in _s.damage.compartments:
		water += c.water_t
	_catch_her(y)
	var hunted := _threatened()
	for c in _s.damage.compartments:
		var wanted: bool = c.water_t > 0.3 and (not hunted or water > 12.0 or _s.boat.surfaced)
		if wanted != c.pump:
			_order("bilge_pump", {"compartment": c.id, "on": wanted})
	var free: int = _s.damage.teams_free
	if free <= 0:
		return
	var jobs: Array = []
	for c in _s.damage.compartments:
		if c.leak_tps > 0.0 and c.teams == 0:
			jobs.append([2.0 + c.leak_tps * 20.0, c.id])
	var matters := {"motors": 1.9, "after_planes": 1.7, "steering": 1.6, "fore_planes": 1.4, "ballast_pump": 1.4, "battery": 1.4, "hydrophone": 1.3, "hp_air": 1.3, "tubes": 1.0}
	for e in _s.damage.equipment:
		if e.condition < 0.9 and e.teams == 0 and (not hunted or not e.works):
			jobs.append([matters.get(e.id, 0.7) * (1.0 if not e.works else 0.4), e.id])
	jobs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for job in jobs.slice(0, free):
		_order("repair", {"target": job[1], "teams": 1})


## She is sinking and the planes cannot hold her: speed first, then air in the tanks.
func _catch_her(systems: Dictionary) -> void:
	var b: Dictionary = _s.boat
	if b.surfaced or b.ordered_depth_m == null:
		return
	var below: float = b.depth_m - maxf(b.ordered_depth_m, b.periscope_depth_m)
	if below > 9.0 and b.depth_rate_mps > 0.02:
		_catching = true
		world.command("silent_running", {"on": false}, player)
		world.command("telegraph", {"order": "full" if b.depth_m > b.test_depth_m else "half"}, player)
		if b.depth_m > b.test_depth_m + 12.0 and not systems.blowing:
			world.command("main_vents", {"open": false}, player)
			world.command("blow_main", {"on": true}, player)
	elif _catching:
		if systems.blowing and b.depth_rate_mps < -0.3:
			world.command("blow_main", {"on": false}, player)
		if below < 3.0:
			_catching = false
			world.command("main_vents", {"open": true}, player)
			_said.clear()


# --- attack team ------------------------------------------------------------

func _target(choice: String) -> Dictionary:
	return _hunter() if choice == "defend" else (_prey() if choice == "attack" else {})


func _attack_station(choice: String) -> void:
	var target := _target(choice)
	var shallow: bool = absf(_s.boat.depth_m - _s.boat.periscope_depth_m) < 1.6
	var has_ideas: bool = choice in ["attack", "defend"] and not target.is_empty()
	if has_ideas and choice == "defend":
		_make_tubes_ready(target)
	if not has_ideas or not shallow or _dodge_until > _now:
		if _s.periscope.raised != null:
			world.command("periscope", {"raise": "none"}, player)
		_looking_since = -1.0
		return
	if world.fire_control.target != target.id:
		_order("solution_target", {"contact": target.id})
	elif not _s.solution.inputs.is_empty():
		world.command("solve", {}, player)
	_make_tubes_ready(target)
	if _looking_since < 0.0:
		if _now >= _look_at or _s.solution.fire_order != null:
			world.command("periscope", {"raise": "attack" if target.range_m < 3500.0 and world.boat.works("attack_periscope") else "search"}, player)
			world.command("periscope_zoom", {"high": target.bearing_err_deg < 2.5}, player)
			world.command("periscope_train", {"bearing_deg": SimUnits.wrap360(target.bearing_deg)}, player)
			_looking_since = _now
		return
	world.command("periscope_train", {"bearing_deg": SimUnits.wrap360(target.bearing_deg)}, player)
	if _s.periscope.height < 0.95:
		if _now - _looking_since > 20.0:
			_look_down(target)
		return
	var looked := false
	if _s.periscope.on_contact == target.id:
		looked = world.command("observe", {}, player).ok
		if looked:
			world.command("solution_target", {"contact": target.id}, player)
			world.command("solve", {}, player)
	elif _now - _looking_since > 12.0:
		world.command("periscope_zoom", {"high": false}, player)
	if _s.solution.fire_order != null and _now - _looking_since < 90.0:
		return
	if looked or _now - _looking_since > 24.0:
		_look_down(target)


func _look_down(target: Dictionary) -> void:
	world.command("periscope", {"raise": "none"}, player)
	_looking_since = -1.0
	_look_at = _now + (8.0 if _fighting_odds(target) > 0.5 else clampf(target.range_m / 45.0, 28.0, 120.0))


func _make_tubes_ready(target: Dictionary) -> void:
	if target.range_m > 6000.0:
		return
	var ship := SimData.ship(target.matches[0].ship_id)
	_order("torpedo_depth", {"depth_m": clampf(ship.draught_m * 0.6, 1.5, 5.0)})
	for t in _s.weapons.tubes:
		if t.state == "loaded":
			_order("tube_ready", {"tube": t.id, "ready": true})


# --- helm and depth ---------------------------------------------------------

func _helm(choice: String) -> void:
	if _catching:
		return
	var hunter := _hunter()
	var fighting: bool = choice == "defend" and not hunter.is_empty() and hunter.range_m > 380.0 and _s.weapons.tubes.any(func(t: Dictionary) -> bool: return t.state == "ready")
	if not fighting and _dodge(hunter):
		return
	match choice:
		"attack", "defend":
			var target := _target(choice)
			if target.is_empty():
				if _threatened():
					_go_quiet(hunter)
				return
			_go_periscope_depth()
			if choice == "attack":
				_approach(target)
			else:
				_face(target)
		"run": _run_for_it(hunter)
		"hide": _go_quiet(hunter)


## Charges are coming: use speed while she is too close and too fast to hear it.
func _dodge(hunter: Dictionary) -> bool:
	if _now < _dodge_until:
		return true
	# A crew that is hiding keeps silent until the charges are falling, when nobody can hear them move.
	var hiding: bool = stance == "hide" or (stance == "" and world.stance == "hide")
	if hiding and not _s.threat.charges_in_water:
		return false
	if hunter.is_empty() or not _threatened() or hunter.range_m > 650.0 or hunter.speed_kn < 13.0 or _s.boat.surfaced:
		return false
	var way: float = hunter.course_deg + (75.0 if SimUnits.wrap180(_s.boat.heading_deg - hunter.course_deg) > 0.0 else -75.0)
	_dodge_course = SimUnits.wrap360(way)
	world.command("silent_running", {"on": false}, player)
	world.command("telegraph", {"order": "full" if _s.systems.battery > 0.25 else "half"}, player)
	world.command("helm", {"heading_deg": _dodge_course}, player)
	_depth(minf(_s.boat.depth_m + 18.0, _deepest()))
	_said.clear()
	_dodge_until = _now + 60.0
	return true


func _deepest() -> float:
	return minf(_s.boat.test_depth_m, _s.environment.chart_depth_m - 9.0)


func _depth(metres: float) -> void:
	if _s.boat.surfaced:
		_order("dive")
	else:
		_order("depth", {"depth_m": maxf(metres, _s.boat.periscope_depth_m)})


func _go_periscope_depth() -> void:
	_depth(_s.boat.periscope_depth_m)


func _go_quiet(hunter: Dictionary) -> void:
	var layer: Variant = _s.noise.layer_depth_m
	_depth(minf(_deepest(), maxf(78.0, (layer if layer != null else 0.0) + 14.0)))
	if _s.boat.surfaced:
		return
	if _s.boat.depth_m < 25.0 and not _threatened():
		_order("telegraph", {"order": "slow"})
	else:
		_order("silent_running", {"on": true})
		_order("telegraph", {"order": "silent"})
	if not hunter.is_empty():
		_order("helm", {"heading_deg": _stern_to(hunter)})


func _stern_to(hunter: Dictionary) -> float:
	return SimUnits.wrap360(snappedf(hunter.bearing_deg + 180.0, 15.0))


func _run_for_it(hunter: Dictionary) -> void:
	_order("silent_running", {"on": false})
	var course := SimUnits.wrap360(_s.boat.heading_deg)
	if not hunter.is_empty():
		course = _stern_to(hunter)
		_order("helm", {"heading_deg": course})
	var dark: bool = _s.environment.daylight < 0.3
	var clear: bool = hunter.is_empty() or hunter.range_m > 2800.0
	if _s.boat.surfaced:
		if not dark or _s.threat.level == "under_attack" or not clear:
			world.command("crash_dive", {}, player)
		else:
			_order("propulsion", {"mode": "diesel"})
			_order("telegraph", {"order": "full"})
	elif dark and clear and _s.damage.hull > 0.4 and _s.threat.level != "under_attack":
		_order("surface")
	else:
		_depth(minf(40.0, _deepest()))
		var close: bool = not hunter.is_empty() and hunter.range_m < 2000.0
		_order("telegraph", {"order": "half" if _s.systems.battery > 0.12 or close else "slow"})


## Get off to one side of her track, then turn in early and wait for her to cross.
func _approach(target: Dictionary) -> void:
	_order("silent_running", {"on": false})
	var track := deg_to_rad(target.course_deg)
	var along := Vector2(sin(track), cos(track))
	var to_us := Vector2(_s.boat.x_m - target.x_m, _s.boat.y_m - target.y_m)
	var ahead := to_us.dot(along)
	var off := to_us.dot(Vector2(along.y, -along.x))
	if _side == 0.0 or (absf(off) > 600.0 and signf(off) != _side):
		_side = 1.0 if off >= 0.0 else -1.0
	off *= _side
	var outward := SimUnits.wrap360(target.course_deg + 90.0 * _side)
	var time_left: float = ahead / (maxf(target.speed_kn, 3.0) * SimUnits.KN_TO_MPS)
	if _firing < 0.0 and off < 900.0 and time_left > 600.0:
		_steer(outward, "half")
	elif _firing >= 0.0 or time_left < 480.0 or target.range_m < 2600.0:
		# Settle on one course and hold it, or the boat chases her round and never lines up.
		var swing := absf(SimUnits.wrap180(_firing - _s.boat.heading_deg)) if _firing >= 0.0 else 0.0
		var missing: bool = swing < 6.0 and _s.solution.time_to_fire_s == null
		if _firing < 0.0 or (missing and _now - _firing_since > 25.0):
			_firing = _firing_course(target)
			_firing_since = _now
			swing = absf(SimUnits.wrap180(_firing - _s.boat.heading_deg))
		_steer(_firing, "half" if swing > 30.0 else ("slow" if swing > 8.0 else "silent"))
	elif off > 1700.0:
		_steer(SimUnits.wrap360(outward + 180.0 + 25.0 * _side), "half")
	else:
		_steer(SimUnits.wrap360(outward + 180.0), "slow")


func _steer(course: float, order: String) -> void:
	_order("helm", {"heading_deg": SimUnits.wrap360(snappedf(course, 4.0))})
	_order("telegraph", {"order": order})


## The course that lets her cross the firing angle soon after we have finished turning.
func _firing_course(target: Dictionary) -> float:
	var way := Vector2(sin(deg_to_rad(target.course_deg)), cos(deg_to_rad(target.course_deg))) * float(target.speed_kn)
	var here := Vector2(target.x_m - _s.boat.x_m, target.y_m - _s.boat.y_m)
	var course: float = _s.boat.heading_deg
	for i in 5:
		var wait := absf(SimUnits.wrap180(course - _s.boat.heading_deg)) / 0.42 + 45.0
		var then := here + way * SimUnits.KN_TO_MPS * wait
		var line := deg_to_rad(SimUnits.bearing(then.x, then.y))
		var across := way.x * cos(line) - way.y * sin(line)
		course = SimUnits.wrap360(rad_to_deg(line) + rad_to_deg(asin(clampf(across / 45.5, -0.9, 0.9))))
	return course


func _face(target: Dictionary) -> void:
	_order("silent_running", {"on": false})
	_order("helm", {"heading_deg": SimUnits.wrap360(snappedf(target.bearing_deg, 3.0))})
	_order("telegraph", {"order": "slow"})
