extends SceneTree
## One player in an automated online test, driven by net/tests/run_online.py through two text files.
## godot --headless --script res://net/tests/peer.gd -- --dir=<folder> --name=<name> --introducer=<url> --stun=<host:port>

var net: Node
var dir := ""
var me := ""
var read_to := 0
var starts := 0
var ticks: Array = []
var states := 0
var voices := {}
var poses := {}
var pages := 0
var clock := 0.0
var pose_clock := 0.0
var voice_clock := 0.0
var voice_seq := 0
var sending := false
var chatter := false     # reports loading progress far too often, as a client with no frame limit once did
var answers := {}
var hands: Node


func _initialize() -> void:
	await process_frame
	net = root.get_node("Net")
	var args := {}
	for arg in OS.get_cmdline_user_args():
		args[arg.get_slice("=", 0).trim_prefix("--")] = arg.substr(arg.find("=") + 1)
	var game := root.get_node_or_null("Game")
	if game != null and not args.has("whole-game"):
		net.patrol_starting.disconnect(game.load_patrol)  # these tests are about the network, not the boat
	dir = args.dir
	me = args.name
	net.introducer.base_url = args.introducer
	net.finder.stun_servers = args.stun.split(",")
	net.finder.use_upnp = args.has("upnp")
	net.host_link_changed.connect(func(status: String, text: String) -> void:
		say({"link": status, "text": text, "long_code": net.get_host_link().long_code}))
	net.connection_check_changed.connect(func(report: Dictionary) -> void: say({"check": report}))
	net.state_changed.connect(func(s: String) -> void: say({"state": s, "code": net.get_join_code()}))
	net.join_failed.connect(func(r: String) -> void: say({"failed": r}))
	net.notice.connect(func(t: String) -> void: say({"notice": t}))
	net.connection_progress.connect(func(t: String) -> void: say({"progress": t}))
	net.join_requested.connect(func(id: int, called: String) -> void:
		say({"asks": called})
		if called in answers:
			await create_timer(1.0).timeout
			net.answer_join(id, answers[called]))
	net.command_result.connect(func(c: String, ok: bool, r: String) -> void: say({"result": c, "ok": ok, "reason": r}))
	net.snapshot_changed.connect(func() -> void: states += 1)
	net.sim_event.connect(func(e: Dictionary) -> void: ticks.append(int(e.id)))
	net.page_shared.connect(func(_n: String, _p: String) -> void: pages += 1)
	net.voice_received.connect(func(id: int, _s: int, _p: PackedByteArray) -> void: voices[id] = voices.get(id, 0) + 1)
	net.pose_received.connect(func(id: int, _p: PackedByteArray) -> void: poses[id] = poses.get(id, 0) + 1)
	net.patrol_starting.connect(func(_s: Dictionary) -> void:
		starts += 1
		if args.has("whole-game"):
			return
		await create_timer(0.3).timeout
		net.report_loaded())
	if args.has("tiny-world"):
		net.world_factory = func(_o: Dictionary) -> Object: return load("res://net/tests/fake_world.gd").new()
	say({"up": true})


func say(what: Dictionary) -> void:
	var path := dir.path_join(me + ".out")
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	file.seek_end()
	file.store_line(JSON.stringify(what))


func _process(delta: float) -> bool:
	if net == null or dir.is_empty():
		return false
	clock -= delta
	if clock <= 0.0:
		clock = 0.1
		var path := dir.path_join(me + ".in")
		if FileAccess.file_exists(path):
			var lines := FileAccess.get_file_as_string(path).split("\n", false)
			while read_to < lines.size():
				obey(JSON.parse_string(lines[read_to]))
				read_to += 1
	if chatter and net.get_state() == "loading":
		for i in 10:
			net._to_host(net._ask_load, [0.5, "Loading"])
	if sending:
		pose_clock += delta
		while pose_clock > 1.0 / 15.0:
			pose_clock -= 1.0 / 15.0
			net.send_pose(PackedByteArray([1, 2, 3]))
		voice_clock += delta
		while voice_clock > 0.02:
			voice_clock -= 0.02
			var packet := PackedByteArray()
			packet.resize(VoiceCodec.PACKET_BYTES)
			net.send_voice(voice_seq, packet)
			voice_seq += 1
	return false


func obey(order: Dictionary) -> void:
	match order["do"]:
		"call":
			net.callv(order.method, order.get("args", []))
		"situation":  # one of the sim's test situations in place of a patrol
			var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sim/tests/situations/%s.json" % order.name))
			data.merge(order.get("changes", {}), true)
			net.world_factory = func(o: Dictionary) -> Object:
				return load("res://sim/sim_world.gd").create("first_contact", {"boat": o.boat_id, "seed": int(order.seed), "difficulty": o.difficulty, "scenario_data": data})
		"hands":  # work a station through its real controls
			var plays: String = order.job
			hands = load("res://net/tests/errand.gd" if plays.begins_with("errand") else "res://net/tests/mender.gd" if plays in ["repair", "home"]
				else "res://net/tests/gun_hands.gd" if plays.begins_with("gun")
				else "res://net/tests/quiet_hands.gd" if plays.begins_with("quiet")
				else "res://player/rehearsal.gd").new()
			hands.job = order.job
			hands.haste = plays == "errand"
			if plays.begins_with("errand"):
				hands.share = dir.path_join("orders.json")
			if order.get("near", false):
				hands.near = true
			root.add_child(hands)
			hands.step.connect(func(text: String) -> void: say({"step": text}))
			var mine := hands
			say({"finished": order.job, "problem": await mine.play()})
			mine.queue_free()
		"hands_off":
			if is_instance_valid(hands):
				hands.free()
				for action: StringName in InputMap.get_actions():
					Input.action_release(action)
		"ui":  # what a press in the menus does: "campaign.order", "top._press_go"
			var ui := root.get_node("UI")
			var way: PackedStringArray = order.call.split(".")
			var on: Object = ui
			for part in way.slice(0, -1):
				on = ui if part == "ui" else ui.call("top") if part == "top" else on.get(part)
			say({"ui": order.call, "answer": on.callv(way[-1], order.get("args", []))})
		"hurt":  # as a close depth charge leaves her
			var boat: Object = net.get_world().boat
			for id: String in order.rooms:
				var room: Dictionary = order.rooms[id]
				if room.has("water"):
					room.water *= boat.room(id).volume_t
				boat.compartments[id].merge(room, true)
			for id: String in order.get("gear", {}):
				boat.equipment[id].condition = order.gear[id]
			boat.hull = order.get("hull", boat.hull)
			for id: float in order.get("empty_tubes", []):
				net.get_world().tubes.tube(int(id)).state = "empty"
		"sink":
			net.get_world().call("_finish", "lost", "The boat was lost", ["The hull gave way."])
		"saves":
			say({"saves": load("res://ui/saves/patrol_store.gd").list()})
		"setting":
			root.get_node("Settings")._values[order.key] = order.value  # for this run only, not saved
		"answers":
			answers = order.names
		"chatter":
			chatter = true
		"speed":
			Engine.time_scale = order.rate
		"send":
			sending = order.on
		"mailbox":
			net.introducer.base_url = order.url
		"stop":
			OS.delay_msec(int(order.ms))
		"census":  # what is still held after a patrol
			say({"census": {"objects": Performance.get_monitor(Performance.OBJECT_COUNT), "resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
				"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
				"mb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0}})
		"quit":
			quit()
		"report":
			var ui := root.get_node("UI")
			var top: Object = ui.call("top")
			say({"report": order.id, "screen": top.get_script().get_global_name() if top != null else "", "state": net.get_state(),
				"screens": ui.get("stack").map(func(x: Object) -> String: return x.get_script().get_global_name()), "game": str(root.get_node("Game").get("state")) if root.has_node("Game") else "",
				"unseen": root.disable_3d, "blocking": ui.call("is_blocking"), "roster": net.get_roster(), "snapshot": net.snapshot,
				"scene": net.scene_state, "starts": starts, "ticks": ticks, "states": states, "voices": voices,
				"poses": poses, "pages": pages, "vote": net.get_speed_vote(), "options": net.get_options(),
				"desk": net._desk, "port": net._port, "id": net.local_peer_id(), "stand_in": net._stand_in_stations})
