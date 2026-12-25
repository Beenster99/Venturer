class_name SimFireControl
extends SimObject
## The "Fruit Machine". It answers for one moment: how far off the bow must the target be when
## we fire? Torpedoes run straight, so the boat is pointed first and fires as the target crosses.

const STALE_S := 120.0
const SOON_S := 40.0
const LATE_S := 8.0
const FORGOTTEN_S := 600.0     ## an order to fire on the angle lapses when nobody has looked at her for so long

var target := ""
var range_m := 0.0
var course := 0.0
var speed := 0.0
var bearing := 0.0
var fix_x := 0.0
var fix_y := 0.0
var input_at := -1.0
var solved := false
var solved_at := 0.0
var solved_heading := 0.0
var angle := 0.0             ## director angle, relative to the bow
var astern := false          ## worked out for a stern tube, because she lies abaft the beam
var range_err := 0.3
var course_err := 30.0
var speed_err := 3.0
var bearing_err := 0.4       ## how good the bearing was when the figures were copied
var order := {}              ## {tubes, interval_s, next_s, started, armed_s}


func set_target(w: SimWorld, id: String) -> void:
	target = id
	solved = false
	from_plot(w)


func from_plot(w: SimWorld) -> bool:
	var c := w.sensors.contact(target)
	if c.is_empty():
		return false
	set_inputs(w, w.sensors.range_to(w, c), c.course, c.speed)
	range_err = c.range_err
	course_err = c.course_err
	speed_err = c.speed_err
	return true


func set_inputs(w: SimWorld, new_range: float, new_course: float, new_speed: float) -> void:
	var c := w.sensors.contact(target)
	if c.is_empty():
		return
	bearing = c.bearing
	range_m = new_range
	course = new_course
	speed = new_speed
	range_err = c.range_err
	course_err = c.course_err
	speed_err = c.speed_err
	bearing_err = c.bearing_err
	fix_x = w.boat.x + sin(deg_to_rad(bearing)) * range_m
	fix_y = w.boat.y + cos(deg_to_rad(bearing)) * range_m
	input_at = w.clock.time_s()
	solved = false


func solve(w: SimWorld) -> bool:
	if target == "" or input_at < 0.0:
		return false
	solved = true
	solved_at = w.clock.time_s()
	solved_heading = w.boat.heading
	astern = absf(target_rel(w)) > 90.0 and not w.tubes.tubes_facing("stern").is_empty()
	angle = SimUnits.wrap180(_director_angle(_aim(w), _torpedo_speed(w)) + (180.0 if astern else 0.0))
	return true


func _torpedo_speed(w: SimWorld) -> float:
	return _kind(w).speed_kn


## The torpedo the angle is worked out for: the one in the first tube ready at that end.
func _kind(w: SimWorld) -> Dictionary:
	var tubes := w.tubes.tubes_facing("stern" if astern else "bow")
	for ready: Array in [w.tubes.ready_tubes(), w.tubes.loaded_tubes()]:
		for id: int in tubes:
			if id in ready:
				return w.tubes.torpedo_for(id)
	return SimData.weapon(w.boat.spec().torpedo)


## The way the torpedo will run.
func _aim(w: SimWorld) -> float:
	return SimUnits.wrap360(w.boat.heading + (180.0 if astern else 0.0))


## The lead a straight-running torpedo needs, from both speeds and the target's course.
func _director_angle(torpedo_course: float, torpedo_speed: float) -> float:
	var phi := deg_to_rad(course - torpedo_course)
	return rad_to_deg(atan(speed * sin(phi) / (speed * cos(phi) - torpedo_speed)))


## Somebody has her in the periscope now, so her bearing is seen rather than reckoned.
func watched(w: SimWorld) -> bool:
	var c := w.sensors.contact(target)
	return not c.is_empty() and w.clock.time_s() - c.last_sight_s < 3.0


func target_now(w: SimWorld) -> Vector2:
	var t := (w.clock.time_s() - input_at) * speed * SimUnits.KN_TO_MPS
	var p := Vector2(fix_x - w.boat.x + sin(deg_to_rad(course)) * t, fix_y - w.boat.y + cos(deg_to_rad(course)) * t)
	if watched(w):
		var seen := deg_to_rad(w.sensors.contact(target).bearing)
		return Vector2(sin(seen), cos(seen)) * p.length()
	return p


func target_rel(w: SimWorld) -> float:
	var p := target_now(w)
	return SimUnits.wrap180(SimUnits.bearing(p.x, p.y) - w.boat.heading)


func stale(w: SimWorld) -> bool:
	return solved and (w.clock.time_s() - input_at > STALE_S or absf(SimUnits.wrap180(w.boat.heading - solved_heading)) > 4.0)


## Seconds until the target crosses the director angle, or -1 if it is moving away from it.
func time_to_fire(w: SimWorld) -> float:
	if not solved:
		return -1.0
	var now := target_rel(w)
	var p := target_now(w)
	var way := speed * SimUnits.KN_TO_MPS
	var own := w.boat.speed * SimUnits.KN_TO_MPS
	var v := Vector2(sin(deg_to_rad(course)) * way - sin(deg_to_rad(w.boat.heading)) * own, cos(deg_to_rad(course)) * way - cos(deg_to_rad(w.boat.heading)) * own)
	var line := deg_to_rad(w.boat.heading + angle)
	var dir := Vector2(sin(line), cos(line))
	var across := v.cross(dir)
	var gap := p.cross(dir)
	if absf(SimUnits.wrap180(now - angle)) < 0.25:
		return 0.0
	if absf(across) < 0.05:
		return -1.0
	var t := -gap / across
	return t if t >= 0.0 and (p + v * t).dot(dir) > 0.0 else -1.0


func run_metres(w: SimWorld) -> float:
	# Close enough for the clock: the range now, shortened or stretched by the target's movement.
	var phi := deg_to_rad(course - bearing)
	return maxf(200.0, target_now(w).length() * (1.0 + speed * cos(phi) / _torpedo_speed(w)))


func run_seconds() -> float:
	return last_run_s


var last_run_s := 120.0


## For one torpedo fired now.
func hit_chance(w: SimWorld) -> float:
	return _chance(w, 0.0)


## That at least one of several hits. They share one aim, so they mostly hit or miss together; firing them apart widens the net.
func salvo_chance(w: SimWorld, count: int, interval: float) -> float:
	var spread := (count - 1) * interval * speed * SimUnits.KN_TO_MPS * absf(sin(deg_to_rad(course - w.boat.heading)))
	return _chance(w, spread)


## How likely she is to be still on this course when they arrive. Measured with run_shots.gd.
## Without eyes on her the crew has only the figures it copied, and an alarmed ship soon makes nonsense of them.
func _holds_on(w: SimWorld, run: float, c: Dictionary, wait: float) -> float:
	var unseen: float = 999.0 if c.is_empty() else w.clock.time_s() - c.last_sight_s + (0.0 if watched(w) else wait)
	if c.get("wary", false) or w.advice.level in ["hunted", "under_attack"]:
		return clampf(1.25 - run / 1500.0, 0.25, 0.9) * lerpf(1.0, 0.55, smoothstep(3.0, 25.0, unseen))
	return (1.0 - 0.1 * smoothstep(400.0, 900.0, run)) * lerpf(1.0, 0.88, smoothstep(20.0, 90.0, unseen))


func _chance(w: SimWorld, spread: float) -> float:
	if input_at < 0.0:
		return 0.0
	var kind := _kind(w)
	var run := run_metres(w)
	if run > kind.range_m or run < kind.arming_run_m:
		return 0.0
	var c := w.sensors.contact(target)
	var size := 100.0
	if not c.is_empty():
		var likely: Array = w.sensors.matches(w, c)
		size = SimData.ship(likely[0].ship_id).length_m
	var track := deg_to_rad(course - w.boat.heading)
	# What counts is the moment she crosses the angle, not now. If that is far off there is time for another look.
	var wait := 0.0 if order.get("started", false) else clampf(time_to_fire(w), 0.0, SOON_S)
	var drift := w.clock.time_s() - input_at + wait
	var time: float = run / (kind.speed_kn * SimUnits.KN_TO_MPS)
	var speed_part: float = speed_err * SimUnits.KN_TO_MPS * absf(sin(track)) * time
	var course_part: float = speed * SimUnits.KN_TO_MPS * absf(cos(track)) * deg_to_rad(course_err) * time
	var aim_part := run * deg_to_rad(sqrt(0.4 + bearing_err * bearing_err * 0.25))
	if not watched(w):
		speed_part += speed_err * SimUnits.KN_TO_MPS * absf(sin(track)) * drift
		course_part += speed * SimUnits.KN_TO_MPS * absf(cos(track)) * deg_to_rad(course_err) * drift
	var miss := sqrt(speed_part * speed_part + course_part * course_part + aim_part * aim_part)
	var width := size * absf(sin(track)) + 12.0
	var works: float = 1.0 - kind.failure_chance if spread <= 0.0 else 1.0
	var holds := _holds_on(w, run, c, wait)
	return clampf(SimUnits.erf((width + spread) * 0.5 / (1.41421 * miss)) * works * (holds if spread <= 0.0 else sqrt(holds)), 0.0, 0.95)


## A ship that should have been on the angle by now and is not was plotted with the wrong figures. The order stands.
func _late(w: SimWorld, wait: float) -> void:
	var t := w.clock.time_s()
	if order.get("plotted_s", -1.0) != input_at or absf(SimUnits.wrap180(w.boat.heading - order.get("heading", 0.0))) > 2.0:
		order.plotted_s = input_at  # a new look or a new course of ours makes a new promise
		order.heading = w.boat.heading
		order.due_s = t + wait if wait >= 0.0 else INF
		order.told = false
	elif not order.told and t > order.due_s + LATE_S:
		order.told = true
		w.raise("warning", "warning", "She is late on our sights. Our figures for her are wrong.", {"code": "solution_stale"})


func order_fire(w: SimWorld, tubes: Array, interval: float, on_angle: bool) -> void:
	order = {"tubes": tubes.duplicate(), "interval_s": interval, "next_s": w.clock.time_s(), "started": not on_angle, "armed_s": w.clock.time_s()}


func step(w: SimWorld) -> void:
	if order.is_empty():
		return
	if not order.started:
		var wait := time_to_fire(w)
		var lead: float = (order.tubes.size() - 1) * order.interval_s * 0.5
		var forgotten: bool = w.clock.time_s() - maxf(input_at, order.armed_s) > FORGOTTEN_S
		if not forgotten and ((wait >= 0.0 and wait <= lead + 0.2) or absf(SimUnits.wrap180(target_rel(w) - angle)) < 0.4):
			order.started = true
			order.next_s = w.clock.time_s()
		elif forgotten or wait < 0.0 and w.clock.time_s() - order.armed_s > 20.0:
			order = {}
			w.raise("warning", "warning", "She will not cross our sights now. Hold fire.", {"code": "solution_stale"})
		else:
			_late(w, wait - lead)
		return
	if w.clock.time_s() + 0.001 >= order.next_s:
		var id: int = order.tubes.pop_front()
		order.next_s = w.clock.time_s() + order.interval_s
		w.fire_tube(id)
		if order.tubes.is_empty():
			order = {}


func snapshot(w: SimWorld) -> Dictionary:
	var has := input_at >= 0.0 and target != ""
	var wait := time_to_fire(w)
	var run := run_metres(w) if has else 0.0
	last_run_s = run / (_torpedo_speed(w) * SimUnits.KN_TO_MPS) if has else 0.0
	var chance := hit_chance(w)
	return {"contact": target if target != "" else null, "inputs": {"bearing_deg": bearing, "range_m": range_m, "course_deg": course, "speed_kn": speed} if has else {},
		"age_s": w.clock.time_s() - input_at if has else 0.0, "solved": solved, "facing": "stern" if astern else "bow", "torpedo": _kind(w).id, "director_angle_deg": angle, "target_rel_deg": target_rel(w) if has else 0.0,
		"time_to_fire_s": wait if wait >= 0.0 else null, "torpedo_run_m": run, "torpedo_run_s": last_run_s,
		"track_angle_deg": absf(SimUnits.wrap180(course - _aim(w))) if has else 0.0, "quality": clampf(1.0 - range_err * 0.6 - course_err / 90.0 - speed_err / 8.0, 0.0, 1.0) if has else 0.0,
		"hit_chance": chance, "salvo_chance": salvo_chance(w, order.tubes.size() if not order.is_empty() else clampi(w.tubes.ready_tubes().filter(func(t: int) -> bool: return (w.tubes.tube_spec(t).facing == "stern") == astern).size(), 1, 6), 5.0) if has else 0.0, "wary": w.sensors.contact(target).get("wary", false) if has else false, "stale": stale(w), "fire_order": {"tubes": order.tubes.duplicate(), "interval_s": order.interval_s} if not order.is_empty() else null,
		"advice": _advice(w, has, run, wait, chance)}


func _advice(w: SimWorld, has: bool, run: float, wait: float, chance: float) -> String:
	if target == "":
		return "Choose a target from the plot."
	if not has:
		return "Set her range, course and speed."
	if run > _kind(w).range_m:
		return "Out of torpedo range. Close in."
	if course_err > 25.0:
		return "Her course is a guess. Take a periscope observation."
	if speed_err > 2.0:
		return "Her speed is a guess. Observe again after a minute."
	if not solved:
		return "Ready to work out the angle."
	if stale(w):
		return "This answer is out of date. Work it out again."
	if wait < 0.0:
		return "She will not cross our sights. Turn towards her track, then work it out again."
	if w.sensors.contact(target).get("wary", false) and run > 900.0:
		return "She is alarmed and altering course. Torpedoes from this far will probably miss."
	var age := w.clock.time_s() - input_at
	if age > 40.0 and not watched(w):
		return "The last look at her was %d seconds ago. She may have altered course since." % (roundi(age / 10.0) * 10)
	if chance < 0.15:
		return "A long shot. Closer would be better."
	return "Good set-up. Fire as she crosses the angle."
