extends RefCounted
## The campaign's save and the words its pages use. The rules themselves are tested by the simulation.


func _and_tidy(check: Callable) -> String:
	var wrong: String = check.call()
	for id in ["test-campaign", "test-campaign-sea"]:
		PatrolStore.remove(id)
	return wrong


func test_campaign_is_kept_with_its_patrol() -> String:
	return _and_tidy(func() -> String:
		var campaign: Dictionary = SimCampaign.create({"seed": 3}).save_state()
		var about := {"id": "test-campaign", "campaign": true, "saved_at": 1.0}
		PatrolStore.write({"campaign": campaign}, about)
		if not PatrolStore.readable("test-campaign"): return "a campaign in port should open"
		about.id = "test-campaign-sea"
		PatrolStore.write({"campaign": campaign, "state": SimWorld.create("first_contact", {"seed": 5}).save_state()}, about)
		if not PatrolStore.readable("test-campaign-sea"): return "a campaign at sea should open"
		PatrolStore.write({"campaign": campaign, "state": {"format": -1}}, about)
		if PatrolStore.readable("test-campaign-sea"): return "a campaign whose patrol cannot be read should say so"
		return "")


func test_campaign_is_never_cleared_away() -> String:
	return _and_tidy(func() -> String:
		PatrolStore.write({"campaign": {}}, {"id": "test-campaign", "campaign": true, "saved_at": 1.0})
		var ids := range(PatrolStore.KEEP + 2).map(func(i: int) -> String: return "test-many-%d" % i)
		for i in ids.size():
			PatrolStore.write({"state": {}}, {"id": ids[i], "saved_at": 5.0e9 + i})
		var kept := PatrolStore.list().map(func(a: Dictionary) -> String: return a.id)
		for id: String in ids: PatrolStore.remove(id)
		if "test-many-0" in kept: return "old single patrols should make way"
		return "" if "test-campaign" in kept else "the campaign was deleted to make room")


func test_every_grade_has_words() -> String:
	for source in "ABCD":
		for worth in "1234":
			var words := CampaignKeeper.grade_words(source + worth)
			if "unknown" in words or "not judged" in words: return "no words for %s%s" % [source, worth]
	return "" if "doubtful" in CampaignKeeper.grade_words("A4") else "a doubtful report should say so"


func test_news_has_its_own_day() -> String:
	var seen := {"date": "1941-03-09", "day": 7}
	return "" if CampaignKeeper.day_date(seen, 3) == "1941-03-05" else "wrong date %s" % CampaignKeeper.day_date(seen, 3)


## The debug menu's level opens everything standing can open, and the campaign remembers that it was used.
func test_debug_level_opens_what_standing_opens() -> String:
	if not SimCampaign.COMMANDS.has("debug_level"): return ""      # The rules do not have it yet
	var campaign := SimCampaign.create({"seed": 4, "date": "1943-03-01", "theatre": "norway"})
	var answer: Dictionary = campaign.command("debug_level", {"level": 1.0})
	if not answer.ok: return "it was refused: " + str(answer.reason)
	var seen: Dictionary = SimCampaign.from_save(campaign.save_state()).snapshot()
	if not seen.get("debugged", false): return "the save should remember it"
	for refit: Dictionary in seen.refits:
		if str(refit.reason).contains("more to show"): return "%s is still kept back" % refit.name
	for boat: Dictionary in seen.boats:
		if boat.state == "not_yet" and str(boat.reason).contains("standing"): return "%s is still kept back: %s" % [boat.name, boat.reason]
	for job: String in SimCampaign.JOBS:
		if seen.crew[job] < 0.99: return "%s is only %.2f" % [job, seen.crew[job]]
	return ""
