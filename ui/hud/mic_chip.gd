class_name MicChip
extends PanelContainer
## Says that the others can hear this player now. With a key that is pressed once, or an open microphone, nothing else would.

func _init() -> void:
	theme_type_variation = "Hud"
	set_anchors_preset(PRESET_BOTTOM_RIGHT)
	grow_horizontal = GROW_DIRECTION_BEGIN
	grow_vertical = GROW_DIRECTION_BEGIN
	offset_right = -40
	offset_bottom = -116      # Above the button for the contact log
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()


func _ready() -> void:
	var dot := Control.new()
	dot.custom_minimum_size = Vector2(16, 16)
	dot.size_flags_vertical = SIZE_SHRINK_CENTER
	dot.mouse_filter = MOUSE_FILTER_IGNORE
	dot.draw.connect(func() -> void: dot.draw_circle(dot.size * 0.5, 7.0, VTheme.colour("good"), true, -1, true))
	add_child(Kit.row(10, [dot, Kit.label("The crew can hear you", "Small")]))


func _process(_delta: float) -> void:
	visible = Net.has_method("is_talking") and not UI.crew.is_alone() and bool(Net.call("is_talking"))
