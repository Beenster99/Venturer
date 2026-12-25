class_name Binoculars
extends CanvasLayer
## The pair every man carries round his neck, 7x50s. This draws what their owner sees through them, and makes the pair
## that others see in his hands.

const FIELD_DEG := 8.5
const RAISE_S := 0.32
const RADIUS := 0.47                  ## of one field, in screen heights
const APART := 0.62                   ## each field's centre from the middle, in radii
const WAIT_TO_SHOW := 0.6
const INK := Color(0.80, 0.77, 0.68)

var up := 0.0                         ## 0 hanging, 1 at the eyes
var sway := Vector3.ZERO              ## the hands are never quite still, radians

var _bearing := -1.0
var _t := 0.0
var _glass := ColorRect.new()
var _words := Control.new()
static var _pieces: Array = []


func _init() -> void:
	layer = 3
	visible = false
	var optics := ShaderMaterial.new()
	optics.shader = load("res://player/binoculars.gdshader")
	_glass.material = optics
	for part: Control in [_glass, _words]:
		part.set_anchors_preset(Control.PRESET_FULL_RECT)
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(part)
	_words.draw.connect(_draw_words)


## Moves them to the eyes or down again. Returns how wide he sees. bearing: which way he looks, or below nothing where it means nothing.
func step(delta: float, raised: bool, fov: float, bearing: float) -> float:
	up = move_toward(up, float(raised), delta / RAISE_S)
	visible = up > 0.0
	if not visible:
		sway = Vector3.ZERO
		return fov
	_t += delta
	var size := deg_to_rad(0.11) * up
	sway = Vector3(sin(_t * 1.1) + 0.5 * sin(_t * 2.7 + 1.0), sin(_t * 0.8 + 2.0) + 0.4 * sin(_t * 2.1), 0.6 * sin(_t * 0.6)) * size
	var shown := smoothstep(0.0, 1.0, up)
	var screen := _glass.size
	var aspect := screen.x / maxf(screen.y, 1.0)
	var fits := minf(RADIUS, aspect * 0.49 / (1.0 + APART))
	var optics := _glass.material as ShaderMaterial
	optics.set_shader_parameter("aspect", aspect)
	optics.set_shader_parameter("radius", fits * lerpf(2.6, 1.0, shown))      # from too near to see their rims, to the eyes
	optics.set_shader_parameter("dark", smoothstep(0.0, 0.5, up))
	if roundi(bearing) != roundi(_bearing) or (up > WAIT_TO_SHOW) != _words.visible:
		_bearing = bearing
		_words.visible = up > WAIT_TO_SHOW
		_words.queue_redraw()
	return lerpf(fov, FIELD_DEG, float(raised))


## In the dark between the two fields, for calling it out to the others.
func _draw_words() -> void:
	if _bearing < 0.0:
		return
	var high := _words.size.y
	var size := roundi(maxf(24.0 * high / 1080.0, 14.0))
	var text := "Bearing %03d°" % [roundi(_bearing) % 360]
	_words.draw_string(VTheme.font("sans"), Vector2(0.0, high * 0.945), text, HORIZONTAL_ALIGNMENT_CENTER, _words.size.x, size, INK)


## The pair as others see it. The eyepieces are at the origin and it looks along -Z.
static func model() -> Node3D:
	if _pieces.is_empty():
		_make()
	var out := Node3D.new()
	for piece: Array in _pieces:
		var mesh := MeshInstance3D.new()
		mesh.mesh = piece[0]
		mesh.transform = piece[1]
		mesh.material_override = piece[2]
		mesh.visibility_range_end = 14.0
		out.add_child(mesh)
	return out


static func _make() -> void:
	var skin := _stuff(Color(0.028, 0.028, 0.030), 0.78, 0.0)      # pebbled leather
	var metal := _stuff(Color(0.055, 0.055, 0.058), 0.42, 0.55)
	var rubber := _stuff(Color(0.015, 0.015, 0.015), 0.9, 0.0)
	var lens := _stuff(Color(0.03, 0.05, 0.07), 0.04, 0.3)
	for side: float in [-1.0, 1.0]:
		var eye := Vector3(side * 0.032, 0.0, 0.0)
		var front := Vector3(side * 0.058, 0.0, 0.0)      # the prisms set the big lenses wider than the eyes
		_tube(rubber, eye, 0.000, 0.012, 0.017, 0.016)
		_tube(metal, eye, 0.012, 0.045, 0.014, 0.015)
		var box := BoxMesh.new()
		box.size = Vector3(0.056, 0.044, 0.044)
		_pieces.append([box, Transform3D(Basis.IDENTITY, (eye + front) * 0.5 + Vector3(0.0, 0.0, -0.066)), skin])
		_tube(skin, front, 0.086, 0.150, 0.021, 0.029)
		_tube(metal, front, 0.150, 0.172, 0.030, 0.031)
		_tube(lens, front, 0.1715, 0.1725, 0.027, 0.027)
	_tube(metal, Vector3.ZERO, 0.050, 0.125, 0.007, 0.007)      # the hinge
	_tube(metal, Vector3.ZERO, 0.038, 0.050, 0.012, 0.012)
	var bridge := BoxMesh.new()
	bridge.size = Vector3(0.080, 0.008, 0.022)
	for z: float in [-0.060, -0.112]:
		_pieces.append([bridge, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z)), metal])


static func _tube(stuff: Material, at: Vector3, from: float, to: float, near: float, far: float) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = far
	tube.bottom_radius = near
	tube.height = to - from
	tube.radial_segments = 20
	tube.rings = 0
	_pieces.append([tube, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), at + Vector3(0.0, 0.0, -(from + to) * 0.5)), stuff])


static func _stuff(colour: Color, rough: float, metal: float) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = colour
	out.roughness = rough
	out.metallic = metal
	return out
