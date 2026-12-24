class_name Gauge
extends Node
## Moves one needle to a reading in the snapshot, with the lag and slight tremor of a real instrument.

var _part: Node3D
var _rest: Transform3D
var _axis := Vector3.BACK
var _path := ""
var _most := 1.0
var _at := 0.0
var _speed := 0.0
var _wraps := false
var _tremor := 0.0


func setup(node: Node3D) -> void:
	_part = node
	node.add_to_group("dials")  # sailors read them
	_rest = node.transform
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # moved every drawn frame
	_axis = (node.get_meta("axis", Vector3.BACK) as Vector3).normalized()
	# A telegraph repeater shows the order that stands, wherever in the boat it was rung from.
	_path = "boat.telegraph" if node.has_meta("telegraph") else str(node.get_meta("gauge"))
	_most = SimCommands.TELEGRAPH.size() - 1.0 if node.has_meta("telegraph") else 1.0
	var span: float = float(node.get_meta("max_value", _most)) - float(node.get_meta("min_value", 0.0))
	_wraps = is_equal_approx(absf(float(node.get_meta("max_deg", 0.0)) - float(node.get_meta("min_deg", 0.0))), 360.0) \
		and (is_equal_approx(span, 360.0) or is_equal_approx(span, 12.0) or is_equal_approx(span, 60.0))
	name = "Gauge_" + _path.replace(".", "_")
	_at = _target()


func shake(strength: float) -> void:
	_tremor = maxf(_tremor, strength)


## 0 at min_value, 1 at max_value.
func _target() -> float:
	var v: Variant = _reading()
	if v == null:
		return 0.0
	var lo: float = _part.get_meta("min_value", 0.0)
	var hi: float = _part.get_meta("max_value", _most)
	var t := inverse_lerp(lo, hi, float(v))
	return fposmod(t, 1.0) if _wraps else clampf(t, -0.02, 1.02)


func _reading() -> Variant:
	match _path:
		"clock.hour", "clock.hours":
			return fposmod(_hours(), 12.0)
		"clock.minute", "clock.minutes":
			return fposmod(_hours() * 60.0, 60.0)
		"boat.telegraph":
			return SimCommands.TELEGRAPH.find(ControlTable.reading(Net.snapshot, _path))
	var v: Variant = ControlTable.reading(Net.snapshot, _path)
	return v if v is float or v is int else null


func _hours() -> float:
	return Net.snapshot.get("clock", {}).get("time_of_day_h", 0.0)


func _process(delta: float) -> void:
	var step := minf(delta, 0.05)
	var error := _target() - _at
	if _wraps:
		error = wrapf(error, -0.5, 0.5)
	_speed += (error * 60.0 - _speed * 13.0) * step  # a touch under critical damping
	_at += _speed * step
	if _wraps:
		_at = fposmod(_at, 1.0)
	_tremor = maxf(0.0, _tremor - delta * 0.8)
	var jitter := _tremor * 0.05 * sin(Time.get_ticks_msec() * 0.09 + _rest.origin.x * 50.0)
	var deg := lerpf(_part.get_meta("min_deg", 0.0), _part.get_meta("max_deg", 0.0), _at + jitter)
	_part.transform = _rest * Transform3D(Basis(_axis, deg_to_rad(deg)), Vector3.ZERO)
