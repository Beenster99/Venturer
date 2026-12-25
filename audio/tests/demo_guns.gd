extends Node
## Fires both guns of a real boat on patrol and records them, from the gun, the bridge, the control room and outside.
##   godot --headless res://audio/tests/demo_guns.tscn -- <out.wav> [s_class|t_class|u_class|v_class]

const PLACES := ["at the gun", "bridge", "control_room", "after_ends", "outside"]

var _record := AudioEffectRecord.new()
var _marks := []


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	await get_tree().process_frame
	get_tree().current_scene = null
	Net.host_game(true)
	Game.start_patrol({"seed": 1, "scenario_id": "first_contact", "boat_id": args[1] if args.size() > 1 else "t_class"})
	while Game.state != &"PATROL":
		await get_tree().process_frame
	await _wait(3.0)
	while UI.top() is FilmScreen:
		UI.top().on_back()
		await _wait(1.5)
	var world: SimWorld = Net._world
	for ship: SimShip in world.ships:
		ship.x += 60000.0
	world.command("surface")
	for i in int(200.0 / SimClock.TICK):
		world.tick()
	var player: LocalPlayer = get_tree().root.find_children("*", "LocalPlayer", true, false)[0]
	var stations: Node = get_tree().root.find_child("Stations", true, false)
	var sound: Node = get_tree().root.find_child("BoatSound", true, false)
	var where: BoatAcoustics = sound._acoustics
	AudioServer.add_bus_effect(0, _record)
	_record.set_recording_active(true)
	for gun: String in ["deck", "light"]:
		for place: String in PLACES:
			player.leave_station()
			await _wait(0.6)
			if place == "at the gun":
				player.place(Transform3D(Basis.IDENTITY, Vector3(where.bridge_at.x, where.bridge_at.y + 0.1, where.bridge_at.z)))
				player.gunner.take(gun)
				player._go(LocalPlayer.Mode.GUN)
			elif place == "outside":
				stations.outside.look()
				player._go(LocalPlayer.Mode.OUTSIDE)
			else:
				var at := where.middle(place)
				player.place(Transform3D(Basis.IDENTITY, Vector3(0, at.y - 0.8 if place != "bridge" else where.bridge_at.y + 0.1, at.z)))
			await _wait(2.5)
			var g: Dictionary = world.gunnery.guns[gun]
			var ear := where.ear
			print("%s from %s: mode %d, ear %s, in %s, hatches %s %s, outside %s" % [gun, place, player.mode, ear, where.room, where.tower_at, where.bridge_at, sound.outside])
			_marks.append([snappedf(_record.get_recording().get_length(), 0.01), gun, place])
			if gun == "deck":
				g.load = 1.0
				world.gunnery._fire_shell(world, g)
			else:
				g.player = Net.local_peer_id()
				world.gunnery.in_drum = 60
				world.gunnery._trigger(world, g, true)
				await _wait(1.5)
				world.gunnery._trigger(world, g, false)
			await _wait(3.0)
	_record.set_recording_active(false)
	_record.get_recording().save_to_wav(args[0])
	print("RECORDED ", JSON.stringify(_marks))
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
