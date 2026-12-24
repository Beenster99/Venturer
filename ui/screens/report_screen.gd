class_name ReportScreen
extends Screen
## The patrol report: what happened, typed up. It records the patrol and does not mark it.

var _outcome: Dictionary
var _go: Button


func _init(outcome := {}) -> void:
	super()
	_outcome = outcome
	hints = [["ui_accept", "Select"]]


func build() -> void:
	var o: Dictionary = _outcome
	if o.is_empty() and Net.snapshot.get("objective", {}).get("outcome") != null:
		o = Net.snapshot.objective.outcome
	add_child(wash(0.82, false))
	var centre := CenterContainer.new()
	Kit.full_rect(centre)
	centre.offset_bottom = -90
	add_child(centre)
	var sheet := PaperPanel.new(56)
	centre.add_child(sheet)
	var col := Kit.column(12)
	col.custom_minimum_size.x = 780
	var plotted := PatrolTrack.points.size() > 1
	if plotted:
		var chart := TrackPlate.new()
		chart.custom_minimum_size = Vector2(740, 640)
		sheet.add_child(Kit.row(48, [col, chart]))
	else:
		sheet.add_child(col)
	var top := Kit.row(20)
	var heads := Kit.column(4)
	heads.size_flags_horizontal = SIZE_EXPAND_FILL
	heads.add_child(Kit.label("Patrol report", "PaperPlate"))
	heads.add_child(Kit.label(o.get("title", "Patrol over"), "PaperHeading", true))
	top.add_child(heads)
	var stamp := Stamp.new("Lost" if o.get("result", "") == "lost" else "In harbour")
	stamp.custom_minimum_size = Vector2(230, 80)
	top.add_child(stamp)
	col.add_child(top)
	for reason: String in o.get("reasons", []):
		col.add_child(Kit.label(reason, "Typed", true))
	# What the crew did, without the simulation's points: the report does not mark anyone
	for deed: Dictionary in o.get("achievements", []):
		if deed.text not in o.get("reasons", []) and deed.text != "Brought the boat home":      # The first line has said so
			col.add_child(Kit.label(deed.text + ("" if deed.text.ends_with(".") else "."), "Typed", true))
	col.add_child(Kit.spacer(false, Vector2(0, 6)))
	var stats: Dictionary = o.get("stats", {})
	for line: Array in [
		["Time on patrol", Units.duration(o.get("time_s", 0.0))],
		["Torpedoes fired", str(roundi(stats.get("fired", 0)))],
		["Hits", str(roundi(stats.get("hits", 0))) if stats.has("hits") else ""],
		["Ships sunk", ", ".join(Array(stats.get("sunk_names", stats.get("sunk", []))).map(func(id: Variant) -> String: return str(id).capitalize())) if not stats.get("sunk", []).is_empty() else "None"],
		["Times found by the enemy", str(roundi(stats.get("detected", 0)))],
		["Depth charges survived", str(roundi(stats.get("charges", 0))) if stats.has("charges") else ""],
	]:
		if line[1] != "":
			var name := Kit.label(line[0], "Typed")
			name.custom_minimum_size.x = 420
			col.add_child(Kit.row(10, [name, Kit.label(line[1], "TypedStrong", true)]))
	if plotted and not PatrolTrack.marks.is_empty():
		col.add_child(Kit.spacer(false, Vector2(0, 6)))
		var key := Kit.column(4)
		for i in PatrolTrack.marks.size():
			var mark: Dictionary = PatrolTrack.marks[i]
			var number := Kit.label(str(i + 1), "TypedStrong")
			number.custom_minimum_size.x = 34
			var at := Kit.label(mark.clock, "Typed")
			at.custom_minimum_size.x = 84
			var words := Kit.label(PatrolTrack.words(mark), "Typed", true)
			words.size_flags_horizontal = SIZE_EXPAND_FILL
			key.add_child(Kit.row(6, [number, at, words]))
		var holder := Kit.scroll(Kit.fill(Kit.margin(key, 0, 0, 14, 0)))
		holder.custom_minimum_size.y = minf(30.0 * PatrolTrack.marks.size() * VTheme.size(100) / 100.0, 250.0)
		holder.size_flags_vertical = SIZE_FILL
		col.add_child(holder)
	col.add_child(Kit.spacer(true, Vector2(0, 14)))
	var buttons := Kit.row(14)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	if o.get("result", "") == "lost":
		buttons.add_child(Kit.button("Read how escorts hunt", "PaperButton", func() -> void: UI.open_handbook("hunt")))
	if UI.campaign.running() and not UI.crew.is_host():
		buttons.add_child(Kit.label("The host takes the crew back to port.", "PaperNote"))
		_go = Kit.button("Leave the crew", "PaperButton", func() -> void: UI.leave_requested.emit())
	elif UI.campaign.running():
		_go = Kit.button("Back to port", "PaperButton", func() -> void: Net.call("return_to_lobby"))
	else:
		_go = Kit.button("Back to harbour", "PaperButton", func() -> void: UI.leave_requested.emit())
	buttons.add_child(_go)
	col.add_child(buttons)


func first_focus() -> Control:
	return _go


func on_back() -> bool:
	return true
