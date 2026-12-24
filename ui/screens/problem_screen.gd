class_name ProblemScreen
extends Screen
## The report on a session that ended badly, to read before anybody sends it anywhere.


func _init() -> void:
	super()
	hints = [["ui_accept", "Select"], ["ui_cancel", "Main menu"]]


func build() -> void:
	add_child(wash(0.86, false))
	var sheet := PaperPanel.new(48)
	sheet.set_anchors_preset(PRESET_FULL_RECT)
	sheet.anchor_left = 0.5
	sheet.anchor_right = 0.5
	sheet.offset_left = -700
	sheet.offset_right = 700
	sheet.offset_top = 70
	sheet.offset_bottom = -110
	add_child(sheet)
	var page := Kit.column(10)
	sheet.add_child(page)
	page.add_child(Kit.label("What went wrong", "PaperHeading"))
	page.add_child(Kit.label("This is the whole report. It holds no names, folders or addresses, and the game sends it nowhere. Save it if you want to pass it on.", "PaperBody", true))
	page.add_child(Kit.scroll(Kit.fill(Kit.label(UI.last_session.report(), "Typed", true))))
	var save := Kit.button("Save the report", "PaperButton", func() -> void:
		if UI.last_session.write_report():
			OS.shell_show_in_file_manager(ProjectSettings.globalize_path(LastSession.REPORT))
			UI.notice("Saved as problem-report.txt.")
		else:
			UI.notice("The report could not be saved. Check that the disk has room.", "caution"))
	save.name = "SaveReport"
	page.add_child(Kit.row(12, [save]))


func first_focus() -> Control:
	return find_child("SaveReport", true, false) as Control
