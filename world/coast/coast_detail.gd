class_name CoastDetail
extends RefCounted
## What makes the land near the boat look like land: ledges and gullies, woods, scrub, houses, a lighthouse.
## The shoreline is CoastShape's own to the metre; only heights well above the water are roughened, and by a few metres.
## Everything comes from the patrol's seed, so every player sees the same trees. The working out may run on another thread.

const GROUND := preload("res://world/coast/ground.png")
const MASK_M := 1900.0         ## size of the picture that woods follow, as in coast.gdshader
const HALF := 3600.0           ## how far to either side the fine stretch reaches
const FROM := -900.0           ## and from where to where, metres inland of the shoreline
const TO := 2100.0
const SLOT := 2300.0           ## one place in each such length of coast may have houses
const MOST_FARMS := 6

enum Thing { HOUSE, BOATHOUSE, CHURCH, CUBE, VILLA, CAMPANILE, LIGHTHOUSE, JETTY }

var shape: CoastShape
var dry := 0.0
var amount := 1.0              ## 0.25 on low to 1.4 on ultra
var _ledges := FastNoiseLite.new()
var _gullies := FastNoiseLite.new()
var _mask := PackedByteArray()
var _seed := 0


func _init(land: CoastShape, dryness: float, how_much: float) -> void:
	shape = land
	dry = dryness
	amount = how_much
	_seed = land._bays.seed
	_ledges.seed = _seed + 7
	_ledges.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ledges.frequency = 1.0 / 420.0
	_ledges.fractal_octaves = 3
	_gullies.seed = _seed + 11
	_gullies.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_gullies.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_gullies.frequency = 1.0 / 210.0
	_gullies.fractal_octaves = 3
	var im := GROUND.get_image()
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	im.resize(128, 128, Image.INTERPOLATE_BILINEAR)
	_mask.resize(128 * 128)
	var data := im.get_data()
	for i in 128 * 128:
		_mask[i] = data[i * 4 + 3]


## The soft picture that says where woods and terraces are, 0..1. East and south.
func mask(x: float, z: float) -> float:
	var u := fposmod(x / MASK_M, 1.0) * 128.0 - 0.5
	var v := fposmod(z / MASK_M, 1.0) * 128.0 - 0.5
	var i := int(floorf(u))
	var j := int(floorf(v))
	var f := u - i
	var g := v - j
	var a := lerpf(_mask[(j & 127) * 128 + (i & 127)], _mask[(j & 127) * 128 + ((i + 1) & 127)], f)
	var b := lerpf(_mask[((j + 1) & 127) * 128 + (i & 127)], _mask[((j + 1) & 127) * 128 + ((i + 1) & 127)], f)
	return lerpf(a, b, g) / 255.0


## Metres inland of the mean line where the shore runs. Between fjords and islands it may be off; the land itself never is.
func shore(along: float) -> float:
	return -shape._bays.get_noise_1d(along) * 2600.0


## Height as drawn, for a place east and north. Below about three metres it is the rules' own.
func height(x_m: float, y_m: float, much := 1.0) -> float:
	var h := shape.height(x_m, y_m)
	if h < 3.0 or much <= 0.0:
		return h
	var l := _ledges.get_noise_2d(x_m, y_m)
	var step := lerpf(27.0, 15.0, dry)
	# Ledges: the slope gathers into faces with benches between them, strongly here and hardly there.
	var strong := clampf(0.55 + _ledges.get_noise_2d(y_m + 3000.0, x_m * 0.7) * 1.5, 0.0, 0.92) * smoothstep(3.0, 26.0, h) * much
	var t := h / step + l * 1.6
	var part := t - floorf(t)
	var stepped := (floorf(t) + smoothstep(0.52, 0.95, part) - l * 1.6) * step
	h = lerpf(h, stepped + step * 0.24, strong)
	var gully := _gullies.get_noise_2d(x_m, y_m)
	h += (gully * 0.5 - 0.1) * lerpf(17.0, 9.0, dry) * smoothstep(6.0, 80.0, h) * much
	return maxf(h, 2.4)


## Metres between the ground's corners along the shore.
func cell() -> float:
	return lerpf(30.0, 16.0, clampf(amount, 0.0, 1.0))


## Works out one stretch: the ground's mesh, the trees and the houses. out has "along"; the rest is filled in.
func work_out(out: Dictionary) -> void:
	var along: float = out.along
	var wide := cell()
	var offs := PackedFloat32Array()
	var r := FROM
	while r < TO:
		offs.append(r)
		r += lerpf(28.0, 9.0, smoothstep(-260.0, -60.0, r)) * (wide / 16.0) if r < 330.0 else minf(9.0 + (r - 330.0) * 0.045, 44.0) * (wide / 16.0)
	offs.append(TO)
	var rows := offs.size()
	var cols := int(HALF * 2.0 / wide) + 1
	var line := PackedFloat32Array()
	for i in cols:
		line.append(shore(along - HALF + i * wide))
	var points := PackedVector3Array()
	points.resize(cols * rows)
	for j in rows:
		var fade_in := 1.0 - smoothstep(TO - 500.0, TO - 40.0, offs[j])
		for i in cols:
			var a := (i * wide) - HALF
			var p := shape.place(along + a, line[i] + offs[j])
			points[j * cols + i] = Vector3(p.x, maxf(height(p.x, p.y, fade_in * (1.0 - smoothstep(HALF - 500.0, HALF - 40.0, absf(a)))), -12.0), -p.y)
	out.meshes = Coast.knit(points, cols, rows, 6)
	out.line = line
	_settle(out)
	_plant(out, points, cols, rows)


# --- Trees and scrub --------------------------------------------------------------

func _plant(out: Dictionary, points: PackedVector3Array, cols: int, rows: int) -> void:
	var rng := RandomNumberGenerator.new()
	var most := int(22000 * amount * (0.6 if amount < 0.4 else 1.0))
	var spots: Array[Transform3D] = []
	var kinds := PackedColorArray()
	var farms: Array[Vector4] = out.farms
	var top := minf(shape.snow_line * 0.85, 330.0)
	var chances := PackedFloat32Array()
	var total := 0.0
	# First how many each square should have, then as many as we can afford.
	for j in rows - 1:
		for i in cols - 1:
			var k := j * cols + i
			var p := points[k]
			var c := 0.0
			if p.y > 4.0 and points[k + cols].y > 4.0:
				var ex := points[k + 1] - p
				var ez := points[k + cols] - p
				var n := ex.cross(ez)
				var area := n.length()
				var up := absf(n.y) / maxf(area, 0.01)
				var m := mask(p.x, p.z)
				var here := 0.0
				if dry > 0.5:
					here = 0.013 * smoothstep(0.50, 0.75, up) * (0.25 + smoothstep(0.35, 0.6, m)) * (1.0 - smoothstep(150.0, 420.0, p.y))
				else:
					here = (0.012 * smoothstep(0.50, 0.58, m) + 0.0009) * smoothstep(0.55, 0.78, up) * (1.0 - smoothstep(top * 0.55, top, p.y)) * smoothstep(3.5, 12.0, p.y)
				for f in farms:
					var d := Vector2(p.x - f.x, p.z - f.y).length() / f.z
					if d < 1.0:
						here *= 0.12 + 0.6 * d * d
				# A tree half a mile up the hill counts for less than one by the water.
				c = here * minf(area, 1500.0) * (1.0 - 0.75 * smoothstep(300.0, 1500.0, (j * 1.0 / rows) * (TO - FROM)))
			chances.append(c)
			total += c
	var spare := minf(1.0, most / maxf(total, 1.0))
	for j in rows - 1:
		for i in cols - 1:
			var c := chances[j * (cols - 1) + i] * spare
			if c <= 0.0:
				continue
			var k := j * cols + i
			rng.seed = hash(Vector3i(int(points[k].x), int(points[k].z), _seed))      # the same trees whichever way we came
			var count := int(c + rng.randf())
			for q in count:
				var u := rng.randf()
				var v := rng.randf()
				var at := points[k].lerp(points[k + 1], u).lerp(points[k + cols].lerp(points[k + cols + 1], u), v)
				if at.y < 3.5:
					continue
				var kind := 0
				var tall := 8.0
				var luck := rng.randf()
				if dry > 0.5:
					var m := mask(at.x, at.z)
					if at.y > 9.0 and at.y < 200.0 and m > 0.58 and luck < 0.42:
						kind = 5                      # olives on the terraces
						tall = rng.randf_range(4.0, 6.5)
					elif luck > 0.988:
						kind = 7
						tall = rng.randf_range(8.0, 13.0)
					else:
						kind = 4
						tall = rng.randf_range(1.2, 2.2) + 2.6 * pow(rng.randf(), 3.0)
				else:
					var pine := smoothstep(0.55, 0.70, mask(at.x * 2.3 + 500.0, at.z * 2.3)) * (1.0 - smoothstep(top * 0.4, top * 0.7, at.y))
					if luck < pine:
						kind = 2 if rng.randf() < 0.7 else 3
						tall = rng.randf_range(9.0, 17.0)
					else:
						kind = rng.randi() % 2
						tall = rng.randf_range(5.0, 10.0) * lerpf(1.0, 0.55, clampf(at.y / top, 0.0, 1.0))
				spots.append(Transform3D(Basis.from_scale(Vector3.ONE * tall), at - Vector3(0, 0.03 * tall, 0)))
				kinds.append(Color(kind, rng.randf(), rng.randf(), at.y))
	for f in farms:
		rng.seed = hash(Vector2i(int(f.x), int(f.y)))
		for q in int((26 if dry > 0.5 else 16) * minf(amount, 1.0)):
			var to := Vector2.from_angle(rng.randf() * TAU) * f.z * rng.randf_range(0.1, 0.75)
			var y := height(f.x + to.x, -(f.y + to.y))
			if y < 4.5:
				continue
			var kind := (6 if rng.randf() < 0.55 else (5 if rng.randf() < 0.6 else 7)) if dry > 0.5 else rng.randi() % 2
			var tall := rng.randf_range(7.0, 12.0) if kind != 5 else 5.5
			spots.append(Transform3D(Basis.from_scale(Vector3.ONE * tall), Vector3(f.x + to.x, y - 0.2, f.y + to.y)))
			kinds.append(Color(kind, rng.randf(), rng.randf(), y))
	out.trees = spots
	out.kinds = kinds


# --- Houses -----------------------------------------------------------------------

## The gentle places by the water that have houses, and the headlands with a light. The same for everybody.
func _settle(out: Dictionary) -> void:
	var things := {}
	var farms: Array[Vector4] = []
	var first := int(floorf((out.along - HALF) / SLOT))
	for slot in range(first, first + int(HALF * 2.0 / SLOT) + 2):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([_seed, slot])
		var best := INF
		var where := Vector2.ZERO
		for i in 12:
			var a := (slot + rng.randf_range(0.1, 0.9)) * SLOT
			var s := _waterline(a)
			if s == INF:
				continue
			var near := shape.place(a, s + 40.0)
			var up := shape.place(a, s + 150.0)
			var steep := shape.height(up.x, up.y) + absf(shape.height(near.x, near.y) - 12.0)
			if steep < best and shape.height(up.x, up.y) > 3.0:
				best = steep
				where = Vector2(a, s)
		var lived_in := rng.randf() < 0.85 and best < 130.0
		if absf(where.x - out.along) < HALF - 350.0 and best < INF:
			if lived_in and farms.size() < MOST_FARMS:
				_village(rng, where, things, farms)
		if posmod(slot, 5) == 0:
			_light(slot, out.along, things)
	out.things = things
	out.farms = farms


## Where the water ends, looking inland from a little off the shore.
func _waterline(along: float) -> float:
	var from := shore(along) - 120.0
	for i in 40:
		var p := shape.place(along, from + i * 10.0)
		if shape.height(p.x, p.y) > 1.0:
			return from + i * 10.0
	return INF


func _stand(things: Dictionary, thing: Thing, along: float, inland: float, turn: float, size: float, paint: Color, sink := 0.0) -> bool:
	var p := shape.place(along, inland)
	var y := height(p.x, p.y)
	if thing != Thing.JETTY:
		if y < 1.6:
			return false
		# Not on a cliff: the ground may not fall or rise much across the house.
		var q := shape.place(along + 9.0, inland + 9.0)
		var s := shape.place(along - 9.0, inland - 9.0)
		if absf(height(q.x, q.y) - y) > 7.0 or absf(height(s.x, s.y) - y) > 7.0:
			return false
	else:
		y = 0.0
	# Models look out to sea along -x and stand with +z along the shore.
	var way := atan2(shape._in.y, shape._in.x) + turn
	if not things.has(thing):
		things[thing] = []
	(things[thing] as Array).append([Transform3D(Basis(Vector3.UP, way).scaled(Vector3.ONE * size), Vector3(p.x, y - sink, -p.y)), paint])
	return true


func _village(rng: RandomNumberGenerator, where: Vector2, things: Dictionary, farms: Array[Vector4]) -> void:
	var houses := rng.randi_range(10, 34)
	var reach := 90.0 + houses * 7.0
	var mid := shape.place(where.x, where.y + reach * 0.5)
	farms.append(Vector4(mid.x, -mid.y, reach * 1.5, 0.0))
	var taken: Array[Vector2] = []
	for i in houses * 5:
		if taken.size() >= houses:
			break
		var a := where.x + rng.randfn(0.0, reach * 0.55)
		var line := _waterline(a)
		if line == INF:
			continue
		var at := Vector2(a, line + 28.0 + absf(rng.randfn(0.0, reach * 0.45)))
		if taken.any(func(o: Vector2) -> bool: return o.distance_to(at) < (15.0 if dry > 0.5 else 24.0)):
			continue
		var turn := rng.randfn(0.0, 0.22) + (PI * 0.5 if rng.randf() < 0.35 else 0.0)
		var ok := false
		if dry > 0.5:
			var white: Color = Color(0.66, 0.63, 0.56, 0.0) if rng.randf() < 0.68 else [Color(0.55, 0.40, 0.24, 0.0), Color(0.58, 0.36, 0.27, 0.0), Color(0.50, 0.45, 0.36, 0.0)][rng.randi() % 3]
			ok = _stand(things, Thing.CUBE if rng.randf() < 0.45 else Thing.VILLA, at.x, at.y, turn, rng.randf_range(0.85, 1.2), white, 0.3)
		else:
			var paint: Color = [Color(0.60, 0.60, 0.57, 1.0), Color(0.60, 0.60, 0.57, 1.0), Color(0.24, 0.045, 0.030, 1.0), Color(0.44, 0.31, 0.11, 1.0), Color(0.24, 0.045, 0.030, 1.0)][rng.randi() % 5]
			ok = _stand(things, Thing.HOUSE, at.x, at.y, turn, rng.randf_range(0.85, 1.15), paint, 0.3)
		if ok:
			taken.append(at)
	for i in rng.randi_range(2, 5):
		var a := where.x + rng.randf_range(-0.7, 0.7) * reach
		var line := _waterline(a)
		if line == INF:
			continue
		if dry < 0.5:
			_stand(things, Thing.BOATHOUSE, a, line + 7.0, rng.randfn(0.0, 0.1), rng.randf_range(0.85, 1.1), Color(0.22, 0.040, 0.026, 1.0) if rng.randf() < 0.7 else Color(0.17, 0.145, 0.115, 1.0), 0.6)
		if i < 2:
			_stand(things, Thing.JETTY, a + 11.0, line + 2.0, 0.0, 1.0, Color(0.15, 0.125, 0.095, 1.0) if dry < 0.5 else Color(0.36, 0.32, 0.25, 0.0))
	if houses > 17:
		_stand(things, Thing.CAMPANILE if dry > 0.5 else Thing.CHURCH, where.x + rng.randf_range(-30, 30), where.y + reach * 0.55, 0.0, 1.0, Color(0.62, 0.55, 0.43, 0.0) if dry > 0.5 else Color(0.64, 0.64, 0.61, 1.0), 0.4)


## A lighthouse on the point that reaches farthest out. It is wartime: it shows no light.
func _light(slot: int, middle: float, things: Dictionary) -> void:
	var out := INF
	var at := 0.0
	for i in 24:
		var a := (slot + 0.1 + 0.8 * i / 23.0) * SLOT
		var s := _waterline(a)
		if s < out:
			out = s
			at = a
	if out < INF and absf(at - middle) < HALF - 350.0:
		_stand(things, Thing.LIGHTHOUSE, at, out + 26.0, 0.0, 1.0, Color(0.66, 0.65, 0.61, 0.0), 0.5)


# --- Models: plain solids with a colour at each corner ----------------------------

const OWN := Color(1, 1, 1, 1)             # the house's own paint
const GLASS := Color(0.03, 0.035, 0.04, 0.5)
const TRIM := Color(0.62, 0.62, 0.59, 0.0)
const SLATE := Color(0.060, 0.062, 0.070, 0.0)
const TILE := Color(0.34, 0.155, 0.080, 0.0)
const STONE := Color(0.17, 0.165, 0.155, 0.0)
const DARK := Color(0.035, 0.030, 0.026, 0.0)

static var _models := {}


static func model(thing: Thing) -> ArrayMesh:
	if _models.has(thing):
		return _models[thing]
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	match thing:
		Thing.HOUSE:
			_box(s, Vector3(-3.7, -4, -5.2), Vector3(3.7, 0.5, 5.2), STONE)
			_gable(s, 3.5, 5.0, 0.5, 5.4, 3.3, OWN, SLATE)
			for z: float in [-3.3, -1.1, 1.1, 3.3]:
				for x: float in [-3.5, 3.5]:
					_window(s, Vector3(x, 1.4, z), 0.95, 1.3)
					_window(s, Vector3(x, 3.9, z), 0.85, 1.05)
			_box(s, Vector3(-0.35, 7.2, -2.0), Vector3(0.35, 9.7, -1.2), STONE)
		Thing.BOATHOUSE:
			_box(s, Vector3(-5.0, -4, -2.9), Vector3(4.6, 0.3, 2.9), STONE)
			_gable_sea(s, 4.6, 2.7, 0.3, 2.9, 2.3, OWN, SLATE)
			_box(s, Vector3(-4.68, 0.3, -1.35), Vector3(-4.55, 2.7, 1.35), DARK)
			for x: float in [-9.0, -7.5, -6.0]:
				_box(s, Vector3(x, -1.2, -1.3), Vector3(x + 0.25, -0.1 + (x + 9.0) * 0.11, 1.3), Color(0.12, 0.10, 0.08, 0.0))
		Thing.CHURCH:
			_box(s, Vector3(-4.2, -4, -8.0), Vector3(4.2, 0.6, 8.0), STONE)
			_gable(s, 4.0, 7.8, 0.6, 6.0, 4.6, OWN, SLATE)
			for z: float in [-5.0, -1.8, 1.4, 4.6]:
				for x: float in [-4.0, 4.0]:
					_window(s, Vector3(x, 2.2, z), 1.0, 2.6)
			_box(s, Vector3(-1.9, 0, -11.4), Vector3(1.9, 13.0, -7.6), OWN)
			_spike(s, Vector3(0, 13.0, -9.5), 2.1, 9.5, SLATE, 4)
		Thing.CUBE:
			_box(s, Vector3(-3.6, -4, -4.6), Vector3(3.6, 3.6, 4.6), OWN)
			_box(s, Vector3(-3.7, 3.6, -4.7), Vector3(3.7, 3.95, 4.7), OWN)
			_box(s, Vector3(-0.6, 3.6, -4.4), Vector3(3.5, 6.6, 1.0), OWN)
			for z: float in [-2.8, 0.2, 3.0]:
				_window(s, Vector3(-3.6, 1.3, z), 0.8, 1.2)
				_window(s, Vector3(3.6, 1.3, z), 0.8, 1.2)
			_window(s, Vector3(-0.6, 4.6, -1.8), 0.8, 1.2)
		Thing.VILLA:
			_box(s, Vector3(-3.9, -4, -5.4), Vector3(3.9, 0.2, 5.4), STONE)
			_gable(s, 3.8, 5.3, 0.2, 6.0, 1.5, OWN, TILE)
			for z: float in [-3.9, -1.3, 1.3, 3.9]:
				for x: float in [-3.8, 3.8]:
					for y: float in [1.1, 3.9]:
						_window(s, Vector3(x, y, z), 0.8, 1.35, Color(0.055, 0.10, 0.075, 0.0))
		Thing.CAMPANILE:
			_box(s, Vector3(-4.6, -4, -7.0), Vector3(4.6, 0.4, 7.0), STONE)
			_gable(s, 4.4, 6.8, 0.4, 7.2, 2.4, OWN, TILE)
			_box(s, Vector3(-1.8, 0, 7.0), Vector3(1.8, 17.0, 10.6), OWN)
			for x: float in [-1.8, 1.8]:
				_window(s, Vector3(x, 13.4, 8.8), 1.3, 2.4, DARK)
			_spike(s, Vector3(0, 17.0, 8.8), 2.0, 3.2, TILE, 4)
		Thing.LIGHTHOUSE:
			_drum(s, [Vector2(3.0, -4), Vector2(3.0, 0.6), Vector2(2.6, 0.7), Vector2(1.9, 12.6), Vector2(2.6, 12.9), Vector2(2.6, 13.3)], OWN)
			_drum(s, [Vector2(1.35, 13.3), Vector2(1.35, 15.4)], GLASS)
			_drum(s, [Vector2(1.7, 15.4), Vector2(1.1, 16.3), Vector2(0.2, 16.9), Vector2(0.05, 17.8)], Color(0.24, 0.035, 0.025, 0.0))
			for y: float in [4.0, 8.2]:
				_box(s, Vector3(-2.75 + y * 0.05, y, -0.35), Vector3(-1.5, y + 1.1, 0.35), GLASS)
			_box(s, Vector3(3.0, -4, -4.0), Vector3(9.0, 0.4, 4.0), STONE)
			_gable(s, 2.8, 3.8, 0.4, 3.2, 2.2, OWN, Color(0.24, 0.05, 0.035, 0.0), 6.0)
			for z: float in [-2.2, 0.0, 2.2]:
				_window(s, Vector3(3.2, 1.3, z), 0.8, 1.2)
				_window(s, Vector3(8.8, 1.3, z), 0.8, 1.2)
		Thing.JETTY:
			_box(s, Vector3(-19.0, 1.0, -1.1), Vector3(6.0, 1.25, 1.1), OWN)
			for i in 8:
				for z: float in [-1.0, 1.0]:
					_box(s, Vector3(-18.6 + i * 3.0, -4, z - 0.13), Vector3(-18.34 + i * 3.0, 1.7 if i % 2 == 0 else 1.0, z + 0.13), DARK)
	s.index()
	_models[thing] = s.commit()
	return _models[thing]


static func _face(s: SurfaceTool, p: Array, c: Color) -> void:
	var n: Vector3 = ((p[1] as Vector3) - p[0]).cross((p[2] as Vector3) - p[0]).normalized()
	for i in range(1, p.size() - 1):
		for q: Vector3 in [p[0], p[i], p[i + 1]]:
			s.set_color(c)
			s.set_normal(n)
			s.add_vertex(q)


static func _box(s: SurfaceTool, a: Vector3, b: Vector3, c: Color) -> void:
	_face(s, [Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(a.x, b.y, a.z)], c)
	_face(s, [Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z)], c)
	_face(s, [Vector3(b.x, a.y, a.z), Vector3(a.x, a.y, a.z), Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z)], c)
	_face(s, [Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)], c)
	_face(s, [Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z)], c)


## Walls and a pitched roof with its ridge along z.
static func _gable(s: SurfaceTool, x: float, z: float, y0: float, tall: float, pitch: float, wall: Color, roof: Color, cx := 0.0) -> void:
	var y1 := y0 + tall
	for e: float in [-1.0, 1.0]:
		_face(s, [Vector3(cx + e * x, y0, -e * z), Vector3(cx + e * x, y1, -e * z), Vector3(cx + e * x, y1, e * z), Vector3(cx + e * x, y0, e * z)], wall)
		_face(s, [Vector3(cx - e * x, y0, e * z), Vector3(cx + e * x, y0, e * z), Vector3(cx + e * x, y1, e * z), Vector3(cx, y1 + pitch, e * z), Vector3(cx - e * x, y1, e * z)], wall)
		var eave := Vector3(e * (x + 0.45), y1 - 0.45 * pitch / x, z + 0.4)
		_face(s, [Vector3(cx + eave.x, eave.y, e * eave.z), Vector3(cx + eave.x, eave.y, -e * eave.z), Vector3(cx, y1 + pitch, -e * eave.z), Vector3(cx, y1 + pitch, e * eave.z)], roof)


## The same with a gable end to the sea.
static func _gable_sea(s: SurfaceTool, x: float, z: float, y0: float, tall: float, pitch: float, wall: Color, roof: Color) -> void:
	var y1 := y0 + tall
	for e: float in [-1.0, 1.0]:
		_face(s, [Vector3(-e * x, y0, e * z), Vector3(e * x, y0, e * z), Vector3(e * x, y1, e * z), Vector3(-e * x, y1, e * z)], wall)
		_face(s, [Vector3(e * x, y0, e * z), Vector3(e * x, y0, -e * z), Vector3(e * x, y1, -e * z), Vector3(e * x, y1 + pitch, 0), Vector3(e * x, y1, e * z)], wall)
		_face(s, [Vector3(-e * (x + 0.4), y1 - 0.2, e * (z + 0.3)), Vector3(e * (x + 0.4), y1 - 0.2, e * (z + 0.3)), Vector3(e * (x + 0.4), y1 + pitch, 0), Vector3(-e * (x + 0.4), y1 + pitch, 0)], roof)


## A window in a wall that faces along x, with its frame.
static func _window(s: SurfaceTool, at: Vector3, wide: float, tall: float, pane := GLASS) -> void:
	var e := signf(at.x)
	_box(s, at + Vector3(-0.05, -0.14, -wide * 0.5 - 0.14), at + Vector3(0.05, tall + 0.14, wide * 0.5 + 0.14), TRIM)
	_box(s, at + Vector3(-0.04 + e * 0.05, 0, -wide * 0.5), at + Vector3(0.04 + e * 0.05, tall, wide * 0.5), pane)


static func _spike(s: SurfaceTool, at: Vector3, r: float, tall: float, c: Color, sides: int) -> void:
	for i in sides:
		var a := TAU * (i + 0.5) / sides
		var b := TAU * (i + 1.5) / sides
		var k := r * sqrt(2.0) if sides == 4 else r
		_face(s, [at + Vector3(cos(b) * k, 0, sin(b) * k), at + Vector3(cos(a) * k, 0, sin(a) * k), at + Vector3(0, tall, 0)], c)


static func _drum(s: SurfaceTool, profile: Array, c: Color) -> void:
	for j in profile.size() - 1:
		var p: Vector2 = profile[j]
		var q: Vector2 = profile[j + 1]
		for i in 16:
			var a := TAU * i / 16.0
			var b := TAU * (i + 1) / 16.0
			_face(s, [Vector3(cos(b) * p.x, p.y, sin(b) * p.x), Vector3(cos(a) * p.x, p.y, sin(a) * p.x), Vector3(cos(a) * q.x, q.y, sin(a) * q.x), Vector3(cos(b) * q.x, q.y, sin(b) * q.x)], c)
