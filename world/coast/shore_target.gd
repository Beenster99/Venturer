class_name ShoreTarget
extends Node3D
## Something ashore worth a shell or a charge: a railway viaduct or bridge, a fuel store, a wireless station, a fish oil factory.
## Types, not real places. Models stand on y = 0, look out to sea along -x and run along the shore in z.

const REACH := {"viaduct": 78.0, "store": 40.0, "wireless": 32.0, "factory": 52.0, "bridge": 58.0,
	"lighthouse": 34.0, "signal_station": 38.0, "watch_tower": 30.0, "battery": 62.0}      ## trees keep this far off
const LEVEL := {"store": Vector2(15, 34), "wireless": Vector2(10, 22), "factory": Vector2(17, 42),
	"lighthouse": Vector2(13, 11), "signal_station": Vector2(8, 15), "watch_tower": Vector2(8, 8), "battery": Vector2(13, 35)}      ## ground made flat: half its depth and length
const BANKS := {"viaduct": Vector3(64.7, 60.0, 15.8), "bridge": Vector3(33.0, 45.0, 6.4)}      ## the railway runs up on earth: from how far, half its length, height
const BURNS := {"viaduct": 0.35, "store": 1.5, "wireless": 0.45, "factory": 1.1, "bridge": 0.3}
const MASONRY := Color(0.235, 0.215, 0.185, 0.0)
const STEEL := Color(0.115, 0.120, 0.118, 0.0)
const BRICK := Color(0.265, 0.115, 0.075, 0.0)
const TANK := Color(0.36, 0.37, 0.34, 0.0)
const TIMBER := Color(0.20, 0.155, 0.105, 0.0)
const MAST := Color(0.40, 0.40, 0.38, 0.0)
const RUST := Color(0.17, 0.085, 0.045, 0.0)

var kind := "viaduct"
var x := 0.0
var z := 0.0
var health := 1.0
var _fx: SeaFx
var _body: MeshInstance3D
var _mat := ShaderMaterial.new()
var _fire: Node3D
var _lamp: MeshInstance3D
var _t := 0.0
var _fired := -99.0            # patrol time of the last shot seen

static var _made := {}


func setup(t: Dictionary, fx: SeaFx, snow_line: float, snowed := false) -> void:
	kind = String(t.get("kind", "store"))
	x = t.x_m
	z = -float(t.y_m)
	_fx = fx
	var h := deg_to_rad(float(t.get("heading_deg", 0.0)))
	rotation.y = atan2(-cos(h), -sin(h))
	_mat.shader = load("res://world/coast/house.gdshader")
	_mat.set_shader_parameter("ground_tex", CoastDetail.GROUND)
	# Snow lying on a battery's banks where the ground about it is bare would give it away.
	_mat.set_shader_parameter("snow_line", 5000.0 if kind.begins_with("battery") and not snowed else snow_line)
	_body = MeshInstance3D.new()
	_body.material_override = _mat
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.extra_cull_margin = 60.0
	add_child(_body)
	if Landmark.is_one(kind):
		_mat.set_shader_parameter("mark", 1.0)
	if kind.begins_with("lighthouse"):
		_lamp = MeshInstance3D.new()
		_lamp.mesh = QuadMesh.new()
		_lamp.material_override = ShaderMaterial.new()
		(_lamp.material_override as ShaderMaterial).shader = load("res://world/coast/lamp.gdshader")
		_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lamp.extra_cull_margin = 400.0
		add_child(_lamp)
	health = float(t.get("health", 1.0))
	_fired = float(t.get("gun_flash_s", -99.0))      # shots from before we came are over
	_dress()


## Whether her guns fired since the last word of her.
func receive(t: Dictionary) -> bool:
	var shot := float(t.get("gun_flash_s", -99.0))
	var fired := shot > _fired
	if fired:
		var out := -global_basis.x
		var low := Vector3(0, position.length_squared() / (2.0 * 7400000.0), 0)      # the earth's curve
		for gun: Vector3 in Landmark.MUZZLES:
			var at := global_transform * (gun * _body.scale) - low
			_fx.gun_flash(at, (out + Vector3(0, 0.12, 0)).normalized(), 150.0)
			# The fireball, which is what tells a boat miles off where to look.
			_fx.burst("fire", at + out * 3.0, {"count": 18, "life": 0.28, "dir": out, "speed": [3.0, 46.0], "spread": 38.0, "size": [2.0, 7.0], "color": Color(1.6, 1.2, 0.8, 1.0) * (0.3 if _fx.calm else 1.0), "hold": 0.5, "burst": 1.0})
	_fired = shot
	var now := float(t.get("health", 1.0))
	if is_equal_approx(now, health):
		return fired
	var fell := now <= 0.0 and health > 0.0
	health = now
	_dress()
	if fell:
		_fx.shore_blast(position + Vector3(0, 5, 0), 0.8 if kind in ["wireless", "bridge"] else 1.4)
	return fired


func _dress() -> void:
	_body.mesh = model(kind, health <= 0.0)
	_mat.set_shader_parameter("soot", clampf(1.0 - health, 0.0, 1.0))
	var alight := health < 0.55
	if alight and _fire == null:
		_fire = _fx.burning(BURNS.get(kind, 1.0))
		_fire.position = Vector3(0, 4.0, -6.0)
		add_child(_fire)
	elif not alight and _fire:
		_fire.queue_free()
		_fire = null


func step(delta: float, ox: float, oz: float, ground: float) -> void:
	_t += delta
	position = Vector3(x - ox, ground, z - oz)
	var away := Vector2(position.x, position.z).length()
	_body.scale = Landmark.grown(kind, away)
	if _lamp:
		_lamp.position = Landmark.LAMP * _body.scale + Vector3(0, -away * away / (2.0 * 7400000.0), 0)
		(_lamp.material_override as ShaderMaterial).set_shader_parameter("power", Landmark.lamp_at(_t))
	_mat.set_shader_parameter("glow", (0.75 + 0.25 * sin(_t * 9.0) * sin(_t * 5.3 + 1.0)) * minf(BURNS.get(kind, 1.0), 1.0) if _fire else 0.0)


# --- Models -----------------------------------------------------------------------

static func model(what: String, wrecked: bool) -> ArrayMesh:
	var key := "%s%s" % [what, wrecked]
	if _made.has(key):
		return _made[key]
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	match what:
		"viaduct":
			_viaduct(s, wrecked)
		"bridge":
			_bridge(s, wrecked)
		"wireless":
			_wireless(s, wrecked)
		"factory":
			_factory(s, wrecked)
		"store":
			_store(s, wrecked)
		_:
			Landmark.build(s, what)
	_made[key] = s.commit()
	return _made[key]


static func _box(s: SurfaceTool, a: Vector3, b: Vector3, c: Color) -> void:
	CoastDetail._box(s, a, b, c)


## A straight bar between two points.
static func _bar(s: SurfaceTool, a: Vector3, b: Vector3, wide: float, c: Color) -> void:
	var d := (b - a).normalized()
	var u := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized() * wide * 0.5
	var v := d.cross(u).normalized() * wide * 0.5
	var ring := [u + v, v - u, -u - v, u - v]
	for i in 4:
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i + 1) % 4]
		CoastDetail._face(s, [a + p, a + q, b + q, b + p], c)


## Broken stone lying where it fell.
static func _rubble(s: SurfaceTool, at: Vector3, reach: Vector2, count: int, big: float, c: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([at, count])
	for i in count:
		var p := at + Vector3(rng.randfn(0, reach.x * 0.45), 0, rng.randfn(0, reach.y * 0.45))
		var r := big * rng.randf_range(0.3, 1.0)
		var lean := Vector3(rng.randf_range(-0.6, 0.6), 1.0, rng.randf_range(-0.6, 0.6)) * r
		_bar(s, p - lean * 0.6, p + lean * 0.6, r * rng.randf_range(0.7, 1.4), c * rng.randf_range(0.6, 1.1))


static func _viaduct(s: SurfaceTool, wrecked: bool) -> void:
	const TOP := 16.0
	const SPAN := 10.6
	const PIER := 2.4
	const DEEP := 2.5
	var bay := SPAN + PIER
	var first := -3.5 * bay
	var r := SPAN * 0.5
	var spring := TOP - 1.5 - r
	for i in 8:                                              # the piers
		var c := first + i * bay
		var gone := wrecked and i in [3, 4]
		var up := ([5.5, 2.0][i - 3] if gone else TOP) as float
		_box(s, Vector3(-DEEP - 0.25, -60.0, c - PIER * 0.5 - 0.2), Vector3(DEEP + 0.25, minf(spring, up) - 0.4, c + PIER * 0.5 + 0.2), MASONRY * 0.92)
		_box(s, Vector3(-DEEP, minf(spring, up) - 0.4, c - PIER * 0.5), Vector3(DEEP, up, c + PIER * 0.5), MASONRY)
	for i in 7:                                              # the arches
		if wrecked and i in [2, 3, 4]:
			# A stub of the ring still hangs from the pier that stood.
			if i != 3:
				var c := first + (i + (0.0 if i == 2 else 1.0)) * bay
				var e := 1.0 if i == 2 else -1.0
				CoastDetail._box(s, Vector3(-DEEP, TOP - 3.6, minf(c, c + e * 3.0)), Vector3(DEEP, TOP - 0.3, maxf(c, c + e * 3.0)), MASONRY)
			continue
		var mid := first + (i + 0.5) * bay
		for k in 12:
			var a := PI * k / 12.0
			var b := PI * (k + 1) / 12.0
			var p := Vector2(mid - cos(a) * r, spring + sin(a) * r)
			var q := Vector2(mid - cos(b) * r, spring + sin(b) * r)
			CoastDetail._face(s, [Vector3(-DEEP, p.y, p.x), Vector3(-DEEP, q.y, q.x), Vector3(-DEEP, TOP, q.x), Vector3(-DEEP, TOP, p.x)].duplicate(), MASONRY)
			CoastDetail._face(s, [Vector3(DEEP, q.y, q.x), Vector3(DEEP, p.y, p.x), Vector3(DEEP, TOP, p.x), Vector3(DEEP, TOP, q.x)], MASONRY)
			CoastDetail._face(s, [Vector3(DEEP, p.y, p.x), Vector3(DEEP, q.y, q.x), Vector3(-DEEP, q.y, q.x), Vector3(-DEEP, p.y, p.x)], MASONRY * 0.7)
	var end := -first + PIER * 0.5
	var gaps := [[-end, first + 2.3 * bay], [first + 4.75 * bay, end]] if wrecked else [[-end, end]]
	for g: Array in gaps:
		_box(s, Vector3(-DEEP - 0.35, TOP, g[0]), Vector3(DEEP + 0.35, TOP + 0.45, g[1]), MASONRY * 1.1)
		for e: float in [-1.0, 1.0]:
			_box(s, Vector3(e * 2.55 - 0.22, TOP + 0.45, g[0]), Vector3(e * 2.55 + 0.22, TOP + 1.45, g[1]), MASONRY)
	for e: float in [-1.0, 1.0]:
		_box(s, Vector3(-DEEP - 0.6, -60.0, minf(e * end, e * (end + 18.0))), Vector3(DEEP + 0.6, TOP + 1.7, maxf(e * end, e * (end + 18.0))), MASONRY * 0.95)
	if wrecked:
		_rubble(s, Vector3(0, 0.5, 0), Vector2(7, 26), 90, 2.6, MASONRY)
		for e: float in [-1.0, 1.0]:                         # the rails hang into the gap
			_bar(s, Vector3(e * 0.75, TOP + 0.5, first + 2.3 * bay), Vector3(e * 0.75, TOP - 6.5, first + 2.95 * bay), 0.22, RUST)
			_bar(s, Vector3(e * 0.75, TOP + 0.5, first + 4.75 * bay), Vector3(e * 0.95, TOP - 5.0, first + 4.2 * bay), 0.22, RUST)


static func _bridge(s: SurfaceTool, wrecked: bool) -> void:
	const TOP := 6.5
	const HALF := 15.0
	var truss := SurfaceTool.new()
	truss.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(truss, Vector3(-2.3, TOP - 0.7, -HALF), Vector3(2.3, TOP, HALF), STEEL * 0.8)
	for e: float in [-1.0, 1.0]:
		var a := e * 2.4
		_bar(truss, Vector3(a, TOP - 0.3, -HALF), Vector3(a, TOP - 0.3, HALF), 0.55, STEEL)
		_bar(truss, Vector3(a, TOP + 4.2, -HALF + 5.0), Vector3(a, TOP + 4.2, HALF - 5.0), 0.45, STEEL)
		for k in 6:
			var q := -HALF + k * 5.0
			var low := Vector3(a, TOP, q)
			var high := Vector3(a, TOP + 4.2, q + 5.0)
			if k == 5:
				high = Vector3(a, TOP, HALF)
				low = Vector3(a, TOP + 4.2, HALF - 5.0)
			_bar(truss, low, high, 0.34, STEEL)
			if k < 5:
				_bar(truss, Vector3(a, TOP, q + 5.0), Vector3(a, TOP + 4.2, q + 5.0), 0.28, STEEL)
	for k in 5:
		_bar(truss, Vector3(-2.4, TOP + 4.2, -HALF + 5.0 + k * 5.0), Vector3(2.4, TOP + 4.2, -HALF + 5.0 + k * 5.0), 0.25, STEEL)
	var lie := Transform3D.IDENTITY
	if wrecked:      # one end has dropped off its seat into the stream
		var hinge := Vector3(0, TOP, HALF)
		lie = Transform3D(Basis(Vector3.RIGHT, -0.36) * Basis(Vector3.BACK, 0.10), Vector3.ZERO)
		lie.origin = hinge - lie.basis * hinge + Vector3(-0.5, -0.4, 0)
	s.append_from(truss.commit(), 0, lie)
	for e: float in [-1.0, 1.0]:
		var broken := wrecked and e < 0.0
		_box(s, Vector3(-3.4, -50.0, minf(e * HALF, e * (HALF + 18.0))), Vector3(3.4, TOP - (3.8 if broken else 0.75), maxf(e * HALF, e * (HALF + 18.0))), MASONRY)
		_box(s, Vector3(-3.4, -50.0, minf(e * (HALF + 1.4), e * (HALF + 18.0))), Vector3(3.4, TOP + 0.1, maxf(e * (HALF + 1.4), e * (HALF + 18.0))), MASONRY * 0.95)
	if wrecked:
		_rubble(s, Vector3(0, 0.6, -HALF + 2.0), Vector2(5, 7), 34, 1.9, MASONRY)


static func _mast(s: SurfaceTool, from: float, to: float, lie: Transform3D) -> void:
	var m := SurfaceTool.new()
	m.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width := func(y: float) -> float: return lerpf(1.7, 0.35, y / 46.0)
	var y := from
	while y < to - 0.1:
		var up := minf(y + 3.0, to)
		var a: float = width.call(y)
		var b: float = width.call(up)
		for k in 4:
			var p := Vector2.from_angle(PI * 0.25 + k * PI * 0.5) * 1.414
			var q := Vector2.from_angle(PI * 0.25 + (k + 1) * PI * 0.5) * 1.414
			_bar(m, Vector3(p.x * a, y, p.y * a), Vector3(p.x * b, up, p.y * b), 0.34, MAST)
			_bar(m, Vector3(p.x * a, y, p.y * a), Vector3(q.x * b, up, q.y * b), 0.20, MAST)
			_bar(m, Vector3(p.x * b, up, p.y * b), Vector3(q.x * b, up, q.y * b), 0.20, MAST)
		y = up
	s.append_from(m.commit(), 0, lie)


static func _hut(s: SurfaceTool, at: Vector3, x: float, z: float, tall: float, paint: Color, burnt: bool) -> void:
	var m := SurfaceTool.new()
	m.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(m, Vector3(-x - 0.2, -6, -z - 0.2), Vector3(x + 0.2, 0.3, z + 0.2), CoastDetail.STONE)
	if burnt:
		_shell_of(m, x, z, tall, paint * 0.5)
	else:
		CoastDetail._gable(m, x, z, 0.3, tall, x * 0.55, paint, CoastDetail.SLATE)
		for k in int(z):
			for e: float in [-1.0, 1.0]:
				CoastDetail._window(m, Vector3(e * x, 1.2, -z + 1.0 + k * 2.0), 0.9, 1.1)
	s.append_from(m.commit(), 0, Transform3D(Basis.IDENTITY, at))


## Four walls with the roof gone and the tops broken.
static func _shell_of(s: SurfaceTool, x: float, z: float, tall: float, c: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([x, z])
	for e: float in [-1.0, 1.0]:
		var n := maxi(int(z), 2)
		for k in n:
			var a := -z + 2.0 * z * k / n
			_box(s, Vector3(e * x - 0.2, 0, a), Vector3(e * x + 0.2, tall * rng.randf_range(0.25, 1.05), a + 2.0 * z / n), c)
		n = maxi(int(x), 2)
		for k in n:
			var a := -x + 2.0 * x * k / n
			_box(s, Vector3(a, 0, e * z - 0.2), Vector3(a + 2.0 * x / n, tall * rng.randf_range(0.4, 1.5), e * z + 0.2), c)
	_rubble(s, Vector3(0, 0.2, 0), Vector2(x, z), int(x * z * 0.8), 1.3, c * 0.6)


static func _wireless(s: SurfaceTool, wrecked: bool) -> void:
	_box(s, Vector3(-2.6, -8, -2.6), Vector3(2.6, 0.5, 2.6), CoastDetail.STONE)
	if wrecked:
		_mast(s, 0.0, 9.0, Transform3D.IDENTITY)
		_mast(s, 9.0, 46.0, Transform3D(Basis(Vector3.RIGHT, 1.72), Vector3(0.5, 9.5, -8.0)))
	else:
		_mast(s, 0.0, 46.0, Transform3D.IDENTITY)
		_bar(s, Vector3(-0.2, 45.5, 0), Vector3(-0.2, 17.5, 26.0), 0.07, STEEL * 0.6)
	_bar(s, Vector3(0, -3, 26), Vector3(0, 18, 26), 0.45, TIMBER)
	var camp := Color(0.21, 0.215, 0.165, 0.0)
	_hut(s, Vector3(2.0, 0, 11.0), 3.0, 6.0, 2.8, camp, wrecked)
	_hut(s, Vector3(3.5, 0, -11.0), 2.8, 4.5, 2.7, camp, wrecked)
	_hut(s, Vector3(-4.5, 0, -15.5), 1.8, 2.2, 2.4, MASONRY, wrecked)


## An upright tank. Burnt out, its plates have folded in at the top.
static func _tank(s: SurfaceTool, at: Vector3, r: float, tall: float, burnt: bool) -> void:
	var m := SurfaceTool.new()
	m.begin(Mesh.PRIMITIVE_TRIANGLES)
	if not burnt:
		CoastDetail._drum(m, [Vector2(r + 0.5, -6), Vector2(r + 0.5, 0.3)], CoastDetail.STONE)
		CoastDetail._drum(m, [Vector2(r, 0.3), Vector2(r, tall)], TANK)
		CoastDetail._drum(m, [Vector2(r + 0.12, tall), Vector2(0.1, tall + r * 0.16)], TANK * 0.85)
		for k in 9:                                          # the stair round its side
			var a := PI * 0.75 + k * 0.10
			var b := a + 0.10
			_bar(m, Vector3(cos(a) * (r + 0.5), 0.4 + tall * k / 9.0, sin(a) * (r + 0.5)), Vector3(cos(b) * (r + 0.5), 0.4 + tall * (k + 1) / 9.0, sin(b) * (r + 0.5)), 0.4, STEEL)
	else:
		for i in 20:
			var a := TAU * i / 20.0
			var b := TAU * (i + 1) / 20.0
			var ha := tall * (0.45 + 0.35 * sin(a * 2.0 + r) + 0.12 * sin(a * 7.0))
			var hb := tall * (0.45 + 0.35 * sin(b * 2.0 + r) + 0.12 * sin(b * 7.0))
			var ra := r * (0.72 + 0.2 * sin(a * 3.0))
			var rb := r * (0.72 + 0.2 * sin(b * 3.0))
			CoastDetail._face(m, [Vector3(cos(b) * r, -4, sin(b) * r), Vector3(cos(a) * r, -4, sin(a) * r), Vector3(cos(a) * r, ha * 0.6, sin(a) * r), Vector3(cos(b) * r, hb * 0.6, sin(b) * r)], RUST)
			CoastDetail._face(m, [Vector3(cos(b) * r, hb * 0.6, sin(b) * r), Vector3(cos(a) * r, ha * 0.6, sin(a) * r), Vector3(cos(a) * ra, ha, sin(a) * ra), Vector3(cos(b) * rb, hb, sin(b) * rb)], RUST * 0.8)
	s.append_from(m.commit(), 0, Transform3D(Basis.IDENTITY, at))


static func _store(s: SurfaceTool, wrecked: bool) -> void:
	_tank(s, Vector3(2, 0, -19), 8.0, 9.5, wrecked)
	_tank(s, Vector3(2, 0, 0), 8.0, 9.5, wrecked)
	_tank(s, Vector3(3, 0, 16), 5.5, 7.5, wrecked)
	_hut(s, Vector3(-3, 0, 27), 2.6, 4.0, 3.2, MASONRY, wrecked)
	for e: float in [-11.6, 12.4]:                           # the wall that should hold a spill
		_box(s, Vector3(e - 0.3, -10, -30), Vector3(e + 0.3, 1.5, 23), MASONRY * 0.9)
	for e: float in [-30.0, 23.0]:
		_box(s, Vector3(-11.9, -10, e - 0.3), Vector3(12.7, 1.5, e + 0.3), MASONRY * 0.9)
	_bar(s, Vector3(-8.7, 0.9, -22), Vector3(-8.7, 0.9, 27), 0.35, STEEL)
	_bar(s, Vector3(-8.7, 0.9, 27), Vector3(-34, -7.5, 27), 0.35, STEEL)


static func _factory(s: SurfaceTool, wrecked: bool) -> void:
	var red := Color(0.22, 0.050, 0.032, 0.0)
	_hut(s, Vector3(0, 0, -20), 8.0, 15.0, 6.5, red, wrecked)
	_hut(s, Vector3(1.5, 0, 9), 7.0, 10.0, 8.5, Color(0.52, 0.51, 0.47, 0.0), wrecked)
	_hut(s, Vector3(-9, 0, 28), 4.5, 7.0, 4.0, red, wrecked)
	_tank(s, Vector3(5, 0, 26), 4.2, 7.0, wrecked)
	_tank(s, Vector3(5, 0, 36), 4.2, 7.0, wrecked)
	# The boiler house chimney.
	if wrecked:
		CoastDetail._drum(s, [Vector2(1.9, -2), Vector2(1.7, 8.0), Vector2(1.2, 9.5)], BRICK)
		_rubble(s, Vector3(-10, 0.6, -2), Vector2(9, 5), 40, 1.8, BRICK)
	else:
		var m := SurfaceTool.new()
		m.begin(Mesh.PRIMITIVE_TRIANGLES)
		CoastDetail._drum(m, [Vector2(1.9, -2), Vector2(1.9, 3.0), Vector2(1.15, 29.0), Vector2(1.5, 29.6), Vector2(1.5, 30.6), Vector2(0.9, 30.6)], BRICK)
		s.append_from(m.commit(), 0, Transform3D(Basis.IDENTITY, Vector3(10.5, 0, -3.0)))
	_box(s, Vector3(-17.0, -14, -36), Vector3(-15.8, 0.4, 36), MASONRY * 0.8)
