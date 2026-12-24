class_name GunSight
extends CanvasLayer
## What the gunner sees over the picture: the cross or the ring of the sight, the range that is set, the load, and how the last shot fell.

const PLATE := Color(0.03, 0.05, 0.06, 0.55)      # dark enough to read against a bright cloud
const INK := Color(0.93, 0.90, 0.80)
const DARK := Color(0.03, 0.03, 0.03, 0.85)
const GOOD := Color(0.98, 0.78, 0.36)

var _gunner: Gunner
var _face := Control.new()


func _init(gunner: Gunner) -> void:
	_gunner = gunner
	layer = 4
	visible = false
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_face)
	add_child(_face)


func _process(_delta: float) -> void:
	visible = _gunner.is_at_one() and _gunner.into > 0.6 and not UI.is_blocking()
	if visible:
		_face.queue_redraw()


static func distance(metres: float) -> String:
	if str(Settings.get_value("gameplay/units")) == "metric":
		return "%s m" % _thousands(roundi(metres / 10.0) * 10)
	return "%s yards" % _thousands(roundi(SimUnits.yards(metres) / 10.0) * 10)


static func _thousands(n: int) -> String:
	return "%d,%03d" % [n / 1000, n % 1000] if n >= 1000 else str(n)


func _draw_face() -> void:
	var middle := _face.size * 0.5
	var high := _face.size.y
	if _gunner.gun == "deck":
		if _gunner.zoomed:
			_draw_tube(middle, high * 0.43)
		_draw_cross(middle, high * (0.43 if _gunner.zoomed else 0.09))
	else:
		_draw_rings(middle, high)
	# Beside the sight: the crew's words and the hints have the foot of the screen.
	_draw_words(middle + Vector2(minf(high * 0.46, _face.size.x * 0.5 - high * 0.24), -high * 0.06), high / 1080.0)


## The dark round the eyepiece of the telescope.
func _draw_tube(at: Vector2, radius: float) -> void:
	var wide := _face.size.length()
	_face.draw_arc(at, radius + wide * 0.5, 0.0, TAU, 128, Color.BLACK, wide)
	for i in 6:
		_face.draw_arc(at, radius - i * 2.0, 0.0, TAU, 128, Color(0, 0, 0, 0.42 - i * 0.07), 2.5, true)


func _line(a: Vector2, b: Vector2, width := 1.6) -> void:
	_face.draw_line(a, b, Color(0, 0, 0, 0.35), width + 2.0, true)
	_face.draw_line(a, b, DARK if _gunner.zoomed else INK, width, true)


func _draw_cross(at: Vector2, arm: float) -> void:
	var gap := arm * 0.06 if _gunner.zoomed else arm * 0.18
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
		_line(at + way * gap, at + way * arm)
	_line(at, at + Vector2(0.0, 0.5), 2.0)
	if _gunner.zoomed:      # a mark each half degree, to aim off by
		var per_degree := _face.size.y / (2.0 * tan(deg_to_rad(_gunner.fov() * 0.5))) * tan(deg_to_rad(1.0))
		for i in range(1, 9):
			for side: float in [-1.0, 1.0]:
				var x := side * i * per_degree * 0.5
				if absf(x) < arm * 0.95:
					_line(at + Vector2(x, 0.0), at + Vector2(x, 9.0 if i % 2 == 0 else 5.0), 1.2)


## A cartwheel sight. An aircraft that crosses belongs on the outer ring, flying towards the middle.
func _draw_rings(at: Vector2, high: float) -> void:
	var per_degree := high / (2.0 * tan(deg_to_rad(_gunner.fov() * 0.5))) * tan(deg_to_rad(1.0))
	for ring: float in [2.5, 5.0]:
		_face.draw_arc(at, ring * per_degree, 0.0, TAU, 96, Color(0, 0, 0, 0.35), 4.0, true)
		_face.draw_arc(at, ring * per_degree, 0.0, TAU, 96, Color(INK, 0.85), 1.6, true)
	for i in 4:
		var way := Vector2.RIGHT.rotated(TAU * i / 4.0)
		_face.draw_line(at + way * 2.5 * per_degree, at + way * 5.0 * per_degree, Color(INK, 0.7), 1.3, true)
	_face.draw_circle(at, 2.4, INK)


func _draw_words(at: Vector2, scale_to: float) -> void:
	var now := Gunner.state(_gunner.gun)
	var lines := []
	if _gunner.gun == "deck":
		lines.append(["Range " + distance(_gunner.range_m), 27, INK])
		var plot := _gunner.plot_range()
		if plot > 0.0 and absf(plot - _gunner.range_m) > 60.0:
			lines.append(["The plot makes it " + distance(plot), 18, Color(INK, 0.8)])
	var ready: bool = now.get("loaded", false)
	var key := Settings.key_name("interact")
	if now.get("rounds", 0) <= 0:
		lines.append(["No ammunition left", 20, GOOD])
	elif _gunner.gun == "deck":
		if ready:
			lines.append(["Loaded", 20, INK])
		elif _gunner.is_loading() or now.get("crewed", false):
			lines.append(["Loading", 20, Color(INK, 0.8)])
		else:
			lines.append(["Empty. %s to load" % key, 20, GOOD])
	else:
		lines.append(["%d in the drum" % now.in_drum if ready else "Changing the drum", 20, INK if ready else GOOD])
	if _gunner.lands_in > 0.0:
		lines.append(["Shell lands in %d s" % ceili(_gunner.lands_in), 20, Color(INK, 0.8)])
	elif _gunner.spot != "":
		lines.append([_gunner.spot, 24, GOOD])
	var font := VTheme.font("sans")
	var y := at.y
	var plate := Vector2.ZERO
	for line: Array in lines:
		var size := roundi(line[1] * maxf(scale_to, 0.7))
		plate = Vector2(maxf(plate.x, font.get_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x), plate.y + size * 1.35)
	_face.draw_rect(Rect2(at, plate).grow_individual(14.0 * scale_to, 4.0 * scale_to, 14.0 * scale_to, 12.0 * scale_to), PLATE)
	for line: Array in lines:
		var size := roundi(line[1] * maxf(scale_to, 0.7))
		y += size * 1.35
		var from := Vector2(at.x, y)
		_face.draw_string_outline(font, from, line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, 0.65))
		_face.draw_string(font, from, line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size, line[2])
	if not ready and now.get("load", 0.0) > 0.0:
		var bar := Rect2(at.x, y + 18.0 * scale_to, 140.0 * scale_to, 5.0 * scale_to)
		_face.draw_rect(bar.grow(2.0), Color(0, 0, 0, 0.5))
		_face.draw_rect(Rect2(bar.position, Vector2(bar.size.x * now.load, bar.size.y)), INK)
