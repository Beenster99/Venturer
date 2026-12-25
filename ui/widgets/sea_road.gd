class_name SeaRoad
extends RefCounted
## A voyage that the calendar passes over: from where to where, by which water, from which day to which.
## The points and roads are in help/content/sea_roads.json. It is only for drawing. How long a voyage takes is the rules' business.

const MILES_A_DAY := 170.0
const DAY_S := 86400

var from := {}                      ## {name, lon, lat}
var to := {}
var kind := "out"                   ## "out" to a patrol area, "home" from one, or "move" to another base
var leaves := ""                    ## Date
var days := 1
var theatre := ""
var campaign := false              ## Whether a flotilla decides the port
var sank := false                   ## Coming home after sinking something
var line := PackedVector2Array()    ## In the units of the sea map, start to end
var passed: Array = []              ## [{id, at}], the named points on the way, `at` from 0 to 1

static var _net: AStar2D
static var _names: Dictionary = {}  ## Name of a point, port or area to its number in the net


static func between(start: Dictionary, end: Dictionary, what: String, on: String, long: int) -> SeaRoad:
	var road := SeaRoad.new()
	road.from = start
	road.to = end
	road.kind = what
	road.leaves = on
	road.days = maxi(1, long)
	road._find_the_way()
	return road


## The voyage to the area of the patrol now at sea. Null when there is none to show.
static func of_patrol(scenario_id: String) -> SeaRoad:
	var area: Dictionary = Library.data("scenarios", scenario_id).get("area", {})
	if not area.get("theatre", "") in Library.record("theatres"):
		return null
	var patrol: Variant = UI.campaign.view().get("patrol")
	var place := {"name": Library.scenario(scenario_id).title, "lon": area.lon, "lat": area.lat, "id": scenario_id}
	var road: SeaRoad
	if patrol is Dictionary:
		road = between(port_on(area.theatre, patrol.sailed), place, "out", patrol.sailed, days_between(patrol.sailed, patrol.arrives))
	else:
		var clock: Dictionary = Net.snapshot.get("clock", {})
		if clock.get("date", "") == "":
			return null
		# The day the patrol began, also when a saved one is carried on
		var today := later(clock.date, floori((clock.get("time_of_day_h", 0.0) * 3600.0 - clock.get("time_s", 0.0)) / DAY_S))
		road = between(port_on(area.theatre, today, false), place, "out", today, 1)
		road.days = road._usual_days()
		road.leaves = later(today, -road.days)
	road.theatre = area.theatre
	road.campaign = patrol is Dictionary
	return road


## The way back after that long in the area. The flotilla may have moved to another port in the meantime.
func back(at_sea_s: float) -> SeaRoad:
	var starts := later(arrives(), int(at_sea_s / DAY_S))
	var road := between(to, port_on(theatre, later(starts, days), campaign), "home", starts, days)
	road.theatre = theatre
	road.campaign = campaign
	return road


## Where the flotilla lies on a date. A single patrol has no flotilla, and sails from the harbour that has been filmed.
static func port_on(theatre: String, date: String, campaign := true) -> Dictionary:
	var found := {}
	var filmed := Port.for_theatre(theatre)
	for port: Dictionary in Library.record("theatres")[theatre].ports:
		if not campaign and port.name.to_lower() == filmed: return port
		if found.is_empty() or date >= port.from:
			found = port
	return found


static func later(date: String, count: int) -> String:
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(date)) + count * DAY_S)


static func days_between(first: String, last: String) -> int:
	return roundi((Time.get_unix_time_from_datetime_string(last) - Time.get_unix_time_from_datetime_string(first)) / DAY_S)


func arrives() -> String:
	return later(leaves, days)


## The date when that much of the way is behind her.
func date_at(ratio: float) -> String:
	return later(leaves, floori(clampf(ratio, 0.0, 1.0) * days + 0.001))


func _usual_days() -> int:
	var miles := 0.0
	for i in line.size() - 1:
		miles += line[i].distance_to(line[i + 1]) * 60.0 * cos(_latitude((line[i].y + line[i + 1].y) * 0.5))
	return maxi(1, ceili(miles / MILES_A_DAY))


## In radians, back from the units of the sea map.
static func _latitude(y: float) -> float:
	return atan(sinh(deg_to_rad(-y)))


func _find_the_way() -> void:
	if _net == null:
		_make_net()
	var a := _number(from)
	var b := _number(to)
	var weight := _net.get_point_weight_scale(b)
	_net.set_point_weight_scale(b, 1.0)
	line = _rounded(_rounded(_net.get_point_path(a, b)))
	var legs := _net.get_point_path(a, b)
	var along := PackedFloat32Array([0.0])
	for i in range(1, legs.size()):
		along.append(along[i - 1] + legs[i].distance_to(legs[i - 1]))
	var ids := _net.get_id_path(a, b)
	_net.set_point_weight_scale(b, weight)
	for i in range(1, ids.size() - 1):
		passed.append({"id": _names.find_key(ids[i]), "at": along[i] / along[-1]})


## A boat turns in a curve, so each corner is cut a little.
static func _rounded(way: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([way[0]])
	for i in range(1, way.size() - 1):
		out.append(way[i].lerp(way[i - 1], 0.2))
		out.append(way[i].lerp(way[i + 1], 0.2))
	out.append(way[-1])
	return out


## A place the file does not know joins on at the nearest point.
func _number(place: Dictionary) -> int:
	var key: String = place.get("id", place.name)
	if not _names.has(key):
		var at := SeaMap.place(place.lon, place.lat)
		var near := _net.get_closest_point(at)
		_add(key, at)
		_net.connect_points(_names[key], near)
	return _names[key]


static func _make_net() -> void:
	_net = AStar2D.new()
	var file := Library.sea_roads()
	for id: String in file.points:
		_add(id, SeaMap.place(file.points[id][0], file.points[id][1]))
	for road: Array in file.roads:
		_net.connect_points(_names[road[0]], _names[road[1]])
	var ends := {}
	var theatres := Library.record("theatres")
	for theatre: String in theatres:
		for port: Dictionary in theatres[theatre].ports:
			ends[port.name] = [port, file.ports.get(port.name, [])]
	for id: String in file.areas:
		ends[id] = [Library.data("scenarios", id).get("area", {}), file.areas[id]]
	for id: String in ends:
		var place: Dictionary = ends[id][0]
		if place.is_empty() or ends[id][1].is_empty(): continue
		_add(id, SeaMap.place(place.lon, place.lat))
		for point: String in ends[id][1]:
			_net.connect_points(_names[id], _names[point])
		# Nobody goes through a port or a patrol area on the way to somewhere else
		_net.set_point_weight_scale(_names[id], 50.0)


static func _add(id: String, at: Vector2) -> void:
	_names[id] = _names.size()
	_net.add_point(_names[id], at)
