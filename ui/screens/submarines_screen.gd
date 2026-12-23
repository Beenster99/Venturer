class_name SubmarinesScreen
extends Screen
## The boats you can take to sea, each as a page from the builder's particulars.


func _init() -> void:
	super()
	hints = [["ui_accept", "Read more"], ["ui_cancel", "Back"]]

var _more: Button


func build() -> void:
	add_child(wash(0.8, false))
	var boat := Library.boat("t_class")
	var sheet := PaperPanel.new(52)
	Kit.full_rect(sheet)
	sheet.offset_left = 170
	sheet.offset_right = -170
	sheet.offset_top = 64
	sheet.offset_bottom = -104
	add_child(sheet)
	var col := Kit.column(10)
	sheet.add_child(Kit.scroll(col))
	col.add_child(Kit.label(boat.display_name, "PaperHeading", true))
	col.add_child(Kit.label(boat.get("class_name", ""), "PaperNote"))
	col.add_child(Kit.spacer(false, Vector2(0, 40)))
	col.add_child(HandbookFigure.new("profile"))
	col.add_child(Kit.spacer(false, Vector2(0, 36)))
	var lower := Kit.row(56)
	var words := Kit.column(14)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_child(Kit.label(boat.get("summary", ""), "PaperBody", true))
	words.add_child(Kit.label("She is a fictional boat, built to the real design of the first T class. Her inside follows photographs taken aboard HMS Tribune in 1942.", "PaperBody", true))
	_more = Kit.button("How she handles", "PaperButton", func() -> void: UI.open_handbook("boat"))
	_more.size_flags_horizontal = SIZE_SHRINK_BEGIN
	words.add_child(_more)
	lower.add_child(words)
	var table := Kit.column(0)
	table.size_flags_horizontal = SIZE_EXPAND_FILL
	for fact: Array in HandbookPages.facts("boat"):
		var line := PanelContainer.new()
		line.add_theme_stylebox_override("panel", VTheme.box(Color.TRANSPARENT, VTheme.colour("ink_soft", 0.45), [0, 0, 0, 1], [4, 6, 4, 6]))
		var name := Kit.label(fact[0], "PaperNote")
		name.custom_minimum_size.x = 190
		var value := Kit.label(fact[1], "PaperBody", true)
		line.add_child(Kit.row(12, [name, value]))
		table.add_child(line)
	lower.add_child(table)
	col.add_child(lower)


func first_focus() -> Control:
	return _more
