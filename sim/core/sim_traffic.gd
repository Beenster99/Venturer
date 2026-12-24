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


## Some days the coast is busy and on others hardly anything sails, and only luck puts a convoy near a boat that has
## just arrived. The scenario's own times are the busy end of it.
static func uneven(then: Dictionary, date: String, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, date, "traffic"])
	var slack := rng.randf_range(0.6, 1.6)
	for sailing: Dictionary in then.traffic:
		for key: String in ["first_h", "every_h"]:
			sailing[key] = sailing[key].map(func(h: float) -> float: return h * slack) if sailing[key] is Array else sailing[key] * slack
	for s: Dictionary in then.ships:
		if s.has("pass_m") and not s.has("near") and rng.randf() > 0.6:
			s.chance = 0.0


## The rest of what uses the sea: fishermen, small ships alone, those we may not touch, and a U-boat going home.
## The same patrol always meets the same ones. Returns {ships, traffic} to add to the scenario's own.
static func strays(data: Dictionary, area: String, date: String, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, date, "strays"])
	var found := {"ships": [], "traffic": []}
	var lanes: Array = data.get("lanes", {}).values()
	for e: Dictionary in SimData.record("sea", "encounters").strays:
		if e.has("areas") and not area in e.areas or date < e.get("from", "") or not SimSensors.serves(SimData.ship(e.ship), data.area.theatre, date.left(7)):
			continue
		var many := rng.randi_range(int(e.count[0]), int(e.count[1]))
		var lane: Dictionary = lanes[rng.randi() % lanes.size()].duplicate(true)
		var way: Dictionary = _way_of(e.how, data, lane, rng)
		var list: Array = []
		for i in many:
			var one := {"id": "%s %d" % [e.id, i + 1], "ship": e.ship, "zigzag": false}
			if i == 0:
				one.merge(way)
				one.chance = e.chance
			else:
				one.merge({"near": "%s 1" % e.id, "bearing_deg": [0, 360], "range_m": [300, 1400], "course_deg": [0, 360]})
			if e.how == "loiter":
				one.loiter = true
			if e.get("homeward", false):
				one.homeward = true
			list.append(one)
		if e.has("screen"):
			list.append({"id": "%s escort" % e.id, "ship": e.screen[0], "chance": e.screen[1], "near": "%s 1" % e.id, "ward": "%s 1" % e.id, "bearing_deg": [-40, 40], "range_m": [900, 1500]})
		if e.how == "loiter":
			found.ships.append_array(list)
		else:
			found.traffic.append({"first_h": e.first_h, "every_h": e.every_h, "ships": list})
	return found


static func _way_of(how: String, data: Dictionary, lane: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var shore: Variant = data.get("seabed", {}).get("coast", {}).get("bearing_deg")
	var far: Array = BEYOND_THE_HORIZON
	match how:
		"loiter":
			var towards: Array = [0, 360] if shore == null else [shore - 80.0, shore + 80.0]
			return {"bearing_deg": towards, "range_m": [5000, 13000], "course_deg": [0, 360], "speed_kn": [1, 3]}
		"cross":
			# Along the coast where there is one, never out of the land or into it.
			var from: Array = [0, 360]
			if shore != null:
				var along: float = shore + (90.0 if rng.randf() < 0.5 else -90.0)
				from = [along - 12.0, along + 12.0]
			return {"bearing_deg": from, "pass_m": [-6000, 6000], "bend_deg": [-15, 15] if shore == null else [-6, 6], "range_m": far}
		"coast":
			lane.range_m = far
			if shore == null:
				lane.pass_m = [-9000, 9000]
				return lane
			# Inshore of the big ships. A positive pass_m lies to the right of the line towards the middle.
			var middle := deg_to_rad((lane.bearing_deg[0] + lane.bearing_deg[1]) * 0.5 + 270.0)
			var right := Vector2(sin(middle), cos(middle))
			var side := 1.0 if right.dot(Vector2(sin(deg_to_rad(shore)), cos(deg_to_rad(shore)))) > 0.0 else -1.0
			var out := rng.randf_range(4500.0, 8000.0) * side
			lane.pass_m = [out - 500.0, out + 500.0]
			return lane
	lane.range_m = far
	return lane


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
