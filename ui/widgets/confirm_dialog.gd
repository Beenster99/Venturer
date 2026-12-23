class_name ConfirmDialog
extends Control
## One question, with buttons that say what each will do.

var _no: Button


func setup(title: String, body: String, yes: String, no: String, on_yes: Callable) -> void:
	Kit.full_rect(self)
	mouse_filter = MOUSE_FILTER_STOP
	add_to_group("ui_dialogs")
	var dark := ColorRect.new()
	dark.color = Color(0.01, 0.02, 0.025, 0.72)
	add_child(Kit.full_rect(dark))
	var centre := CenterContainer.new()
	add_child(Kit.full_rect(centre))
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 640
	centre.add_child(panel)
	var col := Kit.column(14)
	panel.add_child(col)
	col.add_child(Kit.label(title, "Heading", true))
	col.add_child(Kit.label(body, "", true))
	col.add_child(Kit.spacer(false, Vector2(0, 10)))
	var buttons := Kit.row(14)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	_no = Kit.button(no, "", queue_free)
	buttons.add_child(_no)
	buttons.add_child(Kit.button(yes, "Primary", func() -> void:
		queue_free()
		on_yes.call()))
	col.add_child(buttons)


func _ready() -> void:
	Kit.appear(self, 0.12)
	UI.quiet_focus.call_deferred(_no)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		UI.sound("back")
		queue_free()
		get_viewport().set_input_as_handled()
