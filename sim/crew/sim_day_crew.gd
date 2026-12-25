class_name SimDayCrew
extends RefCounted
## Two or three simulated players running the boat through a day. Each can be in one place doing one
## job at a time and has to walk between compartments. It shows whether so few can keep up: how busy
## they are, how long urgent work waits, and whether anything is left undone.
## They work the engines and the torpedo loading by hand; sailors keep the routine jobs.

const PLACES := {"tube_space": 0, "stowage": 1, "messes": 2, "wardroom": 3, "control_room": 4, "conning_tower": 4, "engine_room": 5, "motor_room": 6, "after_ends": 7}
const WALK_S := 7.0          ## from one compartment to the next
const URGENT := 5.0
const QUIET_S := 900.0

var world: SimWorld
var people: Array = []       ## {place, job, busy_s, worked_s}
var jobs := {}               ## key -> {key, place, need, since, by}
var waits: Array = []        ## seconds each urgent job waited for somebody
var done := {}               ## kind of job -> how many
var longest_wait := {}       ## kind of job -> seconds
var lowest := {"battery": 1.0, "air": 1.0, "fuel": 1.0, "hp_air": 1.0}
var problems: Array = []
var charged_h := 0.0

var _s := {}
var _now := 0.0
var _quiet_until := 0.0
var _leg := 0
var _look_due := 600.0
var _told := {}
var _captain: SimTestCrew     ## fights the boat while there is danger; that is one player's whole attention


func _init(for_world: SimWorld, count: int) -> void:
	world = for_world
	_captain = SimTestCrew.new(world, "hide")
	_captain.stations = []
	for i in count:
		people.append({"place": 4, "job": "", "busy_s": 0.0, "worked_s": 0.0})
	world.command("assist", {"job": "tubes", "on": false})
	world.command("assist", {"job": "engines", "on": false})


## Once a simulated second.
func step() -> void:
	_now = world.clock.time_s()
	if _now < _quiet_until and not world.boat.surfaced():
		_captain.step()
	if world.tick_second % 5 == 1:
		_s = world.snapshot(["boat", "systems", "damage", "contacts", "weapons", "threat", "environment", "route", "machinery"])
		_notice_work()
		_captain._s = _s if not _captain._s.has("noise") else _captain._s.merged(_s, true)
		_captain._now = _now
		_captain._catch_her(_s.systems)
	for i in people.size():
		_work(i)
	for key in lowest:
		lowest[key] = minf(lowest[key], world.boat.get(key))
	if world.machinery.charge_share() > 0.0:
		charged_h += 1.0 / 3600.0


func _want(key: String, place: String, need: float) -> void:
	if jobs.has(key):
		jobs[key].need = need
	else:
		jobs[key] = {"key": key, "place": place, "need": need, "since": _now, "by": -1}


# --- what needs doing -------------------------------------------------------

func _notice_work() -> void:
	var before := jobs.keys()
	var wanted := {}
	var b: Dictionary = _s.boat
	var y: Dictionary = _s.systems
	var close: bool = _s.contacts.any(func(c: Dictionary) -> bool: return c.status == "tracked" and c.range_m < 5000.0)
	if close or _s.threat.level in ["hunted", "under_attack"]:
		_quiet_until = _now + QUIET_S
	var hiding: bool = _now < _quiet_until
	var dark: bool = _s.environment.daylight < 0.25
	var on_top: bool = dark and not hiding
	for c in _s.damage.compartments:
		if c.fire > 0.0:
			wanted["fire " + c.id] = [c.id, 10.0]
		elif c.leak_tps > 0.0:
			wanted["leak " + c.id] = [c.id, 8.0]
		if c.water_t > 0.5 and not c.pump:
			wanted["pump " + c.id] = ["control_room", 6.0]
		if not c.power and c.fire < 0.35:
			wanted["breaker " + c.id] = [c.id, 6.0]
	for e in _s.damage.equipment:
		if e.condition < 0.8:
			wanted["mend " + e.id] = [e.compartment, 4.0 if not e.works else 2.0]
	if b.surfaced != on_top:
		wanted["surface" if on_top else "dive"] = ["control_room", 9.0 if hiding or not dark else 5.0]
	if b.surfaced and on_top:
		for side in ["port", "starboard"]:
			var m: Dictionary = _s.machinery[side]
			var electric: bool = _s.machinery.drive == "electric"
			var mode := "charge" if y.battery < 0.97 else ("drive" if electric else "off")
			if m.diesel == "stopped":
				wanted["start " + side] = ["engine_room", 5.0]
			elif m.diesel == "running" and (not (m.clutch or electric) or m.motor != mode):
				wanted["connect " + side] = ["motor_room", 5.0]
		if y.hp_air < 0.9 and not y.compressor:
			wanted["compressor on"] = ["motor_room", 3.0]
	if y.compressor and (y.hp_air > 0.99 or not b.surfaced):
		wanted["compressor off"] = ["motor_room", 6.0]
	if hiding and not b.surfaced:
		wanted["command"] = ["control_room", 9.5]
	elif SimTestCrew.off_shore(world, world.boat.heading) != world.boat.heading or world.boat.bottomed:
		wanted["shoal"] = ["control_room", 9.5]
	elif not _s.route.following:
		wanted["route"] = ["control_room", 3.0]
	var pace := "silent" if hiding else ("half" if on_top else "slow")
	if not hiding and b.telegraph != pace and not (b.surfaced != on_top):
		wanted["telegraph"] = ["control_room", 5.0]
	var depth: float = minf(60.0, _s.environment.chart_depth_m - 12.0) if hiding else b.periscope_depth_m
	if not hiding and not b.surfaced and not on_top and (b.ordered_depth_m == null or absf(b.ordered_depth_m - depth) > 4.0):
		wanted["depth"] = ["control_room", 6.0]
	if not b.surfaced and not hiding and not dark and _now > _look_due:
		wanted["look round"] = ["control_room", 4.0]
	if not hiding:
		for t in _s.weapons.tubes:
			if t.kind == "internal" and (t.state == "loading" or (t.state == "empty" and _s.weapons.reloads > 0)):
				wanted["load"] = ["stowage", 2.5]
				break
	for key in wanted:
		_want(key, wanted[key][0], wanted[key][1])
	for key in before:
		if not wanted.has(key) and jobs[key].by < 0:
			jobs.erase(key)
	for key in jobs:
		var kind: String = key.get_slice(" ", 0)
		var waited: float = _now - jobs[key].since if jobs[key].by < 0 else 0.0
		longest_wait[kind] = maxf(longest_wait.get(kind, 0.0), waited)


# --- doing it ---------------------------------------------------------------

func _work(i: int) -> void:
	var p: Dictionary = people[i]
	if p.busy_s > 0.0:
		p.busy_s -= 1.0
		p.worked_s += 1.0
		return
	if p.job != "" and jobs.has(p.job):
		if not _carry_on(i, p.job):
			var kind: String = p.job.get_slice(" ", 0)
			done[kind] = done.get(kind, 0) + 1
			jobs.erase(p.job)
			p.job = ""
		p.worked_s += 1.0
		return
	p.job = ""
	var best := ""
	var worth := -INF
	for key in jobs:
		var job: Dictionary = jobs[key]
		if job.by >= 0:
			continue
		var away: float = absf(PLACES[job.place] - p.place) * WALK_S
		var value: float = job.need - away * 0.02 + (_now - job.since) * 0.002
		if value > worth:
			worth = value
			best = key
	if best == "":
		return
	var job: Dictionary = jobs[best]
	job.by = i
	if job.need >= URGENT:
		waits.append(_now - job.since)
	p.job = best
	p.busy_s = absf(PLACES[job.place] - p.place) * WALK_S + 4.0
	p.place = PLACES[job.place]


## One second of a job. False once it is finished.
func _carry_on(i: int, key: String) -> bool:
	var kind := key.get_slice(" ", 0)
	var what := key.trim_prefix(kind + " ")
	var player := i + 1
	# Anything more pressing pulls people off slow work.
	if kind in ["mend", "load"] and jobs.values().any(func(j: Dictionary) -> bool: return j.by < 0 and j.need >= URGENT):
		jobs[key].by = -1
		people[i].job = ""
		return true
	match kind:
		"command":
			return _now < _quiet_until and not world.boat.surfaced()
		"fire", "leak", "mend":
			world.command("tighten" if kind == "leak" else "lend_hand", {"compartment" if kind == "leak" else "target": what}, player)
			world.command("repair", {"target": what, "teams": 1}, player)
			var c: Dictionary = world.boat.compartments.get(what, {})
			if kind == "fire":
				return c.fire > 0.0
			if kind == "leak":
				return c.leak > 0.0
			return world.boat.condition(what) < 0.9
		"pump":
			world.command("bilge_pump", {"compartment": what, "on": true}, player)
		"breaker":
			world.command("breaker", {"compartment": what, "on": true}, player)
		"surface", "dive":
			if kind == "dive":
				world.command("silent_running", {"on": false}, player)
			world.command(kind, {}, player)
			people[i].busy_s = 60.0
		"start":
			world.command("diesel", {"side": what, "on": true}, player)
			people[i].busy_s = 12.0
		"connect":
			world.command("engine_clutch", {"side": what, "in": true}, player)  # refused in a boat that has none
			world.command("main_motor", {"side": what, "mode": "charge" if world.boat.battery < 0.97 else ("drive" if world.machinery.electric else "off")}, player)
			people[i].busy_s = 4.0
		"compressor":
			world.command("compressor", {"on": what == "on"}, player)
		"shoal":
			world.command("helm", {"heading_deg": SimTestCrew.off_shore(world, world.boat.heading)}, player)
			if world.boat.bottomed:
				world.command("telegraph", {"order": "slow_astern"}, player)
			people[i].busy_s = 60.0
		"route":
			_lay_route(player)
			people[i].busy_s = 40.0
		"telegraph":
			world.command("telegraph", {"order": "silent" if _now < _quiet_until else ("half" if world.boat.surfaced() else "slow")}, player)
		"depth":
			var deep: float = minf(60.0, world.chart_depth(world.boat.x, world.boat.y) - 12.0)
			world.command("depth", {"depth_m": maxf(world.boat.spec().periscope_depth_m, deep if _now < _quiet_until else 0.0)}, player)
		"look":
			world.command("periscope", {"raise": "search"}, player)
			people[i].busy_s = 45.0
			if _told.has("scope up"):
				world.command("periscope", {"raise": "none"}, player)
				_told.erase("scope up")
				_look_due = _now + 1200.0
				people[i].busy_s = 3.0
				return false
			_told["scope up"] = true
			return true
		"load":
			var id := world.tubes.loading
			if id == 0:
				for t in world.tubes.tubes:
					if t.state == "empty" and world.tubes.tube_spec(t.id).kind == "internal":
						id = t.id
						break
			if id == 0 or absf(world.boat.pitch) >= 8.0:
				return false
			if not world.command("tube_work", {"tube": id, "stage": world.tubes.stage_of(world.tubes.tube(id))}, player).ok and world.tubes.loading == 0:
				return false
			return true
	return false


## A box round the patrol area, a leg at a time, turning in towards deeper water if a leg is shallow.
func _lay_route(player: int) -> void:
	for attempt in 4:
		var corner: Array = [[9000.0, 9000.0], [9000.0, -9000.0], [-9000.0, -9000.0], [-9000.0, 9000.0]][_leg % 4]
		_leg += 1
		var least := INF
		for f in 21:
			least = minf(least, world.chart_depth(lerpf(world.boat.x, corner[0], f / 20.0), lerpf(world.boat.y, corner[1], f / 20.0)))
		if least > 45.0:
			world.command("route_set", {"points": corner}, player)
			world.command("route_follow", {"on": true}, player)
			return
	problems.append("no safe leg at %d s" % _now)
