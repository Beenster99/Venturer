extends SceneTree
## Plays many patrols in every area and through the years, and lists what the crews met: how often a patrol is quiet or
## one-sided, how long nothing happens, and how alike the patrols are.
##   godot --headless --script res://sim/crew/run_variety.gd -- [runs=6] [hours=12] [only=off_lister] [list]

const DATES := ["1940-09-12", "1941-08-12", "1942-05-12", "1942-11-12", "1943-04-12", "1944-02-12"]
## What makes a sailor look up. Routine orders and the boat's own noises do not count.
const HAPPENINGS := ["contact_new", "contact_regained", "contact_identified", "contact_sunk", "spotted", "aircraft_sighted", "aircraft_echo", "torpedo_fired",
	"torpedo_incoming", "torpedo_hit", "charge_explosion", "gun_hit", "leak", "sighting", "wireless", "weather", "aground"]
const APART_S := 300.0

var _jobs: Array = []
var _found: Array = []
var _hours := 12.0


func _initialize() -> void:
	var options := {"runs": "6", "hours": "12", "only": ""}
	for arg in OS.get_cmdline_user_args():
		if "=" in arg:
			options[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	_hours = float(options.hours)
	for kind in ["boats", "ships", "weapons", "scenarios"]:
		for id in SimData.ids(kind):
			SimData.record(kind, id)
	for area: String in SimData.ids("scenarios"):
		var data := SimData.scenario(area)
		if data.get("training", false) or options.only != "" and area != options.only:
			continue
		for date: String in DATES:
			if date < data.dates[0] or date > data.dates[1]:
				continue
			for i in int(options.runs):
				_jobs.append({"area": area, "date": date, "seed": 100 + i})
	_found.resize(_jobs.size())
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_play, _jobs.size(), -1, true))
	_report()
	quit()


func _play(index: int) -> void:
	var job: Dictionary = _jobs[index]
	var world := SimWorld.create(job.area, {"seed": job.seed, "date": job.date})
	var seen := {"at": [], "types": {}, "fired": 0, "found": 0, "notes": {}}
	world.event_raised.connect(func(e: Dictionary) -> void:
		if e.type in HAPPENINGS:
			seen.at.append(e.t)
			seen.types[e.type] = seen.types.get(e.type, 0) + 1
		if e.type == "sighting":
			seen.notes[e.get("kind", "")] = true)
	var crew := SimTestCrew.new(world, "adaptive")
	crew.stay_s = 10800.0
	while world.outcome.is_empty() and world.clock.time_s() < _hours * 3600.0:
		for i in 5:
			world.tick()
		crew.step()
	var end := world.clock.time_s()
	var gaps: Array = []
	var last := 0.0
	for at: float in seen.at:
		if at - last > APART_S:
			gaps.append(at - last)
		last = at
	gaps.append(end - last)
	var met := {}
	for c: Dictionary in world.sensors.contacts:
		var s := world.ship(c.ship)
		if c.identity >= 0.3 or c.last_sight_s > 0.0:
			met[s.spec_id] = met.get(s.spec_id, 0) + 1
	_found[index] = {"hours": end / 3600.0, "gaps": gaps, "met": met, "fired": world.stats.fired, "found": world.stats.detected, "charges": world.ordnance.charges_dropped,
		"sunk": world.stats.sunk.size(), "lost": not world.boat.alive, "changes": crew.changes, "types": seen.types, "notes": seen.notes, "first": world.stats.first_contact_s}


func _kind(r: Dictionary) -> String:
	if r.met.is_empty():
		return "empty sea"
	if r.fired == 0 and r.charges == 0:
		return "watched and left"
	if r.fired > 0 and r.charges == 0:
		return "we struck, no reply"
	if r.fired == 0:
		return "hunted, never fired"
	return "lost" if r.lost else "a fight both ways"


func _report() -> void:
	var kinds := {}
	var ships := {}
	var alike := {}
	var notes := {}
	var gaps: Array = []
	var by_place := {}
	for i in _jobs.size():
		var r: Dictionary = _found[i]
		var kind := _kind(r)
		kinds[kind] = kinds.get(kind, 0) + 1
		for id: String in r.met:
			ships[id] = ships.get(id, 0) + 1
		for id: String in r.notes:
			notes[id] = notes.get(id, 0) + 1
		var types: Array = r.met.keys() + r.notes.keys()
		types.sort()
		var sign := "%s: %s" % [kind, ", ".join(types)]
		alike[sign] = alike.get(sign, 0) + 1
		gaps.append_array(r.gaps)
		var place: String = "%s %s" % [_jobs[i].area, _jobs[i].date.left(4)]
		if not by_place.has(place):
			by_place[place] = []
		by_place[place].append(sign)
		if "list" in OS.get_cmdline_user_args():
			print("%s %s %d | %4.1f h | first %4.1f h | %s | fired %d charges %d sunk %d changes %d | longest quiet %.1f h" % [_jobs[i].area, _jobs[i].date, _jobs[i].seed, r.hours, minf(r.first, 99999.0) / 3600.0, sign, r.fired, r.charges, r.sunk, r.changes, r.gaps.max() / 3600.0])
	var n := float(_jobs.size())
	print("PATROLS %d, average %.1f h" % [_jobs.size(), _found.reduce(func(a: float, r: Dictionary) -> float: return a + r.hours, 0.0) / n])
	_table("HOW THEY WENT", kinds, n)
	_table("MET (share of patrols)", ships, n)
	_table("OTHER THINGS SEEN", notes, n)
	gaps.sort()
	print("QUIET SPELLS over 5 min: half shorter than %.0f min, one in ten longer than %.0f min, longest %.0f min" % [gaps[gaps.size() / 2] / 60.0, gaps[int(gaps.size() * 0.9)] / 60.0, gaps.back() / 60.0])
	var most := 0
	for sign: String in alike:
		most = maxi(most, alike[sign])
	print("ALIKE: %d different patrols among %d; the commonest came %d times" % [alike.size(), _jobs.size(), most])


func _table(title: String, counts: Dictionary, n: float) -> void:
	print(title)
	var ids := counts.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return counts[a] > counts[b])
	for id: String in ids:
		print("  %-26s %3.0f%%" % [id, counts[id] / n * 100.0])
