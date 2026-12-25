extends CanvasLayer
## Owns every screen, the display during a patrol, the handbook and the hints.
## core/game.gd drives the flow through the first block of functions.

signal start_requested(options: Dictionary)
signal leave_requested
signal panel_closed(id: String)      ## The player put a board or the chart away.

const HARBOUR := "res://world/harbour.tscn"
const PICTURE_SHADER := preload("res://ui/shaders/picture.gdshader")
const VISION_SHADER := preload("res://ui/shaders/colour_vision.gdshader")

var stack: Array[Screen] = []
var hud: Hud
var handbook: Handbook
var in_patrol := false
var voyage: SeaRoad             ## How the boat came to the patrol area she is in. Null on the training trip
var station_view := ""             ## "periscope", "outside" or nothing, as the player's code last said
var tuner: GraphicsTuner
var _patrol_began := 0
var crew: CrewLink
var last_session: LastSession     ## Knows when the game did not close properly
var keeper: PatrolKeeper           ## Saves the patrol
var campaign: CampaignKeeper
var panel: BoardPanel
var _map_open := false            ## The chart was opened in the hand, not at the table

var _root := Control.new()        ## Screens
var _panel_root := Control.new()  ## Chart and boards, under the patrol display
var _hud_root := Control.new()    ## Patrol display, under the screens
var _over_root := Control.new()   ## Handbook, dialogs and notices, above the screens
var _backdrop: Node
var _loading: LoadingScreen
var _picture: ColorRect
var _vision: ColorRect
var _fps: Label
var _quiet := false
var _load_told_at := -1000
var _mouse_before := Input.MOUSE_MODE_VISIBLE
var _sound_node: Node


func _init() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_add_picture_layers()
	crew = CrewLink.new()
	add_child(crew)
	keeper = PatrolKeeper.new()
	add_child(keeper)
	campaign = CampaignKeeper.new()
	add_child(campaign)
	for part: Control in [_panel_root, _hud_root, _root, _over_root]:
		Kit.full_rect(part)
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(part)
	_fps = Kit.label("", "Small")
	_fps.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_fps.offset_left = -150
	_fps.offset_top = 8
	_fps.add_theme_color_override("font_outline_color", VTheme.colour("night"))
	_fps.add_theme_constant_override("outline_size", 8)
	_over_root.add_child(_fps)
	_apply_theme()
	hud = Hud.new()
	_hud_root.add_child(hud)
	hud.hide()
	handbook = Handbook.new()
	handbook.hide()
	_over_root.add_child(handbook)
	Settings.changed.connect(_on_setting)
	Events.handbook_requested.connect(open_handbook)
	crew.connection_changed.connect(_on_connection)
	crew.join_requested.connect(func(id: int, player_name: String) -> void: add_over(JoinCard.new(id, player_name)))
	crew.join_failed.connect(func(reason: String) -> void:
		if not top() is JoinScreen: notice(reason, "caution"))
	crew.join_request_ended.connect(_on_join_request_ended)
	crew.page_shared.connect(_on_page_shared)
	tuner = GraphicsTuner.new()
	add_child(tuner)
	last_session = LastSession.new()
	add_child(last_session)
	_on_setting("graphics/brightness", null)
	_on_setting("accessibility/colour_mode", null)


# --- Called by core/game.gd ---------------------------------------------------------------------

func show_main_menu() -> void:
	in_patrol = false
	hud.leave()
	_close_all()
	_loading = null
	_show_backdrop()
	push(MainMenu.new())
	campaign.let_go()


## After a campaign patrol the crew comes back to port together.
func show_lobby() -> void:
	in_patrol = false
	hud.leave()
	_close_all()
	_loading = null
	_show_backdrop()
	push(MainMenu.new())
	push(LobbyScreen.new())
	if campaign.debrief_waiting and not campaign.debrief().is_empty():
		push(DebriefScreen.new(campaign.debrief()))
	campaign.debrief_waiting = false


func begin_loading(info: Dictionary) -> void:
	_close_all()
	_loading = LoadingScreen.new()
	_loading.info = info
	push(_loading)
	_hide_backdrop()


func set_loading(ratio: float, label: String) -> void:
	if _loading:
		_loading.set_progress(ratio, label)
	# Loading calls this every frame. The host ignores a machine that sends too much, and would then miss its "ready".
	var now := Time.get_ticks_msec()
	if now - _load_told_at >= 250:
		_load_told_at = now
		crew.set_load_progress(ratio, label)


func finish_loading() -> void:
	if _loading:
		_loading.finish()


func enter_patrol() -> void:
	in_patrol = true
	station_view = ""
	_patrol_began = Time.get_ticks_msec()
	_close_all()
	_loading = null
	keeper.patrol_begun()
	hud.enter()
	_set_mouse_for_play()
	var clock: Dictionary = Net.snapshot.get("clock", {})
	if crew.options().get("resume_title", "") != "":
		ContactLog.entries = crew.options().get("resume_log", []).duplicate(true)
		PatrolTrack.from_save(crew.options().get("resume_track", {}))
	if clock.get("time_s", 0.0) > Recap.LEAST_AT_SEA_S and hud.training == null:
		toggle_map("recap")
	# Only for those who sail with her: not on carrying on a saved patrol, nor on joining one already at sea
	var area := Library.data("scenarios", Game.session.get("scenario_id", ""))
	voyage = null if area.get("training", false) else SeaRoad.of_patrol(Game.session.get("scenario_id", ""))
	if voyage and crew.options().get("resume_title", "") == "" and Net.snapshot.get("clock", {}).get("time_s", 0.0) < 5.0:
		show_voyage(voyage)


## The days at sea that the game passes over: the passage on the chart, with the harbour before or after it if that is filmed.
## Finishes when the last is over or skipped. If the boat needs her crew, what was still to come is left out.
func show_voyage(road: SeaRoad) -> void:
	if road == null or not FilmScreen.wanted():
		return
	# Whoever is still watching the last one sees no more of it. A film taken away never says that it is over
	while top() is FilmScreen:
		stack.pop_back().queue_free()
	var films: Array[Callable] = [func() -> FilmScreen: return PassageScreen.new(road)]
	if road.kind == "out" and PortScreen.has_film(road.from.name):
		films.push_front(func() -> FilmScreen: return PortScreen.new(road.from.name, false, road.leaves))
	if road.kind == "home" and PortScreen.has_film(road.to.name):
		films.push_back(func() -> FilmScreen: return PortScreen.new(road.to.name, true, road.arrives()))
	for make in films:
		var film: FilmScreen = make.call()
		film.last = make == films.back() and road.kind == "out"
		push(film)
		await film.over
		if film.called_away:
			return


func leave_patrol() -> void:
	keeper.patrol_left()
	in_patrol = false
	close_panel()
	hud.leave()
	handbook.close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Players stand still and controls ignore them while this is true.
func is_blocking() -> bool:
	return is_covered() or _map_open


## A menu, a question or the handbook lies over the patrol. A chart in the hand does not: the clock and the crew's words stay.
func is_covered() -> bool:
	return not stack.is_empty() or handbook.visible or has_dialog()


# --- Screens ------------------------------------------------------------------------------------

func push(screen: Screen) -> void:
	if not stack.is_empty():
		stack.back().hide()
	stack.append(screen)
	_root.add_child(screen)
	screen.open()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func back() -> void:
	if stack.is_empty() or stack.back().on_back():
		return
	sound("back")
	pop()


func pop() -> void:
	if stack.is_empty() or (stack.size() == 1 and not in_patrol):
		return
	stack.pop_back().queue_free()
	if stack.is_empty():
		_set_mouse_for_play()
	else:
		stack.back().open()


func top() -> Screen:
	return null if stack.is_empty() else stack.back()


func _close_all() -> void:
	for screen in stack:
		screen.queue_free()
	stack.clear()
	for dialog in get_tree().get_nodes_in_group("ui_dialogs"):
		dialog.queue_free()


func _set_mouse_for_play() -> void:
	if is_playing():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## For things that sit above every screen, such as notices.
func add_over(part: Control) -> void:
	_over_root.add_child(part)


## The boat is in front of the player, with no menu, board or handbook over it.
func is_playing() -> bool:
	return in_patrol and stack.is_empty() and panel == null and not handbook.visible and not has_dialog()


func patrol_seconds() -> float:
	return (Time.get_ticks_msec() - _patrol_began) / 1000.0


func has_dialog() -> bool:
	for dialog in get_tree().get_nodes_in_group("ui_dialogs"):
		if not dialog.is_queued_for_deletion():
			return true
	return false


## Ask before something that cannot be undone. The answers are what will happen, not yes and no.
func confirm(title: String, body: String, yes: String, no: String, on_yes: Callable) -> void:
	var dialog := ConfirmDialog.new()
	dialog.setup(title, body, yes, no, on_yes)
	_over_root.add_child(dialog)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialog.tree_exited.connect(func() -> void:
		if not is_inside_tree(): return
		if not stack.is_empty():
			stack.back().focus_first()
		_set_mouse_for_play.call_deferred())


func open_handbook(page_id := "") -> void:
	if _loading:
		return
	handbook.open(page_id if page_id != "" else hud.context_page())
	_root.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func handbook_closed() -> void:
	_root.show()
	if not stack.is_empty():
		stack.back().focus_first()
	_set_mouse_for_play()


func notice(text: String, kind := "info") -> void:
	hud.notices.add(text, kind)


# --- Used by stations and players ---------------------------------------------------------------

## Name the control under the crosshair. info: {name, verb, action, detail}
func show_control_label(info: Dictionary) -> void:
	# The player's code knows how the control stands. The guide adds what it is for and its handbook page.
	hud.control_label.show_info(ControlGuide.label(info))


func clear_control_label() -> void:
	hud.control_label.clear()


## Lean over the chart ("chart"), the damage board ("damage") or the torpedo board ("torpedo").
func open_panel(id: String, page := "route") -> void:
	close_panel()
	match id:
		"chart": panel = ChartPanel.new(page)
		"damage": panel = DamagePanel.new()
		"torpedo", "tubes": panel = TorpedoPanel.new()
		_: return
	_panel_root.add_child(panel)
	hud.show_labels()
	hud.keys.hide()
	var ways := FooterHints.new()
	ways.entries = [["station_exit", "Step back"], ["contact_log", "Put the chart away" if id == "chart" else "Situation and chart"], ["handbook", "Handbook"]]
	panel.add_child(ways)
	Kit.appear(panel, 0.15)
	sound("page")
	clear_control_label()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## The shared chart and the contact log, from anywhere in the boat. The player stands still meanwhile.
func toggle_map(page := "situation") -> void:
	if panel is ChartPanel:
		close_panel()
		return
	open_panel("chart", page)
	_map_open = true
	HintPrompt.learned("log")


## A board reached from the chart in the hand. The player still stands where they were.
func open_from_map(id: String) -> void:
	open_panel(id)
	_map_open = true


func is_panel_open() -> bool:
	return panel != null


func close_panel() -> void:
	if panel == null:
		return
	var id := panel.id
	panel.queue_free()
	panel = null
	_map_open = false
	hud.show_labels()
	hud.keys.show_for(hud.view)
	sound("back")
	panel_closed.emit(id)
	_set_mouse_for_play()


## A full-screen view has started ("periscope", "outside") or ended (""). The display steps aside.
func set_station_view(kind: String, _info := {}) -> void:
	station_view = kind
	hud.set_view(kind)


# --- Input --------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if has_dialog():
		return
	if handbook.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("handbook"):
			handbook.back_or_close()
			get_viewport().set_input_as_handled()
		return
	if not stack.is_empty():
		if event.is_action_pressed("ui_cancel") or (in_patrol and event.is_action_pressed("menu")):
			back()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("handbook"):
			open_handbook()
			get_viewport().set_input_as_handled()
		return
	if not in_patrol:
		return
	if panel and (event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("station_exit")):
		close_panel()
	elif event.is_action_pressed("menu"):
		push(PauseMenu.new())
	elif event.is_action_pressed("handbook"):
		open_handbook()
	elif event.is_action_pressed("crew_list") and not (panel and event is InputEventJoypadButton):   # There the D-pad moves between buttons
		push(PauseMenu.new("crew"))
	else:
		return
	get_viewport().set_input_as_handled()


# --- Sound --------------------------------------------------------------------------------------

## Short interface sounds: "hover", "click", "back", "page", "tick", "hint", "warning", "stamp".
## Buttons make their own.
func sound(id: String) -> void:
	if _quiet:
		return
	if _sound_node == null:
		_sound_node = get_node_or_null("/root/Audio")
	if _sound_node and _sound_node.has_method("ui"):
		_sound_node.ui({"tick": "click", "stamp": "confirm"}.get(id, id))


## Move the focus without the hover sound.
func quiet_focus(target: Control) -> void:
	_quiet = true
	target.grab_focus()
	_quiet = false


# --- Look ---------------------------------------------------------------------------------------

func _apply_theme() -> void:
	var theme := VTheme.build()
	for part: Control in [_root, _hud_root, _over_root, _panel_root]:
		part.theme = theme


func _on_setting(key: String, _value: Variant) -> void:
	match key:
		"accessibility/text_size", "accessibility/plain_text", "accessibility/high_contrast", "accessibility/colour_mode", "accessibility/colour_strength":
			if key != "accessibility/colour_strength" and _value != null:
				_restyle.call_deferred()
			var mode: String = Settings.get_value("accessibility/colour_mode")
			var strength: float = Settings.get_value("accessibility/colour_strength")
			_vision.visible = mode != "off" and strength > 0.0
			(_vision.material as ShaderMaterial).set_shader_parameter("mode", ["off", "protan", "deutan", "tritan"].find(mode))
			(_vision.material as ShaderMaterial).set_shader_parameter("strength", strength)
		"graphics/brightness", "graphics/contrast":
			var brightness: float = Settings.get_value("graphics/brightness")
			var contrast: float = Settings.get_value("graphics/contrast")
			_picture.visible = not (is_equal_approx(brightness, 1.0) and is_equal_approx(contrast, 1.0))
			(_picture.material as ShaderMaterial).set_shader_parameter("brightness", brightness)
			(_picture.material as ShaderMaterial).set_shader_parameter("contrast", contrast)


func _restyle() -> void:
	_apply_theme()
	for screen in stack:
		screen.rebuild()
	hud.rebuild()
	handbook.rebuild()
	if panel:
		var in_hand := _map_open
		open_panel(panel.id)
		_map_open = in_hand
	if not stack.is_empty():
		stack.back().focus_first()


func _add_picture_layers() -> void:
	var under := CanvasLayer.new()
	under.layer = 5
	_picture = ColorRect.new()
	var picture := ShaderMaterial.new()
	picture.shader = PICTURE_SHADER
	_picture.material = picture
	under.add_child(_picture)
	add_child(under)
	var above := CanvasLayer.new()
	above.layer = 120
	_vision = ColorRect.new()
	var vision := ShaderMaterial.new()
	vision.shader = VISION_SHADER
	_vision.material = vision
	above.add_child(_vision)
	add_child(above)
	for rect: ColorRect in [_picture, _vision]:
		Kit.full_rect(rect)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.hide()


func _show_backdrop() -> void:
	if _backdrop:
		return
	if ResourceLoader.exists(HARBOUR):
		_backdrop = (load(HARBOUR) as PackedScene).instantiate()
		get_tree().root.add_child.call_deferred(_backdrop)
	else:
		_backdrop = NightHarbour.new()
		add_child(_backdrop)
		move_child(_backdrop, 0)


func _hide_backdrop() -> void:
	if _backdrop:
		_backdrop.queue_free()
		_backdrop = null


func _process(_delta: float) -> void:
	_fps.visible = Settings.get_value("graphics/show_fps")
	if _fps.visible:
		_fps.text = "%d fps" % Engine.get_frames_per_second()


# --- Crew ---------------------------------------------------------------------------------------

func _on_connection(state: String) -> void:
	var overlay := _over_root.get_node_or_null("Reconnecting")
	if state == "reconnecting" and overlay == null:
		overlay = ReconnectOverlay.new()
		overlay.name = "Reconnecting"
		_over_root.add_child(overlay)
	elif state != "reconnecting" and overlay:
		overlay.queue_free()
		_set_mouse_for_play.call_deferred()


func _on_join_request_ended(id: int) -> void:
	for card: JoinCard in get_tree().get_nodes_in_group("join_cards"):
		if card.id == id:
			card.close()


func _on_page_shared(from_name: String, page_id: String) -> void:
	hud.notices.add_page(from_name, page_id)
