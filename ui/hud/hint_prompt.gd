class_name HintPrompt
extends PanelContainer
## One suggestion at a time: the next step in the job at hand. A job done a few times stops being
## suggested, and the player can bring them all back in settings.

const LEARNED_AFTER := 3
const HOLD := 2.0          ## A suggestion must stay true this long before it shows.

var _text: RichTextLabel
var _current := ""
var _waiting := ""
var _waiting_since := 0.0


func _init() -> void:
	theme_type_variation = "Hud"
	set_anchors_preset(PRESET_CENTER_BOTTOM)
	grow_horizontal = GROW_DIRECTION_BOTH
	grow_vertical = GROW_DIRECTION_BEGIN
	offset_bottom = -210
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()


func _ready() -> void:
	_text = RichTextLabel.new()
	_text.theme_type_variation = "Speech"
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.mouse_filter = MOUSE_FILTER_IGNORE
	_text.add_theme_font_size_override("normal_font_size", VTheme.size(23))
	_text.add_theme_font_size_override("bold_font_size", VTheme.size(23))
	add_child(_text)


static func times_done(id: String) -> int:
	return Settings.get_profile("hints", id, 0)


func update(snapshot: Dictionary, station: StringName) -> void:
	var found := {}
	if Settings.get_value("gameplay/hint_level") == "full":
		for hint: Dictionary in HintRules.for_state(snapshot, station):
			if times_done(hint.id) < LEARNED_AFTER:
				found = hint
				break
	var id: String = found.get("id", "")
	if id != _waiting:
		_waiting = id
		_waiting_since = Time.get_ticks_msec() / 1000.0
	if id == _current:
		if id != "":
			_fill(found.text)
		return
	if id == "" or Time.get_ticks_msec() / 1000.0 - _waiting_since >= HOLD:
		_current = id
		if id == "":
			hide()
		else:
			_fill(found.text)
			Kit.appear(self, 0.4)
			UI.sound("hint")


## The text measures its height at whatever width it had before, so a new hint can first ask for far too much room.
func _process(_delta: float) -> void:
	if visible and size.y > get_combined_minimum_size().y + 1.0:
		reset_size()


func _fill(text: String) -> void:
	var keyed := RegEx.create_from_string("\\{key:([a-z_]+)\\}")
	var out := text
	for found in keyed.search_all(text):
		out = out.replace(found.get_string(), "[b][color=#%s]%s[/color][/b]" % [VTheme.colour("brass").to_html(false), Settings.key_name(found.get_string(1))])
	if _text.text == out:
		return
	var width := VTheme.font("sans_bold").get_string_size(Library.fill_keys(text), HORIZONTAL_ALIGNMENT_LEFT, -1, VTheme.size(23)).x
	_text.custom_minimum_size.x = minf(width + 10, 780)
	_text.size.x = _text.custom_minimum_size.x
	_text.text = out
	reset_size.call_deferred()


## The crew carried out an order: that is how a job counts as done.
func learn_from(event: Dictionary) -> void:
	var id := HintRules.learned_by(event)
	if id != "" and times_done(id) < LEARNED_AFTER:
		Settings.set_profile("hints", id, times_done(id) + 1)
