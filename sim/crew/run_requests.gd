extends SceneTree
## Simulated crews try to do what the staff asks, to see whether it can be done and what it costs.
##   godot --headless --script res://sim/crew/run_requests.gd -- [kind=landing] [runs=4] [area=] [seed=1] [bold=0] [date=] [boat=t_class] [log]


func _initialize() -> void:
	var options := {"kind": "landing", "runs": "4", "area": "", "seed": "1", "bold": "0", "date": "", "boat": "t_class"}
	for arg in OS.get_cmdline_user_args():
		if "=" in arg:
			options[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	for area in SimData.ids("scenarios"):
		if not SimData.scenario(area).seabed.has("coast") or options.area != "" and area != options.area:
			continue
		for i in int(options.runs):
			var w := SimWorld.create(area, {"seed": int(options.seed) + i, "date": options.date, "boat": options.boat, "requests": [{"id": "Q1", "kind": options.kind, "people": 2}]})
			var crew := SimErrandCrew.new(w)
			crew.careful = options.bold != "1"
			while w.outcome.is_empty() and w.clock.time_s() < 20.0 * 3600.0:
				for t in 5:
					w.tick()
				crew.step()
			var r: Dictionary = w.requests.list[0]
			print("%s %d | %s | %4.1f h | %s | %s | found %d charges %d | %s" % [area, int(options.seed) + i, r.meets, w.clock.time_s() / 3600.0, w.outcome.get("title", "still out"), r.result, w.stats.detected, w.ordnance.charges_dropped, "; ".join(crew.log_lines)])
			if "log" in OS.get_cmdline_user_args():
				print("   ", r.facts, " ", w.outcome.get("achievements"))
	quit()
