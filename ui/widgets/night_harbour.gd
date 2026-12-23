class_name NightHarbour
extends CanvasLayer
## Backdrop used only when world/harbour.tscn is missing: moonlit water and hills.


func _init() -> void:
	layer = -1
	var rect := ColorRect.new()
	Kit.full_rect(rect)
	var m := ShaderMaterial.new()
	m.shader = preload("res://ui/shaders/night_harbour.gdshader")
	rect.material = m
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.resized.connect(func() -> void: m.set_shader_parameter("aspect", rect.size.x / maxf(rect.size.y, 1.0)))
	add_child(rect)
