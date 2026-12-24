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


## Every kind the staff can ask for has its words, a name on the chart and a page, with what the rules really send.
func test_every_kind_can_be_shown() -> String:
	var shown := PackedStringArray()
	for kind: String in Requests.kinds():
		if not Requests.TITLES.has(kind) or not Requests.PLACES.has(kind): return "no words for " + kind
		if not HandbookPages.has(Requests.PAGES.get(kind, "")): return "no handbook page for " + kind
		for area: String in ["off_norway", "north_of_crete", "first_contact"]:
			var world := SimWorld.create(area, {"seed": 3, "requests": [{"id": "Q1", "kind": kind, "level": 5}]})
			for i in 30: world.tick()
			var page := Requests.page(world.snapshot())
			if page.is_empty(): continue
			if str(page[0][2]).length() < 20: return "%s came without a text" % kind
			for fact: String in page[0][3]:
				if fact.contains("%") or fact.contains("null") or not fact.ends_with("."): return "%s has a bad line: %s" % [kind, fact]
			shown.append(kind)
			if OS.has_environment("SHOW_REQUESTS"): print(kind, " | ", Requests.name_on_chart(world.snapshot().requests.list[0]), " | ", page[0])
			break
	var missing := Requests.kinds().filter(func(kind: String) -> bool: return kind not in shown)
	return "" if missing.is_empty() else "never asked for in three areas: " + ", ".join(PackedStringArray(missing))


## A request that follows from another names it, and the other boats are marked from the request alone.
func test_what_hangs_together() -> String:
	var words := Requests.follows_words({"kind": "survey", "dated": "1942-03-05"})
	if words != "Follows from “A beach to survey”, %s." % Units.date("1942-03-05"): return words
	if Requests.follows_words({}).contains("null"): return "an earlier request may have gone from the list"
	var at_sea := {"requests": {"list": [{"kind": "look"}, {"kind": "line", "friends": [{"name": "Umber", "x_m": 1.0, "y_m": 2.0}]}]}}
	return "" if Requests.friends(at_sea).size() == 1 and Requests.friends({}).is_empty() else "one other boat should be marked"


## A beach that has only been photographed still needs the canoe that night.
func test_a_survey_ends_with_the_soundings() -> String:
	var asked := {"kind": "survey", "result": "The beach was photographed."}
	var sea := {"requests": {"folboat": "aboard", "list": [asked]}}
	if Requests.is_over(asked) or Requests.folboat(sea) == "": return "the soundings are still to be taken"
	if Requests.is_over({"kind": "survey", "result": "The beach was sounded."}): return "the photographs are still to be taken"
	asked.result = "The beach was photographed and sounded."
	return "" if Requests.is_over(asked) and Requests.folboat(sea) == "" else "now it is finished"
