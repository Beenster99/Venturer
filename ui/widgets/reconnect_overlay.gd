class_name ReconnectOverlay
extends Control
## Shown while the link to the host is down. It clears by itself when the link comes back.

var _text: Label


func _ready() -> void:
	Kit.full_rect(self)
	add_to_group("ui_dialogs")
	var dark := ColorRect.new()
	dark.color = Color(0.01, 0.02, 0.025, 0.66)
	add_child(Kit.full_rect(dark))
	var centre := CenterContainer.new()
	add_child(Kit.full_rect(centre))
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 720
	centre.add_child(panel)
	var col := Kit.column(14)
	panel.add_child(col)
	col.add_child(Kit.label("Lost touch with the boat", "Heading"))
	col.add_child(Kit.label("Trying again by itself. Your place is kept, and a sailor has your station.", "", true))
	_text = Kit.label("", "Quiet", true)
	col.add_child(_text)
	var leave := Kit.button("Leave the patrol", "", func() -> void: UI.leave_requested.emit())
	leave.size_flags_horizontal = SIZE_SHRINK_END
	col.add_child(leave)
	UI.crew.connection_text.connect(func(t: String) -> void: _text.text = t)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UI.quiet_focus.call_deferred(leave)
