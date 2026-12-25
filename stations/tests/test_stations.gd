extends RefCounted
## Works every control through the real simulation, as a player would.

var tree := Engine.get_main_loop() as SceneTree
var patrol: Node3D
var stations: Node
var player: LocalPlayer
var refusals: Array = []
var boat := "t_class"


func _room() -> Node3D:
	return load("res://stations/tests/test_room.gd").new()


func _open() -> void:
	Net.host_game(true)
	var game := tree.root.get_node("Game")
	Net.patrol_starting.disconnect(game.load_patrol)
	Net.start_patrol({"seed": 4, "boat_id": boat})
	game.session = {"boat_id": boat}
	Net.patrol_starting.connect(game.load_patrol)
	Net.report_loaded()
	await tree.process_frame
	await tree.process_frame
	patrol = Node3D.new()
	var room := _room()
	room.name = "Interior"
	patrol.add_child(room)
	stations = load("res://stations/stations.tscn").instantiate()
	patrol.add_child(stations)
	var crew: Node3D = load("res://player/crew.tscn").instantiate()
	patrol.add_child(crew)
	tree.root.add_child(patrol)
	player = crew.player
	Net.command_refused.connect(_refused)
	await _wait(0.5)


func _refused(command: String, reason: String) -> void:
	refusals.append([command, reason])


func _skips(_id: String) -> bool:
	return false


func _close() -> void:
	Net.command_refused.disconnect(_refused)
	patrol.queue_free()
	Net.leave()
	await tree.process_frame


func _wait(seconds: float) -> void:
	await tree.create_timer(seconds).timeout


func _face(control: BoatControl) -> void:
	var to := control.part.global_position
	player.global_position = Vector3(to.x - signf(to.x) * 0.8, 0.02, to.z)
	player.reset_physics_interpolation()
	var d := to - (player.global_position + Vector3.UP * 1.62)
	player.yaw = atan2(-d.x, -d.z)
	player.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	for i in 3:
		await tree.physics_frame
		await tree.process_frame


func test_every_control() -> String:
	await _open()
	var problems := []
	for id: String in stations.controls:
		var control: BoatControl = stations.controls[id]
		if _skips(id) or not control.usable() or control.entry.kind in ["ladder", "glass", "gun"]:
			continue
		await _face(control)
		if player.focused != control:
			problems.append("%s cannot be pointed at (got %s)" % [id, player.focused.id if player.focused else "nothing"])
			continue
		if control.entry.kind == "surface":
			continue
		refusals.clear()
		if control.entry.kind == "work":
			var wanted := HandWork.now(control.entry, Net.snapshot).has("order")      # a full tube has no drain to open
			player._use()
			var at_work := (player.mode == LocalPlayer.Mode.HOLD) == wanted
			await _wait(0.1)
			player._unuse()
			if not at_work or control.words(false).is_empty():
				problems.append(id + " cannot be worked at")
			continue
		var was: Variant = control.current()
		player._use()
		if control.entry.kind in ["dial", "detent"]:
			player._steer(Vector2(-70 if was > (control.entry.hi * 0.9 if control.entry.kind == "dial" else 1.0) else 70, 0), 1.0)
			await _wait(0.6)
			player._unuse()
		await _wait(0.35)
		if control.entry.kind in ["dial", "detent"] and control.current() == was and refusals.is_empty():
			problems.append("%s did not change from %s" % [id, was])
		for refusal: Array in refusals:
			if "outside" in refusal[1] or "take" in refusal[1] or "needs" in refusal[1] or "no such" in refusal[1]:
				problems.append("%s sent a malformed order: %s" % [id, refusal])
		if control.words(false).is_empty() and control.entry.kind != "press":
			problems.append(id + " has no reading")
		if control.entry.has("panel"):
			if player.mode != LocalPlayer.Mode.PANEL or not UI.is_panel_open():
				problems.append(id + " did not open its board")
			player.leave_station()
		if player.mode != LocalPlayer.Mode.WALK:
			problems.append(id + " did not let go")
	await _close()
	return "\n     ".join(problems)


func test_walking() -> String:
	await _open()
	var start := player.global_position
	player.yaw = 0.0
	Input.action_press("move_forward")
	await _wait(1.0)
	Input.action_release("move_forward")
	var went := start.z - player.global_position.z
	player.global_position = Vector3(0, 0.02, 3.8)
	Input.action_press("move_forward")
	await _wait(1.6)
	Input.action_release("move_forward")
	var over := player.global_position.z
	var height := player.global_position.y
	await _close()
	if went < 1.0 or went > 1.8:
		return "walked %.2f m in a second" % went
	if over > 2.6 or height > 0.1:
		return "did not get over the sill: z %.2f, y %.2f" % [over, height]
	return ""


func test_periscope() -> String:
	await _open()
	await _face(stations.controls.periscope)
	player._use()
	await _wait(0.2)
	await _face(stations.controls.periscope_train)
	player._use()
	if player.mode != LocalPlayer.Mode.PERISCOPE or not tree.root.disable_3d:
		return "did not open"
	var before: float = Net.snapshot.periscope.bearing_deg
	player._steer(Vector2(600, 0), 1.0)
	await _wait(1.5)
	var after: float = Net.snapshot.periscope.bearing_deg
	player.leave_station()
	var closed := not tree.root.disable_3d and player.mode == LocalPlayer.Mode.WALK
	await _close()
	if absf(wrapf(after - before - 30.0, -180, 180)) > 1.0:
		return "turned %.1f, not 30" % (after - before)
	return "" if closed else "did not close"


func test_poses() -> String:
	var got := CrewPose.unpack(CrewPose.pack(Vector3(1.234, 0.5, -41.5), 3.0, -1.2, true, 1, 12))
	if got.at.distance_to(Vector3(1.234, 0.5, -41.5)) > 0.002 or absf(got.yaw - 3.0) > 0.001 or absf(got.pitch + 1.2) > 0.02 \
			or not got.crouched or got.mode != 1 or got.control != 12:
		return str(got)
	return "" if CrewPose.unpack(PackedByteArray([1, 2])).is_empty() else "accepted junk"
