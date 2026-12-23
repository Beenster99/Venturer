class_name Stamp
extends Control
## A rubber stamp on a form. Empty text keeps the space so rows stay in line.

var text := ""


func _init(words := "") -> void:
	text = words
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(150, 70)


func _draw() -> void:
	if text == "":
		return
	var ink := VTheme.colour("ink_red", 0.82)
	var font := VTheme.font("plate")
	var font_size := VTheme.size(25)
	var words := text.to_upper()
	var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_set_transform(size * 0.5, deg_to_rad(-5.0))
	var box := Rect2(-width * 0.5 - 12, -font_size * 0.5 - 7, width + 24, font_size + 14)
	draw_rect(box, ink, false, 2.5)
	draw_string(font, Vector2(-width * 0.5, font_size * 0.36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
