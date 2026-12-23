class_name Screen
extends Control
## Base for every full-size screen. UI keeps a stack of them; Escape or B goes back one.

var hints: Array = [["ui_accept", "Select"], ["ui_cancel", "Back"]]  ## Footer: [action, words]
var show_footer := true
var _built := false


func _init() -> void:
	Kit.full_rect(self)
	mouse_filter = MOUSE_FILTER_STOP


## Make the controls. Called again when the text size or lettering changes.
func build() -> void:
	pass


## The control that should have the focus first.
func first_focus() -> Control:
	return null


## Return true if the screen dealt with Back itself.
func on_back() -> bool:
	return false


func rebuild() -> void:
	Kit.clear(self)
	build()
	if show_footer:
		add_child(_footer())
	_built = true


func open() -> void:
	if not _built:
		rebuild()
	Kit.appear(self)
	focus_first()


func focus_first() -> void:
	await get_tree().process_frame
	var target := first_focus()
	if target and target.is_inside_tree() and is_visible_in_tree():
		UI.quiet_focus(target)


func set_hints(new_hints: Array) -> void:
	hints = new_hints
	var old := get_node_or_null("Footer")
	if old:
		old.name = "Old"
		old.queue_free()
		add_child(_footer())


func _footer() -> Control:
	var bar := FooterHints.new()
	bar.name = "Footer"
	bar.entries = hints
	return bar


## A dark wash that keeps text readable over the harbour or the boat.
func wash(strength := 0.8, from_left := true) -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, VTheme.colour("night", strength))
	gradient.set_color(1, VTheme.colour("night", strength * 0.12 if from_left else strength))
	if from_left:
		gradient.add_point(0.42, VTheme.colour("night", strength * 0.72))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 512
	texture.height = 8
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = MOUSE_FILTER_IGNORE
	return Kit.full_rect(rect)
