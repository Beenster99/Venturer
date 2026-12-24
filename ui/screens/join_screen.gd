class_name JoinScreen
extends Screen
## Type the host's code, see progress, and land in the lobby.

const LONGEST := 1024     ## A long code is many times the usual one

var _code: LineEdit
var _go: Button
var _status: Label
var _busy := false


func _init() -> void:
	super()
	hints = [["ui_accept", "Join"], ["ui_cancel", "Back"]]


func build() -> void:
	add_child(wash(0.8))
	var box := Kit.column(18)
	box.position = Vector2(134, 190)
	box.custom_minimum_size.x = 720
	add_child(box)
	box.add_child(Kit.label("Join a crew", "Display"))
	var intro := Kit.label("Ask the host for the code shown in their lobby.", "Quiet", true)
	box.add_child(intro)
	box.add_child(Kit.spacer(false, Vector2(0, 14)))
	_code = LineEdit.new()
	_code.placeholder_text = "Code"
	_code.max_length = LONGEST
	_code.context_menu_enabled = true
	_code.custom_minimum_size = Vector2(620, 84)
	_code.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_code.add_theme_font_override("font", VTheme.font("sans_bold"))
	_code.add_theme_font_size_override("font_size", VTheme.size(40))
	_code.text = Settings.get_profile("crew", "last_code", "")
	_code.text_submitted.connect(func(_t: String) -> void: _join())
	_code.text_changed.connect(func(_t: String) -> void: _refresh())
	box.add_child(_code)
	var buttons := Kit.row(16)
	_go = Kit.button("Join", "Primary", _join)
	buttons.add_child(_go)
	buttons.add_child(Kit.button("Paste the code", "", func() -> void:
		_code.text = DisplayServer.clipboard_get().strip_edges().left(LONGEST)
		_refresh()))
	box.add_child(buttons)
	_status = Kit.label("", "", true)
	_status.custom_minimum_size.x = 700
	box.add_child(_status)
	box.add_child(ConnectionScreen.way_in(""))
	if not UI.crew.join_failed.is_connected(_on_failed):
		UI.crew.join_failed.connect(_on_failed)
		UI.crew.connection_text.connect(_on_text)
		UI.crew.connection_changed.connect(_on_state)
	_refresh()


func first_focus() -> Control:
	return _code


func on_back() -> bool:
	if _busy:
		_busy = false
		UI.crew.leave()
		_status.text = ""
		_refresh()
		return true
	return false


func _refresh() -> void:
	_go.disabled = _busy or _code.text.strip_edges().length() < 3
	_code.editable = not _busy
	_go.text = "Joining" if _busy else "Join"


func _join() -> void:
	if _busy or _code.text.strip_edges().length() < 3:
		return
	_busy = true
	_status.remove_theme_color_override("font_color")
	_status.text = "Looking for the boat"
	_refresh()
	UI.crew.join(_code.text.strip_edges())


func _on_text(text: String) -> void:
	if _busy:
		_status.text = text


func _on_failed(reason: String) -> void:
	_busy = false
	_status.text = reason
	_status.add_theme_color_override("font_color", VTheme.colour("caution"))
	UI.sound("warning")
	_refresh()
	focus_first()


func _on_state(state: String) -> void:
	if _busy and state == "lobby":
		_busy = false
		# A long code has the host's address in it, so it is used once and not kept
		var code := _code.text.strip_edges()
		Settings.set_profile("crew", "last_code", code if code.length() <= 16 else "")
		UI.pop()
		UI.push(LobbyScreen.new())
