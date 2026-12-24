class_name SoundCues
extends Control
## For players who cannot hear well: marks where an important sound came from, on a ring around the
## centre of the view. Only ever shows what was audible aboard, and its bearing as heard.

const KINDS := {
	"asdic_ping": ["Asdic", "danger"], "charge_splash": ["Splash", "danger"], "charge_explosion": ["Explosion", "danger"],
	"torpedo_hit": ["Explosion", "good"], "gun_fired": ["Gunfire", "caution"], "shell_splash": ["Shell splash", "caution"],
	"contact_new": ["Propellers", "info"], "contact_regained": ["Propellers", "info"], "leak": ["Water coming in", "caution"],
	"hull_creak": ["Hull creaking", "caution"], "wire_scrape": ["Scraping along the hull", "danger"], "propeller_change": ["Propellers", "info"],
}
var _marks: Array[Dictionary] = []


func _init() -> void:
	Kit.full_rect(self)
	mouse_filter = MOUSE_FILTER_IGNORE


func add_event(event: Dictionary) -> void:
	if not Settings.get_value("accessibility/sound_cues") or not KINDS.has(event.type):
		return
	_marks = _marks.filter(func(m: Dictionary) -> bool: return m.type != event.type)
	_marks.append({"type": event.type, "left": 3.2, "bearing": event.get("bearing_deg", null)})


func _process(delta: float) -> void:
	if _marks.is_empty():
		return
	for mark in _marks:
		mark.left -= delta
	_marks = _marks.filter(func(m: Dictionary) -> bool: return m.left > 0.0)
	queue_redraw()


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	# The boat never turns in its own space: bow is -Z. The ring is relative to where you look.
	var facing := rad_to_deg(-camera.global_rotation.y) if camera else 0.0
	var heading: float = Net.snapshot.get("boat", {}).get("heading_deg", 0.0)
	var font := VTheme.font("sans_medium")
	var font_size := VTheme.size(22)
	var centre := size * 0.5
	var row := 0
	for mark in _marks:
		var c := VTheme.colour(KINDS[mark.type][1], clampf(mark.left, 0.0, 1.0))
		var words: String = KINDS[mark.type][0]
		var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		if mark.bearing == null:
			draw_string(font, Vector2(centre.x - width * 0.5, size.y * 0.24 + row * font_size * 1.5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, c)
			row += 1
			continue
		var angle := deg_to_rad(float(mark.bearing) - heading - facing)
		var dir := Vector2(sin(angle), -cos(angle))
		var radius := size.y * 0.36
		var at := centre + dir * radius
		draw_arc(centre, radius, angle - PI * 0.5 - 0.16, angle - PI * 0.5 + 0.16, 20, c, 6.0, true)
		draw_colored_polygon([at + dir * 22, at + dir.orthogonal() * 10 + dir * 6, at - dir.orthogonal() * 10 + dir * 6], c)
		var text_at := centre + dir * (radius - 44) + Vector2(-width * 0.5, 8)
		draw_string_outline(font, text_at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0, 0, 0, 0.7 * c.a))
		draw_string(font, text_at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, c)
