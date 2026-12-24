extends SceneTree
## Plays many engagements with simulated crews and reports how each way of playing fares.
##   godot --headless --script res://sim/crew/run_engagements.gd -- [runs=40] [seed=1] [boat=t_class] [difficulty=normal] [only=first_contact] [threads=4] [stay=900] [date=1944-02-10] [skill=0.5] [losses] [trace]

const POLICIES := SimTestCrew.LEANINGS
const SITUATIONS := "res://sim/tests/situations/"

var _jobs: Array = []
var _results: Array = []
var _stay := 900.0
var _date := ""
var _skill := 0.5
var _first_seed := 1


func _initialize() -> void:
	var options := {"runs": "40", "boat": "t_class", "difficulty": "normal", "only": "", "threads": "-1", "stay": "900", "date": "", "skill": "0.5", "seed": "1", "policies": ",".join(POLICIES)}
	var trace := false
	for arg in OS.get_cmdline_user_args():
		if "=" in arg:
			options[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
		trace = trace or arg == "trace"
	_stay = float(options.stay)
	_date = options.date
	_skill = float(options.skill)
	_first_seed = int(options.seed)
	var table := play_all(int(options.runs), options.boat, options.difficulty, options.only, trace, int(options.threads), options.policies.split(","))
	report(table)
	if "losses" in OS.get_cmdline_user_args():
		for i in _jobs.size():
			var r: Dictionary = _results[i]
			if r.result == "lost":
				print("LOST %s %s seed %d at %d s: %s Found at %d s, %d charges, fired %d, sank %s; hunters near: %s" % [_jobs[i].name, _jobs[i].policy, _jobs[i].seed, r.time_s, r.reasons[0], r.stats.first_detected_s, r.stats.charges, r.stats.fired, r.stats.sunk_names, r.hunters])
	quit()


func play_all(runs: int, boat: String, difficulty: String, only: String, trace: bool = false, threads: int = -1, policies: Array = POLICIES) -> Dictionary:
	for kind in ["boats", "ships", "weapons", "scenarios"]:
		for id in SimData.ids(kind):
			SimData.record(kind, id)
	var situations := {}
	for id in SimData.ids("scenarios"):
		if not SimData.scenario(id).get("training", false):
			situations[id] = SimData.scenario(id)
	for file in DirAccess.get_files_at(SITUATIONS):
		if file.ends_with(".json"):
			situations[file.get_basename()] = JSON.parse_string(FileAccess.get_file_as_string(SITUATIONS + file))
	for name in situations:
		if only != "" and only != name:
			continue
		for policy in policies:
			for i in runs:
				_jobs.append({"name": name, "data": situations[name], "policy": policy, "seed": _first_seed + i, "boat": boat, "difficulty": difficulty, "trace": trace, "stay": _stay})
	_results.resize(_jobs.size())
	if trace:
		for i in _jobs.size():
			_play(i)
	else:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_play, _jobs.size(), threads, true))
	var table := {}
	for i in _jobs.size():
		table.get_or_add(_jobs[i].name, {}).get_or_add(_jobs[i].policy, []).append(_results[i])
	return table


func _play(index: int) -> void:
	var job: Dictionary = _jobs[index]
	var world := SimWorld.create(job.name, {"scenario_data": job.data, "seed": job.seed, "boat": job.boat, "difficulty": job.difficulty, "date": _date})
	for id: String in world.skills:
		world.skills[id] = _skill
	if job.trace:
		print("=== %s %s %d" % [job.name, job.policy, job.seed])
		world.event_raised.connect(_print_event.bind(world))
	var limit: float = job.data.stakes.get("time_limit_s", 12000.0)
	var crew := SimTestCrew.new(world, job.policy)
	crew.stay_s = job.stay
	while world.outcome.is_empty() and world.clock.time_s() < limit:
		for i in 5:
			world.tick()
		crew.step()
	if world.outcome.is_empty():
		world._finish("escaped", "Still at sea", [])
	_results[index] = world.outcome
	_results[index].changes = crew.changes
	_results[index].hunters = world.ships.filter(func(s: SimShip) -> bool: return s.is_hunter() and not s.sunk and world.distance_to(s) < 5000.0).map(func(s: SimShip) -> String: return s.spec_id)


func _print_event(e: Dictionary, world: SimWorld) -> void:
	if e.type in ["asdic_ping", "charge_splash", "tube_ready"]:
		return
	var near := ""
	for s: SimShip in world.ships:
		near += " %s:%s/%dm/%dkn/s%d" % [s.id, s.state, world.distance_to(s), s.speed, s.sigma]
	print("%5d %-18s %s %s | d%.0f w%.0f v%.1f b%.2f h%.2f n%.0f%s" % [e.t, e.type, e.text, "%.0fm" % e.distance_m if e.has("distance_m") else "", world.boat.depth, world.boat.flood_t, world.boat.speed, world.boat.battery, world.boat.hull, world.boat.noise_db, near])


func report(table: Dictionary) -> void:
	print("%-22s %-8s %6s %4s %5s %6s %6s %6s %6s %5s %7s" % ["situation", "response", "score", "+-", "lost", "target", "escort", "found", "drops", "min", "changes"])
	for name in table:
		var best := ""
		var top := -1.0
		for policy in table[name]:
			var runs: Array = table[name][policy]
			var sum := {"score": 0.0, "lost": 0.0, "target": 0.0, "escort": 0.0, "found": 0.0, "time": 0.0, "closest": 0.0, "changes": 0.0}
			for r in runs:
				sum.score += r.score
				sum.lost += 1.0 if r.result == "lost" else 0.0
				sum.target += 1.0 if "target" in r.stats.sunk else 0.0
				sum.escort += 1.0 if r.stats.sunk.any(func(id: String) -> bool: return id != "target") else 0.0
				sum.found += 1.0 if r.stats.detected > 0 else 0.0
				sum.closest += r.stats.patterns
				sum.changes += r.changes
				sum.time += r.time_s / 60.0
			var n := float(runs.size())
			var spread := 0.0
			for r in runs:
				spread += pow(r.score - sum.score / n, 2.0)
			print("%-22s %-8s %6.1f %4.1f %4.0f%% %5.0f%% %5.0f%% %5.0f%% %6.1f %5.0f %7.1f" % [name, policy, sum.score / n, sqrt(spread / maxf(1.0, n * (n - 1.0))), sum.lost / n * 100, sum.target / n * 100, sum.escort / n * 100, sum.found / n * 100, sum.closest / n, sum.time / n, sum.changes / n])
			if sum.score / n > top:
				top = sum.score / n
				best = policy
		print("%-14s best: %s" % [name, best])
