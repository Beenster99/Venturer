class_name CoastShape
extends RefCounted
## Where the land is: a shoreline across the patrol area with skerries before it, fjords through it and mountains behind.
## Built from numbers alone. SimTerrain runs boats aground on it and the world draws it.

var distance := 20000.0       ## from the patrol area's zero point to the mean shoreline, metres
var bearing_deg := 110.0      ## which way the land lies
var snow_line := 420.0
var skerries := 1.0           ## how thickly small islands lie off the shore, 0 for a clean coast
var fjords := 1.0             ## how deeply inlets cut into the land, 0 for none
var _in := Vector2.RIGHT
var _along := Vector2.UP
var _bays := FastNoiseLite.new()
var _hills := FastNoiseLite.new()
var _fjords := FastNoiseLite.new()
var _isles := FastNoiseLite.new()


## coast = {"distance_m", "bearing_deg", "snow_line_m", "skerries", "fjords"}
func _init(coast: Dictionary, patrol_seed: int) -> void:
	var seed_value := SimTerrain.land_seed(patrol_seed)
	distance = coast.get("distance_m", 20000.0)
	bearing_deg = coast.get("bearing_deg", 110.0)
	snow_line = coast.get("snow_line_m", 420.0)
	skerries = coast.get("skerries", 1.0)
	fjords = coast.get("fjords", 1.0)
	var b := deg_to_rad(bearing_deg)
	_in = Vector2(sin(b), cos(b))
	_along = Vector2(_in.y, -_in.x)
	for n: Array in [[_bays, 1.0 / 9000.0, 3], [_hills, 1.0 / 5200.0, 5], [_fjords, 1.0 / 15000.0, 2], [_isles, 1.0 / 1100.0, 3]]:
		var noise: FastNoiseLite = n[0]
		noise.seed = (seed_value + int(n[2]) * 131) & 0x7fffffff
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = n[1]
		noise.fractal_octaves = n[2]
	_hills.fractal_type = FastNoiseLite.FRACTAL_RIDGED


## The point a distance along the coast and a distance inland of the mean shoreline: east, north.
func place(along: float, inland: float) -> Vector2:
	return _in * (distance + inland) + _along * along


## How far along the coast a point lies, as place() counts it.
func along(x_m: float, y_m: float) -> float:
	return Vector2(x_m, y_m).dot(_along)


## Metres above the sea; negative under it.
func height(x_m: float, y_m: float) -> float:
	var p := Vector2(x_m, y_m)
	var s := p.dot(_in) - distance
	var a := p.dot(_along)
	var land := s + _bays.get_noise_1d(a) * 2600.0
	if s < -7000.0:
		return land * 0.03
	# Fjords wander inland as narrow deep cuts.
	var cut := smoothstep(0.02, 0.17, absf(_fjords.get_noise_2d(a, s * 0.35)))
	cut = lerpf(1.0, cut, fjords)
	var ridge := _hills.get_noise_2d(x_m, y_m) * 0.5 + 0.5
	var h := land * 0.03
	if land > 0.0:
		h = (1.0 - exp(-land / 1900.0)) * (150.0 + 1150.0 * pow(ridge, 1.6)) * smoothstep(0.0, 1.0, cut) - (1.0 - cut) * 30.0 + 2.0
	# Low bare rocks strewn off the shore, each on a foot that shelves away under the water, and none far out.
	var isle := _isles.get_noise_2d(x_m, y_m) - 0.20 - 0.45 * (1.0 - skerries) - 0.16 * smoothstep(-1200.0, -4000.0, land)
	var near := smoothstep(-4600.0, -3000.0, land)
	if land < 900.0 and isle > 0.0:
		h = maxf(h, lerpf(minf(h, 0.0), 55.0 * (1.0 - exp(-isle * 6.0)), near))
	elif h < 0.0 and isle > -0.32:
		h *= 1.0 - smoothstep(-0.32, 0.0, isle) * near
	return h
