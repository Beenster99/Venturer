class_name DamageRoom
extends Node3D
## What can be seen of the damage in one compartment. DamageView makes one when trouble starts and drops it when all is dry again.
## Everything here only draws: water, leaks, fire and smoke are worked out by the rules.

const NOISE := preload("res://assets/parts/textures/noise.png")
const SILL := 0.10              ## share of the room that fills before water comes over a door sill, as in SimRooms
const SILL_M := 0.05
const HIDDEN_M := -0.34          ## an empty bilge, under the plates
const MOST_JETS := 5
const G := 9.81

var spot: Dictionary              ## from DamageSpots
var share := 0.0                  ## how full, as the rules have it
var level := HIDDEN_M             ## height of the water as shown
var fire := 0.0
var smoke := 0.0
var leak := 0.0
var powered := true
var pour := 0.0                   ## water coming down the hatch above
var joins := Vector4(0, 0, 1, 1)  ## see level.gdshaderinc
var next_smoke := Vector3(0, 0, 1)
var tilt := Vector2.ZERO
var stir := 0.0
var waders: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]   ## x, z and how hard legs push the water there

var _rng := RandomNumberGenerator.new()
var _water: MeshInstance3D
var _pool: ShaderMaterial
var _bits: MultiMeshInstance3D
var _bits_mat: ShaderMaterial
var _afloat: Array[Dictionary] = []
var _jets: Array[Dictionary] = []
var _drips: MeshInstance3D
var _pour: Dictionary = {}
var _fires: Array[Dictionary] = []
var _fog: FogVolume
var _fog_mat: ShaderMaterial
var _time := 0.0
var _next_arc := 3.0

static var _drop_mat: StandardMaterial3D
static var _mist_mat: StandardMaterial3D
static var _spark_mat: StandardMaterial3D
static var _tube: ArrayMesh
static var _simple := false       ## Low and Medium: water in the air is lit at its corners only


func setup(id: String, where: Dictionary) -> void:
	name = id
	spot = where
	_rng.seed = hash(id)
	_time = _rng.randf() * 50.0


## Takes the rules' figures for this room.
func take(c: Dictionary, at_once: bool) -> void:
	share = float(c.get("water", 0.0))
	leak = float(c.get("leak_tps", 0.0))
	fire = float(c.get("fire", 0.0))
	smoke = move_toward(smoke, float(c.get("smoke", 0.0)), 1.0 if at_once else 0.02)
	powered = bool(c.get("power", true))
	if at_once:
		level = height_for(share)


func is_quiet() -> bool:
	return share <= 0.001 and leak <= 0.0 and fire <= 0.0 and smoke <= 0.004 and pour <= 0.0 and level < HIDDEN_M + 0.02


## How high the water stands in the middle of the room when it is this full. The bilge takes the first of it.
func height_for(full: float) -> float:
	if full < SILL:
		return spot.floor + lerpf(HIDDEN_M, SILL_M, full / SILL)
	return spot.floor + lerpf(SILL_M, spot.ceiling - spot.floor + 0.05, (full - SILL) / (1.0 - SILL))


## The surface at a place, as the shader draws it but for the ripples.
func height_at(x: float, z: float) -> float:
	var mid: float = (spot.z0 + spot.z1) * 0.5
	return level + tilt.x * x + tilt.y * (z - mid) \
		+ joins.x * (1.0 - smoothstep(0.0, joins.z, z - spot.z0)) + joins.y * (1.0 - smoothstep(0.0, joins.w, spot.z1 - z))


## Someone moves through the water here, hard 0..1.
func wade(x: float, z: float, hard: float) -> void:
	var pick := 0
	for i in waders.size():
		if Vector2(waders[i].x - x, waders[i].y - z).length() < 0.6 and waders[i].z > 0.0:
			pick = i
			break
		if waders[i].z < waders[pick].z:
			pick = i
	waders[pick] = Vector3(x, z, maxf(waders[pick].z, clampf(hard, 0.0, 1.0)))


func fire_place() -> Vector3:
	if fire <= 0.0 or (spot.fires as Array).is_empty():
		return Vector3.INF
	for f: Dictionary in spot.fires:
		if f.at.y > height_at(f.at.x, f.at.z):
			return f.at
	return spot.fires[0].at


func leaks_shown() -> int:
	return 0 if leak < 0.002 else mini(1 + int(leak / 0.03), mini(MOST_JETS, (spot.jets as Array).size()))


func leak_places() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in leaks_shown():
		out.append(spot.jets[i].at)
	return out


func length_m() -> float:
	return spot.z1 - spot.z0


## Called every frame; eye_here is false while the room is out of sight, and then only the levels move.
func step(delta: float, seen: bool) -> void:
	level = lerpf(level, height_for(share), 1.0 - exp(-delta * 1.2))
	visible = seen
	if not seen:
		return
	_time += delta
	_step_water()
	_step_leaks()
	_step_fire(delta)
	_step_smoke()
	if not powered and (share > SILL or fire > 0.1):
		_next_arc -= delta
		if _next_arc < 0.0:
			_next_arc = _rng.randf_range(4.0, 13.0)
			arc(0.5)


# --- Water ---------------------------------------------------------------------

func _step_water() -> void:
	var lean := absf(tilt.y) * length_m() * 0.5 + absf(tilt.x) * 1.5 + maxf(joins.x, joins.y)
	var wet: bool = level + lean > spot.floor + 0.004
	if not wet:
		if _water:
			_water.visible = false
			_bits.visible = false
			for f in _afloat:
				f.node.visible = false
		return
	if _water == null:
		_make_water()
	_water.visible = true
	_bits.visible = share > 0.12
	var falls: Array[Vector4] = []
	for j in _jets:
		if j.on > 0.0:
			falls.append(Vector4(j.lands.x, j.lands.z, j.on, 0) if j.above else Vector4(j.spot.at.x, j.spot.at.z, j.on * 0.7, 0))
	if not _pour.is_empty() and pour > 0.0:
		falls.append(Vector4(_pour.lands.x, _pour.lands.z, 2.0, 0))
	while falls.size() < 6:
		falls.append(Vector4.ZERO)
	for w in waders:
		w.z = maxf(w.z - 0.02, 0.0)
	_pool.set_shader_parameter("waders", waders)
	for m: ShaderMaterial in [_pool, _bits_mat]:
		m.set_shader_parameter("pool", Vector4(level, (spot.z0 + spot.z1) * 0.5, spot.z0, spot.z1))
		m.set_shader_parameter("joins", joins)
		m.set_shader_parameter("tilt", tilt)
		m.set_shader_parameter("stir", stir)
	_pool.set_shader_parameter("falls", falls.slice(0, 6))
	_pool.set_shader_parameter("dripping", clampf(leak * 8.0, 0.0, 1.0))
	var deep: float = level - spot.floor
	for f in _afloat:
		var node: Node3D = f.node
		node.visible = share > f.from
		if not node.visible:
			continue
		var x: float = f.x + sin(_time * f.pace + f.beat) * 0.16
		var z: float = f.z + cos(_time * f.pace * 0.7 + f.beat * 2.0) * 0.35
		var h := height_at(x, z) + sin(x * 2.3 + z * 1.1 + _time * 1.7) * 0.009
		node.position = Vector3(x, maxf(h - f.sinks, spot.floor + f.half), z)
		var free := smoothstep(0.03, 0.12, deep)
		node.rotation = Vector3(sin(_time * 1.3 + f.beat) * 0.10 * free - tilt.y, f.beat * 4.0 + sin(_time * 0.09 + f.beat) * 1.5 * free, sin(_time * 1.1 + f.beat * 3.0) * 0.12 * free + tilt.x)


## The room mirrored in the water is most of what a flood costs to draw, so the lower qualities look for it in fewer, longer steps.
func _choose_mirror() -> void:
	var quality := _quality()
	_pool.shader = preload("res://assets/damage/water_plain.gdshader") if quality in ["low", "medium"] else preload("res://assets/damage/water.gdshader")
	_pool.set_shader_parameter("walk", {"low": 7, "medium": 11}.get(quality, 22))
	_pool.set_shader_parameter("stretch", {"low": 1.75, "medium": 1.42}.get(quality, 1.17))


static func _quality() -> String:
	var settings := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Settings")
	return settings.call("get_value", "graphics/water") if settings else "high"


func _make_water() -> void:
	var plane := PlaneMesh.new()
	var wide := 0.75 if spot.has("tower") else 2.7
	plane.size = Vector2(wide * 2.0, length_m())
	plane.subdivide_width = 10
	plane.subdivide_depth = int(length_m() / 0.22)
	_pool = ShaderMaterial.new()
	_pool.set_shader_parameter("noise_tex", NOISE)
	_pool.set_shader_parameter("wide", wide)
	var settings := get_node_or_null("/root/Settings")
	if settings:
		settings.connect("changed", func(key: String, _to: Variant) -> void:
			if key == "graphics/water":
				_choose_mirror())
	_choose_mirror()
	_water = MeshInstance3D.new()
	# The surface is worked out in the room's own measure, so the mesh is moved there once and for all.
	var st := SurfaceTool.new()
	st.append_from(plane, 0, Transform3D(Basis(), Vector3(spot.get("x", 0.0), 0, (spot.z0 + spot.z1) * 0.5)))
	_water.mesh = st.commit()
	_water.material_override = _pool
	_water.custom_aabb = AABB(Vector3(-3, -1, spot.z0), Vector3(6, 6, length_m()))
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water)
	_bits_mat = ShaderMaterial.new()
	_bits_mat.shader = preload("res://assets/damage/bits.gdshader")
	_bits_mat.set_shader_parameter("deck", spot.floor)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var chip := BoxMesh.new()
	chip.size = Vector3(0.022, 0.006, 0.015)
	mm.mesh = chip
	mm.instance_count = 0 if spot.has("tower") else int(length_m() * 14.0)
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(_rng.randfn(0.0, 0.55), 1.0, _rng.randf_range(spot.z0 + 0.1, spot.z1 - 0.1))))
		var c: Color = [Color(0.36, 0.22, 0.12), Color(0.52, 0.48, 0.38), Color(0.10, 0.08, 0.06), Color(0.42, 0.33, 0.20)][_rng.randi() % 4]
		c.a = _rng.randf()
		mm.set_instance_color(i, c)
	_bits = MultiMeshInstance3D.new()
	_bits.multimesh = mm
	_bits.material_override = _bits_mat
	_bits.custom_aabb = _water.custom_aabb
	_bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bits)
	if spot.has("tower"):
		return
	var kinds := DamageThings.KINDS.duplicate()
	for i in clampi(int(length_m() * 1.6), 5, 16):
		var thing := DamageThings.make(kinds[(i + _rng.randi() % 3) % kinds.size()], _rng)
		add_child(thing.node)
		thing.merge({"x": _rng.randf_range(-0.42, 0.42), "z": _rng.randf_range(spot.z0 + 0.5, spot.z1 - 0.5), "beat": _rng.randf() * TAU, "pace": _rng.randf_range(0.05, 0.13), "from": 0.11 + 0.012 * i})
		_afloat.append(thing)


# --- Leaks ---------------------------------------------------------------------

func _step_leaks() -> void:
	var want := leaks_shown()
	while _jets.size() < want:
		_jets.append(_make_jet(spot.jets[_jets.size()]))
	var force := clampf(0.45 + sqrt(leak / 0.05) * 0.6, 0.45, 1.6)
	for i in _jets.size():
		_drive(_jets[i], force * (1.0 - 0.09 * i) if i < want else 0.0)
	if pour > 0.0 and _pour.is_empty():
		_pour = _make_jet({"at": Vector3(spot.hatch.x, spot.ceiling + 0.25, spot.hatch.y), "way": Vector3(0.02, -1, 0.01), "side": Vector3.DOWN, "end": Vector3(spot.hatch.x, spot.floor, spot.hatch.y), "t": 0.32})
		_pour.mat.set_shader_parameter("fray", 0.4)
	if not _pour.is_empty():
		_drive(_pour, 1.4 if pour > 0.0 else 0.0)
	if leak > 0.0 and _drips == null and not (spot.drips as Array).is_empty():
		_make_drips()
	if _drips:
		_drips.visible = leak > 0.0
		(_drips.material_override as ShaderMaterial).set_shader_parameter("amount", clampf(0.22 + leak * 9.0, 0.0, 1.0))


## Sets one jet to a strength, and finds where it meets the water if that has risen.
func _drive(j: Dictionary, on: float) -> void:
	j.on = on
	var at: Vector3 = j.spot.at
	j.above = at.y > height_at(at.x, at.z)
	var shows: bool = on > 0.0 and j.above
	j.rod.visible = shows
	j.drops.emitting = shows
	j.splash.emitting = shows
	j.mist.emitting = shows and on > 0.5
	j.streaks.visible = on > 0.0
	if not shows:
		return
	var way: Vector3 = j.spot.way * DamageSpots.JET_SPEED
	var t: float = j.spot.t
	var lands: Vector3 = j.spot.end
	var rise := lands.y - height_at(lands.x, lands.z)
	if rise < 0.0:
		var over := at.y - height_at(lands.x, lands.z)
		t = clampf((way.y + sqrt(maxf(way.y * way.y + 2.0 * G * over, 0.0))) / G, 0.02, t)
		lands = at + way * t + Vector3.DOWN * G * 0.5 * t * t
	j.lands = lands
	for m: ShaderMaterial in [j.mat, j.thin]:
		m.set_shader_parameter("flight", t)
		m.set_shader_parameter("force", on * (0.93 + 0.07 * sin(_time * 23.0 + at.z * 7.0)))
	(j.splash as Node3D).position = lands + Vector3(0, 0.01, 0)
	(j.mist as Node3D).position = lands + Vector3(0, 0.05, 0)
	(j.drops as GPUParticles3D).amount_ratio = clampf(on * 0.7, 0.1, 1.0)
	(j.splash as GPUParticles3D).amount_ratio = clampf(on * 0.7, 0.1, 1.0)


func _make_jet(s: Dictionary) -> Dictionary:
	_ready_materials()
	var j := {"spot": s, "on": 0.0, "above": true, "lands": s.end, "wide": 1.0}
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/damage/jet_plain.gdshader") if _simple else preload("res://assets/damage/jet.gdshader")
	mat.set_shader_parameter("noise_tex", NOISE)
	mat.set_shader_parameter("way", s.way * DamageSpots.JET_SPEED)
	mat.set_shader_parameter("thick", 0.17 if s.way.y < -0.99 else 0.0065)
	mat.set_shader_parameter("fray", 1.6)
	j.mat = mat
	var thin: ShaderMaterial = mat.duplicate()
	thin.set_shader_parameter("veil", true)
	thin.set_shader_parameter("thick", 0.19 if s.way.y < -0.99 else 0.010)
	thin.set_shader_parameter("fray", 1.0 if s.way.y < -0.99 else 7.0)
	j.thin = thin
	j.rod = Node3D.new()
	add_child(j.rod)
	for m: ShaderMaterial in [mat, thin]:
		var rod := MeshInstance3D.new()
		rod.mesh = _tube
		rod.material_override = m
		rod.position = s.at
		rod.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
		rod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _simple:
			rod.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		j.rod.add_child(rod)
	var way: Vector3 = s.way
	j.drops = _spray(110, 0.42, way, 15.0, Vector2(4.0, 8.0), _drop_mat, Vector2(0.004, 0.034), 0.006)
	j.drops.position = s.at
	j.splash = _spray(90, 0.38, Vector3.UP, 62.0, Vector2(0.7, 2.6), _drop_mat, Vector2(0.005, 0.016), 0.05)
	j.mist = _spray(12, 0.9, Vector3.UP, 70.0, Vector2(0.15, 0.6), _mist_mat, Vector2(0.34, 0.34), 0.06)
	(j.mist.process_material as ParticleProcessMaterial).gravity = Vector3(0, -0.2, 0)
	(j.mist as GPUParticles3D).transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD
	j.streaks = _decal("wet_streaks", s.at - Vector3(0, 0.55, 0), s.side if absf(s.side.y) < 0.6 else Vector3(-signf(s.at.x), 0, 0), Vector3(0.7, 0.5, 1.3))
	return j


func _spray(amount: int, life: float, way: Vector3, spread: float, speed: Vector2, mat: Material, size: Vector2, from: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.fixed_fps = 0
	p.interpolate = false
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	p.visibility_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _simple:
		p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var m := ParticleProcessMaterial.new()
	m.direction = way
	m.spread = spread
	m.initial_velocity_min = speed.x
	m.initial_velocity_max = speed.y
	m.gravity = Vector3(0, -G, 0)
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = from
	m.scale_min = 0.5
	m.scale_max = 1.5
	p.process_material = m
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = mat
	p.draw_pass_1 = quad
	add_child(p)
	return p


func _decal(picture: String, at: Vector3, out_way: Vector3, size: Vector3) -> Decal:
	var d := Decal.new()
	d.texture_albedo = load("res://assets/damage/%s.png" % picture)
	if picture.begins_with("wet"):
		d.texture_orm = preload("res://assets/damage/wet_orm.png")
	d.albedo_mix = 0.45 if picture.begins_with("wet") else 0.8
	d.size = size
	d.upper_fade = 0.1
	d.lower_fade = 0.1
	# Projected along its own -Y; +Z of the picture runs down the wall.
	var y := out_way.normalized()
	var z := (Vector3.DOWN - y * Vector3.DOWN.dot(y)).normalized() if absf(y.y) < 0.95 else Vector3.BACK
	d.basis = Basis(y.cross(z), y, z)
	d.position = at
	d.distance_fade_enabled = true
	d.distance_fade_begin = 14.0
	add_child(d)
	return d


func _make_drips() -> void:
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	var colour := PackedColorArray()
	var own := PackedFloat32Array()
	var idx := PackedInt32Array()
	for d: Dictionary in spot.drips:
		for k in 2:
			var at: Vector3 = d.at + Vector3(_rng.randf_range(-0.12, 0.12) * k, 0, _rng.randf_range(-0.12, 0.12) * k)
			var c := Color(_rng.randf(), _rng.randf(), 0, 1)
			var n := verts.size()
			for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				verts.append(at)
				uv.append(q)
				colour.append(c)
				own.append_array([at.x, at.y, at.z, at.y - d.end.y])
			idx.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = colour
	a[Mesh.ARRAY_CUSTOM0] = own
	a[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	_drips = MeshInstance3D.new()
	_drips.mesh = mesh
	_drips.custom_aabb = AABB(Vector3(-3, -1, spot.z0), Vector3(6, 5, length_m()))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/damage/drip.gdshader")
	_drips.material_override = mat
	_drips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_drips)


# --- Fire and smoke -------------------------------------------------------------

func _step_fire(_delta: float) -> void:
	var seats: Array = spot.fires
	var want := 0 if fire <= 0.0 else mini(1 + int(fire * 4.5), mini(5, seats.size()))
	while _fires.size() < want:
		_fires.append(_make_fire(seats[_fires.size()], _fires.size()))
	for i in _fires.size():
		var f := _fires[i]
		var at: Vector3 = f.at
		var burns := clampf(fire * 4.5 - i + 0.55, 0.0, 1.0) if i < want else 0.0
		if at.y < height_at(at.x, at.z) - 0.02:
			burns = 0.0
		f.burns = lerpf(f.burns, burns, 0.06)
		var on: bool = f.burns > 0.02
		var big: float = minf((0.55 + 1.0 * fire) * (0.5 + 0.5 * f.burns), maxf(f.room * 1.15, 0.5))
		for k in (f.cards as Array).size():
			var card: MeshInstance3D = f.cards[k]
			card.visible = on
			var m: ShaderMaterial = card.material_override
			m.set_shader_parameter("size", big * [1.0, 0.8, 0.7, 0.55, 0.5][k])
			card.position = at + (f.places[k] as Vector3) * big
			m.set_shader_parameter("bright", f.burns)
			m.set_shader_parameter("smoke", 0.02 + 0.22 * smoke)
		f.soot.albedo_mix = 0.8 * (1.0 - f.burns)      # the scorch shows as the flames die
		f.embers.emitting = on and fire > 0.12
		if f.light:
			# Fire breathes slowly and shivers fast.
			var t: float = _time + f.beat
			var shiver := 0.78 + 0.14 * sin(t * 7.3 + sin(t * 3.1) * 2.0) + 0.10 * sin(t * 17.9 + sin(t * 11.0)) + 0.06 * sin(t * 31.0)
			f.light.visible = on
			f.light.light_energy = 2.2 * f.burns * (0.45 + 0.8 * fire) * shiver
			var up := minf(big * 0.6 + 0.45, f.room * 0.8 + 0.1)
			if not _simple:
				f.light.position = at + Vector3(sin(t * 5.1) * 0.03, up, cos(t * 4.3) * 0.03)
			elif f.light.position.distance_to(at + Vector3(0, up, 0)) > 0.15:
				f.light.position = at + Vector3(0, up, 0)      # held still, or every shadow in the room is drawn afresh each frame
			f.light.light_volumetric_fog_energy = 0.16 + 0.2 * smoke
			var reach := snappedf(4.0 + 4.0 * fire, 0.5) if _simple else 4.0 + 4.0 * fire
			if not is_equal_approx(f.light.omni_range, reach):
				f.light.omni_range = reach


func _make_fire(s: Dictionary, i: int) -> Dictionary:
	_ready_materials()
	var f := {"at": s.at, "room": s.room, "beat": _rng.randf() * 20.0, "burns": 0.0, "cards": [], "places": [], "light": null}
	for k in 5:
		var card := MeshInstance3D.new()
		var q := QuadMesh.new()
		card.mesh = q
		var m := ShaderMaterial.new()
		m.shader = preload("res://assets/damage/flame.gdshader")
		m.set_shader_parameter("noise_tex", NOISE)
		m.set_shader_parameter("beat", _rng.randf() * 9.0)
		card.material_override = m
		card.custom_aabb = AABB(Vector3(-1, -0.2, -1), Vector3(2, 2.4, 2))
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.places.append(Vector3(_rng.randf_range(-0.16, 0.16), 0, [0.0, 0.17, -0.19, 0.30, -0.32][k]))
		add_child(card)
		f.cards.append(card)
	f.embers = _spray(26, 1.5, Vector3.UP, 26.0, Vector2(0.5, 1.7), _spark_mat, Vector2(0.004, 0.009), 0.12)
	f.embers.position = s.at + Vector3(0, 0.1, 0)
	var how: ParticleProcessMaterial = f.embers.process_material
	how.gravity = Vector3(0, 0.5, 0)
	how.turbulence_enabled = true
	how.turbulence_noise_strength = 1.2
	how.turbulence_noise_scale = 3.0
	if i < 3:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.50, 0.21)
		l.shadow_enabled = i == 0
		l.shadow_bias = 0.04
		l.light_size = 0.0
		l.light_specular = 0.4
		l.omni_attenuation = 1.1
		l.light_volumetric_fog_energy = 0.2
		add_child(l)
		f.light = l
	f.soot = _decal("soot", s.at + Vector3(0, 0.02, 0), Vector3.UP, Vector3(0.9, 0.5, 1.1))
	return f


func _step_smoke() -> void:
	var some := maxf(smoke, maxf(next_smoke.x, next_smoke.y))
	if some < 0.004 and fire <= 0.0:
		if _fog:
			_fog.visible = false
		return
	if _fog == null:
		_fog = FogVolume.new()
		_fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		var tall: float = spot.ceiling - spot.floor + 0.35
		_fog.size = Vector3(1.5 if spot.has("tower") else 5.6, tall, length_m())
		_fog.position = Vector3(spot.get("x", 0.0), spot.floor + tall * 0.5, (spot.z0 + spot.z1) * 0.5)
		_fog_mat = ShaderMaterial.new()
		_fog_mat.shader = preload("res://assets/damage/smoke.gdshader")
		_fog_mat.set_shader_parameter("noise_tex", NOISE)
		_fog.material = _fog_mat
		add_child(_fog)
	_fog.visible = true
	_fog_mat.set_shader_parameter("span", Vector4(spot.z0, spot.z1, spot.floor, spot.ceiling))
	_fog_mat.set_shader_parameter("load", Vector4(smoke, next_smoke.x, next_smoke.y, next_smoke.z))
	var seats: Array[Vector4] = []
	for f in _fires.slice(0, 4):
		seats.append(Vector4(f.at.x, f.at.y, f.at.z, f.burns * (0.4 + fire)))
	while seats.size() < 4:
		seats.append(Vector4.ZERO)
	_fog_mat.set_shader_parameter("seats", seats)


# --- Blows ----------------------------------------------------------------------

## Cork, paint and dust shaken from the deckhead, and sparks from the wiring.
func jolt(shock: float) -> void:
	if spot.has("tower"):
		return
	_ready_materials()
	var flakes := _spray(int(40 + 260 * shock), 1.5, Vector3.DOWN, 30.0, Vector2(0.0, 1.2), _flake_material(), Vector2(0.024, 0.017), 0.1)
	flakes.transform_align = GPUParticles3D.TRANSFORM_ALIGN_DISABLED
	var m: ParticleProcessMaterial = flakes.process_material
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(1.0, 0.04, length_m() * 0.5)
	m.gravity = Vector3(0, -5.0, 0)
	m.particle_flag_rotate_y = true
	m.angular_velocity_min = -500.0
	m.angular_velocity_max = 500.0
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.scale_min = 0.25
	m.scale_max = 1.7
	var tones := GradientTexture1D.new()
	tones.gradient = Gradient.new()
	tones.gradient.colors = PackedColorArray([Color(0.62, 0.59, 0.48), Color(0.30, 0.18, 0.10), Color(0.50, 0.44, 0.32), Color(0.75, 0.73, 0.66)])
	tones.gradient.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	m.color_initial_ramp = tones
	flakes.position = Vector3(0, spot.ceiling - 0.05, (spot.z0 + spot.z1) * 0.5)
	flakes.visibility_aabb = AABB(Vector3(-3, -3, -length_m()), Vector3(6, 4, length_m() * 2.0))
	flakes.explosiveness = 0.55
	_once(flakes)
	var dust := _spray(int(10 + 26 * shock), 4.0, Vector3.DOWN, 40.0, Vector2(0.1, 0.7), _mist_mat, Vector2(0.55, 0.55), 0.1)
	dust.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD
	var dm: ParticleProcessMaterial = dust.process_material
	dm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dm.emission_box_extents = m.emission_box_extents
	dm.gravity = Vector3(0, -0.12, 0)
	dm.damping_min = 0.4
	dm.damping_max = 0.8
	dm.color = Color(0.55, 0.47, 0.36, 0.7)
	dust.position = flakes.position
	dust.visibility_aabb = flakes.visibility_aabb
	dust.explosiveness = 0.9
	_once(dust)
	if shock > 0.4 and _rng.randf() < shock:
		arc(shock)


## One shower of sparks with its flash.
func arc(strength: float) -> void:
	_ready_materials()
	var from: Array = (spot.jets as Array).filter(func(j: Dictionary) -> bool: return j.at.y > height_at(j.at.x, j.at.z) + 0.1)
	if from.is_empty():
		return
	var j: Dictionary = from[_rng.randi() % from.size()]
	var p := _spray(int(24 + 70 * strength), 0.75, j.way, 38.0, Vector2(1.0, 5.0), _spark_mat, Vector2(0.0035, 0.045), 0.01)
	p.position = j.at + j.side * 0.03
	p.explosiveness = 0.85
	_once(p)
	var l := OmniLight3D.new()
	l.light_color = Color(0.72, 0.84, 1.0)
	l.omni_range = 4.0
	l.position = p.position + j.side * 0.1
	add_child(l)
	var t := l.create_tween()
	for k in 3:
		t.tween_property(l, "light_energy", _rng.randf_range(2.0, 6.0) * strength, 0.02)
		t.tween_property(l, "light_energy", 0.0, _rng.randf_range(0.04, 0.12))
	t.tween_callback(l.queue_free)


func _once(p: GPUParticles3D) -> void:
	p.one_shot = true
	p.emitting = true
	p.finished.connect(p.queue_free)


func _flake_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	return m


static func _ready_materials() -> void:
	var simple := _quality() in ["low", "medium"]
	if _tube and simple == _simple:
		return
	_simple = simple
	var disc := GradientTexture2D.new()
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)
	disc.width = 64
	disc.height = 64
	disc.gradient = Gradient.new()
	disc.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	disc.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	_drop_mat = StandardMaterial3D.new()
	_drop_mat.albedo_texture = disc
	_drop_mat.albedo_color = Color(0.86, 0.88, 0.86, 0.75)
	_drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_drop_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_drop_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	_drop_mat.roughness = 0.5
	_drop_mat.backlight_enabled = true
	if _simple:
		_drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_drop_mat.disable_ambient_light = true
		_drop_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_drop_mat.backlight = Color(0.5, 0.5, 0.5)
	_mist_mat = _drop_mat.duplicate()
	_mist_mat.albedo_color = Color(0.80, 0.81, 0.79, 0.10)
	_mist_mat.vertex_color_use_as_albedo = true
	_mist_mat.proximity_fade_enabled = true
	_mist_mat.proximity_fade_distance = 0.2
	_spark_mat = StandardMaterial3D.new()
	_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spark_mat.albedo_color = Color(1.0, 0.62, 0.22) * 5.0
	_spark_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# An open tube, a ring for every few centimetres of flight.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in 25:
		for s in 9:
			var a := s / 8.0 * TAU
			st.set_uv(Vector2(s / 8.0, r / 24.0))
			st.set_normal(Vector3(cos(a), 0, sin(a)))
			st.add_vertex(Vector3(cos(a), 0, sin(a)))
	for r in 24:
		for s in 8:
			var k := r * 9 + s
			for n: int in [k, k + 1, k + 9, k + 1, k + 10, k + 9]:
				st.add_index(n)
	_tube = st.commit()
