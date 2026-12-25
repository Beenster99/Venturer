class_name Hud
extends Control
## What sits over the boat during a patrol. Deliberately sparse: the instruments are in the room.

var notices := Notices.new()
var control_label: ControlLabel
var time_strip: TimeStrip
var warnings: Warnings
var prompt: HintPrompt
var contact_log: ContactLog
var subtitles: Subtitles
var cues: SoundCues
var names: StationNames
var keys: ViewKeys
var talking: MicChip
var training: TrainingCard      ## Only on the training trip
var station: StringName = &""   ## The place whose controls the player last looked at, such as "periscope" or "chart"
var view := ""
var _active := false
var _looked_at := 0


func _init() -> void:
	Kit.full_rect(self)
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	# Notices also appear over the menus, so they live above the screens and not inside this.
	UI.add_over.call_deferred(notices)
	_make()
	Net.snapshot_changed.connect(_on_snapshot)
	Net.sim_event.connect(_on_event)
	if Net.has_signal("command_result"):
		Net.connect("command_result", func(order: String, ok: bool, reason: String) -> void:
			if not ok: _refused(reason)
			elif _active: prompt.learn_from({"type": "order_ack", "command": order}))
	elif Net.has_signal("command_refused"):
		Net.connect("command_refused", func(_n: String, reason: String) -> void: _refused(reason))
	Events.control_focused.connect(_on_control_focused)


func _make() -> void:
	time_strip = TimeStrip.new()
	warnings = Warnings.new()
	prompt = HintPrompt.new()
	contact_log = ContactLog.new()
	subtitles = Subtitles.new()
	cues = SoundCues.new()
	control_label = ControlLabel.new()
	names = StationNames.new()
	keys = ViewKeys.new()
	talking = MicChip.new()
	training = TrainingCard.new() if Library.data("scenarios", Game.session.get("scenario_id", "")).get("training", false) else null
	if training:
		add_child(training)
	for part: Control in [names, keys, cues, control_label, prompt, subtitles, warnings, time_strip, contact_log, talking]:
		add_child(part)
	subtitles.clear_of = [contact_log.chip(), talking]
	prompt.words = subtitles


func rebuild() -> void:
	Kit.clear(self)
	_make()
	set_view(view)
	if _active:
		_on_snapshot()


func enter() -> void:
	ContactLog.start()
	PatrolTrack.start()
	HydrophoneLog.start()
	TrainingCard.start()
	station = &""
	_active = true
	rebuild()
	Kit.appear(self, 0.8)


func leave() -> void:
	_active = false
	station = &""
	view = ""
	hide()


func _on_snapshot() -> void:
	if not _active or Net.snapshot.is_empty():
		return
	time_strip.update(Net.snapshot)
	warnings.update(Net.snapshot)
	if training:
		training.update(Net.snapshot, station, view)
	else:
		prompt.update(Net.snapshot, &"eyepiece" if view == "periscope" else (&"open_bridge" if station == &"" and view == "" and _on_the_bridge() else station), view)
	contact_log.update(Net.snapshot)
	PatrolTrack.follow(Net.snapshot)
	HydrophoneLog.follow(Net.snapshot)
	if UI.panel:
		UI.panel.update(Net.snapshot)


func _on_event(event: Dictionary) -> void:
	if not _active:
		return
	subtitles.add_event(event)
	contact_log.add_event(event)
	PatrolTrack.add_event(event)
	cues.add_event(event)
	prompt.learn_from(event)
	if UI.top() is FilmScreen:
		(UI.top() as FilmScreen).alarm(event)
	if event.type == "ended":
		UI.keeper.patrol_over()
		if event.get("outcome", {}).get("result", "") != "lost":
			subtitles.say("Helm", "Course set for home.")
		await get_tree().create_timer(4.0).timeout
		var outcome: Dictionary = event.get("outcome", {})
		if _active and FilmScreen.wanted() and outcome.get("result", "") != "lost":
			# Only one sea can be drawn at a time
			var stations := get_tree().get_first_node_in_group("stations")
			if stations:
				stations.periscope.close()
				stations.outside.close()
			if UI.voyage:
				var road := UI.voyage.back(Net.snapshot.get("clock", {}).get("time_s", 0.0))
				road.sank = outcome.get("result", "") == "victory" and not outcome.get("stats", {}).get("sunk", []).is_empty()
				await UI.show_voyage(road)
		if _active and not UI.top() is ReportScreen:
			UI.push(ReportScreen.new(outcome))


func _refused(reason: String) -> void:
	if reason != "":
		notices.add(reason, "caution")


func _on_control_focused(control_id: String, title: String) -> void:
	if control_id == "":
		control_label.clear()
	else:
		control_label.show_info(ControlGuide.info(control_id, title))
		_look_at_place(ControlGuide.place_of(control_id))


## Looking away for a moment keeps the place. Looking at nothing for a while means the player has moved on.
func _look_at_place(place: String) -> void:
	if place != "":
		station = StringName(place)
		_looked_at = Time.get_ticks_msec()


func _process(delta: float) -> void:
	# The boat stays in view behind the in-game menu, but the display would only compete with it.
	if _active and view == "" and UI.panel == null and control_label.page() == "" and Time.get_ticks_msec() - _looked_at > 9000:
		station = &""
	if _active:
		modulate.a = move_toward(modulate.a, 0.0 if UI.is_covered() else 1.0, delta * 5.0)


## In a full-screen view only words and warnings stay. The clock returns when it matters.
func set_view(kind: String) -> void:
	view = kind
	show_labels()
	keys.show_for(kind)
	if kind == "periscope":
		HintPrompt.learned("eyepiece")
		Settings.set_profile("hints", "search", HintPrompt.times_done("search") + 1)
	if kind == "binoculars":
		HintPrompt.learned("binoculars")
	subtitles.over_bearing = kind == "binoculars"
	prompt.beside = kind in ["periscope", "gun_deck", "gun_light"]
	subtitles.to_the_side = kind in ["gun_deck", "gun_light"]     # The sight tells its range and the last fall of shot in the middle
	prompt.above = 210.0 if kind == "" else (300.0 if kind == "periscope" else 260.0)


## Whether the player stands in the open air, above the upper hatch.
func _on_the_bridge() -> bool:
	var player := get_tree().get_first_node_in_group("local_player") as Node3D
	var stations := get_tree().get_first_node_in_group("stations")
	return player != null and stations != null and "upper_hatch" in stations and player.global_position.y > float(stations.get("upper_hatch")) - 0.4


## Through a sight the bearing still stands beside the aiming point, but not the names of the stations. The binoculars show their own.
func show_labels() -> void:
	control_label.visible = view in ["", "sight"] and UI.panel == null
	names.visible = view == "" and UI.panel == null
	warnings.visible = not UI.panel is ChartPanel     # Its first page tells all of them, and its tabs lie under them


## The handbook page that fits what is happening now.
func context_page() -> String:
	if not _active:
		return "contents"
	if UI.panel:
		return UI.panel.help_page()
	if control_label.page() != "":
		return control_label.page()
	if warnings.top_page() != "":
		return warnings.top_page()
	if station != &"":
		return ControlGuide.station_page(station)
	if not Net.snapshot.get("contacts", []).is_empty():
		return "judging"
	return "contents"


## Before the focus sees it, because Tab would also move the focus.
func _input(event: InputEvent) -> void:
	if _active and UI.in_patrol and not UI.is_covered() and not event.is_echo() and event.is_action_pressed("contact_log"):
		UI.toggle_map()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not _active or UI.is_covered() or event.is_echo():
		return
	if event.is_action_pressed("time_faster"):
		time_strip.ask(1)
	elif event.is_action_pressed("station_names"):
		names.ask()
	elif event.is_action_pressed("time_slower"):
		time_strip.ask(-1)
	elif event.is_action_pressed("accept") and time_strip.has_request():
		time_strip.agree()
	elif event.is_action_pressed("accept") and notices.offered_page != "":
		UI.open_handbook(notices.offered_page)
		notices.offered_page = ""
	else:
		return
	get_viewport().set_input_as_handled()
