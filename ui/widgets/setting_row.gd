class_name SettingRow
extends Button
## One line on a settings page. Left and right change it, Enter steps it on, and the mouse works
## directly on the arrows and the slider.

const VALUE_WIDTH := 440

var row: Dictionary
var compact := false  ## Narrower value, no "Changed" mark. For the lobby.
var _name := Label.new()
var _value := Label.new()
var _changed_mark := Label.new()
var _control: Control
var _options: Array = []


func _init(setting: Dictionary) -> void:
	row = setting
	theme_type_variation = "Row"
	size_flags_horizontal = SIZE_EXPAND_FILL
	focus_mode = FOCUS_ALL
	toggle_mode = false


func _ready() -> void:
	custom_minimum_size.y = VTheme.size(27) + 32
	var line := Kit.row(12)
	Kit.full_rect(line)
	line.offset_left = 6 if compact else 20
	line.offset_right = -14
	line.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(line)
	_name = Kit.label(row.label)
	_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_name.clip_text = true
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Kit.shrink_to_fit(_name)
	line.add_child(_name)
	_changed_mark = Kit.label("Changed", "Small")
	_changed_mark.add_theme_color_override("font_color", VTheme.colour("brass"))
	line.add_child(_changed_mark)
	line.add_child(_make_control())
	pressed.connect(_step_on)
	mouse_entered.connect(func() -> void: UI.sound("hover"))
	focus_entered.connect(func() -> void: UI.sound("hover"))
	Settings.changed.connect(_on_changed)
	refresh()


func _make_control() -> Control:
	var holder := Kit.row(6)
	holder.custom_minimum_size.x = 330 if compact else VALUE_WIDTH
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	holder.alignment = BoxContainer.ALIGNMENT_END
	match row.type as String:
		"slider":
			var bar := SliderBar.new()
			bar.setup(row)
			bar.moved.connect(func(v: float) -> void: _put(v))
			_control = bar
			holder.add_child(Kit.fill(bar))
			_value.custom_minimum_size.x = VTheme.size(84)
			_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_value.size_flags_vertical = SIZE_SHRINK_CENTER
			holder.add_child(_value)
		"toggle", "choice", "device":
			_options = [[false, "Off"], [true, "On"]] if row.type == "toggle" else Settings.options_for(row)
			var left := _arrow("‹", -1)
			var right := _arrow("›", 1)
			_value.size_flags_horizontal = SIZE_EXPAND_FILL
			_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_value.size_flags_vertical = SIZE_SHRINK_CENTER
			_value.clip_text = true
			_value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			Kit.shrink_to_fit(_value)
			holder.add_child(left)
			holder.add_child(_value)
			holder.add_child(right)
		"text":
			var edit := LineEdit.new()
			edit.text = Settings.get_value(row.key)
			edit.max_length = row.max_length
			edit.context_menu_enabled = false
			edit.size_flags_horizontal = SIZE_EXPAND_FILL
			edit.size_flags_vertical = SIZE_SHRINK_CENTER
			edit.text_changed.connect(func(text: String) -> void:
				if text.strip_edges() != "": Settings.set_value(row.key, text.strip_edges()))
			edit.text_submitted.connect(func(_t: String) -> void: grab_focus())
			_control = edit
			holder.add_child(edit)
		"number":
			var box := LineEdit.new()
			box.text = str(Settings.get_value(row.key))
			box.max_length = 5
			box.context_menu_enabled = false
			box.alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.custom_minimum_size.x = 160
			box.size_flags_vertical = SIZE_SHRINK_CENTER
			box.text_submitted.connect(func(_t: String) -> void: grab_focus())
			box.focus_exited.connect(func() -> void:
				if box.text.is_valid_int(): _put(clampi(int(box.text), row.min, row.max))
				box.text = str(Settings.get_value(row.key)))
			_control = box
			holder.add_child(box)
		"action":
			var act := Kit.button(row.button, "Slot", func() -> void: _run_action())
			act.focus_mode = FOCUS_NONE
			act.size_flags_vertical = SIZE_SHRINK_CENTER
			holder.add_child(act)
		"meter":
			_control = MicMeter.new()
			holder.add_child(Kit.fill(_control))
	return holder


func _arrow(sign: String, step: int) -> Button:
	var b := Kit.button(sign, "Arrow", func() -> void: _step(step))
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", VTheme.size(28))
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	return b


func is_available() -> bool:
	if row.has("needs") and Settings.get_value(row.needs[0]) != row.needs[1]:
		return false
	if row.has("needs_not") and Settings.get_value(row.needs_not[0]) == row.needs_not[1]:
		return false
	# Only the host changes what the crew shares while a patrol is running.
	if row.get("shared", false) and UI.crew.state() in ["lobby", "loading", "in_patrol"] and not UI.crew.is_host():
		return false
	return true


func refresh() -> void:
	var on := is_available()
	disabled = not on
	modulate.a = 1.0 if on else 0.42
	_changed_mark.visible = Settings.is_changed(row.key) and on and row.type != "text" and not compact
	if not Settings.items.has(row.key):
		return
	var v: Variant = Settings.shared_value(row.key) if row.get("shared", false) else Settings.get_value(row.key)
	match row.type as String:
		"slider":
			(_control as SliderBar).value = v
			_value.text = format(row, v)
		"number":
			if not _control.has_focus():
				(_control as LineEdit).text = str(v)
		"toggle", "choice", "device":
			_value.text = _label_for(v)
			(_value.get_meta("fit") as Callable).call()


func _label_for(v: Variant) -> String:
	for option: Array in _options:
		if typeof(option[0]) == typeof(v) and option[0] == v:
			return option[1]
	return "Not connected" if row.type == "device" else str(v)


static func format(setting: Dictionary, v: Variant) -> String:
	match setting.get("format", ""):
		"percent": return "%d%%" % roundi(float(v) * 100.0)
		"degrees": return "%d°" % roundi(v)
		"times": return "%.2f×" % v
	return str(v)


func _put(v: Variant) -> void:
	Settings.set_value(row.key, v)


func _step(by: int) -> void:
	if disabled:
		return
	match row.type as String:
		"slider":
			var span: float = row.max - row.min
			var amount: float = maxf(row.step, span / 20.0) if row.step < span / 60.0 else row.step
			_put(clampf(snappedf(float(Settings.get_value(row.key)) + by * amount, row.step), row.min, row.max))
			UI.sound("tick")
		"toggle":
			_put(not Settings.get_value(row.key))
			UI.sound("tick")
		"choice", "device":
			var at := -1
			for i in _options.size():
				if _options[i][0] == Settings.get_value(row.key):
					at = i
			var next := posmod(at + by, _options.size())
			if row.key == "graphics/preset" and _options[next][0] == "custom":
				next = posmod(next + by, _options.size())
			_put(_options[next][0])
			UI.sound("tick")


func _step_on() -> void:
	match row.type as String:
		"toggle", "choice", "device": _step(1)
		"text", "number":
			_control.grab_focus()
			(_control as LineEdit).select_all()
		"action": _run_action()


func _run_action() -> void:
	match row.action as String:
		"reset_hints":
			Settings.clear_profile("hints")
			Settings.clear_profile("stations")
			UI.notice("All hints will show again.")
		"measure_graphics":
			Settings._values["graphics/automatic"] = false
			Settings.set_value("graphics/automatic", true)
			UI.notice("The game will measure again on patrol.")
		"graphics_report":
			UI.tuner.show_report()


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left", true):
		_step(-1)
		accept_event()
	elif event.is_action_pressed("ui_right", true):
		_step(1)
		accept_event()


func _on_changed(_key: String, _v: Variant) -> void:
	refresh()
