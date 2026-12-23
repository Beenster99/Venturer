class_name HandbookFigure
extends Control
## Line drawings for the handbook, in the manner of an engraved wartime manual. Curves are plotted
## from the simulation's data for the boat you are in.

var what := ""
var _ink: Color
var _soft: Color
var _red: Color
var _font: Font
var _italic: Font
var _fs: int


func _init(id: String) -> void:
	what = id
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_horizontal = SIZE_EXPAND_FILL
	custom_minimum_size.y = {"profile": 230, "endurance": 300, "noise": 300, "depth": 330, "firing": 380, "layer": 280, "hunt": 380, "relative": 320, "angle": 260, "track": 340, "watch": 0}.get(id.get_slice(":", 0), 250)


## Figures keep their shape on very wide screens.
func _width() -> float:
	return minf(size.x, 980.0)


func _draw() -> void:
	_ink = VTheme.colour("ink")
	_soft = VTheme.colour("ink_soft")
	_red = VTheme.colour("ink_red")
	_font = VTheme.font("sans_medium")
	_italic = VTheme.font("book_italic")
	_fs = VTheme.size(17)
	match what.get_slice(":", 0):
		"profile": _profile()
		"endurance": _endurance()
		"noise": _noise()
		"depth": _depth()
		"firing": _firing()
		"layer": _layer()
		"hunt": _hunt()
		"relative": _relative()
		"angle": _angle()
		"track": _track(what.get_slice(":", 1))


# --- Pieces -------------------------------------------------------------------------------------

func _line(a: Vector2, b: Vector2, c := _ink, w := 1.5) -> void:
	draw_line(a, b, c, w, true)


func _write(at: Vector2, text: String, c := _ink, align := 0, f: Font = null, fs := 0) -> void:
	f = _font if f == null else f
	fs = _fs if fs == 0 else fs
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, at - Vector2(w * align * 0.5, -fs * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


func _arrow(a: Vector2, b: Vector2, c := _ink, w := 2.0) -> void:
	var dir := (b - a).normalized()
	_line(a, b - dir * 8, c, w)
	draw_colored_polygon([b, b - dir * 13 + dir.orthogonal() * 5, b - dir * 13 - dir.orthogonal() * 5], c)


func _dash(a: Vector2, b: Vector2, c := _soft, w := 1.3) -> void:
	draw_dashed_line(a, b, c, w, 7.0, true, true)


func _hatch(area: Rect2, c: Color, gap := 7.0) -> void:
	var x := area.position.x - area.size.y
	while x < area.end.x:
		var a := Vector2(x, area.end.y)
		var b := Vector2(x + area.size.y, area.position.y)
		if a.x < area.position.x: a = Vector2(area.position.x, area.end.y - (area.position.x - x))
		if b.x > area.end.x: b = Vector2(area.end.x, area.position.y + (b.x - area.end.x))
		draw_line(a, b, c, 1.0, true)
		x += gap


## A hull seen from above, bow towards `dir`.
func _hull(at: Vector2, dir: Vector2, length: float, beam: float, fill: Color) -> void:
	var side := dir.orthogonal()
	var points := PackedVector2Array()
	for p: Array in [[0.5, 0.0], [0.36, 0.34], [0.15, 0.5], [-0.3, 0.48], [-0.46, 0.3], [-0.5, 0.0], [-0.46, -0.3], [-0.3, -0.48], [0.15, -0.5], [0.36, -0.34]]:
		points.append(at + dir * length * p[0] + side * beam * p[1])
	draw_colored_polygon(points, fill)
	points.append(points[0])
	draw_polyline(points, _ink, 1.5, true)


func _axes(plot: Rect2, x_label: String, y_label: String) -> void:
	_line(plot.position, Vector2(plot.position.x, plot.end.y))
	_line(Vector2(plot.position.x, plot.end.y), plot.end)
	_write(Vector2(plot.get_center().x, plot.end.y + 42), x_label, _soft, 1, _italic)
	_write(plot.position + Vector2(-4, -26), y_label, _soft, 0, _italic)


func _boat() -> Dictionary:
	return Library.boat(HandbookPages.boat_id())


# --- Drawings -----------------------------------------------------------------------------------

## Side view of the boat with her main spaces, to the proportions in the data.
func _profile() -> void:
	var b := _boat()
	var length := minf(_width() - 40.0, 980.0)
	var left := (_width() - length) * 0.5
	var scale := length / float(b.get("length_m", 84.0))
	var water := size.y * 0.47
	var at := func(x: float, y: float) -> Vector2: return Vector2(left + x * length, water - y * scale)
	# x runs bow (0) to stern (1); y is metres above the surfaced waterline
	var hull := PackedVector2Array()
	for p: Array in [[0.0, 3.4], [0.02, 3.9], [0.10, 3.5], [0.30, 2.4], [0.60, 2.1], [0.82, 1.6], [0.95, 0.7], [1.0, 0.0], [0.985, -1.0], [0.93, -2.2], [0.84, -3.8], [0.70, -4.4], [0.25, -4.5], [0.10, -3.9], [0.035, -1.8], [0.0, 1.8]]:
		hull.append(at.call(p[0], p[1]))
	draw_colored_polygon(hull, Color(_ink, 0.10))
	# Pressure hull: the space people live in
	var inner := PackedVector2Array()
	for p: Array in [[0.10, 0.8], [0.18, 1.3], [0.62, 1.3], [0.86, 0.5], [0.92, -0.9], [0.86, -2.0], [0.66, -3.4], [0.20, -3.4], [0.10, -2.2]]:
		inner.append(at.call(p[0], p[1]))
	draw_colored_polygon(inner, Color(_ink, 0.10))
	inner.append(inner[0])
	draw_polyline(inner, _soft, 1.2, true)
	# Bridge, periscope standards, gun
	var tower := PackedVector2Array()
	for p: Array in [[0.355, 2.3], [0.365, 5.0], [0.395, 6.6], [0.455, 6.6], [0.462, 4.6], [0.505, 4.3], [0.512, 2.2]]:
		tower.append(at.call(p[0], p[1]))
	draw_colored_polygon(tower, Color(_ink, 0.22))
	draw_polyline(tower, _ink, 1.6, true)
	for x: float in [0.425, 0.442]:
		_line(at.call(x, 6.6), at.call(x, 10.4), _ink, 2.6)
	_line(at.call(0.315, 2.4), at.call(0.315, 4.0), _ink, 4.0)
	_line(at.call(0.325, 4.2), at.call(0.262, 4.7), _ink, 2.6)
	_line(at.call(0.02, 3.9), at.call(0.40, 6.6), Color(_soft, 0.6), 1.0)
	# Tubes, planes, rudder, screw
	for y: float in [-0.2, -1.2, -2.2]:
		_line(at.call(0.035, y), at.call(0.135, y), _ink, 2.2)
	draw_colored_polygon([at.call(0.075, 2.6), at.call(0.125, 2.6), at.call(0.12, 2.2), at.call(0.08, 2.2)], _ink)
	draw_colored_polygon([at.call(0.915, -1.8), at.call(0.965, -1.9), at.call(0.96, -2.3), at.call(0.92, -2.3)], _ink)
	draw_colored_polygon([at.call(0.955, -0.2), at.call(0.995, -0.2), at.call(0.99, -3.4), at.call(0.96, -3.4)], Color(_ink, 0.75))
	_line(at.call(0.945, -1.0), at.call(0.945, -4.2), _ink, 3.0)
	hull.append(hull[0])
	draw_polyline(hull, _ink, 2.0, true)
	for x: float in [0.145, 0.25, 0.375, 0.495, 0.635, 0.76]:
		_line(at.call(x, 1.0), at.call(x, -3.2), _soft, 1.3)
	var wave := PackedVector2Array()
	for i in 121:
		wave.append(Vector2(left - 18 + (length + 36) * i / 120.0, water + sin(i * 0.9) * 1.6))
	draw_polyline(wave, Color(VTheme.colour("info").darkened(0.35), 0.9), 1.6, true)
	var i := 0
	for part: Array in [[0.09, "Tubes"], [0.197, "Torpedo stowage"], [0.312, "Crew spaces"], [0.435, "Control room"], [0.565, "Engine room"], [0.70, "Motor room"], [0.85, "After ends"]]:
		var from: Vector2 = at.call(part[0], -3.0)
		var drop := 30.0 if i % 2 == 0 else 58.0
		var to := Vector2(from.x, at.call(0.0, -4.5).y + drop)
		_line(from, to - Vector2(0, 12), _soft, 1.0)
		draw_circle(from, 2.5, _soft, true, -1, true)
		_write(to, part[1], _ink, 1)
		i += 1


func _endurance_points() -> PackedVector2Array:
	# Same shape the simulation uses: a fixed load plus a power of speed, through the two known points.
	var e: Array = _boat().get("battery", {}).get("endurance", [[2.5, 48], [9.0, 1.0]])
	var n := log(float(e[0][1]) / float(e[1][1])) / log(float(e[1][0]) / float(e[0][0]))
	var out := PackedVector2Array()
	for i in 61:
		var kn := lerpf(1.5, float(e[1][0]), i / 60.0)
		out.append(Vector2(kn, minf(float(e[1][1]) * pow(float(e[1][0]) / kn, n), 48.0)))
	return out


func _endurance() -> void:
	var plot := Rect2(64, 44, _width() - 130, size.y - 104)
	_axes(plot, "Speed under water, knots", "Hours until the battery is flat")
	var top := float(_boat().get("speeds", {}).get("submerged", {}).get("full", 9.0))
	var place := func(kn: float, h: float) -> Vector2: return Vector2(plot.position.x + plot.size.x * kn / (top + 0.5), plot.end.y - plot.size.y * minf(h, 48.0) / 48.0)
	for h: int in [12, 24, 36, 48]:
		_line(place.call(0, h), place.call(top + 0.5, h), Color(_soft, 0.25), 1.0)
		_write(place.call(0, h) - Vector2(12, 0), str(h), _soft, 2)
	for kn in range(1, int(top) + 1):
		_line(place.call(kn, 0), place.call(kn, 0) + Vector2(0, 6), _soft)
		_write(place.call(kn, 0) + Vector2(0, 19), str(kn), _soft, 1)
	var line := PackedVector2Array()
	for p in _endurance_points():
		line.append(place.call(p.x, p.y))
	draw_polyline(line, _ink, 3.0, true)
	var speeds: Dictionary = _boat().get("speeds", {}).get("submerged", {})
	for pair: Array in [["silent", "Silent"], ["slow", "Slow"], ["half", "Half"], ["full", "Full"]]:
		var kn := float(speeds.get(pair[0], 2))
		var best := 999.0
		var hours := 0.0
		for p in _endurance_points():
			if absf(p.x - kn) < best:
				best = absf(p.x - kn)
				hours = p.y
		var dot: Vector2 = place.call(kn, hours)
		draw_circle(dot, 6.0, _red, true, -1, true)
		_write(dot + (Vector2(44, 4) if pair[0] == "silent" else Vector2(12, -16)), "%s, %s" % [pair[1], Units.hours(hours)], _red, 2 if pair[0] == "full" else 0)


func _noise() -> void:
	var b := _boat()
	var n: Dictionary = b.get("noise", {})
	var top := float(b.get("speeds", {}).get("submerged", {}).get("full", 9.0))
	var plot := Rect2(118, 34, _width() - 190, size.y - 94)
	_axes(plot, "Speed under water, knots", "")
	var level := func(db: float) -> float: return clampf((db - 102.0) / 22.0, 0.0, 1.0)
	var place := func(kn: float, l: float) -> Vector2: return Vector2(plot.position.x + plot.size.x * kn / (top + 0.5), plot.end.y - plot.size.y * l)
	for band: Array in [[0.08, "Silent"], [0.32, "Quiet"], [0.6, "Noticeable"], [0.9, "Loud"]]:
		_write(place.call(0, band[0]) - Vector2(12, 0), band[1], _soft, 2, _italic)
		_line(place.call(0, band[0]), place.call(top + 0.5, band[0]), Color(_soft, 0.2), 1.0)
	for kn in range(1, int(top) + 1):
		_line(place.call(kn, 0), place.call(kn, 0) + Vector2(0, 6), _soft)
		_write(place.call(kn, 0) + Vector2(0, 19), str(kn), _soft, 1)
	for deep in 2:
		var line := PackedVector2Array()
		var depth := 12.0 if deep == 0 else 60.0
		var burst: float = n.get("cavitation_kn", 5.0) + n.get("cavitation_per_m", 0.05) * depth
		for i in 91:
			var kn := top * i / 90.0
			var db: float = n.get("base_db", 100) + n.get("per_knot_db", 2.2) * kn
			db += n.get("cavitation_db", 6) * smoothstep(burst - 0.3, burst + 0.8, kn)
			line.append(place.call(kn, level.call(db)))
		draw_polyline(line, _red if deep == 0 else _ink, 3.0, true)
		var tag: Vector2 = line[46 if deep == 0 else 80]
		if deep == 0:
			_write(tag + Vector2(-14, -20), "At %s" % Units.depth(12.2), _red, 2)
		else:
			_write(tag + Vector2(14, 26), "At %s" % Units.depth(60.0), _ink, 0)


func _depth() -> void:
	var b := _boat()
	var charges: Array = Library.data("weapons", "btg_100").get("settings_m", [25, 50, 75, 100])
	var bottom := 130.0
	var top := 40.0
	var y := func(m: float) -> float: return top + (size.y - top - 14) * m / bottom
	var right := _width() - 20.0
	for i in 14:
		var m := i * 10.0
		draw_rect(Rect2(20, y.call(m), right - 20, y.call(10) - y.call(0)), Color(VTheme.colour("info").darkened(0.5), 0.04 + i * 0.022))
	draw_rect(Rect2(20, y.call(b.test_depth_m), right - 20, size.y - 14 - y.call(b.test_depth_m)), Color(_red, 0.13))
	var wave := PackedVector2Array()
	for i in 101:
		wave.append(Vector2(20 + (right - 20) * i / 100.0, top + sin(i * 0.8) * 2.2))
	draw_polyline(wave, _ink, 1.8, true)
	for mark: Array in [[0.0, "Surface: fast, fresh air, easily seen"], [b.periscope_depth_m, "Periscope depth, %s" % Units.depth(b.periscope_depth_m)], [b.test_depth_m, "Tested depth, %s. Below this, leaks and worse" % Units.depth(b.test_depth_m)]]:
		var here: float = y.call(mark[0])
		if mark[0] > 0.0:
			_line(Vector2(20, here), Vector2(right, here), _red if mark[0] > 50 else _ink, 1.6)
		_write(Vector2(36, here + (-15 if mark[0] == 0.0 else 16)), mark[1], _red if mark[0] > 50 else _ink)
	_write(Vector2(right - 16, top - 16), "Italian charge settings", _soft, 2, _italic)
	for m: float in charges:
		var at := Vector2(right - 40, y.call(m))
		draw_circle(at, 7.0, Color(_ink, 0.85), true, -1, true)
		for k in 8:
			var d := Vector2.RIGHT.rotated(TAU * k / 8.0)
			_line(at + d * 11, at + d * 17, _soft, 1.4)
		_write(at - Vector2(28, 0), Units.depth(m), _ink, 2)


## Aim ahead: the target and the torpedo have to reach the same place together.
func _firing() -> void:
	var boat := Vector2(_width() * 0.24, size.y - 46)
	var target := Vector2(_width() * 0.26, 74)
	var meet := Vector2(_width() * 0.66, 74)
	_dash(target, Vector2(_width() - 40, 74))
	_hull(target, Vector2.RIGHT, 110, 20, Color(_ink, 0.25))
	_hull(meet, Vector2.RIGHT, 110, 20, Color(_red, 0.16))
	_hull(boat, Vector2.UP, 82, 13, Color(_ink, 0.5))
	var bow := boat - Vector2(0, 41)
	_dash(bow, Vector2(bow.x, 26))
	_arrow(bow, meet + Vector2(-6, 14), _red, 2.6)
	_arrow(target + Vector2(66, 0), meet - Vector2(64, 0))
	var a := (meet - bow).angle()
	draw_arc(bow, 92, -PI * 0.5, a, 30, _red, 2.0, true)
	_write(bow + Vector2.from_angle((a - PI * 0.5) * 0.5) * 122 + Vector2(-6, 0), "Firing angle", _red)
	_write(target + Vector2(0, -28), "Target now", _ink, 1)
	_write(meet + Vector2(0, -28), "Where they meet", _red, 1)
	_write((target + meet) * 0.5 + Vector2(0, 20), "her course and speed", _soft, 1, _italic)
	_write((bow + meet) * 0.5 + Vector2(34, 26), "torpedo run", _soft, 0, _italic)
	_write(boat + Vector2(22, 4), "Our boat", _ink)
	_write(Vector2(bow.x - 14, 160), "bearing now", _soft, 2, _italic)


func _layer() -> void:
	var sea := Rect2(20, 44, _width() - 40, size.y - 60)
	var mid := sea.position.y + sea.size.y * 0.45
	draw_rect(Rect2(sea.position, Vector2(sea.size.x, mid - sea.position.y)), Color(VTheme.colour("caution"), 0.16))
	draw_rect(Rect2(sea.position.x, mid, sea.size.x, sea.end.y - mid), Color(VTheme.colour("info").darkened(0.4), 0.25))
	_line(sea.position, Vector2(sea.end.x, sea.position.y), _ink, 2.0)
	_dash(Vector2(sea.position.x, mid), Vector2(sea.end.x, mid), _ink, 2.0)
	_write(Vector2(sea.position.x + 14, sea.position.y + 22), "Warm water", _soft, 0, _italic)
	_write(Vector2(sea.position.x + 14, mid + 22), "Cold water", _soft, 0, _italic)
	var hunter := Vector2(_width() * 0.32, sea.position.y)
	draw_colored_polygon([hunter + Vector2(-52, -14), hunter + Vector2(58, -20), hunter + Vector2(42, 7), hunter + Vector2(-46, 7)], Color(_ink, 0.7))
	draw_colored_polygon([hunter + Vector2(-16, -14), hunter + Vector2(-12, -34), hunter + Vector2(12, -34), hunter + Vector2(16, -16)], Color(_ink, 0.7))
	for i in 5:
		var angle := deg_to_rad(18 + i * 9)
		var hit := hunter + Vector2.from_angle(angle) * ((mid - hunter.y) / sin(angle))
		_line(hunter + Vector2(20, 8), hit, _red, 1.6)
		var bent := Vector2(cos(angle), -sin(angle) * 0.5)
		if hit.x + 60 < sea.end.x:
			_arrow(hit, hit + bent.normalized() * 62, _red, 1.6)
	var boat := Vector2(_width() * 0.62, mid + (sea.end.y - mid) * 0.55)
	_hull(boat, Vector2.LEFT, 130, 18, Color(_ink, 0.6))
	draw_rect(Rect2(boat.x - 14, boat.y - 18, 24, 12), Color(_ink, 0.8))
	_write(boat + Vector2(80, 4), "Harder to hear down here", _ink)


## An escort's attack from above: it hears ahead, goes deaf at speed, and loses you close in.
func _hunt() -> void:
	var y := size.y * 0.5
	var ship := Vector2(_width() * 0.24, y)
	var cone := PackedVector2Array([ship + Vector2(50, 0)])
	for i in 13:
		cone.append(ship + Vector2(50, 0) + Vector2.from_angle(deg_to_rad(-26 + i * 52.0 / 12.0)) * _width() * 0.46)
	draw_colored_polygon(cone, Color(_red, 0.12))
	cone.append(cone[0])
	draw_polyline(cone, Color(_red, 0.6), 1.4, true)
	draw_arc(ship + Vector2(50, 0), _width() * 0.13, deg_to_rad(-26), deg_to_rad(26), 24, _red, 2.0, true)
	_hull(ship, Vector2.RIGHT, 124, 22, Color(_ink, 0.4))
	var boat := Vector2(_width() * 0.58, y)
	_hull(boat, Vector2.UP, 74, 12, Color(_ink, 0.7))
	var turn := PackedVector2Array()
	for i in 21:
		turn.append(boat + Vector2(0, -40) + Vector2(70, 0) + Vector2.from_angle(PI + i * PI * 0.55 / 20.0) * 70)
	draw_polyline(turn, _ink, 2.0, true)
	_arrow(turn[19], turn[20] + (turn[20] - turn[19]) * 3.0)
	for i in 6:
		var p := ship + Vector2(-76 - 34 * floorf(i / 2.0), -34 if i % 2 == 0 else 34)
		draw_circle(p, 8, Color(_ink, 0.75), true, -1, true)
		draw_arc(p, 15, 0, TAU, 24, _soft, 1.2, true)
	_write(ship + Vector2(-100, 74), "Charges fall astern", _ink, 1)
	_write(ship + Vector2(50 + _width() * 0.065, -74), "Too close to hear you", _red, 1)
	_write(Vector2(_width() * 0.80, y + 118), "Asdic beam", _red, 1, _italic)
	_write(turn[20] + Vector2(34, -4), "Turn hard as she passes over", _ink)


## Red to port and green to starboard, from the bow.
func _relative() -> void:
	var c := Vector2(_width() * 0.5, size.y * 0.52)
	var r := size.y * 0.36
	draw_arc(c, r, -PI * 0.5, PI * 0.5, 60, VTheme.colour("good").darkened(0.45), 5.0, true)
	draw_arc(c, r, PI * 0.5, PI * 1.5, 60, _red, 5.0, true)
	_hull(c, Vector2.UP, r * 1.1, r * 0.2, Color(_ink, 0.4))
	for i in 12:
		var d := Vector2.UP.rotated(TAU * i / 12.0)
		_line(c + d * r, c + d * (r - 10), _ink)
		var deg := i * 30
		var text := "Ahead" if deg == 0 else ("Astern" if deg == 180 else ("Green %d" % deg if deg < 180 else "Red %d" % (360 - deg)))
		_write(c + d * (r + 20) + Vector2(18 * signf(d.x) if absf(d.x) > 0.1 else 0.0, 0), text, _ink, 1 if absf(d.x) < 0.1 else (0 if d.x > 0 else 2))
	var bearing := Vector2.UP.rotated(deg_to_rad(40))
	_arrow(c, c + bearing * (r - 14), VTheme.colour("good").darkened(0.45), 2.4)


## Angle on the bow: how much of her side you see.
func _angle() -> void:
	var y := size.y * 0.42
	var i := 0
	for a: Array in [[0.0, "Bow on", "Coming straight at you"], [45.0, "45 on the bow", "Closing, crossing ahead"], [90.0, "90 on the bow", "Broadside, the best shot"], [140.0, "140 on the bow", "Going away"]]:
		var c := Vector2(_width() * (0.13 + 0.247 * i), y)
		var dir := Vector2.DOWN.rotated(deg_to_rad(-a[0]))
		_hull(c, dir, 112, 24, Color(_ink, 0.3))
		_arrow(c + dir * 62, c + dir * 92)
		_dash(Vector2(c.x, y + 62 if a[0] != 0.0 else y + 96), Vector2(c.x, size.y - 62))
		_write(Vector2(c.x, size.y - 42), a[1], _ink, 1)
		_write(Vector2(c.x, size.y - 16), a[2], _soft, 1, _italic)
		i += 1


## Small plans of real actions. They show the idea, and the captions say they are not to scale.
## Points are fractions of the drawing's width and height.
const TRACKS := {
	"venturer": {
		"enemy": [[0.10, 0.30], [0.26, 0.17], [0.42, 0.33], [0.58, 0.19], [0.74, 0.35], [0.90, 0.22]], "enemy_name": "U-864, zigzagging",
		"mean": [[0.10, 0.25], [0.90, 0.27]], "mean_name": "The course he worked out",
		"own": [[0.08, 0.80], [0.30, 0.70], [0.55, 0.72]], "own_name": "Venturer follows and listens",
		"shots": [[0.76, 0.26], [0.79, 0.27], [0.82, 0.28], [0.85, 0.27]], "shot_name": "Four torpedoes",
	},
	"salmon": {
		"enemy": [[0.05, 0.16], [0.42, 0.14], [0.55, 0.22], [0.66, 0.42], [0.76, 0.62]], "enemy_name": "The squadron turns",
		"own": [[0.22, 0.84], [0.34, 0.80], [0.44, 0.78]], "own_name": "Salmon waits",
		"shots": [[0.66, 0.42], [0.69, 0.47], [0.72, 0.53]], "shot_name": "Six torpedoes",
	},
	"unbroken": {
		"enemy": [[0.95, 0.24], [0.70, 0.30], [0.44, 0.36]], "enemy_name": "Cruisers",
		"own": [[0.14, 0.40], [0.26, 0.42], [0.30, 0.58], [0.46, 0.74], [0.66, 0.82], [0.92, 0.84]], "own_name": "Unbroken goes deep and creeps away",
		"shots": [[0.46, 0.33], [0.47, 0.37]], "shot_name": "Four torpedoes", "from": 1,
		"bursts": [[0.18, 0.62], [0.12, 0.50], [0.24, 0.72], [0.08, 0.66], [0.17, 0.80], [0.30, 0.20], [0.20, 0.24], [0.10, 0.30]], "burst_name": "105 depth charges",
	},
	"thorn": {
		"enemy": [[0.05, 0.20], [0.40, 0.44], [0.72, 0.66], [0.86, 0.50], [0.70, 0.34], [0.42, 0.52], [0.22, 0.72], [0.12, 0.54], [0.30, 0.38], [0.58, 0.52], [0.80, 0.82]], "enemy_name": "Pegaso, run after run",
		"own": [[0.34, 0.90], [0.42, 0.68], [0.50, 0.52]], "own_name": "Submarine",
		"bursts": [[0.42, 0.46], [0.47, 0.50], [0.52, 0.54], [0.57, 0.50], [0.50, 0.44], [0.45, 0.56]], "burst_name": "",
	},
}


func _track(id: String) -> void:
	var t: Dictionary = TRACKS[id]
	var at := func(p: Array) -> Vector2: return Vector2(p[0] * _width(), p[1] * size.y)
	for burst: Array in t.get("bursts", []):
		draw_circle(at.call(burst), 7, Color(_ink, 0.65), true, -1, true)
		draw_arc(at.call(burst), 14, 0, TAU, 24, _soft, 1.2, true)
	if t.has("mean"):
		_dash(at.call(t.mean[0]), at.call(t.mean[1]), Color(_red, 0.7))
		_write(at.call(t.mean[0]) + Vector2(0, 58), t.mean_name, _red, 0, _italic)
	_course(t.enemy.map(at), _red, id == "thorn")
	_course(t.own.map(at), _ink, false)
	var from: Vector2 = at.call(t.own[t.get("from", -1)])
	for shot: Array in t.get("shots", []):
		_dash(from, at.call(shot), _ink, 1.5)
	if t.has("shots"):
		var hit: Vector2 = at.call(t.shots[0])
		_write(from.lerp(hit, 0.45) + Vector2(-14, -10), t.shot_name, _soft, 2, _italic)
	var named: Array = t.enemy[1] if id == "venturer" else t.enemy[0]
	_write(at.call(named) + Vector2(-8 if named[0] > 0.5 else 0, -22), t.enemy_name, _red, 2 if named[0] > 0.5 else 0)
	var label: Vector2 = at.call(t.own[-1])
	_write(Vector2(clampf(label.x, 150, _width() - 170), label.y + 30), t.own_name, _ink, 1)
	if t.get("burst_name", "") != "":
		_write(Vector2(_width() * 0.05, size.y * 0.94), t.burst_name, _ink)


## A track with softened corners and an arrow at its end.
func _course(corners: Array, c: Color, thin: bool) -> void:
	var curve := Curve2D.new()
	for i in corners.size():
		var before: Vector2 = corners[maxi(i - 1, 0)]
		var after: Vector2 = corners[mini(i + 1, corners.size() - 1)]
		var pull := (after - before) * 0.16 if i > 0 and i < corners.size() - 1 else Vector2.ZERO
		curve.add_point(corners[i], -pull, pull)
	var points := curve.get_baked_points()
	draw_polyline(points, c, 1.6 if thin else 2.4, true)
	_arrow(points[points.size() - 4], points[-1] + (points[-1] - points[-4]).normalized() * 6.0, c)
	draw_circle(points[0], 4, c, true, -1, true)
