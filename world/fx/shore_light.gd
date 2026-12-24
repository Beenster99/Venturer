class_name ShoreLight
extends Node3D
## A shaded torch on a beach, flashing one letter in Morse over and over. Also draws a flare sent up from the land.

const CODE := {"A": ".-", "B": "-...", "C": "-.-.", "D": "-..", "E": ".", "F": "..-.", "G": "--.", "H": "....", "I": "..", "J": ".---", "K": "-.-", "L": ".-..", "M": "--",
	"N": "-.", "O": "---", "P": ".--.", "Q": "--.-", "R": ".-.", "S": "...", "T": "-", "U": "..-", "V": "...-", "W": ".--", "X": "-..-", "Y": "-.--", "Z": "--.."}
const DOT_S := 0.34            ## a hand torch is slow
const EVERY_S := 8.0
const FLARE_S := 14.0

var x := 0.0
var z := 0.0
var up := 1.5
var bright := 0.0              ## as shown just now, 0..1
var flare := false
var red := false               ## held up by men in a dinghy, low over the water, and burning longer
var over := false
var _letter := "K"
var _t := 0.0
var _mat: ShaderMaterial


func setup(letter: String, since_s: float) -> void:
	_letter = letter
	_t = since_s
	_point(Color(1.0, 0.86, 0.62, 30.0))
	_mat.set_shader_parameter("halo", 1.6)


func fire(at: Vector2, ground: float, by_hand := false) -> void:
	flare = true
	red = by_hand
	x = at.x
	z = at.y
	up = ground
	_point(Color(1.0, 0.10, 0.045, 0.6) if red else Color(1.0, 0.93, 0.80, 0.35))
	_mat.set_shader_parameter("halo", 9.0 if red else 45.0)


func _point(tint: Color) -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = QuadMesh.new()
	m.instance_count = 1
	m.set_instance_transform(0, Transform3D.IDENTITY)
	m.set_instance_color(0, tint)
	var n := MultiMeshInstance3D.new()
	n.multimesh = m
	n.extra_cull_margin = 200.0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://assets/ships/lamp.gdshader")
	n.material_override = _mat
	add_child(n)


## Whether the torch shines so many seconds into its letter.
static func on_at(letter: String, t: float) -> bool:
	var beat := fposmod(t, EVERY_S) / DOT_S
	for mark in String(CODE.get(letter.to_upper(), "-")):
		var long := 3.0 if mark == "-" else 1.0
		if beat < long:
			return true
		beat -= long + 1.0
		if beat < 0.0:
			return false
	return false


func step(delta: float, ox: float, oz: float, eye: Vector3) -> void:
	_t += delta
	var h := up
	if red:
		h += 0.25 * sin(_t * 1.1)
		bright = smoothstep(0.0, 0.6, _t) * (0.8 + 0.2 * randf()) * (1.0 - smoothstep(38.0, 42.0, _t))
		over = _t > 42.0
	elif flare:
		# Up in two seconds, then it drifts down burning unevenly.
		h += 75.0 * (1.0 - pow(1.0 - minf(_t / 2.2, 1.0), 2.0)) - maxf(_t - 2.2, 0.0) * 3.0
		bright = (0.35 if _t < 2.2 else 1.0 - 0.25 * randf()) * (1.0 - smoothstep(FLARE_S - 1.5, FLARE_S, _t))
		over = _t > FLARE_S
	else:
		# The filament takes a moment to glow and to die.
		bright = lerpf(bright, 1.0 if on_at(_letter, _t) else 0.0, 1.0 - exp(-delta * 22.0))
	var rel := Vector2(x - ox, z - oz)
	position = Vector3(rel.x, h - (Vector2(eye.x, eye.z) - rel).length_squared() / (2.0 * 7400000.0), rel.y)
	_mat.set_shader_parameter("lit", bright)


## Its light on the water, in the form ocean.set_lamps wants.
func glint() -> Vector4:
	return Vector4(position.x, position.y, position.z, bright * (-12.0 if red else 60.0 if flare else 5.0))
