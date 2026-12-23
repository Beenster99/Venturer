extends Node
## Owns the overall flow: BOOT > MENU > LOBBY > LOADING > PATROL > DEBRIEF.
## UI calls the methods here and listens to Events.state_changed.

var state: StringName = &"BOOT"
## Chosen in the lobby by the host: {"scenario": id, "boat": id, "seed": int}
var session: Dictionary = {"scenario": "first_contact", "boat": "t_class", "seed": 0}
var patrol: Node = null  ## The running patrol scene, or null.
var _screen: Node = null
var _overlays: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Events.menu_requested.connect(open_overlay)


func _set_state(next: StringName) -> void:
	var previous := state
	state = next
	Events.state_changed.emit(next, previous)


func go_to_menu() -> void:
	Net.leave()
	Sim.stop()
	_clear()
	_show(Scenes.MAIN_MENU, "Venturer")
	_set_state(&"MENU")


func go_to_lobby() -> void:
	_clear()
	_show(Scenes.LOBBY, "Crew lobby")
	_set_state(&"LOBBY")


## Host only. Net repeats this on every crew member's machine by calling load_patrol().
func start_patrol(options: Dictionary = {}) -> void:
	session.merge(options, true)
	if int(session.seed) == 0:
		session.seed = randi()
	Net.broadcast_start(session)


## Runs on every machine.
func load_patrol(new_session: Dictionary) -> void:
	session = new_session
	_clear()
	_show(Scenes.LOADING, "Loading")
	_set_state(&"LOADING")
	var boat: Dictionary = Data.boats[session.boat]
	var paths: Array[String] = [Scenes.PATROL, boat.interior_scene, Scenes.SEA_WORLD, Scenes.CREW,
		Scenes.STATIONS, Scenes.HUD, Scenes.HANDBOOK, Scenes.HINTS, Scenes.BOAT_SOUND]
	for ship: Dictionary in Data.ships.values():
		paths.append(ship.get("scene", ""))
	paths = paths.filter(func(p: String) -> bool: return ResourceLoader.exists(p))
	for i in paths.size():
		ResourceLoader.load_threaded_request(paths[i], "", true)
		var progress := []
		while ResourceLoader.load_threaded_get_status(paths[i], progress) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			Events.loading_progress.emit((i + float(progress[0])) / paths.size() * 0.9, _label(paths[i]))
			await get_tree().process_frame
		_keep.append(ResourceLoader.load_threaded_get(paths[i]))
	Events.loading_progress.emit(0.92, "Taking stations")
	await get_tree().process_frame
	patrol = (load(Scenes.PATROL) as PackedScene).instantiate()
	patrol.visible = false
	add_child(patrol)
	Events.loading_progress.emit(0.97, "Waiting for crew")
	await Net.everyone_ready()
	Events.loading_progress.emit(1.0, "Ready")
	if Net.is_host():
		Sim.start(session)
	_drop_screen()
	patrol.visible = true
	_set_state(&"PATROL")

var _keep: Array[Resource] = []


func end_patrol() -> void:
	_set_state(&"DEBRIEF")
	Sim.pause(true)
	_drop_patrol()
	_show(Scenes.DEBRIEF, "Patrol report")


## Menus opened over the current screen: &"settings", &"pause", &"handbook".
func open_overlay(menu: StringName) -> void:
	if _overlays.has(menu):
		return
	var path: String = {&"settings": Scenes.SETTINGS, &"pause": Scenes.PAUSE, &"handbook": Scenes.HANDBOOK}.get(menu, "")
	var node := Scenes.instance(path) if path != "" else null
	if node:
		_overlays[menu] = node
		add_child(node)
		node.tree_exited.connect(func() -> void: _overlays.erase(menu))


func overlay_open() -> bool:
	return not _overlays.is_empty()


func quit() -> void:
	Settings.save()
	Net.leave()
	get_tree().quit()


func _label(path: String) -> String:
	if "boats" in path: return "Boarding the submarine"
	if "ships" in path: return "Recognition silhouettes"
	if "world" in path: return "Reading the weather"
	if "audio" in path: return "Listening watch"
	return "Preparing the patrol"


func _show(path: String, fallback_text: String) -> void:
	_drop_screen()
	_screen = Scenes.instance(path)
	if _screen == null:
		var label := Label.new()
		label.text = fallback_text
		_screen = label
	add_child(_screen)


func _drop_screen() -> void:
	if _screen:
		_screen.queue_free()
		_screen = null


func _drop_patrol() -> void:
	if patrol:
		patrol.queue_free()
		patrol = null
	_keep.clear()


func _clear() -> void:
	for node: Node in _overlays.values():
		node.queue_free()
	_drop_screen()
	_drop_patrol()
