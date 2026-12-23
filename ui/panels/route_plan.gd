class_name RoutePlan
extends RefCounted
## What a planned route would cost, worked out from the same figures the simulation uses for the boat.
## It only answers "what if": it never chooses a route or judges one.

const SPEEDS := ["silent", "slow", "half", "full"]
const MILE := 1852.0

var _boat := SimBoat.new()


func _init(boat_id: String) -> void:
	_boat.setup(boat_id)


func speed(order: String, dived: bool) -> float:
	return _boat.spec().speeds["submerged" if dived else "surfaced"][order]


## One entry for each leg: {course_deg, metres, hours, battery, battery_left, fuel, air_left}. hours, battery_left and
## air_left count from now to the end of that leg. battery is the share the leg takes, below zero when it charges.
func legs(from: Vector2, points: Array, order: String, dived: bool, battery: float, air: float) -> Array:
	var out: Array = []
	var knots := speed(order, dived)
	var spec := _boat.spec()
	var hours := 0.0
	for point: Vector2 in points:
		var away := point - from
		var time := away.length() / MILE / maxf(knots, 0.1)
		var before := battery
		if dived:
			battery -= _boat.battery_drain(knots) * time
			air -= time / float(spec.air_endurance_h)
		else:
			# The engines charge more slowly as the battery fills
			for i in 24:
				battery = minf(1.0, battery + 0.35 * minf(1.0, (1.05 - battery) * 3.0) / float(spec.battery.charge_hours) * time / 24.0)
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
