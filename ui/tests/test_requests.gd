extends RefCounted
## Requests are told as they came, and nothing about them gives advice or a verdict of our own.

const ASKED := {"clock": {"time_s": 7200.0, "time_of_day_h": 14.0}, "requests": {"party": {"request": "a", "people": 2}, "list": [
	{"id": "a", "kind": "landing", "text": "Two agents.", "received_s": 0.0, "place": null, "letter": "R", "facts": ["Sand."], "result": null},
	{"id": "b", "kind": "uboat", "text": "A U-boat.", "received_s": 3600.0, "place": null, "letter": null, "facts": [], "result": "Nothing was found."}]}}


func test_page_tells_what_is_known() -> String:
	var page := Requests.page(ASKED)
	if page.size() != 2 or page[0][2] != "A U-boat.": return "the newest should come first: %s" % [page]
	if page[0][1] != "Received %s" % Units.clock(13.0): return "it came at 1300: " + page[0][1]
	if page[1][3][0] != "They are aboard: 2 people.": return "the party should be aboard: %s" % [page[1][3]]
	if Requests.name_on_chart(ASKED.requests.list[0]) != "Beach, letter R": return "the letter belongs on the chart"
	for kind: String in Requests.PAGES:
		if not HandbookPages.has(Requests.PAGES[kind]): return "no handbook page for " + kind
	return ""


func test_an_older_snapshot_has_none() -> String:
	return "" if Requests.page({"clock": {}}).is_empty() and Requests.in_port({}).is_empty() else "there should be nothing"


## The people a host takes aboard in port are in the boat when she sails, and the page says so.
func test_passengers_sail_with_the_boat() -> String:
	for seed_value in range(1, 30):
		var campaign := SimCampaign.create({"seed": seed_value, "date": "1941-03-01", "theatre": "mediterranean"})
		if not campaign.snapshot().has("requests"): return ""      # Rules from before the staff asked for anything
		for week in 12:
			var asked: Array = campaign.snapshot().requests.filter(func(r: Dictionary) -> bool: return r.kind == "landing" and not r.passed)
			if asked.is_empty():
				campaign.command("wait", {"days": 7})
				continue
			var answer := campaign.command("embark", {"request": asked[0].id})
			if not answer.ok: break
			var held: Array = campaign.snapshot().requests.filter(func(r: Dictionary) -> bool: return r.id == asked[0].id)
			if not held[0].aboard: return "they should be aboard in port"
			var sailing: Dictionary = campaign.command("sail", {"area": asked[0].area})
			if not sailing.ok: return "she should sail: " + str(sailing.reason)
			var world := SimWorld.create(asked[0].area, campaign.patrol_options())
			for i in 60: world.tick()
			for one: Array in Requests.page(world.snapshot()):
				if str(one[3]).contains("They are aboard"): return ""
			return "the page at sea should say they are aboard: %s" % [world.snapshot().requests]
	return "no landing was asked for in 29 campaigns"
