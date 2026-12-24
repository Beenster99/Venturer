extends SeaWindow
## Looking through a periscope. Turning it here turns the real one for everybody.

const FIELD_LOW := 40.0    # degrees seen at 1.5 power
const FIELD_HIGH := 10.0   # and at 6 power
const LETTERS := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}

var bearing := 0.0
var elevation := 0.0
var _hand_age := 10.0
var _since_sent := 0.0
var _unsent := false
var _height := 0.0
var _field := FIELD_LOW
var _wet := 0.0
var _shake := 0.0
var _was_under := true
@onready var _picture: ColorRect = $Picture
@onready var _scale: Control = $Scale


func _ready() -> void:
	super()
	_scale.draw.connect(_draw_scale)
	get_viewport().size_changed.connect(_fit)
	Net.sim_event.connect(func(e: Dictionary) -> void:
		if e.get("type") == "charge_explosion":
			_shake = maxf(_shake, float(e.get("shock", 0.0)) * 6.0))


func look() -> void:
	var state: Dictionary = Net.snapshot.get("periscope", {})
	bearing = state.get("bearing_deg", 0.0)
	_height = state.get("eye_height_m", -10.0)
	_field = FIELD_HIGH if state.get("zoom", 1.5) > 2.0 else FIELD_LOW
	elevation = 0.0
	_was_under = true
	open("periscope")


## Mouse or stick movement in degrees at low power. High power turns more slowly, as the picture is larger.
func turn(right: float, up: float) -> void:
	var fine := _field / FIELD_LOW
	if absf(right) > 0.0001:
		bearing = fposmod(bearing + right * fine, 360.0)
		_hand_age = 0.0
		_unsent = true
	elevation = clampf(elevation + up * fine, -10.0, 35.0)


func swap_power() -> void:
	Net.send_command("periscope_zoom", {"high": Net.snapshot.get("periscope", {}).get("zoom", 1.5) < 2.0})


func mark() -> void:
	ControlTable.mark(Net.snapshot)


func raise(which: String) -> void:
	Net.send_command("periscope", {"raise": which})


func _process(delta: float) -> void:
	var state: Dictionary = Net.snapshot.get("periscope", {})
	_hand_age += delta
	_since_sent += delta
	if _unsent and _since_sent > 0.1:
		_unsent = false
		_since_sent = 0.0
		Net.send_command("periscope_train", {"bearing_deg": bearing})
	if _hand_age > 1.0:  # nobody here is turning it, so follow whoever is
		var goal: float = state.get("bearing_deg", bearing)
		bearing = fposmod(bearing + wrapf(goal - bearing, -180.0, 180.0) * minf(1.0, delta * 6.0), 360.0)
	_height = lerpf(_height, state.get("eye_height_m", -10.0), minf(1.0, delta * 5.0))
	_field = lerpf(_field, FIELD_HIGH if state.get("zoom", 1.5) > 2.0 else FIELD_LOW, minf(1.0, delta * 16.0))
	var under := _height < 0.05
	if _was_under and not under:
		_wet = 1.0
	_was_under = under
	_wet = maxf(0.0, _wet - delta * 0.22)
	_shake = maxf(0.0, _shake - delta * 2.5)
	if sea() != null:
		sea().call("set_eye", bearing, elevation, _height, _field)
	var glass := _picture.material as ShaderMaterial
	var speed: float = absf(Net.snapshot.get("boat", {}).get("speed_kn", 0.0))
	glass.set_shader_parameter("dark", 1.0 - smoothstep(0.02, 0.2, float(state.get("height", 0.0))))
	glass.set_shader_parameter("wet", _wet)
	glass.set_shader_parameter("shake", (_shake + smoothstep(6.0, 9.0, speed) * 1.2) * _motion())  # a scope shivers above six knots
	glass.set_shader_parameter("ticks", 4.0 if _field > 20.0 else 5.0)  # a degree each, or a fifth of one
	glass.set_shader_parameter("night", 1.0 - smoothstep(0.05, 0.3, float(Net.snapshot.get("environment", {}).get("daylight", 1.0))))
	_scale.queue_redraw()


## How much things may shake, from the accessibility settings.
func _motion() -> float:
	var v: Variant = Settings.get_value("accessibility/camera_motion")
	return float(v) if v != null else 1.0


func _fit() -> void:
	var window := get_viewport().get_visible_rect().size
	var side := window.y * 0.75  # clear of the clock above and the reports below
	_picture.size = Vector2(side, side)
	_picture.position = Vector2((window.x - side) * 0.5, window.y * 0.172)
	if sea_view != null:
		var pixels := int(side * get_tree().root.get_final_transform().get_scale().y)
		sea_view.size = Vector2i(pixels, pixels)
		(_picture.material as ShaderMaterial).set_shader_parameter("sea", sea_view.get_texture())


## A bearing ring around the glass, turning as the periscope turns. Numbers are true bearings.
func _draw_scale() -> void:
	var centre := _picture.position + _picture.size * 0.5
	var inner := _picture.size.x * 0.5 * 1.02
	var ink := Color(0.86, 0.78, 0.58)
	var font := _scale.get_theme_font("font", "Label")
	var size := int(_picture.size.x * 0.022)
	for i in 73:
		var off := (i - 36) * 1.0
		var deg := roundf(bearing) + off
		var angle := deg_to_rad((deg - bearing) * 1.6)
		var out := Vector2(sin(angle), -cos(angle))
		var whole := posmod(int(deg), 360)
		var fade := 1.0 - smoothstep(26.0, 36.0, absf(off))
		var long := 0.030 if whole % 10 == 0 else (0.02 if whole % 5 == 0 else 0.011)
		_scale.draw_line(centre + out * inner, centre + out * (inner + _picture.size.x * long), Color(ink, fade * 0.8), 1.5, true)
		if whole % 10 == 0:
			var text: String = LETTERS.get(whole, "%03d" % whole)
			var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
			_scale.draw_set_transform(centre + out * (inner + _picture.size.x * 0.036), angle)
			_scale.draw_string(font, Vector2(-wide.x * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(ink, fade))
			_scale.draw_set_transform(Vector2.ZERO)
	var top := centre + Vector2(0, -inner)
	_scale.draw_colored_polygon(PackedVector2Array([top + Vector2(0, 1), top + Vector2(-7, 13), top + Vector2(7, 13)]), Color(0.85, 0.3, 0.16))
	var state: Dictionary = Net.snapshot.get("periscope", {})
	var side := centre + Vector2(inner * 1.16, 0.0)
	var relative := wrapf(bearing - float(Net.snapshot.get("boat", {}).get("heading_deg", 0.0)), -180.0, 180.0)
	for line: Array in [["%03d°" % (roundi(bearing) % 360), 1.7, 0.0],
			["%s %03d" % ["Green" if relative >= 0.0 else "Red", absi(roundi(relative))], 1.0, 1.5],
			["%s power" % ("6" if state.get("zoom", 1.5) > 2.0 else "1½"), 1.0, 2.8]]:
		_scale.draw_string(font, side + Vector2(0, line[2] * size), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(size * line[1]), ink)
