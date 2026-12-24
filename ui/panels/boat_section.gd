class_name BoatSection
extends Control
## The boat cut open and seen from the side, bow at the left. Her real outline stands dark round the compartments,
## water fills each one as far as it is flooded, and a bulkhead shows a gap where its door is open.

signal picked(room_id: String)

const TOWER := "conning_tower"
const NOTHING_WRONG := 0.995
const PLATING := 7.0          ## Pixels of hull left dark round the rooms
const BULKHEAD := 7.0
const ROOM_FOR_MEN_M := 2.5     ## Where the hull is lower than this, at the very ends, nobody works
const TOWER_TALL := 0.72       ## Of the height the tower stands above the casing

static var _outlines: Dictionary = {}      ## boat -> what was measured from her plate

var rooms: Array = []
var equipment: Array = []
var doors: Array = []
var openings: Array = []
var shut: Dictionary = {}
var chosen := ""
var sizes: Dictionary = {}     ## Room -> how much it holds, which is taken for its length
var _plate: Texture2D
var _outline: Dictionary = {}


func _init(boat_id: String) -> void:
	_plate = load(RecognitionPlate.plate_path(boat_id)) if RecognitionPlate.has_picture(boat_id) else null
	if _plate:
		_outline = outline(boat_id, _plate)
	for room: Dictionary in Library.boat(boat_id).get("compartments", []):
		sizes[room.id] = float(room.get("volume_t", 100.0))
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	resized.connect(_fit)


func _fit() -> void:
	custom_minimum_size.y = roundf((_outline.tall - _outline.clear) * _zoom()) if _plate else 190.0
	queue_redraw()


func _zoom() -> float:
	return size.x / _plate.get_width()


## Her side view measured in the plate's own pixels: for each column the casing above and the keel below, seen from the middle of the hull.
## The plate has the bow at the right, and here she is turned round.
static func outline(boat_id: String, plate: Texture2D) -> Dictionary:
	if _outlines.has(boat_id):
		return _outlines[boat_id]
	var picture := plate.get_image()
	if picture.is_compressed():
		picture.decompress()
	var wide := picture.get_width()
	var metre := wide / (float(Library.boat(boat_id).length_m) * HandbookFigure.PLATE_MARGIN)
	var tall := int((HandbookFigure.PLATE_TOP_M + HandbookFigure.PLATE_KEEL_M) * metre)
	var middle := int((HandbookFigure.PLATE_TOP_M + 1.9) * metre)
	var above := PackedInt32Array()
	var below := PackedInt32Array()
	for x in wide:
		var top := middle
		var bottom := middle
		var px := wide - 1 - x
		if picture.get_pixel(px, middle).a > 0.5:
			while top > 0 and picture.get_pixel(px, top - 1).a > 0.5: top -= 1
			while bottom < tall - 1 and picture.get_pixel(px, bottom + 1).a > 0.5: bottom += 1
		above.append(top)
		below.append(bottom)
	# The paper above her masts is left out
	var clear := 0
	while clear < middle - 1 and not range(0, wide, 3).any(func(x: int) -> bool: return picture.get_pixel(x, clear).a > 0.3): clear += 1
	clear = maxi(clear - int(0.4 * metre), 0)
	# The casing is the usual height of the hull, and the tower whatever stands well above that
	var heights := Array(above)
	heights.sort()
	var casing: int = heights[wide / 2]
	var tower := Vector2i(-1, -1)
	for x in wide:
		if casing - above[x] > 2.4 * metre:
			if tower.x < 0: tower.x = x
			tower.y = x
	var peak := casing
	if tower.x >= 0:
		for x in range(tower.x, tower.y + 1): peak = mini(peak, above[x])
	# From the middle outwards, because the rudder and the hydroplanes are high again beyond the narrow stern
	var hull := Vector2i(wide / 2, wide / 2)
	while hull.x > 0 and below[hull.x] - maxi(above[hull.x], casing) >= ROOM_FOR_MEN_M * metre: hull.x -= 1
	while hull.y < wide - 1 and below[hull.y] - maxi(above[hull.y], casing) >= ROOM_FOR_MEN_M * metre: hull.y += 1
	_outlines[boat_id] = {"clear": clear, "tall": tall, "above": above, "below": below, "casing": casing, "tower": tower, "peak": peak, "hull": hull}
	return _outlines[boat_id]


## Each compartment's place, with the control room under the conning tower.
func boxes() -> Dictionary:
	var out := {}
	var ids: Array = rooms.map(func(r: Dictionary) -> String: return r.id)
	var in_hull := ids.filter(func(id: String) -> bool: return id != TOWER)
	if in_hull.is_empty() or size.x < 10.0:
		return out
	if _plate == null:
		var w := (size.x - 40.0) / in_hull.size()
		for i in in_hull.size(): out[in_hull[i]] = Rect2(20 + i * w, 70, w - BULKHEAD, 104)
		return out
	var zoom := _zoom()
	var from: float = _outline.hull.x + PLATING / zoom
	var to: float = _outline.hull.y - PLATING / zoom
	var middle := in_hull.find("control_room")
	var tower: Vector2i = _outline.tower
	if middle < 0 or tower.x < 0:
		_lay(in_hull, from, to, out)
	else:
		var whole := 0.0
		for id: String in in_hull: whole += _length(id)
		var half: float = (to - from) * _length("control_room") / whole * 0.5
		var centre := (tower.x + tower.y) * 0.5
		_lay(in_hull.slice(0, middle), from, centre - half, out)
		_lay(["control_room"], centre - half, centre + half, out)
		_lay(in_hull.slice(middle + 1), centre + half, to, out)
		if TOWER in ids:
			var under: Rect2 = out.control_room
			var top: float = (lerpf(_outline.casing, _outline.peak, TOWER_TALL) - _outline.clear) * zoom
			var wide := minf(under.size.x * 0.55, (tower.y - tower.x) * zoom - PLATING * 2.0)
			out[TOWER] = Rect2(under.get_center().x - wide * 0.5, top, wide, under.position.y - BULKHEAD - top)
	return out


func _length(id: String) -> float:
	return clampf(sizes.get(id, 100.0), 105.0, 190.0)      # The shortest still has to hold its name


## Puts rooms side by side between two columns of the plate, each as high as the hull allows over its whole length.
func _lay(ids: Array, from: float, to: float, out: Dictionary) -> void:
	var zoom := _zoom()
	var whole := 0.0
	for id: String in ids: whole += _length(id)
	var x := from
	for id: String in ids:
		var end := x + (to - from) * _length(id) / whole
		var top: int = _outline.casing
		var bottom: int = _outline.tall
		for column in range(int(x), int(end)):
			top = maxi(top, _outline.above[column])
			bottom = mini(bottom, _outline.below[column])
		out[id] = Rect2(x * zoom + BULKHEAD * 0.5, (top - _outline.clear) * zoom + PLATING, (end - x) * zoom - BULKHEAD, (bottom - top) * zoom - PLATING * 2.0)
		x = end


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var places := boxes()
		for id: String in places:
			if (places[id] as Rect2).has_point(event.position):
				picked.emit(id)


func _draw() -> void:
	var ink := VTheme.colour("ink")
	var red := VTheme.colour("ink_red")
	var paper := VTheme.colour("paper")
	var water := Color(VTheme.colour("info").darkened(0.25), 0.85)
	if _plate:
		draw_set_transform(Vector2(size.x, 0), 0.0, Vector2(-1, 1))
		draw_texture_rect_region(_plate, Rect2(0, 0, size.x, size.y), Rect2(0, _outline.clear, _plate.get_width(), size.y / _zoom()), Color(ink, 0.86))
		draw_set_transform(Vector2.ZERO)
	var note := VTheme.font("book_italic")
	var small := VTheme.size(17)
	draw_string(note, Vector2(4, 26), "Bow", HORIZONTAL_ALIGNMENT_LEFT, -1, small, VTheme.colour("ink_soft"))
	draw_string(note, Vector2(size.x - 60, 26), "Stern", HORIZONTAL_ALIGNMENT_LEFT, -1, small, VTheme.colour("ink_soft"))
	var places := boxes()
	for room: Dictionary in rooms:
		if not places.has(room.id):
			continue
		var box: Rect2 = places[room.id]
		draw_rect(box, paper)
		if room.id != chosen:
			draw_rect(box, Color(ink, 0.14))
		if not room.get("power", true):
			_hatch(box, Color(ink, 0.35), 14.0)
		if room.water > 0.0:
			var h := box.size.y * clampf(room.water, 0.04, 1.0)
			draw_rect(Rect2(box.position.x, box.end.y - h, box.size.x, h), water)
		if room.get("smoke", 0.0) > 0.05:
			draw_rect(Rect2(box.position, Vector2(box.size.x, box.size.y * clampf(room.smoke, 0.15, 1.0))), Color(ink, 0.38))
		if room.get("fire", 0.0) > 0.0:
			_flames(box, red, room.fire)
		if room.leak_tps > 0.0 or room.get("fire", 0.0) > 0.0:
			draw_rect(box.grow(1.5), red, false, 4.0)
		elif room.id == chosen:
			draw_rect(box.grow(1.5), VTheme.colour("brass"), false, 3.0)
		_name(box, room, ink)
		_marks(box, room, ink, red)
	for pair: Array in doors + openings:
		if places.has(pair[0]) and places.has(pair[1]) and not shut.get("%s_%s" % pair, false):
			_way_through(places[pair[0]], places[pair[1]], paper)


## The room's name on one line or two, left out where it does not fit.
func _name(box: Rect2, room: Dictionary, ink: Color) -> void:
	var font := VTheme.font("book")
	var fs := VTheme.size(16)
	var lines := PackedStringArray([room.name])
	if font.get_string_size(room.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > box.size.x - 8.0:
		lines = str(room.name).split(" ")
	var high := font.get_height(fs)
	var y := box.get_center().y - high * lines.size() * 0.5 + font.get_ascent(fs)
	for line in lines:
		var wide := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if wide > box.size.x - 4.0 or high * lines.size() > box.size.y:
			return
	for line in lines:
		var at := Vector2(box.get_center().x - font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5, y)
		draw_string_outline(font, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(VTheme.colour("paper"), 0.7))
		draw_string(font, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		y += high


## An open door or an archway lets the paper through the bulkhead. A shut one leaves it whole.
func _way_through(a: Rect2, b: Rect2, paper: Color) -> void:
	if a.position.y > b.end.y - 1.0 or b.position.y > a.end.y - 1.0:      # The hatch up to the tower
		var low := a if a.position.y > b.position.y else b
		draw_rect(Rect2(low.get_center().x - 13.0, low.position.y - BULKHEAD - 1.0, 26.0, BULKHEAD + 2.0), paper)
		return
	var left := a if a.position.x < b.position.x else b
	var right := b if left == a else a
	var foot := minf(a.end.y, b.end.y) - 6.0
	var high := minf(34.0, foot - maxf(a.position.y, b.position.y) - 6.0)
	draw_rect(Rect2(left.end.x - 1.0, foot - high, right.position.x - left.end.x + 2.0, high), paper)


## One dot for each thing in the compartment that is damaged, solid when it has stopped working, and a cross for each repair party.
func _marks(box: Rect2, room: Dictionary, ink: Color, red: Color) -> void:
	var x := box.position.x + 12.0
	for e: Dictionary in equipment:
		if e.compartment == room.id and e.condition < NOTHING_WRONG:
			draw_circle(Vector2(x, box.position.y + 12), 5.5, red, not e.works, -1.0 if not e.works else 2.0, true)
			x += 16.0
	var parties: int = room.teams
	for e: Dictionary in equipment:
		if e.compartment == room.id: parties += e.teams
	for i in parties:
		var at := Vector2(box.end.x - 12 - i * 16, box.position.y + 12)
		draw_line(at - Vector2(5, 0), at + Vector2(5, 0), ink, 3.0)
		draw_line(at - Vector2(0, 5), at + Vector2(0, 5), ink, 3.0)


func _hatch(box: Rect2, colour: Color, gap: float) -> void:
	var x := box.position.x - box.size.y
	while x < box.end.x:
		var a := Vector2(x, box.end.y)
		var b := Vector2(x + box.size.y, box.position.y)
		if a.x < box.position.x: a = Vector2(box.position.x, box.end.y - (box.position.x - a.x))
		if b.x > box.end.x: b = Vector2(box.end.x, box.position.y + (b.x - box.end.x))
		draw_line(a, b, colour, 1.2, true)
		x += gap


func _flames(box: Rect2, red: Color, strength: float) -> void:
	var count := maxi(2, roundi(strength * box.size.x / 22.0))
	var w := box.size.x / count
	for i in count:
		var h := box.size.y * lerpf(0.25, 0.75, strength) * (0.75 + 0.25 * sin(i * 2.4))
		var left := box.position.x + i * w
		draw_colored_polygon([Vector2(left + w * 0.1, box.end.y), Vector2(left + w * 0.35, box.end.y - h * 0.5), Vector2(left + w * 0.5, box.end.y - h),
			Vector2(left + w * 0.72, box.end.y - h * 0.45), Vector2(left + w * 0.9, box.end.y)], Color(red, 0.75))
