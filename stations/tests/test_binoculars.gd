extends "res://stations/tests/test_whole_boat.gd"
## The pair every player carries: one key brings it up and puts it down, whatever he was about to do.


func _press(key: StringName) -> void:
	var press := InputEventAction.new()
	press.action = key
	press.pressed = true
	player._unhandled_input(press)


func test_one_key_up_and_down() -> String:
	if not InputMap.has_action(LocalPlayer.BINOCULARS_KEY):
		InputMap.add_action(LocalPlayer.BINOCULARS_KEY)      # the menus give it its key
	await _open()
	var problems := []
	var mode := LocalPlayer.Mode
	var look: Binoculars = player.binoculars
	_press(&"binoculars")
	await _wait(0.8)
	if player.mode != mode.BINOCULARS or look.up < 1.0 or not look.visible or player.camera.fov > 10.0:
		problems.append("up: mode %d, %.2f, %.1f degrees" % [player.mode, look.up, player.camera.fov])
	if not Net._world.sensors.watchers.is_empty():
		problems.append("he searches the sea from inside the boat")
	var here := player.global_position
	Input.action_press("move_forward")
	await _wait(1.0)
	Input.action_release("move_forward")
	if player.mode != mode.BINOCULARS or here.distance_to(player.global_position) > 0.9:
		problems.append("walking with them up: mode %d, went %.2f m" % [player.mode, here.distance_to(player.global_position)])
	_press(&"binoculars")
	await _wait(0.8)
	if player.mode != mode.WALK or look.visible or player.camera.fov < 60.0:
		problems.append("down: mode %d, %.2f, %.1f degrees" % [player.mode, look.up, player.camera.fov])
	for key: StringName in [&"station_exit", &"interact"]:
		_press(&"binoculars")
		_press(key)
		if player.mode != mode.WALK:
			problems.append("%s does not lower them" % key)
	# Not with his hands full.
	player.held = stations.controls.helm_wheel
	player._go(mode.HOLD)
	_press(&"binoculars")
	if player.mode != mode.HOLD:
		problems.append("he let go of the wheel for them")
	player._release()
	player._climbing = true
	_press(&"binoculars")
	if player.mode != mode.WALK:
		problems.append("he raised them on the ladder")
	player._climbing = false
	for id: String in stations.controls:
		if id.begins_with("lookout_"):
			problems.append("%s still stands on the bridge" % id)
	await _close()
	return "; ".join(problems)


## A level look stays level, and on its bearing, whichever way the deck leans.
func test_steady_on_a_rolling_deck() -> String:
	await _open()
	var deck := Node3D.new()
	player.get_parent().add_child(deck)
	var problems := []
	for lean: Vector3 in [Vector3(0.05, 1.0, 0.15), Vector3(-0.08, -2.5, -0.12)]:
		deck.global_basis = Basis.from_euler(lean)
		var seen := deck.global_basis * player._against_the_roll(deck) * Basis(Vector3.UP, 0.7) * Vector3.FORWARD
		var off := rad_to_deg(seen.angle_to(Basis(Vector3.UP, lean.y + 0.7) * Vector3.FORWARD))
		if off > 0.1:
			problems.append("leaning %s the view is %.1f degrees off" % [lean, off])
	deck.queue_free()
	await _close()
	return "; ".join(problems)


## Friends see the pair at his eyes, and gone again when he lowers it.
func test_friends_see_them() -> String:
	await _open()
	var figure := CrewFigure.new()
	player.get_parent().add_child(figure)
	figure.become_player("Bob", 7, "seaman")
	var problems := []
	for step: Array in [[LocalPlayer.Mode.BINOCULARS, true], [LocalPlayer.Mode.WALK, false]]:
		for i in 12:
			figure.follow(CrewPose.unpack(CrewPose.pack(Vector3(0.3, 0.02, 2.0), 0.6, 0.2, false, step[0], -1)), Vector3.INF)
			await _wait(0.07)
		var pair := figure._pair
		if pair == null or pair.visible != step[1]:
			problems.append("mode %d: the pair is %s" % [step[0], "missing" if pair == null else str(pair.visible)])
		elif step[1] and (pair.global_position.distance_to(figure.body.eyes()) > 0.07 or figure.body.palm(1).distance_to(pair.global_position) > 0.22):
			problems.append("the pair is %.2f m from his eyes and %.2f m from his hand" % [pair.global_position.distance_to(figure.body.eyes()), figure.body.palm(1).distance_to(pair.global_position)])
	figure.queue_free()
	await _close()
	return "; ".join(problems)


func test_walking() -> String: return ""
func test_doors() -> String: return ""
func test_periscope() -> String: return ""
func test_turn_goes_on() -> String: return ""
func test_sailors_make_way() -> String: return ""
func test_every_control() -> String: return ""
func test_poses() -> String: return ""
func test_looking_at_a_control_picks_it() -> String: return ""
func test_what_is_seen_at_the_helm_answers() -> String: return ""
