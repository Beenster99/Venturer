extends Node
## Entry point. Game arguments go after "--":
##   --quick            skip the menus and start first_contact alone
##   --shot=<file.png>  save a screenshot after --after=<seconds>, then quit
##   --press=<a,b>      press input actions in turn once the patrol starts, such as outside_view
##   --rehearse         play one whole attack through the real controls, then quit with an exit code
##   --smoke            menu, patrol, menu, then quit with an exit code

func _ready() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=")
		args[pair[0]] = pair[1] if pair.size() > 1 else ""
	await get_tree().process_frame
	Game.go_to_menu()
	if args.has("quick") or args.has("smoke") or args.has("rehearse"):
		Net.host_game(true)
		Game.start_patrol({"seed": int(args.get("seed", "1")), "scenario_id": args.get("scenario", "first_contact")})
		while Game.state != &"PATROL":
			await get_tree().process_frame
		if args.has("press"):
			for action: String in args.press.split(","):
				var press := InputEventAction.new()
				press.action = action
				press.pressed = true
				Input.parse_input_event(press)
				await get_tree().create_timer(0.5).timeout
	if args.has("rehearse"):
		# player/rehearsal.gd prints its steps and returns "" when the attack worked.
		var rehearsal: Node = load("res://player/rehearsal.gd").new()
		get_tree().root.add_child(rehearsal)
		var problem: String = await rehearsal.play()
		print("REHEARSAL ", "OK" if problem == "" else "FAILED: " + problem)
		get_tree().quit(0 if problem == "" else 1)
	elif args.has("smoke"):
		await get_tree().create_timer(5.0).timeout
		var ok: bool = Net.snapshot.get("clock", {}).get("time_s", 0.0) > 1.0
		Game.go_to_menu()
		await get_tree().create_timer(0.5).timeout
		print("SMOKE ", "OK" if ok else "FAILED")
		get_tree().quit(0 if ok else 1)
	elif args.has("shot"):
		await get_tree().create_timer(float(args.get("after", "3"))).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args.shot)
		get_tree().quit()
