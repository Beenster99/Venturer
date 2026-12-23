extends RefCounted
## Every page must be reachable, every link must lead somewhere and every figure must be filled in.


func test_pages_used_by_the_game_exist() -> String:
	var wanted: Array = ControlGuide.STATION_PAGES.values()
	for control: Array in ControlGuide.CONTROLS.values():
		wanted.append(control[3])
	for id: String in ["battery_low", "air_foul", "too_deep", "shallow", "noisy", "trim_heavy", "trim_light", "hp_air_low", "periscope_exposed", "solution_stale"]:
		wanted.append(ControlGuide.warning(id, {}).page)
	for id: String in wanted:
		if not HandbookPages.has(id):
			return "no page called " + id
	return ""


func test_links_and_figures() -> String:
	var link := RegEx.create_from_string("\\[\\[([^|\\]]+)\\|")
	for id in HandbookPages.all():
		for block: String in HandbookPages.get_page(id).blocks:
			for found in link.search_all(block):
				if not HandbookPages.has(found.get_string(1)):
					return "%s links to missing page %s" % [id, found.get_string(1)]
			if block.begins_with("~ "):
				for other in block.substr(2).split(" ", false):
					if not HandbookPages.has(other):
						return "%s: see also missing page %s" % [id, other]
			if block.begins_with("!facts") or block.begins_with("!figure"):
				continue
			var shown := HandbookPages.markup(block)
			for bad: String in ["{", "}", "not known", "<null>"]:
				if bad in shown:
					return "%s shows %s in: %s" % [id, bad, shown.left(160)]
	return ""


func test_fact_tables() -> String:
	for id in HandbookPages.all():
		for block: String in HandbookPages.get_page(id).blocks:
			if block.begins_with("!facts "):
				var rows := HandbookPages.facts(block.substr(7).strip_edges())
				if rows.size() < 2:
					return "%s has a thin table" % id
	return ""


func test_search() -> String:
	for pair: Array in [["cavitation", "boat-noise"], ["depth charge", "depth-charges"], ["u-864", "venturer-u864"], ["orsa", "ship-orsa"], ["reload", "torpedoes"]]:
		if not pair[1] in HandbookPages.search(pair[0]).slice(0, 4):
			return "searching for “%s” gives %s" % [pair[0], HandbookPages.search(pair[0]).slice(0, 4)]
	return "" if HandbookPages.search("zzxqy").is_empty() else "nonsense finds pages"


func test_tips() -> String:
	for tip: String in Library.tips():
		if "{" in Library.fill_keys(tip):
			return tip
	return ""
