extends Node
## Owns the overall flow: BOOT > MENU > LOADING > PATROL > MENU.
## UI draws every screen; Net keeps every machine in step; this loads and frees the patrol.

var state: StringName = &"BOOT"
var session: Dictionary = {}
var patrol: Node3D = null
var _keep: Array[Resource] = []
var _fetching := false
var _quitting := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	UI.start_requested.connect(start_patrol)
	UI.leave_requested.connect(go_to_menu)
	Net.patrol_starting.connect(load_patrol)
	Net.state_changed.connect(_on_net_state)


func go_to_menu() -> void:
	var was := state
	_set_state(&"MENU")
	_drop_patrol()
	Net.leave()
	if was == &"LOADING":
		UI.finish_loading()
	elif was == &"PATROL":
		UI.leave_patrol()
	UI.show_main_menu()


## The host ended the patrol or the link is gone for good. Short dropouts are "reconnecting".
func _on_net_state(net_state: String) -> void:
	if net_state == "offline" and state in [&"LOADING", &"PATROL"]:
		go_to_menu()
	elif net_state == "lobby" and state in [&"LOADING", &"PATROL"]:
		_return_to_lobby()


## After a campaign patrol the crew stays together.
func _return_to_lobby() -> void:
	var was := state
	_set_state(&"MENU")
	_drop_patrol()
	if was == &"LOADING":
		UI.finish_loading()
	else:
		UI.leave_patrol()
	if UI.has_method("show_lobby"):
		UI.call("show_lobby")
	else:
		UI.show_main_menu()


## Host only. options: scenario_id, boat_id, seed, difficulty.
func start_patrol(options: Dictionary = {}) -> void:
	var new_session := {"scenario_id": "first_contact", "boat_id": "t_class", "seed": randi() & 0x7fffffff, "difficulty": "normal"}
	new_session.merge(options, true)
	Net.start_patrol(new_session)


func load_patrol(new_session: Dictionary) -> void:
	session = new_session
	_drop_patrol()
	_set_state(&"LOADING")
	UI.begin_loading(session)
	var paths: Array[String] = [Scenes.PATROL, interior_path(), Scenes.SEA_WORLD, Scenes.CREW, Scenes.STATIONS, Scenes.BOAT_SOUND, Scenes.DAMAGE]
	for file in DirAccess.get_files_at("res://assets/ships"):
		file = file.trim_suffix(".remap")
		if file.ends_with(".tscn"):
			paths.append("res://assets/ships/" + file)
	paths = paths.filter(func(p: String) -> bool: return ResourceLoader.exists(p))
	_fetching = true
	for i in paths.size():
		# One thread only: with sub-threads, parts of the interior can wait for each other for ever.
		ResourceLoader.load_threaded_request(paths[i], "", false)
		var progress := []
		while ResourceLoader.load_threaded_get_status(paths[i], progress) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			UI.set_loading((i + float(progress[0])) / paths.size() * 0.9, _label(paths[i]))
			await get_tree().process_frame
		_keep.append(ResourceLoader.load_threaded_get(paths[i]))
		if _quitting:
			break
	_fetching = false
	if state != &"LOADING":
		return
	UI.set_loading(0.93, "Taking stations")
	patrol = (load(Scenes.PATROL) as PackedScene).instantiate()
	add_child(patrol)
	await get_tree().process_frame
	UI.set_loading(0.97, "Waiting for the crew")
	Net.report_loaded()
	await Net.patrol_ready
	if state != &"LOADING":
		return
	UI.set_loading(1.0, "Ready")
	UI.finish_loading()
	UI.enter_patrol()
	_set_state(&"PATROL")


func interior_path() -> String:
	return "res://assets/boats/%s/interior.tscn" % session.boat_id


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _quitting:
			get_tree().quit()  # Asked twice: go at once.
		else:
			quit()


## Frees the patrol and lets the drawing finish with it before the engine shuts down, because
## closing in the middle of a patrol can crash or hang. The saves are made by those who heard the request.
func quit(code: int = 0) -> void:
	_quitting = true
	await get_tree().process_frame
	var was := state
	_set_state(&"MENU")
	while _fetching:
		await get_tree().process_frame
	_drop_patrol()
	if was == &"PATROL":
		UI.leave_patrol()
	Net.leave()
	for i in 10:
		await get_tree().process_frame
	# Now and then the engine crashes on Windows while it takes itself apart, long after everything is saved. So once
	# every node has left the tree, and has saved and stopped its threads, the process ends there.
	if OS.has_feature("windows") and OS.has_feature("template") and code == 0:
		get_tree().root.tree_exited.connect(func() -> void: OS.kill(OS.get_process_id()))
	get_tree().quit(code)


func _set_state(next: StringName) -> void:
	var previous := state
	state = next
	Events.state_changed.emit(next, previous)


func _label(path: String) -> String:
	if "boats" in path: return "Boarding the submarine"
	if "ships" in path: return "Studying the recognition book"
	if "world" in path: return "Reading the weather"
	if "audio" in path: return "Setting the listening watch"
	return "Preparing the patrol"


func _drop_patrol() -> void:
	if patrol:
		patrol.queue_free()
		patrol = null
	_keep.clear()
