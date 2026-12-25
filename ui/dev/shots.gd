extends Node
## Developer tool: opens each screen in turn and saves a picture. Not part of the game.
##   godot --path . --resolution 1920x1080 res://ui/dev/shots.tscn -- out=/tmp/shots only=main,settings

var _out := "/tmp/shots"
var _only: PackedStringArray = []
var _check := false             ## With "check": no pictures, but every page is measured at every window size

const SIZES := [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(1024, 768)]


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="): _out = arg.substr(4)
		if arg == "check": _check = true
		if arg.begins_with("only="): _only = arg.substr(5).split(",")
		if arg.begins_with("set="):
			for pair in arg.substr(4).split(","):
				Settings._values[pair.get_slice(":", 0)] = str_to_var(pair.get_slice(":", 1))
	DirAccess.make_dir_recursive_absolute(_out)
	await get_tree().process_frame
	UI._apply_theme()
	UI._on_setting("graphics/brightness", null)
	UI._on_setting("accessibility/colour_mode", null)
	Settings._values["multiplayer/player_name"] = "Harper"
	Settings._values["gameplay/harbour_films"] = false
	UI.show_main_menu()
	await _shot("main")
	for page: Dictionary in SettingsSchema.PAGES:
		if _want("settings-" + page.id):
			UI.push(SettingsScreen.new(page.id))
			await _shot("settings-" + page.id)
			if page.id == "controls":
				(UI.top() as SettingsScreen)._scroll.scroll_vertical = 900
				await _shot("settings-controls")
			UI.pop()
	if _want("submarines"):
		UI.push(SubmarinesScreen.new())
		await _shot("submarines")
		(UI.top() as SubmarinesScreen)._show("together")
		await _shot("submarines-together")
		(UI.top() as SubmarinesScreen)._show("u_class")
		await _shot("submarines")
		UI.pop()
	if _want("credits"):
		UI.push(CreditsScreen.new())
		await _shot("credits")
		UI.pop()
	if _want("join"):
		UI.push(JoinScreen.new())
		await _shot("join")
		UI.pop()
	if _want("lobby"):
		UI.crew.host({"solo": true})
		UI.push(LobbyScreen.new())
		await _shot("lobby")
		UI.crew.leave()
		UI.pop()
	if _want("confirm"):
		UI._backdrop.set("visible", true)
		(UI.top() as MainMenu)._quit()
		await _shot("confirm")
		for d in get_tree().get_nodes_in_group("ui_dialogs"): d.queue_free()
		await get_tree().process_frame
	for page_id in ["contents"] + Array(HandbookPages.all()):
		if _want("book-" + page_id):
			UI.open_handbook(page_id)
			await _shot("book-" + page_id)
	UI.handbook.close()
	if _want("loading"):
		UI.begin_loading({"scenario_id": "first_contact", "boat_id": "t_class"})
		UI.set_loading(0.62, "Boarding the submarine")
		await get_tree().create_timer(0.8).timeout
		await _shot("loading")
	if _want("report"):
		UI._close_all()
		_plot_a_patrol()
		UI.push(ReportScreen.new({"result": "victory", "title": "Target sunk and clear away", "reasons": ["The target was sunk.", "We got away."], "achievements": [{"text": "Brought a damaged boat home", "points": 12}], "stats": {"fired": 4, "sunk": ["target"], "detected": 1}, "time_s": 5400}))
		await _shot("report")
	for id: String in ["first_contact", "north_of_crete", "off_norway"]:
		if _want("area-" + id):
			UI._close_all()
			if not Net.is_host(): UI.crew.host({"solo": true})
			UI.push(AreaScreen.new())
			(UI.top() as AreaScreen)._choose(id)
			await get_tree().create_timer(2.0).timeout
			await _shot("area-" + id)
	if _want("saves"):
		UI._close_all()
		for about: Array in [["Off Trondheim", "14 March 1942", 13.5, 9400.0, ["Harper", "Ellis", "Rowan"], 4000], ["Off Tripoli", "2 September 1942", 21.2, 30200.0, ["Harper"], 200000]]:
			PatrolStore.write({"state": {}}, {"id": "shot%d" % about[5], "title": about[0], "date_text": about[1], "hour": about[2], "elapsed_s": about[3],
				"saved_at": Time.get_unix_time_from_system() - about[5], "boat": "HM Submarine Tamarisk", "crew": PackedStringArray(about[4]), "options": {}})
		UI.push(SavesScreen.new())
		await _shot("saves")
		for id in ["shot4000", "shot200000"]:
			PatrolStore.remove(id)
	if Array(_only).any(func(id: String) -> bool: return id.begins_with("campaign") or id.begins_with("debug")):
		await _campaign()
	for film: Array in [["film-malta-out", "Malta", false], ["film-lerwick-home", "Lerwick", true]]:
		if film[0] in _only:
			UI._close_all()
			UI._hide_backdrop()
			var port := PortScreen.new(film[1], film[2])
			UI.push(port)
			for at: float in [4.0, 13.0, 22.0]:
				port._film.show_at(at)
				await get_tree().create_timer(3.0).timeout
				await _shot("%s-%d" % [film[0], int(at)])
	for one: Array in [["passage-out", "Lerwick", "off_norway", "out", "1942-02-10", 4], ["passage-home", "Malta", "off_naples", "home", "1942-10-02", 4], ["passage-move", "Holy Loch", "Alexandria", "move", "1941-01-05", 28]]:
		if one[0] in _only:
			UI._close_all()
			UI._hide_backdrop()
			var port: Dictionary = {}
			var other: Dictionary = {}
			for theatre: Dictionary in Library.record("theatres").values():
				for p: Dictionary in theatre.ports:
					if p.name == one[1]: port = p
					if p.name == one[2]: other = p
			if other.is_empty():
				var area: Dictionary = Library.data("scenarios", one[2]).area
				other = {"id": one[2], "name": Library.scenario(one[2]).title, "lon": area.lon, "lat": area.lat}
			var road := SeaRoad.between(other if one[3] == "home" else port, port if one[3] == "home" else other, one[3], one[4], one[5])
			var began := Time.get_ticks_msec()
			UI.push(PassageScreen.new(road))
			var film := UI.top() as PassageScreen
			film.set_process(false)
			for at: float in [2.0, 7.4, 13.8]:
				for step in 20: film.show_at(lerpf(film._time, at, (step + 1) / 20.0))
				await get_tree().create_timer(1.5).timeout
				await _shot("%s-%d" % [one[0], int(at)])
			print(one[0], " drawn in ", Time.get_ticks_msec() - began, " ms")
	if _want("training"):
		await _training()
	for id: String in ["off_norway", "north_of_crete"]:
		if "coast-" + id in _only:
			await _coast(id)
	if "asked-at-sea" in _only:
		await _asked_at_sea()
	if _want("connection"):
		await _connection()
	if "sections" in _only:
		await _sections()
	if "tab-words" in _only:
		await _tab_words()
	if "tab" in _only:
		await _tab()
	if "asked-line" in _only:
		await _asked_line()
	if _want("patrol-hud"):
		await _patrol()
	get_tree().quit()


## The campaign's pages, after a real campaign has gone through some weeks and one short patrol.
func _campaign() -> void:
	UI.crew.leave()
	UI.show_main_menu()
	await _shot("campaign-menu")
	UI.push(NewCampaignScreen.new())
	await _shot("campaign-new")
	(UI.top() as NewCampaignScreen)._begin_on(2)
	(UI.top() as NewCampaignScreen)._sail_from("norway")
	await get_tree().create_timer(2.0).timeout
	await _shot("campaign-new-north")
	UI.pop()
	if Array(_only).any(func(id: String) -> bool: return id.begins_with("debug")):
		await _debug_menu()
	UI.campaign.begin({"seed": 7, "date": "1942-02-01", "theatre": "norway"})
	UI.campaign.order("wait", {"days": 7})
	await _shot("campaign-port")
	UI.push(ChartRoomScreen.new())
	(UI.top() as ChartRoomScreen)._choose("off_norway")
	await get_tree().create_timer(2.0).timeout
	await _shot("campaign-chart")
	(UI.top() as ChartRoomScreen)._choose("first_contact")
	await get_tree().create_timer(2.0).timeout
	await _shot("campaign-far")
	if _want("campaign-request"):
		for i in 12:
			if Requests.in_port(UI.campaign.view()).any(func(r: Dictionary) -> bool: return r.kind == "landing" and not r.passed): break
			UI.campaign.order("wait", {"days": 7})
		for asked: Dictionary in Requests.in_port(UI.campaign.view()):
			print("request ", asked)
			if asked.kind == "landing" and not asked.passed:
				(UI.top() as ChartRoomScreen)._choose(asked.area)
				var board := UI.top().find_child("Board_*", true, false) as Button
				if board == null:
					print("no way to take them aboard")
					break
				board.pressed.emit()
				await get_tree().create_timer(1.5).timeout
				(UI.top() as ChartRoomScreen)._scroll.scroll_vertical = 2000
				await _shot("campaign-request")
				(UI.top() as ChartRoomScreen)._take()
				UI.push(ChartRoomScreen.new())
				print("sails with ", UI.campaign.sail().get("campaign_options", {}).get("requests"))
				break
	UI.pop()
	for page: Array in PortOfficeScreen.PAGES:
		UI.push(PortOfficeScreen.new(page[0]))
		await _shot("campaign-" + page[0])
		UI.pop()
	UI.crew.set_options({"scenario_id": "off_norway"})
	var world := SimWorld.create("off_norway", UI.campaign.sail().campaign_options)
	world.command("end_patrol", {}, 1)
	while world.outcome.is_empty(): world.tick()
	UI.campaign.come_home(world)
	UI.push(DebriefScreen.new(UI.campaign.debrief()))
	await _shot("campaign-debrief")
	PatrolStore.remove(UI.campaign.id)
	UI.crew.leave()


## The debug menu at work: a new campaign that begins at the top, and a request asked for on the chart.
func _debug_menu() -> void:
	# One already begun is only raised after the host has agreed
	UI.campaign.begin({"seed": 7, "date": "1941-03-01", "theatre": "norway"})
	UI.campaign.order("wait", {"days": 3})
	Settings.set_value("debug/highest_level", true)
	var kept: String = UI.campaign.id
	UI.crew.leave()
	UI.show_main_menu()
	UI.campaign.open(PatrolStore.list().filter(func(about: Dictionary) -> bool: return about.id == kept)[0])
	await get_tree().create_timer(0.6).timeout
	print("asked first ", UI.has_dialog(), ", still level ", UI.campaign.view().standing.level)
	await _shot("debug-ask")
	for d: ConfirmDialog in get_tree().get_nodes_in_group("ui_dialogs"):
		(d.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Raise it")[0] as Button).pressed.emit()
	await get_tree().create_timer(0.6).timeout
	print("after yes level ", UI.campaign.view().standing.level)
	PatrolStore.remove(kept)
	UI.crew.leave()
	UI.show_main_menu()
	Settings.set_value("debug/highest_level", true)
	Settings.set_value("debug/ask_for", true)
	UI.campaign.begin({"seed": 7, "date": "1940-07-01", "theatre": "norway"})
	await get_tree().create_timer(1.0).timeout
	print("level ", UI.campaign.view().standing, " crew ", UI.campaign.view().crew)
	for page: String in ["refits", "boats", "log"]:
		UI.push(PortOfficeScreen.new(page))
		await _shot("debug-" + page)
		UI.pop()
	UI.push(PortOfficeScreen.new("boats"))
	for press: String in ["Wish", "Wish_line", "Wish"]:
		var wish := UI.top().find_child(press, true, false) as Button
		print(press, " ", wish != null)
		if wish: wish.pressed.emit()
	await _shot("debug-wish")
	UI.pop()
	UI.push(ChartRoomScreen.new())
	var ask := UI.top().find_child("Ask_look", true, false) as Button
	print("ask ", ask)
	if ask: ask.pressed.emit()
	await get_tree().create_timer(1.0).timeout
	(UI.top() as ChartRoomScreen)._scroll.scroll_vertical = 2000
	await _shot("debug-chart")
	UI.pop()
	PatrolStore.remove(UI.campaign.id)
	UI.crew.leave()
	UI.show_main_menu()
	Settings.set_value("debug/highest_level", false)
	Settings.set_value("debug/ask_for", false)


func _training() -> void:
	UI._close_all()
	Net.leave()
	Net.host_game(true)
	Game.start_patrol({"scenario_id": "training"})
	while Game.state != &"PATROL":
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	await _shot("training")
	Net.send_command("helm", {"heading_deg": 90.0})
	Net.send_command("telegraph", {"order": "half"})
	Events.control_focused.emit("course_order", "")
	await get_tree().create_timer(1.0).timeout
	await _shot("training-helm")
	UI.open_panel("chart")
	await get_tree().create_timer(1.0).timeout
	await _shot("training-chart")
	UI.close_panel()
	UI.hud.set_view("periscope")
	await get_tree().create_timer(1.0).timeout
	await _shot("training-glass")
	UI.hud.set_view("")


## Real requests on the chart of a coast.
func _asked_at_sea() -> void:
	UI._close_all()
	Net.leave()
	Net.host_game(true)
	var asked: Array = []
	for kind: String in ["shell", "beacon", "raid", "rescue"]:
		asked.append({"id": "Q%d" % asked.size(), "kind": kind, "level": 4})
	Game.start_patrol({"scenario_id": "off_norway", "seed": 11, "campaign_options": {"requests": asked}})
	while Game.state != &"PATROL":
		await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout
	print("asked ", Requests.at_sea(Net.snapshot).size())
	UI.open_panel("chart", "requests")
	for step in 2:
		(UI.panel as ChartPanel)._zoom_by(1)
	await get_tree().create_timer(4.0).timeout
	await _shot("asked-at-sea")
	UI.close_panel()


## The connection test with a made-up result, a real one when "connection-real" is asked for, and the ways in.
func _connection() -> void:
	UI.push(JoinScreen.new())
	await _shot("connection-join")
	var page := ConnectionScreen.new()
	UI.push(page)
	if "connection-real" in _only:
		while page._report.get("running", false):
			await get_tree().process_frame
		print(page._report)
		await _shot("connection-real")
	UI.crew.stop_connection_check()
	page.show_report({"running": true, "doing": "Asking the router to open a way in"})
	await _shot("connection-running")
	page.show_report({"running": false, "verdict": "fair", "copy": "x", "hosting": "Friends may not be able to reach a boat on this computer. Somebody else in the crew could host.",
		"joining": "This computer can join almost any boat.", "rows": [
		{"name": "Internet", "state": "good", "text": "The internet answers.", "fix": ""},
		{"name": "Router", "state": "poor", "text": "The router did not open a way in when it was asked.", "fix": "Look for UPnP in the router’s settings and turn it on, or open the port by hand."},
		{"name": "Introduction service", "state": "unknown", "text": "It was not tried.", "fix": ""}]})
	await _shot("connection")
	UI.pop()
	UI.pop()


## Long lines from the crew beside the notice in the corner, with a hint above them.
func _words() -> void:
	var hud := UI.hud
	Net.snapshot_changed.disconnect(hud._on_snapshot)
	hud.contact_log._chip_text.text = "B: Orsa-class torpedo boat, by the look of her, bearing 356°"
	hud.contact_log.chip().show()
	hud.prompt._fill("Press {key:contact_log} for the chart, the state of the boat and the jobs waiting aboard, wherever you are in the boat.")
	hud.prompt.show()
	hud.subtitles.say("First lieutenant", "Contact A: Ankara, supply ship, by the look of her.")
	hud.subtitles.say("First lieutenant", "Now I see her. Contact B: Orsa-class torpedo boat, by the look of her.")
	await _shot("patrol-words")
	Net.snapshot_changed.connect(hud._on_snapshot)


## Three boats across one ship's way, seen close to and far out.
func _asked_line() -> void:
	UI._close_all()
	Net.leave()
	Net.host_game(true)
	Game.start_patrol({"scenario_id": "off_norway", "seed": 11, "campaign_options": {"requests": [{"id": "Q1", "kind": "line", "level": 5}]}})
	while Game.state != &"PATROL":
		await get_tree().process_frame
	get_tree().root.disable_3d = true
	await get_tree().create_timer(2.0).timeout
	print("line ", Requests.at_sea(Net.snapshot))
	UI.open_panel("chart", "requests")
	await get_tree().create_timer(3.0).timeout
	await _shot("asked-line")
	for step in 3:
		(UI.panel as ChartPanel)._zoom_by(1)
	await get_tree().create_timer(3.0).timeout
	await _shot("asked-line-far")
	UI.close_panel()
	get_tree().root.disable_3d = false


## Long and short speech under the open chart and boards. Prints what lies over what, at every shape of screen.
func _tab_words() -> void:
	UI._close_all()
	Net.leave()
	Net.host_game(true)
	Game.start_patrol({"seed": 3})
	while Game.state != &"PATROL":
		await get_tree().process_frame
	get_tree().root.disable_3d = true
	await get_tree().create_timer(1.0).timeout
	for board: String in ["chart", "damage", "torpedo"]:
		UI.open_panel(board, "situation")
		for said: String in ["She is heavy.", "Now I see her. Contact B: Orsa-class torpedo boat, by the look of her, and she is turning towards us.",
				"Signal from base: a supply ship and two escorts were seen at noon off the headland, steering south at nine knots. Weather there was poor, and the report is not confirmed."]:
			await get_tree().process_frame
			hud_say(said)
			if _check:
				for window: Vector2i in SIZES + [Vector2i(3840, 2160)]:
					get_window().size = window
					for i in 6: await get_tree().process_frame
					_words_clear(board, window)
			else:
				await _shot("tab-words")
				if said.length() > 60 and said.length() < 130: DirAccess.copy_absolute("%s/tab-words.jpg" % _out, "%s/tab-words-%s.jpg" % [_out, board])
		UI.close_panel()
	get_tree().root.disable_3d = false


func hud_say(words: String) -> void:
	for old: Node in UI.hud.subtitles.get_children(): old.free()
	UI.hud.subtitles.say("First lieutenant", words)


func _words_clear(board: String, window: Vector2i) -> void:
	var line := UI.hud.subtitles.get_child(-1) as Control
	var at := line.get_global_rect()
	var letters := (line.get_child(0) as Control).get_theme_font_size("normal_font_size")
	var sheet := (UI.panel.get_children().filter(func(c: Node) -> bool: return c is PaperPanel)[0] as Control).get_global_rect()
	var fault := ""
	if at.intersects(sheet): fault += " over the sheet by %.0f" % (sheet.end.y - at.position.y)
	if not Rect2(Vector2.ZERO, UI.hud.get_viewport_rect().size).encloses(at): fault += " off the screen"
	for part: Node in UI.panel.get_children():
		if part is FooterHints and at.position.x < (part as Control).global_position.x + (part as Control).get_combined_minimum_size().x: fault += " over the keys"
	print("WORDS %s %dx%d letters %d of %d%s" % [board, window.x, window.y, letters, Subtitles.font_size(), " MISFIT" + fault if fault != "" else " clear"])


## The sheet on Tab: a quiet boat, the same with faults, and the pictures of the boat and of the listening.
func _tab() -> void:
	UI._close_all()
	Net.leave()
	Net.host_game(true)
	Game.start_patrol({"seed": 3, "difficulty": "calm" if "tab-calm" in _only else "normal"})
	while Game.state != &"PATROL":
		await get_tree().process_frame
	get_tree().root.disable_3d = true
	Net.send_command("periscope_depth", {})
	Net.send_command("telegraph", {"order": "slow"})
	Net.send_command("hydrophone_sweep", {"on": true})
	var sea: Object = Net.get_world()
	sea._add_ship({"id": "one", "ship": "cargo_steamer", "bearing_deg": 70.0, "range_m": 5200.0, "course_deg": 250.0, "speed_kn": 9.0, "zigzag": false})
	sea._add_ship({"id": "two", "ship": "orsa", "bearing_deg": 330.0, "range_m": 6000.0, "course_deg": 100.0, "speed_kn": 14.0, "zigzag": false})
	var heard := 0
	for i in 400:
		heard += 0 if Net.snapshot.get("contacts", []).is_empty() else 1
		Net.send_command("time_vote", {"multiplier": 30 if heard == 0 else 5})
		await get_tree().create_timer(0.5).timeout
		if heard > 160:
			break
	print("contacts ", Net.snapshot.contacts.size(), " time ", Net.snapshot.clock.time_s)
	UI.toggle_map()
	await _shot("tab-situation")
	await _shot("tab-calm")
	(UI.panel as ChartPanel).show_picture("listening")
	await get_tree().create_timer(1.0).timeout
	await _shot("tab-listening")
	_break_things()
	await get_tree().create_timer(0.8).timeout
	(UI.panel as ChartPanel).show_picture("boat")
	await get_tree().create_timer(1.0).timeout
	await _shot("tab-boat")
	UI.toggle_map()
	get_tree().root.disable_3d = false


## The chart of an area with a coast.
func _coast(id: String) -> void:
	UI._close_all()
	Net.leave()
	Net.host_game(true)
	Game.start_patrol({"scenario_id": id, "seed": 11})
	while Game.state != &"PATROL":
		await get_tree().process_frame
	UI.open_panel("chart")
	var chart := UI.panel as ChartPanel
	if "marks-ashore" in _only:
		Net.snapshot_changed.connect(_mark_ashore)
		chart._centre = Vector2(5000, -3000)
		await get_tree().create_timer(1.0).timeout
		await _shot("marks-ashore")
		Net.snapshot_changed.disconnect(_mark_ashore)
	chart._centre = Vector2(7000, -5000)
	chart._zoom_by(1)
	await get_tree().create_timer(1.0).timeout
	await _shot("coast-" + id)


## Plays the real first patrol quickly to a contact, and pictures the display and the boards over it.
func _patrol() -> void:
	UI._close_all()
	Net.host_game(true)
	Game.start_patrol({"seed": 3})
	while Game.state != &"PATROL":
		await get_tree().process_frame
	if _only.is_empty() or "patrol-hud" in _only: await _shot("patrol-hud")
	if "patrol-words" in _only:
		await _words()
	# The room is slow to draw without a graphics card, and nobody is looking at it yet
	get_tree().root.disable_3d = true
	Net.send_command("time_vote", {"multiplier": 60})
	for i in 60:
		await get_tree().create_timer(0.5).timeout
		if Net.snapshot.get("contacts", []).size() > 0:
			break
	await get_tree().create_timer(0.4).timeout
	get_tree().root.disable_3d = false
	print("contacts ", Net.snapshot.contacts.size(), " time ", Net.snapshot.clock.time_s)
	UI.show_control_label({"id": "course_order", "name": "Course to steer", "detail": "Course 045"})
	await _shot("patrol-label")
	UI.clear_control_label()
	var target: String = Net.snapshot.contacts[0].id if not Net.snapshot.contacts.is_empty() else ""
	Net.send_command("solution_target", {"contact": target})
	Net.send_command("solution_set", {"range_m": 2500.0, "course_deg": 250.0, "speed_kn": 11.0})
	Net.send_command("solve", {})
	await get_tree().create_timer(0.5).timeout
	for id: String in ["chart", "damage", "torpedo"]:
		if _want("patrol-" + id):
			UI.open_panel(id)
			if id == "chart":
				var chart := UI.panel as ChartPanel
				for step: Vector2 in [Vector2(-1800, 2600), Vector2(1200, 5200), Vector2(5200, 4300)]:
					chart._add_point(chart.centre() + step)
				Net.send_command("route_follow", {"on": true})
				await get_tree().create_timer(1.0).timeout
				if "torpedo-tracks" in _only:
					_run_torpedoes()
					Net.snapshot_changed.connect(_run_torpedoes)
			if id == "damage":
				_break_things()
				await get_tree().create_timer(0.8).timeout
				(UI.panel as DamagePanel)._choose("engine_room")
			await _shot("patrol-" + id)
			UI.close_panel()
	if _want("patrol-requests"):
		_ask_things()
		Net.snapshot_changed.connect(_ask_things)
		UI.open_panel("chart", "requests")
		await _shot("patrol-requests")
		UI.close_panel()
		Net.snapshot_changed.disconnect(_ask_things)
	if _want("patrol-log"):
		UI.toggle_map()
		await _shot("patrol-log")
		UI.toggle_map()
	if _want("patrol-pause"):
		UI.push(PauseMenu.new())
		await _shot("patrol-pause")
		UI.pop()
	if _want("patrol-report"):
		# A real ending, reached the quick way
		Net.send_command("end_patrol", {})
		await get_tree().create_timer(0.5).timeout
		print("outcome ", Net.snapshot.objective.get("outcome"))
		await get_tree().create_timer(3.5).timeout
		await _shot("patrol-report")
	Game.go_to_menu()


func _want(id: String) -> bool:
	if _only.is_empty(): return true
	for o in _only:
		if id.match(o): return true
	return false


func _shot(id: String) -> void:
	if not _want(id): return
	await get_tree().create_timer(0.5).timeout
	if _check:
		for window in SIZES:
			get_window().size = window
			for i in 4:
				await get_tree().process_frame
			for fault in _misfits():
				print("MISFIT %s at %dx%d: %s" % [id, window.x, window.y, fault])
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, id], 0.9)
	print("shot ", id)


## Words that run off the window, are cut by what holds them, or lie on top of other words.
func _misfits() -> PackedStringArray:
	var out := PackedStringArray()
	var seen: Array = []
	for node in get_tree().root.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or not (c is Label or c is Button or c is RichTextLabel or c is LineEdit) or str(c.get("text")) == "":
			continue
		var words := str(c.get("text")).left(50).replace("\n", " / ")
		var here := c.get_global_rect()
		var room := get_viewport().get_visible_rect()
		var scrolled := false
		var up := c.get_parent()
		var faint := false
		while up is Control:
			if up is ScrollContainer:
				scrolled = true
			if (up as Control).clip_contents and not scrolled:
				room = room.intersection((up as Control).get_global_rect())
			faint = faint or (up as Control).modulate.a < 0.05
			up = up.get_parent()
		if faint or c is StationNames:
			continue
		if here.position.x < room.position.x - 2.0 or here.end.x > room.end.x + 2.0:
			out.append("runs out sideways: %s" % words)
		elif not scrolled and (here.position.y < room.position.y - 2.0 or here.end.y > room.end.y + 2.0):
			out.append("runs out above or below: %s" % words)
		if c is Label and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF:
			var l := c as Label
			var wide := l.get_theme_font("font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			if wide > l.size.x + 2.0:
				out.append("cut short: %s" % words)
		if not scrolled:
			for other: Array in seen:
				var both := (other[0] as Rect2).intersection(here)
				if both.size.x > 6.0 and both.size.y > 6.0 and not (other[2] as Control).is_ancestor_of(c):
					out.append("lies over “%s”: %s" % [other[1], words])
			seen.append([here, words, c])
	return out


## A long patrol off Norway, for the chart in the report.
func _plot_a_patrol() -> void:
	Game.session.merge({"scenario_id": "off_norway", "seed": 11}, true)
	Net.snapshot = {"clock": {"time_s": 0.0, "time_of_day_h": 17.0}, "boat": {}}
	PatrolTrack.start()
	var at := Vector2(-9000, -7000)
	var events := {40: ["aircraft_sighted", "Aircraft, green four-five!"], 95: ["torpedo_fired", ""], 96: ["torpedo_fired", ""], 97: ["torpedo_fired", ""], 99: ["torpedo_hit", ""], 101: ["contact_sunk", "Contact A has gone down."],
		106: ["charge_explosion", ""], 107: ["charge_explosion", ""], 108: ["charge_explosion", ""], 150: ["picked_up", "We have three airmen aboard."]}
	for i in 190:
		var course := 0.9 if i < 60 else (0.35 if i < 100 else (2.6 if i < 130 else 4.0 + (i - 130) * 0.012))
		at += Vector2(sin(course), cos(course)) * 170.0
		Net.snapshot.boat = {"x_m": at.x, "y_m": at.y}
		Net.snapshot.clock = {"time_s": i * 110.0, "time_of_day_h": fmod(17.0 + i * 110.0 / 3600.0, 24.0)}
		PatrolTrack.follow(Net.snapshot)
		if events.has(i): PatrolTrack.add_event({"type": events[i][0], "text": events[i][1]})


## Requests as the simulation gives them, whatever this patrol has.
func _ask_things() -> void:
	var here := Vector2(Net.snapshot.boat.x_m, Net.snapshot.boat.y_m)
	Net.snapshot["requests"] = {"party": {"request": "r1", "people": 2}, "list": [
		{"id": "r1", "kind": "landing", "text": "Two agents are to be put ashore on the beach marked, by night. Friends there will show the letter R.", "received_s": 0.0, "place": {"x_m": here.x + 2500, "y_m": here.y - 2800, "error_m": 300.0}, "letter": "R", "facts": ["The beach is sand, with 5 fathoms about half a mile out."], "result": null},
		{"id": "r2", "kind": "uboat", "text": "Aircraft reports a U-boat on the surface at 1240, steering about 080.", "received_s": 900.0, "place": {"x_m": here.x - 3500, "y_m": here.y + 3000, "error_m": 1800.0}, "letter": null, "facts": [], "result": null},
		{"id": "r3", "kind": "look", "text": "The staff would like to know what ships are lying in the bay.", "received_s": 300.0, "place": {"x_m": here.x + 5200, "y_m": here.y + 2600, "error_m": 0.0}, "letter": null, "facts": [], "result": "We sent them what we saw: two coasters and a trawler."}]}
	if UI.panel: UI.panel.update(Net.snapshot)


## Two running and one that hit, as the rules tell of them.
func _run_torpedoes() -> void:
	var boat: Dictionary = Net.snapshot.boat
	var now: float = Net.snapshot.clock.time_s
	var out: Array = []
	for one: Array in [[60.0, 90.0, "running", 2050.0], [63.0, 82.0, "running", 2000.0], [66.0, 81.0, "running", 1950.0], [330.0, 40.0, "hit", 3100.0], [330.0, 500.0, "missed", 4500.0]]:
		var course := deg_to_rad(one[0])
		out.append({"id": "T%d" % out.size(), "fired_s": now - one[1], "run_s": 150.0, "result": one[2], "from_x_m": boat.x_m, "from_y_m": boat.y_m, "course_deg": one[0], "speed_kn": 45.0,
			"range_m": 4500.0, "x_m": boat.x_m + sin(course) * one[3], "y_m": boat.y_m + cos(course) * one[3]})
	Net.snapshot.weapons["running"] = out
	if UI.panel: UI.panel.update(Net.snapshot)


## The damage board's drawing of each class.
func _sections() -> void:
	var paper := PaperPanel.new(40)
	Kit.full_rect(paper)
	var col := Kit.column(4)
	paper.add_child(col)
	for boat_id: String in ["t_class", "u_class", "s_class", "v_class"]:
		var one := BoatSection.new(boat_id)
		one.rooms = Library.boat(boat_id).compartments.map(func(c: Dictionary) -> Dictionary: return {"id": c.id, "name": c.name, "water": 0.0, "leak_tps": 0.0, "teams": 0})
		one.doors = Library.boat(boat_id).doors
		one.openings = Library.boat(boat_id).get("openings", [])
		one.chosen = "motor_room"
		col.add_child(one)
	UI.add_child(paper)
	await _shot("sections")
	paper.queue_free()


## A bad ten minutes, so the damage board has something to show.
func _break_things() -> void:
	var boat: Object = Net.get_world().boat
	boat.compartments.engine_room.merge({"fire": 0.5, "smoke": 0.6}, true)
	boat.compartments.stowage.merge({"leak": 0.05, "water": 60.0}, true)
	boat.compartments.wardroom.merge({"power": false}, true)
	boat.equipment.diesels.condition = 0.3
	boat.equipment.hydrophone.condition = 0.7
	Net.send_command("door", {"door": "stowage_messes", "shut": true})
	Net.send_command("repair", {"target": "engine_room", "teams": 2})


## Bearings on things ashore, made up so that each state can be looked at.
func _mark_ashore() -> void:
	var marks: Array = []
	for one: Array in [["battery", Vector2(8200, -1600), 240.0, [Vector2(1500, -2600), Vector2(4300, -4800)]], ["lighthouse", Vector2(7600, -6200), 900.0, [Vector2(1900, -5200), Vector2(2300, -4300)]],
			["signal_station", Vector2(5600, 900), 150.0, [Vector2(1200, -300), Vector2(4500, -3000)]], ["watch_tower", null, 0.0, [Vector2(2500, -6800)]]]:
		var to: Vector2 = one[1] if one[1] != null else Vector2(9000, -9000)
		marks.append({"id": one[0], "kind": one[0], "error_m": one[2], "place": {"x_m": to.x, "y_m": to.y} if one[1] != null else null,
			"lines": one[3].map(func(from: Vector2) -> Dictionary: return {"x_m": from.x, "y_m": from.y, "bearing_deg": rad_to_deg(atan2(to.x - from.x, to.y - from.y))})})
	Net.snapshot.sea.marks = marks
