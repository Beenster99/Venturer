class_name SimUnits
extends RefCounted
## Unit conversions and compass arithmetic shared by the rules and the interface.

const KN_TO_MPS := 0.514444
const M_TO_FT := 3.28084
const M_TO_YD := 1.09361
const M_PER_NM := 1852.0


static func feet(metres: float) -> float:
	return metres * M_TO_FT


static func yards(metres: float) -> float:
	return metres * M_TO_YD


static func nautical_miles(metres: float) -> float:
	return metres / M_PER_NM


static func wrap360(deg: float) -> float:
	return fposmod(deg, 360.0)


static func wrap180(deg: float) -> float:
	return fposmod(deg + 180.0, 360.0) - 180.0


## True bearing of an offset given as metres east and metres north.
static func bearing(east: float, north: float) -> float:
	return fposmod(rad_to_deg(atan2(east, north)), 360.0)


## Error function, for turning an aiming error into a chance of hitting.
static func erf(x: float) -> float:
	var t := 1.0 / (1.0 + 0.3275911 * absf(x))
	var y := 1.0 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * exp(-x * x)
	return y if x >= 0.0 else -y
