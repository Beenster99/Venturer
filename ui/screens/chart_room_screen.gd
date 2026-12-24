class_name ChartRoomScreen
extends Screen
## The sea map in a campaign, with what the staff believes about each area and every report it has had.
## It shows how old and how trusted a report is, and never says what to make of it.

var _map: SeaMap
var _page: VBoxContainer
var _scroll: ScrollContainer
var _id := ""
var _all := false          ## Every report, instead of one area


func _init() -> void:
	super()
	hints = [["ui_accept", "Select"], ["ui_cancel", "Back to the lobby"]]


func build() -> void:
	var seen := UI.campaign.view()
	if _id == "":
		_id = UI.crew.options().get("scenario_id", "")
	if _area().is_empty() and not seen.areas.is_empty():
		_id = seen.areas[0].id
	var dark := ColorRect.new()
	dark.color = VTheme.colour("night")
	add_child(Kit.full_rect(dark))
	_map = SeaMap.new()
	_map.areas = seen.areas.map(func(a: Dictionary) -> Dictionary: return {"id": a.id, "title": a.name, "lon": a.lon, "lat": a.lat})
	_map.port = seen.port
	Kit.full_rect(_map)
	_map.covered = 860.0
	_map.chosen.connect(_choose)
	add_child(_map)
	var sheet := PaperPanel.new(40)
	sheet.set_anchors_preset(PRESET_RIGHT_WIDE)
	sheet.offset_left = -860
	sheet.offset_right = -40
	sheet.offset_top = 40
	sheet.offset_bottom = -40
	add_child(sheet)
	_page = Kit.column(8)
	_scroll = Kit.scroll(Kit.fill(Kit.margin(_page, 0, 0, 14, 0)))
	sheet.add_child(_scroll)
	_map.show_area(_id, true)
	_fill()
	if not UI.campaign.changed.is_connected(_fill):
		UI.campaign.changed.connect(_fill)


func first_focus() -> Control:
	return _map.pin(_id)


func _area() -> Dictionary:
	for area: Dictionary in UI.campaign.view().get("areas", []):
		if area.id == _id: return area
	return {}


func _choose(id: String) -> void:
	_id = id
	_all = false
	_map.show_area(id)
	UI.sound("page")
	_fill()


func _fill() -> void:
	if not is_inside_tree() or not UI.campaign.running():
		return
	Kit.clear(_page)
	_scroll.scroll_vertical = 0
	var seen := UI.campaign.view()
	var reports: Array = seen.reports
	if _all:
		_page.add_child(Kit.label(Units.date(seen.date), "PaperPlate"))
		_page.add_child(Kit.label("Every report", "PaperHeading"))
		_page.add_child(_switch("Back to %s" % _area().get("name", "the chart")))
		_add_reports(reports, true)
		_add_requests(Requests.in_port(seen), true)
		return
	var area := _area()
	if area.is_empty():
		return
	_page.add_child(Kit.label("%s, %s" % [_theatre(area.theatre).get("name", ""), Units.date(seen.date)], "PaperPlate"))
	_page.add_child(Kit.label(area.name, "PaperHeading", true))
	var near: bool = area.theatre == seen.theatre
	var facts: Array = [["Passage", "%s from %s" % [CampaignKeeper.days(int(area.passage_days)), seen.port.name] if near else "Reached from %s" % _theatre(area.theatre).get("port", "")],
		["Darkness", "About %d hours a night" % roundi(area.dark_h) if area.dark_h > 0.5 else "None at this time of year"]]
	for fact: Array in facts:
		_page.add_child(_fact(fact[0], fact[1]))
	_page.add_child(Kit.margin(Kit.label("What the staff believes", "PaperSubheading"), 0, 12, 0, 0))
	for part: Array in AreaScreen.KNOWN:
		if area.known.get(part[0], "") != "":
			_page.add_child(_fact(part[1], area.known[part[0]]))
	_page.add_child(Kit.margin(Kit.label("Reports", "PaperSubheading"), 0, 12, 0, 0))
	var here: Array = reports.filter(func(r: Dictionary) -> bool: return r.area == _id)
	if here.is_empty():
		_page.add_child(Kit.label("Nothing has come in about this area.", "PaperBody", true))
	_add_reports(here, false)
	if not reports.is_empty():
		_page.add_child(_switch("Every report"))
	_add_requests(Requests.in_port(seen, _id), false)
	if UI.crew.is_host() and Settings.get_value("debug/ask_for") and SimCampaign.COMMANDS.has("debug_request") and near:
		_add_askings()
	_page.add_child(Kit.spacer(false, Vector2(0, 8)))
	if not area.open:
		_page.add_child(Kit.label(area.closed_reason, "PaperBody", true))
	elif not UI.crew.is_host():
		_page.add_child(Kit.label("The host lays the course.", "PaperNote", true))
	elif near and seen.boat == null:
		_page.add_child(Kit.label("We have no boat yet.", "PaperNote", true))
	elif near:
		_page.add_child(_action("Lay a course here", _take))
	elif seen.boat != null:
		_page.add_child(_action("Take the boat to %s, %s" % [_theatre(area.theatre).get("port", ""), CampaignKeeper.days(int(_theatre(area.theatre).get("move_days", 0)))], _move.bind(area.theatre)))


func _add_requests(requests: Array, with_area: bool) -> void:
	if requests.is_empty():
		return
	_page.add_child(Kit.margin(Kit.label("Requests", "PaperSubheading"), 0, 12, 0, 0))
	for request: Dictionary in requests:
		_page.add_child(Requests.port_entry(request, with_area, UI.crew.is_host()))


## The debug menu's way to try a kind of request without waiting for it.
func _add_askings() -> void:
	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation", 8)
	line.add_theme_constant_override("v_separation", 8)
	line.add_child(Kit.label("Debug, ask for:", "PaperNote"))
	for kind: String in Requests.kinds():
		var ask := _action(Requests.TITLES.get(kind, kind.capitalize()), func() -> void: UI.campaign.order("debug_request", {"kind": kind, "area": _id}))
		ask.name = "Ask_" + kind
		line.add_child(ask)
	_page.add_child(Kit.margin(line, 0, 6, 0, 0))


func _add_reports(reports: Array, with_area: bool) -> void:
	for report: Dictionary in reports:
		var head := "%s, %s, %s" % [report.source, Units.date(report.dated), _age(int(report.age_days))]
		if with_area: head = "%s. %s" % [CampaignKeeper.area_name(UI.campaign.view(), report.area), head]
		var lines := Kit.column(2, [Kit.label(head, "PaperNote", true), Kit.label(report.text, "Typed", true)])
		if report.get("passed", false):
			lines.add_child(Kit.label("Those dates have passed.", "PaperNote", true))
		lines.add_child(Kit.label(CampaignKeeper.grade_words(report.grade), "PaperNote", true))
		var checked: Variant = report.get("checked")
		if checked != null:
			lines.add_child(Kit.label({"borne_out": "We were there, and it was so.", "not_seen": "We were there, and did not see it."}.get(checked, ""), "TypedStrong", true))
		_page.add_child(Kit.margin(lines, 0, 0, 0, 10))


static func _age(days: int) -> String:
	return "today" if days == 0 else "%s old" % CampaignKeeper.days(days)


func _switch(text: String) -> Button:
	var b := _action(text, func() -> void:
		_all = not _all
		UI.sound("page")
		_fill()
		UI.quiet_focus(_page.find_child("Switch", true, false) as Control))
	b.name = "Switch"
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	return b


func _action(text: String, action: Callable) -> Button:
	var b := Kit.button(text, "PaperButton", action)
	b.size_flags_horizontal = SIZE_SHRINK_END
	return b


static func _fact(name: String, value: String) -> Control:
	var left := Kit.label(name, "PaperNote")
	left.custom_minimum_size.x = 150
	return Kit.row(8, [left, Kit.label(value, "PaperBody", true)])


static func _theatre(id: String) -> Dictionary:
	for theatre: Dictionary in UI.campaign.view().get("theatres", []):
		if theatre.id == id: return theatre
	return {}


func _take() -> void:
	UI.crew.set_options({"scenario_id": _id})
	UI.sound("stamp")
	UI.pop()


func _move(theatre: String) -> void:
	var to := _theatre(theatre)
	UI.confirm("Take the boat to %s?" % to.port, "The passage takes %s. You can come back the same way." % CampaignKeeper.days(int(to.move_days)), "Sail for %s" % to.port, "Stay here", func() -> void:
		if UI.campaign.order("move", {"theatre": theatre}):
			_map.port = UI.campaign.view().port
			_map.queue_redraw())
