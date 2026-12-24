class_name BoatPicture
extends VBoxContainer
## The state of our own boat at a glance: her rooms, her stores, how deep she is between the surface and the sea bed,
## what is in the tubes, and what makes the noise.

signal board_wanted(id: String)

const STORES := [["battery", "Battery"], ["air_quality", "Air to breathe"], ["hp_air", "High-pressure air"], ["fuel", "Fuel"]]
const TUBE_WORDS := {"empty": "empty", "loading": "loading", "loaded": "loaded", "opening": "opening", "ready": "ready", "service": "drawn back"}

var _section: BoatSection
var _bars: Dictionary = {}        ## id -> Bar
var _notes: Dictionary = {}       ## id -> Label
var _depth := DepthDrawing.new()
var _tubes := TubeDrawing.new()
var _noise: Label
var _reserve: Label


func _init() -> void:
	add_theme_constant_override("separation", 10)


func _ready() -> void:
	_section = BoatSection.new(HandbookPages.boat_id())
	_section.doors = Library.boat(HandbookPages.boat_id()).get("doors", [])
	_section.openings = Library.boat(HandbookPages.boat_id()).get("openings", [])
	_section.picked.connect(func(_room: String) -> void: board_wanted.emit("damage"))
	add_child(_section)
	var lower := Kit.row(34)
	lower.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(lower)
	var left := Kit.column(7)
	left.custom_minimum_size.x = 440
	left.add_child(Kit.label("Stores", "PaperSubheading"))
	for one: Array in STORES:
		left.add_child(_bar(one[0], one[1]))
	left.add_child(_bar("hull", "Hull"))
	left.add_child(Kit.margin(Kit.label("Noise we make", "PaperSubheading"), 0, 8, 0, 0))
	left.add_child(_bar("noise", ""))
	_noise = Kit.label("", "PaperNote", true)
	left.add_child(_noise)
	lower.add_child(left)
	var middle := Kit.column(7)
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.add_child(Kit.label("Depth", "PaperSubheading"))
	_depth.size_flags_vertical = SIZE_EXPAND_FILL
	middle.add_child(_depth)
	lower.add_child(middle)
	var right := Kit.column(7)
	right.custom_minimum_size.x = 230
	right.add_child(Kit.label("Torpedoes", "PaperSubheading"))
	_reserve = Kit.label("", "PaperNote", true)
	right.add_child(_reserve)
	_tubes.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(_tubes)
	for way: Array in [["damage", "Damage board"], ["torpedo", "Torpedo board"]]:
		var b := Kit.button(way[1], "PaperButton", func() -> void: board_wanted.emit(way[0]))
		b.name = "Board_" + way[0]
		right.add_child(b)
	lower.add_child(right)


func _bar(id: String, title: String) -> Control:
	var bar := Bar.new()
	_bars[id] = bar
	_notes[id] = Kit.label("", "PaperBody")
	(_notes[id] as Label).custom_minimum_size.x = 132
	var line := Kit.row(10)
	if title != "":
		var name := Kit.label(title, "PaperNote")
		name.custom_minimum_size.x = 154
		line.add_child(name)
	line.add_child(bar)
	line.add_child(_notes[id])
	return line


func update(s: Dictionary) -> void:
	if not is_visible_in_tree() or s.is_empty():
		return
	var systems: Dictionary = s.get("systems", {})
	var damage: Dictionary = s.get("damage", {})
	_section.rooms = damage.get("compartments", [])
	_section.equipment = damage.get("equipment", [])
	_section.shut = damage.get("doors", {})
	_section.queue_redraw()
	var under: bool = not s.get("boat", {}).get("surfaced", false)
	for one: Array in STORES:
		var share: float = systems.get(one[0], 1.0)
		var note := "%d%%" % roundi(share * 100.0)
		if one[0] == "battery":
			note += ", charging" if systems.get("charging", false) else (", %s" % Units.hours(systems.get("battery_hours", 0.0)) if under else "")
		elif one[0] == "air_quality" and under:
			note += ", %s" % Units.hours(systems.get("air_hours", 0.0))
		_tell(one[0], share, note, share < 0.3)
	_tell("hull", damage.get("hull", 1.0), "%d%%" % roundi(damage.get("hull", 1.0) * 100.0), damage.get("hull", 1.0) < 0.6)
	var noise: Dictionary = s.get("noise", {})
	_tell("noise", noise.get("level", 0.0), str(noise.get("label", "")).capitalize(), noise.get("level", 0.0) > 0.6)
	var causes := PackedStringArray()
	for cause: Dictionary in noise.get("causes", []).slice(0, 2):
		causes.append(str(cause.text).trim_suffix("."))
	_noise.text = ". ".join(causes) + ("." if not causes.is_empty() else "")
	_reserve.text = "%d spare" % int(s.get("weapons", {}).get("reloads", 0))
	_depth.snapshot = s
	_depth.queue_redraw()
	_tubes.tubes = s.get("weapons", {}).get("tubes", [])
	_tubes.queue_redraw()


func _tell(id: String, share: float, note: String, bad: bool) -> void:
	var bar: Bar = _bars[id]
	bar.share = share
	bar.bad = bad
	bar.queue_redraw()
	(_notes[id] as Label).text = note


class Bar extends Control:
	var share := 0.0
	var bad := false

	func _init() -> void:
		custom_minimum_size = Vector2(120, 14)
		size_flags_horizontal = SIZE_EXPAND_FILL
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(VTheme.colour("ink"), 0.12))
		draw_rect(Rect2(0, 0, size.x * clampf(share, 0.0, 1.0), size.y), VTheme.colour("ink_red" if bad else "ink"))


## The water from the surface to the sea bed, or to a little past her tested depth where it is deeper.
class DepthDrawing extends Control:
	var snapshot: Dictionary = {}

	func _init() -> void:
		custom_minimum_size = Vector2(240, 200)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var boat: Dictionary = snapshot.get("boat", {})
		if boat.is_empty():
			return
		var depth: float = boat.get("depth_m", 0.0)
		var tested: float = boat.get("test_depth_m", 91.0)
		var bed: float = depth + maxf(boat.get("under_keel_m", 0.0), 0.0)
		var least := maxf(tested * 1.25, depth * 1.12)
		var scale := (size.y - 16.0) / maxf(minf(bed * 1.12, least), 20.0)
		var ink := VTheme.colour("ink")
		var top := 8.0
		draw_rect(Rect2(0, top, size.x, size.y - top), Color(VTheme.colour("info").darkened(0.25), 0.28))
		draw_line(Vector2(0, top), Vector2(size.x, top), ink, 2.0)
		if bed * scale + top < size.y:
			draw_rect(Rect2(0, top + bed * scale, size.x, size.y - top - bed * scale), Color(ink, 0.55))
		var marks: Array = [[boat.get("periscope_depth_m", 12.0), "Periscope depth", ink], [tested, "Tested depth", VTheme.colour("ink_red")]]
		if snapshot.get("noise", {}).get("layer_depth_m") != null:
			marks.append([snapshot.noise.layer_depth_m, "Cold layer", VTheme.colour("info").darkened(0.55)])
		var font := VTheme.font("book_italic")
		var fs := VTheme.size(15)
		for mark: Array in marks:
			var y: float = top + mark[0] * scale
			if y > size.y - 4.0 or mark[0] > bed:
				continue
			draw_dashed_line(Vector2(0, y), Vector2(size.x, y), Color(mark[2], 0.8), 1.3, 7.0)
			draw_string(font, Vector2(6, y - 4.0), "%s, %s" % [mark[1], Units.depth(mark[0])], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, mark[2])
		if bed * scale + top < size.y - 20.0:
			draw_string(font, Vector2(6, top + bed * scale + 19.0), "Sea bed, %s" % Units.depth(bed), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, VTheme.colour("paper"))
		# The boat, tilted as she is
		var at := Vector2(size.x * 0.72, top + depth * scale)
		var wanted: Variant = boat.get("ordered_depth_m")
		if wanted != null and absf(wanted - depth) > 1.5:
			var to := Vector2(at.x, top + wanted * scale)
			draw_dashed_line(at, to, VTheme.colour("ink_red"), 1.6, 5.0)
			draw_line(to - Vector2(12, 0), to + Vector2(12, 0), VTheme.colour("ink_red"), 2.0)
		draw_set_transform(at, deg_to_rad(boat.get("pitch_deg", 0.0)))
		draw_colored_polygon([Vector2(-34, 0), Vector2(-26, -5), Vector2(-7, -5), Vector2(-6, -12), Vector2(5, -12), Vector2(6, -5), Vector2(26, -4), Vector2(36, -2), Vector2(24, 5), Vector2(-24, 5)], ink)
		draw_set_transform(Vector2.ZERO)
		var words := Units.depth(depth)
		var wide := VTheme.font("book_bold").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, VTheme.size(20)).x
		var by := Vector2(minf(at.x + 42.0, size.x - wide - 4.0), clampf(at.y + 7.0, 26.0, size.y - 6.0))
		draw_string_outline(VTheme.font("book_bold"), by, words, HORIZONTAL_ALIGNMENT_LEFT, -1, VTheme.size(20), 6, Color(VTheme.colour("paper"), 0.8))
		draw_string(VTheme.font("book_bold"), by, words, HORIZONTAL_ALIGNMENT_LEFT, -1, VTheme.size(20), ink)


## Every tube as a round door: hollow when empty, filling while it is loaded, nearly hollow while its torpedo is drawn back, solid when full, and ringed when it can fire.
class TubeDrawing extends Control:
	var tubes: Array = []

	func _init() -> void:
		custom_minimum_size = Vector2(220, 130)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var ink := VTheme.colour("ink")
		var font := VTheme.font("book")
		var fs := VTheme.size(14)
		var across := 4
		var step := Vector2(size.x / across, 56.0)
		for i in tubes.size():
			var t: Dictionary = tubes[i]
			var at := Vector2((i % across + 0.5) * step.x, 18.0 + (i / across) * step.y)
			var full: float = {"empty": 0.0, "loading": t.get("progress", 0.0), "service": 0.25}.get(t.state, 1.0)
			draw_circle(at, 13.0, Color(ink, 0.10), true, -1, true)
			if full > 0.0:
				draw_circle(at, 11.0 * sqrt(full), ink, true, -1, true)
			draw_circle(at, 14.5, VTheme.colour("ink_red") if t.state == "ready" else ink, false, 3.5 if t.state == "ready" else 1.4, true)
			var words: String = TUBE_WORDS.get(t.state, t.state)
			draw_string(VTheme.font("book_bold"), at + Vector2(-14.0, 5.5), str(t.id), HORIZONTAL_ALIGNMENT_CENTER, 28.0, fs, VTheme.colour("paper") if full > 0.5 else ink)
			draw_string(font, at + Vector2(-step.x * 0.5, 30.0), words, HORIZONTAL_ALIGNMENT_CENTER, step.x, fs, ink)
