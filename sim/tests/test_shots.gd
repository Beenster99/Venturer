extends RefCounted
## The board must not mislead a crew that trusts it.

const Shots := preload("res://sim/crew/run_shots.gd")


func test_the_hit_chance_is_honest() -> String:
	for abeam: float in [1000.0, 2200.0]:
		var unseen: Array = []
		for seed_value in range(1, 25):
			var shot := Shots.attack("first_contact", seed_value, abeam)
			if not shot.is_empty() and not shot.alarmed:
				unseen.append(shot)
		if unseen.size() < 12:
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
