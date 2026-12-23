extends SeaWindow
## A free look at the boat from outside. It shows only what the crew could know about, so it gives nothing away.

var _yaw := 215.0
var _pitch := 14.0
var _distance := 110.0
var _yaw_now := 215.0
var _pitch_now := 14.0
var _distance_now := 160.0
@onready var _picture: TextureRect = $Picture


func _ready() -> void:
	super()
	get_viewport().size_changed.connect(_fit)


func look() -> void:
	_distance_now = _distance * 1.35  # drifts in as the view opens
	open("outside")


func turn(right: float, up: float) -> void:
	_yaw += right
	_pitch = clampf(_pitch + up, -35.0, 80.0)


func pull(steps: float) -> void:
	_distance = clampf(_distance * pow(0.88, steps), 45.0, 400.0)


func _process(delta: float) -> void:
	var ease := 1.0 - exp(-delta * 6.0)
	_yaw_now = lerpf(_yaw_now, _yaw, ease)
	_pitch_now = lerpf(_pitch_now, _pitch, ease)
	_distance_now = lerpf(_distance_now, _distance, 1.0 - exp(-delta * 3.0))
	if sea() != null and sea().has_method("set_outside"):
		sea().call("set_outside", fposmod(_yaw_now, 360.0), _pitch_now, _distance_now)


func _fit() -> void:
	if sea_view != null:
		sea_view.size = get_tree().root.size
		_picture.texture = sea_view.get_texture()
