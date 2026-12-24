class_name DebriefScreen
extends Screen
## Back in port after a campaign patrol: the page that goes into the log, what the reports turned out to be worth,
## and what the boat needs. It records, and does not mark.

var _told: Dictionary
var _go: Button


func _init(told := {}) -> void:
	super()
	_told = told
	hints = [["ui_accept", "Select"], ["ui_cancel", "Back to the lobby"]]


func build() -> void:
	var seen := UI.campaign.view()
	add_child(wash(0.84, false))
	var sheet := PaperPanel.new(56)
	sheet.anchor_left = 0.5
	sheet.anchor_right = 0.5
	sheet.anchor_bottom = 1.0
	sheet.offset_left = -560
	sheet.offset_right = 560
	sheet.offset_top = 64
	sheet.offset_bottom = -110
	add_child(sheet)
	var frame := Kit.column(12)
	sheet.add_child(frame)
	var heads := Kit.column(4, [Kit.label("For the log", "PaperPlate"), Kit.label("%s, %s" % [seen.port.name, Units.date(_told.date)], "PaperHeading", true)])
	heads.size_flags_horizontal = SIZE_EXPAND_FILL
	var stamp := Stamp.new("Lost" if _told.lost else "In harbour")
	stamp.custom_minimum_size = Vector2(230, 80)
	frame.add_child(Kit.row(20, [heads, stamp]))
	var page := Kit.column(8)
	frame.add_child(Kit.scroll(Kit.fill(Kit.margin(page, 0, 0, 16, 0))))
	page.add_child(PortOfficeScreen.entry_page(_told))
	if _told.lost:
		page.add_child(Kit.label("The crew was picked up. Most of what the sailors had learned went with the boat. The flotilla has others to take over.", "Typed", true))
	elif seen.boat != null and int(seen.boat.repair_days) > 0:
		page.add_child(PortOfficeScreen._fact("To mend it all", CampaignKeeper.days(int(seen.boat.repair_days))))
	var checked: Array = _told.get("reports_checked", [])
	if not checked.is_empty():
		page.add_child(PortOfficeScreen._heading("The reports we sailed with"))
	for check: Dictionary in checked:
		for report: Dictionary in seen.reports:
			if report.id == check.id:
				page.add_child(Kit.margin(Kit.column(2, [Kit.label("%s, %s" % [report.source, Units.date(report.dated)], "PaperNote", true), Kit.label(report.text, "Typed", true),
					Kit.label("It was so." if check.checked == "borne_out" else "We did not see it.", "TypedStrong", true)]), 0, 0, 0, 8))
	var asked: Array = _told.get("requests", []).filter(func(r: Dictionary) -> bool: return r.get("result") != null and str(r.result) != "")
	if not asked.is_empty():
		page.add_child(PortOfficeScreen._heading("What we were asked to do"))
	for request: Dictionary in asked:
		page.add_child(Kit.label(str(request.result), "Typed", true))
	page.add_child(PortOfficeScreen._heading("The flotilla"))
	page.add_child(PortOfficeScreen._fact("What they think of us", seen.standing.text))
	# The sheet is as long as what is written on it, up to the height of the window
	var fit := func() -> void:
		var room := size.y - 64.0 - 110.0
		var spare := room - (frame.get_combined_minimum_size().y + page.get_combined_minimum_size().y + 136.0)
		sheet.offset_top = 64.0 + maxf(spare, 0.0) * 0.4
		sheet.offset_bottom = -110.0 - maxf(spare, 0.0) * 0.6
	page.minimum_size_changed.connect(fit)
	resized.connect(fit)
	fit.call_deferred()
	_go = Kit.button("File it", "PaperButton", UI.pop)
	_go.size_flags_horizontal = SIZE_SHRINK_END
	frame.add_child(_go)


func first_focus() -> Control:
	return _go
