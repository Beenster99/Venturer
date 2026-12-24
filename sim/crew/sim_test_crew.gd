class_name SimTestCrew
extends SimStandIn
## A whole simulated crew, used only to test the rules. "attack", "defend", "run" and "hide" are labels
## for how these test crews lean; the rules know nothing of them. An "adaptive" crew looks at the evidence
## afresh all the time and changes its mind, as players will.

const LEANINGS := ["attack", "defend", "run", "hide", "adaptive"]

var leaning := "hide"
var aim := "hide"            ## what they are trying to do at the moment
var changes := 0
var fired_at := -1.0
var salvoes := 0
var salvo_from := 0
var left_at := -1.0
var quiet_from := 0.0
var stay_s := 900.0          ## how long they wait with nothing about before going home
var _look_at := 0.0
var _looking_since := -1.0
var _dodge_until := -1.0
var _dodge_course := 0.0
var _dodging_torpedo := false
var _side := 0.0
var _tracking := ""
var _mean_way := Vector2.ZERO
var _firing := -1.0
var _firing_since := 0.0


func _init(for_world: SimWorld, chosen: String) -> void:
	super(for_world, ["engineering", "sensors"])
	leaning = chosen
	aim = "watch" if chosen == "adaptive" else chosen


func step() -> void:
	var due := world.clock.time_s() >= _next_s
	super()
	if not due or not world.outcome.is_empty():
		return
	if leaning == "adaptive":
		_think_again()
	elif leaning == "defend" and aim == "run" and _now - left_at > 420.0:
		aim = "hide"
	if world.boat.surfaced() and not world.air.in_sight(world).is_empty():
		world.command("crash_dive", {}, player)
		return
	_work_periscope(aim)
	_helm(aim)
	if aim in ["attack", "defend"]:
		_consider_firing()
	_consider_home()


func _change(to: String) -> void:
	if aim != to:
		aim = to
		changes += 1
		_said.clear()
		_firing = -1.0
		if to != "attack" and to != "defend":
			world.command("cancel_fire", {}, player)
			world.command("periscope", {"raise": "none"}, player)


func _think_again() -> void:
	var hunter := _hunter()
	var prey := _prey()
	var tubes := world.tubes.loaded_tubes().size()
	var spent: bool = _s.systems.battery < 0.08 or _s.systems.air_quality < 0.12
	var hunters := _live_contacts().filter(func(c: Dictionary) -> bool: return _escort_odds(c) > 0.55 and c.range_m < 6000.0).size()
	var outmatched: bool = hunters >= 3 or (hunters >= 2 and _s.environment.sea_state < 1.0)
	if _threatened():
		if spent and hunters == 1 and not hunter.is_empty() and hunter.range_m < 4000.0 and tubes >= 2:
			_change("defend")
		elif hunters >= 2 or (not hunter.is_empty() and hunter.range_m > 5500.0 and _s.environment.daylight < 0.3):
			_change("run")
		elif aim != "attack" or _s.threat.level == "under_attack" or prey.is_empty() or prey.range_m > 2600.0:
			_change("hide")
		return
	# A badly hurt boat has done her share. She looks for a way home, not for another ship.
	if not prey.is_empty() and tubes >= 3 and not outmatched and _s.damage.hull > 0.55:
		var gone: bool = absf(SimUnits.wrap180(prey.course_deg - prey.bearing_deg)) < 60.0 and prey.range_m > 2500.0 and prey.course_err_deg < 30.0
		if not gone:
			_change("attack")
			return
	if not hunter.is_empty():
		if hunter.range_m > 5500.0 and _s.environment.daylight < 0.3:
			_change("run")
		else:
			_change("hide")
	else:
		_change("watch")


## Nobody near for a while: time to go home.
func _consider_home() -> void:
	var met: bool = world.stats.first_contact_s < INF
	if _live_contacts().any(func(c: Dictionary) -> bool: return c.range_m < 8000.0 or c.behaviour != "opening") or _threatened() or (not met and _now < 7200.0):
		quiet_from = _now
	if _now - quiet_from > (stay_s if _s.damage.hull > 0.55 and world.tubes.loaded_tubes().size() > 0 else minf(stay_s, 900.0)):
		world.command("end_patrol", {}, player)


func _consider_firing() -> void:
	var f: Dictionary = _s.solution
	var ready: Array = []
	for t in _s.weapons.tubes:
		if t.state == "ready" and t.facing == f.facing:
			ready.append(t.id)
	if world.stats.fired > salvo_from and f.fire_order == null:
		salvo_from = world.stats.fired
		salvoes += 1
		fired_at = _now
	if aim == "attack" and world.fire_control.target != "" and _firing >= 0.0 and salvoes == 0:
		var prey := _prey()
		if not prey.is_empty() and absf(SimUnits.wrap180(prey.course_deg - prey.bearing_deg)) < 60.0 and prey.range_m > 1500.0:
			_leave()  # she has gone by
			return
	if leaning != "adaptive" and salvoes > 0 and (aim == "attack" or world.tubes.loaded_tubes().size() < 2 or "escort" in world.stats.sunk):
		_leave()
		return
	if f.fire_order != null or ready.is_empty() or f.contact == null:
		return
	var close := 1100.0 if aim == "defend" else 3600.0
	var soon: bool = f.time_to_fire_s != null and f.time_to_fire_s < 60.0
	var good: bool = soon and f.hit_chance > (0.16 if aim == "defend" else (0.38 if f.torpedo_run_m > 1600.0 and _now - _firing_since < 500.0 else 0.24)) and f.torpedo_run_m < close
	if not good or (fired_at > 0.0 and _now - fired_at < 45.0):
		return
	world.command("solve", {}, player)
	var salvo := 2 if aim == "defend" else 4
	world.command("fire_on_angle", {"tubes": ready.slice(0, salvo), "interval_s": 3.0 if aim == "defend" else 8.0}, player)


func _leave() -> void:
	left_at = _now
	if leaning != "adaptive":
		_change("run" if leaning == "defend" else "hide")


# --- attack team ------------------------------------------------------------

func _target(choice: String) -> Dictionary:
	return _hunter() if choice == "defend" else (_prey() if choice == "attack" else {})


func _work_periscope(choice: String) -> void:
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
	_look_at = _now + (8.0 if _escort_odds(target) > 0.5 else clampf(target.range_m / 45.0, 28.0, 120.0))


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
	if _catching or _comb_torpedo():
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
		"watch":
			_order("silent_running", {"on": false})
			_go_periscope_depth()
			_order("telegraph", {"order": "slow"})


## A torpedo has been heard: go under it, bow or stern on, whichever is nearer.
func _comb_torpedo() -> bool:
	var coming: Array = _s.evidence.facts.filter(func(f: Dictionary) -> bool: return f.id == "torpedo")
	if coming.is_empty():
		return _now < _dodge_until and _dodging_torpedo
	_dodging_torpedo = true
	var bearing: float = coming[0].value
	var towards := absf(SimUnits.wrap180(bearing - _s.boat.heading_deg)) < 90.0
	world.command("silent_running", {"on": false}, player)
	world.command("helm", {"heading_deg": off_shore(world, SimUnits.wrap360(bearing if towards else bearing + 180.0))}, player)
	world.command("telegraph", {"order": "full"}, player)
	if _s.boat.surfaced:
		world.command("crash_dive", {}, player)
	else:
		_depth(minf(40.0, _deepest()))
	_said.clear()
	_dodge_until = _now + 20.0
	return true


## Charges are coming: use speed while she is too close and too fast to hear it.
func _dodge(hunter: Dictionary) -> bool:
	if _now < _dodge_until:
		return true
	# A crew that is hiding keeps silent until the charges are falling, when nobody can hear them move.
	var hiding := aim == "hide"
	if hiding and not _s.threat.charges_in_water:
		return false
	if hunter.is_empty() or not _threatened() or hunter.range_m > 650.0 or hunter.speed_kn < 13.0 or _s.boat.surfaced:
		return false
	var way: float = hunter.course_deg + (75.0 if SimUnits.wrap180(_s.boat.heading_deg - hunter.course_deg) > 0.0 else -75.0)
	_dodge_course = SimUnits.wrap360(way)
	_dodging_torpedo = false
	world.command("silent_running", {"on": false}, player)
	world.command("telegraph", {"order": "full" if _s.systems.battery > 0.25 else "half"}, player)
	world.command("helm", {"heading_deg": off_shore(world, _dodge_course)}, player)
	_depth(minf(_s.boat.depth_m + 18.0, _deepest()))
	_said.clear()
	_dodge_until = _now + 60.0
	return true


func _deepest() -> float:
	# Nobody takes a battered boat to her full depth.
	return minf(_s.boat.test_depth_m * (0.5 + 0.5 * _s.damage.hull), _s.environment.chart_depth_m - 9.0)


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
	elif _water_aboard() > 6.0:
		# With water in her she sinks unless she keeps some way on.
		_order("silent_running", {"on": false})
		_order("telegraph", {"order": "half" if _water_aboard() > 15.0 else "slow"})
	else:
		_order("silent_running", {"on": true})
		_order("telegraph", {"order": "silent"})
	if not hunter.is_empty():
		_order("helm", {"heading_deg": off_shore(world, _stern_to(hunter))})


func _stern_to(hunter: Dictionary) -> float:
	return SimUnits.wrap360(snappedf(hunter.bearing_deg + 180.0, 15.0))


func _run_for_it(hunter: Dictionary) -> void:
	_order("silent_running", {"on": false})
	var course := SimUnits.wrap360(_s.boat.heading_deg)
	if not hunter.is_empty():
		course = _stern_to(hunter)
		_order("helm", {"heading_deg": off_shore(world, course)})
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
	var base := _mean_course(target)
	var track := deg_to_rad(base)
	var along := Vector2(sin(track), cos(track))
	var to_us := Vector2(_s.boat.x_m - target.x_m, _s.boat.y_m - target.y_m)
	var ahead := to_us.dot(along)
	var off := to_us.dot(Vector2(along.y, -along.x))
	if _side == 0.0 or (absf(off) > 600.0 and signf(off) != _side):
		_side = 1.0 if off >= 0.0 else -1.0
	off *= _side
	var outward := SimUnits.wrap360(base + 90.0 * _side)
	var time_left: float = ahead / (maxf(target.speed_kn, 3.0) * SimUnits.KN_TO_MPS)
	if _firing < 0.0 and off < 900.0 and time_left > 600.0:
		_steer(outward, "half")
	elif _firing >= 0.0 or time_left < (480.0 if off < 1500.0 else 240.0) or target.range_m < 2200.0:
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


## Her zigzags averaged out, so the boat does not run back and forth across her track with every leg.
func _mean_course(target: Dictionary) -> float:
	var way := Vector2(sin(deg_to_rad(target.course_deg)), cos(deg_to_rad(target.course_deg)))
	if _tracking != target.id:
		_tracking = target.id
		_mean_way = way
	elif target.course_err_deg < 35.0:
		_mean_way = _mean_way.lerp(way, 0.006)
	return SimUnits.bearing(_mean_way.x, _mean_way.y)


func _steer(course: float, order: String) -> void:
	_order("helm", {"heading_deg": off_shore(world, SimUnits.wrap360(snappedf(course, 4.0)))})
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
	_order("helm", {"heading_deg": off_shore(world, SimUnits.wrap360(snappedf(target.bearing_deg, 3.0)))})
	_order("telegraph", {"order": "slow"})


## The heading nearest to the one wanted that the chart shows to be deep enough, as any navigator would insist on.
static func off_shore(w: SimWorld, wanted: float) -> float:
	if not w.terrain.has_coast():
		return wanted
	for off: float in [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0, 120.0, -120.0, 180.0]:
		var way := deg_to_rad(wanted + off)
		var clear := true
		for out: float in [700.0, 1500.0, 2500.0, 3500.0]:
			clear = clear and w.chart_depth(w.boat.x + sin(way) * out, w.boat.y + cos(way) * out) > 50.0
		if clear:
			return wanted if off == 0.0 else SimUnits.wrap360(wanted + off)
	return wanted
