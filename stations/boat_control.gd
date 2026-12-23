class_name BoatControl
extends Node
## Drives one moving part. Shows what the boat says, except while someone here is working it, when it follows the hand.

const HOLD_AFTER_S := 1.2    # trust the hand this long before listening to the boat again
const SEND_EVERY_S := 0.1
const SETTLE_S := 0.45       # a dial that sets an order waits until the hand pauses

var id := ""
var entry := {}
var part: Node3D
var title := ""
var target_size := 0.0       ## how much room it takes up, to choose between two that overlap
var _rest: Transform3D
var _axis := Vector3.BACK
var _min := 0.0
var _max := 0.0
var _slide := 0.0
var _shown := 0.0
var _hand: Variant = null      # the value being set, or null
var _hand_age := 0.0
var _unsent := false
var _since_sent := 0.0
var _press := 0.0
var _carry := 0.0
var _sounded := 0


func setup(node: Node3D) -> void:
	part = node
	id = str(node.get_meta("control_id"))
	entry = ControlTable.find(id)
	title = entry.get("name", str(node.get_meta("title", "")))
	_rest = node.transform
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # moved every drawn frame
	_axis = (node.get_meta("axis", Vector3.BACK) as Vector3).normalized()
	_min = node.get_meta("min_deg", 0.0)
	_max = node.get_meta("max_deg", 0.0)
	_slide = node.get_meta("slide_m", 0.0)
	name = "Drive_" + id
	for area: Area3D in node.find_children("*", "Area3D", true, false):
		for shape: CollisionShape3D in area.find_children("*", "CollisionShape3D", true, false):
			target_size += shape.shape.get_debug_mesh().get_aabb().size.length()
	if not entry.is_empty() and entry.kind == "dial" and entry.get("wrap", false):
		_min = 0.0
		_max = 360.0 * (1.0 if _max >= _min else -1.0)
	_shown = ControlTable.ratio(entry, ControlTable.value(entry, Net.snapshot)) if not entry.is_empty() else 0.0
	_pose()


func usable() -> bool:
	return not entry.is_empty()


func current() -> Variant:
	return _hand if _hand != null else ControlTable.value(entry, Net.snapshot)


func words(metric: bool) -> String:
	return ControlTable.words(entry, current(), Net.snapshot, metric)


## One tap: presses buttons, flips switches, moves a lever on one place.
func tap() -> void:
	if entry.kind in ["press", "toggle"]:
		_sound()
	match entry.kind:
		"press":
			_press = 1.0
			ControlTable.give(entry, true, Net.snapshot)
		"toggle":
			_press = 1.0
			_hand = not current()
			_hand_age = 0.0
			ControlTable.give(entry, _hand, Net.snapshot)
		"detent":
			turn(1.0 if current() < entry.options.size() - 1 else -(entry.options.size() - 1.0))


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
	if id in ["helm_wheel", "fore_planes", "after_planes", "hydrophone_train", "blow_main"]:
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
	ControlTable.give(entry, _hand, Net.snapshot)


func _process(delta: float) -> void:
	if entry.is_empty():
		return
	_since_sent += delta
	if _hand != null:
		_hand_age += delta
		if _unsent and _since_sent >= SEND_EVERY_S and (entry.get("live", false) or _hand_age >= SETTLE_S):
			_send()
		if not _unsent and _hand_age > HOLD_AFTER_S:
			_hand = null
	var goal := ControlTable.ratio(entry, current())
	if entry.get("wrap", false):
		_shown = fposmod(_shown + wrapf(goal - _shown, -0.5, 0.5) * minf(1.0, delta * 14.0), 1.0)
	else:
		_shown = lerpf(_shown, goal, 1.0 - exp(-delta * (14.0 if entry.kind == "dial" else 9.0)))
	_press = maxf(0.0, _press - delta * 3.5)
	_pose()


## How far the part is turned from rest, in radians.
func angle() -> float:
	return deg_to_rad(lerpf(_min, _max, _shown))


func _pose() -> void:
	var at := _shown
	if entry.get("kind", "") == "press":
		at = sin(_press * PI)
	if _slide != 0.0:
		part.transform = _rest.translated_local(_axis * _slide * at)
	elif _min != _max:
		# The rest pose is where the maker drew it: zero degrees.
		part.transform = _rest * Transform3D(Basis(_axis, deg_to_rad(lerpf(_min, _max, at))), Vector3.ZERO)
