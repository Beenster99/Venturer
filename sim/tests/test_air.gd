extends RefCounted
## Patrol aircraft: seen by lookouts, dangerous to a boat that stays up, harmless to one that dives in time.


func _world(seed_value: int, surfaced: bool) -> SimWorld:
	var data: Dictionary = SimData.scenario("off_norway").duplicate(true)
	data.ships = []
	data.traffic = []
	data.erase("climate")
	data.environment.merge({"visibility_m": 14000.0, "sea_state": 2.5, "weather": "fair", "cloud": 0.3, "layer_depth_m": null}, true)
	data.aircraft.first_h = 0.02
	data.boat.surfaced = surfaced
	return SimWorld.create("off_norway", {"seed": seed_value, "scenario_data": data})


## Flies one aircraft over; `dives` says whether the crew goes under when it is seen.
func _visit(seed_value: int, surfaced: bool, dives: bool) -> Dictionary:
	var w := _world(seed_value, surfaced)
	var found := {"sighted_m": 0.0, "bombs": 0, "blast_m": INF, "hull": 1.0}
	w.event_raised.connect(func(e: Dictionary) -> void:
		if e.type == "aircraft_sighted" and found.sighted_m == 0.0:
			found.sighted_m = e.range_m)
	for i in 5 * 1500:
		w.tick()
		if i == 500:
			w.air.planes[0].heading = SimUnits.bearing(w.boat.x - w.air.planes[0].x, w.boat.y - w.air.planes[0].y)
		if dives and found.sighted_m > 0.0 and w.boat.surfaced() and not w.boat.main_vents_open:
			w.command("crash_dive")
	found.bombs = w.ordnance.charges_dropped
	found.blast_m = w.stats.closest_charge_m
	found.hull = w.boat.hull
	return found


func test_diving_in_time_is_the_answer() -> String:
	var stayed := 0.0
	var dived := 0.0
	var seen := 0
	for seed_value in range(1, 9):
		var up := _visit(seed_value, true, false)
		var down := _visit(seed_value, true, true)
		stayed += 1.0 - up.hull
		dived += 1.0 - down.hull
		seen += int(down.sighted_m > 4000.0)
	if seen < 6:
		return "lookouts gave good warning only %d times in 8" % seen
	if stayed < 0.8:
		return "staying on the surface cost only %.2f of a hull in 8 visits" % stayed
	return "" if dived < stayed * 0.3 else "diving did not help: %.2f against %.2f" % [dived, stayed]


func test_a_boat_kept_deep_is_never_found() -> String:
	for seed_value in range(1, 5):
		if _visit(seed_value, false, false).bombs > 0:
			return "bombs fell on a boat nobody could see"
	return ""


func test_none_fly_at_night_and_saving_keeps_them() -> String:
	var w := _world(2, false)
	for i in 5 * 300:
		w.tick()
	var again := SimWorld.from_save(bytes_to_var(var_to_bytes(w.save_state())))
	if again.air.planes.is_empty() or again.air.planes[0].x != w.air.planes[0].x:
		return "the aircraft was lost in the save"
	var night := _world(2, false)
	night.air.planes.clear()
	night.environment.daylight = 0.0
	night.air.next_s = 0.0
	night.air.step_second(night)
	return "" if night.air.planes.is_empty() else "an aircraft came at night"
