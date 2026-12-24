extends SceneTree
## What one step of the rules costs, with a quiet sea and with the largest convoy any area has all round the boat.
##   godot --headless --script res://sim/crew/run_cost.gd


func _initialize() -> void:
	print("                      ships  tick us  worst tick ms  one second ms  snapshot us  scene us")
	for busy: bool in [false, true]:
		var w := SimWorld.create("off_lister", {"seed": 4, "date": "1944-02-10", "requests": []})
		w.clock.start_unix += 12 * 3600 if busy else 0
		w.ships = w.ships.filter(func(_s: SimShip) -> bool: return false)
		w.traffic.clear()
		if busy:
			for i in 6:
				w._add_ship({"id": "M%d" % i, "ship": "ore_steamer", "bearing_deg": 20.0 + i * 8.0, "range_m": 3500.0 + i * 500.0, "course_deg": 250.0, "speed_kn": 8.0})
			for i in 6:
				w._add_ship({"id": "E%d" % i, "ship": ["m35", "trawler", "uj_corvette"][i % 3], "bearing_deg": i * 60.0, "range_m": 1800.0, "course_deg": 250.0, "speed_kn": 9.0, "ward": "M0"})
			for i in 6:
				w._add_ship({"id": "F%d" % i, "ship": "fishing_boat", "bearing_deg": i * 50.0, "range_m": 5000.0, "loiter": true})
			w.command("depth", {"depth_m": 40.0})
			for s: SimShip in w.ships:
				if s.is_escort():
					s.alarm(w, w.boat.x, w.boat.y, 200.0)
		for i in 5 * 300:
			w.tick()
		var worst := 0
		var from := Time.get_ticks_usec()
		var last := from
		var many := 5 * 600
		for i in many:
			w.tick()
			var now := Time.get_ticks_usec()
			worst = maxi(worst, now - last)
			last = now
		var each := float(last - from) / many
		from = Time.get_ticks_usec()
		for i in 100:
			w.snapshot()
		var snap := (Time.get_ticks_usec() - from) / 100.0
		from = Time.get_ticks_usec()
		for i in 100:
			w.scene_state()
		print("%-20s %6d  %7.0f  %13.2f  %13.2f  %11.0f  %8.0f" % ["busiest convoy" if busy else "empty sea", w.ships.size(), each, worst / 1000.0, each * 5.0 / 1000.0, snap, (Time.get_ticks_usec() - from) / 100.0])
	quit()
