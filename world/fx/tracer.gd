class_name Tracer
extends Node3D
## The bullets of our light gun as the eye sees them: one in four burns as it flies, all of them fall, and the sea spits where
## they strike. They only look right; what they hit is for the sim to say.

const ONE_IN := 4
const LIFE_S := 6.0
const MOST := 160
const SHUTTER_S := 0.022        ## how long a bullet smears on the eye

var firing := false
var _fx: SeaFx
var _shots: Array[Dictionary] = []      # {at (true place), v, t, burns}
var _wait := 0.0
var _count := 0
var _splash_wait := 0.0
var _wink := 0.0
var _streaks := MultiMeshInstance3D.new()
var _lamp := OmniLight3D.new()
var _mat := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()


func setup(fx: SeaFx) -> void:
	_fx = fx
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mat.shader = load("res://world/fx/tracer.gdshader")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = MOST
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-4000, -100, -4000), Vector3(8000, 4000, 8000))
	_streaks.multimesh = mm
	_streaks.material_override = _mat
	_streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_streaks)
	_lamp.light_color = Color(1.0, 0.68, 0.36)
	_lamp.omni_range = 9.0
	_lamp.visible = false
	add_child(_lamp)


func resting() -> bool:
	return not firing and _shots.is_empty() and _wink <= 0.0


## muzzle: the end of the barrel, or null. kind: the weapon's own figures. origin: our boat's true place.
func step(delta: float, muzzle: Node3D, kind: Dictionary, origin: Vector2, ocean: Ocean, exposure: float) -> void:
	_mat.set_shader_parameter("bright", clampf(6.0 / maxf(exposure, 0.01), 0.05, 90.0))
	_wink = maxf(_wink - delta, 0.0)
	_splash_wait -= delta
	var home := Vector3(origin.x, 0, origin.y)
	if firing and muzzle != null:
		_wait += delta * float(kind.get("rate_per_min", 450)) / 60.0
		while _wait >= 1.0:
			_wait -= 1.0
			_count += 1
			_wink = 0.028
			var way := -muzzle.global_basis.z.normalized()
			var spread := deg_to_rad(0.25)
			way = (way + muzzle.global_basis.x * _rng.randfn(0.0, spread) + muzzle.global_basis.y * _rng.randfn(0.0, spread)).normalized()
			var speed := float(kind.get("muzzle_mps", 800))
			# Several leave between two frames, so each starts a little further on its way.
			_shots.append({"at": home + muzzle.global_position + way * speed * delta * _rng.randf(), "v": way * speed, "t": 0.0, "burns": _count % ONE_IN == 0})
	else:
		_wait = 0.9
	var mm := _streaks.multimesh
	var shown := 0
	for i in range(_shots.size() - 1, -1, -1):
		var s := _shots[i]
		var v: Vector3 = s.v
		v -= v * minf(v.length() * 0.00042, 6.0) * delta
		v.y -= 9.81 * delta
		s.v = v
		s.at += v * delta
		s.t += delta
		var at: Vector3 = s.at - home
		var level := ocean.height_at(Vector2(at.x, at.z)) if at.length_squared() < 90000.0 else 0.0
		if at.y < level:
			if (s.burns or _splash_wait <= 0.0) and at.length() < 2500.0:
				_splash_wait = 0.11
				_spit(Vector3(at.x, level, at.z), 20.0 if "20mm" in str(kind.get("id", "")) else 7.7)
			_shots.remove_at(i)
		elif s.t > LIFE_S:
			_shots.remove_at(i)
		elif s.burns and shown < MOST - 1:
			var wide := 0.05 * clampf((LIFE_S - s.t) * 0.8, 0.2, 1.0)
			_streak(mm, shown, at, v * SHUTTER_S, wide, Color.WHITE)
			shown += 1
	if _wink > 0.0 and muzzle != null:
		# A star of flame at the muzzle, there for a wink.
		var way := -muzzle.global_basis.z.normalized()
		var long := _rng.randf_range(0.30, 0.45)
		var glow := 0.25 if _fx.calm else 0.8
		_streak(mm, shown, muzzle.global_position + way * long, way * long, _rng.randf_range(0.12, 0.18), Color(glow, glow, glow, 0.0))
		shown += 1
		_lamp.position = muzzle.global_position + way * 0.3
		_lamp.light_energy = 0.9 / maxf(exposure, 0.05) * (0.15 if _fx.calm else _rng.randf_range(0.7, 1.0))
	_lamp.visible = _wink > 0.0 and muzzle != null
	mm.visible_instance_count = shown


func _streak(mm: MultiMesh, i: int, at: Vector3, along: Vector3, wide: float, colour: Color) -> void:
	var side := along.cross(Vector3.UP).normalized() * wide
	mm.set_instance_transform(i, Transform3D(Basis(side, Vector3.UP * wide, along), at - along * 0.5))
	mm.set_instance_color(i, colour)


func _spit(at: Vector3, calibre: float) -> void:
	var tall := 1.1 if calibre < 15.0 else 2.2
	_fx.burst("water_tall", at, {"count": 14, "life": 0.55 + tall * 0.16, "speed": [1.5 * tall, 3.2 * tall], "spread": 10.0, "gravity": Vector3(0, -9.81, 0), "size": [0.16 * tall, 0.5 * tall],
		"color": Color(0.94, 0.96, 0.98, 0.9), "radius": 0.08, "hold": 0.6, "spin": 0.0})
