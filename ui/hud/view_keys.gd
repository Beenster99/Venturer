class_name ViewKeys
extends VBoxContainer
## What the keys do while a view fills the screen, where no fitting is in sight to look at. Dims once read.

const FOR := {
	"periscope": [["interact", "Take a reading"], ["zoom", "Zoom in or out"], ["control_increase", "Raise"], ["control_decrease", "Lower"], ["contact_log", "Situation and chart"], ["station_exit", "Step back"]],
	"sight": [["interact", "Take a reading"], ["zoom", "Zoom in or out"], ["contact_log", "Situation and chart"], ["station_exit", "Step back"]],
	"binoculars": [["zoom", "Zoom in or out"], ["contact_log", "Situation and chart"], ["station_exit", "Step back"]],
	"gun_deck": [["interact", "Load, then fire"], ["control_increase", "Range up"], ["control_decrease", "Range down"], ["zoom", "Telescope"], ["contact_log", "Situation and chart"], ["station_exit", "Leave the gun"]],
	"gun_light": [["interact", "Hold to fire"], ["zoom", "Zoom in or out"], ["contact_log", "Situation and chart"], ["station_exit", "Leave the gun"]],
	"outside": [["control_increase", "Closer"], ["control_decrease", "Farther"], ["contact_log", "Situation and chart"], ["station_exit", "Back into the boat"]],
}

var _view := ""
var _dim: Tween


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	grow_vertical = GROW_DIRECTION_BEGIN
	offset_left = 40
	offset_bottom = -44
	add_theme_constant_override("separation", 8)
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	Settings.device_changed.connect(func(_pad: bool) -> void: show_for(_view))


func show_for(view: String) -> void:
	_view = view
	Kit.clear(self)
	visible = FOR.has(view) and Settings.get_value("gameplay/hint_level") == "full"
	if not visible:
		return
	for way: Array in FOR[view]:
		add_child(Kit.row(12, [Kit.key_cap(Settings.key_name(way[0])), Kit.label(way[1], "Small")]))
	if _dim:
		_dim.kill()
	modulate.a = 1.0
	_dim = create_tween()
	_dim.tween_property(self, "modulate:a", 0.5, 2.0).set_delay(12.0)
