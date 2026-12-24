class_name SubmarinesScreen
extends Screen
## The submarines of the flotilla, each as a page from the builder's particulars.

const CLASSES := [["t_class", "T class"], ["s_class", "S class"], ["u_class", "U class"], ["v_class", "V class"]]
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
	var boat := Library.boat(id)
	_page.add_child(Kit.label(boat.display_name, "PaperHeading", true))
	_page.add_child(Kit.label("%s, in service from %s" % [boat.get("class_name", ""), boat.get("in_service_from", "")], "PaperNote", true))
	var plate := RecognitionPlate.new(id)
	plate.custom_minimum_size.y = 430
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
