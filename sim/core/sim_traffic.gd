class_name SimTraffic
extends RefCounted
## What sails through a patrol area on a given date. A scenario's `years` lists periods, each with its own sailings,
## patrols, aircraft and what the staff knows. A period without `sailings` keeps the scenario's own ships.
##
##   lanes      name -> {bearing_deg, pass_m, bend_deg}: where ships come in from and how they go by
##   sailings   [{lane, column: [[ship, chance]], screen: [[ship, chance]], speed_kn, first_h, every_h, start}]
##   patrols    [[ship, chance]] on the scenario's `beat` {bearing_deg, course_deg, beat_m}

const BEYOND_THE_HORIZON := [25000, 29000]
const IN_REACH := [13000, 18000]
## Where the escorts go round the ship they guard.
const STATIONS := [[-40, 40], [110, 250], [50, 100], [260, 310], [150, 210]]


static func period(data: Dictionary, date: String) -> Dictionary:
	for p: Dictionary in data.get("years", []):
		if date >= p.from and date <= p.to:
			return p
	return {}


## The scenario as it was on that date, ready for SimWorld.
static func on_date(data: Dictionary, date: String) -> Dictionary:
	var then := data.duplicate(true)
	var p := period(data, date)
	if p.is_empty():
		return then
	if p.has("brief"):
		then.brief = p.brief
	then.skill = p.get("skill", 1.0)
	if p.has("sailings"):
		_from_period(then, p)
	then.ships = _serving(then, then.ships, date)
	for sailing: Dictionary in then.traffic:
		sailing.ships = _serving(then, sailing.ships, date)
	then.traffic = then.traffic.filter(func(s: Dictionary) -> bool: return not s.ships.is_empty())
	return then


## Only ships that were in those waters that month.
static func _serving(data: Dictionary, ships: Array, date: String) -> Array:
	return ships.filter(func(s: Dictionary) -> bool: return SimSensors.serves(SimData.ship(s.ship), data.get("area", {}).get("theatre", ""), date.left(7)))


static func _from_period(then: Dictionary, p: Dictionary) -> void:
	then.ships = []
	then.traffic = []
	then.aircraft = p.get("aircraft", {})
	for i: int in p.sailings.size():
		var sailing: Dictionary = p.sailings[i]
		var name: String = "%s %s" % [sailing.lane, String.chr(97 + i)]
		if sailing.get("start", false):
			then.ships.append_array(convoy(then, sailing, name + " first", IN_REACH))
		then.traffic.append({"first_h": sailing.first_h, "every_h": sailing.every_h, "ships": convoy(then, sailing, name, BEYOND_THE_HORIZON)})
	for i: int in p.get("patrols", []).size():
		var one: Array = p.patrols[i]
		then.ships.append({"id": "patrol %d" % (i + 1), "ship": one[0], "chance": one[1]}.merged(then.beat))


static func convoy(data: Dictionary, sailing: Dictionary, name: String, range_m: Array) -> Array:
	var list: Array = []
	var lane: Dictionary = data.lanes[sailing.lane]
	var leader := name + " 1"
	for i: int in sailing.column.size():
		var one: Array = sailing.column[i]
		if i == 0:
			list.append({"id": leader, "ship": one[0], "chance": one[1], "range_m": range_m, "speed_kn": sailing.speed_kn}.merged(lane))
		else:
			list.append({"id": "%s %d" % [name, i + 1], "ship": one[0], "chance": one[1], "near": leader, "bearing_deg": [165, 195], "range_m": [900 * i, 900 * i + 400], "speed_kn": sailing.speed_kn})
	for i: int in sailing.get("screen", []).size():
		var one: Array = sailing.screen[i]
		list.append({"id": "%s escort %d" % [name, i + 1], "ship": one[0], "chance": one[1], "near": leader, "ward": leader, "bearing_deg": STATIONS[i], "range_m": [1100, 1700]})
	return list
