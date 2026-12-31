extends "res://net/tests/mender.gd"
## A pretend player who keeps at one job through the real controls until the patrol ends, whatever happens to the line or the host:
## "quiet_tube" checks one torpedo after another, "quiet_listen" keeps the phones on and turns the hydrophone from ship to ship,
## "quiet_load" loads whatever tube is empty, one step after another, "quiet_gun" holds the deck gun. What stands in his way is said, and he tries again.

const GIVE_UP := 40

var _told := ""


func play() -> String:
	_player = get_tree().get_first_node_in_group("local_player")
	if _player == null:
		return "there is no player in the boat"
	_stations = _player.stations
	Net.command_refused.connect(_on_refused)
	Net.notice.connect(func(text: String) -> void: _say("he reads: " + text))
	while Net.snapshot.is_empty():
		await get_tree().process_frame
	await _wait(1.0)
	await _learn_the_boat()
	var stumbles := 0
	while is_instance_valid(_player) and _player.is_inside_tree():
		if Net.get_state() != "in_patrol":
			await _wait(0.5)
			continue
		_failed = ""
		match job:
			"quiet_tube":
				await _check_one()
			"quiet_load":
				await _load_one()
			"quiet_listen":
				await _listen()
			"quiet_gun":
				await _hold_the_gun()
			"quiet_dive":
				return await _dive_by_the_dial()
		if _failed != "":
			_say("stumbled: " + _failed)
			stumbles += 1
			if stumbles > GIVE_UP:
				return _failed
		await _wait(0.5)
	return ""


## A friend turns the depth dial down from the surface, a notch at a time, and touches nothing else.
func _dive_by_the_dial() -> String:
	if not Net.snapshot.boat.surfaced:
		return "she was not on the surface to begin with"
	if not await _set_to("depth_order", 30.0):
		return _failed
	var until := _now() + 600.0
	while _now() < until and Net.snapshot.boat.depth_m < 28.0:
		await _wait(0.5)
	return "" if Net.snapshot.boat.depth_m >= 28.0 else "she hangs at %.1f m" % Net.snapshot.boat.depth_m


## Every room, and the doors between them.
func _learn_the_boat() -> void:
	for control: BoatControl in _stations.controls.values():
		if control.id.begins_with("door_") and control.part.global_position.y < 2.0:
			_doorways.append([control.part.global_position.z, control])
	var plan: DeckPlan = _player.get_parent().get_node("WatchBill").plan
	while not plan.ready:
		await _wait(0.5)
	for cell: Vector2i in plan.cells:
		_cells[cell] = true


func _once(text: String) -> void:
	if text != _told:
		_told = text
		_say(text)


func _check_one() -> void:
	var at := {}
	for t: Dictionary in Net.snapshot.get("weapons", {}).get("tubes", []):
		if t.kind == "internal" and (t.state == "service" or t.state == "loaded" and not t.checked and at.is_empty()):
			at = t
			if t.state == "service":
				break
	if at.is_empty():
		_once("no torpedo left to check")
		await _wait(5.0)
		return
	var door := "tube_door_%d" % at.id
	if not await _open_the_way(_stations.controls[door].part.global_position.z) or not await _go_to(door):
		return
	_once("begins on No. %d, %s %.2f" % [at.id, at.state, at.progress])
	# A held key goes on to the end of a step. Each step is begun with a press of its own.
	for step in 12:
		_key("interact", 1.0)
		for i in 40:
			await _wait(0.25)
			if Net.snapshot.is_empty() or _player.mode != LocalPlayer.Mode.HOLD:
				break
		_key("interact", 0.0)
		await _wait(0.4)
		if Net.snapshot.is_empty() or Net.get_state() != "in_patrol":      # the patrol is over
			break
		var now := ControlTable.tube(Net.snapshot, at.id)
		if now.get("checked", false) and now.state == "loaded":
			break
		if _player.focused == null or _player.focused.id != door:
			_once("lost sight of No. %d at %.2f, looking at %s" % [at.id, now.progress, _player.focused.id if _player.focused != null else "nothing"])
			break
	if Net.snapshot.is_empty():
		return
	var after := ControlTable.tube(Net.snapshot, at.id)
	_once("lets go of No. %d: %s %.2f, checked %s, in state %s" % [at.id, after.get("state"), after.get("progress", 0.0), after.get("checked"), Net.get_state()])


## One step at whichever place it is done, or a wait while the water runs out or a friend is at it.
func _load_one() -> void:
	for id: String in _stations.controls:
		var entry: Dictionary = _stations.controls[id].entry
		var job := HandWork.now(entry, Net.snapshot) if entry.has("load") else {}
		if job.get("order", [""])[0] != "tube_work":
			continue
		if not await _open_the_way(_stations.controls[id].part.global_position.z) or not await _go_to(id):
			return
		_once("%s at %s" % [job.verb, id])
		_key("interact", 1.0)
		for i in 40:
			await _wait(0.25)
			if Net.snapshot.is_empty() or _player.mode != LocalPlayer.Mode.HOLD:
				break
		_key("interact", 0.0)
		return


func _listen() -> void:
	if not _player._slate.on:
		if not await _open_the_way(_stations.controls.hydrophone_train.part.global_position.z) or not await _press("hydrophone_train"):
			return
		_once("phones on: %s" % _player._slate.on)
	var sounds: Array = Net.snapshot.hydrophone.sounds
	if sounds.is_empty():
		_once("hears nothing")
		await _wait(5.0)
		return
	var one: Dictionary = sounds[int(Time.get_ticks_msec() / 20000.0) % sounds.size()]
	var off := wrapf(one.bearing_deg - Net.snapshot.hydrophone.bearing_deg, -180.0, 180.0)
	if absf(off) > 3.0:
		_key("control_increase" if off > 0.0 else "control_decrease", 1.0)
		await _wait(minf(absf(off) / 60.0, 1.0))
		_key("control_increase", 0.0)
		_key("control_decrease", 0.0)
	_once("slate: %s" % [_player._slate.watch.known.map(func(k: Dictionary) -> int: return roundi(k.rpm))])


func _hold_the_gun() -> void:
	if not Net.snapshot.boat.surfaced:
		_once("waits for her to surface")
		await _wait(2.0)
		return
	if _player.mode == LocalPlayer.Mode.GUN:
		_once("at the gun, held by %d, I am %d" % [Gunner.holder("deck"), Net.local_peer_id()])
		await _wait(1.0)
		return
	_player.place(Transform3D(Basis.IDENTITY, Vector3(0.45, _stations.bridge_deck + 0.05, -1.6)))
	await _wait(1.0)
	for i in 40:
		var at: Vector3 = _stations.controls.deck_gun.part.global_position - _player.camera.global_position
		_player.yaw = atan2(-at.x, -at.z)
		_player.pitch = atan2(at.y, Vector2(at.x, at.z).length())
		await _wait(0.25)
		if _player.focused != null and _player.focused.id == "deck_gun":
			break
	await _tap("interact")
	await _wait(1.0)
	if _player.mode != LocalPlayer.Mode.GUN:
		_failed = "could not take the gun, held by %d, looking at %s" % [Gunner.holder("deck"), _player.focused.id if _player.focused != null else "nothing"]
