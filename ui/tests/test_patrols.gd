extends RefCounted
## Saved patrols, the choice of area and the training trip.


func test_save_comes_back_whole() -> String:
	var about := {"id": "test-save", "title": "Off Tripoli", "saved_at": 4.0e9, "options": {"scenario_id": "first_contact"}}
	var state := SimWorld.create("first_contact", {"seed": 5}).save_state()
	if PatrolStore.write({"state": state}, about) != "test-save": return "could not write"
	var wrong := ""
	if PatrolStore.list()[0] != about: wrong = "the newest save should be first in the list, with its description"
	elif PatrolStore.read("test-save") != {"state": state}: wrong = "the patrol changed on the way"
	elif not PatrolStore.readable("test-save"): wrong = "the simulation cannot open the save"
	PatrolStore.remove("test-save")
	if wrong == "" and not PatrolStore.read("test-save").is_empty(): wrong = "still there after deleting"
	return wrong


func test_damaged_save_is_refused() -> String:
	var path := PatrolStore.FOLDER + "/test-broken.patrol"
	DirAccess.make_dir_recursive_absolute(PatrolStore.FOLDER)
	FileAccess.open(path, FileAccess.WRITE).store_string("not a patrol, but long enough to look like one")
	var wrong := ""
	if PatrolStore.readable("test-broken"): wrong = "a damaged file should not open"
	if PatrolStore.list().any(func(a: Dictionary) -> bool: return a.id == "test-broken"): wrong = "a damaged file should not be listed"
	DirAccess.remove_absolute(path)
	return wrong


func test_daylight() -> String:
	if AreaScreen.daylight_h(71.0, "1942-06-21") < 24.0: return "the sun should not set at 71 north in June"
	if AreaScreen.daylight_h(71.0, "1942-12-21") > 0.0: return "the sun should not rise at 71 north in December"
	var trondheim := AreaScreen.daylight_h(63.4, "1942-12-21")
	if absf(trondheim - 4.5) > 0.3: return "Trondheim has about 4.5 hours of day at midwinter, not %.1f" % trondheim
	return "" if absf(AreaScreen.daylight_h(33.0, "1942-03-21") - 12.1) < 0.2 else "the equinox should be about 12 hours"


func test_months_stay_within_the_dates() -> String:
	var months := Library._months("1942-11-20", "1943-02-03")
	return "" if months == PackedStringArray(["1942-11-20", "1942-12-14", "1943-01-14", "1943-02-03"]) else "wrong months %s" % [months]


func test_every_area_has_words_and_a_chart() -> String:
	for area: Dictionary in Library.areas():
		var words := Library.scenario(area.id)
		for month: String in area.months:
			if Library.scenario(area.id, month).known.is_empty(): return "nothing is known of %s in %s" % [area.id, month]
		if Library.chart(words.chart).is_empty(): return "%s has no chart" % area.id
	return ""


func test_training_orders_exist() -> String:
	var book := Library.training()
	for id: String in book.order:
		if ControlGuide.station_page(id) == "contents": return "no handbook page for %s" % id
		for step: Dictionary in book[id]["try"]:
			for what: String in step.done:
				if what.begins_with("order:") and not SimCommands.CATALOGUE.has(what.trim_prefix("order:")): return "no such order: " + what
				if what.begins_with("event:") and not what.trim_prefix("event:") in ContactLog.REPORTS: return "no such event: " + what
	return ""
