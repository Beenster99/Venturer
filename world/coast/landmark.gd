class_name Landmark
## Things on the shore a navigator can take a bearing on: a lighthouse, a signal station, a watch tower, a gun battery.
## Types, not real places. Each has an outline of its own, so that it is known at 8 km through the periscope; the battery
## alone lies low, half sunk in the ground, and only its new concrete gives it away. As in ShoreTarget, they look out to sea along -x and stand on y = 0.

const KINDS := ["lighthouse", "signal_station", "watch_tower", "battery"]
## How high each is, and the least height in degrees at which it is drawn, whatever its distance: a gentle lie, as with lights at
## night, so that whatever the rules let a player mark can be found through the periscope.
const HIGH_M := {"lighthouse": 28.5, "signal_station": 34.0, "watch_tower": 17.0, "battery": 5.6}
const LEAST_DEG := {"lighthouse": 0.50, "signal_station": 0.60, "watch_tower": 0.38, "battery": 0.17}
const LAMP := Vector3(0, 25.3, 0)
const MUZZLES: Array[Vector3] = [Vector3(-7.8, 2.8, -17.0), Vector3(-7.8, 2.8, 17.0)]      ## of the battery's two guns
const PALE := Color(0.80, 0.79, 0.75, 0.0)
const WHITE := Color(0.82, 0.82, 0.79, 0.0)      ## fresh paint, so that a mast still shows from its shaded side
const RED := Color(0.27, 0.040, 0.026, 0.0)
const LIME := Color(0.76, 0.75, 0.70, 0.0)
const EARTH := Color(0.190, 0.165, 0.105, 0.0)
const TURF := Color(0.066, 0.068, 0.034, 0.0)
const CONCRETE := Color(0.50, 0.49, 0.44, 0.0)      ## still fresh
const DAUB := Color(0.110, 0.115, 0.075, 0.0)


## One landmark of the scene, {key, kind, x, y, heading_deg, gun_flash_s}, in the words ShoreTarget reads. facing: the way the sea lies, degrees.
static func as_target(mark: Dictionary, facing: float, dry: bool) -> Dictionary:
	var kind := String(mark.get("kind", ""))
	return {"id": "landmark %s" % mark.key, "kind": kind if dry else kind + "_north",
		"x_m": float(mark.x), "y_m": float(mark.y), "heading_deg": float(mark.get("heading_deg", facing)), "health": 1.0, "gun_flash_s": float(mark.get("gun_flash_s", -99.0))}


static func is_one(kind: String) -> bool:
	return kind.trim_suffix("_north") in KINDS


static func grown(kind: String, away: float) -> Vector3:
	var of := kind.trim_suffix("_north")
	if not HIGH_M.has(of):
		return Vector3.ONE
	var up := clampf(away * tan(deg_to_rad(LEAST_DEG[of])) / float(HIGH_M[of]), 1.0, 5.0)
	# The battery lies low, and grows less along the shore than upward.
	return Vector3(sqrt(up), up, sqrt(up)) if of == "battery" else Vector3.ONE * up


## The lighthouse shows a shaded lamp, and seldom: half a second in fifteen.
static func lamp_at(t: float) -> float:
	return smoothstep(0.0, 0.12, fposmod(t, 15.0)) * (1.0 - smoothstep(0.42, 0.62, fposmod(t, 15.0)))


static func build(s: SurfaceTool, kind: String) -> void:
	match kind.trim_suffix("_north"):
		"lighthouse":
			_lighthouse(s, kind.ends_with("_north"))
		"signal_station":
			_signal_station(s, kind.ends_with("_north"))
		"watch_tower":
			if kind.ends_with("_north"):
				_lookout(s)
			else:
				_stone_tower(s)
		"battery":
			_battery(s, TURF if kind.ends_with("_north") else EARTH)


static func _box(s: SurfaceTool, a: Vector3, b: Vector3, c: Color) -> void:
	CoastDetail._box(s, a, b, c)


static func _put(s: SurfaceTool, at: Vector3, make: Callable, turn := 0.0) -> void:
	var m := SurfaceTool.new()
	m.begin(Mesh.PRIMITIVE_TRIANGLES)
	make.call(m)
	s.append_from(m.commit(), 0, Transform3D(Basis(Vector3.UP, turn), at))


## Twenty-nine metres to the vane. The lamp shows seldom, and shaded, for the war.
static func _lighthouse(s: SurfaceTool, north: bool) -> void:
	CoastDetail._drum(s, [Vector2(5.6, -12), Vector2(5.6, 1.0), Vector2(4.4, 1.1)], CoastDetail.STONE)
	var wide := func(y: float) -> float: return lerpf(4.1, 2.7, pow(y / 22.0, 0.75))
	var cuts := [1.0, 8.0, 14.0, 22.0]
	for i in 3:
		var bands := []
		for k in 4:
			var y := lerpf(cuts[i], cuts[i + 1], k / 3.0)
			bands.append(Vector2(wide.call(y), y))
		CoastDetail._drum(s, bands, (RED if north else CoastDetail.DARK * 1.6) if i == 1 else PALE)
	CoastDetail._drum(s, [Vector2(2.7, 22.0), Vector2(3.9, 22.7), Vector2(3.9, 23.1), Vector2(1.9, 23.1)], PALE * 0.9)
	for i in 12:                                             # the gallery's rail
		var a := TAU * i / 12.0
		var b := TAU * (i + 1) / 12.0
		var p := Vector3(cos(a) * 3.75, 23.1, sin(a) * 3.75)
		ShoreTarget._bar(s, p, p + Vector3(0, 1.2, 0), 0.10, ShoreTarget.STEEL)
		ShoreTarget._bar(s, p + Vector3(0, 1.2, 0), Vector3(cos(b) * 3.75, 24.3, sin(b) * 3.75), 0.10, ShoreTarget.STEEL)
	CoastDetail._drum(s, [Vector2(1.9, 23.1), Vector2(1.9, 24.0)], PALE)
	CoastDetail._drum(s, [Vector2(1.85, 24.0), Vector2(1.85, 26.6)], CoastDetail.GLASS)
	CoastDetail._drum(s, [Vector2(2.3, 26.6), Vector2(1.6, 27.7), Vector2(0.4, 28.4), Vector2(0.12, 28.5), Vector2(0.06, 29.8)], RED if north else CoastDetail.SLATE)
	for y: float in [5.0, 10.5, 16.5]:
		_box(s, Vector3(-wide.call(y) - 0.1, y, -0.45), Vector3(-1.5, y + 1.5, 0.45), CoastDetail.GLASS)
	_put(s, Vector3(10.5, 0, 0), _house.bind(3.6, 6.0, 3.6, PALE, CoastDetail.SLATE if north else CoastDetail.TILE))
	_box(s, Vector3(3.6, -10, -1.4), Vector3(7.2, 2.9, 1.4), PALE * 0.92)
	for e: float in [-1.0, 1.0]:                             # a wall round the yard
		_box(s, Vector3(-6.5, -10, e * 10.0 - 0.25), Vector3(16.5, 1.5, e * 10.0 + 0.25), LIME * 0.8)
	_box(s, Vector3(-6.7, -12, -10.2), Vector3(-6.2, 1.1, 10.2), LIME * 0.8)


static func _house(m: SurfaceTool, x: float, z: float, tall: float, wall: Color, roof: Color) -> void:
	_box(m, Vector3(-x - 0.2, -10, -z - 0.2), Vector3(x + 0.2, 0.4, z + 0.2), CoastDetail.STONE)
	CoastDetail._gable(m, x, z, 0.4, tall, x * 0.6, wall, roof)
	for k in int(z / 1.5):
		for e: float in [-1.0, 1.0]:
			CoastDetail._window(m, Vector3(e * x, 1.4, -z + 1.5 + k * 3.0), 1.0, 1.3)


## A low white hut with a look-out on its roof, and beside it a tall mast with a yard, a gaff and halyards.
static func _signal_station(s: SurfaceTool, north: bool) -> void:
	_box(s, Vector3(-4.2, -10, 3.0), Vector3(4.2, 0.4, 15.4), CoastDetail.STONE)
	_box(s, Vector3(-4.0, 0.4, 3.2), Vector3(4.0, 4.4, 15.2), LIME)
	_box(s, Vector3(-4.4, 4.4, 2.8), Vector3(4.4, 4.8, 15.6), LIME * 0.75)
	_box(s, Vector3(-3.0, 4.8, 3.6), Vector3(1.8, 5.8, 8.4), LIME)                  # the look-out, glazed all round
	_box(s, Vector3(-2.85, 5.8, 3.75), Vector3(1.65, 7.2, 8.25), CoastDetail.GLASS)
	_box(s, Vector3(-3.5, 7.2, 3.1), Vector3(2.3, 7.6, 8.9), CoastDetail.SLATE if north else LIME * 0.8)
	for k in 4:
		CoastDetail._window(s, Vector3(-4.0, 1.7, 4.8 + k * 2.9), 1.1, 1.3)
	var foot := Vector3(-1.0, 0, -7.0)
	_box(s, foot + Vector3(-1.2, -10, -1.2), foot + Vector3(1.2, 0.6, 1.2), CoastDetail.STONE)
	ShoreTarget._bar(s, foot, foot + Vector3(0, 19.0, 0), 1.05, WHITE)
	ShoreTarget._bar(s, foot + Vector3(0.65, 17.0, 0), foot + Vector3(0.65, 34.0, 0), 0.80, WHITE)
	_box(s, foot + Vector3(-1.1, 16.9, -1.1), foot + Vector3(1.5, 17.2, 1.1), ShoreTarget.TIMBER)
	ShoreTarget._bar(s, foot + Vector3(0, 24.0, -9.5), foot + Vector3(0, 24.0, 9.5), 0.85, WHITE)
	ShoreTarget._bar(s, foot + Vector3(0.6, 18.5, 0), foot + Vector3(5.6, 26.0, 0), 0.45, WHITE)
	ShoreTarget._bar(s, foot + Vector3(-6.5, 20.5, 0), foot + Vector3(6.5, 20.5, 0), 0.70, WHITE)      # and one crossing it, for whoever looks along the shore
	for e: float in [-1.0, 1.0]:
		for z: float in [4.0, 9.0]:
			ShoreTarget._bar(s, foot + Vector3(0, 24.0, e * z), foot + Vector3(0.2, 0.8, e * z * 0.35), 0.07, ShoreTarget.STEEL)
		ShoreTarget._bar(s, foot + Vector3(0.5, 32.0, 0), foot + Vector3(6.0, -1.5, e * 9.0), 0.09, ShoreTarget.STEEL)
	for k in 4:                                              # a hoist of flags at the other yard arm
		var c: Color = [RED, Color(0.70, 0.52, 0.08, 0.0), Color(0.05, 0.09, 0.24, 0.0), WHITE][k]
		_box(s, foot + Vector3(-0.05, 20.9 - k * 2.1, 5.2), foot + Vector3(0.05, 22.6 - k * 2.1, 8.0), c)
	for y: float in [19.6, 21.9]:                            # two black balls hoisted at the yard arm
		_put(s, foot + Vector3(0, y, -8.4), func(m: SurfaceTool) -> void:
			CoastDetail._drum(m, [Vector2(0.05, -1.0), Vector2(0.85, -0.55), Vector2(1.05, 0.0), Vector2(0.85, 0.55), Vector2(0.05, 1.0)], CoastDetail.DARK))


## The round watch tower of the Mediterranean shore: thick, leaning in, with a crown on brackets.
static func _stone_tower(s: SurfaceTool) -> void:
	var stone := Color(0.66, 0.59, 0.46, 0.0)
	CoastDetail._drum(s, [Vector2(6.6, -14), Vector2(6.3, 0.0), Vector2(4.9, 9.0), Vector2(5.1, 9.4), Vector2(4.8, 9.8), Vector2(4.7, 13.0), Vector2(5.6, 14.2), Vector2(5.6, 15.4), Vector2(4.8, 15.4), Vector2(4.8, 14.2), Vector2(0.1, 14.2)], stone)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		_put(s, Vector3(cos(a) * 5.2, 15.4, sin(a) * 5.2), func(m: SurfaceTool) -> void: _box(m, Vector3(-0.42, 0, -1.2), Vector3(0.42, 1.3, 1.2), stone), -a)
	_box(s, Vector3(-5.3, 10.4, -0.5), Vector3(-4.0, 12.2, 0.5), CoastDetail.DARK)
	_box(s, Vector3(3.6, 6.0, -0.7), Vector3(5.6, 8.2, 0.7), CoastDetail.DARK)
	_box(s, Vector3(0.4, 14.2, -1.5), Vector3(3.2, 17.4, 1.5), stone * 0.9)      # the stair head


## The look-out of the northern shore: a timber cabin on four braced legs.
static func _lookout(out: SurfaceTool) -> void:
	var tar := Color(0.30, 0.285, 0.25, 0.0)      # weathered grey
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]:
			ShoreTarget._bar(s, Vector3(a * 3.6, -9.0, b * 3.6), Vector3(a * 2.2, 11.0, b * 2.2), 0.55, tar)
	for tier in 3:
		var y0 := tier * 3.7
		var y1 := y0 + 3.7
		var w0 := lerpf(2.97, 2.2, y0 / 11.0)
		var w1 := lerpf(2.97, 2.2, y1 / 11.0)
		for e: float in [-1.0, 1.0]:
			ShoreTarget._bar(s, Vector3(e * w0, y0, -w0), Vector3(e * w1, y1, w1), 0.26, tar)
			ShoreTarget._bar(s, Vector3(e * w0, y0, w0), Vector3(e * w1, y1, -w1), 0.26, tar)
			ShoreTarget._bar(s, Vector3(-w0, y0, e * w0), Vector3(w1, y1, e * w1), 0.26, tar)
			ShoreTarget._bar(s, Vector3(-w1, y1, e * w1), Vector3(w1, y1, e * w1), 0.30, tar)
			ShoreTarget._bar(s, Vector3(e * w1, y1, -w1), Vector3(e * w1, y1, w1), 0.30, tar)
	_box(s, Vector3(-3.7, 11.0, -3.7), Vector3(3.7, 11.35, 3.7), tar)
	for e: float in [-1.0, 1.0]:
		ShoreTarget._bar(s, Vector3(e * 3.6, 12.5, -3.6), Vector3(e * 3.6, 12.5, 3.6), 0.14, tar)
		ShoreTarget._bar(s, Vector3(-3.6, 12.5, e * 3.6), Vector3(3.6, 12.5, e * 3.6), 0.14, tar)
	_box(s, Vector3(-2.5, 11.35, -2.5), Vector3(2.5, 12.6, 2.5), PALE)
	_box(s, Vector3(-2.4, 12.6, -2.4), Vector3(2.4, 13.9, 2.4), CoastDetail.GLASS)
	_box(s, Vector3(-2.5, 13.9, -2.5), Vector3(2.5, 14.3, 2.5), PALE)
	CoastDetail._spike(s, Vector3(0, 14.3, 0), 3.2, 1.9, CoastDetail.SLATE, 4)
	ShoreTarget._bar(s, Vector3(3.4, 11.2, 0.4), Vector3(8.4, -2.5, 0.4), 0.5, tar)
	out.append_from(s.commit(), 0, Transform3D(Basis.from_scale(Vector3.ONE * 1.25), Vector3.ZERO))


## Two casemates sunk in earth, and between them the slit of the control post.
static func _battery(s: SurfaceTool, earth: Color) -> void:
	for e: float in [-1.0, 1.0]:
		_put(s, Vector3(0, 0, e * 17.0), _gun_pit.bind(earth))
	_bank(s, Vector3(3.5, 0, 0), Vector2(9.0, 8.5), Vector2(4.6, 4.8), 1.7, earth)
	_box(s, Vector3(-1.6, -4, -3.6), Vector3(6.6, 3.0, 3.6), CONCRETE)
	_box(s, Vector3(-1.75, 3.1, -3.0), Vector3(5.0, 3.7, 3.0), CoastDetail.DARK)
	_box(s, Vector3(-2.3, 3.7, -4.0), Vector3(6.9, 4.4, 4.0), CONCRETE)
	ShoreTarget._bar(s, Vector3(5.5, 4.2, 2.5), Vector3(5.5, 8.6, 2.5), 0.12, ShoreTarget.STEEL)
	for z: float in [-29.0, 29.0]:                           # the magazines, turfed over
		_bank(s, Vector3(9.0, 0, z), Vector2(7.0, 6.0), Vector2(3.0, 2.4), 2.4, earth)


## An earth bank with sloping sides. base and top: half its depth and length.
static func _bank(s: SurfaceTool, at: Vector3, base: Vector2, top: Vector2, tall: float, earth: Color) -> void:
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for k: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
		low.append(at + Vector3(k.x * base.x * 1.6, -3.0, k.y * base.y * 1.6))
		high.append(at + Vector3(k.x * top.x, tall, k.y * top.y))
	for i in 4:
		var j := (i + 1) % 4
		CoastDetail._face(s, [low[i], low[j], high[j], high[i]], earth)
	CoastDetail._face(s, [high[0], high[1], high[2], high[3]], earth * 1.1)


## A gun in a casemate: a pale face with a dark mouth, earth heaped against its sides and back.
static func _gun_pit(s: SurfaceTool, earth: Color) -> void:
	_bank(s, Vector3(3.5, 0, 0), Vector2(7.0, 8.0), Vector2(3.2, 5.6), 4.6, earth)
	_box(s, Vector3(-3.0, -8, -5.6), Vector3(4.0, 1.3, 5.6), CONCRETE)
	for e: float in [-1.0, 1.0]:
		_box(s, Vector3(-3.0, 1.3, minf(e * 2.7, e * 5.6)), Vector3(4.0, 4.3, maxf(e * 2.7, e * 5.6)), CONCRETE)
	_box(s, Vector3(1.2, 1.3, -2.7), Vector3(1.6, 4.3, 2.7), CoastDetail.DARK)
	_box(s, Vector3(-3.7, 4.3, -6.1), Vector3(4.2, 5.6, 6.1), CONCRETE)
	_box(s, Vector3(-1.2, 1.3, -1.9), Vector3(-1.0, 3.7, 1.9), DAUB)
	ShoreTarget._bar(s, Vector3(1.0, 2.5, 0), Vector3(-4.4, 2.6, 0), 0.62, DAUB * 0.6)
	ShoreTarget._bar(s, Vector3(-4.4, 2.6, 0), Vector3(-7.8, 2.8, 0), 0.40, DAUB * 0.6)
