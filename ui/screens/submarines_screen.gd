class_name SubmarinesScreen
extends Screen
## The submarines of the flotilla, each as a page from the builder's particulars.

const CLASSES := [["t_class", "T class"], ["s_class", "S class"], ["u_class", "U class"], ["v_class", "V class"]]
const TOGETHER := "together"
const MODELLED_ON := {
	"t_class": "She is a fictional boat, built to the real design of the first T class. Her inside follows photographs taken aboard HMS Tribune in 1942.",
	"s_class": "She is a fictional boat, built to the real design of the third group of the S class.",
	"u_class": "She is a fictional boat, built to the real design of the second group of the U class, the small boats that worked from Malta.",
	"v_class": "She is a fictional boat, built to the real design of the V class. HMS Venturer was the first of them.",
}

var _shown := "t_class"
var _tabs: HBoxContainer
var _page: VBoxContainer
var _scroll: ScrollContainer


func _init() -> void:
	super()
	hints = [["ui_accept", "Select"], ["ui_cancel", "Back"]]


func build() -> void:
	add_child(wash(0.8, false))
	var sheet := PaperPanel.new(48)
	Kit.full_rect(sheet)
	sheet.offset_left = 170
	sheet.offset_right = -170
	sheet.offset_top = 56
	sheet.offset_bottom = -104
	add_child(sheet)
	var frame := Kit.column(14)
	sheet.add_child(frame)
	_tabs = Kit.row(10)
	for boat: Array in CLASSES:
		var tab := Kit.button(boat[1], "PaperButton", _show.bind(boat[0]))
		tab.name = boat[0]
		tab.toggle_mode = true
		_tabs.add_child(tab)
	var together := Kit.button("Side by side", "PaperButton", _show.bind(TOGETHER))
	together.name = TOGETHER
	together.toggle_mode = true
	_tabs.add_child(together)
	frame.add_child(_tabs)
	_page = Kit.column(8)
	_scroll = Kit.scroll(Kit.fill(Kit.margin(_page, 0, 0, 16, 0)))
	frame.add_child(_scroll)
	_show(_shown)


func first_focus() -> Control:
	return _tabs.get_node(_shown)


func _show(id: String) -> void:
	_shown = id
	Kit.clear(_page)
	_scroll.scroll_vertical = 0
	for tab: Button in _tabs.get_children():
		tab.set_pressed_no_signal(tab.name == id)
	if id == TOGETHER:
		_all_four()
		return
	var boat := Library.boat(id)
	_page.add_child(Kit.label(boat.display_name, "PaperHeading", true))
	_page.add_child(Kit.label("%s, in service from %s" % [boat.get("class_name", ""), boat.get("in_service_from", "")], "PaperNote", true))
	var plate := RecognitionPlate.new(id)
	plate.custom_minimum_size.y = 370
	_page.add_child(plate)
	_page.add_child(Kit.spacer(false, Vector2(0, 14)))
	var lower := Kit.row(56)
	var words := Kit.column(14)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_child(Kit.label(boat.get("summary", ""), "PaperBody", true))
	words.add_child(Kit.label(MODELLED_ON[id], "PaperBody", true))
	lower.add_child(words)
	var table := Kit.column(0)
	table.size_flags_horizontal = SIZE_EXPAND_FILL
	HandbookPages.about_boat = id
	for fact: Array in HandbookPages.facts("boat"):
		var line := PanelContainer.new()
		line.add_theme_stylebox_override("panel", VTheme.box(Color.TRANSPARENT, VTheme.colour("ink_soft", 0.45), [0, 0, 0, 1], [4, 5, 4, 5]))
		var name := Kit.label(fact[0], "PaperNote")
		name.custom_minimum_size.x = 190
		line.add_child(Kit.row(12, [name, Kit.label(fact[1], "PaperBody", true)]))
		table.add_child(line)
	HandbookPages.about_boat = ""
	lower.add_child(table)
	_page.add_child(lower)


## The four classes to one scale, with the same facts in the same order.
func _all_four() -> void:
	_page.add_child(Kit.label("Four classes, drawn to one scale", "PaperHeading", true))
	_page.add_child(Kit.spacer(false, Vector2(0, 8)))
	var table := GridContainer.new()
	table.columns = CLASSES.size() + 1
	table.add_theme_constant_override("h_separation", 22)
	table.add_theme_constant_override("v_separation", 10)
	var longest := 0.0
	for boat: Array in CLASSES: longest = maxf(longest, Library.boat(boat[0]).length_m)
	table.add_child(Control.new())
	for boat: Array in CLASSES:
		table.add_child(Profile.new(boat[0], Library.boat(boat[0]).length_m / longest))
	table.add_child(Control.new())
	for boat: Array in CLASSES:
		table.add_child(_cell(boat[1], "PaperSubheading"))
	var columns: Array = []
	for boat: Array in CLASSES:
		HandbookPages.about_boat = boat[0]
		columns.append([["In service from", str(Library.boat(boat[0]).get("in_service_from", ""))]] + HandbookPages.facts("boat"))
	HandbookPages.about_boat = ""
	for fact: Array in columns[0]:
		var name := Kit.label(fact[0], "PaperNote")
		name.custom_minimum_size.x = 170
		name.size_flags_vertical = SIZE_SHRINK_BEGIN
		table.add_child(name)
		for facts: Array in columns:
			var words := "None"
			for other: Array in facts:
				if other[0] == fact[0]: words = other[1]
			table.add_child(_cell(_on_lines(words), "PaperBody"))
	_page.add_child(table)


## Each figure of a fact on a line of its own: a comma and a space, then a number.
func _on_lines(words: String) -> String:
	return RegEx.create_from_string(", (?=\\d)").sub(words, "\n", true)


func _cell(text: String, style: String) -> Label:
	var cell := Kit.label(text, style, true)
	cell.size_flags_horizontal = SIZE_EXPAND_FILL
	cell.size_flags_vertical = SIZE_SHRINK_BEGIN
	return cell


## The side view alone, cut from the boat's plate and drawn to scale with the others.
class Profile extends Control:
	static var _cut: Dictionary = {}       ## Boat to the part of her plate that holds the side view

	var _plate: Texture2D
	var _boat := ""
	var _share := 1.0                      ## Her length against the longest

	func _init(boat: String, share: float) -> void:
		_boat = boat
		_share = share
		if RecognitionPlate.has_picture(boat):
			_plate = load(RecognitionPlate.plate_path(boat))
		size_flags_horizontal = SIZE_EXPAND_FILL
		custom_minimum_size.y = 110
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if _plate == null:
			return
		if not _cut.has(_boat):
			_cut[_boat] = _side_view(_plate)
		var from: Rect2 = _cut[_boat]
		var wide := size.x * _share
		var high := wide * from.size.y / from.size.x
		draw_texture_rect_region(_plate, Rect2(0, size.y - high, wide, high), from, VTheme.colour("ink"))

	## The plate shows her from the side first, then a ruled line right across, then the view from the bow.
	static func _side_view(plate: Texture2D) -> Rect2:
		var image := plate.get_image()
		if image.is_compressed():
			image.decompress()
		var line := image.get_height()
		for y in image.get_height():
			var x := 0
			while x < image.get_width() and image.get_pixel(x, y).a > 0.1:
				x += 8
			if x >= image.get_width():
				line = y
				break
		var above := image.get_region(Rect2i(0, 0, image.get_width(), maxi(line - 2, 1)))
		return Rect2(above.get_used_rect())
