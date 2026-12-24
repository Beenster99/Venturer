class_name MainMenu
extends Screen
## The first screen. Only offers what this build can do: Continue appears once there is a saved
## patrol, and Training once there is a training trip.

var _items: VBoxContainer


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

	_items = Kit.column(2)
	_items.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	_items.offset_left = 100
	_items.offset_top = -650
	_items.offset_bottom = -120
	_items.offset_right = 640
	_items.alignment = BoxContainer.ALIGNMENT_END
	add_child(_items)
	if PatrolStore.has_any() and Net.has_method("save_patrol"):
		_add("Continue", func() -> void: UI.push(SavesScreen.new()))
	if CampaignKeeper.available():
		_add("Start a campaign", func() -> void: UI.push(NewCampaignScreen.new()))
	_add("Single patrol" if CampaignKeeper.available() else "Start a patrol", _host)
	if Library.data_ids("scenarios").has("training"):
		_add("Training trip", _train)
	_add("Join a crew", func() -> void: UI.push(JoinScreen.new()))
	_add("Submarines", func() -> void: UI.push(SubmarinesScreen.new()))
	_add("Handbook", func() -> void: UI.open_handbook("contents"))
	_add("Settings", func() -> void: UI.push(SettingsScreen.new()))
	_add("Credits", func() -> void: UI.push(CreditsScreen.new()))
	_add("Quit", _quit)

	var version := Kit.label("Version " + Version.number, "Small")
	version.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	version.offset_left = -330
	version.offset_top = -62
	version.offset_right = -96
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version.add_theme_color_override("font_outline_color", VTheme.colour("night"))
	version.add_theme_constant_override("outline_size", 8)
	add_child(version)


func _add(text: String, action: Callable) -> void:
	var b := Kit.button(text, "MenuItem", action)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	b.custom_minimum_size.x = 380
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
