extends RefCounted
## A crew that comes back to a saved patrol reads the same orders and damage as when it left.


func test_orders_and_damage_outlast_a_save() -> String:
	var world := SimWorld.create("first_contact", {"seed": 5, "strays": false})
	world.command("helm", {"heading_deg": 90.0}, 1)
	world.command("depth", {"depth_m": 30.0}, 1)
	world.command("route_add", {"x": 4000.0, "y": 2500.0}, 1)
	world.boat.compartments.stowage.merge({"leak": 0.05, "water": 60.0}, true)
	for i in 40: world.tick()
	var before := world.snapshot()
	var after: Dictionary = SimWorld.from_save(world.save_state()).snapshot()
	if not Recap.steering(before).contains("090"): return "the ordered course should be named: " + Recap.steering(before)
	if not Recap.steering(before).contains("nobody is following"): return "a route that nobody follows should be mentioned: " + Recap.steering(before)
	if Recap.steering(after) != Recap.steering(before): return "after the save: " + Recap.steering(after)
	if not " ".join(Recap.damage(before)).contains("Torpedo stowage: leaking") or Recap.damage(before) != Recap.damage(after): return "the leak should be there before and after: %s %s" % [Recap.damage(before), Recap.damage(after)]
	return ""


func test_track_outlasts_a_save_and_stays_small() -> String:
	PatrolTrack.start()
	for i in 5000:
		PatrolTrack.follow({"boat": {"x_m": i * 70.0, "y_m": -i * 10.0}, "clock": {"time_s": i * 20.0}})
	if PatrolTrack.points.size() > PatrolTrack.MOST: return "the track grew to %d points" % PatrolTrack.points.size()
	var kept := PatrolTrack.to_save()
	PatrolTrack.start()
	PatrolTrack.from_save(JSON.parse_string(JSON.stringify(kept)))
	var n := PatrolTrack.points.size()
	var ends := [PatrolTrack.points[0].x, PatrolTrack.points[-1].x]
	PatrolTrack.start()
	if n > PatrolTrack.SAVED + 1 or n < 50: return "%d points came back" % n
	return "" if ends[0] == 0.0 and ends[1] > 340000.0 else "the ends of the track moved: %s" % [ends]
