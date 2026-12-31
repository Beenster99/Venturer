class_name BoatControl
extends Node
## Drives one moving part. Shows what the boat says, except while someone here is working it, when it follows the hand.

const HOLD_AFTER_S := 1.2    # trust the hand this long before listening to the boat again
const SEND_EVERY_S := 0.1
const SETTLE_S := 0.45       # a dial that sets an order waits until the hand pauses

var id := ""
var entry := {}
var part: Node3D               ## the first of its moving parts, the one a hand reaches for
var title := ""
var target_size := 0.0       ## how much room it takes up, to choose between two that overlap
var _middle: Node3D          ## what a player looks at to mean this one
var look_at_point := Vector3.INF     ## the work itself, where that is not the moving part: the tube behind an open door
var also_lit: Array = []     ## what else belongs to it and is outlined with it
var _parts: Array[Dictionary] = []      # {node, rest, axis, min, max, slide}; a pair of doors has two
var _solid: Array[StaticBody3D] = []    # what a door blocks the way with
var _shown := 0.0
var _hand: Variant = null      # the value being set, or null
var _hand_from: Variant = null  # where a dial stood before this turn of it
var _hand_age := 0.0
var _unsent := false
var _since_sent := 0.0
var _press := 0.0
var _carry := 0.0
var _working := 0.0            # above zero while somebody here is at a job
var _sounded := 0
var _let_by_s := 0.0           # a sailor is going through this shut door


func setup(node: Node3D) -> void:
	part = node
	add_to_group("fittings")
	id = str(node.get_meta("control_id"))
	# The diesel-electric boats have a generator switch where the T-class has a clutch.
	entry = ControlTable.find(id.replace("engine_clutch", "generator_switch") if "enerator" in str(node.get_meta("title", "")) else id)
	title = entry.get("name", str(node.get_meta("title", "")))
	name = "Drive_" + id
	for area: Area3D in node.find_children("*", "Area3D", true, false):
		for shape: CollisionShape3D in area.find_children("*", "CollisionShape3D", true, false):
			if _middle == null:
				_middle = shape
			target_size += shape.shape.get_debug_mesh().get_aabb().size.length()
	_shown = ControlTable.ratio(entry, ControlTable.value(entry, Net.snapshot)) if not entry.is_empty() else 0.0
	add_part(node)


func middle() -> Vector3:
	return _middle.global_position if _middle != null else part.global_position


## Another node that moves with this control, such as the other leaf of a pair of doors.
func add_part(node: Node3D) -> void:
	var least: float = node.get_meta("min_deg", 0.0)
	var most: float = node.get_meta("max_deg", 0.0)
	if not entry.is_empty() and entry.kind == "dial" and entry.get("wrap", false):
		most = 360.0 * (1.0 if most >= least else -1.0)
		least = 0.0
	if id.begins_with("door_"):
		node.set_script(DoorLeaf)
		for body: StaticBody3D in node.find_children("*", "StaticBody3D", true, false):
			_solid.append(body)
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # moved every drawn frame
	_parts.append({"node": node, "rest": node.transform, "axis": (node.get_meta("axis", Vector3.BACK) as Vector3).normalized(),
		"min": least, "max": most, "slide": node.get_meta("slide_m", 0.0)})
	_pose()


## What this door blocks the way with. Empty for anything else.
func solid() -> Array[StaticBody3D]:
	return _solid


## A line round it while the player points at it.
func light_up(on: bool) -> void:
	Outline.show_on(_parts.map(func(p: Dictionary) -> Node3D: return p.node) + also_lit, on)


func usable() -> bool:
	return not entry.is_empty() and entry.kind != "show"


func current() -> Variant:
	return _hand if _hand != null else ControlTable.value(entry, Net.snapshot)


func words(metric: bool) -> String:
	return ControlTable.words(entry, current(), Net.snapshot, metric)


## One tap: presses buttons, flips switches, moves a lever on one place.
func tap() -> void:
	if entry.kind in ["press", "toggle"]:
		_sound()
	match entry.kind:
		"toggle" when entry.has("pump") and not current() and ControlTable.is_dry(entry, Net.snapshot):
			_press = 1.0
			Net.notice.emit("%s is dry. There is nothing to pump." % ControlTable.room(Net.snapshot, entry.pump).get("name", "That room"))
		"press":
			_press = 1.0
			ControlTable.give(entry, true, Net.snapshot)
		"toggle":
			_press = 1.0
			_hand = not current()
			_hand_age = 0.0
			ControlTable.give(entry, _hand, Net.snapshot)
		"dial":
			if entry.has("gear"):  # a short press only changes between power and hand
				_sound()
				Net.send_command("hand_gear", {"gear": entry.gear, "on": not ControlTable.reading(Net.snapshot, entry.by_hand)})
		"detent":
			turn(1.0 if current() < entry.options.size() - 1 else -(entry.options.size() - 1.0))


## A sailor opens this shut door, goes through and shuts it behind him. The boat's state does not change.
func let_by() -> void:
	if _let_by_s <= 0.0 and current() != true:
		RoomState.sound("door_open", part.global_position)
	_let_by_s = 1.2


func is_open_enough() -> bool:
	return _shown > 0.75


## One stroke at a job done by hand.
func work() -> void:
	_working = 1.0
	ControlTable.work(entry, Net.snapshot)


## Where the eye rests while a hand is at it.
func eye_point() -> Vector3:
	return look_at_point if look_at_point != Vector3.INF else part.global_position


## Moves by a number of steps. Part steps add up.
func turn(steps: float) -> void:
	if entry.is_empty() or entry.kind not in ["dial", "detent"]:
		return
	_carry += steps
	var whole := int(_carry)
	if whole == 0:
		return
	_carry -= whole
	var before: Variant = current()
	var after: Variant
	if entry.kind == "detent":
		after = clampi(before + whole, 0, entry.options.size() - 1)
	elif entry.get("wrap", false):
		after = fposmod(snappedf(before, entry.step) + whole * entry.step, 360.0)
	else:
		after = clampf(snappedf(before, entry.step) + whole * entry.step, entry.lo, entry.hi)
	if after == before:
		return
	if not _unsent:
		_hand_from = before
	_hand = after
	_hand_age = 0.0
	_unsent = true
	_sound()


## Only what a hand makes of it. The machinery that answers is heard through the boat's own state.
func _sound() -> void:
	var now := Time.get_ticks_msec()
	if now - _sounded < 90:
		return
	_sounded = now
	var audio := get_node_or_null("/root/Audio")
	if audio == null or not audio.has_method("play"):
		return
	var kind := "dial"
	if id in ["helm_wheel", "fore_planes", "after_planes", "after_planes_hand", "hydrophone_train", "blow_main"]:
		kind = "wheel"
	elif entry.kind == "detent" or id in ["main_vents", "q_tank", "fire_now"] or id.begins_with("tube"):
		kind = "lever"
	elif entry.kind in ["toggle", "press"]:
		kind = "switch"
	audio.call("play", kind, part.global_position)


func let_go() -> void:
	_carry = 0.0
	if _unsent:
		_send()


func _send() -> void:
	_unsent = false
	_since_sent = 0.0
	ControlTable.give(entry, _hand, Net.snapshot, _hand_from)


func _process(delta: float) -> void:
	if entry.is_empty():
		return
	_since_sent += delta
	if _hand != null:
		_hand_age += delta
		if _unsent and _since_sent >= SEND_EVERY_S and (entry.get("live", false) or _hand_age >= SETTLE_S):
			_send()
		if not _unsent and _hand_age > HOLD_AFTER_S and not _is_catching_up():
			_hand = null
	var goal := ControlTable.ratio(entry, current())
	if _let_by_s > 0.0:
		_let_by_s -= delta
		if _let_by_s > 0.0:
			goal = 1.0
		elif current() != true:
			RoomState.sound("door_shut", part.global_position)
	if entry.get("wrap", false):
		_shown = fposmod(_shown + wrapf(goal - _shown, -0.5, 0.5) * minf(1.0, delta * 14.0), 1.0)
	else:
		_shown = lerpf(_shown, goal, 1.0 - exp(-delta * entry.get("ease", 14.0 if entry.kind == "dial" else 9.0)))
	if not _solid.is_empty():
		_let_people_by(absf(goal - _shown) > 0.03)
	_working = maxf(0.0, _working - delta * 0.8)
	_press = maxf(0.0, _press - delta * 3.5)
	_pose()


## The planes follow a hand wheel slowly. The wheel stays where it was put until they have come round to it.
func _is_catching_up() -> bool:
	return entry.has("gear") and _hand_age < 32.0 and absf(float(_hand) - ControlTable.value(entry, Net.snapshot)) > 0.6


## A door never catches anyone: it blocks the way only once it has stopped and nobody stands in it.
func _let_people_by(moving: bool) -> void:
	var blocks := _solid[0].collision_layer != 0
	if not moving and not blocks:
		var player := get_tree().get_first_node_in_group("local_player") as Node3D
		for leaf: Dictionary in _parts:
			if player != null and _is_in_the_way(leaf.node, player.global_position):
				return
	if blocks == moving:
		for body in _solid:
			body.collision_layer = 0 if moving else 1


func _is_in_the_way(leaf: Node3D, feet: Vector3) -> bool:
	for body in _solid:
		if not leaf.is_ancestor_of(body):
			continue
		for shape: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
			var box := shape.shape.get_debug_mesh().get_aabb().grow(0.27)
			for height: float in [0.3, 0.9, 1.5]:
				if box.has_point(shape.to_local(feet + Vector3.UP * height)):
					return true
	return false


## How far the part is turned from rest, in radians.
func angle() -> float:
	return deg_to_rad(lerpf(_parts[0].min, _parts[0].max, _shown))


func _pose() -> void:
	var at := _shown
	if entry.get("kind", "") == "press":
		at = sin(_press * PI)
	for p in _parts:
		var node: Node3D = p.node
		if p.slide != 0.0:
			node.transform = (p.rest as Transform3D).translated_local(p.axis * p.slide * at)
		elif p.min != p.max:
			# The rest pose is where the maker drew it: zero degrees.
			node.transform = p.rest * Transform3D(Basis(p.axis, deg_to_rad(lerpf(p.min, p.max, at))), Vector3.ZERO)
		elif _working > 0.0:
			node.transform = (p.rest as Transform3D).translated_local(Vector3(sin(Time.get_ticks_msec() * 0.021), cos(Time.get_ticks_msec() * 0.017), 0.0) * 0.003 * _working)
		if node is DoorLeaf:
			node.openness = clampf(_shown, 0.0, 1.0)
