extends RefCounted
## The board must not mislead a crew that trusts it.

const Shots := preload("res://sim/crew/run_shots.gd")


func test_the_hit_chance_is_honest() -> String:
	for abeam: float in [1000.0, 2200.0]:
		var unseen: Array = []
		for seed_value in range(1, 41):
			var shot := Shots.attack("first_contact", seed_value, abeam)
			if not shot.is_empty() and not shot.alarmed:
				unseen.append(shot)
		if unseen.size() < 20:
			return "only %d unseen attacks from %d m" % [unseen.size(), abeam]
		var sum := Shots.tally(unseen)
		if absf(sum.shown - sum.hit) > 0.2:
			return "from %d m the board shows %.2f and %.2f hit" % [abeam, sum.shown, sum.hit]
		if abeam < 1200.0 and sum.salvo_hit < 0.85:
			return "a well-placed unseen salvo hits only %.2f of the time" % sum.salvo_hit
	return ""


func test_an_alarmed_ship_lowers_the_chance() -> String:
	var w := SimWorld.create("first_contact", {"strays": false, "seed": 2})
	w.sensors._see(w, w.ships[0], 0.5)
	w.command("solution_target", {"contact": w.sensors.id_for(w.ships[0].id)})
	w.fire_control.set_inputs(w, 1400.0, SimUnits.wrap360(w.boat.heading + 90.0), 11.0)
	var before := w.fire_control.hit_chance(w)
	w.sensors.contacts[0].wary = true
	return "" if w.fire_control.hit_chance(w) < before * 0.7 else "it does not matter that she is alarmed"


## With the periscope down the hydrophones go on hearing her, three degrees at a time. The marked bearing must outlast that.
func test_a_marked_bearing_survives_the_periscope_going_down() -> String:
	var squares := 0.0
	for seed_value in range(1, 21):
		var w := SimWorld.create("first_contact", {"strays": false, "seed": seed_value})
		var prey: SimShip = w.ships[0]
		for i in 3:
			w.sensors._mark(w, prey, 1.0)
			w.sensors.contact_for(prey.id).first_mark_s = -100.0
		for second in 8:
			w.sensors._hear(w, prey, 10.0, 3.0)
			for i in 5:
				w.tick()
		var c := w.sensors.contact_for(prey.id)
		squares += pow(SimUnits.wrap180(c.bearing - w.bearing_to(prey)), 2.0) / 20.0
	return "" if sqrt(squares) < 0.7 else "eight seconds after the mark the plot is %.1f degrees out" % sqrt(squares)


func test_a_fresh_mark_wins_over_an_old_estimate() -> String:
	var w := SimWorld.create("first_contact", {"strays": false, "seed": 3})
	var prey: SimShip = w.ships[0]
	w.sensors._hear(w, prey, 10.0, 3.0)
	var c := w.sensors.contact_for(prey.id)
	c.bearing = SimUnits.wrap360(w.bearing_to(prey) + 8.0)
	w.sensors._mark(w, prey, 1.0)
	var off := absf(SimUnits.wrap180(c.bearing - w.bearing_to(prey)))
	return "" if off < 0.7 else "a fresh mark left the plot %.1f degrees out" % off


## The operator hears her work up to full speed, and says nothing while she only zigzags.
func test_her_propellers_give_away_that_she_is_alarmed() -> String:
	for frightened: bool in [false, true]:
		var data: Dictionary = SimData.scenario("first_contact").duplicate(true)
		data.traffic = []
		var w := SimWorld.create("first_contact", {"strays": false, "seed": 5, "scenario_data": data})
		var reports: Array = []
		w.event_raised.connect(func(e: Dictionary) -> void:
			if e.type == "propeller_change":
				reports.append(e))
		w.ships.resize(1)
		var prey: SimShip = w.ships[0]
		prey.x = w.boat.x + 2500.0
		prey.y = w.boat.y
		prey.base_speed = 10.0
		prey.speed = 10.0
		for second in 1500:
			if second == 700 and frightened:
				prey.alarm(w, w.boat.x, w.boat.y, 500.0)
			w.sensors._hear(w, prey, 10.0, 3.0)
			for i in 5:
				w.tick()
		var c := w.sensors.contact_for(prey.id)
		if not frightened and not reports.is_empty():
			return "%d reports of a ship that only zigzags" % reports.size()
		if frightened and (reports.is_empty() or reports[0].change != "faster" or not c.wary):
			return "nobody noticed that she ran: %s" % [reports]
	return ""
