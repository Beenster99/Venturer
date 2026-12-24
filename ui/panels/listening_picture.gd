class_name ListeningPicture
extends Control
## The hydrophone drawn: on the left a rose of what was heard round the boat, on the right the same over the last ten minutes,
## where a ship that holds her bearing makes a straight line down the sheet.

signal trained(bearing_deg: float)

const FADE_S := 240.0
const KINDS := {"turbine": "turbines", "diesel": "diesels", "steam_recip": "steam engine", "electric": "electric motors", "torpedo": "torpedo", "asdic_ping": "asdic", "explosion": "explosion", "breaking_up": "breaking up", "pump": "pump"}

var _snapshot: Dictionary = {}
var _aim := -1.0
var _paper: ImageTexture      ## The strip of the last ten minutes. Kept, because a texture made while drawing is gone too soon
var _drawn := -1.0


func _init() -> void:
	mouse_default_cursor_shape = CURSOR_CROSS
	clip_contents = true
	mouse_exited.connect(func() -> void:
		_aim = -1.0
		queue_redraw())


func update(s: Dictionary) -> void:
	_snapshot = s
	if is_visible_in_tree():
		_make_paper()
		queue_redraw()


func _hub() -> Vector2:
	return Vector2(minf(size.x * 0.27, size.y * 0.5) + 24.0, size.y * 0.47)


func _reach() -> float:
	return minf(size.x * 0.25, size.y * 0.40)


func _strip() -> Rect2:
	var left := _hub().x + _reach() + 62.0
	return Rect2(left, 58.0, size.x - left - 26.0, size.y - 158.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		var away: Vector2 = event.position - _hub()
		_aim = fposmod(rad_to_deg(atan2(away.x, -away.y)), 360.0) if away.length() < _reach() + 40.0 else -1.0
		if _strip().has_point(event.position):
			_aim = clampf((event.position.x - _strip().position.x) / _strip().size.x, 0.0, 0.999) * 360.0
		queue_redraw()
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _aim >= 0.0:
			trained.emit(_aim)


func _make_paper() -> void:
	if HydrophoneLog.rows.is_empty() or HydrophoneLog.rows[-1].t == _drawn and _paper != null:
		return
	_drawn = HydrophoneLog.rows[-1].t
	var picture := Image.create_empty(HydrophoneLog.BINS, HydrophoneLog.ROWS, false, Image.FORMAT_RGBA8)
	var glow := VTheme.colour("good")
	for r in HydrophoneLog.rows.size():
		var heard: PackedFloat32Array = HydrophoneLog.rows[-1 - r].heard
		for x in HydrophoneLog.BINS:
			if heard[x] >= 0.0:
				picture.set_pixel(x, r, Color(glow, 0.16 + 0.84 * sqrt(heard[x])))
	_paper = ImageTexture.create_from_image(picture)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), VTheme.colour("night"))
	var font := VTheme.font("sans")
	var fs := VTheme.size(17)
	var fog := VTheme.colour("fog")
	var sound: Dictionary = _snapshot.get("hydrophone", {})
	var boat: Dictionary = _snapshot.get("boat", {})
	_rose(sound, boat, font, fs, fog)
	_history(font, fs, fog)
	draw_multiline_string(font, Vector2(_strip().position.x, _strip().end.y + 24.0), "Dark is where nobody has listened. A ship that keeps her bearing draws a line straight down. Amber at the centre of the rose is our own noise, and grey is astern, where we are deaf.", HORIZONTAL_ALIGNMENT_LEFT, _strip().size.x, fs - 2, 4, fog)
	var words := "Click to train the hydrophone."
	if boat.get("surfaced", false): words = "On the surface the sea and the engines drown everything."
	elif not sound.get("works", true): words = "The hydrophone is out of action."
	elif sound.get("own_noise", 0.0) > 0.45: words = "Our own noise hides faint sounds. " + words
	draw_string(font, Vector2(26, size.y - 20), words, HORIZONTAL_ALIGNMENT_LEFT, _strip().position.x - 40.0, fs, fog)


func _rose(sound: Dictionary, boat: Dictionary, font: Font, fs: int, fog: Color) -> void:
	var hub := _hub()
	var reach := _reach()
	var now: float = _snapshot.get("clock", {}).get("time_s", 0.0)
	var line := VTheme.colour("line")
	var heading: float = boat.get("heading_deg", 0.0)
	draw_string(VTheme.font("sans_medium"), Vector2(26, 34), "Round the boat", HORIZONTAL_ALIGNMENT_LEFT, -1, VTheme.size(20), VTheme.colour("bone"))
	for part: float in [0.4, 0.7, 1.0]:
		draw_arc(hub, reach * part, 0, TAU, 96, Color(line, 0.8), 1.2, true)
	for mark in range(0, 360, 30):
		var out := _way(mark)
		draw_line(hub + out * reach, hub + out * (reach + 7.0), fog, 1.4, true)
		var text := "%03d" % mark
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 2).x
		draw_string(font, hub + out * (reach + 22.0) + Vector2(-wide * 0.5, 6.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 2, Color(fog, 0.75))
	# She cannot hear through her own propellers
	var blind: float = Library.boat(HandbookPages.boat_id()).get("hydrophone", {}).get("stern_blind_deg", 0.0)
	_wedge(hub, 0.0, reach, heading + 180.0 - blind, heading + 180.0 + blind, Color(line, 0.4))
	var green := VTheme.colour("good")
	var step := 360.0 / HydrophoneLog.BINS
	for i in HydrophoneLog.bins.size():
		if HydrophoneLog.bins[i] == null:
			continue
		var heard: Dictionary = HydrophoneLog.bins[i]
		var fresh := clampf(1.0 - (now - heard.t) / FADE_S, 0.0, 1.0)
		if fresh <= 0.0:
			continue
		_wedge(hub, reach * 0.18, reach * 0.24, i * step, (i + 1) * step, Color(green, 0.35 * fresh))
		if heard.v > 0.01:
			_wedge(hub, reach * 0.24, reach * lerpf(0.34, 1.0, sqrt(heard.v)), i * step, (i + 1) * step, Color(green, 0.25 + 0.6 * fresh))
	# Our own noise, as a disc that swallows the rose from the middle
	draw_circle(hub, reach * 0.18, Color(VTheme.colour("steel_raised"), 1.0), true, -1, true)
	draw_circle(hub, reach * 0.18 * clampf(sound.get("own_noise", 0.0), 0.05, 1.0), Color(VTheme.colour("caution"), 0.7), true, -1, true)
	var bow := _way(heading)
	draw_line(hub, hub + bow * reach * 0.30, VTheme.colour("bone"), 2.4, true)
	if sound.get("works", true) and not boat.get("surfaced", false):
		var beam := _way(sound.get("bearing_deg", 0.0))
		draw_line(hub + beam * reach * 0.18, hub + beam * reach, VTheme.colour("brass"), 2.4, true)
	for c: Dictionary in _snapshot.get("contacts", []):
		if c.status in ["lost", "sunk"]:
			continue
		var at := hub + _way(c.bearing_deg) * (reach + 44.0)
		draw_circle(at, 13.0, VTheme.colour("brass"), false, 1.8, true)
		var wide := font.get_string_size(str(c.id), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, at + Vector2(-wide * 0.5, 6.0), str(c.id), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, VTheme.colour("bone"))
	if _aim >= 0.0:
		draw_dashed_line(hub + _way(_aim) * reach * 0.18, hub + _way(_aim) * reach, Color(VTheme.colour("bone"), 0.6), 1.4, 6.0)
	var trained_on := "Trained on %s" % Units.bearing(sound.get("bearing_deg", 0.0))
	var bin: Variant = HydrophoneLog.bins[HydrophoneLog.bin_of(sound.get("bearing_deg", 0.0))] if not HydrophoneLog.bins.is_empty() else null
	if bin != null and bin.v > 0.03 and now - bin.t < 5.0:
		trained_on += ": " + KINDS.get(bin.kind, bin.kind)
	draw_string(font, Vector2(26, size.y - 48), trained_on, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, VTheme.colour("brass"))


## Bearings from left to right and time downwards, newest at the top.
func _history(font: Font, fs: int, fog: Color) -> void:
	var box := _strip()
	draw_string(VTheme.font("sans_medium"), Vector2(box.position.x, 34), "The last ten minutes", HORIZONTAL_ALIGNMENT_LEFT, -1, VTheme.size(20), VTheme.colour("bone"))
	draw_rect(box, Color(VTheme.colour("steel"), 0.7))
	if _paper:
		draw_texture_rect(_paper, box, false)
	for mark in range(0, 361, 90):
		var x := box.position.x + box.size.x * mark / 360.0
		draw_line(Vector2(x, box.position.y), Vector2(x, box.end.y), Color(VTheme.colour("line"), 0.9), 1.0)
		draw_string(font, Vector2(clampf(x - 14.0, box.position.x, box.end.x - 30.0), box.position.y - 6.0), "%03d" % (mark % 360), HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 2, Color(fog, 0.75))
	for minutes: int in [2, 4, 6, 8]:
		var y := box.position.y + box.size.y * minutes / 10.0
		draw_line(Vector2(box.position.x, y), Vector2(box.end.x, y), Color(VTheme.colour("line"), 0.5), 1.0)
		draw_string(font, Vector2(box.position.x + 6.0, y - 4.0), "%d min ago" % minutes, HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 3, Color(fog, 0.6))
	# Each ship's bearing as the crew had it, joined up
	var brass := VTheme.colour("brass")
	var last: Dictionary = {}
	for r in HydrophoneLog.rows.size():
		var row: Dictionary = HydrophoneLog.rows[-1 - r]
		var y: float = box.position.y + box.size.y * (HydrophoneLog.rows[-1].t - row.t) / (HydrophoneLog.ROW_S * HydrophoneLog.ROWS)
		if y > box.end.y:
			break
		for id: String in row.contacts:
			var at := Vector2(box.position.x + box.size.x * fposmod(row.contacts[id], 360.0) / 360.0, y)
			if last.has(id) and absf((last[id] as Vector2).x - at.x) < box.size.x * 0.4 and y - (last[id] as Vector2).y < 60.0:
				draw_line(last[id], at, brass, 2.0, true)
			elif not last.has(id):
				draw_string_outline(font, at + Vector2(7, 16), id, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, VTheme.colour("night"))
				draw_string(font, at + Vector2(7, 16), id, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, VTheme.colour("bone"))
			last[id] = at


static func _way(bearing: float) -> Vector2:
	return Vector2(sin(deg_to_rad(bearing)), -cos(deg_to_rad(bearing)))


func _wedge(hub: Vector2, near: float, far: float, from: float, to: float, tint: Color) -> void:
	var steps := maxi(1, int((to - from) / 6.0))
	var points := PackedVector2Array()
	for i in steps + 1:
		points.append(hub + _way(lerpf(from, to, float(i) / steps)) * far)
	if near < 1.0:
		points.append(hub)
	else:
		for i in steps + 1:
			points.append(hub + _way(lerpf(to, from, float(i) / steps)) * near)
	draw_colored_polygon(points, tint)
