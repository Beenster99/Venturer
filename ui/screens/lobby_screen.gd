class_name LobbyScreen
extends Screen
## The crew gathers here. A typed watch bill on the left shows who is aboard, where they will start
## and who is ready. The host sets the patrol on the right.

const DUTIES := [
	["attack", "Periscope and torpedoes", "Look, judge the target, fire"],
	["helm", "Helm and depth", "Steer, change speed, hold the depth"],
	["sensors", "Hydrophone and chart", "Listen, find ships, keep the plot"],
	["engineering", "Engineering", "Look after the engines, the batteries and repairs"],
	["", "Anywhere", "Move about and help where needed"],
]

var _bill: VBoxContainer
var _orders: VBoxContainer
var _orders_for := ""
var _code: Label
var _go: Button
var _help: Label                  ## What the row under the pointer sets
var _note: Label
var _side: VBoxContainer
var _copy: Button
var _link: Label
var _port: Button
var _long: Button
var _difficulty: Control
var _map: SeaMap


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
	UI.campaign.offer_highest_level.call_deferred()


func first_focus() -> Control:
	return _go


## Where the crew is bound. The host can change it on the sea map, and everyone can look at it.
func _fill_orders() -> void:
	var options := UI.crew.options()
	var signature := JSON.stringify([options.get("scenario_id"), options.get("date"), options.get("boat_id"), options.get("resume_title"), UI.crew.is_host(), options.get("campaign"), options.get("campaign_news")])
	if signature == _orders_for:
		return
	_orders_for = signature
	Kit.clear(_orders)
	_show_place(options)
	if UI.campaign.running():
		_fill_port(options)
		return
	var scenario := Library.scenario(options.get("scenario_id", "first_contact"), options.get("date", ""))
	var boat := Library.boat(options.get("boat_id", "t_class"))
	var resuming: String = options.get("resume_title", "")
	_orders.add_child(Kit.label("%s, %s" % [scenario.title, scenario.date_text], "PaperSubheading", true))
	if resuming != "":
		_orders.add_child(Kit.label("Carrying on a saved patrol: %s" % resuming, "PaperBody", true))
	else:
		_orders.add_child(Kit.label("Orders for %s, %s" % [boat.display_name, boat.get("class_name", "")], "TypedStrong", true))
	_orders.add_child(Kit.label(scenario.orders.replace("\n\n", "\n"), "Typed", true))
	if resuming == "" and Library.areas().size() > 0:
		var map := Kit.button("Choose where to patrol" if UI.crew.is_host() else "Look at the sea map", "PaperButton", func() -> void: UI.push(AreaScreen.new()))
		map.name = "SeaMap"
		map.size_flags_horizontal = SIZE_SHRINK_BEGIN
		var ways := Kit.row(10, [map])
		if UI.crew.is_host() and boats_for(scenario.date).size() > 1:
			var other := _door("Take another boat", _next_boat.bind(scenario.date))
			other.tooltip_text = boat.get("summary", "")
			ways.add_child(other)
		_orders.add_child(ways)


## The chart beside the settings: the area on the chart table, and the port in a campaign.
func _show_place(options: Dictionary) -> void:
	var id: String = options.get("scenario_id", "first_contact")
	var here: Dictionary = {}
	if UI.campaign.running():
		var seen := UI.campaign.view()
		_map.port = seen.port
		for area: Dictionary in seen.areas:
			if area.id == id: here = {"id": id, "title": area.name, "lon": area.lon, "lat": area.lat}
	else:
		for area: Dictionary in Library.areas():
			if area.id == id: here = area
	_map.show_only(here)


## Between the patrols of a campaign: where she lies, what the last days brought, and the ways to look further.
func _fill_port(options: Dictionary) -> void:
	var seen := UI.campaign.view()
	var name := UI.campaign.her_name()
	var resuming: String = options.get("resume_title", "")
	if resuming != "":
		_orders.add_child(Kit.label("At sea, %s" % Units.date(seen.date), "PaperSubheading", true))
		_orders.add_child(Kit.label("Carrying on a saved patrol: %s, %s." % [CampaignKeeper.area_name(seen, options.scenario_id), resuming], "PaperBody", true))
		return
	if seen.state == "over":
		_orders.add_child(Kit.label("%s, %s" % [seen.port.name, Units.date(seen.date)], "PaperSubheading", true))
		_orders.add_child(Kit.label("The war in Europe is over, and the log is complete.", "Typed", true))
		_orders.add_child(_door("The log", func() -> void: UI.push(PortOfficeScreen.new("log"))))
		return
	if seen.state == "at_sea":
		_orders.add_child(Kit.label("%s, %s" % [CampaignKeeper.area_name(seen, seen.patrol.area), Units.date(seen.date)], "PaperSubheading", true))
		_orders.add_child(Kit.label("%s has reached her patrol area." % name, "Typed", true))
		return
	_orders.add_child(Kit.label("%s, %s" % [seen.port.name, Units.date(seen.date)], "PaperSubheading", true))
	var boat: Dictionary = seen.boat if seen.boat != null else {"ready_on": null, "repair_days": 0}
	var state := "%s is ready for sea." % name
	if seen.boat == null:
		state = "We have no boat. The flotilla has others."
	elif boat.ready_on != null:
		state = "%s is in dock until %s." % [name, Units.date(boat.ready_on)]
	elif int(boat.repair_days) > 0:
		state = "%s can sail as she is. Putting everything right would take %s." % [name, CampaignKeeper.days(int(boat.repair_days))]
	_orders.add_child(Kit.label(state, "Typed", true))
	_orders.add_child(Kit.label("On the chart table: %s." % CampaignKeeper.area_name(seen, options.get("scenario_id", "")), "Typed", true))
	for item: Dictionary in UI.campaign.news():
		_orders.add_child(Kit.label(item.text if item.date == "" else "%s. %s" % [Units.date(item.date), item.text], "PaperNote", true))
	var doors := HFlowContainer.new()
	doors.add_theme_constant_override("h_separation", 10)
	doors.add_theme_constant_override("v_separation", 10)
	doors.add_child(_door("Chart and reports", func() -> void: UI.push(ChartRoomScreen.new())))
	for page: Array in PortOfficeScreen.PAGES:
		doors.add_child(_door(page[1], func() -> void: UI.push(PortOfficeScreen.new(page[0]))))
	_orders.add_child(doors)
	if not UI.crew.is_host():
		return
	var stay := HFlowContainer.new()
	stay.add_theme_constant_override("h_separation", 10)
	stay.add_theme_constant_override("v_separation", 10)
	stay.add_child(Kit.label("Stay in port", "PaperBody"))
	var spans: Array = [[1, "1 day"], [7, "1 week"]]
	if boat.ready_on != null:
		spans.append([clampi(_days_between(seen.date, boat.ready_on), 1, 60), "Until she is out of dock"])
	elif int(boat.repair_days) > 0:
		spans.append([clampi(int(boat.repair_days), 1, 60), "Until she is mended"])
	spans.append([30, "Until a report comes in"])
	for span: Array in spans:
		var wait := _door(span[1], func() -> void: UI.campaign.order("wait", {"days": span[0], "until_news": span == spans[-1]}))
		wait.name = "Wait%d" % spans.find(span)
		stay.add_child(wait)
	_orders.add_child(stay)


func _door(text: String, action: Callable) -> Button:
	var b := Kit.button(text, "PaperButton", action)
	b.name = text.validate_node_name().replace(" ", "")
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	return b


static func _days_between(from: String, to: String) -> int:
	return ceili((Time.get_unix_time_from_datetime_string(to) - Time.get_unix_time_from_datetime_string(from)) / 86400.0)


## The boats that are ready to play and were in service on that date.
static func boats_for(date: String) -> PackedStringArray:
	var out := PackedStringArray()
	for boat: Array in SubmarinesScreen.CLASSES:
		if ResourceLoader.exists("res://assets/boats/%s/interior.tscn" % boat[0]) and str(Library.data("boats", boat[0]).get("in_service_from", "")).left(4) <= date.left(4):
			out.append(boat[0])
	return out


func _next_boat(date: String) -> void:
	var boats := boats_for(date)
	UI.crew.set_options({"boat_id": boats[(boats.find(UI.crew.options().get("boat_id", "t_class")) + 1) % boats.size()]})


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
	_long = Kit.button("Copy the long code", "Slot", func() -> void:
		DisplayServer.clipboard_set(str(UI.crew.host_link().get("long_code", "")))
		UI.notice("Long code copied. It holds your internet address, so send it only to your crew."))
	_long.size_flags_horizontal = SIZE_SHRINK_BEGIN
	code_col.add_child(_long)
	_long.add_theme_color_override("font_color", VTheme.colour("fog"))
	code_box.add_child(code_col)
	code_box.visible = host         # A friend has already used it, and only the host can let people in
	_side.add_child(code_box)

	var orders := PanelContainer.new()
	orders.size_flags_vertical = SIZE_EXPAND_FILL
	var col := Kit.column(0)
	col.add_child(Kit.label("How this patrol is set", "Subheading"))
	col.add_child(Kit.spacer(false, Vector2(0, 10)))
	for key: String in ["gameplay/difficulty", "gameplay/crew_help", "gameplay/navigation_aids", "gameplay/firing_aids", "gameplay/max_time_rate", "multiplayer/join_policy"]:
		var row := SettingRow.new(SettingsSchema.row(key))
		row.compact = true
		row.focus_entered.connect(_explain.bind(key))
		row.mouse_entered.connect(_explain.bind(key))
		col.add_child(row)
		if key == "gameplay/difficulty": _difficulty = row
	if not host:
		col.add_child(Kit.margin(Kit.label("The host sets these.", "Small"), 18, 10, 0, 0))
	_help = Kit.label("", "Quiet", true)
	col.add_child(Kit.margin(_help, 18, 14, 18, 0))
	var rows := Kit.scroll(col)
	orders.add_child(rows)
	_side.add_child(orders)
	# The rows take the room they need, and the chart of where she is bound has the rest, if there is enough of it
	orders.size_flags_vertical = SIZE_FILL
	_map = SeaMap.new()
	_map.size_flags_vertical = SIZE_EXPAND_FILL
	_map.mouse_filter = MOUSE_FILTER_IGNORE
	_map.small = true
	_side.add_child(_map)
	var fit := func() -> void:
		var others := 0.0
		for part: Control in _side.get_children():
			if part != orders and part != _map and part.visible: others += part.get_combined_minimum_size().y + 16.0
		var room := _side.size.y - others - 24.0
		var needed := col.get_combined_minimum_size().y
		var edges := orders.get_theme_stylebox("panel").get_minimum_size().y
		_map.visible = room - needed - edges > 140.0
		orders.size_flags_vertical = SIZE_FILL if _map.visible else SIZE_EXPAND_FILL
		rows.custom_minimum_size.y = minf(needed, maxf(room - edges, 120.0))
	_side.resized.connect(fit)
	col.minimum_size_changed.connect(fit)
	_side.minimum_size_changed.connect(fit)

	_note = Kit.label("", "Quiet", true)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_side.add_child(_note)
	_go = Kit.button("", "Primary", _press_go)
	_go.size_flags_horizontal = SIZE_SHRINK_END
	_go.custom_minimum_size.x = 320
	_side.add_child(_go)


func _explain(key: String) -> void:
	_help.text = SettingsSchema.row(key).help


func _refresh() -> void:
	if not is_inside_tree():
		return
	var focused := get_viewport().gui_get_focus_owner()
	var focus_name := focused.name if focused and (_bill.is_ancestor_of(focused) or _orders.is_ancestor_of(focused)) else &""
	Kit.clear(_bill)
	var roster := UI.crew.roster()
	for i in 3:
		_bill.add_child(_person(roster[i] if i < roster.size() else {}, i))
	_fill_orders()
	# A saved patrol and a campaign keep the difficulty they began with
	_difficulty.visible = UI.crew.options().get("resume_title", "") == "" and not UI.campaign.running()
	if focus_name != &"":
		var again := _bill.find_child(focus_name, true, false)
		if again == null: again = _orders.find_child(focus_name, true, false)
		if again:
			UI.quiet_focus(again)
	var code := UI.crew.code()
	_code.text = code if code != "" else "Getting a code"
	_code.theme_type_variation = "Display" if code != "" else "Subheading"

	_copy.disabled = code == ""
	var link := UI.crew.host_link()
	_link.text = str(link.get("text", ""))
	# Once a friend is in, the way in works
	var needed: bool = link.get("status", "") != "manual" or roster.size() < 2
	_link.visible = _link.text != "" and needed
	_link.add_theme_color_override("font_color", VTheme.colour({"open": "good", "manual": "caution", "offline": "caution"}.get(link.get("status", ""), "fog")))
	_port.visible = link.get("status", "") == "manual" and needed
	_long.visible = str(link.get("long_code", "")) != ""
	var waiting := PackedStringArray()
	for player: Dictionary in roster:
		if not player.get("ready", false) and not player.get("is_host", false):
			waiting.append(player.name)
	if UI.crew.is_host():
		_go.text = "Put to sea"
		_go.disabled = not waiting.is_empty() or UI.campaign.running() and (not UI.campaign.has_boat() or UI.campaign.view().state == "over")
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
	if not facts.is_empty():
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
		if UI.campaign.running():
			var set_out := UI.campaign.sail()
			if set_out.is_empty():
				_go.disabled = false
			else:
				UI.start_requested.emit(set_out)
			return
		UI.start_requested.emit({"scenario_id": options.get("scenario_id", "first_contact"), "boat_id": options.get("boat_id", "t_class"), "date": options.get("date", ""),
			"difficulty": Settings.get_value("gameplay/difficulty")})
	else:
		UI.crew.set_ready(not UI.crew.me().get("ready", false))
		_refresh()


func on_back() -> bool:
	var leave := func() -> void:
		UI.keeper.resuming = ""
		UI.campaign.let_go()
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
