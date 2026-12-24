class_name ControlLabel
extends Control
## A small aiming point, and the name and use of whatever is under it.

var _box := PanelContainer.new()
var _name: Label
var _state: Label
var _uses: HBoxContainer
var _detail: Label
var _page := ""
var _showing := false


func _init() -> void:
	Kit.full_rect(self)
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	_box.theme_type_variation = "Hud"
	_box.set_anchors_preset(PRESET_CENTER)
	_box.grow_horizontal = GROW_DIRECTION_BOTH
	_box.offset_top = 44
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	var col := Kit.column(5)
	_name = Kit.label("", "Strong")
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_uses = Kit.row(10)
	_uses.alignment = BoxContainer.ALIGNMENT_CENTER
	_detail = Kit.label("", "Small")
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state = Kit.label("", "")
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for part: Control in [_name, _state, _uses, _detail]:
		col.add_child(part)
	_box.add_child(col)
	add_child(_box)
	_box.hide()


## info: {name, state, uses: [[action or actions, words], ...], detail, page}
func show_info(info: Dictionary) -> void:
	_page = info.get("page", "")
	_showing = true
	queue_redraw()
	if not Settings.get_value("gameplay/control_labels") or Settings.get_value("gameplay/hint_level") == "off":
		_box.hide()
		return
	_name.text = info.get("name", "")
	Kit.clear(_uses)
	_state.text = info.get("state", "")
	_state.visible = _state.text != ""
	var uses: Array = info.get("uses", [])
	for use: Array in uses:
		for action: String in use[0] if use[0] is Array else [use[0]]:
			_uses.add_child(Kit.key_cap(Settings.key_name(action)))
		_uses.add_child(Kit.label(use[1]))
	_uses.visible = not uses.is_empty()
	_detail.text = info.get("detail", "")
	_detail.visible = _detail.text != ""
	_box.reset_size()
	_box.show()
	_box.position.x = roundf((size.x - _box.size.x) * 0.5)


func clear() -> void:
	_showing = false
	_page = ""
	_box.hide()
	queue_redraw()


func page() -> String:
	return _page


func _draw() -> void:
	var c := (size * 0.5).round()
	draw_circle(c, 5.0 if _showing else 3.0, Color(0, 0, 0, 0.5), true, -1, true)
	draw_circle(c, 3.6 if _showing else 1.8, VTheme.colour("brass" if _showing else "bone", 0.95 if _showing else 0.55), true, -1, true)
