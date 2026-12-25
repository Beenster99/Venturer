extends RefCounted
## The voyages the game passes over, as they are drawn on the chart.


## The engine's own answer is now and then wrong where its line happens to run through a corner, so ask in three places close together.
func _inside(at: Vector2, shape: PackedVector2Array) -> bool:
	return [Vector2.ZERO, Vector2(0.004, 0.007), Vector2(-0.006, 0.003)].all(func(off: Vector2) -> bool: return Geometry2D.is_point_in_polygon(at + off, shape))


func _ports() -> Array:
	var out: Array = []
	for theatre: String in Library.record("theatres"):
		for port: Dictionary in Library.record("theatres")[theatre].ports:
			out.append([theatre, port])
	return out


## Every voyage the campaign can make goes by water. Close to its ends the coastline is too coarse to tell.
func test_every_voyage_goes_by_water() -> String:
	var land: Array = []
	for coast: Array in Library.chart("europe").land:
		var shape := PackedVector2Array()
		for p: Array in coast: shape.append(SeaMap.place(p[0], p[1]))
		var box := Rect2(shape[0], Vector2.ZERO)
		for p in shape: box = box.expand(p)
		land.append([box, shape])
	for start: Array in _ports():
		var ends: Array = _ports().filter(func(p: Array) -> bool: return p[0] != start[0]).map(func(p: Array) -> Dictionary: return p[1])
		for area: Dictionary in Library.areas():
			if area.theatre == start[0]: ends.append({"id": area.id, "name": area.title, "lon": area.lon, "lat": area.lat})
		for end: Dictionary in ends:
			var road := SeaRoad.between(start[1], end, "out", "1942-01-01", 5)
			var name := "%s to %s" % [start[1].name, end.name]
			if road.line.size() < 2: return "there is no way from " + name
			for i in road.line.size() - 1:
				for step in 60:
					var at := road.line[i].lerp(road.line[i + 1], step / 60.0)
					if at.distance_to(road.line[0]) < 0.9 or at.distance_to(road.line[-1]) < 0.9: continue
					for coast: Array in land:
						if coast[0].has_point(at) and _inside(at, coast[1]): return "%s crosses land at %s" % [name, at]
	return ""


## A new patrol area or port needs its place in sea_roads.json, or the track would only be a guess.
func test_every_place_is_on_the_sea_roads() -> String:
	for port: Array in _ports():
		if not Library.sea_roads().ports.has(port[1].name): return port[1].name + " is missing"
	for area: Dictionary in Library.areas():
		if area.theatre in Library.record("theatres") and not Library.sea_roads().areas.has(area.id): return area.id + " is missing"
	return ""


func test_days_and_length() -> String:
	if PassageScreen.LENGTH_S > 20.0: return "the person asked for 20 seconds at most"
	var road := SeaRoad.between(_ports()[2][1], {"id": "off_norway", "name": "Off Trondheim", "lon": 7.9, "lat": 63.7}, "out", "1942-02-27", 4)
	if road.date_at(0.0) != "1942-02-27" or road.date_at(0.5) != "1942-03-01" or road.arrives() != "1942-03-03" or road.date_at(1.0) != road.arrives(): return "wrong dates"
	return "" if road._usual_days() in [2, 3, 4] else "a strange length: %d days" % road._usual_days()


## The dates and the port are those of the rules, out and home, and the campaign's port decides which harbour is seen.
func test_it_agrees_with_the_campaign() -> String:
	for start: Array in [["norway", "1941-03-01", "off_norway"], ["mediterranean", "1942-04-28", "off_naples"], ["norway", "1942-02-01", "vestfjord"]]:
		var campaign := SimCampaign.create({"seed": 4, "date": start[1], "theatre": start[0]})
		var port: Dictionary = campaign.snapshot().port
		if not campaign.command("sail", {"area": start[2]}).ok: return "she could not sail"
		var kept: Dictionary = UI.campaign._seen
		UI.campaign._seen = campaign.snapshot()
		var out := SeaRoad.of_patrol(start[2])
		var home := out.back(2.5 * 86400.0)
		var arrives: String = UI.campaign._seen.patrol.arrives
		UI.campaign._seen = kept
		if out.from.name != port.name or out.leaves != start[1] or out.arrives() != arrives: return "the way out is wrong: %s %s" % [out.from.name, out.leaves]
		var back := campaign.port_on(start[0], SeaRoad.later(arrives, 2 + out.days))
		if home.to.name != back.name or home.leaves != SeaRoad.later(arrives, 2) or home.days != out.days: return "the way home is wrong: %s" % home.to.name
	return "" if PortScreen.has_film("Malta") and PortScreen.has_film("Lerwick") and not PortScreen.has_film("Holy Loch") else "the wrong harbours are filmed"


func test_log_is_short_and_in_order() -> String:
	for start: Array in _ports():
		for end: Array in _ports():
			if start[0] == end[0]: continue
			var lines := PassageScreen.log_lines(SeaRoad.between(start[1], end[1], "move", "1941-02-01", 28))
			if lines.size() < 4 or lines.size() > PassageScreen.MOST_LINES or lines[0].at != 0.0 or lines[-1].at != 1.0: return "%d lines from %s to %s" % [lines.size(), start[1].name, end[1].name]
	return ""


func test_no_voyage_for_the_training_trip() -> String:
	return "" if SeaRoad.of_patrol("training") == null else "the training trip has no voyage"


func test_names_read_well_in_a_sentence() -> String:
	for pair: Array in [["Off Trondheim", "the waters off Trondheim"], ["North of Crete", "the waters north of Crete"], ["The Vestfjord", "the Vestfjord"], ["Lerwick", "Lerwick"]]:
		if CampaignKeeper.in_words(pair[0]) != pair[1]: return "%s reads as %s" % [pair[0], CampaignKeeper.in_words(pair[0])]
	return ""
