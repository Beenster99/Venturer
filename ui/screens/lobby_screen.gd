class_name LobbyScreen
extends Screen
## The crew gathers here. A typed watch bill on the left shows who is aboard, where they will start
## and who is ready. The host sets the patrol on the right.

const DUTIES := [
	["periscope", "Periscope", "Look, judge the target, give the order to fire"],
	["helm", "Helm and planes", "Steer, change speed, hold the depth"],
	["hydrophone", "Hydrophone", "Listen, find ships, keep the plot"],
	["", "Anywhere", "Move about and help where needed"],
]

var _bill: VBoxContainer
var _orders: VBoxContainer
var _orders_for := ""
var _code: Label
var _go: Button
var _note: Label
var _side: VBoxContainer
var _copy: Button
var _link: Label
var _port: Button


func _init() -> void:
	super()
	hints = [["ui_accept", "Select"], ["ui_cancel", "Leave the lobby"]]


func build() -> void:
	_orders_for = ""
	add_child(wash(0.86, false))
	var frame := Kit.row(56)
	Kit.full_rect(frame)
	frame.offset_left = 96
	frame.offset_top = 60
	frame.offset_right = -96
	frame.offset_bottom = -100
	add_child(frame)

	var sheet := PaperPanel.new(44)
	sheet.size_flags_horizontal = SIZE_EXPAND_FILL
	sheet.size_flags_stretch_ratio = 1.5
	sheet.size_flags_vertical = SIZE_EXPAND_FILL
	var page := Kit.column(10)
	page.add_child(Kit.label("Watch bill", "PaperHeading"))
	page.add_child(Kit.label("Choose where you will start. Anyone can move to another station during the patrol.", "PaperNote", true))
	page.add_child(Kit.spacer(false, Vector2(0, 8)))
	_bill = Kit.column(0)
	page.add_child(_bill)
	var rule := HSeparator.new()
	rule.theme_type_variation = "PaperLine"
	page.add_child(rule)
	page.add_child(Kit.spacer(false, Vector2(0, 10)))
	_orders = Kit.column(10)
	page.add_child(_orders)
	sheet.add_child(Kit.scroll(page))
	frame.add_child(sheet)

	_side = Kit.column(16)
	_side.size_flags_horizontal = SIZE_EXPAND_FILL
	frame.add_child(_side)
	_build_side()

	if not UI.crew.roster_changed.is_connected(_refresh):
		UI.crew.roster_changed.connect(_refresh)
		UI.crew.options_changed.connect(_refresh)
		UI.crew.host_link_changed.connect(_refresh)
		UI.crew.connection_changed.connect(func(_s: String) -> void: _refresh())
	_refresh()


func first_focus() -> Control:
	return _go


## Where the crew is bound. The host can change it on the sea map, and everyone can look at it.
func _fill_orders() -> void:
	var options := UI.crew.options()
	var signature := JSON.stringify([options.get("scenario_id"), options.get("date"), options.get("boat_id"), options.get("resume_title"), UI.crew.is_host()])
	if signature == _orders_for:
		return
	_orders_for = signature
	Kit.clear(_orders)
	var scenario := Library.scenario(options.get("scenario_id", "first_contact"), options.get("date", ""))
	var boat := Library.boat(options.get("boat_id", "t_class"))
	var resuming: String = options.get("resume_title", "")
	_orders.add_child(Kit.label("%s, %s" % [scenario.title, scenario.date_text], "PaperSubheading", true))
	if resuming != "":
		_orders.add_child(Kit.label("Carrying on a saved patrol: %s" % resuming, "PaperBody", true))
	else:
		_orders.add_child(Kit.label("Orders for " + boat.display_name, "TypedStrong", true))
	_orders.add_child(Kit.label(scenario.orders.replace("\n\n", "\n"), "Typed", true))
	if resuming == "" and Library.areas().size() > 0:
		var map := Kit.button("Choose where to patrol" if UI.crew.is_host() else "Look at the sea map", "PaperButton", func() -> void: UI.push(AreaScreen.new()))
		map.name = "SeaMap"
		map.size_flags_horizontal = SIZE_SHRINK_BEGIN
		_orders.add_child(map)


func _build_side() -> void:
	var host := UI.crew.is_host()
	var code_box := PanelContainer.new()
	var code_col := Kit.column(6)
	code_col.add_child(Kit.label("Crew code", "Quiet"))
	var line := Kit.row(18)
	_code = Kit.label("", "Display")
	_code.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(_code)
	var copy := Kit.button("Copy", "Slot", func() -> void:
		DisplayServer.clipboard_set(UI.crew.code())
		UI.notice("Code copied. Send it to your crew."))
	copy.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(copy)
	_copy = copy
	code_col.add_child(line)
	_link = Kit.label("", "Quiet", true)
	code_col.add_child(_link)
	_port = Kit.button("Copy the port number", "Slot", func() -> void: DisplayServer.clipboard_set(str(UI.crew.host_link().get("port", ""))))
	_port.size_flags_horizontal = SIZE_SHRINK_BEGIN
	code_col.add_child(_port)
	code_box.add_child(code_col)
	_side.add_child(code_box)

	var orders := PanelContainer.new()
	orders.size_flags_vertical = SIZE_EXPAND_FILL
	var col := Kit.column(0)
	col.add_child(Kit.label("How this patrol is set", "Subheading"))
	col.add_child(Kit.spacer(false, Vector2(0, 10)))
	for key: String in ["gameplay/difficulty", "gameplay/crew_help", "gameplay/navigation_aids", "gameplay/firing_aids", "gameplay/max_time_rate", "multiplayer/join_policy"]:
		# A saved patrol keeps the difficulty it began with
		if key == "gameplay/difficulty" and UI.crew.options().get("resume_title", "") != "":
			continue
		var row := SettingRow.new(SettingsSchema.row(key))
		row.compact = true
		col.add_child(row)
	if not host:
		col.add_child(Kit.margin(Kit.label("The host sets these.", "Small"), 18, 10, 0, 0))
	orders.add_child(Kit.scroll(col))
	_side.add_child(orders)

	_note = Kit.label("", "Quiet", true)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_side.add_child(_note)
	_go = Kit.button("", "Primary", _press_go)
	_go.size_flags_horizontal = SIZE_SHRINK_END
	_go.custom_minimum_size.x = 320
	_side.add_child(_go)


func _refresh() -> void:
	if not is_inside_tree():
		return
	var focused := get_viewport().gui_get_focus_owner()
	var focus_name := focused.name if focused and _bill.is_ancestor_of(focused) else &""
	Kit.clear(_bill)
	var roster := UI.crew.roster()
	for i in 3:
		_bill.add_child(_person(roster[i] if i < roster.size() else {}, i))
	if focus_name != &"":
		var again := _bill.find_child(focus_name, true, false)
		if again:
			UI.quiet_focus(again)
	_fill_orders()
	var code := UI.crew.code()
	_code.text = code if code != "" else "Getting a code"
	_code.theme_type_variation = "Display" if code != "" else "Subheading"

	_copy.disabled = code == ""
	var link := UI.crew.host_link()
	_link.text = str(link.get("text", ""))
	_link.visible = _link.text != ""
	_link.add_theme_color_override("font_color", VTheme.colour({"open": "good", "manual": "caution", "offline": "caution"}.get(link.get("status", ""), "fog")))
	_port.visible = link.get("status", "") == "manual"
	var waiting := PackedStringArray()
	for player: Dictionary in roster:
		if not player.get("ready", false) and not player.get("is_host", false):
			waiting.append(player.name)
	if UI.crew.is_host():
		_go.text = "Put to sea"
		_go.disabled = not waiting.is_empty()
		if not waiting.is_empty():
			_note.text = "Waiting for %s to be ready." % " and ".join(waiting)
		elif roster.size() == 1:
			_note.text = "You can go alone. Friends can join later."
		else:
			_note.text = "All ready."
	else:
		var ready: bool = UI.crew.me().get("ready", false)
		_go.text = "Not ready after all" if ready else "I’m ready"
		_note.text = "Waiting for the host to put to sea." if ready else "Tell the host when you are ready."


func _person(player: Dictionary, index: int) -> Control:
	var col := Kit.column(6)
	var rule := HSeparator.new()
	rule.theme_type_variation = "PaperLine"
	col.add_child(rule)
	var body := Kit.row(20)
	body.custom_minimum_size.y = 112
	var words := Kit.column(2)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	if player.is_empty():
		words.add_child(Kit.label("Sailors of the watch", "Typed"))
		words.add_child(Kit.label("An open place. The boat’s own crew cover it until a friend joins.", "PaperNote", true))
		body.add_child(words)
		col.add_child(body)
		return col
	words.add_child(Kit.label(player.name + ("  (you)" if player.get("is_local", false) else ""), "TypedStrong"))
	var facts := PackedStringArray()
	if player.get("is_host", false): facts.append("Host")
	if not player.get("connected", true): facts.append("Connection lost, keeping their place")
	elif Settings.get_value("multiplayer/show_ping") and not player.get("is_local", false):
		facts.append(Library.ping_words(player.get("ping_ms", 0)))
	words.add_child(Kit.label(", ".join(facts), "PaperNote"))
	body.add_child(words)

	var duty: String = player.get("station", "")
	if player.get("is_local", false):
		var pick := Kit.button(_duty_name(duty), "PaperButton", _next_duty)
		pick.name = "Duty%d" % index
		pick.custom_minimum_size.x = 250
		pick.size_flags_vertical = SIZE_SHRINK_CENTER
		pick.tooltip_text = _duty_help(duty)
		body.add_child(pick)
	else:
		var where := Kit.label(_duty_name(duty), "Typed")
		where.custom_minimum_size.x = 250
		where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(where)
	var stamp := Stamp.new("Ready" if player.get("ready", false) or player.get("is_host", false) else "")
	body.add_child(stamp)
	if UI.crew.is_host() and not player.get("is_local", false):
		var off := Kit.button("Remove", "PaperButton", func() -> void:
			UI.confirm("Remove %s?" % player.name, "They can come back with the code, unless you set joining to nobody new.", "Remove", "Keep",
				func() -> void: UI.crew.remove(player.peer_id)))
		off.size_flags_vertical = SIZE_SHRINK_CENTER
		body.add_child(off)
	col.add_child(body)
	if player.get("is_local", false):
		words.add_child(Kit.label(_duty_help(duty), "PaperNote", true))
	return col


func _duty_name(id: String) -> String:
	for duty: Array in DUTIES:
		if duty[0] == id:
			return duty[1]
	return Library.station_name(id)


func _duty_help(id: String) -> String:
	for duty: Array in DUTIES:
		if duty[0] == id:
			return duty[2] + "."
	return ""


func _next_duty() -> void:
	var taken: Array = []
	for player: Dictionary in UI.crew.roster():
		if not player.get("is_local", false):
			taken.append(player.get("station", ""))
	var at := 0
	for i in DUTIES.size():
		if DUTIES[i][0] == UI.crew.me().get("station", ""):
			at = i
	for step in range(1, DUTIES.size() + 1):
		var id: String = DUTIES[(at + step) % DUTIES.size()][0]
		if id == "" or not id in taken:
			UI.crew.set_station(id)
			_refresh()
			return


func _press_go() -> void:
	if UI.crew.is_host():
		UI.sound("stamp")
		_go.disabled = true
		var options := UI.crew.options()
		if UI.keeper.resuming != "":
			var resume := {"scenario_id": options.scenario_id, "resume": PatrolStore.read(UI.keeper.resuming)}
			# The sea bed and coast come from the seed, so it has to be the one the patrol began with
			resume.seed = resume.resume.get("state", {}).get("world", {}).get("seed_value", 0)
			for key: String in ["boat_id", "date", "difficulty"]:
				if options.has(key): resume[key] = options[key]
			UI.start_requested.emit(resume)
			return
		UI.start_requested.emit({"scenario_id": options.get("scenario_id", "first_contact"), "boat_id": options.get("boat_id", "t_class"), "date": options.get("date", ""),
			"difficulty": Settings.get_value("gameplay/difficulty")})
	else:
		UI.crew.set_ready(not UI.crew.me().get("ready", false))
		_refresh()


func on_back() -> bool:
	var leave := func() -> void:
		UI.keeper.resuming = ""
		UI.crew.leave()
		UI.pop()
	if UI.crew.roster().size() > 1:
		if UI.crew.is_host():
			UI.confirm("Close the lobby?", "Everyone in it goes back to the main menu.", "Close it", "Stay", leave)
		else:
			UI.confirm("Leave this crew?", "You can come back with the same code.", "Leave", "Stay", leave)
	else:
		leave.call()
	return true
