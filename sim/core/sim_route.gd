class_name SimRoute
extends SimObject
## The route the crew has laid on the chart. The helmsman steers along it when told to, and does
## nothing else: speed and depth stay the crew's business.

const MOST := 12             ## points on one route
const NEAR_M := 60.0         ## how close a finger must be to mean that point

var points: Array = []       ## [x, y] still ahead
var following := false


func set_points(flat: Array) -> void:
	points = []
	for i in range(0, flat.size() - 1, 2):
		points.append([float(flat[i]), float(flat[i + 1])])
	if points.is_empty():
		following = false


## The point lying there, or -1. By place and not by number, because others change the route at the same time.
func point_at(x: float, y: float) -> int:
	var found := -1
	var nearest := NEAR_M
	for i in points.size():
		var off := Vector2(points[i][0] - x, points[i][1] - y).length()
		if off <= nearest:
			nearest = off
			found = i
	return found


func remove(index: int) -> void:
	points.remove_at(index)
	if points.is_empty():
		following = false


func step_second(w: SimWorld) -> void:
	if not following or points.is_empty():
		return
	var boat := w.boat
	if w.distance_to_point(points[0][0], points[0][1]) < boat.turning_radius() * 0.6:
		points.pop_front()
		if points.is_empty():
			following = false
			w.raise("waypoint_reached", "notice", "At the last point of our route.", {"last": true})
			return
		w.raise("waypoint_reached", "notice", "At the turning point. New course %03d." % (roundi(_course(w)) % 360), {"last": false})
	boat.auto_helm = true
	boat.heading_order = _course(w)


func _course(w: SimWorld) -> float:
	return w.bearing_to_point(points[0][0], points[0][1])


func snapshot() -> Dictionary:
	return {"points": points.duplicate(true), "following": following}
