class_name SimTerrain
extends RefCounted
## The seabed: depth, what it is made of, and what lies on it. Built from scenario and seed alone,
## so every machine makes the same one. The rules ground the boat on it and the world draws it.

const CELL_M := 900.0
const LAND_BITS := 20

var _base := 180.0
var _slope := Vector2.ZERO
var _relief := 40.0
var _least := 14.0
var _shape := FastNoiseLite.new()
var _patches := FastNoiseLite.new()
var _seed := 0
var _coast: CoastShape        ## null where there is only open sea


static func create(scenario_id: String, seed_value: int) -> SimTerrain:
	return SimTerrain.new(SimData.scenario(scenario_id).get("seabed", {}), seed_value)


## A campaign goes back to the same coast again and again. Its patrols have a large seed: the land's own number, then
## LAND_BITS that tell one patrol from the next.
static func land_seed(seed_value: int) -> int:
	return seed_value >> LAND_BITS if seed_value >= 1 << (LAND_BITS * 2) else seed_value


static func seed_for(place: Array, patrol: int) -> int:
	return ((hash(place) & 0x3fffffff | 0x40000000) << LAND_BITS) + patrol


func _init(seabed: Dictionary = {}, patrol_seed: int = 0) -> void:
	var seed_value := land_seed(patrol_seed)
	_seed = seed_value
	_base = seabed.get("depth_m", 180.0)
	_relief = seabed.get("relief_m", 40.0)
	_least = seabed.get("least_m", 14.0)
	var towards: float = deg_to_rad(seabed.get("shoals_towards_deg", 180.0))
	_slope = Vector2(sin(towards), cos(towards)) * float(seabed.get("slope_m_per_km", 0.0)) / 1000.0
	_shape.seed = seed_value & 0x7fffffff
	_shape.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_shape.frequency = 1.0 / 2600.0
	_shape.fractal_octaves = 5
	_shape.fractal_gain = 0.42
	_patches.seed = (seed_value + 977) & 0x7fffffff
	_patches.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_patches.frequency = 1.0 / 700.0
	_patches.fractal_octaves = 3
	if seabed.has("coast"):
		_coast = CoastShape.new(seabed.coast, patrol_seed)


func depth_m(x_m: float, y_m: float) -> float:
	var depth := _base - x_m * _slope.x - y_m * _slope.y + _shape.get_noise_2d(x_m, y_m) * _relief
	depth = maxf(depth, _least)
	return depth if _coast == null else clampf(-_coast.height(x_m, y_m), 0.0, depth)


func coast() -> CoastShape:
	return _coast


func has_coast() -> bool:
	return _coast != null


## Height of the land above the sea, 0 over water.
func land_m(x_m: float, y_m: float) -> float:
	return 0.0 if _coast == null else maxf(0.0, _coast.height(x_m, y_m))


func kind(x_m: float, y_m: float) -> String:
	var patch := _patches.get_noise_2d(x_m, y_m)
	var depth := depth_m(x_m, y_m)
	if patch > 0.28:
		return "rock"
	if depth < 38.0 and patch < -0.12:
		return "weed"
	if depth > 110.0 or patch < -0.2:
		return "mud"
	return "sand"


## Wrecks, boulder fields and ridges whose centres lie inside `rect` (metres east, metres north).
func features(rect: Rect2) -> Array:
	var found: Array = []
	var first := Vector2i((rect.position / CELL_M).floor())
	var last := Vector2i((rect.end / CELL_M).floor())
	var rng := RandomNumberGenerator.new()
	for cx in range(first.x, last.x + 1):
		for cy in range(first.y, last.y + 1):
			rng.seed = hash([_seed, cx, cy])
			if rng.randf() > 0.55:
				continue
			var x := (cx + rng.randf()) * CELL_M
			var y := (cy + rng.randf()) * CELL_M
			var roll := rng.randf()
			var turn := rng.randf() * 360.0
			var kind_name := "wreck" if roll < 0.07 else ("ridge" if roll < 0.4 else "boulders")
			var size := rng.randf_range(35.0, 115.0) if kind_name == "wreck" else (rng.randf_range(80.0, 260.0) if kind_name == "ridge" else rng.randf_range(6.0, 40.0))
			if rect.has_point(Vector2(x, y)) and (_coast == null or depth_m(x, y) > 12.0):
				found.append({"id": "%s_%d_%d" % [kind_name, cx, cy], "kind": kind_name, "x_m": x, "y_m": y, "heading_deg": turn, "size_m": size})
	return found
