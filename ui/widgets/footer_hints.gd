class_name FooterHints
extends HBoxContainer
## The line of buttons along the bottom of a screen. Follows keyboard or controller.

const MENU_KEYS := {
	"ui_accept": ["Enter", "A", "Cross"], "ui_cancel": ["Esc", "B", "Circle"],
	"ui_left_right": ["← →", "D-pad", "D-pad"], "page": ["Q E", "LB RB", "L1 R1"],
	"reset": ["R", "X", "Square"], "search": ["/", "Y", "Triangle"], "bookmark": ["B", "R3", "R3"],
	"share": ["G", "X", "Square"],
}

var entries: Array = []:
	set(value):
		entries = value
		if is_inside_tree():
			_refresh()


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	offset_left = 96
	offset_right = -96
	offset_top = -70
	offset_bottom = -30
	add_theme_constant_override("separation", 12)
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	Settings.device_changed.connect(func(_pad: bool) -> void: _refresh())
	_refresh()


static func menu_key(id: String) -> String:
	if MENU_KEYS.has(id):
		return MENU_KEYS[id][0 if not Settings.using_pad else (2 if Settings.pad_is_playstation else 1)]
	return Settings.key_name(id)


func _refresh() -> void:
	Kit.clear(self)
	for entry: Array in entries:
		add_child(Kit.key_cap(menu_key(entry[0])))
		var words := Kit.label(entry[1], "Small")
		words.add_theme_color_override("font_outline_color", VTheme.colour("night"))   # Over the lit compartment
		words.add_theme_constant_override("outline_size", 10)
		add_child(words)
		add_child(Kit.spacer(false, Vector2(16, 0)))
