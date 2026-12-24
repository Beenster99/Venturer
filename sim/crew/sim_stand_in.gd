class_name SimStandIn
extends RefCounted
## Sailors who run a station nobody is at. They know only the snapshot and use the same orders as a
## player. They keep their station's routine going on the orders last given: they never pick a target,
## choose a course or depth, or fire. Those are the crew's to decide.
##
##   var hand := SimStandIn.new(world, ["helm", "engineering"])
##   hand.step()        # once a simulated second, or more often; it paces itself

const PACE_S := 3.0
const SECTIONS := ["clock", "boat", "systems", "damage", "contacts", "weapons", "solution", "periscope", "threat", "environment", "noise", "evidence"]

var world: SimWorld
var stations: Array = []
var player := 0

var _next_s := -1.0
var _s := {}
var _now := 0.0
var _catching := false
var _marked_at := -99.0
var _said := {}


func _init(for_world: SimWorld, at_stations: Array = ["helm", "sensors", "attack", "engineering"]) -> void:
	world = for_world
	stations = at_stations


func step() -> void:
	_now = world.clock.time_s()
	if _now < _next_s or not world.outcome.is_empty():
		return
	_next_s = _now + PACE_S
	_s = world.snapshot(SECTIONS)
	if "engineering" in stations:
		_engineering()
	if "sensors" in stations and not world.assist.hydrophone:
		_order("hydrophone_sweep", {"on": true})
	if "attack" in stations:
		_attack_station()


## Gives an order once, not every few seconds.
func _order(name: String, args: Dictionary = {}) -> bool:
	var key := name + (str(args.get("compartment", args.get("target", args.get("tube", "")))))
	if _said.has(key) and _said[key][0] == args and _now - _said[key][1] < 30.0:
		return true
	var ok: bool = world.command(name, args, player).ok
	if ok:
		_said[key] = [args.duplicate(), _now]
	return ok


# --- the picture ------------------------------------------------------------

func _live_contacts() -> Array:
	return _s.contacts.filter(func(c: Dictionary) -> bool: return c.status in ["tracked", "fading"])


func _escort_odds(c: Dictionary) -> float:
	var odds := 0.0
	for m in c.matches:
		if SimData.ship(m.ship_id).type == "escort":
			odds += m.likelihood
	return odds


func _hunter() -> Dictionary:
	var best := {}
	for c in _live_contacts():
		if _escort_odds(c) > 0.55 and (best.is_empty() or c.range_m < best.range_m):
			best = c
	return best


func _prey() -> Dictionary:
	var best := {}
	for c in _live_contacts():
		if _escort_odds(c) < 0.45 and not _let_go(c) and (best.is_empty() or c.identity > best.identity):
			best = c
	return best


## Those the laws of war protect, and those not worth a torpedo.
func _let_go(c: Dictionary) -> bool:
	if c.identity < 0.5 or c.matches.is_empty():
		return false
	var spec := SimData.ship(c.matches[0].ship_id)
	return spec.has("protected") or spec.draught_m < 2.5


func _threatened() -> bool:
	return _s.threat.level in ["hunted", "under_attack"]


# --- engineering ------------------------------------------------------------

func _engineering() -> void:
	var y: Dictionary = _s.systems
	if y.q_tank > 0.9 and _s.boat.depth_m > _s.boat.periscope_depth_m - 1.0:
		_order("q_tank", {"flood": false})
	var water := _water_aboard()
	_catch_her(y)
	var hunted := _threatened()
	for c in _s.damage.compartments:
		var wanted: bool = c.water_t > 0.3 and (not hunted or water > 5.0 or _s.boat.surfaced)
		if wanted != c.pump:
			_order("bilge_pump", {"compartment": c.id, "on": wanted})
	var free: int = _s.damage.teams_free
	if free <= 0:
		return
	var jobs: Array = []
	for c in _s.damage.compartments:
		if c.fire > 0.0 and c.teams == 0:
			jobs.append([4.0 + c.fire, c.id])
		elif c.leak_tps > 0.0 and c.teams == 0:
			jobs.append([2.0 + c.leak_tps * 20.0, c.id])
	var matters := {"motors": 1.9, "after_planes": 1.7, "steering": 1.6, "fore_planes": 1.4, "ballast_pump": 1.4, "battery": 1.4, "hydrophone": 1.3, "hp_air": 1.3, "tubes": 1.0}
	for e in _s.damage.equipment:
		if e.condition < 0.9 and e.teams == 0 and (not hunted or not e.works):
			jobs.append([matters.get(e.id, 0.7) * (1.0 if not e.works else 0.4), e.id])
	jobs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for job in jobs.slice(0, free):
		_order("repair", {"target": job[1], "teams": 1})


func _water_aboard() -> float:
	var water := 0.0
	for c in _s.damage.compartments:
		water += c.water_t
	return water


## She is sinking and the planes cannot hold her: speed first, then air in the tanks.
func _catch_her(systems: Dictionary) -> void:
	var b: Dictionary = _s.boat
	if b.surfaced or b.ordered_depth_m == null:
		return
	var below: float = b.depth_m - maxf(b.ordered_depth_m, b.periscope_depth_m)
	var heavy := _water_aboard() > 15.0
	if below > (4.0 if heavy else 9.0) and b.depth_rate_mps > 0.02:
		_catching = true
		world.command("silent_running", {"on": false}, player)
		world.command("telegraph", {"order": "full" if b.depth_m > b.test_depth_m else "half"}, player)
		# A battered hull gives way sooner, so there is less room to wait and see.
		if b.depth_m > b.test_depth_m * ((0.8 if heavy else 0.96) + 0.17 * _s.damage.hull) and not systems.blowing:
			world.command("main_vents", {"open": false}, player)
			world.command("blow_main", {"on": true}, player)
	elif _catching:
		if systems.blowing and b.depth_rate_mps < -0.3:
			world.command("blow_main", {"on": false}, player)
		if below < 3.0:
			_catching = false
			world.command("main_vents", {"open": true}, player)
			_said.clear()


# --- attack team ------------------------------------------------------------

## Keeps the plot of the chosen target fresh while a periscope is up, and the angle worked out.
func _attack_station() -> void:
	var f: Dictionary = _s.solution
	if f.contact == null:
		return
	if _s.periscope.usable and _s.periscope.on_contact == f.contact and _now - _marked_at > 25.0:
		_marked_at = _now
		world.command("observe", {}, player)
	if not f.inputs.is_empty() and world.assist.plot:
		world.command("solve", {}, player)
