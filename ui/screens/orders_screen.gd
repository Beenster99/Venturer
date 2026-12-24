class_name OrdersScreen
extends Screen
## What we were told before sailing: the orders, and what the staff believed of this water. For reading again at sea.


func _init() -> void:
	super()
	hints = [["ui_cancel", "Back"]]


func build() -> void:
	add_child(wash(0.8, false))
	var sheet := PaperPanel.new(56)
	sheet.set_anchors_preset(PRESET_FULL_RECT)
	sheet.anchor_left = 0.5
	sheet.anchor_right = 0.5
	sheet.offset_left = -800
	sheet.offset_right = 800
	sheet.offset_top = 70
	sheet.offset_bottom = -110
	add_child(sheet)
	var page := Kit.column(8)
	var halves := Kit.row(36)
	sheet.add_child(halves)
	halves.add_child(Kit.fill(Kit.scroll(Kit.fill(Kit.margin(page, 0, 0, 14, 0)))))
	var id: String = Game.session.get("scenario_id", "")
	var date: String = Game.session.get("date", "")
	var words := Library.scenario(id, date)
	var chart := ChartPlate.new()
	chart.scenario = words
	chart.clip_contents = true
	halves.add_child(Kit.fill(chart))
	page.add_child(Kit.label("Patrol orders, %s" % Units.date(Net.snapshot.get("clock", {}).get("date", date)), "PaperPlate"))
	page.add_child(Kit.label(words.title, "PaperHeading"))
	page.add_child(Kit.label(words.orders, "Typed", true))
	var known: Dictionary = words.get("known", {})
	if not known.is_empty():
		page.add_child(Kit.margin(Kit.label("What the staff believes", "PaperSubheading"), 0, 16, 0, 0))
		for part: Array in AreaScreen.KNOWN:
			if known.get(part[0], "") != "":
				page.add_child(Kit.label(part[1], "PaperNote"))
				page.add_child(Kit.label(known[part[0]], "PaperBody", true))
	if UI.campaign.running():
		var here: Array = UI.campaign.view().get("reports", []).filter(func(r: Dictionary) -> bool: return r.area == id)
		if not here.is_empty():
			page.add_child(Kit.margin(Kit.label("Reports before we sailed", "PaperSubheading"), 0, 16, 0, 0))
			for report: Dictionary in here:
				page.add_child(Kit.label(report.text, "Typed", true))
	page.add_child(Kit.margin(Kit.label("When the crew has had enough, “Set course for home” in the menu ends the patrol.", "PaperNote", true), 0, 16, 0, 0))


func first_focus() -> Control:
	return null
