class_name NewCampaignScreen
extends Screen
## Before a campaign begins: only when it starts and how hard it is. Where to go is decided later, in port.

const STARTS := [["1940-07-01", "The enemy has just taken Norway, and Italy has entered the war."], ["1941-03-01", "The army in Africa needs its enemy’s supplies stopped."],
	["1942-02-01", "Heavy German ships have moved to Norway."], ["1943-03-01", "The war in Africa is nearly over, and new boats are arriving."]]

const SEAS := ["mediterranean", "norway"]
const SHEET := 900.0

var _start := 0
var _theatre := "mediterranean"
var _map: SeaMap
var _dates: Array[Button] = []
var _ports: Array[Button] = []
var _note: Label
var _go: Button


func _init() -> void:
	super()
	hints = [["ui_accept", "Select"], ["ui_cancel", "Main menu"]]


func build() -> void:
	_dates.clear()
	_ports.clear()
	var dark := ColorRect.new()
	dark.color = VTheme.colour("night")
	add_child(Kit.full_rect(dark))
	_map = SeaMap.new()
	_map.covered = SHEET
	_map.port = _port()
	_map.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(Kit.full_rect(_map))
	var sheet := PaperPanel.new(44)
	sheet.set_anchors_preset(PRESET_RIGHT_WIDE)
	sheet.offset_left = -SHEET
	sheet.offset_right = -40
	sheet.offset_top = 40
	sheet.offset_bottom = -40
	add_child(sheet)
	var frame := Kit.column(14)
	sheet.add_child(frame)
	var page := Kit.column(12)
	page.add_child(Kit.label("A new campaign", "PaperHeading"))
	page.add_child(Kit.label("One crew, from this date until the war in Europe ends. In port you read the reports, look after the boat and decide where to go and when. "
		+ "Reports can be old or wrong. If the boat is lost the crew is picked up and goes on in another.", "PaperBody", true))
	page.add_child(Kit.margin(Kit.label("Begins", "PaperSubheading"), 0, 14, 0, 0))
	for i in STARTS.size():
		var when := Kit.button(Units.month(STARTS[i][0]), "PaperButton", _begin_on.bind(i))
		when.name = "When%d" % i
		when.custom_minimum_size.x = 210
		when.size_flags_vertical = SIZE_SHRINK_CENTER
		when.toggle_mode = true
		_dates.append(when)
		var told := Kit.label(STARTS[i][1], "PaperBody", true)
		told.size_flags_horizontal = SIZE_EXPAND_FILL
		told.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		page.add_child(Kit.row(18, [when, told]))
	page.add_child(Kit.margin(Kit.label("From", "PaperSubheading"), 0, 14, 0, 0))
	var ports := Kit.row(12)
	for sea: String in SEAS:
		var where := Kit.button("", "PaperButton", _sail_from.bind(sea))
		where.name = "Where_" + sea
		where.custom_minimum_size.x = 210
		where.toggle_mode = true
		_ports.append(where)
		ports.add_child(where)
	page.add_child(ports)
	_note = Kit.label("", "Typed", true)
	page.add_child(_note)
	var difficulty := PanelContainer.new()
	difficulty.add_child(SettingRow.new(SettingsSchema.row("gameplay/difficulty")))
	page.add_child(Kit.margin(difficulty, 0, 14, 0, 0))
	page.add_child(Kit.label("The difficulty stays the same for the whole campaign.", "PaperNote", true))
	frame.add_child(Kit.scroll(Kit.fill(Kit.margin(page, 0, 0, 14, 0))))
	_go = Kit.button("Gather the crew", "PaperButton", _begin)
	_go.size_flags_horizontal = SIZE_SHRINK_END
	frame.add_child(_go)
	_show(true)


func first_focus() -> Control:
	return _go


func _begin_on(index: int) -> void:
	_start = index
	_show()


func _sail_from(sea: String) -> void:
	_theatre = sea
	_show()


func _show(at_once := false) -> void:
	for i in _dates.size():
		_dates[i].set_pressed_no_signal(i == _start)
	for i in _ports.size():
		_ports[i].set_pressed_no_signal(SEAS[i] == _theatre)
		_ports[i].text = _port(SEAS[i]).get("name", "")
	_note.text = _port().get("note", "")
	_map.show_port(_port(), at_once)


## Where that flotilla lay on the first day. The boat can move to the other sea later.
func _port(sea := _theatre) -> Dictionary:
	var lay := {}
	for port: Dictionary in Library.data("campaign", "theatres").get(sea, {}).get("ports", []):
		if port.from <= STARTS[_start][0]: lay = port
	return lay


func _begin() -> void:
	UI.sound("stamp")
	UI.keeper.resuming = ""
	var options := {"seed": randi() & 0x7fffffff, "difficulty": Settings.get_value("gameplay/difficulty"), "date": STARTS[_start][0], "theatre": _theatre}
	UI.pop()
	UI.campaign.begin(options)
