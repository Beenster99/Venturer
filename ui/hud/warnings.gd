class_name Warnings
extends VBoxContainer
## What is going wrong, why, and what helps. Stays until the simulation says it has passed.

var _shown: Dictionary = {}   ## id -> panel
var _pages: Array[String] = []


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	offset_left = 40
	offset_top = 40
	offset_right = 500
	add_theme_constant_override("separation", 8)
	mouse_filter = MOUSE_FILTER_IGNORE


func update(snapshot: Dictionary) -> void:
	var active: Array = snapshot.get("warnings", []) if Settings.get_value("gameplay/hint_level") != "off" else []
	if Settings.shared_value("gameplay/firing_aids") != "full":
		active = active.filter(func(w: Dictionary) -> bool: return w.id != "solution_stale")
	var ids: Array = active.map(func(w: Dictionary) -> String: return w.id)
	_pages.clear()
	for id: String in _shown.keys():
		if not id in ids:
			_shown[id].queue_free()
			_shown.erase(id)
	for warning: Dictionary in active:
		var guide := ControlGuide.warning(warning.id, snapshot)
		_pages.append(guide.page)
		if _shown.has(warning.id):
			(_shown[warning.id].get_meta("detail") as Label).text = guide.detail
		elif _shown.size() < 3:
			_shown[warning.id] = _make(guide)


func top_page() -> String:
	return _pages[0] if not _pages.is_empty() else ""


func _make(guide: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", VTheme.box(VTheme.colour("night", 0.78 if not VTheme.high_contrast else 1.0), VTheme.colour(guide.kind), [6, 0, 0, 0], [18, 12, 18, 12]))
	var col := Kit.column(3)
	col.add_child(Kit.label(guide.title, "Strong", true))
	var detail := Kit.label(guide.detail, "Small", true)
	detail.add_theme_color_override("font_color", VTheme.colour("bone", 0.85))
	col.add_child(detail)
	panel.add_child(col)
	panel.set_meta("detail", detail)
	add_child(panel)
	Kit.appear(panel, 0.3)
	return panel
