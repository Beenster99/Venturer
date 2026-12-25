extends "res://player/rehearsal.gd"
## Two friends at the deck gun, by their real controls. job "gun" takes it, aims off the bow and fires three rounds; job "gun_load"
## passes the shells and looks whether the friend is seen at the gun.

const TRAIN := 60.0


func play() -> String:
	_player = get_tree().get_first_node_in_group("local_player")
	_stations = _player.stations
	Net.command_refused.connect(_on_refused)
	if job == "gun":
		Net.send_command("surface")
	for i in 400:
		if Net.snapshot.boat.surfaced and Net.snapshot.boat.depth_m < 4.6:
			break
		await _wait(0.5)
	if not Net.snapshot.boat.surfaced:
		return "she did not surface"
	_player.place(Transform3D(Basis.IDENTITY, Vector3(0.45 if job == "gun" else -0.45, _stations.bridge_deck + 0.05, -1.6)))
	await _wait(1.0)
	for i in 40:
		var at: Vector3 = _stations.controls.deck_gun.part.global_position - _player.camera.global_position
		_player.yaw = atan2(-at.x, -at.z)
		_player.pitch = atan2(at.y, Vector2(at.x, at.z).length())
		await _wait(0.25)
		if _player.focused != null and _player.focused.id == ("deck_gun" if job == "gun" else "deck_gun_load"):
			break
	if _player.focused == null or not _player.focused.id.begins_with("deck_gun"):
		return "looking at the gun offers %s" % (_player.focused.id if _player.focused != null else "nothing")
	if job == "gun":
		return await _fire_three()
	return await _pass_shells()


func _fire_three() -> String:
	_player._use()
	await _wait(1.0)
	if _player.mode != LocalPlayer.Mode.GUN:
		return "he could not take it: %s" % [_trouble]
	for i in 200:
		_player._steer(Vector2(clampf(TRAIN - _player.gunner._train_to, -4.0, 4.0) * 20.0, 0.0), 1.0)
		await _wait(0.05)
	var gone: int = Gunner.state("deck").rounds
	for shot in 3:
		for i in 240:
			if Gunner.state("deck").loaded:
				break
			await _wait(0.25)
		_player._use()
		_player._unuse()
		await _wait(1.0)
	await _wait(2.0)
	gone -= Gunner.state("deck").rounds
	_player.leave_station()
	_say("fired %d" % gone)
	return "" if gone == 3 and _trouble.is_empty() else "fired %d rounds, not 3: %s" % [gone, _trouble]


func _pass_shells() -> String:
	_player._use()
	if _player.mode != LocalPlayer.Mode.HOLD:
		return "he cannot help at the gun"
	var seen := false
	for i in 200:
		await _wait(0.25)
		var mount := GunMount.of(_stations.bridge.people(), "deck")
		for friend: CrewFigure in _player.get_parent()._friends.values():
			seen = seen or friend.get_parent() == _stations.bridge.people() and friend.position.distance_to(mount.gunner(_stations.bridge.people())) < 0.3 \
				and absf(mount.train - TRAIN) < 3.0
		if Gunner.holder("deck") == 0 and i > 20:
			break
		if _player.mode != LocalPlayer.Mode.HOLD and _player.focused != null and _player.focused.id == "deck_gun_load":
			_player._unuse()      # a shell is home: a new press for the next one
			_player._use()
	_player._unuse()
	return "" if seen else "his friend was never seen at the trained gun"
