class_name Notices
extends VBoxContainer
## Short messages at the top right that leave by themselves.

var offered_page := ""


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	offset_left = -580
	offset_right = -40
	offset_top = 40
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)


func add(text: String, kind := "info", seconds := 5.5) -> void:
	for old in get_children():
		if old.get_meta("text", "") == text:
			return
	while get_child_count() > 3:
		var first := get_child(0)
		remove_child(first)
		first.queue_free()
	var panel := PanelContainer.new()
	panel.set_meta("text", text)
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = SIZE_SHRINK_END
	panel.add_theme_stylebox_override("panel", VTheme.box(VTheme.colour("night", 0.92), VTheme.colour(kind), [5, 0, 0, 0], [18, 11, 20, 11]))
	var l := Kit.label(text, "", true)
	l.custom_minimum_size.x = minf(500, VTheme.font("sans").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, VTheme.size(22)).x + 8)
	panel.add_child(l)
	add_child(panel)
	Kit.appear(panel)
	UI.sound("warning" if kind in ["caution", "danger"] else "hint")
	# Long ones stay for as long as it takes to read them
	await get_tree().create_timer(maxf(seconds, text.length() * 0.07), true, false, true).timeout
	if is_instance_valid(panel):
		var tween := panel.create_tween()
		tween.tween_property(panel, "modulate:a", 0.0, 0.4)
		tween.tween_callback(panel.queue_free)


func add_page(from_name: String, page_id: String) -> void:
	offered_page = page_id
	add("%s is showing you “%s” in the handbook. Press %s to read it." % [from_name, HandbookPages.title(page_id), Settings.key_name("accept")], "info", 12.0)
	await get_tree().create_timer(12.0).timeout
	if offered_page == page_id:
		offered_page = ""
