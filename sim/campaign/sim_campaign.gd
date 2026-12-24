class_name SimCampaign
extends SimObject
## The war between patrols, 1940 to 1945: the date, the boats of the flotilla, what the staff believes, and what the
## last patrol left behind. The host owns it, as it owns SimWorld at sea. See "Campaign" in sim/INTERFACE.md.
##
## The crew chooses its own work. It reads what is known, decides where to go, in what and when, and lives with it.

signal event_raised(event: Dictionary)

const SAVE_FORMAT := 1
const FIRST_DAY := "1940-07-01"
const LAST_DAY := "1945-05-08"
const DAY_S := 86400
const MILES_A_DAY := 170.0          ## on passage: under water by day, on the surface at night
const WINDING := 1.25               ## how much longer the sea road is than the straight line
const MOVE_DAYS := 28
const HULL_A_DAY := 0.02
const GEAR_A_DAY := 0.12
const RESCUED_DAYS := 24
const JOBS := ["listening", "lookout", "torpedoes", "engines", "handling"]
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
const STANDING := [[0.0, "New to the flotilla"], [6.0, "Finding their feet"], [13.0, "Trusted"], [22.0, "One of the best crews in the flotilla"], [34.0, "Known throughout the Navy"]]
const COMMANDS := {
	"sail": {"area": TYPE_STRING}, "wait": {"days": TYPE_FLOAT}, "move": {"theatre": TYPE_STRING}, "take_boat": {"boat": TYPE_STRING},
	"refit": {"refit": TYPE_STRING}, "unfit": {"refit": TYPE_STRING}, "load": {"torpedoes": TYPE_DICTIONARY}, "name_boat": {"name": TYPE_STRING},
	"embark": {"request": TYPE_STRING}, "disembark": {},
	"volunteer": {"kind": TYPE_STRING},
	"debug_level": {"level": TYPE_FLOAT}, "debug_request": {"kind": TYPE_STRING},
}
const OK := {"ok": true, "reason": ""}

var seed_value := 1
var difficulty := "normal"
var first_day := FIRST_DAY
var day := 0
var state := "in_port"              ## in_port, at_sea, over
var theatre := "mediterranean"
var boats: Array = []               ## {id, class_id, name, hull, equipment, leaks, torpedoes, gun_rounds, refits, ready_day, back_day, lost, chosen_load}
var boat_id := ""
var crew := {"listening": 0.3, "lookout": 0.3, "torpedoes": 0.3, "engines": 0.3, "handling": 0.3}
var tired := 0.0
var patrols := 0
var depots := {}                    ## theatre -> {weapon id: count}
var delivery_day := 14
var standing := 0.0
var patrol: Dictionary = {}         ## {area, sailed_day, arrived_day, passage}
var log: Array = []
var names_used := {}                ## class -> how many of its names are taken
var next_event := 1
var debugged := false               ## somebody has used the debug menu on it
var any_date := false               ## boats and refits may be had before their time, for testing
var requests: Array = []            ## what the staff would like done, see SimStaff
var next_request := 1
var following: Array = []           ## what comes of earlier requests, not asked yet: see SimSequels
var watched := {}                   ## area -> 0..1, how much its coast is on the alert because of what we did there
var asked_times := {}               ## kind -> how often this crew has been asked
var asked_last := {}                ## theatre -> the kind asked there last
var did_last: Array = []            ## the kinds of work done on the last patrol
var stories: Array = []             ## the turns lately taken by follow-ups, so that they are not told again too soon
var opened := 1                     ## the level whose work the staff has begun to give us
var opening: Array = []             ## kinds new to us, which the staff means to ask next
var opening_day := 0
var volunteered := ""               ## the kind of work the crew has asked for

var rng := RandomNumberGenerator.new()
var intelligence := SimIntelligence.new()


static func create(options: Dictionary = {}) -> SimCampaign:
	var c := SimCampaign.new()
	c.seed_value = maxi(1, int(options.get("seed", 1)))
	c.rng.seed = c.seed_value
	c.difficulty = options.get("difficulty", "normal")
	c.first_day = options.get("date", FIRST_DAY)
	c.theatre = options.get("theatre", "mediterranean")
	var flotilla := SimData.record("campaign", "flotilla")
	for id: String in flotilla.classes:
		for i in int(flotilla.boats_each):
			c._new_boat(id)
	for id: String in SimData.record("campaign", "theatres"):
		c.depots[id] = flotilla.deliveries.at_first.duplicate()
	c.boat_id = c.boats.filter(func(b: Dictionary) -> bool: return b.class_id == options.get("boat", "t_class"))[0].id
	# The staff has been listening for some time before the crew arrives.
	c.day = -12
	for i in 12:
		c.day += 1
		c.intelligence.new_day(c)
		SimStaff.new_day(c)
	return c


# --- the calendar -----------------------------------------------------------

func date_on(which: int) -> String:
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(first_day)) + which * DAY_S)


func date() -> String:
	return date_on(day)


func day_of(text: String) -> int:
	return int((Time.get_unix_time_from_datetime_string(text) - Time.get_unix_time_from_datetime_string(first_day)) / DAY_S)


func date_words(which: int) -> String:
	var d := Time.get_datetime_dict_from_datetime_string(date_on(which), false)
	return "%d %s" % [d.day, MONTHS[d.month - 1]]


func _pass_days(count: int, in_port: bool) -> void:
	for i in count:
		if state == "over":
			return
		day += 1
		if in_port:
			_mend(boat(), 1)
			tired = maxf(0.0, tired - 0.06)
		else:
			tired = minf(1.0, tired + (0.035 if _spec(boat()).has("cramped") else 0.02))
		_deliveries()
		_flotilla_day()
		intelligence.new_day(self)
		SimStaff.new_day(self)
		for news: Dictionary in SimData.record_list("campaign", "news"):
			if news.date == date():
				raise("enemy_change", "notice", news.text, {"theatre": news.theatre})
		raise("day_passed", "info", "", {"date": date()})
		if date() >= LAST_DAY:
			state = "over"
			raise("war_over", "notice", "Germany has surrendered. The war in Europe is over.", {})


func raise(type: String, severity: String, text: String, extra: Dictionary) -> void:
	var e := {"id": next_event, "type": type, "t": day, "severity": severity, "text": text}
	e.merge(extra)
	next_event += 1
	event_raised.emit(e)


# --- places -----------------------------------------------------------------

func area_ids() -> Array:
	return Array(SimData.ids("scenarios")).filter(func(id: String) -> bool: return not SimData.scenario(id).get("training", false))


func theatre_of(area: String) -> String:
	return SimData.scenario(area).area.theatre


func port_on(where: String, on: String) -> Dictionary:
	var found := {}
	for p: Dictionary in SimData.record("campaign", "theatres")[where].ports:
		if found.is_empty() or on >= p.from:
			found = p
	return found


func passage_days(area: String) -> int:
	var at: Dictionary = SimData.scenario(area).area
	var from := port_on(at.theatre, date())
	var a := deg_to_rad(from.lat)
	var b := deg_to_rad(at.lat)
	var arc := acos(clampf(sin(a) * sin(b) + cos(a) * cos(b) * cos(deg_to_rad(at.lon - from.lon)), -1.0, 1.0))
	return maxi(1, ceili(rad_to_deg(arc) * 60.0 * WINDING / MILES_A_DAY))


## Why there is nothing to go there for on that date, or "".
func closed_reason(area: String, on: String) -> String:
	var dates: Array = SimData.scenario(area).dates
	if on < dates[0]:
		return "No enemy traffic is known there yet."
	return "The enemy no longer sails there." if on > dates[1] else ""


## Hours between the end of evening twilight and the start of morning twilight.
func _dark_hours(latitude: float) -> float:
	var year_day := (Time.get_unix_time_from_datetime_string(date()) - Time.get_unix_time_from_datetime_string(date().left(4) + "-01-01")) / DAY_S
	var tilt := deg_to_rad(-23.44 * cos(TAU * (year_day + 10.0) / 365.0))
	var lat := deg_to_rad(latitude)
	var hour := (sin(deg_to_rad(-6.0)) - sin(lat) * sin(tilt)) / (cos(lat) * cos(tilt))
	return 24.0 - 2.0 * rad_to_deg(acos(clampf(hour, -1.0, 1.0))) / 15.0


# --- boats ------------------------------------------------------------------

func boat() -> Dictionary:
	return _boat(boat_id)


func _boat(id: String) -> Dictionary:
	for b: Dictionary in boats:
		if b.id == id:
			return b
	return {}


func _spec(b: Dictionary) -> Dictionary:
	return SimData.fitted(b.class_id, {"name": b.name, "refits": b.refits}) if not b.is_empty() else {}


func _new_boat(class_id: String) -> void:
	var names: Array = SimData.record("campaign", "flotilla").classes[class_id].names
	var count: int = names_used.get(class_id, 0)
	names_used[class_id] = count + 1
	var name: String = names[count % names.size()] + (" II" if count >= names.size() else "")
	var spec := SimData.boat(class_id)
	boats.append({"id": "%s_%d" % [class_id, count + 1], "class_id": class_id, "name": "H.M. Submarine " + name, "hull": 1.0, "equipment": {}, "leaks": {},
		"torpedoes": SimWeapons.full_load(spec), "gun_rounds": int(spec.gun.rounds), "refits": [], "ready_day": day, "lost": false, "chosen_load": false})


## Why the crew cannot have that boat today, or "".
func _boat_reason(b: Dictionary) -> String:
	var kind: Dictionary = SimData.record("campaign", "flotilla").classes[b.class_id]
	if b.lost:
		return "Lost with this crew. A new boat is building."
	if date() < kind.from and not any_date:
		return "The first of her class joins the flotilla in %s %s." % [MONTHS[int(kind.from.get_slice("-", 1)) - 1], kind.from.left(4)]
	if standing < kind.standing:
		return "She is given to crews with more to show for themselves."
	return ""


func _flotilla_day() -> void:
	for b: Dictionary in boats.duplicate():
		if b.lost and day >= b.ready_day:
			boats.erase(b)
			_new_boat(b.class_id)
			raise("boat_available", "notice", "%s has joined the flotilla." % boats[-1].name, {"boat": boats[-1].id})
		elif not b.lost and b.id != boat_id:
			_mend(b, 1)
	for id: String in SimData.record("campaign", "flotilla").classes:
		if date() == SimData.record("campaign", "flotilla").classes[id].from:
			raise("boat_available", "notice", "The first %s boats have joined the flotilla." % SimData.boat(id).class_name.get_slice(" (", 0), {"boat": "", "class_id": id})
	if not boat().is_empty() and boat().ready_day == day and state == "in_port":
		raise("boat_ready", "notice", "%s is out of dock." % boat().name, {"boat": boat_id})


func _mend(b: Dictionary, days: int) -> void:
	if b.is_empty():
		return
	var before := _repair_days(b)
	b.hull = minf(1.0, b.hull + HULL_A_DAY * days)
	b.leaks.clear()
	for id: String in b.equipment.keys():
		b.equipment[id] += GEAR_A_DAY * days
		if b.equipment[id] >= 1.0:
			b.equipment.erase(id)
	b.gun_rounds = int(_spec(b).gun.rounds)
	if before > 0 and _repair_days(b) == 0 and b.id == boat_id:
		raise("repairs_done", "notice", "Repairs to %s are finished." % b.name, {"boat": b.id})


func _repair_days(b: Dictionary) -> int:
	var worst: float = (1.0 - b.hull) / HULL_A_DAY
	for id: String in b.equipment:
		worst = maxf(worst, (1.0 - b.equipment[id]) / GEAR_A_DAY)
	return maxi(ceili(worst - 0.001), 0 if b.leaks.is_empty() else 1)


# --- torpedoes --------------------------------------------------------------

func _deliveries() -> void:
	if day < delivery_day:
		return
	var plan: Dictionary = SimData.record("campaign", "flotilla").deliveries
	delivery_day += int(plan.every_days)
	var now := {}
	for p: Dictionary in plan.periods:
		if date() >= p.from:
			now = p
	for where: String in depots:
		for id: String in now[where]:
			depots[where][id] = mini(int(plan.most[id]), depots[where].get(id, 0) + int(now[where][id]))
	if state == "in_port":
		_fill()
		raise("delivery", "info", "Torpedoes have come in.", {})


## {inside, outside}: the places for torpedoes in a boat.
func _room(b: Dictionary) -> Dictionary:
	var spec := _spec(b)
	var outside: int = spec.tubes.filter(func(t: Dictionary) -> bool: return t.kind == "external").size()
	return {"inside": spec.tubes.size() - outside + int(spec.reloads), "outside": outside}


func _count(load: Dictionary, outside: bool) -> int:
	var sum := 0
	for id: String in load:
		sum += int(load[id]) if (id == "mk8_star_e") == outside else 0
	return sum


## Tops up with the best there is, unless the crew has said what it wants. Older ones are changed for better when they can be.
func _fill() -> void:
	var b := boat()
	if b.is_empty() or b.chosen_load:
		return
	var store: Dictionary = depots[theatre]
	_empty(b)
	var room := _room(b)
	for id: String in ["mk8_star_e", "mk8_2star", "mk4"]:
		var space: int = room.outside if id == "mk8_star_e" else room.inside - _count(b.torpedoes, false)
		var take := mini(space, store.get(id, 0))
		if take > 0:
			b.torpedoes[id] = take
			store[id] -= take


func _empty(b: Dictionary) -> void:
	for id: String in b.torpedoes:
		depots[theatre][id] = depots[theatre].get(id, 0) + int(b.torpedoes[id])
	b.torpedoes = {}


# --- orders -----------------------------------------------------------------

func command(name: String, args: Dictionary = {}) -> Dictionary:
	if not COMMANDS.has(name):
		return _no("There is no such order.")
	for key: String in COMMANDS[name]:
		var given: Variant = args.get(key)
		if typeof(given) != COMMANDS[name][key] and not (given is int and COMMANDS[name][key] == TYPE_FLOAT):
			return _no("That order is incomplete.")
	if state == "over":
		return _no("The war is over.")
	if state == "at_sea":
		return _no("We are at sea.")
	match name:
		"sail": return _sail(args.area)
		"wait":
			if args.days < 1 or args.days > 60:
				return _no("From 1 to 60 days.")
			var reports_before: int = intelligence.next_id
			for i in int(args.days):
				_pass_days(1, true)
				if args.get("until_news", false) and intelligence.next_id != reports_before and intelligence.reports.any(func(r: Dictionary) -> bool: return r.dated == date() and theatre_of(r.area) == theatre):
					break
			return OK
		"move":
			if not depots.has(args.theatre) or args.theatre == theatre:
				return _no("There is nowhere to move to." if not depots.has(args.theatre) else "We are there already.")
			if boat().is_empty():
				return _no("We have no boat.")
			if boat().ready_day > day:
				return _no("She is in dock.")
			_pass_days(MOVE_DAYS, false)
			theatre = args.theatre
			_fill()
			return OK
		"take_boat": return _take_boat(args.boat)
		"refit", "unfit": return _refit(args.refit, name == "refit")
		"load": return _load(args.torpedoes)
		"embark":
			var why := SimStaff.embark(self, args.request)
			return OK if why == "" else _no(why)
		"disembark":
			var party := SimStaff.party(self)
			if party.is_empty():
				return _no("We have no passengers.")
			party.aboard = false
		"volunteer":
			var not_that := SimStaff.volunteer(self, args.kind)
			return OK if not_that == "" else _no(not_that)
		"debug_level": return _debug_level(args.level, args.get("any_date", false) == true)
		"debug_request":
			var trouble := SimStaff.ask_now(self, args.kind, str(args.get("area", "")))
			if trouble != "":
				return _no(trouble)
			debugged = true
		"name_boat":
			var wanted: String = args.name.strip_edges().left(24)
			if boat().is_empty() or wanted == "":
				return _no("She needs a name.")
			boat().name = wanted if wanted.begins_with("H.M.") else "H.M. Submarine " + wanted
	return OK


## For testing. 0 is a new crew and 1 the best there can be, rested and with everything open to them.
func _debug_level(level: float, dates_too: bool) -> Dictionary:
	if level < 0.0 or level > 1.0:
		return _no("From 0 to 1.")
	debugged = true
	any_date = dates_too
	standing = STANDING[-1][0] * level
	tired = 0.0
	for job: String in JOBS:
		crew[job] = lerpf(0.3, 1.0, level)
	return OK


## How far the crew has come, 1 to 5: what the staff thinks them fit to be asked.
func level() -> int:
	return maxi(1, STANDING.filter(func(s: Array) -> bool: return standing >= s[0]).size())


func _no(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}


func _sail(area: String) -> Dictionary:
	if not area in area_ids():
		return _no("There is no such patrol area.")
	if boat().is_empty():
		return _no("We have no boat.")
	if theatre_of(area) != theatre:
		return _no("That is in the other theatre. The boat would have to be moved there first.")
	if boat().ready_day > day:
		return _no("She is in dock until %s." % date_words(boat().ready_day))
	var days := passage_days(area)
	var closed := closed_reason(area, date_on(day + days))
	if closed != "":
		return _no(closed)
	if date_on(day + days) >= LAST_DAY:
		return _no("The war will be over before we arrive.")
	patrol = {"area": area, "sailed_day": day, "arrived_day": day + days, "passage": days}
	state = "at_sea"
	boat().chosen_load = false
	_pass_days(days, false)
	return OK


func _take_boat(id: String) -> Dictionary:
	var b := _boat(id)
	if b.is_empty():
		return _no("There is no such boat.")
	var reason := _boat_reason(b)
	if reason != "":
		return _no(reason)
	if not boat().is_empty():
		_empty(boat())
	boat_id = id
	b.chosen_load = false
	_fill()
	return OK


func _refit(id: String, on: bool) -> Dictionary:
	var b := boat()
	var all := SimData.record("campaign", "refits")
	if b.is_empty() or not all.has(id):
		return _no("There is no such refit.")
	var reason := _refit_reason(b, id, on)
	if reason != "":
		return _no(reason)
	_empty(b)
	if on:
		b.refits.append(id)
	else:
		b.refits.erase(id)
	b.ready_day = maxi(b.ready_day, day) + (int(all[id].days) if on else ceili(all[id].days * 0.5))
	b.chosen_load = false
	_fill()
	return OK


func _refit_reason(b: Dictionary, id: String, on: bool) -> String:
	var r: Dictionary = SimData.record("campaign", "refits")[id]
	if not b.class_id in r.boats:
		return "It does not suit her class."
	if on == (id in b.refits):
		return "She has it already." if on else "She does not have it."
	if not on:
		return "" if r.removable else "It cannot be undone."
	if date() < r.from and not any_date:
		return "Not to be had yet."
	return "The dockyard is keeping it for crews with more to show for themselves." if standing < r.standing else ""


func _load(wanted: Dictionary) -> Dictionary:
	var b := boat()
	if b.is_empty():
		return _no("We have no boat.")
	var room := _room(b)
	var clean := {}
	for id: Variant in wanted:
		if not depots[theatre].has(id) or not (wanted[id] is int or wanted[id] is float) or wanted[id] < 0:
			return _no("There are no such torpedoes here.")
		if int(wanted[id]) > depots[theatre][id] + int(b.torpedoes.get(id, 0)):
			return _no("There are not enough %s in the depot." % SimData.weapon(id).name)
		clean[id] = int(wanted[id])
	if _count(clean, false) > room.inside or _count(clean, true) > room.outside:
		return _no("She has no room for so many.")
	_empty(b)
	for id: String in clean:
		if clean[id] > 0:
			b.torpedoes[id] = clean[id]
			depots[theatre][id] -= clean[id]
	b.chosen_load = true
	return OK


# --- the patrol -------------------------------------------------------------

## Everything SimWorld.create needs besides the area.
func patrol_options() -> Dictionary:
	var b := boat()
	var skills := {}
	for job: String in JOBS:
		skills[job] = clampf(crew[job] - tired * 0.25, 0.0, 1.0)
	var start: PackedStringArray = SimData.scenario(patrol.area).time.split(":")
	return {"seed": SimTerrain.seed_for([seed_value, patrol.area, "land"], patrols + 1), "difficulty": difficulty, "date": date_on(patrol.arrived_day), "boat": b.class_id,
		"campaign": {"fit": {"name": b.name, "refits": b.refits.duplicate()}, "hull": b.hull, "equipment": b.equipment.duplicate(), "leaks": b.leaks.duplicate(),
			"torpedoes": b.torpedoes.duplicate(), "gun_rounds": b.gun_rounds, "skills": skills,
			"requests": SimStaff.for_patrol(self),
			"sailings": intelligence.sailings(self, patrol.area, patrol.arrived_day, float(start[0]) + float(start[1]) / 60.0)}}


## Takes in a finished patrol: the date moves on, and the boat and the crew come back as they are.
func come_home(world: SimWorld) -> Dictionary:
	if state != "at_sea" and not (state == "over" and not patrol.is_empty()) or world.outcome.is_empty():
		return {}
	var b := boat()
	var lost: bool = world.outcome.result == "lost"
	var last_day: int = patrol.arrived_day + int(world.clock.time_s() / DAY_S)
	var checked := intelligence.check(patrol.area, patrol.arrived_day, last_day, _seen(world))
	var before := crew.duplicate()
	var standing_before := standing
	patrols += 1
	_learn(world, lost)
	standing = maxf(0.0, standing + (maxf(0.0, world.outcome.score - 25.0) / 20.0 if not lost else -2.0))  # coming home is expected; what was done there is noticed
	for id: String in world.stats.sunk:
		standing = maxf(0.0, standing - {"hospital": 8.0, "neutral": 4.0, "fishing": 1.0}.get(world.ship(id).spec().get("protected", ""), 0.0))
	if lost:
		b.lost = true
		b.ready_day = last_day + int(SimData.record("campaign", "flotilla").replace_days)
		boat_id = ""
	else:
		b.hull = world.boat.hull
		b.equipment = {}
		b.leaks = {}
		for id: String in world.boat.equipment:
			if world.boat.equipment[id].condition < 0.995:
				b.equipment[id] = world.boat.equipment[id].condition
		for id: String in world.boat.compartments:
			if world.boat.compartments[id].leak > 0.0:
				b.leaks[id] = world.boat.compartments[id].leak
		b.torpedoes = world.tubes.aboard()
		b.gun_rounds = world.tubes.gun_rounds
	var entry := _entry(world, b, lost)
	var asked := SimStaff.come_home(self, world, lost)
	did_last = asked.map(func(one: Dictionary) -> String: return SimStaff.find(self, one.id).kind)
	_pass_days(last_day - day + (RESCUED_DAYS if lost else int(patrol.passage)), false)
	entry.home = date()
	log.append(entry)
	patrol = {}
	if state == "at_sea":
		state = "in_port"
	if lost:
		tired = 0.0
	else:
		_fill()
	var debrief := entry.duplicate(true)
	debrief.merge({"date": date(), "standing_change": standing - standing_before, "crew_change": {}, "damage": null if lost else _boat_view(b), "reports_checked": checked, "requests": asked})
	for job: String in JOBS:
		debrief.crew_change[job] = crew[job] - before[job]
	return debrief


## What the crew made out for itself.
func _seen(world: SimWorld) -> Dictionary:
	var seen := {"merchant": 0, "escort": 0, "warship": 0, "submarine": 0}
	for c: Dictionary in world.sensors.contacts:
		if c.last_sight_s > 0.0 or c.identity >= 0.62:
			var spec := world.sensors.apparent(world, c)
			seen[spec.type] += int(not spec.has("protected"))
	return seen


## Sailors learn by doing, quickly at first. Losing the boat costs most of what they knew.
func _learn(world: SimWorld, lost: bool) -> void:
	if lost:
		for job: String in JOBS:
			crew[job] = maxf(0.3, crew[job] * 0.6)
		return
	var hours := clampf(world.clock.time_s() / 3600.0, 0.0, 48.0) / 48.0
	var contacts := minf(1.0, world.sensors.contacts.size() / 12.0)
	var gains := {"listening": 0.02 + 0.06 * contacts, "lookout": 0.02 + 0.06 * hours, "torpedoes": 0.015 + 0.012 * mini(world.stats.fired, 6), "engines": 0.02 + 0.05 * hours,
		"handling": 0.03 + 0.05 * float(world.stats.detected > 0)}
	for job: String in JOBS:
		crew[job] = minf(1.0, crew[job] + gains[job] * (1.15 - crew[job]) * 1.6)


func _entry(world: SimWorld, b: Dictionary, lost: bool) -> Dictionary:
	var tonnage := 0
	var damaged: Array = []
	for s: SimShip in world.ships:
		if s.spec().has("protected") or s.sunk_by_others:
			continue
		if s.sunk:
			tonnage += int(s.spec().grt if s.spec().grt > 0 else s.spec().displacement_t)
		elif s.hurt_by_us():
			damaged.append(s.spec().name)
	var sunk: Array = world.stats.sunk.map(func(id: String) -> String: return world.ship(id).spec().name)
	var name: String = SimData.scenario(patrol.area).title
	var text := "Lost. The crew was picked up." if lost else ("Sank %s." % ", ".join(sunk) if not sunk.is_empty() else ("Damaged %s." % ", ".join(damaged) if not damaged.is_empty() else "Nothing sunk."))
	return {"number": patrols, "area": patrol.area, "area_name": name, "sailed": date_on(patrol.sailed_day), "home": "", "boat": b.name, "class_id": b.class_id, "sunk": sunk, "damaged": damaged,
		"tonnage": tonnage, "torpedoes_fired": int(world.stats.fired), "hull": 0.0 if lost else world.boat.hull, "text": text, "lost": lost}


# --- views ------------------------------------------------------------------

func snapshot() -> Dictionary:
	var theatres := SimData.record("campaign", "theatres")
	var words := ""
	for s: Array in STANDING:
		if standing >= s[0]:
			words = s[1]
	return {"date": date(), "day": day, "state": state, "theatre": theatre, "port": port_on(theatre, date()).duplicate(),
		"theatres": theatres.keys().map(func(id: String) -> Dictionary: return {"id": id, "name": theatres[id].name, "port": port_on(id, date()).name, "move_days": 0 if id == theatre else MOVE_DAYS}),
		"areas": area_ids().map(_area_view), "reports": intelligence.snapshot(self), "requests": SimStaff.snapshot(self), "volunteered": volunteered, "work": SimStaff.work(self), "boat": null if boat().is_empty() else _boat_view(boat()), "boats": boats.map(_boat_line),
		"refits": _refit_views(), "crew": crew.merged({"patrols": patrols, "tired": tired}), "depot": depots[theatre].duplicate(), "next_delivery": date_on(delivery_day),
		"standing": {"value": standing, "text": words, "level": level(), "levels": STANDING.size(), "next_at": STANDING[level()][0] if level() < STANDING.size() else null}, "debugged": debugged,
		"patrol": null if patrol.is_empty() else {"area": patrol.area, "sailed": date_on(patrol.sailed_day), "arrives": date_on(patrol.arrived_day)}, "log": log.duplicate(true)}


func _area_view(id: String) -> Dictionary:
	var data := SimData.scenario(id)
	var closed := closed_reason(id, date())
	return {"id": id, "name": data.title, "theatre": data.area.theatre, "lon": data.area.lon, "lat": data.area.lat, "passage_days": passage_days(id), "open": closed == "", "closed_reason": closed,
		"dark_h": _dark_hours(data.area.lat), "known": SimTraffic.period(data, date()).get("known", {}).duplicate()}


func _boat_view(b: Dictionary) -> Dictionary:
	var spec := _spec(b)
	return {"id": b.id, "class_id": b.class_id, "name": b.name, "hull": b.hull, "leaks": b.leaks.keys(), "torpedoes": b.torpedoes.duplicate(), "torpedo_room": _room(b), "gun_rounds": b.gun_rounds,
		"refits": b.refits.duplicate(), "repair_days": _repair_days(b), "ready_on": date_on(b.ready_day) if b.ready_day > day else null,
		"equipment": spec.equipment.map(func(e: Dictionary) -> Dictionary: return {"id": e.id, "name": e.name, "condition": b.equipment.get(e.id, 1.0)})}


func _boat_line(b: Dictionary) -> Dictionary:
	var kind: Dictionary = SimData.record("campaign", "flotilla").classes[b.class_id]
	var reason := _boat_reason(b)
	return {"id": b.id, "class_id": b.class_id, "name": b.name, "state": "ours" if b.id == boat_id else ("lost" if b.lost else ("ready" if reason == "" else "not_yet")), "reason": reason,
		"from": kind.from, "standing_needed": kind.standing, "summary": SimData.boat(b.class_id).summary, "refits": b.refits.duplicate(), "hull": b.hull, "repair_days": _repair_days(b)}


func _refit_views() -> Array:
	var b := boat()
	var list: Array = []
	var all := SimData.record("campaign", "refits")
	for id: String in all:
		if not b.is_empty() and b.class_id in all[id].boats:
			var fitted: bool = id in b.refits
			var reason := _refit_reason(b, id, not fitted)
			list.append({"id": id, "name": all[id].name, "fitted": fitted, "available": reason == "", "reason": reason, "days": all[id].days, "gains": all[id].gains.duplicate(),
				"costs": all[id].costs.duplicate(), "removable": all[id].removable, "from": all[id].from})
	return list


# --- saving -----------------------------------------------------------------

## A plain Dictionary. Store it with FileAccess.store_var, as for a patrol.
func save_state() -> Dictionary:
	var own := to_state()
	own.erase("rng")
	own.erase("intelligence")
	return {"format": SAVE_FORMAT, "campaign": own, "intelligence": intelligence.to_state(), "rng": rng.state, "rng_seed": rng.seed}


static func from_save(save: Dictionary) -> SimCampaign:
	if save.get("format", 0) != SAVE_FORMAT or not save.has_all(["campaign", "intelligence", "rng", "rng_seed"]):
		return null
	var c := SimCampaign.new()
	c.from_state(save.campaign)
	c.intelligence.from_state(save.intelligence)
	c.rng.seed = save.rng_seed
	c.rng.state = save.rng
	return c
