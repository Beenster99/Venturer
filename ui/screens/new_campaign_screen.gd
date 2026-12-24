class_name NewCampaignScreen
extends Screen
## Before a campaign begins: only when it starts and how hard it is. Where to go is decided later, in port.

const STARTS := [["1940-07-01", "The enemy has just taken Norway, and Italy has entered the war."], ["1941-03-01", "The army in Africa needs its enemy’s supplies stopped."],
	["1942-02-01", "Heavy German ships have moved to Norway."], ["1943-03-01", "The war in Africa is nearly over, and new boats are arriving."]]

var _start := 0
var _theatre := "mediterranean"
var _where: Button
var _when: Button
var _told: Label
var _go: Button


func _init() -> void:
	super()
	hints = [["ui_accept", "Select"], ["ui_cancel", "Main menu"]]


func build() -> void:
	add_child(wash(0.84, false))
	var centre := CenterContainer.new()
	Kit.full_rect(centre)
	centre.offset_bottom = -90
	add_child(centre)
	var sheet := PaperPanel.new(56)
	sheet.custom_minimum_size = Vector2(1000, 0)
	centre.add_child(sheet)
	var page := Kit.column(14)
	sheet.add_child(page)
	page.add_child(Kit.label("A new campaign", "PaperHeading"))
	page.add_child(Kit.label("One crew, from this date until the war in Europe ends. In port you read the reports, look after the boat and decide where to go and when. "
		+ "Reports can be old or wrong. If the boat is lost the crew is picked up and goes on in another.", "PaperBody", true))
	page.add_child(Kit.spacer(false, Vector2(0, 6)))
	var heading := Kit.label("Begins", "PaperSubheading")
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	_when = Kit.button("", "PaperButton", _next)
	_when.name = "When"
	_when.custom_minimum_size.x = 260
	page.add_child(Kit.row(10, [heading, _when]))
	var port := Kit.label("From", "PaperSubheading")
	port.size_flags_horizontal = SIZE_EXPAND_FILL
	_where = Kit.button("", "PaperButton", func() -> void:
		_theatre = "norway" if _theatre == "mediterranean" else "mediterranean"
		_show())
	_where.name = "Where"
	_where.custom_minimum_size.x = 260
	page.add_child(Kit.row(10, [port, _where]))
	_told = Kit.label("", "Typed", true)
	page.add_child(_told)
	var difficulty := PanelContainer.new()
	difficulty.add_child(SettingRow.new(SettingsSchema.row("gameplay/difficulty")))
	page.add_child(difficulty)
	page.add_child(Kit.label("The difficulty stays the same for the whole campaign.", "PaperNote", true))
	_go = Kit.button("Gather the crew", "PaperButton", _begin)
	_go.size_flags_horizontal = SIZE_SHRINK_END
	page.add_child(Kit.margin(_go, 0, 12, 0, 0))
	_show()


func first_focus() -> Control:
	return _go


func _next() -> void:
	_start = (_start + 1) % STARTS.size()
	_show()


func _show() -> void:
	_when.text = Units.month(STARTS[_start][0])
	_told.text = STARTS[_start][1]
	_where.text = _port()


## Where that flotilla lay on the first day. The boat can move to the other sea later.
func _port() -> String:
	var name := ""
	for port: Dictionary in Library.data("campaign", "theatres").get(_theatre, {}).get("ports", []):
		if port.from <= STARTS[_start][0]: name = port.name
	return name


func _begin() -> void:
	UI.sound("stamp")
	UI.keeper.resuming = ""
	var options := {"seed": randi() & 0x7fffffff, "difficulty": Settings.get_value("gameplay/difficulty"), "date": STARTS[_start][0], "theatre": _theatre}
	UI.pop()
	UI.campaign.begin(options)
