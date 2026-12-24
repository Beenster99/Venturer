class_name MainMenu
extends Screen
## The first screen. Only offers what this build can do: Continue appears once there is a saved
## patrol, and Training once there is a training trip.

var _items: VBoxContainer
var _about: Label                 ## What the chosen line leads to


func _init() -> void:
	super()
	hints = [["ui_accept", "Select"]]


func build() -> void:
	add_child(wash(0.72))
	var tally := Tally.new()
	tally.position = Vector2(0, 112)
	tally.size = Vector2(1080, 132)
	add_child(tally)
	var line := Kit.label("A British submarine at war, 1940 to 1945", "Subheading")
	line.position = Vector2(134, 262)
	add_child(line)

	_about = Kit.label("", "Quiet", true)
	_about.position = Vector2(134, 312)
	_about.custom_minimum_size.x = 620
	_about.size.x = 620
	add_child(_about)
	_items = Kit.column(0)
	_items.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	_items.offset_left = 100
	_items.offset_top = -650
	_items.offset_bottom = -84
	_items.offset_right = 640
	_items.alignment = BoxContainer.ALIGNMENT_END
	add_child(_items)
	if PatrolStore.has_any() and Net.has_method("save_patrol"):
		_add("Continue", func() -> void: UI.push(SavesScreen.new()), "Go on with a saved patrol or campaign.")
	_add("Start a campaign", func() -> void: UI.push(NewCampaignScreen.new()), "Many patrols with one crew. The boat, the date and the damage carry over.")
	_add("Single patrol", _host, "One trip in waters and a month of your choosing, alone or with friends.")
	if Library.data_ids("scenarios").has("training"):
		_add("Training trip", _train, "A quiet day with no enemy. Each station explains itself.")
	_add("Join a crew", func() -> void: UI.push(JoinScreen.new()), "Join a friend’s boat with the code they send you.")
	_add("Submarines", func() -> void: UI.push(SubmarinesScreen.new()), "See the four classes, and compare them.")
	_add("Handbook", func() -> void: UI.open_handbook("contents"), "How the boat works, the ships you may meet, and true accounts.")
	_add("Settings", func() -> void: UI.push(SettingsScreen.new()), "Picture, sound, controls and ease of reading.")
	_add("Credits", func() -> void: UI.push(CreditsScreen.new()))
	_add("Quit", _quit)

	_tell_of_last_session()
	if not UI.last_session.ended_badly.is_connected(_tell_of_last_session):
		UI.last_session.ended_badly.connect(_tell_of_last_session)

	var version := Kit.label("Version " + Version.number, "Small")
	version.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	version.offset_left = -330
	version.offset_top = -62
	version.offset_right = -96
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version.add_theme_color_override("font_outline_color", VTheme.colour("night"))
	version.add_theme_constant_override("outline_size", 8)
	add_child(version)


## The game did not close properly last time. Said once, to one side, and never in the way.
func _tell_of_last_session() -> void:
	if UI.last_session.last.is_empty() or has_node("LastTime"):
		return
	var card := PanelContainer.new()
	card.name = "LastTime"
	card.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	card.grow_horizontal = GROW_DIRECTION_BEGIN
	card.grow_vertical = GROW_DIRECTION_BEGIN
	card.offset_right = -96
	card.offset_bottom = -96
	card.custom_minimum_size.x = 560
	var col := Kit.column(12)
	card.add_child(col)
	col.add_child(Kit.label("The game did not close properly last time", "Subheading", true))
	var save := UI.last_session.save_left()
	var was_at_sea: bool = UI.last_session.last.get("place", "") == "on patrol"
	col.add_child(Kit.label("The patrol was saved at %s, and you can go on from there." % save_time(save) if not save.is_empty()
		else "A patrol was under way, and nothing of it could be saved." if was_at_sea and int(UI.last_session.last.get("crew", 1)) == 1
		else "Nothing was lost.", "Quiet", true))
	var ways := Kit.row(12)
	col.add_child(ways)
	var done := func() -> void:
		UI.last_session.last = {}
		card.queue_free()
		UI.quiet_focus(first_focus())
	if not save.is_empty():
		ways.add_child(Kit.button("Carry on", "Primary", func() -> void:
			UI.last_session.last = {}
			card.queue_free()
			SavesScreen.carry_on(save)))
	ways.add_child(Kit.button("What went wrong", "", func() -> void: UI.push(ProblemScreen.new())))
	ways.add_child(Kit.button("Close", "", done))
	add_child(card)
	Kit.appear(card, 0.5)


static func save_time(save: Dictionary) -> String:
	var then := Time.get_datetime_dict_from_unix_time(int(save.saved_at) + int(Time.get_time_zone_from_system().bias) * 60)
	return Units.clock(then.hour + then.minute / 60.0)


func _add(text: String, action: Callable, about := "") -> void:
	var b := Kit.button(text, "MenuItem", action)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	b.custom_minimum_size.x = 380
	b.focus_entered.connect(func() -> void: _about.text = about)
	b.mouse_entered.connect(func() -> void: _about.text = about)
	_items.add_child(b)


func first_focus() -> Control:
	return _items.get_child(0)


func on_back() -> bool:
	_quit()
	return true


func _host() -> void:
	UI.keeper.resuming = ""
	UI.crew.host({"solo": false, "boat_id": "t_class", "scenario_id": "first_contact"})
	UI.push(LobbyScreen.new())


## A quiet day in home waters, alone and at once. Friends are not needed to learn the boat.
func _train() -> void:
	UI.keeper.resuming = ""
	UI.crew.host({"solo": true, "boat_id": "t_class", "scenario_id": "training"})
	UI.start_requested.emit({"scenario_id": "training", "boat_id": "t_class", "date": Library.data("scenarios", "training").get("date", ""), "difficulty": "calm"})


func _quit() -> void:
	UI.confirm("Leave the game?", "Your settings are saved.", "Quit to desktop", "Stay", func() -> void: Game.quit())
