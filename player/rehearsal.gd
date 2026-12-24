extends Node
## A pretend player who carries out a whole torpedo attack, to prove that it can be done with nothing but the keys:
## they walk to each control, look at it, and turn or press it. Everything goes in as input events, and every decision
## uses only what the panels and the periscope show. core/boot.gd starts it with "-- --rehearse".
##
## job "" does everything alone. The online test splits the work: "helm", "attack".

const CELL := 0.12
const CLOSE_M := 6000.0          ## bow caps open and firing figures worked out inside this range
## Alone, the rehearsal also runs the game itself faster than the ship's clock allows, or it would take 40 minutes.
const WORK_SPEED := 3.0
const WAIT_SPEED := 8.0
const GIVE_UP_S := 5400.0

signal step(text: String)

var job := ""
var haste := true               ## off when others are playing too


var _player: LocalPlayer
var _stations: Node
var _captain := Captain.new()
var _cells := {}
var _pressed := {}
var _failed := ""
var _trouble := {}
var _fired := 0
var _hits := 0
var _marks := 0
var _met_at := -1.0
var _turned_at := -INF
var _salvo := {}


## The sim's test crew works out a sensible course. Its orders are only noted here, for the hands to carry out.
class Captain extends SimTestCrew:
	var orders := {}
	var _thought := 0.0

	func _init() -> void:
		super(null, "attack")

	func look(state: Dictionary) -> void:
		_s = state
		_now = state.clock.time_s

	## Who to look for: the one being attacked, or if she has been lost, wherever she was last heard or seen.
	func quarry() -> Dictionary:
		var prey := _prey()
		if not prey.is_empty():
			return prey
		var best := {}
		for c: Dictionary in _s.get("contacts", []):
			if _escort_odds(c) < 0.45 and not _let_go(c) and (best.is_empty() or c.range_m < best.range_m):
				best = c
		return best

	## With nobody to attack: the nearest ship whose name is still a guess. A second look may show that she was misjudged.
	func doubtful() -> Dictionary:
		var best := {}
		for c: Dictionary in _live_contacts():
			if c.identity < 0.85 and c.range_m < 9000.0 and (best.is_empty() or c.range_m < best.range_m):
				best = c
		return best

	## The mean course is averaged once for each second that passed, however long the hands were busy.
	func approach(target: Dictionary) -> void:
		orders.clear()
		for i in clampi(int(_now - _thought), 1, 120):
			_approach(target)
		_thought = _now

	func _order(order: String, args: Dictionary = {}) -> bool:
		orders[order] = args
		return true

	## The chart is on the host's side; a friend's captain steers without it.
	func _steer(course: float, order: String) -> void:
		var wanted := SimUnits.wrap360(snappedf(course, 4.0))
		_order("helm", {"heading_deg": off_shore(Net._world, wanted) if Net._world is SimWorld else wanted})
		_order("telegraph", {"order": order})


## Returns "" when a torpedo hit, otherwise the step that failed.
func play() -> String:
	_player = get_tree().get_first_node_in_group("local_player")
	if _player == null:
		return "there is no player in the boat"
	_stations = _player.stations
	var speed := Engine.time_scale
	if haste:
		Engine.time_scale = maxf(speed, WORK_SPEED)
		Engine.max_physics_steps_per_frame = 32
	Net.command_refused.connect(_on_refused)
	Net.sim_event.connect(_on_event)
	while Net.snapshot.is_empty():
		await get_tree().process_frame
	await _wait(1.0)
	_learn_the_deck()
	_say("aboard, with %.1f square metres of deck to walk on" % (_cells.size() * CELL * CELL))
	if job != "helm" and _failed == "":
		await _prepare()
	if job == "helm" and _failed == "" and Net.snapshot.boat.depth_m > 9.0:
		await _work_the_planes(Net.snapshot.boat.depth_m + 9.0)
	while _failed == "":
		_captain.look(Net.snapshot)
		if _now() - maxf(_met_at, 0.0) > GIVE_UP_S:
			_failed = "the target got away on this patrol: nothing was fired in %d minutes" % (GIVE_UP_S / 60.0)
			break
		if not Net.snapshot.boat.alive:
			_failed = "the boat was lost"
			break
		var target := _captain.quarry()
		if _met_at < 0.0 and not target.is_empty():
			_met_at = _now()  # the time to give up counts from the first sign of her
		if target.is_empty() or target.range_m > CLOSE_M:
			await _pace(15.0)
		if target.is_empty() and _fired == 0 and job != "helm" and _now() >= _salvo.get("look_at", 0.0):
			var doubt := _captain.doubtful()
			if not doubt.is_empty():
				_salvo["look_at"] = _now() + 90.0
				await _take_a_look(doubt)
		if _fired == 0:
			if job != "attack":
				await _steer_for(target)
			if job != "helm":
				await _attack(target)
		elif job == "attack":
			break
		else:
			await _slip_away()
			break
		await _wait_quickly(2.0)
	if _failed == "" and job != "helm":
		await _await_result()
	_let_go_of_everything()
	Engine.time_scale = speed
	for what: String in _trouble:
		print("rehearsal: trouble, %d times: %s" % [_trouble[what], what])
	return _failed


func _say(text: String) -> void:
	print("rehearsal %02d:%02d  %s" % [int(_now()) / 60, int(_now()) % 60, text])
	step.emit(text)


func _now() -> float:
	return Net.snapshot.get("clock", {}).get("time_s", 0.0)


func _wait_quickly(seconds: float) -> void:
	if not haste:
		await _wait(seconds)
		return
	var before := Engine.time_scale
	Engine.time_scale = maxf(before, WAIT_SPEED)
	await _wait(seconds)
	Engine.time_scale = before


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _on_refused(command: String, reason: String) -> void:
	_trouble_with("%s was refused: %s" % [command, reason])


func _trouble_with(what: String) -> void:
	_trouble[what] = _trouble.get(what, 0) + 1


func _on_event(event: Dictionary) -> void:
	match event.type:
		"torpedo_fired":
			_fired += 1
			_say(event.text)
		"torpedo_hit":
			_hits += 1
			_say(event.text)
		"contact_new", "contact_identified", "contact_sunk", "torpedo_missed", "spotted":
			_say(event.text)


# ---------------------------------------------------------------- Keys and stick

func _key(action: String, strength: float) -> void:
	if is_equal_approx(_pressed.get(action, 0.0), strength):
		return
	_pressed[action] = strength
	var event := InputEventAction.new()
	event.action = action
	event.pressed = strength > 0.0
	event.strength = strength
	Input.parse_input_event(event)


func _tap(action: String) -> void:
	_key(action, 1.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_key(action, 0.0)
	await get_tree().process_frame


func _let_go_of_everything() -> void:
	for action: String in _pressed.keys():
		_key(action, 0.0)


## Pushes the stick far enough to turn at these speeds, in degrees a second.
func _look(right: float, up: float, full_speed: float) -> void:
	for way: Array in [["look_right", "look_left", right], ["look_up", "look_down", up]]:
		var edge := InputMap.action_get_deadzone(way[0])
		var push := sqrt(clampf(absf(way[2]) / full_speed, 0.0, 1.0))
		var strength := 0.0 if absf(way[2]) < 0.02 else edge + (1.0 - edge) * push
		_key(way[0], strength if way[2] > 0.0 else 0.0)
		_key(way[1], strength if way[2] < 0.0 else 0.0)


## How briskly to close on what is being looked at, without overshooting when frames are slow.
func _gain() -> float:
	return minf(7.0, 0.5 / maxf(get_process_delta_time(), 0.001))


func _look_towards(point: Vector3) -> float:
	# Judged from the eye itself, which leans with the boat.
	var to := _player.camera.global_transform.affine_inverse() * point
	var right := rad_to_deg(atan2(to.x, -to.z))
	var up := rad_to_deg(atan2(to.y, Vector2(to.x, to.z).length()))
	var gain := _gain()
	_look(right * gain, up * gain, 135.0)
	return maxf(absf(right), absf(up))


# ---------------------------------------------------------------- Walking

func _fits(cell: Vector2i, probe: PhysicsShapeQueryParameters3D) -> bool:
	probe.transform.origin = Vector3(cell.x * CELL, 0.95, cell.y * CELL)
	return _player.get_world_3d().direct_space_state.intersect_shape(probe, 1).is_empty()


func _learn_the_deck() -> void:
	var body := CapsuleShape3D.new()
	body.radius = (_player._shape.shape as CapsuleShape3D).radius + 0.02
	body.height = 1.7
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = body
	probe.collision_mask = 1
	var todo: Array[Vector2i] = [_cell_of(_player.global_position)]
	var tried := {}
	while not todo.is_empty():
		var cell: Vector2i = todo.pop_back()
		if tried.has(cell) or absi(cell.x) > 25 or absi(cell.y) > 60:
			continue
		tried[cell] = true
		if _fits(cell, probe) or tried.size() == 1:
			_cells[cell] = true
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				todo.append(cell + way)


func _cell_of(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x / CELL), roundi(at.z / CELL))


## Steps from every square to where the player stands now.
func _distances() -> Dictionary:
	var start := _cell_of(_player.global_position)
	if not _cells.has(start):
		var best := INF
		for cell: Vector2i in _cells:
			var d := Vector2(cell).distance_to(Vector2(start))
			if d < best:
				best = d
				start = cell
	var out := {start: 0}
	var todo: Array[Vector2i] = [start]
	var at := 0
	while at < todo.size():
		var cell := todo[at]
		at += 1
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + way
			if _cells.has(next) and not out.has(next):
				out[next] = out[cell] + 1
				todo.append(next)
	return out


func _walk_to(goal: Vector2i, steps: Dictionary) -> bool:
	var path: Array[Vector2i] = [goal]
	while steps[path[-1]] > 0:
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = path[-1] + way
			if steps.get(next, 1 << 30) < steps[path[-1]]:
				path.append(next)
				break
	path.reverse()
	var patience := 0.0
	var nearest := INF
	while not path.is_empty():
		var delta := get_process_delta_time()
		var here := Vector2(_player.global_position.x, _player.global_position.z)
		# Head for a point a few squares on, so the way is smooth.
		while path.size() > 1 and here.distance_to(Vector2(path[0]) * CELL) < 0.2:
			path.pop_front()
		var to := Vector2(path[0]) * CELL - here
		if path.size() == 1 and to.length() < 0.10:
			break
		var left := path.size() * CELL + to.length()
		patience = 0.0 if left < nearest - 0.02 else patience + delta
		nearest = minf(nearest, left)
		if patience > 4.0:
			_let_go_of_everything()
			return false
		var way := Basis(Vector3.UP, _player.yaw).inverse() * Vector3(to.x, 0.0, to.y).normalized()
		var pace := clampf(to.length() / 0.25, 0.35, 1.0) if path.size() == 1 else 1.0
		for push: Array in [["move_right", way.x], ["move_left", -way.x], ["move_back", way.z], ["move_forward", -way.z]]:
			_key(push[0], maxf(push[1], 0.0) * pace)
		var ahead := _player.camera.global_position + Vector3(to.x, 0.0, to.y).normalized()
		if path.size() > 6:
			_look_towards(ahead)
		else:
			_look(0.0, 0.0, 135.0)
		await get_tree().process_frame
	_let_go_of_everything()
	return true


## Walks to where the control can be reached and looks at it.
func _go_to(id: String) -> bool:
	for again in 3:
		if await _try_to_reach(id):
			return true
		if _failed != "":
			return false
		_trouble_with("%s could not be pointed at; %s was" % [id, "nothing" if _player.focused == null else _player.focused.id])
		await _wait(2.0)
	_failed = "could not walk to %s and point at it" % _stations.controls[id].title
	return false


func _try_to_reach(id: String) -> bool:
	if _failed != "":
		return false
	if not _stations.controls.has(id):
		_failed = "there is no control called " + id
		return false
	var control: BoatControl = _stations.controls[id]
	if _player.focused == control:
		return true
	var shape: Node3D = control.part.find_children("*", "CollisionShape3D", true, false)[0]
	var space := _player.get_world_3d().direct_space_state
	var steps := _distances()
	var spots := []
	for cell: Vector2i in steps:
		var eye := Vector3(cell.x * CELL, LocalPlayer.STAND_EYE, cell.y * CELL)
		var to := shape.global_position - eye
		var flat := Vector2(to.x, to.z).length()
		if to.length() > LocalPlayer.REACH - 0.15 or flat < 0.4:
			continue
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, shape.global_position, 1))
		if wall.is_empty() or wall.position.distance_to(shape.global_position) < 0.3:
			spots.append([steps[cell] * CELL + to.length() * 1.5, cell])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in range(0, mini(spots.size(), 60), 6):
		if not await _walk_to(spots[i][1], _distances()):
			continue
		var tries := 0
		while tries < 90:
			tries += 1
			var off := _look_towards(shape.global_position)
			await get_tree().process_frame
			if _player.focused == control and (off < 0.4 or tries > 60):
				break
		_look(0.0, 0.0, 135.0)
		await get_tree().process_frame
		if _player.focused == control:
			return true
	return false


# ---------------------------------------------------------------- Working a control

func _press(id: String) -> bool:
	if not await _go_to(id):
		return false
	await _tap("interact")
	await _wait(0.7)
	return true


## Turns a dial or lever a click at a time, or held down over a long way, watching the reading.
func _set_to(id: String, wanted: float) -> bool:
	if not await _go_to(id):
		return false
	var control: BoatControl = _stations.controls[id]
	var click: float = control.entry.get("step", 1.0)
	var patience := 0.0
	while patience < 30.0:
		patience += maxf(get_process_delta_time(), 0.01)
		var off := wanted - float(control.current())
		if control.entry.get("wrap", false):
			off = wrapf(off, -180.0, 180.0)
		if absf(off) < click * 0.75:
			_let_go_of_everything()
			await _wait(0.7)
			return true
		var action := "control_increase" if off > 0.0 else "control_decrease"
		_key("control_decrease" if off > 0.0 else "control_increase", 0.0)
		if control.entry.kind == "dial" and absf(off) > click * 12.0:
			_key(action, 1.0)
			await get_tree().process_frame
		else:
			_key(action, 0.0)
			await _tap(action)
		if _player.focused != control:
			_let_go_of_everything()
			if not await _go_to(id):
				return false
	_let_go_of_everything()
	_failed = "%s would not go to %s; it reads %s" % [control.title, wanted, control.current()]
	return false


func _switch(id: String, on: bool) -> bool:
	if not await _go_to(id):
		return false
	var control: BoatControl = _stations.controls[id]
	if bool(control.current()) == on:
		return true
	await _tap("interact")
	for i in 20:
		await _wait(0.2)
		if bool(control.current()) == on:
			return true
	_failed = "%s would not go %s" % [control.title, "over" if on else "back"]
	return false


# ---------------------------------------------------------------- The attack

func _prepare() -> void:
	if await _set_to("torpedo_depth", 3.048):
		_say("torpedoes set to run at 10 feet")
	if await _set_to("salvo_size", _stations.controls.salvo_size.entry.options.find(4)):
		_say("salvo of four")


## Faster time while nothing needs doing, as far as the clock allows.
func _pace(wanted: float) -> void:
	var clock: Dictionary = Net.snapshot.clock
	for i in 5:
		if clock.multiplier >= wanted or clock.multiplier >= clock.max_multiplier:
			break
		await _tap("time_faster")
		await _wait(0.4)
		clock = Net.snapshot.clock


func _steer_for(target: Dictionary) -> void:
	if target.is_empty():
		return
	if absf(Net.snapshot.boat.depth_m - Net.snapshot.boat.periscope_depth_m) > 3.0 and Net.snapshot.boat.ordered_depth_m != null \
			and absf(Net.snapshot.boat.ordered_depth_m - Net.snapshot.boat.periscope_depth_m) > 1.5:
		await _set_to("depth_order", Net.snapshot.boat.periscope_depth_m)
	var state := Net.snapshot
	if target.status not in ["tracked", "fading"]:
		# Lost: slow down, so the hydrophone can hear, and leave finding her again to the periscope.
		if state.boat.telegraph != "slow":
			_say("contact %s lost; slowing down to listen" % target.id)
			await _set_to("telegraph_port", SimCommands.TELEGRAPH.find("slow"))
		return
	_captain.look(state)
	_captain.approach(target)
	if _captain.orders.has("helm"):
		var course: float = _captain.orders.helm.heading_deg
		var now: Variant = state.boat.ordered_heading_deg
		var change := 180.0 if now == null else absf(wrapf(course - float(now), -180.0, 180.0))
		# Do not turn right about until she has had a few minutes to show that it is needed.
		var settled: bool = change < 90.0 or _captain._firing >= 0.0 or _now() - _turned_at > 240.0
		if settled and change > (3.5 if _captain._firing >= 0.0 else 9.0):
			if change > 90.0:
				_turned_at = _now()
			if await _set_to("course_order", roundf(course)):
				_say("steering %03d for contact %s, bearing %03d, about %d m" % [roundi(course) % 360, target.id, roundi(target.bearing_deg) % 360, roundi(target.range_m)])
	if _captain.orders.has("telegraph") and _captain.orders.telegraph.order != state.boat.telegraph:
		await _set_to("telegraph_port", SimCommands.TELEGRAPH.find(_captain.orders.telegraph.order))


## Takes the boat to another depth by hand on the fore planes, holds her there, and gives the planes back to the sailors.
func _work_the_planes(wanted: float) -> void:
	var from: float = Net.snapshot.boat.depth_m
	var until := _now() + 420.0
	var held := 0.0
	await _set_to("after_planes", 0.0)
	var start := _now()
	var last := start
	var before := from
	var worst := 0.0
	while _failed == "" and _now() < until and held < 60.0:
		var boat: Dictionary = Net.snapshot.boat
		var off: float = wanted - boat.depth_m
		# Ease the planes before she gets there: she keeps going for a while.
		var rate := (float(boat.depth_m) - before) / maxf(_now() - last, 0.5) if last > start else 0.0
		before = boat.depth_m
		await _set_to("fore_planes", roundf(clampf(-off * 2.0 + rate * 45.0, -20.0, 20.0)))
		held = held + _now() - last if absf(off) < 2.5 else 0.0
		worst = maxf(worst, absf(off)) if held > 0.0 else 0.0
		last = _now()
		await _wait(0.5)
	if held < 60.0:
		_trouble_with("she would not settle at %.0f m by hand; she is at %.0f m" % [wanted, Net.snapshot.boat.depth_m])
		_say("could not settle at %.0f m by hand" % wanted)
	else:
		_say("by hand from %.0f to %.0f m, and held within %.1f m for a minute" % [from, wanted, worst])
	await _set_to("depth_order", Net.snapshot.boat.periscope_depth_m)


func _attack(target: Dictionary) -> void:
	if _failed != "" or target.is_empty():
		return
	var f: Dictionary = Net.snapshot.solution
	if f.fire_order != null:
		return
	var due: float = _salvo.get("look_at", 0.0)
	if _now() >= due and target.range_m < 16000.0:
		await _take_a_look(target)
		var until: Variant = Net.snapshot.solution.time_to_fire_s
		var next := clampf(target.range_m / 45.0, 20.0, 120.0)
		_salvo["look_at"] = _now() + (next if until == null else clampf(until - 45.0, 10.0, next))
	if target.range_m > CLOSE_M or _failed != "":
		return
	if not _salvo.get("caps", false):
		for n in 4:
			await _switch("tube_%d" % (n + 1), true)
		if _failed == "":
			_salvo["caps"] = true
			_say("bow caps 1 to 4 open")
	f = Net.snapshot.solution
	if f.contact != target.id:
		return
	# Figures from an old look are no use: each angle is worked out from a fresh mark.
	if _salvo.get("marks_used", 0) < _marks:
		_salvo["marks_used"] = _marks
		await _work_out_angle()
	f = Net.snapshot.solution
	if f.time_to_fire_s != null and f.time_to_fire_s < 40.0 and f.get("salvo_chance", f.hit_chance) > _good_enough(target) and f.torpedo_run_m < 3600.0:
		if await _press("fire"):
			_say("fire on the angle: %.0f s to go, run %.0f m, chance of a hit %.0f%%" % [f.time_to_fire_s, f.torpedo_run_m, f.get("salvo_chance", f.hit_chance) * 100.0])
			for i in 90:
				if _fired > 0 or Net.snapshot.solution.fire_order == null:
					break
				await _wait(1.0)


## Hold out for a good shot while she is still coming on, and take a fair one before she draws away.
func _good_enough(target: Dictionary) -> float:
	var ahead := absf(wrapf(target.bearing_deg + 180.0 - target.course_deg, -180.0, 180.0))
	return 0.5 if ahead < 60.0 else (0.4 if ahead < 80.0 else 0.28)


## Copies the plot, works out the angle, and reads the torpedo board that opens.
func _work_out_angle() -> void:
	await _press("solution_plot")
	if not await _press("solve"):
		return
	if _player.mode != LocalPlayer.Mode.PANEL or not UI.is_panel_open():
		_failed = "the torpedo board did not open"
		return
	await _wait(1.0)
	var f: Dictionary = Net.snapshot.solution
	if f.time_to_fire_s != null:
		_say("worked out: fire in %.0f s, run %.0f m, chance of a hit %.0f%%" % [f.time_to_fire_s, f.torpedo_run_m, f.get("salvo_chance", f.hit_chance) * 100.0])
	await _tap("station_exit")
	await _wait(0.3)
	if UI.is_panel_open() or _player.mode != LocalPlayer.Mode.WALK:
		_failed = "the torpedo board would not close"


## Up, on to the bearing, mark, down.
func _take_a_look(target: Dictionary) -> void:
	if not await _switch("periscope_attack", true):
		return
	for i in 40:
		if Net.snapshot.periscope.usable:
			break
		await _wait(0.5)
	if not await _press("periscope_train_attack"):
		return
	if _player.mode != LocalPlayer.Mode.PERISCOPE:
		_failed = "the attack periscope did not open"
		return
	var view: Node = _stations.periscope
	var marked := false
	var patience := 0.0
	var lost: bool = target.status not in ["tracked", "fading"]
	while patience < (30.0 if lost else 14.0):
		patience += get_process_delta_time()
		var bearing: float = target.bearing_deg
		for c: Dictionary in Net.snapshot.contacts:
			if c.id == target.id:
				bearing = c.bearing_deg
		if lost and Net.snapshot.periscope.on_contact != target.id:
			bearing += sin(patience * TAU / 28.0) * 40.0  # she may have moved: search to either side
		var off := wrapf(bearing - view.bearing, -180.0, 180.0)
		_look(off * minf(4.0, _gain()), 0.0, 75.0 * view._field / 40.0)
		await get_tree().process_frame
		if absf(off) < (4.0 if lost else 0.6) and Net.snapshot.periscope.on_contact == target.id:
			_look(0.0, 0.0, 75.0)
			await _tap("interact")
			await _wait(0.8)
			marked = Net.snapshot.solution.contact == target.id
			break
	_look(0.0, 0.0, 75.0)
	await _tap("station_exit")
	await _wait(0.2)
	if marked:
		_marks += 1
		_say("marked %s: bearing %03d, about %d m" % [target.id, roundi(target.bearing_deg) % 360, roundi(target.range_m)])
	else:
		_say("nothing to be seen on %03d" % (roundi(target.bearing_deg) % 360))
	await _switch("periscope_attack", false)


func _slip_away() -> void:
	while Net.snapshot.solution.fire_order != null:
		await _wait(0.5)  # let the whole salvo go
	var away := wrapf(float(Net.snapshot.boat.heading_deg) + 120.0, 0.0, 360.0)
	await _set_to("depth_order", 60.96)
	await _set_to("course_order", roundf(away))
	if _failed == "":
		_say("going deep and turning away")


func _await_result() -> void:
	var until := _now() + 420.0
	while _hits == 0 and _now() < until:
		await _wait_quickly(2.0)
	if _marks == 0:
		_failed = "never marked the target through the periscope"
	elif _hits == 0:
		_failed = "the attack was carried out, but every torpedo missed on this patrol"
