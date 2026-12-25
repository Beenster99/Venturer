extends SceneTree
## How dangerous a hunt is. The boat has just fired on a real convoy of the area and date, and its escorts come for her.
## Three crews: "still" goes deep and creeps straight on, "sensible" goes deep and silent, turns away and changes course
## after every attack, "careless" goes on at half speed at 30 metres.
##   godot --headless --script res://sim/crew/run_hunts.gd -- [runs=40] [seed=1] [boat=t_class] [difficulty=normal] [years=early,late] [crews=still,sensible,careless] [threads=4] [mend=1] [hands=0] [losses] [raw]
## Several processes with different seeds and threads=1 each are the safest way to use every core.
## Sailors mend and pump as they do in the game at a station nobody has taken; with mend=0 nobody does.
## With hands=1 one player goes from leak to leak and fire to fire, and works at them by strokes.

const DATES := {"early": ["1940-11-10", "1941-03-10", "1941-08-10"], "late": ["1943-02-10", "1943-05-10", "1943-08-10"]}
const AREAS := ["north_of_crete", "off_norway", "off_naples", "vestfjord", "gulf_of_genoa", "off_lister"]
const LONGEST_S := 3600.0

var _jobs: Array = []
var _results: Array = []


func _initialize() -> void:
	var o := {"runs": "40", "seed": "1", "boat": "t_class", "difficulty": "normal", "years": "early,late", "crews": "still,sensible,careless", "threads": "4", "mend": "1", "hands": "0"}
	for arg in OS.get_cmdline_user_args():
		if "=" in arg:
			o[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	for kind in ["boats", "ships", "weapons", "scenarios"]:
		for id in SimData.ids(kind):
			SimData.record(kind, id)
	for years: String in o.years.split(","):
		for crew: String in o.crews.split(","):
			for i in int(o.runs):
				_jobs.append({"years": years, "crew": crew, "seed": int(o.seed) + i, "boat": o.boat, "difficulty": o.difficulty, "mend": o.mend == "1", "hands": int(o.hands)})
	_results.resize(_jobs.size())
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_hunt, _jobs.size(), int(o.threads), true))
	var table := {}
	for i in _jobs.size():
		if not _results[i].is_empty():
			table.get_or_add("%-6s %-6s %-9s" % [o.difficulty, _jobs[i].years, _jobs[i].crew], []).append(_results[i])
			if "raw" in OS.get_cmdline_user_args():
				print("RAW ", JSON.stringify(_jobs[i].merged(_results[i])))
			if "losses" in OS.get_cmdline_user_args() and _results[i].lost:
				print("LOST ", _jobs[i], " ", _results[i])
	for key: String in table:
		var all: Array = table[key]
		var lost := all.filter(func(r: Dictionary) -> bool: return r.lost)
		var hulls := all.filter(func(r: Dictionary) -> bool: return not r.lost).map(func(r: Dictionary) -> float: return r.hull)
		hulls.sort()
		var sum := func(what: String) -> float: return all.reduce(func(a: float, r: Dictionary) -> float: return a + r[what], 0.0) / all.size()
		print("HUNT %s n=%d | lost %d, within 10 min %d | attacks %.1f, escorts %.1f, minutes %.0f | hull of the others: median %.2f, worst tenth %.2f | sank by water %d" % [key, all.size(), lost.size(),
			lost.filter(func(r: Dictionary) -> bool: return r.s < 600.0).size(), sum.call("patterns"), sum.call("escorts"), sum.call("s") / 60.0,
			hulls[hulls.size() / 2] if not hulls.is_empty() else 0.0, hulls[hulls.size() / 10] if not hulls.is_empty() else 0.0, lost.filter(func(r: Dictionary) -> bool: return not "broken" in r.why).size()])
	quit()


func _hunt(index: int) -> void:
	var job: Dictionary = _jobs[index]
	_results[index] = {}
	var w: SimWorld = null
	var target: SimShip = null
	var escorts: Array = []
	var number: int = job.seed
	# Some coasts have weeks without an escorted ship. The next seed is then as good.
	for attempt in 30:
		w = SimWorld.create(AREAS[number % AREAS.size()], {"seed": number + 1000 * attempt, "boat": job.boat, "difficulty": job.difficulty, "date": DATES[job.years][(number / AREAS.size() + attempt) % 3], "requests": [], "strays": false})
		for sailing: Dictionary in w.traffic:
			sailing.next_s = 0.0
		w._sail_on_time()
		w.traffic.clear()
		for s: SimShip in w.ships:
			escorts = w.ships.filter(func(e: SimShip) -> bool: return e.is_escort() and e.ward == s.id)
			if not escorts.is_empty():
				target = s
				break
		if target != null:
			break
	if target == null:
		return
	w.ships = [target] + escorts
	w.air.setup(w, {})
	for id: String in w.skills:
		w.skills[id] = 0.3 if job.years == "early" else 0.6
	var b := w.boat
	b.main_ballast = 1.0
	b.main_vents_open = true
	b.was_surfaced = false
	b.propulsion = "motor"
	b.depth = b.spec().periscope_depth_m
	var way := deg_to_rad(target.heading)
	var from := Vector2(b.x, b.y) + Vector2(cos(way), -sin(way)) * 1500.0
	for s: SimShip in [target] + escorts:
		var off := Vector2.ZERO if s == target else Vector2(w.rng.randfn(0.0, 500.0), w.rng.randfn(0.0, 500.0)) - Vector2(cos(way), -sin(way)) * 500.0
		s.x = from.x + off.x
		s.y = from.y + off.y
	for e: SimShip in escorts:
		e.alarm(w, b.x, b.y, 350.0)
	var seen := {"blast_s": -INF, "turns": 0}
	w.event_raised.connect(func(e: Dictionary) -> void:
		if e.type == "charge_explosion":
			if w.clock.time_s() - seen.blast_s > 45.0:
				seen.turns += 1
			seen.blast_s = w.clock.time_s())
	var sailors := SimStandIn.new(w, ["engineering"])
	var quiet := 0.0
	var second := 0
	var player := {"at": "control_room", "busy": 0}
	while b.alive and second < LONGEST_S and quiet < 420.0:
		for i in 5:
			w.tick()
		second += 1
		quiet = 0.0 if escorts.any(func(e: SimShip) -> bool: return e.hunting() and not e.sunk) or not w.ordnance.charges.is_empty() else quiet + 1.0
		if job.mend:
			sailors.step()
		if job.hands > 0:
			_work(w, player)
		if second % 5 == 1 and not sailors._catching:
			_steer(w, job.crew, second, seen)
	_results[index] = {"lost": not b.alive, "s": float(second), "why": b.lost_reason, "hull": b.hull, "patterns": float(w.stats.patterns), "escorts": float(escorts.size()), "with": escorts.map(func(e: SimShip) -> String: return e.spec_id), "area": w.scenario_id, "closest": w.stats.closest_charge_m}


## A second of one player's work: the nearest worst thing first, a quarter of a minute to get to another room.
func _work(w: SimWorld, player: Dictionary) -> void:
	player.busy -= 1
	if player.busy > 0:
		return
	var rooms := w.boat.compartments
	var here: Dictionary = rooms[player.at]
	if here.fire > 0.0:
		w.command("lend_hand", {"target": player.at})
	elif here.leak > 0.0:
		w.command("tighten", {"compartment": player.at})
	else:
		var worst := 0.0
		for id: String in rooms:
			var trouble: float = rooms[id].fire + rooms[id].leak * 4.0
			if trouble > worst:
				worst = trouble
				player.at = id
				player.busy = 15


func _steer(w: SimWorld, crew: String, second: int, seen: Dictionary) -> void:
	if second == 1 or crew == "still" and not w.boat.silent:
		w.command("silent_running", {"on": crew != "careless"})
		w.command("telegraph", {"order": "half" if crew == "careless" else "silent"})
		var floor_m := w.chart_depth(w.boat.x, w.boat.y) - 9.0
		w.command("depth", {"depth_m": minf(floor_m, 30.0 if crew == "careless" else (60.0 if crew == "still" else 80.0))})
	if crew != "sensible":
		return
	var now := w.clock.time_s()
	var s := w.snapshot(["contacts", "boat", "damage"])
	var near := {}
	for c: Dictionary in s.contacts:
		if c.status in ["tracked", "fading"] and (near.is_empty() or c.range_m < near.range_m) and "sound" in c.sources:
			near = c
	# A burst of speed while the sea is still in uproar and nobody can hear it, then silence again.
	var loud: bool = now - seen.blast_s < 30.0
	w.command("silent_running", {"on": not loud})
	w.command("telegraph", {"order": "half" if loud else ("slow" if w.boat.water_t() > 6.0 else "silent")})
	if not near.is_empty() and (loud or second % 60 == 1):
		var turn: float = [0.0, 60.0, -60.0][seen.turns % 3]
		w.command("helm", {"heading_deg": SimTestCrew.off_shore(w, SimUnits.wrap360(near.bearing_deg + 180.0 + turn))})
	w.command("depth", {"depth_m": minf(w.boat.spec().test_depth_m * (0.5 + 0.5 * w.boat.hull), w.chart_depth(w.boat.x, w.boat.y) - 9.0) if w.boat.hull < 0.6 else minf(80.0, w.chart_depth(w.boat.x, w.boat.y) - 9.0)})
