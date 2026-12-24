class_name SavesScreen
extends Screen
## Patrols that were left partway through. Pick one to gather the crew and carry on.

var _list: VBoxContainer


func _init() -> void:
	super()
	hints = [["ui_accept", "Select"], ["ui_cancel", "Main menu"]]


func build() -> void:
	add_child(wash(0.86, false))
	var sheet := PaperPanel.new(48)
	sheet.set_anchors_preset(PRESET_VCENTER_WIDE)
	sheet.anchor_left = 0.5
	sheet.anchor_right = 0.5
	sheet.anchor_top = 0.0
	sheet.anchor_bottom = 1.0
	sheet.offset_left = -560
	sheet.offset_right = 560
	sheet.offset_top = 70
	sheet.offset_bottom = -110
	add_child(sheet)
	var page := Kit.column(6)
	sheet.add_child(page)
	page.add_child(Kit.label("Saved campaigns and patrols", "PaperHeading"))
	page.add_child(Kit.label("The host's computer keeps the patrol. Friends join with the crew code and get their old places back.", "PaperNote", true))
	page.add_child(Kit.spacer(false, Vector2(0, 8)))
	_list = Kit.column(0)
	page.add_child(Kit.scroll(_list))
	_fill()


func first_focus() -> Control:
	return _list.find_child("CarryOn*", true, false) as Control


func _fill() -> void:
	Kit.clear(_list)
	var all := PatrolStore.list()
	for i in all.size():
		_list.add_child(_slip(all[i], i))
	if all.is_empty():
		_list.add_child(Kit.label("There are no saved patrols.", "PaperBody"))


func _slip(about: Dictionary, index: int) -> Control:
	var col := Kit.column(6)
	var rule := HSeparator.new()
	rule.theme_type_variation = "PaperLine"
	col.add_child(rule)
	var words := Kit.column(2)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_child(Kit.label(about.title, "PaperSubheading", true))
	var where := "%s, %s. %s at sea." % [about.date_text, Units.clock(about.hour), Units.duration(about.elapsed_s)]
	if about.get("campaign", false):
		where = "%s, %s" % [about.date_text, "on patrol from %s." % about.port if about.at_sea else "in port at %s." % about.port]
	words.add_child(Kit.label(where, "Typed", true))
	words.add_child(Kit.label("%s, with %s. Saved %s." % [about.boat, names_in_words(about.crew), _when(about.saved_at)], "PaperNote", true))
	if about.get("state", "") != "" and about.get("at_sea", true):
		words.add_child(Kit.label(about.state, "PaperBody", true))
	var go := Kit.button("Carry on", "PaperButton", carry_on.bind(about))
	go.name = "CarryOn%d" % index
	var drop := Kit.button("Delete", "PaperButton", func() -> void:
		UI.confirm("Delete this campaign?" if about.get("campaign", false) else "Delete this patrol?", "%s, %s. It cannot be brought back." % [about.title, about.date_text], "Delete", "Keep", func() -> void:
			PatrolStore.remove(about.id)
			_fill()))
	for button: Button in [go, drop]:
		button.size_flags_vertical = SIZE_SHRINK_CENTER
	col.add_child(Kit.margin(Kit.row(12, [words, go, drop]), 0, 8, 0, 12))
	return col


static func carry_on(about: Dictionary) -> void:
	if not PatrolStore.readable(about.id):
		UI.notice("This patrol was saved by a different version of the game, or its file is damaged, so it cannot be opened.", "caution")
		return
	if about.get("campaign", false):
		UI.campaign.open(about)
	else:
		UI.keeper.open_lobby(about)


static func names_in_words(crew: PackedStringArray) -> String:
	if crew.size() < 2:
		return "".join(crew)
	return ", ".join(crew.slice(0, -1)) + " and " + crew[-1]


static func _when(unix: float) -> String:
	var zone: int = Time.get_time_zone_from_system().bias * 60
	var then := Time.get_datetime_dict_from_unix_time(int(unix) + zone)
	var today := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) + zone)
	var day := Time.get_date_string_from_unix_time(int(unix) + zone)
	var clock := Units.clock(then.hour + then.minute / 60.0)
	return "today at " + clock if day == today else "on %s at %s" % [Units.date(day), clock]
