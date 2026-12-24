extends RefCounted
## Developer tool: answers as SimCampaign will (sim/INTERFACE.md, "Campaign"), with a few fixed facts, so that
## the campaign's screens can be tried and pictured without playing a war. Not part of the game.

signal event_raised(event: Dictionary)

var date := "1941-03-02"
var patrol: Variant = null
var _day := 0
var _s: Dictionary


static func create(_options := {}) -> RefCounted:
	var out: RefCounted = new()
	out._s = out._facts()
	return out


static func from_save(state: Dictionary) -> RefCounted:
	if state.get("format") != 1:
		return null
	var out: RefCounted = new()
	out._s = state.facts.duplicate(true)
	out.date = state.date
	out._day = state.day
	out.patrol = state.patrol
	return out


func save_state() -> Dictionary:
	return {"format": 1, "facts": _s.duplicate(true), "date": date, "day": _day, "patrol": patrol}


func snapshot() -> Dictionary:
	var out := _s.duplicate(true)
	out.merge({"date": date, "day": _day, "state": "in_port" if patrol == null else "at_sea", "patrol": patrol}, true)
	return out


func patrol_options() -> Dictionary:
	return {"seed": 11, "date": patrol.arrives, "campaign": {"hull": _s.boat.hull}} if patrol != null else {}


func command(name: String, args := {}) -> Dictionary:
	match name:
		"sail":
			if _s.boat.ready_on != null: return {"ok": false, "reason": "She is still in dock."}
			patrol = {"area": args.area, "sailed": date, "arrives": _after(4)}
		"wait":
			for i in int(args.days):
				date = _after(1)
				_day += 1
				event_raised.emit({"type": "day_passed", "t": _day})
				if _day == 3:
					event_raised.emit({"type": "report_received", "t": _day, "report": _s.reports[0]})
				if _s.boat.ready_on != null and date >= _s.boat.ready_on:
					_s.boat.ready_on = null
					event_raised.emit({"type": "boat_ready", "t": _day})
			_s.boat.repair_days = maxi(_s.boat.repair_days - int(args.days), 0)
		"move":
			_s.theatre = args.theatre
			for theatre: Dictionary in _s.theatres: theatre.move_days = 0 if theatre.id == args.theatre else 14
		"refit", "unfit":
			for refit: Dictionary in _s.refits:
				if refit.id == args.refit: refit.fitted = name == "refit"
			_s.boat.ready_on = _after(6)
		"load":
			for id: String in args.torpedoes:
				_s.boat.torpedoes[id] = _s.boat.torpedoes.get(id, 0) + args.torpedoes[id]
				_s.depot[id] -= args.torpedoes[id]
		"name_boat":
			_s.boat.name = args.name
		"take_boat":
			for boat: Dictionary in _s.boats:
				if boat.state == "ours": boat.state = "ready"
				if boat.id == args.boat:
					boat.state = "ours"
					_s.boat.merge({"id": boat.id, "class_id": boat.class_id, "name": boat.name}, true)
	return {"ok": true, "reason": ""}


func come_home(world: Object) -> Dictionary:
	var outcome: Dictionary = world.outcome if world else {}
	var entry := {"number": _s.log.size() + 1, "area": patrol.area, "area_name": Library.scenario(patrol.area).title, "sailed": patrol.sailed, "home": _after(18), "boat": _s.boat.name,
		"class_id": _s.boat.class_id, "sunk": ["Ore steamer"], "damaged": [], "tonnage": 4200, "torpedoes_fired": 4, "hull": 0.71, "text": outcome.get("title", "She came home."), "lost": false}
	_s.log.append(entry)
	date = entry.home
	_day += 18
	patrol = null
	_s.boat.hull = 0.71
	_s.boat.repair_days = 9
	_s.reports[0].checked = "borne_out"
	_s.reports[1].checked = "not_seen"
	var out := entry.duplicate()
	out.merge({"date": date, "standing_change": 6, "crew_change": {"listening": 0.04, "torpedoes": 0.06}, "damage": _s.boat.duplicate(true),
		"reports_checked": [{"id": "r1", "checked": "borne_out"}, {"id": "r2", "checked": "not_seen"}]})
	return out


func _after(days: int) -> String:
	return Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(date) + days * 86400)


func _facts() -> Dictionary:
	var areas := []
	for area: Dictionary in Library.areas():
		areas.append({"id": area.id, "name": area.title, "theatre": area.theatre, "lon": area.lon, "lat": area.lat, "passage_days": 4 if area.theatre == "norway" else 3,
			"open": area.id != "north_of_crete", "closed_reason": "Greek waters. Nothing of the enemy's is known to pass here yet.", "dark_h": 11.5,
			"known": {"traffic": "Ore steamers and small coasters keep close to the land.", "escorts": "Mostly armed trawlers. A minesweeper goes with the larger ships.",
				"aircraft": "Regular patrols in daylight when the weather is clear.", "water": "Deep outside the islands, and foul ground within them."}})
	return {"theatre": "norway", "port": {"name": "Lerwick", "lon": -1.14, "lat": 60.15, "note": "A sheltered sound in Shetland, a day and a half from the Norwegian coast."},
		"theatres": [{"id": "norway", "name": "Norway", "port": "Lerwick", "move_days": 0}, {"id": "mediterranean", "name": "Mediterranean", "port": "Malta", "move_days": 14}],
		"areas": areas,
		"reports": [
			{"id": "r1", "area": "off_norway", "dated": "1941-02-27", "age_days": 3, "source": "Agents ashore", "grade": "B2", "text": "An ore steamer of about 4,000 tons was loading, and was expected to go north with one escort.", "ship_id": null, "window": ["1941-03-04", "1941-03-10"], "checked": null},
			{"id": "r2", "area": "off_norway", "dated": "1941-02-24", "age_days": 6, "source": "Air reconnaissance", "grade": "C3", "text": "A large warship, possibly a cruiser, seen through cloud, steering north-east.", "ship_id": null, "window": null, "checked": null},
			{"id": "r3", "area": "first_contact", "dated": "1941-02-19", "age_days": 11, "source": "Signals", "grade": "A2", "text": "Two motor vessels were to sail for Tripoli early in March.", "ship_id": null, "window": ["1941-03-01", "1941-03-08"], "checked": null}],
		"boat": {"id": "b1", "class_id": "t_class", "name": "H.M. Submarine Tamarisk", "hull": 0.86, "equipment": [{"id": "hydrophone", "name": "Hydrophone", "condition": 1.0}, {"id": "port_motor", "name": "Port motor", "condition": 0.55},
				{"id": "attack_periscope", "name": "Attack periscope", "condition": 0.9}], "leaks": ["engine_room"], "torpedoes": {"mk8_2star": 9, "mk8_star_e": 2}, "torpedo_room": 16, "gun_rounds": 80, "refits": ["deck_gun_shield"], "repair_days": 5, "ready_on": null},
		"boats": [{"id": "b1", "class_id": "t_class", "name": "H.M. Submarine Tamarisk", "state": "ours", "reason": "", "from": "1938-01-01", "standing_needed": 0, "summary": Library.boat("t_class").summary},
			{"id": "b2", "class_id": "u_class", "name": "H.M. Submarine Undertow", "state": "ready", "reason": "", "from": "1940-08-01", "standing_needed": 0, "summary": Library.boat("u_class").summary},
			{"id": "b3", "class_id": "s_class", "name": "H.M. Submarine Sandpiper", "state": "not_yet", "reason": "The first of this group is still building.", "from": "1942-03-01", "standing_needed": 20, "summary": Library.boat("s_class").summary}],
		"refits": [{"id": "deck_gun_shield", "name": "Gun shield", "fitted": true, "available": true, "reason": "", "days": 6, "gains": "The gun's crew are sheltered from small shot and spray.", "costs": "She drags a little more under water.", "removable": true},
			{"id": "rubber_mounts", "name": "Rubber mountings for the pumps", "fitted": false, "available": true, "reason": "", "days": 6, "gains": "The pumps are harder to hear.", "costs": "They take longer to mend after a depth charge.", "removable": true},
			{"id": "air_warning", "name": "Aircraft warning set", "fitted": false, "available": false, "reason": "None have been sent to this port.", "days": 10, "gains": "Warns of aircraft beyond sight.", "costs": "Its mast can be seen, and its signals can be heard.", "removable": false}],
		"crew": {"listening": 0.32, "lookout": 0.45, "torpedoes": 0.18, "engines": 0.61, "handling": 0.4, "patrols": 2, "tired": 0.35},
		"depot": {"mk8_2star": 14, "mk8_star_e": 3}, "next_delivery": "1941-03-11", "standing": {"value": 12, "text": "The flotilla has begun to know you."},
		"log": [{"number": 1, "area": "off_norway", "area_name": "Off Trondheim", "sailed": "1940-11-04", "home": "1940-11-22", "boat": "H.M. Submarine Tamarisk", "class_id": "t_class", "sunk": [], "damaged": [], "tonnage": 0, "torpedoes_fired": 0, "hull": 1.0, "text": "Heavy weather throughout. One ship was heard and lost in snow.", "lost": false},
			{"number": 2, "area": "off_norway", "area_name": "Off Trondheim", "sailed": "1941-01-20", "home": "1941-02-09", "boat": "H.M. Submarine Tamarisk", "class_id": "t_class", "sunk": ["Coaster"], "damaged": ["Minesweeper"], "tonnage": 1900, "torpedoes_fired": 5, "hull": 0.8, "text": "A coaster was sunk. The escort hunted for three hours.", "lost": false}]}
