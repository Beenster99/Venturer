extends SceneTree
## Compares the hit chance the board shows with what the torpedoes then do. A competent attack, over and over:
## in position abeam of the target's track, three periscope marks, solve, four fired as she crosses the angle.
##   godot --headless --script res://sim/crew/run_shots.gd -- [scenario=first_contact] [ranges=1000,1500,2200] [runs=40] [seed=1] [marks=3] [blind=0] [boat=s_class] [stern=0] [copy=0] [telegraph=silent]
## `blind` is how many seconds before firing the periscope goes down and stays down.
## `copy` is how many seconds pass, with the periscope down, between marking her and copying the plot.


func _initialize() -> void:
	var options := {"scenario": "first_contact", "ranges": "1000,1500,2200", "runs": "40", "seed": "1", "marks": "3", "blind": "0", "boat": "", "stern": "0", "copy": "0", "telegraph": "silent"}
	for arg in OS.get_cmdline_user_args():
		if "=" in arg:
			options[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	print("range  alarmed  attacks  each: shown  hit   salvo: shown  hit")
	for wanted: String in options.ranges.split(","):
		var groups := {false: [], true: []}
		for i in int(options.runs):
			var shot := attack(options.scenario, int(options.seed) + i, float(wanted), int(options.marks), float(options.blind), options.boat, options.stern == "1", int(options.copy), options.telegraph)
			if not shot.is_empty():
				groups[shot.alarmed].append(shot)
		for alarmed: bool in groups:
			var list: Array = groups[alarmed]
			if not list.is_empty():
				var sum := tally(list)
				print("%5s  %-7s  %7d  %11.2f %5.2f  %12.2f %5.2f" % [wanted, "yes" if alarmed else "no", list.size(), sum.shown, sum.hit, sum.salvo_shown, sum.salvo_hit])
	quit()


static func tally(list: Array) -> Dictionary:
	var sum := {"shown": 0.0, "hit": 0.0, "salvo_shown": 0.0, "salvo_hit": 0.0}
	for shot: Dictionary in list:
		sum.shown += shot.shown / list.size()
		sum.hit += shot.hits / float(shot.fired) / list.size()
		sum.salvo_shown += shot.salvo_shown / list.size()
		sum.salvo_hit += float(shot.hits > 0) / list.size()
	return sum


## One attack from `abeam` metres off her track. Empty when no shot was possible.
static func attack(scenario: String, seed_value: int, abeam: float, marks_wanted: int = 3, blind_s: float = 0.0, boat: String = "", stern: bool = false, copy_s: int = 0, telegraph: String = "silent") -> Dictionary:
	var data: Dictionary = SimData.scenario(scenario).duplicate(true)
	data.traffic = []
	var w := SimWorld.create(scenario, {"strays": false, "seed": seed_value, "scenario_data": data, "boat": boat if boat != "" else data.boat_id})
	var tubes: Array = w.tubes.tubes_facing("stern" if stern else "bow").slice(0, 4)
	var prey: SimShip = w.ships[0]
	for i in 5 * (200 + (seed_value * 197) % 840):  # so that her zigzag is met at every stage
		w.tick()
	var side := 1.0 if seed_value % 2 else -1.0
	var along := Vector2(sin(deg_to_rad(prey.heading)), cos(deg_to_rad(prey.heading)))
	var place := Vector2(prey.x, prey.y) + along * (1500.0 + abeam * 0.27) + Vector2(along.y, -along.x) * side * abeam
	w.boat.x = place.x
	w.boat.y = place.y
	w.boat.heading = SimUnits.wrap360(prey.heading + (90.0 if stern else -90.0) * side)
	w.boat.heading_order = w.boat.heading
	w.boat.speed = 2.0
	w.assist.periscope = false
	w.command("telegraph", {"order": telegraph})
	w.command("torpedo_depth", {"depth_m": 4.0})
	for id in tubes:
		w.command("tube_ready", {"tube": id, "ready": true})
	var marks := 0
	var shot := {}
	var down := false
	for second in 900:
		var bearing := w.bearing_to(prey)
		var nearly: bool = marks >= marks_wanted and absf(SimUnits.wrap180(bearing - w.boat.heading - (180.0 if stern else 0.0))) < 40.0
		var until := w.fire_control.time_to_fire(w)
		down = down or (marks >= marks_wanted and blind_s > 0.0 and until >= 0.0 and until < blind_s)
		var up: bool = shot.is_empty() and not down and (second % 60 < 14 or nearly)
		if up and w.sensors.scope_wanted == "":
			w.command("periscope", {"raise": "attack"})
		elif not up and w.sensors.scope_wanted != "":
			w.command("periscope", {"raise": "none"})
		w.sensors.scope_bearing = bearing
		w.sensors.scope_wanted_bearing = bearing
		if up and (second % 60 == 12 or (nearly and second % 10 == 0)) and w.command("observe").ok:
			marks += 1
			if copy_s > 0:
				w.command("periscope", {"raise": "none"})
				for i in 5 * copy_s:
					w.tick()
			w.command("solution_target", {"contact": w.sensors.id_for(prey.id)})
			w.command("solution_from_plot")
			w.command("solve")
		var wait := w.fire_control.time_to_fire(w)
		if shot.is_empty() and marks >= marks_wanted and w.fire_control.order.is_empty() and wait >= 0.0 and wait < 25.0:
			w.command("fire_on_angle", {"tubes": tubes.duplicate(), "interval_s": 5.0})
		for i in 5:
			w.tick()
			if shot.is_empty() and w.stats.fired > 0:
				shot = {"shown": w.fire_control.hit_chance(w), "salvo_shown": w.fire_control.salvo_chance(w, tubes.size(), 5.0), "fired": tubes.size(), "known": w.sensors.contact_for(prey.id).get("wary", false), "alarm_age_s": w.clock.time_s() - prey.alarmed_at, "alarmed": prey.alarmed_at >= 0.0, "at_s": w.clock.time_s(), "age_s": w.clock.time_s() - w.fire_control.input_at}
		if not shot.is_empty() and w.clock.time_s() > shot.at_s + 230.0:
			shot.hits = w.ordnance.hits
			return shot
	return {}
