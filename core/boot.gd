extends Node
## Entry point. Command line (after "--"):
##   --quick            skip menus and start first_contact alone
##   --shot=<file.png>  save a screenshot after --after=<seconds>, then quit
##   --smoke            run menu > patrol > menu and quit with an exit code

func _ready() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=")
		args[pair[0]] = pair[1] if pair.size() > 1 else ""
	await get_tree().process_frame
	Game.go_to_menu()
	if args.has("quick") or args.has("smoke"):
		Net.host_solo()
		Game.start_patrol({"seed": int(args.get("seed", "1")), "scenario": args.get("scenario", "first_contact")})
		while Game.state != &"PATROL":
			await get_tree().process_frame
	if args.has("smoke"):
		await get_tree().create_timer(5.0).timeout
		var ok: bool = Sim.view.get("t", 0.0) > 1.0
		Game.go_to_menu()
		await get_tree().create_timer(0.5).timeout
		print("SMOKE ", "OK" if ok else "FAILED")
		get_tree().quit(0 if ok else 1)
	elif args.has("shot"):
		await get_tree().create_timer(float(args.get("after", "3"))).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args.shot)
		get_tree().quit()
