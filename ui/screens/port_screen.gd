class_name PortScreen
extends Screen
## The boat leaving harbour, or coming home: a short film each player sees, or skips, for themselves.
## The patrol goes on meanwhile and nobody waits for anybody else.

signal over

const FADE := 0.9

var place := ""
var home := false
var _film: Port
var _dark: ColorRect
var _view: SubViewportContainer
var _ending := false


## Only two harbours have been filmed. From any other port the campaign goes straight to sea.
static func wanted(theatre := "") -> bool:
	if UI.campaign.running() and not UI.campaign.view().port.name.to_lower() == Port.for_theatre(theatre):
		return false
	return Settings.get_value("gameplay/harbour_films") and DisplayServer.get_name() != "headless"


func _init(theatre := "mediterranean", coming_home := false) -> void:
	super()
	place = Port.for_theatre(theatre)
	home = coming_home
	hints = []
	show_footer = false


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

	var date: String = Net.snapshot.get("clock", {}).get("date", "")
	var words := Kit.column(0, [Kit.label({"malta": "Malta", "lerwick": "Lerwick, Shetland"}[place], "Heading"), Kit.label(Units.date(date), "Quiet")])
	words.set_anchors_preset(PRESET_BOTTOM_LEFT)
	words.grow_vertical = GROW_DIRECTION_BEGIN
	words.offset_left = 96
	words.offset_bottom = -110
	add_child(words)
	var fade := create_tween()
	fade.tween_interval(6.5)
	fade.tween_property(words, "modulate:a", 0.0, 1.5)
	var skip := Kit.button("Skip", "Slot", _end)
	skip.name = "Skip"
	skip.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	skip.grow_horizontal = GROW_DIRECTION_BEGIN
	skip.grow_vertical = GROW_DIRECTION_BEGIN
	skip.offset_right = -96
	skip.offset_bottom = -20
	add_child(skip)

	_dark = ColorRect.new()
	_dark.color = Color.BLACK
	_dark.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(Kit.full_rect(_dark))
	# The first frames are slow while the harbour is set up, so they pass in the dark
	var open_up := create_tween()
	open_up.tween_interval(0.3)
	open_up.tween_property(_dark, "modulate:a", 0.0, FADE * 1.5)
	get_tree().root.disable_3d = true      # The boat's rooms are out of sight, so they need not be drawn
	_sound("film", [place, home, Port.LENGTH_S])


## The text size may change while the film runs, but it should not start again.
func rebuild() -> void:
	if not _built:
		super()


func first_focus() -> Control:
	return find_child("Skip", true, false) as Control


func on_back() -> bool:
	_end()
	return true


func _end() -> void:
	if _ending:
		return
	_ending = true
	_sound("film_over", [])
	var close := create_tween()
	close.tween_property(_dark, "modulate:a", 1.0, FADE * 0.6)
	close.tween_callback(func() -> void:
		if UI.top() == self:
			UI.pop()
		over.emit())


func _exit_tree() -> void:
	get_tree().root.disable_3d = false
	if not _ending:
		_sound("film_over", [])


## Something is happening to the boat, so everybody is needed.
func alarm(event: Dictionary) -> void:
	if not home and event.get("severity", "") == "alarm":
		_end()


func _sound(what: String, args: Array) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method(what):
		audio.callv(what, args)
