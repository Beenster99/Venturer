class_name SeaFx
extends Node3D
## Water, smoke and fire. Every effect here is started by SeaWorld when the sim says something happened.

const PUFF := preload("res://world/fx/puff.gdshader")
var amount := 1.0          ## Share of the particles drawn, from the graphics settings.
var wind := Vector3.ZERO   ## Metres a second, for smoke.
var _mats: Dictionary = {}
var _quad := QuadMesh.new()


var calm := false      ## softer flashes, for eyes that cannot bear them


func _init() -> void:
	_quad.size = Vector2(1, 1)


func _material(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = PUFF
		m.set_shader_parameter("puff_a", load("res://world/fx/puff_a.png"))
		m.set_shader_parameter("puff_b", load("res://world/fx/puff_b.png"))
		m.set_shader_parameter("spray", load("res://world/fx/spray.png"))
		m.set_shader_parameter("use_spray", 1.0 if kind.begins_with("water") or kind == "deep_spray" else 0.0)
		m.set_shader_parameter("stretch", 1.8 if kind == "water_tall" else 1.0)
		m.set_shader_parameter("fire", {"fire": 9.0, "blast": 9.0, "deep_blast": 5.0}.get(kind, 0.0))
		m.set_shader_parameter("under_water", kind.begins_with("deep"))
		m.set_shader_parameter("soft", 6.0 if kind in ["mist", "smoke", "blast", "steam"] else 1.2)
		_mats[kind] = m
	return _mats[kind]


## Options: count, life, once, speed [min, max], spread, dir, gravity, drag [min, max], size [start, end] metres, color,
## radius, fade_in, spin, lifetime_random, burst (0 steady .. 1 all at once), box
func emitter(kind: String, o: Dictionary) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	p.amount = maxi(int(o.get("count", 40) * amount), 4)
	p.lifetime = o.get("life", 4.0)
	p.one_shot = o.get("once", false)
	p.explosiveness = o.get("burst", 0.0)
	p.randomness = 0.4
	p.fixed_fps = 0
	p.interpolate = true
	p.local_coords = o.get("local", false)
	p.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	m.direction = o.get("dir", Vector3.UP)
	m.spread = o.get("spread", 15.0)
	var speed: Array = o.get("speed", [2.0, 4.0])
	m.initial_velocity_min = speed[0]
	m.initial_velocity_max = speed[1]
	m.gravity = o.get("gravity", Vector3.ZERO)
	var drag: Array = o.get("drag", [0.0, 0.0])
	m.damping_min = drag[0]
	m.damping_max = drag[1]
	var size: Array = o.get("size", [2.0, 8.0])
	var big: float = maxf(size[0], size[1])
	m.scale_min = big * 0.7
	m.scale_max = big * 1.25
	var sc := Curve.new()
	sc.add_point(Vector2(0, size[0] / big), 0, 2.0 * (size[1] - size[0]) / big)
	sc.add_point(Vector2(1, size[1] / big), 0.3 * (size[1] - size[0]) / big, 0)
	var sct := CurveTexture.new()
	sct.curve = sc
	m.scale_curve = sct
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.angular_velocity_min = -float(o.get("spin", 6.0))
	m.angular_velocity_max = o.get("spin", 6.0)
	m.anim_offset_min = 0.0
	m.anim_offset_max = 0.999
	m.lifetime_randomness = o.get("lifetime_random", 0.35)
	if o.has("radius"):
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = o.radius
	if o.has("box"):
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = o.box
	var c: Color = o.get("color", Color(1, 1, 1, 1))
	var g := Gradient.new()
	var fin: float = o.get("fade_in", 0.06)
	g.offsets = PackedFloat32Array([0.0, fin, o.get("hold", 0.35), 1.0])
	var c2: Color = o.get("color_end", c)
	g.colors = PackedColorArray([Color(c, 0.0), c, c.lerp(c2, 0.5), Color(c2, 0.0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	gt.use_hdr = true
	m.color_ramp = gt
	if o.get("rough", 0.0) > 0.0:
		m.turbulence_enabled = true
		m.turbulence_noise_strength = o.rough
		m.turbulence_noise_scale = 3.0
		m.turbulence_influence_min = 0.02
		m.turbulence_influence_max = 0.08
	p.process_material = m
	p.draw_pass_1 = _quad
	p.material_override = _material(kind)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A close box round where it can drift lets the engine rest it while it is out of sight.
	var life := p.lifetime
	var reach := minf(400.0, 6.0 + big * 1.3 + (float(speed[1]) + 12.0) * life + 0.5 * m.gravity.length() * life * life)
	p.visibility_aabb = AABB(Vector3(-reach, -minf(reach, 60.0), -reach), Vector3(reach * 2.0, minf(reach, 60.0) + reach, reach * 2.0))
	p.emitting = not p.one_shot
	return p


func burst(kind: String, at: Vector3, o: Dictionary, delay := 0.0) -> void:
	o["once"] = true
	o.get_or_add("burst", 0.92)
	var p := emitter(kind, o)
	p.position = at
	add_child(p)
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	p.restart()
	p.emitting = true
	get_tree().create_timer(p.lifetime * 1.6 + 1.0).timeout.connect(p.queue_free)


func flash(at: Vector3, color: Color, energy: float, reach: float, seconds: float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = energy * (0.25 if calm else 1.0)
	l.omni_range = reach
	add_child(l)
	var t := create_tween()
	t.tween_property(l, "light_energy", 0.0, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	t.tween_callback(l.queue_free)


## Height in metres that the water is thrown.
func water_column(at: Vector3, height: float, width: float, tint := Color(0.94, 0.96, 0.98), punch := 0.0) -> void:
	# Punch throws it up faster and lets the air stop it, so a great column stands before it falls.
	var v := sqrt(2.0 * (9.81 + punch) * height)
	var fall := Vector3(0, -9.81, 0)
	var t := sqrt(2.0 * height / 9.81)
	var drag := [punch * 0.8, punch * 1.1]
	# A solid white heart, ragged jets breaking out of it, then mist that hangs and drifts.
	burst("steam", at, {"count": 110, "life": 1.9 * t, "speed": [v * lerpf(0.25, 0.5, minf(punch, 1.0)), v * 0.95], "spread": 4.0, "gravity": fall, "drag": drag, "size": [width * 0.45, width * 1.0],
		"color": Color(tint, 0.95), "radius": width * 0.2, "hold": 0.6, "spin": 25.0, "lifetime_random": 0.1})
	burst("water_tall", at, {"count": 130, "life": 2.1 * t, "speed": [v * 0.55, v * 1.12], "spread": 9.0, "gravity": fall, "drag": drag, "size": [width * 0.35, width * 0.8],
		"color": Color(tint, 0.95), "radius": width * 0.35, "burst": 0.86, "hold": 0.6, "spin": 0.0, "lifetime_random": 0.1})
	burst("water_tall", at, {"count": 90, "life": 1.5 * t, "speed": [v * 0.25, v * 0.8], "spread": 30.0, "gravity": fall, "drag": drag, "size": [width * 0.2, width * 0.55],
		"color": Color(tint, 0.85), "radius": width * 0.45, "hold": 0.5, "spin": 0.0})
	burst("steam", at + Vector3(0, height * 0.08, 0), {"count": 30, "life": 3.4 * t, "speed": [v * 0.03, v * 0.28], "spread": 55.0, "gravity": Vector3(wind.x * 0.4, -1.0, wind.z * 0.4),
		"size": [width * 0.5, width * 1.9], "color": Color(tint, 0.22), "radius": width * 0.6, "drag": [1.0, 3.0], "burst": 0.7}, 0.3)


func torpedo_hit(at: Vector3) -> void:
	flash(at + Vector3(0, 6, 0), Color(1.0, 0.62, 0.3), 60.0, 160.0, 0.6)
	water_column(at, 78.0, 15.0, Color(0.95, 0.97, 0.98), 9.0)
	# A broad skirt of thrown water round its foot.
	water_column(at, 34.0, 20.0, Color(0.86, 0.88, 0.89), 2.0)
	burst("blast", at + Vector3(0, 5, 0), {"count": 26, "life": 2.6, "speed": [8.0, 26.0], "spread": 60.0, "drag": [7.0, 12.0], "gravity": wind * 0.2 + Vector3(0, 1.5, 0),
		"size": [4.0, 17.0], "color": Color(0.07, 0.066, 0.062, 0.95), "radius": 4.0})
	burst("smoke", at + Vector3(0, 10, 0), {"count": 70, "life": 22.0, "speed": [5.0, 26.0], "spread": 30.0, "drag": [1.2, 2.4], "gravity": wind * 0.10 + Vector3(0, 0.6, 0),
		"size": [10.0, 52.0], "color": Color(0.055, 0.05, 0.048, 0.9), "color_end": Color(0.2, 0.2, 0.2, 0.3), "radius": 7.0, "burst": 0.7}, 0.2)
	# Plates and fittings thrown clear.
	burst("smoke", at + Vector3(0, 6, 0), {"count": 26, "life": 6.0, "speed": [16.0, 40.0], "spread": 42.0, "gravity": Vector3(0, -9.81, 0), "size": [1.0, 1.4], "color": Color(0.02, 0.02, 0.02, 1.0), "hold": 0.9, "spin": 200.0})


## A charge or a heavy shell going off ashore: a flash, thrown earth and stones, then dust and black smoke. size 1 is a demolition charge.
func shore_blast(at: Vector3, size: float) -> void:
	flash(at + Vector3(0, 5, 0), Color(1.0, 0.62, 0.3), 70.0 * size, 220.0 * size, 0.7)
	burst("fire", at, {"count": 30, "life": 1.3, "speed": [6.0 * size, 24.0 * size], "spread": 70.0, "drag": [6.0, 10.0], "gravity": Vector3(0, 3, 0), "size": [4.0 * size, 13.0 * size], "color": Color(0.05, 0.04, 0.035, 0.9), "radius": 3.0 * size})
	burst("smoke", at, {"count": 60, "life": 3.6, "speed": [14.0 * sqrt(size), 34.0 * sqrt(size)], "spread": 24.0, "gravity": Vector3(0, -9.81, 0), "drag": [0.4, 1.2], "size": [2.0 * size, 7.0 * size], "color": Color(0.085, 0.066, 0.045, 0.95), "radius": 2.5 * size, "hold": 0.6})
	burst("smoke", at + Vector3(0, 4, 0), {"count": 60, "life": 20.0, "speed": [4.0, 18.0 * sqrt(size)], "spread": 46.0, "drag": [1.2, 2.4], "gravity": wind * 0.10 + Vector3(0, 0.4, 0),
		"size": [7.0 * size, 38.0 * size], "color": Color(0.10, 0.088, 0.072, 0.85), "color_end": Color(0.26, 0.24, 0.21, 0.2), "radius": 5.0 * size, "burst": 0.75}, 0.1)
	burst("smoke", at, {"count": 26, "life": 5.0, "speed": [12.0, 34.0], "spread": 50.0, "gravity": Vector3(0, -9.81, 0), "size": [0.7, 1.3], "color": Color(0.04, 0.035, 0.03, 1.0), "hold": 0.9, "spin": 200.0})


func depth_charge(at: Vector3, depth: float) -> void:
	var strength := clampf(1.0 - depth / 140.0, 0.12, 1.0)
	burst("water", at, {"count": 60, "life": 1.6, "speed": [2.0, 9.0 * strength + 2.0], "spread": 80.0, "gravity": Vector3(0, -9.8, 0), "size": [3.0, 9.0], "color": Color(0.95, 0.97, 1.0, 0.7), "box": Vector3(13, 0.5, 13), "spin": 0.0})
	await get_tree().create_timer(0.35 + depth * 0.012).timeout
	water_column(at, 9.0 + 30.0 * strength, 7.0 + 8.0 * strength)


func deep_blast(at: Vector3) -> void:
	flash(at, Color(1.0, 0.85, 0.6), 30.0, 90.0, 0.35)
	burst("deep_blast", at, {"count": 30, "life": 1.1, "speed": [10.0, 34.0], "spread": 180.0, "drag": [22.0, 36.0], "size": [2.0, 9.0], "color": Color(0.9, 0.95, 1.0, 0.85), "radius": 1.5})
	# The gas bubble: a boiling ball that swells, folds in on itself and climbs, trailing smaller clouds.
	burst("deep", at, {"count": 90, "life": 6.0, "speed": [3.0, 17.0], "spread": 180.0, "drag": [6.0, 11.0], "gravity": Vector3(0, 2.2, 0), "size": [3.0, 11.0], "color": Color(0.80, 0.90, 0.95, 0.8), "color_end": Color(0.45, 0.52, 0.55, 0.15), "radius": 3.0, "burst": 0.88, "rough": 3.0, "spin": 30.0}, 0.08)
	burst("deep", at + Vector3(0, 3, 0), {"count": 46, "life": 13.0, "speed": [1.0, 7.0], "spread": 70.0, "drag": [0.6, 1.4], "gravity": Vector3(0, 0.55, 0), "size": [3.0, 15.0], "color": Color(0.36, 0.42, 0.44, 0.30), "color_end": Color(0.20, 0.24, 0.25, 0.08), "radius": 6.0, "burst": 0.55, "rough": 2.0, "spin": 14.0}, 0.5)
	# Streams of bubbles thrown out and then climbing.
	burst("deep_spray", at, {"count": 220, "life": 11.0, "speed": [6.0, 42.0], "spread": 180.0, "drag": [11.0, 20.0], "gravity": Vector3(0, 2.6, 0), "size": [0.35, 2.4], "color": Color(0.85, 0.95, 1.0, 0.75), "radius": 3.0, "burst": 0.75, "rough": 2.0, "spin": 0.0}, 0.05)


func shell_splash(at: Vector3, calibre_mm: float) -> void:
	water_column(at, calibre_mm * 0.17, calibre_mm * 0.024 + 0.6)


## The splash of our own four-inch, thrown up fast and hanging a moment, so that it can be found through a sight miles off.
func shell_fall(at: Vector3) -> void:
	water_column(at, 28.0, 6.0, Color(0.97, 0.98, 1.0), 2.2)
	burst("steam", at + Vector3(0, 9, 0), {"count": 24, "life": 5.0, "speed": [1.0, 7.0], "spread": 24.0, "drag": [2.0, 4.0], "gravity": Vector3(wind.x * 0.3, -1.6, wind.z * 0.3), "size": [3.0, 9.0],
		"color": Color(0.97, 0.98, 1.0, 0.45), "radius": 3.0, "burst": 0.8}, 0.5)


## An aircraft going into the sea: water flung forward, a bloom of burning petrol, and black smoke that marks the place.
func plane_strikes(at: Vector3) -> void:
	water_column(at, 24.0, 9.0)
	flash(at + Vector3(0, 6, 0), Color(1.0, 0.6, 0.3), 40.0, 140.0, 0.7)
	burst("blast", at + Vector3(0, 3, 0), {"count": 26, "life": 2.4, "speed": [5.0, 17.0], "spread": 55.0, "drag": [5.0, 9.0], "gravity": wind * 0.2 + Vector3(0, 2.5, 0), "size": [4.0, 14.0], "color": Color(0.06, 0.05, 0.045, 0.95), "radius": 3.0})
	burst("smoke", at + Vector3(0, 3, 0), {"count": 90, "life": 24.0, "speed": [4.0, 11.0], "spread": 14.0, "drag": [0.2, 0.7], "gravity": wind * 0.12 + Vector3(0, 0.3, 0), "size": [5.0, 34.0],
		"color": Color(0.03, 0.028, 0.027, 0.85), "color_end": Color(0.17, 0.17, 0.17, 0.15), "radius": 4.0, "burst": 0.25})


func small_splash(at: Vector3) -> void:
	water_column(at, 5.0, 1.6)


## The gun's own fire: gone in a tenth of a second. What one really sees is the brown smoke it leaves.
func gun_flash(at: Vector3, dir: Vector3, calibre_mm: float) -> void:
	var s := calibre_mm / 100.0
	flash(at, Color(1.0, 0.7, 0.4), 25.0 * s, 45.0, 0.12)
	burst("fire", at, {"count": 16, "life": 0.13, "dir": dir, "speed": [14.0 * s, 52.0 * s], "spread": 9.0, "size": [0.5 * s, 1.7 * s], "color": Color(0.5, 0.40, 0.30, 0.9), "hold": 0.6, "burst": 1.0})
	burst("smoke", at, {"count": 34, "life": 5.0, "dir": dir, "speed": [3.0, 30.0], "spread": 13.0, "drag": [9.0, 15.0], "gravity": wind * 0.3, "size": [0.8 * s, 7.5 * s], "color": Color(0.30, 0.265, 0.22, 0.55), "color_end": Color(0.42, 0.40, 0.37, 0.12), "hold": 0.25})


## A shell bursting on a ship: a wink of fire, black smoke punched out, and splinters that pock the water.
func shell_hit(at: Vector3, away: Vector3) -> void:
	flash(at, Color(1.0, 0.66, 0.35), 30.0, 60.0, 0.16)
	burst("fire", at, {"count": 18, "life": 0.32, "dir": away, "speed": [4.0, 26.0], "spread": 60.0, "drag": [20.0, 40.0], "size": [1.2, 4.4], "color": Color(0.12, 0.09, 0.07, 0.9), "burst": 1.0})
	burst("smoke", at, {"count": 40, "life": 7.0, "dir": away + Vector3(0, 0.8, 0), "speed": [2.0, 17.0], "spread": 50.0, "drag": [3.0, 7.0], "gravity": wind * 0.2 + Vector3(0, 0.5, 0), "size": [2.0, 13.0], "color": Color(0.045, 0.042, 0.040, 0.9), "color_end": Color(0.20, 0.20, 0.20, 0.15), "radius": 1.0})
	burst("smoke", at, {"count": 26, "life": 2.6, "dir": away, "speed": [14.0, 42.0], "spread": 55.0, "gravity": Vector3(0, -9.81, 0), "size": [0.35, 0.6], "color": Color(0.02, 0.02, 0.02, 1.0), "hold": 0.9, "spin": 200.0})


## Smoke that goes on rising from where she was hit.
func smoulder() -> GPUParticles3D:
	return emitter("smoke", {"count": 36, "life": 13.0, "speed": [1.5, 3.5], "spread": 14.0, "gravity": wind * 0.10 + Vector3(0, 0.05, 0), "drag": [0.05, 0.2], "size": [1.6, 17.0], "color": Color(0.03, 0.029, 0.028, 0.65), "color_end": Color(0.2, 0.2, 0.2, 0.08), "radius": 0.8, "rough": 1.0})


## Black oil smoke with flames at its foot.
func burning(size: float) -> Node3D:
	var n := Node3D.new()
	n.add_child(emitter("fire", {"count": 40, "life": 1.7, "speed": [3.0, 7.0], "spread": 16.0, "gravity": wind * 0.25 + Vector3(0, 2, 0), "size": [4.5 * size, 9.0 * size], "color": Color(0.05, 0.04, 0.035, 0.85), "radius": 4.5 * size, "rough": 2.0}))
	n.add_child(emitter("smoke", {"count": 90, "life": 26.0, "speed": [4.0, 8.0], "spread": 10.0, "gravity": wind * 0.12 + Vector3(0, 0.05, 0), "drag": [0.05, 0.2], "size": [5.0 * size, 48.0 * size], "color": Color(0.016, 0.0155, 0.016, 0.86), "color_end": Color(0.16, 0.16, 0.16, 0.25), "radius": 2.0 * size, "rough": 1.5}))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.18)
	l.light_energy = 2.5 * size
	l.omni_range = 60.0 * size
	l.position.y = 5.0
	n.add_child(l)
	return n


func funnel_smoke(diesel: bool, size := 1.0) -> GPUParticles3D:
	return emitter("smoke", {"count": 70, "life": 20.0, "speed": [2.0 * size, 4.0 * size], "spread": 9.0, "gravity": wind * 0.05 + Vector3(0, 0.03, 0), "drag": [0.05, 0.2],
		"size": [1.6 * size, 24.0 * size], "color": Color(0.16, 0.16, 0.17, 0.20) if diesel else Color(0.09, 0.085, 0.08, 0.36), "color_end": Color(0.35, 0.35, 0.36, 0.06), "radius": 0.7 * size, "rough": 1.0})


func bow_spray(beam: float, side := 0.0) -> GPUParticles3D:
	if side != 0.0:      # a ship's: a ragged sheet thrown up and out, too fine to show as single puffs
		return emitter("water", {"count": 170, "life": 1.5, "dir": Vector3(side * 0.8, 1.0, 0.0), "speed": [1.5, 6.0], "spread": 26.0, "gravity": Vector3(0, -9.8, 0), "size": [0.5, 2.0], "color": Color(0.95, 0.97, 1.0, 0.42), "box": Vector3(beam * 0.10, 0.2, beam * 0.55), "spin": 0.0})
	return emitter("water", {"count": 60, "life": 1.3, "speed": [2.5, 6.5], "spread": 38.0, "gravity": Vector3(0, -9.8, 0), "size": [0.7, 3.2], "color": Color(0.95, 0.97, 1.0, 0.55), "box": Vector3(beam * 0.16, 0.2, 3.0), "spin": 0.0})


## Air and water driven out of the tank vents as she dives.
func vent_spray() -> GPUParticles3D:
	var e := emitter("water", {"count": 70, "life": 1.6, "speed": [7.0, 12.0], "spread": 9.0, "gravity": Vector3(0, -9.8, 0) + wind * 0.2, "drag": [0.2, 0.6], "size": [0.7, 5.0],
		"color": Color(0.93, 0.96, 0.98, 0.5), "color_end": Color(0.93, 0.96, 0.98, 0.0), "radius": 0.25})
	e.emitting = false
	return e
