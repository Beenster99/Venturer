class_name RoutePlan
extends RefCounted
## What a planned route would cost, worked out from the same figures the simulation uses for the boat.
## It only answers "what if": it never chooses a route or judges one.

const SPEEDS := ["stop", "silent", "slow", "half", "full"]
const MODES := {"motor": "Dived", "diesel": "Surfaced", "diesel_charge": "Surfaced, charging"}
const CHARGE_SHARE := {"diesel": 0.35, "diesel_charge": 1.0}   ## How much of the engines goes to the battery
const MILE := 1852.0

var _boat := SimBoat.new()


func _init(boat_id: String) -> void:
	_boat.setup(boat_id)


func speed(order: String, mode: String) -> float:
	return _boat.speed_in(order, mode)


## One entry for each leg: {course_deg, metres, hours, battery, battery_left, fuel, air_left}. hours, battery_left and
## air_left count from now to the end of that leg. battery is the share the leg takes, below zero when it charges.
## `knots` is the speed she really makes, where it is known better than from the order.
func legs(from: Vector2, points: Array, order: String, mode: String, battery: float, air: float, knots := NAN) -> Array:
	var out: Array = []
	if is_nan(knots):
		knots = speed(order, mode)
	var dived := mode == "motor"
	var hours := 0.0
	for point: Vector2 in points:
		var away := point - from
		var time := away.length() / MILE / maxf(knots, 0.1)
		var before := battery
		if dived:
			battery -= _boat.battery_drain(knots) * time
			air -= time / float(_boat.spec().air_endurance_h)
		else:
			# The engines charge more slowly as the battery fills
			for i in 24:
				battery = minf(1.0, battery + _boat.charge_rate(CHARGE_SHARE[mode], battery) * time / 24.0)
			air = 1.0
		hours += time
		out.append({"course_deg": fposmod(rad_to_deg(atan2(away.x, away.y)), 360.0), "metres": away.length(), "hours": hours,
			"battery": before - battery, "battery_left": battery, "fuel": 0.0 if dived else _boat.fuel_drain(knots) * time, "air_left": air})
		from = point
	return out


## The least water anywhere along the route, in metres.
static func shallowest(terrain: SimTerrain, from: Vector2, points: Array) -> float:
	var least := INF
	for point: Vector2 in points:
		var steps := clampi(ceili(from.distance_to(point) / 150.0), 1, 200)
		for i in steps + 1:
			var at := from.lerp(point, float(i) / steps)
			least = minf(least, terrain.depth_m(at.x, at.y))
		from = point
	return least
