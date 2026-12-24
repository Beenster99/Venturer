class_name HandbookPages
extends RefCounted
## Reads the handbook's pages from help/content/*.txt and fills in figures from the simulation's data.
##
## A page starts with a line  @ id | section | Title | extra search words
## and holds blocks separated by blank lines:
##   # Heading      - bullet      1. step      | table | row |      > note
##   !figure name : caption        !facts boat   !facts ship:orsa   !facts weapon:mk8_2star
##   ~ page-id page-id             "See also" links
## Inside text: **bold**, *italic*, [[page-id|words]], {key:action},
##   {boat.test_depth_m|depth}  {ship:orsa.max_speed_kn|speed}  {weapon:mk8_2star.range_m|distance}

const SECTIONS := [
	["start", "First watch"], ["howto", "Step by step"], ["boat", "Your boat"], ["enemy", "Ships you will meet"], ["tactics", "Tactics"],
	["weapons", "Weapons"], ["stations", "Stations"], ["sea", "Navigation and dangers"], ["history", "True accounts"], ["words", "Words used aboard"],
]
static var about_boat := ""          ## Set while a page is about some other boat than the one we are in
static var _pages: Dictionary = {}   ## id -> {id, section, title, words, blocks, plain}
static var _order: PackedStringArray = []


static func all() -> PackedStringArray:
	_load()
	return _order


static func has(id: String) -> bool:
	_load()
	return _pages.has(id)


static func get_page(id: String) -> Dictionary:
	_load()
	return _pages.get(id, _pages.get("contents", {}))


static func title(id: String) -> String:
	return get_page(id).get("title", "")


static func in_section(section: String) -> Array:
	_load()
	return Array(_order).filter(func(id: String) -> bool: return _pages[id].section == section)


static func ship_name(id: String) -> String:
	return Library.data("ships", id).get("name", id.capitalize())


static func boat_id() -> String:
	if about_boat != "": return about_boat
	return Game.session.get("boat_id", UI.crew.options().get("boat_id", "t_class")) if UI.crew else "t_class"


## Page ids that fit the words, best first.
static func search(text: String) -> Array:
	_load()
	var terms := text.to_lower().split(" ", false)
	if terms.is_empty():
		return []
	var scored: Array = []
	for id in _order:
		var page: Dictionary = _pages[id]
		var score := 0.0
		for term in terms:
			var here := 0.0
			var name: String = page.title.to_lower()
			if name.begins_with(term): here += 12.0
			elif term in name: here += 8.0
			if term in page.words: here += 6.0
			here += minf(page.plain.count(term), 5)
			if here == 0.0:
				score = 0.0
				break
			score += here
		if score > 0.0:
			scored.append([score, id])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return scored.map(func(x: Array) -> String: return x[1])


## A line of the page around the first match, for search results.
static func excerpt(id: String, text: String) -> String:
	var plain: String = get_page(id).get("source", "")
	var at := plain.to_lower().find(text.to_lower().split(" ", false)[0]) if text.strip_edges() != "" else -1
	if at < 0:
		return ""
	var from := maxi(plain.rfind(".", at) + 1, at - 60)
	var bit := plain.substr(from, 96).strip_edges()
	return bit + ("…" if from + 96 < plain.length() else "")


static func _load() -> void:
	if not _pages.is_empty():
		return
	for file: String in ["start", "howto", "boat", "enemy", "tactics", "weapons", "stations", "sea", "history", "words"]:
		var path := Library.CONTENT + file + ".txt"
		if FileAccess.file_exists(path):
			_parse(FileAccess.get_file_as_string(path))
	# Every ship in the simulation's data has a page, written from that data.
	for id in Library.data_ids("ships"):
		if not _pages.has("ship-" + id):
			_add("ship-" + id, "enemy", ship_name(id), "ship enemy recognition", _ship_page(id))
	_pages["contents"] = {"id": "contents", "section": "", "title": "Contents", "words": "", "blocks": [], "plain": "", "source": ""}


static func _parse(text: String) -> void:
	var head := PackedStringArray()
	var body := PackedStringArray()
	for line in text.split("\n"):
		if line.begins_with("@ "):
			if not head.is_empty():
				_add(head[0], head[1], head[2], head[3] if head.size() > 3 else "", "\n".join(body))
			head = PackedStringArray(Array(line.substr(2).split("|")).map(func(p: String) -> String: return p.strip_edges()))
			body.clear()
		elif not head.is_empty():
			body.append(line)
	if not head.is_empty():
		_add(head[0], head[1], head[2], head[3] if head.size() > 3 else "", "\n".join(body))


static func _add(id: String, section: String, page_title: String, words: String, body: String) -> void:
	var blocks: Array = []
	for chunk in body.strip_edges().split("\n\n", false):
		chunk = chunk.strip_edges()
		if chunk != "":
			blocks.append(chunk)
	var strip := RegEx.create_from_string("(!figure [^\\n]*|!facts [^\\n]*|^~.*$|\\[\\[[^|\\]]*\\||\\]\\]|\\*|\\{[^}]*\\}|^[#>|-] ?)")
	strip.compile("(?m)" + strip.get_pattern())
	var source := strip.sub(body, "", true).replace("\n", " ")
	_pages[id] = {"id": id, "section": section, "title": page_title, "words": words.to_lower(), "blocks": blocks, "plain": source.to_lower(), "source": source}
	_order.append(id)


static func _ship_page(id: String) -> String:
	var ship := Library.data("ships", id)
	var out := "!figure ship:%s : %s\n\n!facts ship:%s\n\n" % [id, ship_name(id), id]
	out += "# How to know her\n\n%s\n\n%s\n\n" % [ship.get("looks", ""), ship.get("sounds", "")]
	out += "# How she %s\n\n%s\n\n" % ["hunts" if ship.has("hunt") else "behaves", ship.get("tactics", "")]
	out += "# %s\n\n" % ("Worth knowing" if ship.has("protected") else "Weak points")
	for point: String in ship.get("weak_points", []):
		out += "- %s\n" % point
	return out + "\n~ %s recognition" % ("others-at-sea" if ship.has("protected") else ("hunt" if ship.has("hunt") else "attack"))


# --- Filling in ---------------------------------------------------------------------------------

## Page text to RichTextLabel text, with figures, keys and links filled in.
static func markup(text: String) -> String:
	var out := text.replace("[[", "\u0001").replace("]]", "\u0002")
	out = _fill(out)
	out = RegEx.create_from_string("\\*\\*([^*]+)\\*\\*").sub(out, "[b]$1[/b]", true)
	out = RegEx.create_from_string("\\*([^*]+)\\*").sub(out, "[i]$1[/i]", true)
	var red := VTheme.colour("ink_red").to_html(false)
	return RegEx.create_from_string("\u0001([^|\u0002]+)\\|([^\u0002]+)\u0002").sub(out, "[color=#%s][url=$1]$2[/url][/color]" % red, true)


static func _fill(text: String) -> String:
	var out := Library.fill_keys(text)
	var token := RegEx.create_from_string("\\{([a-z_]+)(?::([a-z0-9_]+))?\\.([a-z0-9_.]+)(?:\\|([a-z]+))?\\}")
	for found in token.search_all(out):
		var record := {}
		match found.get_string(1):
			"boat": record = Library.boat(boat_id() if found.get_string(2) == "" else found.get_string(2))
			"ship": record = Library.data("ships", found.get_string(2))
			"weapon": record = Library.data("weapons", found.get_string(2))
		out = out.replace(found.get_string(), format(value_at(record, found.get_string(3)), found.get_string(4)))
	return out


static func value_at(record: Variant, path: String) -> Variant:
	var at: Variant = record
	for part: String in path.split("."):
		if at is Dictionary and at.has(part):
			at = at[part]
		elif at is Array and part.is_valid_int() and int(part) < at.size():
			at = at[int(part)]
		else:
			return null
	return at


static func format(v: Variant, kind: String) -> String:
	if v == null:
		return "not known"
	match kind:
		"depth": return Units.depth(v)
		"length": return Units.length(v)
		"distance": return Units.distance(v)
		"speed": return Units.speed(v)
		"time": return Units.duration(v)
		"hours": return Units.hours(v)
		"tonnes": return Units.thousands(roundi(v)) + " tons"
		"count": return str(v.size()) if v is Array else str(roundi(v))
	if v is float:
		return str(roundi(v)) if is_equal_approx(v, roundf(v)) else str(v)
	return str(v)


## [[label, value], ...] for a fact table.
static func facts(what: String) -> Array:
	var id := what.get_slice(":", 1)
	var out: Array = []
	if what == "boat":
		var b := Library.boat(boat_id())
		var tubes: Array = b.get("tubes", [])
		out = [
			["Length", Units.length(b.length_m)], ["Displacement", "%s tons surfaced, %s dived" % [Units.thousands(roundi(b.displacement_surfaced_t)), Units.thousands(roundi(b.displacement_submerged_t))]],
			["Speed", "%s surfaced, %s dived" % [Units.speed(b.speeds.surfaced.full), Units.speed(b.speeds.submerged.full)]],
			["Tested depth", Units.depth(b.test_depth_m)], ["Range", "%s miles at %s" % [Units.thousands(roundi(b.fuel_range_nm)), Units.speed(b.fuel_range_at_kn)]], ["Time to dive", "About %s" % Units.duration(b.dive_time_s)],
			["Torpedo tubes", _our_tubes(tubes)], ["Spare torpedoes", str(roundi(b.reloads))],
			["Deck gun", b.get("gun", {}).get("name", "None")], ["Crew", str(roundi(b.crew))],
		]
	elif what == "levels":
		var lines: Array = level_lines()
		for i in lines.size():
			out.append(["Level %d" % (i + 1), str(lines[i])])
	elif what.begins_with("ship:"):
		var s := Library.data("ships", id)
		var stranger: String = {"hospital": "Hospital ship", "neutral": "Neutral, not at war with us", "fishing": "Fishing boat, not a warship"}.get(s.get("protected", ""), "")
		out = [["Kind", stranger if stranger != "" else {"escort": "Escort, hunts submarines", "merchant": "Supply ship", "warship": "Warship", "submarine": "Submarine"}.get(s.get("type", ""), str(s.get("type", "")).capitalize())], ["Nationality", s.nationality],
			["Length", Units.length(s.length_m)], ["Displacement", format(s.displacement_t, "tonnes")], ["Top speed", Units.speed(s.max_speed_kn)], ["Draught", Units.depth(s.draught_m)],
			["Mast height", Units.length(s.mast_height_m)], ["Tonnage", "%s GRT" % Units.thousands(roundi(s.get("grt", 0))) if s.get("grt", 0) > 0 else ""],
			["Main guns", _main_guns(s)], ["Lighter guns" if _main_guns(s) != "" else "Guns", _gun_words(s)], ["Torpedo tubes", _tube_words(s)], ["Depth charges", "About %d, %d at a time" % [s.weapons.charges.count, s.weapons.charges.pattern] if s.get("weapons", {}).has("charges") else ""],
			["In service from", _year(s.in_service_from)], ["Ships", ", ".join(s.ships) if s.ships.size() > 1 else ""]]
	elif what.begins_with("weapon:"):
		var w := Library.data("weapons", id)
		out = [["Speed", Units.speed(w.speed_kn) if w.has("speed_kn") else ""], ["Range", Units.distance(w.range_m) if w.has("range_m") else ""],
			["Best inside", Units.distance(w.effective_m) if w.has("effective_m") else ""], ["Warhead", "%d kg" % w.warhead_kg if w.has("warhead_kg") else ""],
			["Safe until", "%s from the tube" % Units.distance(w.arming_run_m) if w.has("arming_run_m") else ""],
			["Rounds a minute", str(roundi(w.rate_per_min)) if w.has("rate_per_min") else ""], ["Charge", "%d kg" % w.charge_kg if w.has("charge_kg") else ""],
			["Depth settings", ", ".join(Array(w.settings_m).map(func(m: float) -> String: return Units.depth(m))) if w.has("settings_m") else ""]]
	return out.filter(func(f: Array) -> bool: return f[1] != "")


## What is new at each level of the flotilla's opinion, as the rules have it.
static func level_lines() -> Array:
	var levels: Variant = Library.data("sea", "requests").get("levels", [])
	return levels.values() if levels is Dictionary else levels if levels is Array else []


## The big guns of a large warship. She keeps them for other ships, so the simulation never fires them at us.
static func _main_guns(ship: Dictionary) -> String:
	var guns: Dictionary = ship.get("weapons", {}).get("main_battery", {})
	return "%d × %s" % [guns.count, guns.name] if not guns.is_empty() else ""


static func _our_tubes(tubes: Array) -> String:
	var count := func(kind: String, facing: String) -> int:
		return tubes.filter(func(t: Dictionary) -> bool: return t.kind == kind and t.get("facing", "bow") == facing).size()
	var parts := PackedStringArray()
	for sort: Array in [["internal", "bow", "%d in the bow"], ["external", "bow", "%d outside, firing ahead"], ["internal", "stern", "%d in the stern"], ["external", "stern", "%d outside, firing astern"]]:
		var n: int = count.call(sort[0], sort[1])
		if n > 0: parts.append(sort[2] % n)
	return ", ".join(parts)


static func _tube_words(ship: Dictionary) -> String:
	var tubes: Dictionary = ship.get("weapons", {}).get("torpedoes", {})
	if not tubes.has("bow_tubes"):
		return ""
	return "%d in the bow, %d in the stern" % [tubes.bow_tubes, tubes.get("stern_tubes", 0)]


static func _gun_words(s: Dictionary) -> String:
	var gun: Dictionary = s.get("weapons", {}).get("gun", {})
	if gun.is_empty(): return ""
	return "%s%s, to %s" % ["%d × " % gun.count if gun.count > 1 else "", gun.name, Units.distance(gun.range_m)]


static func _year(text: String) -> String:
	var parts := text.split("-")
	return Units.date(text + "-01").substr(2) if parts.size() == 2 else text
