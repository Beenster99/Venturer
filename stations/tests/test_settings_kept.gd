extends "res://stations/tests/test_stations.gd"
## Settings that change how a key is used: zoom and talk by one press, and the lamp switched by hand.


func _press(action: String) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await tree.process_frame
		await tree.process_frame


func test_one_press_zooms_and_talks() -> String:
	await _open()
	var problems := []
	var was := {}
	for key: String in ["controls/zoom_mode", "controls/talk_mode"]:
		was[key] = Settings.get_value(key)
	Settings._values["controls/zoom_mode"] = "hold"
	await _press("zoom")
	await _wait(0.7)
	if player.camera.fov < 60.0:
		problems.append("a short press keeps the zoom though it is to be held")
	Settings._values["controls/zoom_mode"] = "toggle"
	await _press("zoom")
	await _wait(0.7)
	if player.camera.fov > 40.0:
		problems.append("one press does not zoom: %.0f" % player.camera.fov)
	await _press("zoom")
	await _wait(0.7)
	if player.camera.fov < 60.0:
		problems.append("the next press does not end it")
	await _press("zoom")
	player._go(LocalPlayer.Mode.PANEL)
	await _wait(0.2)
	player._go(LocalPlayer.Mode.WALK)
	await _wait(0.7)
	if player.camera.fov < 60.0:
		problems.append("the zoom outlasts a look at a board")
	# Talking
	var voice: VoiceChat = Net.voice
	voice.set_process(false)
	voice._listening = true
	Settings._values["controls/talk_mode"] = "toggle"
	await _press("push_to_talk")
	if not Net.is_talking():
		problems.append("one press does not open the microphone")
	await _press("push_to_talk")
	if Net.is_talking():
		problems.append("the next press does not close it")
	await _press("push_to_talk")
	Settings._values["controls/talk_mode"] = "hold"
	if Net.is_talking():
		problems.append("it stays open when it is to be held")
	Settings._values["controls/talk_mode"] = "toggle"
	voice._last_state = "elsewhere"
	voice._mind_microphone()
	if voice._latched:
		problems.append("it stays open on leaving the patrol")
	voice._listening = false
	voice.set_process(true)
	# The lamp
	await _press("hand_lamp")
	await _wait(0.1)
	if not player._lamp.on:
		problems.append("the lamp key does not light the lamp")
	await _press("hand_lamp")
	await _wait(0.1)
	if player._lamp.on:
		problems.append("the lamp key does not put it out")
	for key: String in was:
		Settings._values[key] = was[key]
	await _close()
	return "\n     ".join(problems)


func test_every_control() -> String:
	return ""


func test_walking() -> String:
	return ""


func test_periscope() -> String:
	return ""


func test_poses() -> String:
	return ""
