class_name ControlLabel
extends Control
## A small aiming point, and the name and use of whatever is under it.

const BESIDE := Vector2(26, 12)      ## From the aiming point to the corner of the words
const DWELL := 0.45                  ## Seconds of looking before the longer line comes

var _box := PanelContainer.new()
var _name: Label
var _state: Label
var _uses: HBoxContainer
var _detail: Label
var _page := ""
var _showing := false
var _since := 0.0
var _at_once := false


func _init() -> void:
	Kit.full_rect(self)
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	var back := VTheme.box(VTheme.colour("night", 1.0 if VTheme.high_contrast else 0.5), Color.TRANSPARENT, [0, 0, 0, 0], [12, 7, 14, 8], 3)
	_box.add_theme_stylebox_override("panel", back)
	_box.set_anchors_preset(PRESET_CENTER)
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	var col := Kit.column(2)
	_name = _words("Strong", 18)
	_state = _words("", 17)
	_uses = Kit.row(7)
	_detail = _words("Small", 16)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for part: Control in [Kit.row(10, [_name, _state]), _uses, _detail]:
		col.add_child(part)
	_box.add_child(col)
	add_child(_box)
	_box.hide()


func _words(style: String, points: int) -> Label:
	var l := Kit.label("", style)
	l.add_theme_font_size_override("font_size", VTheme.size(points))
	return l


## Beside the aiming point, small, and first only the name and the key. What the thing is for follows if the eye stays on it.
## info: {name, state, uses: [[action or actions, words], ...], detail, at_once, steps, page}. steps is {done, of}, drawn as marks. at_once shows the longer line without waiting.
func show_info(info: Dictionary) -> void:
	_page = info.get("page", "")
	var new_one: bool = not _showing or _name.text != info.get("name", "")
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
			var cap := Kit.key_cap(Settings.key_name(action))
			(cap.find_children("*", "Label", true, false)[0] as Label).add_theme_font_size_override("font_size", VTheme.size(14))
			_uses.add_child(cap)
		var verb := _words("Small", 16)
		verb.text = use[1]
		_uses.add_child(verb)
	var steps: Dictionary = info.get("steps", {})
	if not uses.is_empty() and int(steps.get("of", 0)) > 1:
		_uses.add_child(Strokes.new(int(steps.get("done", 0)), int(steps.of)))
	_uses.visible = not uses.is_empty()
	_detail.text = info.get("detail", "")
	var wide := _detail.get_theme_font("font").get_string_size(_detail.text, HORIZONTAL_ALIGNMENT_LEFT, -1, VTheme.size(16)).x
	_detail.custom_minimum_size.x = minf(wide + 4.0, 340.0)
	_at_once = info.get("at_once", false)
	if new_one:
		_since = 0.0
		_box.modulate.a = 0.0
	_detail.visible = _detail.text != "" and (_at_once or _since >= DWELL)
	_box.show()
	_place()


func _process(delta: float) -> void:
	if not _box.visible:
		return
	_since += delta
	_box.modulate.a = minf(1.0, _box.modulate.a + delta * 7.0)
	if _since >= DWELL and not _detail.visible and _detail.text != "":
		_detail.show()
	_place()


func _place() -> void:
	_box.reset_size()
	_box.position = (size * 0.5 + BESIDE).round()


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


## One small mark for each stroke of a job, filled for those that are done.
class Strokes extends Control:
	const RADIUS := 3.4
	const APART := 11.0

	var done := 0
	var of := 0

	func _init(so_far: int, all: int) -> void:
		name = "Strokes"
		of = all
		done = clampi(so_far, 0, all)
		mouse_filter = MOUSE_FILTER_IGNORE
		size_flags_vertical = SIZE_FILL

	func _ready() -> void:
		custom_minimum_size = Vector2(of * _apart() + 2.0, 0.0)

	## They grow with the letters beside them.
	func _apart() -> float:
		return APART * VTheme.size(16) / 16.0

	func _draw() -> void:
		var radius := RADIUS * VTheme.size(16) / 16.0
		for i in of:
			var at := Vector2((i + 0.5) * _apart() + 2.0, size.y * 0.5 + 1.0)
			if i < done:
				draw_circle(at, radius, VTheme.colour("brass"), true, -1.0, true)
			else:
				draw_arc(at, radius - 0.6, 0.0, TAU, 20, VTheme.colour("bone", 0.6), 1.3, true)
