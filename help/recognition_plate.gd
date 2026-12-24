class_name RecognitionPlate
extends Control
## A ship as the recognition book shows her: a black side view and a view from fine on the bow,
## drawn from the same model that is out there on the sea.

static var _cache: Dictionary = {}

var ship_id := ""
var _views: Array[Texture2D] = []


func _init(id: String) -> void:
	ship_id = id
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_horizontal = SIZE_EXPAND_FILL
	custom_minimum_size.y = 560 if has_picture(id) else 0


static func plate_path(id: String) -> String:
	var own := "res://help/plates/%s.png" % id
	# Some ships are drawn out there with the model of a near sister
	return own if ResourceLoader.exists(own) else "res://help/plates/%s.png" % Library.data("ships", id).get("model", id)


static func has_picture(id: String) -> bool:
	return ResourceLoader.exists(plate_path(id))


func _ready() -> void:
	if has_picture(ship_id):
		_views.append(load(plate_path(ship_id)))
	resized.connect(queue_redraw)


func _draw() -> void:
	if _views.is_empty():
		return
	var t := _views[0]
	var zoom := minf(size.x / t.get_width(), size.y / t.get_height())
	var s := t.get_size() * zoom
	draw_texture_rect(t, Rect2((size - s) * 0.5, s), false, VTheme.colour("ink"))
