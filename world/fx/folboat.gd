class_name Folboat
extends Flotsam
## The folding canoe: two or three men paddling together, at rest when she lies still.

const CANOE := "res://assets/ships/folboat.tscn"
const SEATS := {1: [-0.55], 2: [0.62, -0.62], 3: [0.95, 0.0, -0.95]}      ## metres forward of the middle, by how many are in her

var heading := 0.0       ## radians
var speed := 0.0         ## metres a second
var people := 2
var _want := Vector3.ZERO     # x, z, heading as last reported
var _known := false
var _stroke := 0.0
var _effort := 0.0


func setup(_kind: String, luck: int, aboard := 0) -> void:
	people = clampi(aboard, 1, 3)
	_span = 1.0
	_low = 0.015 * people
	_stroke = float(luck % 100) * 0.06
	_model = (load(CANOE) as PackedScene).instantiate()
	add_child(_model)


func _ready() -> void:
	for i in 3:
		var man: Node3D = _model.parts["man_%d" % i]
		man.visible = i < people
		if i < people:
			man.position.z = -float(SEATS[people][i])


func receive(o: Dictionary) -> void:
	_want = Vector3(o.x_m, -float(o.y_m), deg_to_rad(o.get("heading_deg", 0.0)))
	speed = float(o.get("speed_kn", 0.0)) * 0.5144
	if not _known or Vector2(_want.x - x, _want.y - z).length() > 30.0:
		_known = true
		x = _want.x
		z = _want.y
		heading = _want.z
	if clampi(int(o.get("people", people)), 1, 3) != people:
		people = clampi(int(o.get("people", people)), 1, 3)
		_ready()


func step(delta: float, ox: float, oz: float, ocean: Ocean, eye: Vector3) -> void:
	x += sin(heading) * speed * delta
	z -= cos(heading) * speed * delta
	var ease := 1.0 - exp(-delta * 1.5)
	x = lerpf(x, _want.x, ease)
	z = lerpf(z, _want.y, ease)
	heading = lerp_angle(heading, _want.z, ease)
	_turn = -heading
	super.step(delta, ox, oz, ocean, eye)
	# Forty strokes a minute at three knots, both sides counted; left still, they rest the paddles across the boat.
	_effort = move_toward(_effort, clampf(speed / 1.2, 0.0, 1.0), delta * 0.8)
	_stroke = fmod(_stroke + delta * lerpf(1.6, 3.6, _effort) * signf(_effort), TAU * 4.0)
	for i in people:
		var man: Node3D = _model.parts["man_%d" % i]
		var t := _stroke - i * 0.12
		var dip := sin(t)
		man.rotation = Vector3(-0.05 - 0.06 * absf(dip) * _effort, 0.42 * cos(t) * _effort, 0.40 * dip * _effort)
	_model.rotation.z = 0.03 * sin(_stroke) * _effort


func aboard() -> int:
	return people
