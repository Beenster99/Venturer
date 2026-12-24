class_name ConnectionScreen
extends Screen
## Tries this computer's way to the others before anybody is waiting for it, and says in plain words what it found.

const STATES := {"good": "Good", "fair": "Fair", "poor": "Poor", "unknown": "Not known"}

var _doing: Label
var _results: VBoxContainer
var _again: Button
var _copy: Button
var _report: Dictionary = {}


func _init() -> void:
	super()
	hints = [["ui_accept", "Select"], ["ui_cancel", "Back"]]


func build() -> void:
	add_child(wash(0.86, false))
	var sheet := PaperPanel.new(48)
	sheet.set_anchors_preset(PRESET_FULL_RECT)
	sheet.anchor_left = 0.5
	sheet.anchor_right = 0.5
	sheet.offset_left = -620
	sheet.offset_right = 620
	sheet.offset_top = 70
	sheet.offset_bottom = -110
	add_child(sheet)
	var page := Kit.column(12)
	sheet.add_child(page)
	page.add_child(Kit.label("Test my connection", "PaperHeading"))
	_doing = Kit.label("", "PaperNote", true)
	page.add_child(_doing)
	_results = Kit.column(10)
	page.add_child(Kit.scroll(Kit.fill(Kit.margin(_results, 0, 0, 16, 0))))
	_again = Kit.button("Test again", "PaperButton", _start)
	_copy = Kit.button("Copy this report", "PaperButton", func() -> void:
		DisplayServer.clipboard_set(str(_report.get("copy", "")))
		UI.notice("Report copied. It holds no address, name or code."))
	page.add_child(Kit.row(12, [_again, _copy]))
	if not UI.crew.connection_check_changed.is_connected(show_report):
		UI.crew.connection_check_changed.connect(show_report)
	if _report.is_empty():
		_start()
	else:
		show_report(_report)


func first_focus() -> Control:
	return _copy if not _copy.disabled else _again


func _exit_tree() -> void:
	if _report.get("running", false):
		UI.crew.stop_connection_check()


func _start() -> void:
	show_report({"running": true, "doing": "Starting."})
	UI.crew.check_connection()


## What is known so far. Called after every step.
func show_report(report: Dictionary) -> void:
	var was_running: bool = _report.get("running", false)
	_report = report
	var running: bool = report.get("running", false)
	_doing.text = "%s This usually takes ten seconds, and up to a minute if something does not answer." % _stopped(str(report.get("doing", ""))) if running else "Nothing here changes a setting. The result can differ from day to day."
	_again.disabled = running
	_copy.disabled = running or str(report.get("copy", "")) == ""
	Kit.clear(_results)
	for part: Array in [["Hosting a crew", "hosting"], ["Joining a crew", "joining"]]:
		var said := str(report.get(part[1], ""))
		if said != "":
			_results.add_child(Kit.column(2, [Kit.label(part[0], "PaperSubheading"), Kit.label(said, "PaperBody", true)]))
	var rows: Array = report.get("rows", [])
	if not rows.is_empty():
		_results.add_child(Kit.margin(Kit.label("What was tried", "PaperSubheading"), 0, 12, 0, 0))
	for row: Dictionary in rows:
		_results.add_child(_row(row))
	if was_running and not running and is_inside_tree():
		focus_first()


func _row(row: Dictionary) -> Control:
	var state := Kit.label(STATES.get(row.get("state", ""), "Not known"), "TypedStrong")
	state.custom_minimum_size.x = 150
	if row.get("state", "") == "poor":
		state.add_theme_color_override("font_color", VTheme.colour("ink_red"))
	var words := Kit.column(2, [Kit.label(str(row.get("name", "")), "PaperBody", true), Kit.label(str(row.get("text", "")), "PaperNote", true)])
	if str(row.get("fix", "")) != "":
		words.add_child(Kit.label(str(row.fix), "PaperBody", true))
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	return Kit.margin(Kit.row(16, [state, words]), 0, 0, 0, 6)


static func _stopped(text: String) -> String:
	return text if text == "" or text.ends_with(".") else text + "."


## The button that opens this page, or nothing where the game cannot make the test.
static func way_in(style: String) -> Button:
	var b := Kit.button("Test my connection", style, func() -> void: UI.push(ConnectionScreen.new()))
	b.visible = UI.crew.can_check_connection()
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	return b
