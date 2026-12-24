class_name ChartPlate
extends Control
## The patrol area drawn as an engraved chart at night: land, soundings, compass rose and the track.
## Coastline and route come from help/content/charts.json.

var scenario: Dictionary = {}


func _draw() -> void:
	var chart := Library.chart(scenario.get("chart", "sicily_channel"))
	if chart.is_empty():
		return
	var ink := VTheme.colour("info", 0.55)
	var faint := VTheme.colour("info", 0.16)
	var land := Color("26302c")
	var b: Array = chart.bounds  # west, south, east, north
	var mid_lat := deg_to_rad((b[1] + b[3]) * 0.5)
	var span := Vector2((b[2] - b[0]) * cos(mid_lat), b[3] - b[1])
	var zoom := maxf(size.x / span.x, size.y / span.y)
	var origin := size * 0.5 - span * zoom * 0.5
	var place := func(lon: float, lat: float) -> Vector2:
		return origin + Vector2((lon - b[0]) * cos(mid_lat), b[3] - lat) * zoom
	draw_rect(Rect2(Vector2.ZERO, size), Color("0d1a20"))
	var step: float = chart.get("grid", 1.0)
	var lon: float = ceilf(b[0] / step) * step
	while lon < b[2]:
		var x: float = place.call(lon, b[1]).x
		draw_line(Vector2(x, 0), Vector2(x, size.y), faint, 1.0)
		lon += step
	var lat: float = ceilf(b[1] / step) * step
	while lat < b[3]:
		var y: float = place.call(b[0], lat).y
		draw_line(Vector2(0, y), Vector2(size.x, y), faint, 1.0)
		lat += step
	for coast: Array in chart.land:
		var points := PackedVector2Array()
		for p: Array in coast:
			points.append(place.call(p[0], p[1]))
		# Water lines along the shore, as engravers drew them, fading out to sea
		for ring in 4:
			for shore in Geometry2D.offset_polygon(points, 6.0 + ring * 7.0, Geometry2D.JOIN_ROUND):
				shore.append(shore[0])
				draw_polyline(shore, Color(ink, 0.30 - 0.065 * ring), 1.2, true)
		# Growing by a hair cleans up points that touch, which would stop the shape being filled
		for piece in Geometry2D.offset_polygon(points, 0.4):
			if not Geometry2D.is_polygon_clockwise(piece):
				draw_colored_polygon(piece, land)
			piece.append(piece[0])
			draw_polyline(piece, ink, 1.6, true)
	var small := VTheme.font("book_italic")
	for sounding: Array in chart.get("soundings", []):
		draw_string(small, place.call(sounding[0], sounding[1]), str(int(sounding[2])), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(ink, 0.55))
	for town: Array in chart.get("places", []):
		var at: Vector2 = place.call(town[0], town[1])
		draw_circle(at, 3.0, ink)
		draw_string(small, at + Vector2(9, 6), town[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, VTheme.colour("bone", 0.75))
	for sea: Array in chart.get("seas", []):
		draw_string(VTheme.font("book_italic"), place.call(sea[0], sea[1]), sea[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(ink, 0.6))
	var route: Array = chart.get("route", [])
	var brass := VTheme.colour("brass", 0.9)
	for i in route.size() - 1:
		draw_dashed_line(place.call(route[i][0], route[i][1]), place.call(route[i + 1][0], route[i + 1][1]), brass, 2.5, 13.0, true, true)
	if not route.is_empty():
		var goal: Vector2 = place.call(route[-1][0], route[-1][1])
		draw_arc(goal, 34.0, 0, TAU, 48, brass, 2.0, true)
		draw_string(VTheme.font("sans_medium"), goal + Vector2(44, 7), "Patrol area", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, brass)
	_rose(size * Vector2(0.86, 0.72), minf(118.0, size.x * 0.11), Color(ink, 0.5))


func _rose(at: Vector2, radius: float, ink: Color) -> void:
	draw_arc(at, radius, 0, TAU, 96, ink, 1.4, true)
	draw_arc(at, radius * 0.88, 0, TAU, 96, ink, 1.0, true)
	for i in 72:
		var dir := Vector2.UP.rotated(TAU * i / 72.0)
		draw_line(at + dir * radius, at + dir * radius * (0.80 if i % 18 == 0 else (0.88 if i % 6 == 0 else 0.94)), ink, 1.0, true)
	for i in 4:
		var tip := Vector2.UP.rotated(PI * 0.5 * i)
		draw_colored_polygon([at + tip * radius * 0.72, at + tip.rotated(PI * 0.25) * radius * 0.13, at], ink)
		draw_polyline([at + tip * radius * 0.72, at + tip.rotated(-PI * 0.25) * radius * 0.13, at], ink, 1.0, true)
	draw_string(VTheme.font("book"), at + Vector2(-9, -radius - 10), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ink)
