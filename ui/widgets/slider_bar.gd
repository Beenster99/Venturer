class_name SliderBar
extends Control
## A slider drawn like a brass telegraph pointer on an engraved scale.

signal moved(value: float)

var value := 0.0:
	set(v):
		value = v
		queue_redraw()
var _row: Dictionary
var _dragging := false


func setup(row: Dictionary) -> void:
	_row = row
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_HSIZE


func _draw() -> void:
	var y := roundf(size.y * 0.5)
	var from := 10.0
	var to := size.x - 10.0
	var ratio := inverse_lerp(_row.min, _row.max, value)
	var at := lerpf(from, to, ratio)
	draw_line(Vector2(from, y), Vector2(to, y), VTheme.colour("line"), 2.0)
	for i in 11:
		var x := roundf(lerpf(from, to, i / 10.0))
		var tall := 7.0 if i % 5 == 0 else 4.0
		draw_line(Vector2(x, y + 5), Vector2(x, y + 5 + tall), VTheme.colour("line"), 1.0)
	draw_line(Vector2(from, y), Vector2(at, y), VTheme.colour("bone"), 3.0)
	if _row.has("default"):
		var home := lerpf(from, to, inverse_lerp(_row.min, _row.max, _row.default))
		draw_colored_polygon([Vector2(home, y - 6), Vector2(home - 4, y - 12), Vector2(home + 4, y - 12)], VTheme.colour("fog", 0.7))
	draw_circle(Vector2(at, y), 9.0, VTheme.colour("night"), true, -1.0, true)
	draw_circle(Vector2(at, y), 7.0, VTheme.colour("bone"), true, -1.0, true)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			_move(event.position.x)
			var parent := get_parent()
			while parent and not parent is SettingRow:
				parent = parent.get_parent()
			if parent:
				UI.quiet_focus(parent)
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_move(event.position.x)
		accept_event()


func _move(x: float) -> void:
	var v := lerpf(_row.min, _row.max, clampf(inverse_lerp(10.0, size.x - 10.0, x), 0.0, 1.0))
	v = clampf(snappedf(v, _row.step), _row.min, _row.max)
	if not is_equal_approx(v, value):
		value = v
		moved.emit(v)
