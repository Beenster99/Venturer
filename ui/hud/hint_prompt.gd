class_name HintPrompt
extends PanelContainer
## One suggestion at a time: the next step in the job at hand. A job done a few times stops being
## suggested, and the player can bring them all back in settings.

const LEARNED_AFTER := 3
const TEXT := 20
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
	_text.add_theme_font_size_override("normal_font_size", VTheme.size(TEXT))
	_text.add_theme_font_size_override("bold_font_size", VTheme.size(TEXT))
	add_child(_text)


var words: Subtitles       ## What it has to stay clear of
var above := 210.0        ## Its distance from the bottom
var beside := false        ## At the left, so the glass of the periscope stays clear
var _narrow := false


static func times_done(id: String) -> int:
	return Settings.get_profile("hints", id, 0)


func update(snapshot: Dictionary, station: StringName, view := "") -> void:
	var found := {}
	if not (UI.panel is ChartPanel) and Settings.get_value("gameplay/hint_level") == "full":
		for hint: Dictionary in HintRules.for_view(snapshot, station, view):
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
	if visible:       # Its size follows the words, and the anchors alone let it creep up and to one side
		position.y = roundf(get_parent_area_size().y - maxf(Subtitles.strip() + 14.0 if UI.panel else above, _over_words()) - size.y)
		position.x = 40.0 if beside else roundf((get_parent_area_size().x - size.x) * 0.5)


## What the crew say may stand higher than usual, and the hint then stands above it.
func _over_words() -> float:
	if words == null or beside or UI.panel or not words.get_children().any(func(line: Control) -> bool: return line.visible):
		return 0.0
	return get_parent_area_size().y - words.position.y + 14.0


func _fill(text: String) -> void:
	var keyed := RegEx.create_from_string("\\{key:([a-z_]+)\\}")
	var out := text
	for found in keyed.search_all(text):
		out = out.replace(found.get_string(), "[b][color=#%s]%s[/color][/b]" % [VTheme.colour("brass").to_html(false), Settings.key_name(found.get_string(1))])
	if _text.text == out and _narrow == beside:
		return
	_narrow = beside
	var width := VTheme.font("sans_bold").get_string_size(Library.fill_keys(text), HORIZONTAL_ALIGNMENT_LEFT, -1, VTheme.size(TEXT)).x
	_text.custom_minimum_size.x = minf(width + 10, 440 if beside else 780)
	_text.size.x = _text.custom_minimum_size.x
	_text.text = out
	reset_size.call_deferred()


## Some things are learned by doing them once.
static func learned(id: String) -> void:
	if times_done(id) < LEARNED_AFTER:
		Settings.set_profile("hints", id, LEARNED_AFTER)


## The crew carried out an order: that is how a job counts as done.
func learn_from(event: Dictionary) -> void:
	var id := HintRules.learned_by(event)
	if id != "" and times_done(id) < LEARNED_AFTER:
		Settings.set_profile("hints", id, times_done(id) + 1)
