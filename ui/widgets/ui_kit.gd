class_name Kit
extends RefCounted
## Short builders for the pieces every screen is made from.


static func label(text: String, style := "", wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = style
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(text: String, style: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = style
	b.pressed.connect(pressed)
	sounds(b)
	return b


## Audio plays hover and press sounds for every button. This chooses the press sound.
static func sounds(b: BaseButton, press := "click") -> void:
	b.set_meta("sound", press)


static func column(gap := 0, children: Array = []) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	for child: Node in children:
		c.add_child(child)
	return c


static func row(gap := 0, children: Array = []) -> HBoxContainer:
	var c := HBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	for child: Node in children:
		c.add_child(child)
	return c


static func margin(child: Control, left: int, top := -1, right := -1, bottom := -1) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_top", left if top < 0 else top)
	m.add_theme_constant_override("margin_right", left if right < 0 else right)
	m.add_theme_constant_override("margin_bottom", (left if top < 0 else top) if bottom < 0 else bottom)
	m.add_child(child)
	return m


## One line that has to stay one line: the letters get smaller, down to two thirds, before any are cut.
static func shrink_to_fit(l: Control, edges := 0.0) -> void:
	var fit := func() -> void:
		if not l.is_inside_tree() or l.get_meta("fitting", false):
			return
		l.set_meta("fitting", true)   # A new size of letters can itself resize the label
		l.remove_theme_font_size_override("font_size")
		var full: int = l.get_theme_font_size("font_size")
		var wide := l.get_theme_font("font").get_string_size(l.get("text"), HORIZONTAL_ALIGNMENT_LEFT, -1, full).x + 2.0
		var room := l.size.x - edges
		var best: int = full if wide <= room or room <= 0.0 else maxi(floori(full * room / wide), roundi(full * 0.66))
		if best != l.get_theme_font_size("font_size"):
			l.add_theme_font_size_override("font_size", best)
		l.set_meta("fitting", false)
	l.resized.connect(fit)
	l.set_meta("fit", fit)


static func spacer(expand := true, minimum := Vector2.ZERO) -> Control:
	var s := Control.new()
	s.custom_minimum_size = minimum
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return s


static func fill(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func full_rect(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


static func scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	fill(s)
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s


static func key_cap(text: String) -> PanelContainer:
	var cap := PanelContainer.new()
	cap.theme_type_variation = "KeyCap"
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(text, "KeyCapText")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = 14
	cap.add_child(l)
	return cap


static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


## Fade a control in with a small settle, or straight in when motion is reduced.
static func appear(c: Control, seconds := 0.18) -> void:
	c.show()
	c.modulate.a = 0.0
	var tween := c.create_tween().set_ignore_time_scale(true)
	tween.tween_property(c, "modulate:a", 1.0, seconds)
