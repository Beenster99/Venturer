class_name PortScreen
extends FilmScreen
## The boat leaving harbour, or coming home.

var place := ""
var home := false
var date := ""                ## The day on which she sails or comes home
var _film: Port
var _view: SubViewportContainer


## Only two harbours have been filmed. Any other port is left and reached on the chart alone.
static func has_film(port_name: String) -> bool:
	return Port.PLACES.has(port_name.to_lower())


func _init(port_name := "Malta", coming_home := false, on := "") -> void:
	super()
	place = port_name.to_lower()
	home = coming_home
	date = on


func build() -> void:
	var black := ColorRect.new()
	black.color = Color.BLACK
	add_child(Kit.full_rect(black))
	_view = SubViewportContainer.new()
	_view.stretch = true
	_view.mouse_filter = MOUSE_FILTER_IGNORE
	Kit.full_rect(_view)
	add_child(_view)
	var picture := SubViewport.new()
	picture.own_world_3d = true
	picture.handle_input_locally = false
	_view.add_child(picture)
	Settings.apply_viewport(picture)
	if _film == null:
		_film = Port.new()
		_film.finished.connect(_end)
		picture.add_child(_film)
		_film.begin(place, Game.session.get("boat_id", "t_class"), home)
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.set_anchors_preset(PRESET_TOP_WIDE if top else PRESET_BOTTOM_WIDE)
		bar.offset_bottom = 84.0 if top else 0.0
		bar.offset_top = 0.0 if top else -84.0
		add_child(bar)

	var words := Kit.column(0, [Kit.label({"malta": "Malta", "lerwick": "Lerwick, Shetland"}[place], "Heading"), Kit.label(Units.date(date), "Quiet")])
	words.set_anchors_preset(PRESET_BOTTOM_LEFT)
	words.grow_vertical = GROW_DIRECTION_BEGIN
	words.offset_left = 96
	words.offset_bottom = -110
	add_child(words)
	var fade := create_tween()
	fade.tween_interval(6.5)
	fade.tween_property(words, "modulate:a", 0.0, 1.5)
	_add_skip_and_dark()
	# The first frames are slow while the harbour is set up, so they pass in the dark
	var open_up := create_tween()
	open_up.tween_interval(0.3)
	open_up.tween_property(_dark, "modulate:a", 0.0, FADE * 1.5)
	_sound("film", [place, home, Port.LENGTH_S])


func alarm(event: Dictionary) -> void:
	if not home:
		super(event)


func _end() -> void:
	if not _ending:
		_sound("film_over", [])
	super()


func _exit_tree() -> void:
	super()
	if not _ending:
		_sound("film_over", [])


func _sound(what: String, args: Array) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method(what):
		audio.callv(what, args)
