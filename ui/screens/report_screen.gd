class_name ReportScreen
extends Screen
## The patrol report once an engagement is over: what happened and why, typed up for the captain.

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
	sheet.custom_minimum_size = Vector2(980, 0)
	centre.add_child(sheet)
	var col := Kit.column(12)
	sheet.add_child(col)
	var top := Kit.row(20)
	var heads := Kit.column(4)
	heads.size_flags_horizontal = SIZE_EXPAND_FILL
	heads.add_child(Kit.label("Patrol report", "PaperPlate"))
	heads.add_child(Kit.label(o.get("title", "Patrol over"), "PaperHeading", true))
	top.add_child(heads)
	var stamp := Stamp.new({"victory": "Success", "fought_off": "Well fought", "escaped": "Clear away", "lost": "Lost"}.get(o.get("result", ""), ""))
	stamp.custom_minimum_size = Vector2(230, 80)
	top.add_child(stamp)
	col.add_child(top)
	for reason: String in o.get("reasons", []):
		col.add_child(Kit.label(reason, "Typed", true))
	col.add_child(Kit.spacer(false, Vector2(0, 6)))
	var stats: Dictionary = o.get("stats", {})
	for line: Array in [
		["Time in contact", Units.duration(o.get("time_s", 0.0))],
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
	col.add_child(Kit.spacer(false, Vector2(0, 14)))
	var buttons := Kit.row(14)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	if o.get("result", "") == "lost":
		buttons.add_child(Kit.button("Read how escorts hunt", "PaperButton", func() -> void: UI.open_handbook("hunt")))
	_go = Kit.button("Back to harbour", "PaperButton", func() -> void: UI.leave_requested.emit())
	buttons.add_child(_go)
	col.add_child(buttons)


func first_focus() -> Control:
	return _go


func on_back() -> bool:
	return true
