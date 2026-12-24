class_name AttackCourse
extends RefCounted
## Which way to point the boat so that a target crosses the torpedoes' line of fire. Torpedoes run straight, so each
## heading is tried in turn: how long the boat takes to come round to it, where she and the target are by then, and
## whether the target still crosses the angle afterwards, near enough and broad enough to hit. Used by the pretend player.

const STEP_S := 6.0
const LONGEST_S := 1200.0
const TORPEDO_KN := 45.0
const TURNING_KN := 4.5
const STEADY_KN := 2.6


## The best heading: {heading, facing, turned_s, wait_s, run_m, worth}. Empty when no heading brings her across.
static func best(boat: Dictionary, target: Dictionary, facings: Array, radius_m: float, every_deg := 6.0, step_s := STEP_S) -> Dictionary:
	var plans := []
	for i in int(360.0 / every_deg):
		for facing: String in facings:
			var plan := weigh(boat, target, i * every_deg, facing, radius_m, step_s)
			if not plan.is_empty():
				plans.append(plan)
	plans.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.worth > b.worth)
	var found := {}
	for plan: Dictionary in plans.slice(0, 12):
		allow_for_error(plan, boat, target, radius_m, step_s)
		if found.is_empty() or plan.worth > found.worth:
			found = plan
	return found


## A heading is worth holding only if it still serves when her course is not quite what the plot says.
static func allow_for_error(plan: Dictionary, boat: Dictionary, target: Dictionary, radius_m: float, step_s := STEP_S) -> void:
	var total: float = plan.worth
	var off := clampf(float(target.course_err_deg) * 0.7, 5.0, 18.0)
	for side: float in [-1.0, 1.0]:
		var other := target.duplicate()
		other.course_deg += off * side
		total += weigh(boat, other, plan.heading, plan.facing, radius_m, step_s).get("worth", 0.0)
	plan.worth = total / 3.0


## Where to go first when no heading serves from here: run off at a fair speed, then turn and wait for her.
## Returns {heading, leg_s, worth}, or nothing when she cannot be headed off. `running` is the course already being run, or
## -1: another has to be clearly better, since every change of mind costs minutes of turning.
static func ambush(boat: Dictionary, target: Dictionary, facings: Array, radius_m: float, running := -1.0) -> Dictionary:
	var found := {}
	var her_course := deg_to_rad(target.course_deg)
	var her_way := Vector2(sin(her_course), cos(her_course)) * float(target.speed_kn) * SimUnits.KN_TO_MPS
	var turn_s := radius_m / (TURNING_KN * SimUnits.KN_TO_MPS)
	for i in 24:
		var course := i * 15.0
		var way := Vector2(sin(deg_to_rad(course)), cos(deg_to_rad(course))) * TURNING_KN * SimUnits.KN_TO_MPS
		var lost := turn_s * absf(deg_to_rad(SimUnits.wrap180(course - boat.heading_deg))) * 0.5
		for leg: float in [240.0, 540.0, 960.0, 1500.0]:
			if lost > leg:
				continue
			var here := {"heading_deg": course, "x_m": boat.x_m + way.x * (leg - lost), "y_m": boat.y_m + way.y * (leg - lost)}
			var there := target.duplicate()
			there.x_m += her_way.x * leg
			there.y_m += her_way.y * leg
			var plan := best(here, there, facings, radius_m, 20.0, 15.0)
			if plan.is_empty() or plan.run_m > 2200.0:
				continue
			var worth: float = plan.worth * exp(-leg / 2500.0)
			if running >= 0.0 and absf(SimUnits.wrap180(course - running)) < 20.0:
				worth *= 1.6
			if worth > found.get("worth", 0.05):
				found = {"heading": course, "leg_s": leg, "worth": worth}
	return found


## One heading. `worth` runs from 0 to 1 and is only good for comparing.
static func weigh(boat: Dictionary, target: Dictionary, course: float, facing: String, radius_m: float, step_s := STEP_S) -> Dictionary:
	var heading: float = boat.heading_deg
	var at := Vector2(boat.x_m, boat.y_m)
	var her := Vector2(target.x_m, target.y_m)
	var her_course := deg_to_rad(target.course_deg)
	var her_way := Vector2(sin(her_course), cos(her_course)) * float(target.speed_kn) * SimUnits.KN_TO_MPS
	var fire := deg_to_rad(course + (180.0 if facing == "stern" else 0.0))
	var line := Vector2(sin(fire), cos(fire))
	var torpedo := line * TORPEDO_KN * SimUnits.KN_TO_MPS
	# Seen from the target the torpedo comes along one line. She is hit when the boat lies on it.
	var relative := (torpedo - her_way).normalized()
	var rate := rad_to_deg(TURNING_KN * SimUnits.KN_TO_MPS / radius_m)
	var turned := -1.0
	var before := 0.0
	var t := 0.0
	while t < LONGEST_S:
		var off := SimUnits.wrap180(course - heading)
		if turned < 0.0 and absf(off) < 0.5:
			turned = t + 12.0  # she swings a little before she settles
			before = (her - at).cross(relative)
		elif turned >= 0.0 and t >= turned:
			var side := (her - at).cross(relative)
			if signf(side) != signf(before) and (her - at).dot(relative) > 0.0:
				return _judge(target, course, facing, turned, t, her - at, torpedo, her_way)
			before = side
		else:
			before = (her - at).cross(relative)
		heading += clampf(off, -rate * step_s, rate * step_s)
		var way := deg_to_rad(heading)
		at += Vector2(sin(way), cos(way)) * (TURNING_KN if absf(off) > 6.0 else STEADY_KN) * SimUnits.KN_TO_MPS * step_s
		her += her_way * step_s
		t += step_s
	return {}


static func _judge(target: Dictionary, course: float, facing: String, turned: float, t: float, gap: Vector2, torpedo: Vector2, her_way: Vector2) -> Dictionary:
	var seconds := gap.length() / (torpedo - her_way).length()
	var run := torpedo.length() * seconds
	if run < 450.0 or run > 3600.0:
		return {}
	var across := absf(torpedo.normalized().cross(her_way.normalized()))
	var width := 110.0 * across + 12.0
	var speed_part: float = target.speed_err_kn * SimUnits.KN_TO_MPS * across
	var course_part: float = her_way.length() * deg_to_rad(minf(target.course_err_deg, 40.0)) * sqrt(1.0 - across * across)
	var miss := (speed_part + course_part) * (seconds + 30.0) + run * 0.02
	var worth := SimUnits.erf((width + 70.0 * across) * 0.5 / (1.41421 * miss))
	worth *= smoothstep(0.0, 45.0, t - turned) * 0.8 + 0.2   # room for a last look
	worth *= smoothstep(300.0, 1100.0, run) * 0.7 + 0.3      # close in, one zigzag spoils it and she may run us down
	worth *= exp(-t / 900.0)
	return {"heading": course, "facing": facing, "turned_s": turned, "wait_s": t, "run_m": run, "worth": worth}
