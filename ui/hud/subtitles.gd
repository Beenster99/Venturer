class_name Subtitles
extends VBoxContainer
## What the crew say, from the simulation's finished lines.

## The names of the men whose voices are heard, as CrewVoice knows them.
const FROM_BASE := ["wireless", "wireless_sent", "request_received"]     ## the same man, but he has the wireless and not the hydrophone
const SPEAKERS := {"lieutenant": "First lieutenant", "hydrophone": "Hydrophone", "helm": "Helm", "torpedo": "Torpedo room", "engines": "Engine room", "lookout": "Lookout", "stoker": "Stoker", "cook": "Cook"}
const NOT_SPOKEN := ["time_changed", "hull_creak", "charge_explosion", "shell_splash", "objective_done", "ended"]


const FROM_BOTTOM := 60.0
const WIDEST := 1000.0
const CLEAR := 8.0                 ## Between a sheet and the words under it
const LEAST_STRIP := 110.0
const MOST_STRIP := 300.0
const LARGE := 30                  ## Letters from this size on get a third line, or long speech would have to shrink a great deal

var to_the_side := false
var over_bearing := false      ## Something is written along the bottom in the middle, and the words stand above it
var clear_of: Array[Control] = []     ## The notices in the corner, which a long line would run under


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	grow_horizontal = GROW_DIRECTION_BOTH
	grow_vertical = GROW_DIRECTION_BEGIN
	offset_bottom = -FROM_BOTTOM
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 5)
	mouse_filter = MOUSE_FILTER_IGNORE
	CrewVoice.subtitles_follow = true     # So the crew may vary their words, and the line below still matches


static func font_size() -> int:
	return roundi(VTheme.size(25) * float(Settings.get_value("accessibility/subtitle_size")))


## How much of the screen a sheet or a board leaves free along the bottom: two or three lines of speech, in the size the player reads.
static func strip() -> float:
	if not Settings.get_value("accessibility/subtitles"):
		return LEAST_STRIP
	return clampf(_tall(font_size(), 2 if font_size() < LARGE else 3) + CLEAR * 2.0, LEAST_STRIP, MOST_STRIP)


## A box of so many lines of speech, with its edges.
static func _tall(letters: int, lines: int) -> float:
	return _line(letters) * lines + 12.0


static func _line(letters: int) -> float:
	return ceilf(maxf(VTheme.font("sans_bold").get_height(letters), VTheme.font("sans").get_height(letters)) * 1.06) + 3.0


## With a board or the chart up, only the newest words stay, under the sheet and beside the keys for it.
func _under_sheet() -> void:
	var screen := get_parent_area_size()
	var left := 96.0
	for part: Node in UI.panel.get_children():
		if part is FooterHints:
			left += (part as Control).get_combined_minimum_size().x + 12.0
	var right := screen.x - 96.0
	for other: Control in clear_of:
		if other.is_visible_in_tree():
			right = minf(right, other.position.x - 12.0)
	var room := Vector2(right - left, strip() - CLEAR * 2.0)
	for line: Control in get_children():
		line.visible = line == get_child(-1)
		if line.visible:
			_fit(line, room)
	if size != get_combined_minimum_size():
		reset_size()
	position = Vector2(clampf(left + (room.x - size.x) * 0.5, left, maxf(left, right - size.x)), screen.y - strip() + CLEAR + (room.y - size.y) * 0.5)


## Wraps a line to the room there is. Only words that are still too long for it are written smaller.
func _fit(line: Control, room: Vector2) -> void:
	if line.get_meta("room", Vector2.ZERO) == room:
		return
	line.set_meta("room", room)
	var words := line.get_child(0) as RichTextLabel
	var letters := font_size()
	var plain := words.get_parsed_text()
	var font := VTheme.font("sans_bold")
	var width := WIDEST if room == Vector2.ZERO else minf(WIDEST, room.x - 32.0)
	while room != Vector2.ZERO and letters > 16 and _tall(letters, roundi(font.get_multiline_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, width - 8.0, letters).y / font.get_height(letters))) > room.y:
		letters -= 1
	for part: String in ["normal_font_size", "bold_font_size"]:
		words.add_theme_font_size_override(part, letters)
	words.custom_minimum_size.x = minf(font.get_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x + 10.0, width)


func _process(_delta: float) -> void:
	if UI.panel != null:
		_under_sheet()
		return
	for line: Control in get_children():
		line.visible = true
		_fit(line, Vector2.ZERO)
	var aside := 560.0 if to_the_side else 0.0
	if not is_equal_approx(position.x + size.x * 0.5 - get_parent_area_size().x * 0.5, aside):
		position.x = get_parent_area_size().x * 0.5 + aside - size.x * 0.5
	position.y = get_parent_area_size().y - bottom_for(size.x) - size.y


## How far up the words end: above any notice in the corner that the widest line would reach.
func bottom_for(width: float) -> float:
	var up := FROM_BOTTOM if not over_bearing else 2.0 * FROM_BOTTOM
	for other: Control in clear_of:
		if other.is_visible_in_tree() and position.x + width + 12.0 > other.position.x:
			up = maxf(up, get_parent_area_size().y - other.position.y + 8.0)
	return up

func _ready() -> void:
	Audio.overheard.connect(overhear)


static func make_line(speaker: String, text: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", VTheme.box(Color(0, 0, 0, Settings.get_value("accessibility/subtitle_background")), Color.TRANSPARENT, [0, 0, 0, 0], [16, 6, 16, 6], 3))
	var letters := font_size()
	var words := RichTextLabel.new()
	words.theme_type_variation = "Speech"
	words.bbcode_enabled = true
	words.fit_content = true
	words.scroll_active = false
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var named: bool = Settings.get_value("accessibility/speaker_names") and speaker != ""
	words.text = ("[b][color=#%s]%s:[/color][/b] " % [VTheme.colour("brass").to_html(false), speaker] if named else "") + text
	for part: String in ["normal_font_size", "bold_font_size"]:
		words.add_theme_font_size_override(part, letters)
	words.add_theme_color_override("default_color", Color.WHITE)
	var width := VTheme.font("sans_bold").get_string_size((speaker + ": " if named else "") + text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	words.custom_minimum_size.x = minf(width + 10, WIDEST)
	panel.add_child(words)
	return panel


func add_event(event: Dictionary) -> void:
	var text: String = event.get("text", "")
	if text == "" or event.type in NOT_SPOKEN:
		return
	var surfaced: bool = Net.snapshot.get("boat", {}).get("surfaced", false)
	var speaker: String = SPEAKERS.get(CrewVoice.who_says(event, surfaced), "")
	if speaker == "Lookout" and not surfaced:
		speaker = "Periscope"
	if speaker == "Hydrophone" and event.type in FROM_BASE:
		speaker = "Telegraphist"
	say(speaker, CrewVoice.wording(event, surfaced))


## Talk among the crew, which carries no news: quieter, and never in the way of a report.
func overhear(who: String, text: String) -> void:
	if not Settings.get_value("accessibility/idle_talk") or get_children().any(func(c: Node) -> bool: return not c.has_meta("idle")):
		return
	say(SPEAKERS.get(who, "Sailor"), text, true)


func say(speaker: String, text: String, idle := false) -> void:
	if not Settings.get_value("accessibility/subtitles"):
		return
	if not idle:
		for child in get_children():
			if child.has_meta("idle"):
				remove_child(child)
				child.queue_free()
	while get_child_count() > 2:
		var old := get_child(0)
		remove_child(old)
		old.queue_free()
	var line := make_line(speaker, text)
	if idle:
		line.set_meta("idle", true)
		line.modulate.a = 0.72
	add_child(line)
	await get_tree().create_timer(clampf(1.8 + text.length() * 0.06, 2.6, 8.0)).timeout
	if is_instance_valid(line):
		line.queue_free()
