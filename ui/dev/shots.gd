extends Node
## Developer tool: opens each screen in turn and saves a picture. Not part of the game.
##   godot --path . --resolution 1920x1080 res://ui/dev/shots.tscn -- out=/tmp/shots only=main,settings

var _out := "/tmp/shots"
var _only: PackedStringArray = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="): _out = arg.substr(4)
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
	if _want("measure"):
		UI.push(GraphicsCheck.new())
		await get_tree().create_timer(25.0).timeout
		await _shot("measure")
		print("measure preset ", Settings.get_value("graphics/preset"), " scale ", Settings.get_value("graphics/render_scale"))
		UI.pop()
	if _want("submarines"):
		UI.push(SubmarinesScreen.new())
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
		UI.push(ReportScreen.new({"result": "victory", "title": "Target sunk and clear away", "reasons": ["The target was sunk.", "We got away."], "achievements": [{"text": "Brought a damaged boat home", "points": 12}], "stats": {"fired": 4, "sunk": ["target"], "detected": 1}, "time_s": 5400}))
		await _shot("report")
	if _want("patrol-hud"):
		await _patrol()
	get_tree().quit()


## Plays the real first patrol quickly to a contact, and pictures the display and the boards over it.
func _patrol() -> void:
	UI._close_all()
	Net.host_game(true)
	Game.start_patrol({"seed": 3})
	while Game.state != &"PATROL":
		await get_tree().process_frame
	if _only.is_empty() or "patrol-hud" in _only: await _shot("patrol-hud")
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
	await _shot("patrol-contact")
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
			if id == "damage":
				_break_things()
				await get_tree().create_timer(0.8).timeout
				(UI.panel as DamagePanel)._choose("engine_room")
			await _shot("patrol-" + id)
			UI.close_panel()
	if _want("patrol-log"):
		UI.hud.contact_log.toggle()
		await _shot("patrol-log")
		UI.hud.contact_log.toggle()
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
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, id], 0.9)
	print("shot ", id)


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
