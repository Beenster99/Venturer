class_name PauseMenu
extends Screen
## In-game menu. The patrol keeps running unless the whole crew agrees to pause.

var _start := ""
var _list: VBoxContainer
var _crew_box: VBoxContainer
var _pause: Button
var _pause_note: Label


func _init(start := "") -> void:
	super()
	_start = start
	hints = [["ui_accept", "Select"], ["ui_cancel", "Back to the boat"]]


func build() -> void:
	add_child(wash(0.88))
	_list = Kit.column(2)
	_list.position = Vector2(100, 170)
	_list.custom_minimum_size.x = 520
	add_child(_list)
	_list.add_child(Kit.margin(Kit.label(Library.boat(Game.session.get("boat_id", "t_class")).display_name, "Heading"), 35, 0, 0, 24))
	_add("Back to the boat", UI.pop)
	_add("Handbook", func() -> void: UI.open_handbook())
	_add("Settings", func() -> void: UI.push(SettingsScreen.new()))
	_pause = _add("Pause the patrol", _toggle_pause)
	if Game.has_method("save_patrol") and UI.crew.is_host():
		_add("Save the patrol", func() -> void:
			Game.save_patrol()
			UI.notice("Patrol saved."))
	if SimCommands.CATALOGUE.has("end_patrol"):
		_add("Set course for home", _go_home)
	_add("Leave the patrol", _leave)
	_pause_note = Kit.label("", "Quiet", true)
	_pause_note.custom_minimum_size.x = 460
	_list.add_child(Kit.margin(_pause_note, 35, 18, 0, 0))

	var right := PanelContainer.new()
	right.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	right.offset_left = -860
	right.offset_top = 170
	right.offset_right = -96
	var col := Kit.column(12)
	right.add_child(col)
	col.add_child(Kit.label("Crew", "Subheading"))
	_crew_box = Kit.column(0)
	col.add_child(_crew_box)
	if UI.crew.is_host() and UI.crew.code() != "":
		var line := Kit.row(14)
		line.add_child(Kit.label("Friends can still join with", "Quiet"))
		line.add_child(Kit.label(UI.crew.code(), "Strong"))
		var copy := Kit.button("Copy", "Slot", func() -> void: DisplayServer.clipboard_set(UI.crew.code()))
		line.add_child(copy)
		col.add_child(line)
	add_child(right)
	if not UI.crew.roster_changed.is_connected(_fill_crew):
		UI.crew.roster_changed.connect(_fill_crew)
	_fill_crew()


func _add(text: String, action: Callable) -> Button:
	var b := Kit.button(text, "MenuItem", action)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	b.custom_minimum_size.x = 420
	_list.add_child(b)
	return b


func first_focus() -> Control:
	if _start == "crew":
		var slider := _crew_box.find_child("Mute*", true, false)
		if slider:
			return slider as Control
	return _list.get_child(1)


func _process(_delta: float) -> void:
	var clock: Dictionary = Net.snapshot.get("clock", {})
	var votes: Variant = clock.get("pause_votes", [])
	var count: int = votes.size() if votes is Array or votes is Dictionary else int(votes)
	var total := UI.crew.roster().size()
	var paused: bool = clock.get("paused", false)
	_pause.text = "Carry on" if paused else "Pause the patrol"
	if paused:
		_pause_note.text = "The patrol is paused."
	elif total < 2:
		_pause_note.text = "The patrol is still running."
	elif count > 0:
		_pause_note.text = "%d of %d want to pause. The patrol stops when everyone agrees." % [count, total]
	else:
		_pause_note.text = "The patrol is still running. It pauses only if everyone agrees."


func _toggle_pause() -> void:
	var clock: Dictionary = Net.snapshot.get("clock", {})
	var votes: Variant = clock.get("pause_votes", [])
	var mine: int = UI.crew.me().get("peer_id", 1)
	var voted: bool = clock.get("paused", false) or (votes is Array and mine in votes)
	UI.crew.pause_vote(not voted)


## Ends the patrol whenever the crew has had enough. The boat has to be clear of the enemy first.
func _go_home() -> void:
	UI.confirm("Set course for home?", "The patrol ends here for the whole crew, and the report is written up.", "Set course for home", "Stay out", func() -> void:
		UI.pop()
		Net.send_command("end_patrol", {}))


func _leave() -> void:
	var alone := UI.crew.is_alone()
	var body := "The patrol ends and is not saved."
	if not alone:
		body = "You are the host, so the patrol ends for everyone." if UI.crew.is_host() else "A sailor takes your station. You can come back with the same code."
	UI.confirm("Leave the patrol?", body, "Leave", "Stay aboard", func() -> void: UI.leave_requested.emit())


func _fill_crew() -> void:
	if not is_inside_tree():
		return
	Kit.clear(_crew_box)
	for player: Dictionary in UI.crew.roster():
		_crew_box.add_child(CrewRow.new(player))
