class_name FilmScreen
extends Screen
## A short film between two parts of the game. Each player sees, or skips, their own.
## A patrol goes on meanwhile and nobody waits for anybody else.

signal over

const FADE := 0.9
## The first frames of the boat after a film are slow, while every lamp in the room draws its shadows. They pass in the dark.
const WARM_FRAMES := 12

var called_away := false      ## Something happened to the boat, so whatever would follow is not shown either
var last := false             ## No other film follows, so the boat is what comes next
var _dark: ColorRect
var _ending := false


static func wanted() -> bool:
	return Settings.get_value("gameplay/harbour_films") and DisplayServer.get_name() != "headless"


func _init() -> void:
	super()
	hints = []
	show_footer = false


## Opens in the dark and not by fading over the screen before it, which would show the boat for a moment between two films.
func open() -> void:
	if not _built:
		rebuild()
	focus_first()


## The text size may change while the film runs, but it should not start again.
func rebuild() -> void:
	if not _built:
		super()


## Call last in build(): the way out, and the dark that the film opens from and closes to.
func _add_skip_and_dark() -> void:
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
	get_tree().root.disable_3d = true      # What lies behind is out of sight, so it need not be drawn


func first_focus() -> Control:
	return find_child("Skip", true, false) as Control


func on_back() -> bool:
	_end()
	return true


## Something is happening to the boat, so everybody is needed.
func alarm(event: Dictionary) -> void:
	if event.get("severity", "") == "alarm":
		called_away = true
		_end()


func _end() -> void:
	if _ending:
		return
	_ending = true
	var close := create_tween()
	close.tween_property(_dark, "modulate:a", 1.0, FADE * 0.6)
	close.tween_callback(_leave)


func _leave() -> void:
	if (last or called_away) and UI.top() == self:
		var black := ColorRect.new()      # the dark itself may still be lifting, if the film was skipped as it began
		black.color = Color.BLACK
		add_child(Kit.full_rect(black))
		get_tree().root.disable_3d = false
		for i in WARM_FRAMES:
			await get_tree().process_frame
		if not called_away and UI.top() == self:
			var open_up := create_tween()
			open_up.tween_property(self, "modulate:a", 0.0, FADE * 0.6)
			await open_up.finished
	if UI.top() == self:
		UI.pop()
	over.emit()


func _exit_tree() -> void:
	get_tree().root.disable_3d = UI.top() is FilmScreen and UI.top() != self
