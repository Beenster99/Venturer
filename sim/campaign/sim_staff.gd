class_name SimStaff
extends RefCounted
## What the staff would like done if a boat is going that way. Works on SimCampaign.requests, a list of plain
## dictionaries: {id, kind, area, dated, source, text, days [first, last], people, aboard, result, level, ship}.
## What is asked depends on what the crew has shown it can do: see `level` in data/sea/requests.json.
## Nobody has to answer one. It lapses by itself, and nothing is said about it.

const NEW_CHANCE := 0.03         ## each day, for each area
const KEEP_DAYS := 14


static func new_day(c: SimCampaign) -> void:
	# Its own luck, so that asking for more or less leaves the rest of the war as it was.
	var rng := RandomNumberGenerator.new()
	for area: String in c.area_ids():
		rng.seed = hash([c.seed_value, c.day, area, "staff"])
		var open := c.requests.filter(func(r: Dictionary) -> bool: return r.area == area and r.result == null and r.days[1] >= c.day)
		# Crews that can be trusted with it may have two things to weigh against each other in one place.
		if rng.randf() > NEW_CHANCE or open.size() > int(c.level() >= 4):
			continue
		var kinds: Array = []
		for kind: String in SimRequests.KINDS:
			if kind == "uboat" or int(SimErrands.table()[kind].level) > c.level() or open.any(func(r: Dictionary) -> bool: return r.kind == kind or {r.kind: true, kind: true}.has_all(["look", "harbour"])):
				continue
			for i in 1 + int(SimErrands.table()[kind].level):  # the harder ones more often, once they are asked at all
				kinds.append(kind)
		var kind: String = kinds[rng.randi() % kinds.size()]
		var first := c.day + rng.randi_range(3, 8)
		var span: Array = SimErrands.table()[kind].get("days", [8 - c.level(), 18 - 2 * c.level()])
		var last := first + rng.randi_range(int(span[0]), int(span[1]))
		var data := SimData.scenario(area)
		if [first, last].any(func(d: int) -> bool: return c.closed_reason(area, c.date_on(d)) != "" or not SimRequests.possible(kind, data, c.date_on(d))):
			continue
		_ask(c, area, kind, [first, last], {"people": rng.randi_range(1, 3), "level": rng.randi_range(maxi(int(SimErrands.table()[kind].level), c.level() - 1), c.level()), "luck": rng.randi() % 1000})
	# The tracking room works from the same signals as everybody else, and is sometimes wrong as well.
	for p: Dictionary in c.intelligence.plans:
		rng.seed = hash([c.seed_value, p.id, "tracking"])
		if p.kind == "submarine" and p.day - c.day == 5 and rng.randf() < 0.6:
			var out := 0 if rng.randf() < 0.75 else rng.randi_range(2, 3)
			_ask(c, p.area, "uboat", [p.day + out - 1, p.day + out + 1], {"level": c.level()})
	c.requests = c.requests.filter(func(r: Dictionary) -> bool: return r.aboard or r.days[1] > c.day - KEEP_DAYS)


static func _ask(c: SimCampaign, area: String, kind: String, days: Array, more: Dictionary) -> void:
	var name: String = SimData.scenario(area).title
	var when := "between %s and %s" % [c.date_words(days[0]), c.date_words(days[1])]
	var people: int = more.get("people", 0)
	var ship := ""
	if kind in ["ship", "report", "harbour"]:
		var on: String = c.date_on(days[1]).left(7)
		var wanted := SimErrands.serving("merchant" if kind == "ship" else "warship", c.theatre_of(area), on).filter(func(id: String) -> bool: return SimData.ship(id).worth > 20.0)
		if not wanted.is_empty():
			ship = wanted[int(more.get("luck", 0)) % wanted.size()]
	var her := SimErrands.capital(SimErrands.the(SimData.ship(ship))) if ship != "" else "A loaded supply ship"
	var text: String = {
		"landing": "%s to be put ashore by night in the patrol area “%s”, %s. They can be aboard an hour after they are sent for." % [["One agent is", "Two agents are", "Three agents are"][clampi(people - 1, 0, 2)], name, when],
		"fetch": "Some of our people hope to be on a beach in the patrol area “%s”, %s, waiting for a boat to bring them off." % [name, when],
		"look": "We have no photograph of an anchorage in the patrol area “%s”. Anything seen there %s would help." % [name, when],
		"uboat": "A U-boat is expected to pass through the patrol area “%s” %s. We would be glad if she did not arrive." % [name, when],
		"rescue": "One of our bombers is down in the sea in the patrol area “%s”, and her crew may be in a dinghy. After %s there will be little hope for them." % [name, c.date_words(days[1])],
		"ship": "%s is expected to pass through the patrol area “%s” %s. Her cargo matters more than most, and we want her stopped." % [her, name, when],
		"shell": "Something on the shore of the patrol area “%s” is worth the attention of a gun, %s. A chart will be sent to you there." % [name, when],
		"beacon": "A raiding force will close the coast in the patrol area “%s” on one night %s. It needs a boat in the right place, showing a light at the right time." % [name, when],
		"survey": "An army may need to know a beach in the patrol area “%s”. We should like it photographed by day and sounded by night, %s. The man with the lead line can be aboard an hour after he is sent for." % [name, when],
		"raid": "Two men with charges are to be landed behind a railway bridge in the patrol area “%s”, %s, and brought back again. They can be aboard an hour after they are sent for." % [name, when],
		"report": "%s may come out through the patrol area “%s” %s. The fleet has to know if she does. Report her first, and do as you like about her afterwards." % [her, name, when],
		"harbour": "%s has been lying at anchor in the patrol area “%s”, and may still be there %s. It is narrow water and may well be watched. We would give a great deal to be rid of her." % [her, name, when],
	}[kind]
	var r := {"id": "Q%d" % c.next_request, "kind": kind, "area": area, "dated": c.date(), "source": SimErrands.table()[kind].source, "text": text, "days": days, "people": people, "aboard": false, "result": null, "level": int(more.get("level", 1)), "ship": ship}
	c.next_request += 1
	c.requests.append(r)
	c.raise("request_received", "notice", text, {"request": r.id, "area": area, "theatre": c.theatre_of(area)})


## For testing: that kind of request at once, whoever the crew are. Returns why not, or "".
static func ask_now(c: SimCampaign, kind: String, area: String) -> String:
	if not kind in SimRequests.KINDS:
		return "There is no such request."
	for id: String in c.area_ids():
		var arrives: int = c.day + c.passage_days(id)
		if (area == "" or area == id) and c.theatre_of(id) == c.theatre and c.closed_reason(id, c.date_on(arrives)) == "" and SimRequests.possible(kind, SimData.scenario(id), c.date_on(arrives)):
			_ask(c, id, kind, [c.day, c.day + 21], {"people": 2, "level": c.level()})
			return ""
	return "That cannot be asked there at this time of year."


static func find(c: SimCampaign, id: String) -> Dictionary:
	for r: Dictionary in c.requests:
		if r.id == id:
			return r
	return {}


static func party(c: SimCampaign) -> Dictionary:
	for r: Dictionary in c.requests:
		if r.aboard:
			return r
	return {}


## Takes the people aboard. Returns why not, or "".
static func embark(c: SimCampaign, id: String) -> String:
	var r := find(c, id)
	if r.is_empty() or not SimErrands.table()[r.kind].get("passengers", false) or r.result != null:
		return "Nobody is waiting to be taken aboard for that."
	if c.boat().is_empty():
		return "We have no boat."
	if r.days[1] < c.day:
		return "It is too late for that now."
	if c.theatre_of(r.area) != c.theatre:
		return "They are waiting in the other theatre."
	var now := party(c)
	if not now.is_empty():
		return "They are aboard already." if now == r else "There is no room for a second party."
	r.aboard = true
	return ""


## What the boat has been asked to do where she is going, for SimWorld.
static func for_patrol(c: SimCampaign) -> Array:
	var asked: Array = []
	var start: PackedStringArray = SimData.scenario(c.patrol.area).time.split(":")
	for r: Dictionary in c.requests:
		var in_time: bool = r.days[1] >= c.patrol.arrived_day and r.days[0] <= c.patrol.arrived_day + 1
		if r.area != c.patrol.area or r.result != null or (not r.aboard if SimErrands.table()[r.kind].get("passengers", false) else not in_time):
			continue
		if r.kind == "uboat":
			# The tracking room sends its latest guess at the hour. Her sailing itself is among the enemy's plans.
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([c.seed_value, r.id])
			var due := rng.randf_range(2.0, 9.0)
			var lane := ""
			for p: Dictionary in c.intelligence.plans:
				var hours: float = (p.day - c.patrol.arrived_day) * 24.0 + p.hour - int(start[0]) - int(start[1]) / 60.0
				if p.kind == "submarine" and p.area == r.area and hours > 0.3 and hours < 30.0:
					due = hours + 1.2
					lane = p.lane
			asked.append({"id": r.id, "kind": "uboat", "due_h": due, "lane": lane, "real": false})
		else:
			asked.append({"id": r.id, "kind": r.kind, "people": r.people, "in_time": in_time, "level": r.get("level", 1), "ship": r.get("ship", "")})
	return asked


## What came of them. Returns [{id, result}] for those that something came of.
static func come_home(c: SimCampaign, world: SimWorld, lost: bool) -> Array:
	var done: Array = []
	for r: Dictionary in c.requests:
		var at_sea := world.requests.request(r.id)
		if not at_sea.is_empty() and at_sea.result != null:
			r.result = at_sea.result
			done.append({"id": r.id, "result": r.result})
		if r.aboard:
			r.aboard = not lost and r.result == null and not world.requests.party.is_empty() if not at_sea.is_empty() else not lost
	return done


static func snapshot(c: SimCampaign) -> Array:
	var list := c.requests.map(func(r: Dictionary) -> Dictionary:
		return {"id": r.id, "kind": r.kind, "area": r.area, "dated": r.dated, "source": r.source, "text": r.text, "window": [c.date_on(r.days[0]), c.date_on(r.days[1])],
			"passed": r.days[1] < c.day, "aboard": r.aboard, "people": r.people, "result": r.result, "level": r.get("level", 1), "passengers": SimErrands.table()[r.kind].get("passengers", false)})
	list.reverse()
	return list
