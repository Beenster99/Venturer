class_name CreditsScreen
extends Screen
## Everyone and everything the game is made from. Reads each area's CREDITS file.

var _scroll: ScrollContainer


func _init() -> void:
	super()
	hints = [["ui_cancel", "Back"]]


func build() -> void:
	add_child(wash(0.9, false))
	var col := Kit.column(8)
	col.add_child(Kit.label("Credits", "Display"))
	col.add_child(Kit.spacer(false, Vector2(0, 16)))
	for part: Dictionary in Library.credits():
		col.add_child(Kit.label(part.title, "Subheading"))
		for text: String in part.lines:
			col.add_child(Kit.label(text, "Quiet", true))
		col.add_child(Kit.spacer(false, Vector2(0, 22)))
	_scroll = Kit.scroll(col)
	Kit.full_rect(_scroll)
	_scroll.offset_left = 134
	_scroll.offset_top = 100
	_scroll.offset_right = -560
	_scroll.offset_bottom = -110
	_scroll.focus_mode = FOCUS_ALL
	add_child(_scroll)


func first_focus() -> Control:
	return _scroll


func _process(delta: float) -> void:
	var push := Input.get_axis("ui_up", "ui_down")
	if push != 0.0 and is_visible_in_tree():
		_scroll.scroll_vertical += int(push * 900.0 * delta)
