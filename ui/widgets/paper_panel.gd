class_name PaperPanel
extends PanelContainer
## A sheet of paper that holds other controls. `fold` draws a spine or crease at that fraction.

const SHADER := preload("res://ui/shaders/paper.gdshader")

var _sheet := ColorRect.new()
var _material := ShaderMaterial.new()


func _init(pad := 36, fold := 0.0) -> void:
	add_theme_stylebox_override("panel", VTheme.box(Color.TRANSPARENT, Color.TRANSPARENT, [0, 0, 0, 0], [pad, pad, pad, pad]))
	_material.shader = SHADER
	_material.set_shader_parameter("fold", fold)
	_sheet.material = _material
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet, false, Node.INTERNAL_MODE_FRONT)


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		fit_child_in_rect(_sheet, Rect2(Vector2.ZERO, size))
		_material.set_shader_parameter("size", size)
	elif what == NOTIFICATION_THEME_CHANGED:
		_material.set_shader_parameter("base", VTheme.colour("paper"))
		_material.set_shader_parameter("shade", VTheme.colour("paper_shade").darkened(0.22))
		_material.set_shader_parameter("wear", 0.0 if VTheme.high_contrast else 1.0)
	elif what == NOTIFICATION_DRAW:
		# A soft shadow so the sheet sits on whatever is behind it.
		for i in 7:
			draw_rect(Rect2(Vector2(-i, 4 - i), size + Vector2(i * 2, i * 2 + 3)), Color(0, 0, 0, 0.055), true)

