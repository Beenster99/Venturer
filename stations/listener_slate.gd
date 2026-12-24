class_name ListenerSlate
extends CanvasLayer
## The slate beside the hydrophone, seen only by whoever has the headphones on: the ships he has picked out by hand.
## A small lamp beats with the screws he is on, for a player who cannot hear them well.

const PLATE := Color(0.03, 0.05, 0.06, 0.55)
const INK := Color(0.93, 0.90, 0.80)
const GOOD := Color(0.98, 0.78, 0.36)

var watch := ListeningWatch.new()
var on := false                 ## the headphones are on his head
var _face := Control.new()
var _beat := 0.0


func _init() -> void:
	layer = 4
	visible = false
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_face)
	add_child(_face)


func _ready() -> void:
	Net.snapshot_changed.connect(_hear)


func _hear() -> void:
	if on:
		watch.hear(Net.snapshot.get("hydrophone", {}), Net.snapshot.get("clock", {}).get("time_s", 0.0))


func _process(delta: float) -> void:
	visible = on and not UI.is_blocking() and Settings.get_value("gameplay/hint_level") != "off"
	if visible:
		_beat = fposmod(_beat + delta * watch.entry(watch.on).get("rpm", 0.0) / 60.0, 1.0)
		_face.queue_redraw()


func lines(now: float) -> Array:
	var out := []
	var sound: Dictionary = Net.snapshot.get("hydrophone", {})
	if not sound.get("works", true):
		return [["The set is dead", 18, INK, ""]]
	if sound.get("auto_sweep", false):
		out.append(["The sailor's sweep is on. Train by hand to pick one out", 16, Color(INK, 0.75), ""])
	elif watch.says() != "":
		out.append([watch.says(), 16, Color(INK, 0.75), ""])
	for i in range(watch.known.size() - 1, -1, -1):
		var k: Dictionary = watch.known[i]
		var here: bool = k.key == watch.on
		var ink := INK if here else Color(INK, 0.6)
		out.append(["%03d°  %s" % [roundi(k.bearing) % 360, ListeningWatch.mark(k)], 19, GOOD if here and k.change != 0 else ink, k.key if here else ""])
		var more := ListeningWatch.turns(k)
		var ago := int((now - k.heard_s) / 60.0)
		if not here:
			more += ("" if more == "" else ". ") + ("Heard %d min ago" % ago if ago > 0 else "Heard just now")
		if more != "":
			out.append(["          " + more, 16, GOOD if here and k.change != 0 else Color(ink, ink.a * 0.85), ""])
	return out


func _draw_face() -> void:
	var size_to := maxf(_face.size.y / 1080.0, 0.7)
	var all := lines(Net.snapshot.get("clock", {}).get("time_s", 0.0))
	var font := VTheme.font("sans")
	var plate := Vector2.ZERO
	for line: Array in all:
		var size := roundi(line[1] * size_to)
		plate = Vector2(maxf(plate.x, font.get_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x), plate.y + size * 1.4)
	var at := Vector2(_face.size.x * 0.5 + _face.size.y * 0.30, _face.size.y * 0.30)
	at.x = minf(at.x, _face.size.x - plate.x - 40.0 * size_to)
	_face.draw_rect(Rect2(at, plate).grow_individual(26.0 * size_to, 4.0 * size_to, 14.0 * size_to, 10.0 * size_to), PLATE)
	var y := at.y
	for line: Array in all:
		var size := roundi(line[1] * size_to)
		y += size * 1.35
		_face.draw_string(font, Vector2(at.x, y), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size, line[2])
		if line[3] != "":
			_face.draw_circle(Vector2(at.x - 13.0 * size_to, y - size * 0.35), 4.0 * size_to, Color(GOOD, 0.25 + 0.75 * exp(-_beat * 5.0)))
