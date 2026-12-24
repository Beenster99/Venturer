class_name SettingsScreen
extends Screen
## All six settings pages: page names on the left, rows in the middle, and what the chosen row does
## on a card at the right.

var page := "graphics"
var _tabs: Dictionary = {}
var _rows: VBoxContainer
var _scroll: ScrollContainer
var _card: PaperPanel
var _card_body: VBoxContainer
var _first: Control


func _init(start_page := "graphics") -> void:
	super()
	page = start_page
	hints = [["ui_left_right", "Change"], ["page", "Next page"], ["reset", "Reset this page"], ["ui_cancel", "Back"]]


func build() -> void:
	add_child(wash(0.93, false))
	var frame := Kit.row(44)
	Kit.full_rect(frame)
	frame.offset_left = 96
	frame.offset_top = 64
	frame.offset_right = -96
	frame.offset_bottom = -96
	add_child(frame)

	var side := Kit.column(4)
	side.custom_minimum_size.x = 270
	side.add_child(Kit.label("Settings", "Heading"))
	side.add_child(Kit.spacer(false, Vector2(0, 22)))
	var group := ButtonGroup.new()
	for info: Dictionary in SettingsSchema.PAGES:
		var tab := Kit.button(info.title, "Tab", show_page.bind(info.id))
		tab.toggle_mode = true
		tab.button_group = group
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_tabs[info.id] = tab
		side.add_child(tab)
	frame.add_child(side)

	_rows = Kit.column(0)
	_scroll = Kit.scroll(Kit.margin(_rows, 0, 0, 18, 40))
	_scroll.size_flags_stretch_ratio = 2.3
	frame.add_child(_scroll)

	var right := Kit.column()
	right.custom_minimum_size.x = 400
	right.add_child(Kit.spacer(false, Vector2(0, 58)))
	_card = PaperPanel.new(32)
	_card_body = Kit.column(12)
	_card.add_child(_card_body)
	right.add_child(_card)
	frame.add_child(right)
	show_page(page, false)


func first_focus() -> Control:
	return _first


func show_page(id: String, take_focus := true) -> void:
	page = id
	(_tabs[id] as Button).set_pressed_no_signal(true)
	Kit.clear(_rows)
	_first = null
	_scroll.scroll_vertical = 0
	for row: Dictionary in SettingsSchema.rows_for(id):
		if row.has("section"):
			_add_section(row.section, _rows.get_child_count() == 0)
		if row.type == "bindings":
			_add_bindings(row)
			continue
		var line := SettingRow.new(row)
		line.focus_entered.connect(_explain.bind(row))
		line.mouse_entered.connect(_explain.bind(row))
		_rows.add_child(line)
		if _first == null:
			_first = line
			_explain(row)
	if id == "multiplayer":
		_rows.add_child(Kit.margin(ConnectionScreen.way_in(""), 18, 24, 0, 10))
	if take_focus:
		focus_first()


func _add_section(title: String, at_top: bool) -> void:
	_rows.add_child(Kit.margin(Kit.label(title, "Subheading"), 18, 12 if at_top else 34, 0, 10))


func _add_bindings(row: Dictionary) -> void:
	var heads := Kit.row(10, [Kit.spacer()])
	for text: String in ["Key or mouse", "Second choice", "Controller"]:
		var l := Kit.label(text, "Small")
		l.custom_minimum_size.x = 196
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heads.add_child(l)
	_rows.add_child(heads)
	for group: Dictionary in InputCatalogue.GROUPS:
		_rows.add_child(Kit.margin(Kit.label(group.title, "Quiet"), 12, 18, 0, 6))
		for action: Array in group.actions:
			var line := BindingRow.new(action[0], action[1])
			for slot in line.slots:
				slot.focus_entered.connect(_explain.bind(row))
				slot.mouse_entered.connect(_explain.bind(row))
			_rows.add_child(Kit.margin(line, 0, 4, 0, 4))


func _explain(row: Dictionary) -> void:
	Kit.clear(_card_body)
	_card_body.add_child(Kit.label(row.label, "PaperHeading", true))
	_card_body.add_child(Kit.label(row.help, "PaperBody", true))
	if row.key == "graphics/brightness" or row.key == "graphics/contrast":
		_card_body.add_child(BrightnessBars.new())
	elif row.key in ["graphics/automatic", "graphics/measure"]:
		_card_body.add_child(Kit.label(UI.tuner.words(), "PaperNote", true))
	elif row.key.begins_with("accessibility/subtitle") or row.key == "accessibility/speaker_names":
		_card_body.add_child(SubtitleSample.new())
	elif row.key.begins_with("accessibility/colour"):
		_card_body.add_child(StatusSwatches.new())
	var facts := PackedStringArray()
	if row.has("cost"):
		facts.append({"low": "Small effect on frame rate.", "medium": "Some effect on frame rate.", "high": "Large effect on frame rate."}[row.cost])
	if row.get("shared", false):
		facts.append("The host’s choice applies to the whole crew.")
	if row.has("default") and row.type in ["slider", "toggle", "choice"] and not row.get("options") is String:
		facts.append("Normally: %s." % _default_text(row))
	if not facts.is_empty():
		var line := HSeparator.new()
		line.theme_type_variation = "PaperLine"
		_card_body.add_child(line)
		_card_body.add_child(Kit.label(" ".join(facts), "PaperNote", true))


func _default_text(row: Dictionary) -> String:
	if row.type == "toggle":
		return "on" if row.default else "off"
	if row.type == "slider":
		return SettingRow.format(row, row.default)
	for option: Array in row.options:
		if option[0] == row.default:
			return option[1]
	return ""


func _turn_page(by: int) -> void:
	var ids: Array = SettingsSchema.PAGES.map(func(p: Dictionary) -> String: return p.id)
	UI.sound("page")
	show_page(ids[posmod(ids.find(page) + by, ids.size())])


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or UI.has_dialog() or UI.handbook.visible or event.is_echo() or not event.is_pressed():
		return
	var used := true
	if event is InputEventKey and event.physical_keycode == KEY_Q or event is InputEventJoypadButton and event.button_index == JOY_BUTTON_LEFT_SHOULDER:
		_turn_page(-1)
	elif event is InputEventKey and event.physical_keycode == KEY_E or event is InputEventJoypadButton and event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
		_turn_page(1)
	elif event is InputEventKey and event.physical_keycode == KEY_R or event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X:
		var title: String = (_tabs[page] as Button).text
		UI.confirm("Reset %s?" % title.to_lower(), "Every option on this page goes back to how the game first set it.", "Reset the page", "Keep my choices",
			func() -> void: Settings.reset_page(page))
	else:
		used = false
	if used:
		get_viewport().set_input_as_handled()


class BrightnessBars extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(0, 96)
		Settings.changed.connect(_redraw)
	func _redraw(_k: String, _v: Variant) -> void:
		queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
		var gamma: float = Settings.get_value("graphics/brightness")
		var contrast: float = Settings.get_value("graphics/contrast")
		for i in 8:
			var level: float = [0.01, 0.025, 0.05, 0.09, 0.18, 0.35, 0.6, 0.95][i]
			var v: float = clampf((pow(level, 1.0 / gamma) - 0.5) * contrast + 0.5, 0.0, 1.0)
			draw_rect(Rect2(10 + i * (size.x - 20) / 8.0, 12, (size.x - 20) / 8.0 - 6, size.y - 24), Color(v, v, v))


class SubtitleSample extends PanelContainer:
	func _ready() -> void:
		Settings.changed.connect(_fill)
		_fill("", null)
	func _fill(_k: String, _v: Variant) -> void:
		Kit.clear(self)
		add_theme_stylebox_override("panel", VTheme.box(Color("3b4c52"), Color.TRANSPARENT, [0, 0, 0, 0], [10, 26, 10, 26]))
		if Settings.get_value("accessibility/subtitles"):
			add_child(Subtitles.make_line("Hydrophone", "Propellers heard, bearing 040."))
		else:
			add_child(Kit.label("Subtitles are off.", "Quiet"))


class StatusSwatches extends VBoxContainer:
	func _ready() -> void:
		add_theme_constant_override("separation", 8)
		Settings.changed.connect(_fill)
		_fill("", null)
	func _fill(_k: String, _v: Variant) -> void:
		Kit.clear(self)
		for kind: Array in [["good", "In order"], ["caution", "Needs care"], ["danger", "Danger"], ["info", "Report"]]:
			var line := PanelContainer.new()
			line.add_theme_stylebox_override("panel", VTheme.box(VTheme.colour("steel"), VTheme.colour(kind[0]), [6, 0, 0, 0], [14, 6, 14, 6]))
			line.add_child(Kit.label(kind[1], ""))
			add_child(line)
