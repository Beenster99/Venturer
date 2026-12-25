class_name PassageScreen
extends FilmScreen
## The days the game passes over, in a quarter of a minute: her track across the chart, the date moving on, and a few lines from the log.

const LENGTH_S := 16.0
const SETS_OUT := 1.2            ## Seconds before she moves
const THERE := 13.6              ## Seconds until she has arrived
const LEAST_ACROSS := 9.0        ## Degrees. A short passage is not drawn closer than this
const LOG_WIDTH := 600.0
const LOG_HEIGHT := 620.0
const LEAST_GAP := 0.17          ## Of the way, between two lines of the log
const MOST_LINES := 6

## What is written on passing a place
const PLACES := {
	"minch": "Through the Minches, with Skye close by.",
	"west_of_ireland": "A long Atlantic swell. Half the new hands are sick.",
	"biscay": "Crossing the Bay of Biscay, dived by day.",
	"gibraltar": "Gibraltar. Fuel, water and fresh bread.",
	"cape_bon": "Through the Sicilian Channel, deep, because of the mines.",
}
const CHANNEL_CLEAR := "1943-09-08"

var road: SeaRoad
var _map: SeaMap
var _track: Control
var _date: Label
var _log: VBoxContainer
var _lines: Array = []           ## [{at, text}] still to be written
var _time := 0.0
var _box := Rect2()


func _init(voyage: SeaRoad) -> void:
	super()
	road = voyage


func build() -> void:
	_box = Rect2(road.line[0], Vector2.ZERO)
	for point in road.line:
		_box = _box.expand(point)
	_box = _box.grow(maxf(maxf(_box.size.x, _box.size.y) * 0.16, 1.2))
	var more := (Vector2(LEAST_ACROSS, LEAST_ACROSS * 0.7) - _box.size).max(Vector2.ZERO) * 0.5
	_box = _box.grow_individual(more.x, more.y, more.x, more.y)
	# Room for the date above the track
	_box = _box.grow_side(SIDE_TOP, _box.size.y * 0.16)
	_map = SeaMap.new()
	# Her own two places are named by the track, so the map's towns close to them would only lie underneath
	for town: Array in Library.chart("europe").places:
		var at := SeaMap.place(town[0], town[1])
		if minf(at.distance_to(road.line[0]), at.distance_to(road.line[-1])) < 1.0: _map.unnamed.append(town[2])
	_map.mouse_filter = MOUSE_FILTER_IGNORE
	_map.covered = LOG_WIDTH + 80.0
	_map.framed = _box
	add_child(Kit.full_rect(_map))
	_track = Control.new()
	_track.mouse_filter = MOUSE_FILTER_IGNORE
	_track.draw.connect(_draw_track)
	_map.add_child(Kit.full_rect(_track))

	_date = Kit.label(Units.date(road.leaves), "Heading")
	var from := CampaignKeeper.in_words(road.from.name)
	var words := Kit.column(0, [_date, Kit.label("%s to %s" % [from[0].to_upper() + from.substr(1), CampaignKeeper.in_words(road.to.name)], "Quiet")])
	words.position = Vector2(96, 64)
	add_child(words)

	var sheet := PaperPanel.new(40)
	sheet.set_anchors_preset(PRESET_TOP_RIGHT)
	sheet.offset_left = -LOG_WIDTH - 60
	sheet.offset_right = -60
	sheet.offset_top = 64
	sheet.offset_bottom = 64 + LOG_HEIGHT
	sheet.clip_contents = true
	add_child(sheet)
	_log = Kit.column(14)
	_log.add_child(Kit.label("Log of %s" % UI.campaign.her_name() if UI.campaign.running() and UI.campaign.has_boat() else "The log", "PaperPlate"))
	sheet.add_child(_log)
	_lines = log_lines(road, _dark_hours())
	_add_skip_and_dark()
	var open_up := create_tween()
	open_up.tween_property(_dark, "modulate:a", 0.0, FADE)


func alarm(event: Dictionary) -> void:
	if road.kind == "out":
		super(event)


func _process(delta: float) -> void:
	if not _built:
		return
	show_at(_time + minf(delta, 0.1))
	if _time >= LENGTH_S - FADE * 0.6:
		_end()


func show_at(seconds: float) -> void:
	_time = seconds
	var gone := _gone()
	_date.text = Units.date(road.date_at(gone))
	while not _lines.is_empty() and gone >= _lines[0].at:
		_write(_lines.pop_front())
	# The chart comes slowly closer, unless the player has asked for a still picture
	if Settings.get_value("accessibility/camera_motion") >= 0.05:
		var close := 1.0 - 0.08 * smoothstep(0.0, LENGTH_S, _time)
		var middle := _box.get_center().lerp(_where(gone), 1.0 - close)
		_map.framed = Rect2(middle - _box.size * close * 0.5, _box.size * close)
		_map._aim(true)
	_track.queue_redraw()


## How much of the way is behind her, from 0 to 1.
func _gone() -> float:
	return smoothstep(0.0, 1.0, inverse_lerp(SETS_OUT, THERE, _time)) if _time > SETS_OUT else 0.0


func _write(entry: Dictionary) -> void:
	var text := Kit.label(entry.text, "Typed", true)
	_log.add_child(Kit.column(2, [Kit.label(Units.date(road.date_at(entry.at)), "PaperNote"), text]))
	text.visible_ratio = 0.0
	create_tween().tween_property(text, "visible_ratio", 1.0, 0.7)


func _dark_hours() -> float:
	for area: Dictionary in UI.campaign.view().get("areas", []):
		if area.id == road.to.get("id", road.from.get("id", "")): return area.get("dark_h", -1.0)
	return -1.0


## What is written on the way, [{at, text}] in order. Things that happened, and never what to do about anything.
static func log_lines(voyage: SeaRoad, dark_h := -1.0) -> Array:
	var night := "Dived by day, on the surface at night."
	if dark_h > 13.0: night = "Long nights, and time enough on the surface to charge."
	elif dark_h >= 0.0 and dark_h < 1.0: night = "No real darkness at this time of year."
	elif dark_h >= 0.0 and dark_h < 6.0: night = "Short nights. Little time on the surface to charge."
	var lines: Array = []
	var fill: Array
	if voyage.kind == "home":
		lines = [{"at": 0.0, "text": "Course set for home."}, {"at": 1.0, "text": "Secured alongside at %s." % voyage.to.name}]
		fill = [[0.55, "A new bar is being sewn on the flag." if voyage.sank else "Those off watch are asleep."], [0.3, night], [0.8, "Signalled the hour we expect to arrive."]]
	else:
		lines = [{"at": 0.0, "text": "Slipped, and left %s astern." % voyage.from.name},
			{"at": 1.0, "text": "Secured alongside at %s." % voyage.to.name if voyage.kind == "move" else "Reached the patrol area."}]
		fill = [[0.22, "Dived to catch a trim."], [0.5, night], [0.76, "Wireless silence from here on." if voyage.kind == "out" else "Those off watch are asleep."]]
	for point: Dictionary in voyage.passed:
		if PLACES.has(point.id) and not (point.id == "cape_bon" and voyage.date_at(point.at) >= CHANNEL_CLEAR):
			_put_in(lines, point.at, PLACES[point.id])
	for one: Array in fill:
		_put_in(lines, one[0], one[1])
	lines.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	return lines


## Writes a line if there is room for it between the others, both on the page and in the time there is to read it.
static func _put_in(lines: Array, at: float, text: String) -> void:
	if lines.size() < MOST_LINES and lines.all(func(other: Dictionary) -> bool: return absf(other.at - at) >= LEAST_GAP * 0.8):
		lines.append({"at": at, "text": text})


## Where she is after that much of the way, in map units.
func _where(gone: float) -> Vector2:
	var left := gone * _length()
	for i in road.line.size() - 1:
		var leg := road.line[i].distance_to(road.line[i + 1])
		if left <= leg and leg > 0.0:
			return road.line[i].lerp(road.line[i + 1], left / leg)
		left -= leg
	return road.line[-1]


func _length() -> float:
	var sum := 0.0
	for i in road.line.size() - 1:
		sum += road.line[i].distance_to(road.line[i + 1])
	return sum


func _draw_track() -> void:
	var gone := _gone()
	var brass := VTheme.colour("brass")
	var bone := VTheme.colour("bone")
	var here := _map.to_px(_where(gone))
	var left := gone * _length()
	var behind := PackedVector2Array([_map.to_px(road.line[0])])
	for i in road.line.size() - 1:
		var a := _map.to_px(road.line[i])
		var b := _map.to_px(road.line[i + 1])
		var leg := road.line[i].distance_to(road.line[i + 1])
		if left >= leg:
			behind.append(b)
		else:
			_track.draw_dashed_line(here if left > 0.0 else a, b, Color(brass, 0.4), 2.0, 9.0, true, true)
		left = maxf(left - leg, 0.0) if left >= leg else 0.0
	behind.append(here)
	_track.draw_polyline(behind, brass, 3.0, true)
	var ahead := _where(minf(gone + 0.01, 1.0)) - _where(maxf(gone - 0.01, 0.0))
	var font := VTheme.font("book_italic")
	for end: Array in [[road.from, road.line[0], road.line[-1]], [road.to, road.line[-1], road.line[0]]]:
		var at := _map.to_px(end[1])
		if end[0].has("id"):
			_track.draw_arc(at, 17.0, 0, TAU, 40, brass, 2.5, true)
		else:
			_track.draw_rect(Rect2(at - Vector2(6, 6), Vector2(12, 12)), bone)
		# The name stands on the side away from the track
		var wide := font.get_string_size(end[0].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var to_right: bool = end[1].x > end[2].x
		var wished := at.x + 28.0 if to_right else at.x - 28.0 - wide
		var x := clampf(wished, 12.0, maxf(_map.size.x - _map.covered - wide - 12.0, 12.0))
		if absf(x - wished) > 1.0: at.y += 40.0      # No room beside it, so it stands underneath
		_track.draw_string_outline(font, Vector2(x, at.y + 8), end[0].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, SeaMap.SEA)
		_track.draw_string(font, Vector2(x, at.y + 8), end[0].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, bone)
	# Seen from above: a narrow hull with the conning tower amidships
	_track.draw_set_transform(here, ahead.angle(), Vector2(1.5, 1.5))
	var hull := PackedVector2Array([Vector2(19, 0), Vector2(11, 4), Vector2(-9, 4), Vector2(-19, 0), Vector2(-9, -4), Vector2(11, -4)])
	_track.draw_colored_polygon(hull, bone)
	hull.append(hull[0])
	_track.draw_polyline(hull, SeaMap.SEA, 1.5, true)
	_track.draw_circle(Vector2(1, 0), 2.6, SeaMap.SEA)
	_track.draw_set_transform(Vector2.ZERO)
