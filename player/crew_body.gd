class_name CrewBody
extends Node3D
## A sailor's body: which figure, what he wears, and how he stands, walks, sits and reaches. Faces -Z, feet at the origin.
## Set the wishes below, then call move() each frame.

const FOLDER := "res://player/figures/"
const FIGURES := {
	"captain": {"skin": "middleage_caucasian_male", "suit": "jersey_white", "hair": "short04", "brows": "eyebrow004", "eyes": "blue", "tint": Color(0.17, 0.12, 0.085)},
	"signalman": {"skin": "young_caucasian_male", "suit": "working_dress", "hair": "short04", "brows": "eyebrow002", "eyes": "brown", "tint": Color(0.10, 0.07, 0.05)},
	"coxswain": {"skin": "old_caucasian_male", "suit": "jersey_navy", "hair": "short02", "brows": "eyebrow001", "eyes": "grey", "tint": Color(0.26, 0.23, 0.20)},
	"stoker": {"skin": "young_caucasian_male2", "suit": "working_dress", "hair": "short04", "brows": "eyebrow003", "eyes": "green", "tint": Color(0.24, 0.12, 0.05)},
	"seaman": {"skin": "young_caucasian_male", "suit": "jersey_white", "hair": "short02", "brows": "eyebrow003", "eyes": "blue", "tint": Color(0.36, 0.25, 0.13)},
	"lieutenant": {"skin": "young_caucasian_male2", "suit": "jersey_navy", "hair": "short04", "brows": "eyebrow002", "eyes": "grey", "tint": Color(0.13, 0.09, 0.06)},
	"telegraphist": {"skin": "young_caucasian_male2", "suit": "working_dress", "hair": "short04", "brows": "eyebrow001", "eyes": "blue", "tint": Color(0.30, 0.21, 0.12)},
	"torpedoman": {"skin": "middleage_caucasian_male", "suit": "working_dress", "hair": "short02", "brows": "eyebrow004", "eyes": "brown", "tint": Color(0.12, 0.085, 0.06)},
	"fireman": {"skin": "middleage_caucasian_male", "suit": "jersey_navy", "hair": "short04", "brows": "eyebrow001", "eyes": "green", "tint": Color(0.20, 0.13, 0.08)},
}
const PLAYERS: Array[String] = ["captain", "lieutenant", "signalman"]
const SAILORS: Array[String] = ["coxswain", "seaman", "stoker", "torpedoman", "telegraphist", "fireman"]
const FINGERS: Array[String] = ["index", "middle", "ring", "pinky"]

static var _materials := {}

# Wishes
var stance := "stand"          ## stand, sit or lean
var crouched := false
var speed := 0.0               ## metres a second, forwards
var sideways := 0.0            ## metres a second, to his right
var look_yaw := 0.0            ## head turn from the body, radians, left positive
var look_pitch := 0.0
var hands: Array = [null, null]  ## left and right: a point in the world to hold, or null
var upright := Basis.IDENTITY  ## leans with the boat
var flat: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  ## which way the thing held faces, if the hand lies flat on it
var arms: Array = ["loose", "loose"]  ## what each arm does when it holds nothing: loose, hip, belt, folded or behind
var weight := 0.0              ## which leg he stands on: -1 the left, 1 the right, 0 both
var stoop_more := 0.0          ## bends towards his work, radians
var breathing := 1.0           ## 1 is calm. Bad air and fright make it quicker and deeper

var _frame: Skeleton3D
var _bones := {}               # name -> index
var _rest: Array[Transform3D] = []
var _now: Array[Transform3D] = []
var _palm: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # eased `flat`, in the body's own directions
var _curl_axis: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _time := randf() * 100.0
var _step := 0.0
var _crouch := 0.0
var _speed := 0.0
var _sideways := 0.0
var _yaw := 0.0
var _pitch := 0.0
var _reach: Array[float] = [0.0, 0.0]
var _held: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _weight := 0.0
var _stoop_more := 0.0
var _breath := 0.0
var _depth_of_breath := 1.0
var _flinch := 0.0             # 1 at the shock, dying away
var _thrown := Vector2.ZERO    # how far a shock has thrown his weight, right and forward
var _thrown_speed := Vector2.ZERO
var _arm_was: Array = ["loose", "loose"]
var _arm_is: Array = ["loose", "loose"]
var _arm_mix: Array[float] = [1.0, 1.0]
var _size := 1.0               # this man's height against a 1.8 m one


func dress(who: String) -> void:
	for child in get_children():
		child.queue_free()
	var figure: Node3D = (load(FOLDER + who + ".glb") as PackedScene).instantiate()
	figure.rotation.y = PI
	add_child(figure)
	_frame = figure.find_children("*", "Skeleton3D", true, false)[0]
	_bones.clear()
	_rest.clear()
	_now.clear()
	for i in _frame.get_bone_count():
		_bones[_frame.get_bone_name(i)] = i
		_rest.append(_frame.get_bone_global_rest(i))
		_now.append(_rest[i])
	_size = _at("head").y / 1.649
	for side in 2:
		var s := "_l" if side == 0 else "_r"
		_curl_axis[side] = (_at("middle_01" + s) - _at("hand" + s)).cross(_at("middle_03" + s) - _at("middle_02" + s)).normalized()
	for mesh: MeshInstance3D in _frame.find_children("*", "MeshInstance3D", true, false):
		mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		for surface in mesh.mesh.get_surface_count():
			var given := mesh.mesh.surface_get_material(surface)
			mesh.set_surface_override_material(surface, _material(given.resource_name if given else "", who))
		if mesh.name in ["Lashes", "Brows", "Eyes"]:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		# A much coarser twin casts the shadow: every lamp near a man draws him again, on several sides, each frame.
		var twin := mesh.duplicate() as MeshInstance3D
		twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		twin.lod_bias = 0.02
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.get_parent().add_child(twin)


## A blow to the boat: he ducks, and his weight goes with the deck. `way` is where it throws him, right and forward.
func shake(shock: float, way: Vector2) -> void:
	_flinch = maxf(_flinch, clampf(shock * 1.3, 0.0, 1.0))
	_thrown_speed += way * shock * 1.6


func move(delta: float) -> void:
	if _frame == null:
		return
	_time += delta
	var quick := 1.0 - exp(-delta * 9.0)
	_crouch = lerpf(_crouch, 1.0 if crouched else 0.0, quick)
	_speed = lerpf(_speed, speed, quick)
	_sideways = lerpf(_sideways, sideways, quick)
	_yaw = lerpf(_yaw, clampf(look_yaw, -1.25, 1.25), quick)
	_pitch = lerpf(_pitch, clampf(look_pitch, -0.9, 0.9), quick)
	basis = basis.slerp(upright, 1.0 - exp(-delta * 3.0)).orthonormalized()

	var pace := Vector2(_sideways, _speed).length()
	var walking := smoothstep(0.08, 0.5, pace)
	var stride := clampf(0.30 + pace * 0.22, 0.28, 0.8) * _size
	_step = fposmod(_step + delta * pace / (2.0 * stride), 1.0)
	_weight = lerpf(_weight, clampf(weight, -1.0, 1.0) * (1.0 - walking), 1.0 - exp(-delta * 1.8))
	_stoop_more = lerpf(_stoop_more, stoop_more, 1.0 - exp(-delta * 2.5))
	_depth_of_breath = lerpf(_depth_of_breath, breathing, 1.0 - exp(-delta * 0.8))
	_breath = fposmod(_breath + delta * 1.55 * _depth_of_breath, TAU)
	_flinch = move_toward(_flinch, 0.0, delta * (0.35 + _flinch * 0.9))
	_thrown_speed += (-_thrown * 38.0 - _thrown_speed * 6.5) * minf(delta, 0.05)
	_thrown += _thrown_speed * minf(delta, 0.05)
	var duck := smoothstep(0.0, 0.8, _flinch)
	var breath := sin(_breath) * _depth_of_breath
	var sway := sin(_time * 0.37) * 0.6 + sin(_time * 0.23 + 1.7) * 0.4

	# The hips
	var sitting := stance == "sit"
	var leaning := stance == "lean"
	var hips := _at("pelvis")
	var stoop := 0.02 + 0.55 * _crouch + 0.05 * walking
	if sitting:
		hips = Vector3(0.0, 0.53, -0.02)
		stoop = 0.07
	else:
		hips.y -= (0.012 + 0.34 * _crouch + 0.012 * walking + absf(sin(_step * TAU)) * 0.025 * walking) * _size
		hips.z -= 0.16 * _crouch
		hips.x += (sway * 0.014 * (1.0 - walking)) + sin(_step * TAU) * 0.018 * walking - _weight * 0.052 - _thrown.x * 0.5
		hips.y -= (absf(_weight) * 0.010 + duck * 0.11) * _size
		hips.z += _thrown.y * 0.5 - duck * 0.05
		stoop += _stoop_more + duck * 0.42
	if leaning:
		hips.z -= 0.10
		stoop = -0.10
	# Lean towards something just out of reach.
	for side in 2:
		if _reach[side] > 0.01:
			var far := _held[side].distance_to(_at("upperarm" + ("_l" if side == 0 else "_r")) + hips - _at("pelvis"))
			stoop += _reach[side] * clampf((far - 0.50) * 0.7, 0.0, 0.35)
	var twist := sin(_step * TAU) * 0.10 * walking
	# With the weight on one leg the other hip drops, and the back curves to keep the head over the feet.
	var turn := Basis(Vector3.UP, twist + _weight * 0.07) * Basis(Vector3.BACK, -_weight * 0.075) * Basis(Vector3.RIGHT, stoop * 0.25)
	if sitting:
		turn = Basis(Vector3.RIGHT, -0.08)
	_place("pelvis", hips, turn)
	var spine := turn
	for bone: String in ["spine_01", "spine_02", "spine_03"]:
		spine = Basis(Vector3.UP, -twist * 0.6 + _yaw * 0.06) * spine * Basis(Vector3.RIGHT, stoop * 0.3 + breath * 0.005) * Basis(Vector3.BACK, -sway * 0.006 + _weight * 0.042 + _thrown.x * 0.25)
		_follow(bone, spine)
	var gaze := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -_pitch + duck * 0.35)
	_follow("neck_01", spine.slerp(gaze, 0.45).orthonormalized())
	_follow("head", spine.slerp(gaze, 0.94).orthonormalized())

	# Legs
	for side in 2:
		var s := "_l" if side == 0 else "_r"
		var out := 1.0 if side == 0 else -1.0
		var ankle := _at("foot" + s)
		var pitch_foot := 0.0
		var turn_out := out * 0.16
		if sitting:
			ankle = Vector3(out * 0.15, ankle.y, 0.44 + 0.05 * out)
		else:
			ankle.x = out * (0.115 + 0.03 * _crouch) * _size
			ankle.z += out * 0.03 * (1.0 - walking) + (0.12 * out * _crouch)
			# The leg that carries nothing stands a little out and forward, with its knee bent.
			var idle := maxf(0.0, out * _weight)
			ankle.x += out * 0.045 * idle
			ankle.z += 0.075 * idle
			turn_out += out * 0.16 * idle
			if leaning:
				ankle.z += 0.13
				ankle.x = out * 0.07
			var phase := fposmod(_step + (0.0 if side == 0 else 0.5), 1.0)
			# Down for the first part of the step, carried forward through the rest.
			var along := 0.0
			var lift := 0.0
			if phase < 0.58:
				along = lerpf(0.5, -0.5, phase / 0.58)
				pitch_foot = 0.55 * smoothstep(0.42, 0.58, phase) - 0.22 * (1.0 - smoothstep(0.0, 0.1, phase))
			else:
				var swing := (phase - 0.58) / 0.42
				along = lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, swing))
				lift = sin(swing * PI) * 0.10
				pitch_foot = lerpf(0.55, -0.22, smoothstep(0.0, 0.8, swing))
			var way := Vector2(-_sideways, _speed) / maxf(pace, 0.05)
			ankle.x += way.x * along * stride * walking
			ankle.z += way.y * along * stride * walking
			ankle.y += (lift + maxf(pitch_foot, 0.0) * 0.11) * walking
			pitch_foot *= walking * signf(way.y + 0.3)
		var knee := Vector3(out * (0.12 if not sitting else 0.10), 0.0, 1.0)
		_limb("thigh" + s, "calf" + s, "foot" + s, ankle, knee, Vector3.RIGHT)
		var foot := Basis(Vector3.UP, turn_out) * Basis(Vector3.RIGHT, pitch_foot)
		_follow("foot" + s, foot)
		_follow("ball" + s, Basis(Vector3.UP, turn_out) * Basis(Vector3.RIGHT, minf(pitch_foot, 0.0)))

	# Arms
	var into_frame := _frame.global_transform.affine_inverse()
	for side in 2:
		var s := "_l" if side == 0 else "_r"
		var out := 1.0 if side == 0 else -1.0
		var wanted: bool = hands[side] != null
		if wanted:
			var point: Vector3 = into_frame * (hands[side] as Vector3)
			_held[side] = point if _reach[side] < 0.02 else _held[side].lerp(point, quick)
			var facing: Vector3 = into_frame.basis.orthonormalized() * flat[side]
			_palm[side] = facing if _reach[side] < 0.02 else _palm[side].lerp(facing, quick)
		_reach[side] = move_toward(_reach[side], 1.0 if wanted else 0.0, delta * 2.6)
		var hold := smoothstep(0.0, 1.0, _reach[side])
		_follow("clavicle" + s, spine * Basis(Vector3.BACK, out * (0.012 * breath - 0.05 + 0.08 * hold + 0.16 * duck)))
		var shoulder := _joint("upperarm" + s)
		var length := _at("upperarm" + s).distance_to(_at("lowerarm" + s)) + _at("lowerarm" + s).distance_to(_at("hand" + s))
		var swing_arm := -sin(_step * TAU + (0.0 if side == 0 else PI)) * walking
		var kind: String = arms[side] if walking < 0.2 else "loose"
		if kind != _arm_is[side] and _arm_mix[side] >= 1.0:
			_arm_was[side] = _arm_is[side]
			_arm_is[side] = kind
			_arm_mix[side] = 0.0
		_arm_mix[side] = move_toward(_arm_mix[side], 1.0, delta * 1.15)
		var pose := _arm_at_rest(_arm_is[side], out, shoulder, spine, length)
		if _arm_mix[side] < 1.0:
			var before := _arm_at_rest(_arm_was[side], out, shoulder, spine, length)
			var mix := smoothstep(0.0, 1.0, _arm_mix[side])
			pose = [(before[0] as Vector3).lerp(pose[0], mix) + spine * Vector3(out * 0.05, 0.0, 0.05) * sin(mix * PI), (before[1] as Vector3).lerp(pose[1], mix), lerpf(before[2], pose[2], mix)]
		var wrist: Vector3 = pose[0] + Vector3(0.0, absf(swing_arm) * 0.03, 0.17 * swing_arm + 0.10 * _crouch)
		var elbow: Vector3 = pose[1]
		var curl: float = pose[2]
		if sitting:
			wrist = _joint("calf" + s) + Vector3(out * -0.005, 0.105, -0.13)
			elbow = Vector3(out * 1.0, -0.4, -0.5)
			curl = 0.18
		elif leaning:
			# Arms folded
			wrist = shoulder + spine * Vector3(-out * 0.235, -0.285 + 0.035 * out, 0.205 + 0.03 * out)
			elbow = Vector3(out * 0.8, -1.0, 0.15)
			curl = 0.35
		if hold > 0.0:
			# The wrist stops a hand's length short of what he holds.
			var way := (_held[side] - shoulder).normalized()
			var grip := _held[side] - way * 0.095 + Vector3(0.0, 0.015, 0.0)
			grip = grip.lerp(_held[side] - _along(side, way) * 0.075 + _palm[side] * 0.012, _palm[side].length())
			wrist = wrist.lerp(grip, hold) + Vector3(0.0, sin(hold * PI) * 0.05, sin(hold * PI) * 0.04)
			elbow = elbow.lerp(Vector3(out * 0.55, -1.0, -0.25), hold)
			curl = lerpf(curl, lerpf(0.62, 0.10, _palm[side].length()), hold)
		var rest_axis := (_at("lowerarm" + s) - _at("upperarm" + s)).cross(_at("hand" + s) - _at("lowerarm" + s)).normalized()
		_limb("upperarm" + s, "lowerarm" + s, "hand" + s, wrist, elbow, rest_axis)
		var arm := _turned("lowerarm" + s)
		if hold * _palm[side].length() > 0.01:
			# Palm down on it, as far as a wrist will bend.
			var fingers := (_at("middle_01" + s) - _at("hand" + s)).normalized()
			var rest_hand := Basis(_curl_axis[side], fingers, _curl_axis[side].cross(fingers))
			var along := _along(side, arm * fingers)
			var down := -_palm[side].normalized()
			var bent := arm.inverse() * Basis(along.cross(down), along, down) * rest_hand.inverse()
			var turn_by := bent.orthonormalized().get_rotation_quaternion()
			arm = arm * Basis(Quaternion.IDENTITY.slerp(turn_by, hold * _palm[side].length() * minf(1.0, 1.35 / maxf(turn_by.get_angle(), 0.01))))
		_follow("hand" + s, arm)
		for finger in FINGERS:
			var bend := arm
			for joint in 3:
				bend = bend * Basis(_curl_axis[side], curl * (0.75 if joint == 0 else 1.0))
				_follow("%s_0%d%s" % [finger, joint + 1, s], bend)
		# The thumb falls in beside the first finger.
		var from := (_at("thumb_03" + s) - _at("thumb_01" + s)).normalized()
		var towards := (_at("index_03" + s) - _at("thumb_01" + s)).normalized()
		var thumb := Basis.IDENTITY.slerp(Basis(Quaternion(from, towards)), 0.55)
		for joint in 3:
			_follow("thumb_0%d%s" % [joint + 1, s], arm * thumb * Basis(_curl_axis[side], curl * 0.5 * joint))
	_apply()


## The way the fingers lie on a flat thing: on from the arm, and upwards on a wall.
func _along(side: int, way: Vector3) -> Vector3:
	var normal := _palm[side].normalized()
	if normal == Vector3.ZERO:
		return way
	var up := Vector3.UP * (1.0 - absf(normal.y)) * 1.2
	return (way + up).slide(normal).normalized()


## An arm that holds nothing: [wrist, the way the elbow points, how far the fingers are bent].
func _arm_at_rest(kind: String, out: float, shoulder: Vector3, spine: Basis, length: float) -> Array:
	var hips := _joint("pelvis")
	match kind:
		"hip":
			return [hips + spine * Vector3(out * 0.205, 0.075, 0.015) * _size, Vector3(out * 1.0, 0.1, -0.45), 0.5]
		"belt":
			return [hips + spine * Vector3(out * 0.155, 0.03, 0.135) * _size, Vector3(out * 1.0, -0.2, -0.6), 0.75]
		"folded":
			return [shoulder + spine * Vector3(-out * 0.235, -0.285 + 0.035 * out, 0.205 + 0.03 * out), Vector3(out * 0.8, -1.0, 0.15), 0.35]
		"behind":
			return [hips + spine * Vector3(out * 0.045, 0.03 + 0.035 * out, -0.165) * _size, Vector3(out * 1.0, -0.1, -0.5), 0.55]
	# Hanging, but never quite straight
	return [shoulder + Vector3(out * 0.05, -0.945 * length, 0.075), Vector3(out * 0.55, -0.1, -1.0), 0.46]


## Where his eyes are, in the world.
func eyes() -> Vector3:
	return _frame.global_transform * (_joint("head") + Vector3(0.0, 0.08, 0.08)) if _frame else global_position + Vector3.UP * 1.65


func _at(bone: String) -> Vector3:
	return _rest[_bones[bone]].origin


func _joint(bone: String) -> Vector3:
	return _now[_bones[bone]].origin


func _turned(bone: String) -> Basis:
	return _now[_bones[bone]].basis * _rest[_bones[bone]].basis.inverse()


func _place(bone: String, at: Vector3, turn: Basis) -> void:
	var i: int = _bones[bone]
	_now[i] = Transform3D(turn * _rest[i].basis, at)
	_carry_children(i)


## Turns a bone from its rest by `turn`, in the body's own directions, where its parent now holds it.
func _follow(bone: String, turn: Basis) -> void:
	var i: int = _bones[bone]
	_now[i].basis = turn * _rest[i].basis
	_carry_children(i)


func _carry_children(i: int) -> void:
	for child in _frame.get_bone_children(i):
		_now[child].origin = _now[i] * (_rest[i].affine_inverse() * _rest[child].origin)


## Two bones reaching a point, the joint between them bending towards `pole`.
func _limb(upper: String, lower: String, end: String, target: Vector3, pole: Vector3, rest_axis: Vector3) -> void:
	var root := _joint(upper)
	var a := _at(upper).distance_to(_at(lower))
	var b := _at(lower).distance_to(_at(end))
	var away := target - root
	var reach := clampf(away.length(), absf(a - b) + 0.02, (a + b) * 0.998)
	var way := away.normalized()
	var side := (pole - way * pole.dot(way)).normalized()
	var along := (a * a - b * b + reach * reach) / (2.0 * reach)
	var middle := root + way * along + side * sqrt(maxf(a * a - along * along, 0.0))
	var goal := root + way * reach
	var axis := (middle - root).cross(goal - middle).normalized()
	_follow(upper, _aim(_at(lower) - _at(upper), rest_axis, middle - root, axis))
	_follow(lower, _aim(_at(end) - _at(lower), rest_axis, goal - middle, axis))


static func _aim(from: Vector3, from_axis: Vector3, to: Vector3, to_axis: Vector3) -> Basis:
	var a := Basis(from.normalized(), (from_axis - from.normalized() * from_axis.dot(from.normalized())).normalized(), Vector3.ZERO)
	var b := Basis(to.normalized(), (to_axis - to.normalized() * to_axis.dot(to.normalized())).normalized(), Vector3.ZERO)
	a.z = a.x.cross(a.y)
	b.z = b.x.cross(b.y)
	return b * a.transposed()


func _apply() -> void:
	for i in _now.size():
		var parent := _frame.get_bone_parent(i)
		var held := _now[i] if parent < 0 else _now[parent].affine_inverse() * _now[i]
		_frame.set_bone_pose_rotation(i, held.basis.get_rotation_quaternion())
		if _frame.get_bone_name(i) == "pelvis":
			_frame.set_bone_pose_position(i, held.origin)


static func _texture(file: String) -> Texture2D:
	return load(FOLDER + "textures/" + file)


static func _material(part: String, who: String) -> Material:
	var key := part + who
	if _materials.has(key):
		return _materials[key]
	var look: Dictionary = FIGURES[who]
	var m := StandardMaterial3D.new()
	_materials[key] = m
	m.metallic_specular = 0.35
	match part:
		"skin":
			m.albedo_texture = _texture("skin_%s.jpg" % look.skin)
			m.albedo_color = Color(0.90, 0.86, 0.84)   # months without much sun
			m.roughness = 0.52
			m.metallic_specular = 0.42
			m.subsurf_scatter_enabled = true
			m.subsurf_scatter_strength = 0.22
			m.subsurf_scatter_skin_mode = true
		"suit":
			m.albedo_texture = _texture(look.suit + ".jpg")
			m.normal_enabled = true
			m.normal_texture = _texture("jersey_normal.png" if look.suit.begins_with("jersey") else "working_dress_normal.png")
			m.roughness = 0.93
			m.metallic_specular = 0.2
			m.rim_enabled = true
			m.rim = 0.18
			m.rim_tint = 0.8
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"shoes":
			m.albedo_texture = _texture("shoes.jpg")
			m.albedo_color = Color(0.16, 0.14, 0.13)
			m.roughness = 0.5
		"hair", "brows", "lashes":
			var file: String = "eyelashes.png" if part == "lashes" else (look.brows + ".png" if part == "brows" else "hair_%s.png" % look.hair)
			m.albedo_texture = _texture(file)
			m.albedo_color = Color(0.05, 0.04, 0.035) if part == "lashes" else (look.tint * 1.5 if part == "hair" else look.tint)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS if part == "hair" else BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.75
			m.metallic_specular = 0.12
		"eyes":
			m.albedo_texture = _texture("eye_%s.jpg" % look.eyes)
			m.roughness = 0.08
			m.metallic_specular = 0.6
		"cap_top":
			m.albedo_color = Color(0.70, 0.68, 0.62)
			m.roughness = 0.95
		"cap_band":
			m.albedo_color = Color(0.018, 0.02, 0.028)
			m.roughness = 0.95
		"cap_peak":
			m.albedo_color = Color(0.012, 0.012, 0.014)
			m.roughness = 0.22
		"cap_badge":
			m.albedo_color = Color(0.72, 0.53, 0.22)
			m.metallic = 1.0
			m.roughness = 0.38
	return m
