class_name SimIntelligence
extends SimObject
## What the enemy means to do, which nobody sees, and what the staff is told about it, which is not always right.
##
## `plans` are real sailings beyond the everyday traffic: a large convoy, a warship on passage, a U-boat. Each passes one
## area on one day. `reports` are made from plans, or from nothing. A wrong report reads just like a right one: only its
## grade and its source hint at how far to trust it.

const PLAN_CHANCE := 0.06       ## each day, for each area
const FALSE_CHANCE := 0.018
const KEEP_DAYS := 21           ## how long a report stays on file after its dates have passed
const WHAT := {
	"convoy": "a large convoy",
	"warship": "a large warship with destroyers",
	"submarine": "a U-boat on passage",
}

var plans: Array = []           ## {id, area, kind, day, hour, lane, column, screen, speed_kn, told}
var reports: Array = []         ## as in SimCampaign.snapshot, with `kind` and `days` [first, last] besides
var next_id := 1


func new_day(c: SimCampaign) -> void:
	for area: String in c.area_ids():
		var data := SimData.scenario(area)
		var date := c.date_on(c.day + 10)
		if date < data.dates[0] or date > data.dates[1]:
			continue
		if c.rng.randf() < PLAN_CHANCE:
			_plan(c, area, SimTraffic.on_date(data, date))
		if c.rng.randf() < FALSE_CHANCE:
			var kind := _kind(c, _ships_of(SimTraffic.on_date(data, date)))
			_report(c, area, kind, c.day + c.rng.randi_range(3, 12), false)
	for p: Dictionary in plans:
		if p.told < 2 and p.day > c.day + 1 and c.rng.randf() < 0.13:
			p.told += 1
			_hear_of(c, p)
	plans = plans.filter(func(p: Dictionary) -> bool: return p.day > c.day - 5)
	reports = reports.filter(func(r: Dictionary) -> bool: return r.days[1] > c.day - KEEP_DAYS)


## The ships that work an area at that time, by what they are.
func _ships_of(data: Dictionary) -> Dictionary:
	var found := {"merchant": [], "escort": [], "warship": [], "submarine": []}
	for group: Array in [data.ships] + data.traffic.map(func(s: Dictionary) -> Array: return s.ships):
		for s: Dictionary in group:
			var type: String = SimData.ship(s.ship).type
			if not s.ship in found[type]:
				found[type].append(s.ship)
	return found


func _kind(c: SimCampaign, ships: Dictionary) -> String:
	var luck := c.rng.randf()
	if luck < 0.3 and not ships.warship.is_empty():
		return "warship"
	return "submarine" if luck > 0.8 and not ships.submarine.is_empty() else "convoy"


func _plan(c: SimCampaign, area: String, data: Dictionary) -> void:
	var ships := _ships_of(data)
	var kind := _kind(c, ships)
	var lanes: Array = data.lanes.keys()
	var p := {"id": next_id, "area": area, "kind": kind, "day": c.day + c.rng.randi_range(6, 16), "hour": c.rng.randf_range(0.0, 24.0),
		"lane": lanes[c.rng.randi() % lanes.size()], "column": [], "screen": [], "speed_kn": [8, 11], "told": 0}
	next_id += 1
	var hunters: Array = ships.escort.filter(func(id: String) -> bool: return (id == "z_1936a") == (kind == "warship"))
	match kind:
		"warship":
			p.column = [[_which_warship(c, ships.warship), 1]]
			p.speed_kn = [17, 23]
		"submarine":
			p.column = [[ships.submarine[0], 1]]
			p.speed_kn = [10, 12]
		_:
			for i in c.rng.randi_range(2, 4):
				p.column.append([ships.merchant[c.rng.randi() % ships.merchant.size()], 1])
	if kind != "submarine" and not hunters.is_empty():
		for i in 2 if kind == "warship" else mini(3, 1 + int(p.column.size() / 2.0) + int(c.date() > "1942")):
			p.screen.append([hunters[c.rng.randi() % hunters.size()], 1])
	plans.append(p)


## The greatest ships come out least.
func _which_warship(c: SimCampaign, ids: Array) -> String:
	var all := 0.0
	for id: String in ids:
		all += SimData.ship(id).commonness
	var pick := c.rng.randf() * all
	for id: String in ids:
		pick -= SimData.ship(id).commonness
		if pick <= 0.0:
			return id
	return ids.back()


## Somebody noticed. They may have the days wrong, or even the place.
func _hear_of(c: SimCampaign, p: Dictionary) -> void:
	var area: String = p.area
	var day: int = p.day
	var luck := c.rng.randf()
	if luck < 0.07:
		var others: Array = c.area_ids().filter(func(id: String) -> bool: return id != p.area and c.theatre_of(id) == c.theatre_of(p.area) and c.closed_reason(id, c.date_on(p.day)) == "")
		if not others.is_empty():
			area = others[c.rng.randi() % others.size()]
	elif luck < 0.2:
		day += (1 if c.rng.randf() < 0.5 else -1) * c.rng.randi_range(2, 4)
	_report(c, area, p.kind, maxi(day, c.day + 1), area == p.area and day == p.day)


func _report(c: SimCampaign, area: String, kind: String, day: int, right: bool) -> void:
	var sources := SimData.record("campaign", "sources")
	var weights := {}
	var total := 0.0
	for id: String in sources:
		var s: Dictionary = sources[id]
		if s.get("theatre", c.theatre_of(area)) == c.theatre_of(area):
			weights[id] = s.often * (s.right if right else 1.0 - s.right)
			total += weights[id]
	var pick := c.rng.randf() * total
	var chosen := ""
	for id: String in weights:
		chosen = id
		pick -= weights[id]
		if pick <= 0.0:
			break
	var source: Dictionary = sources[chosen]
	# How well it fits what else is known: a fair judgement, not a certain one.
	var figure := clampi(roundi(c.rng.randfn(1.9 if right else 2.9, 0.8)), 1, 4)
	var wide := 1 if source.letter == "A" else c.rng.randi_range(1, 3)
	var early := c.rng.randi_range(0, wide)
	var days := [maxi(c.day, day - early), day - early + wide]
	var name: String = SimData.scenario(area).title
	var id := "R%d" % next_id
	next_id += 1
	var report := {"id": id, "area": area, "kind": kind, "dated": c.date(), "source": source.name, "grade": source.letter + str(figure), "days": days,
		"window": [c.date_on(days[0]), c.date_on(days[1])], "checked": null,
		"text": "%s %s, due in the patrol area “%s” %s." % [source.opening, WHAT[kind], name, _between(c, days)]}
	reports.append(report)
	c.raise("report_received", "notice", report.text, {"report": id, "area": area, "theatre": c.theatre_of(area)})


func _between(c: SimCampaign, days: Array) -> String:
	var a := c.date_words(days[0])
	var b := c.date_words(days[1])
	return "on %s" % a if a == b else "between %s and %s" % [a, b]


## The planned sailings a boat could meet from that day on, for SimWorld. Hours count from the start of the patrol.
func sailings(c: SimCampaign, area: String, day: int, start_hour: float) -> Array:
	var data := SimData.scenario(area)
	var list: Array = []
	for p: Dictionary in plans:
		var hours: float = (p.day - day) * 24.0 + p.hour - start_hour
		if p.area == area and hours > 0.3:
			list.append({"first_h": hours, "every_h": 1.0e6, "ships": SimTraffic.convoy(data, p, "planned %d" % p.id, SimTraffic.BEYOND_THE_HORIZON)})
	return list


## What the crew itself saw there settles what it thinks of the reports, whether or not it was the same ship.
func check(area: String, first_day: int, last_day: int, seen: Dictionary) -> Array:
	var checked: Array = []
	for r: Dictionary in reports:
		if r.area == area and r.days[0] <= last_day and r.days[1] >= first_day:
			var met: bool = {"convoy": seen.merchant >= 2, "warship": seen.warship >= 1, "submarine": seen.submarine >= 1}[r.kind]
			if met or (first_day <= r.days[0] and last_day >= r.days[1]) or r.checked == null:
				r.checked = "borne_out" if met else "not_seen"
			checked.append({"id": r.id, "checked": r.checked})
	return checked


func snapshot(c: SimCampaign) -> Array:
	var list := reports.map(func(r: Dictionary) -> Dictionary:
		var view := r.duplicate(true)
		view.erase("days")
		view.age_days = c.day - c.day_of(r.dated)
		view.passed = r.days[1] < c.day
		return view)
	list.reverse()
	return list
