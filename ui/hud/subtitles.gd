class_name Subtitles
extends VBoxContainer
## What the crew say, from the simulation's finished lines.

const SPEAKERS := {
	"contact_new": "Hydrophone", "contact_lost": "Hydrophone", "contact_regained": "Hydrophone", "contact_identified": "Periscope", "contact_sunk": "Hydrophone",
	"asdic_ping": "Hydrophone", "charge_splash": "Hydrophone", "torpedo_hit": "Hydrophone", "torpedo_missed": "Hydrophone", "torpedo_fired": "Torpedo room",
	"tube_ready": "Torpedo room", "tube_loaded": "Torpedo room", "depth_reached": "Planes", "surfaced": "Planes", "dived": "Planes", "bottomed": "Planes",
	"heading_reached": "Helm", "gun_fired": "Gun crew", "gun_hit": "Gun crew", "leak": "Damage party", "leak_stopped": "Damage party",
	"equipment_damaged": "Damage party", "equipment_repaired": "Damage party", "warning": "First lieutenant", "spotted": "Periscope",
}
const SPOKEN_BY_COMMAND := {"helm": "Helm", "rudder": "Helm", "telegraph": "Helm", "depth": "Planes", "planes": "Planes", "fire": "Torpedo room",
	"tube_ready": "Torpedo room", "tube_load": "Torpedo room", "propulsion": "Motor room", "compressor": "Motor room"}
const NOT_SPOKEN := ["time_changed", "hull_creak", "charge_explosion", "shell_splash", "objective_done", "ended"]


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	grow_horizontal = GROW_DIRECTION_BOTH
	grow_vertical = GROW_DIRECTION_BEGIN
	offset_bottom = -60
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 5)
	mouse_filter = MOUSE_FILTER_IGNORE


static func make_line(speaker: String, text: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", VTheme.box(Color(0, 0, 0, Settings.get_value("accessibility/subtitle_background")), Color.TRANSPARENT, [0, 0, 0, 0], [16, 6, 16, 6], 3))
	var font_size := roundi(VTheme.size(25) * float(Settings.get_value("accessibility/subtitle_size")))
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
		words.add_theme_font_size_override(part, font_size)
	words.add_theme_color_override("default_color", Color.WHITE)
	var width := VTheme.font("sans_bold").get_string_size((speaker + ": " if named else "") + text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	words.custom_minimum_size.x = minf(width + 10, 1000)
	panel.add_child(words)
	return panel


func add_event(event: Dictionary) -> void:
	var text: String = event.get("text", "")
	if text == "" or event.type in NOT_SPOKEN:
		return
	var speaker: String = event.get("speaker", SPEAKERS.get(event.type, ""))
	if event.type == "order_ack":
		speaker = SPOKEN_BY_COMMAND.get(event.get("command", ""), "Control room")
	say(speaker, text)


func say(speaker: String, text: String) -> void:
	if not Settings.get_value("accessibility/subtitles"):
		return
	while get_child_count() > 2:
		var old := get_child(0)
		remove_child(old)
		old.queue_free()
	var line := make_line(speaker, text)
	add_child(line)
	await get_tree().create_timer(clampf(1.8 + text.length() * 0.06, 2.6, 8.0)).timeout
	if is_instance_valid(line):
		line.queue_free()
