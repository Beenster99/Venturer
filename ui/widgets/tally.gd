class_name Tally
extends Control
## The game's name as a sailor's cap ribbon: gold wire on black silk.

var _ribbon := ColorRect.new()
var _text := Label.new()


func _init(words := "Venturer") -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(1080, 132)
	var silk := ShaderMaterial.new()
	silk.shader = preload("res://ui/shaders/ribbon.gdshader")
	_ribbon.material = silk
	_ribbon.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_ribbon)
	var wire := ShaderMaterial.new()
	wire.shader = preload("res://ui/shaders/tally.gdshader")
	_text.material = wire
	_text.text = words.to_upper()
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_text)


func _ready() -> void:
	resized.connect(_place)
	_place()


func _place() -> void:
	_ribbon.size = size
	(_ribbon.material as ShaderMaterial).set_shader_parameter("size", size)
	_text.position = Vector2(130, 0)
	_text.size = size


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_text.add_theme_font_override("font", VTheme.font("tally"))
		_text.add_theme_font_size_override("font_size", 84)
