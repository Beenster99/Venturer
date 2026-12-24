class_name SimMachinery
extends SimObject
## Two shafts, each with a diesel, a clutch and a main motor. Sailors work them to the control room's
## order (`SimBoat.propulsion`) until a player takes over; then that order follows the machinery.
## In a diesel-electric boat (`electric`) the diesels only turn generators and the motors always turn
## the shafts: there is no clutch, one engine can drive both, and nothing moves her without the motors.

const SIDES := ["port", "starboard"]
const ONE_SHAFT := 0.75      ## how fast she goes on one shaft of two
const ONE_ENGINE := 0.8      ## a diesel-electric boat on one engine, both shafts turning

const VALVES := ["induction", "exhaust_port", "exhaust_starboard"]
const SHUT_S := 2.0          ## for a sailor to shut each valve

var electric := false
var valves := {"induction": false, "exhaust_port": false, "exhaust_starboard": false}  ## true when open to the sea or sky
var by_tower := false        ## a player keeps the induction shut and lets the engines breathe through the bridge hatch
var shutting_s := 0.0
var under_s := 0.0          ## how long a valve has been open under water

var port := {"diesel": "stopped", "warm": 0.0, "clutch": false, "motor": "drive"}
var starboard := {"diesel": "stopped", "warm": 0.0, "clutch": false, "motor": "drive"}


func side(id: String) -> Dictionary:
	return port if id == "port" else starboard


func step_second(w: SimWorld) -> void:
	var boat := w.boat
	_tend_valves(w)
	var may_run := boat.surfaced() and boat.works("diesels") and boat.fuel > 0.0
	if boat.propulsion != "motor" and not may_run:
		boat.propulsion = "motor"
		w.raise("order_ack", "notice", "Engines stopped. Main motors in hand.", {"command": "propulsion"})
	for id in SIDES:
		var s := side(id)
		if not may_run and s.diesel != "stopped":
			stop_diesel(w, id)
			s.clutch = false
			s.motor = "drive"
		if w.assist.engines:
			_sailors(w, id, boat.propulsion)
		if s.diesel == "starting":
			s.warm += 1.0 / boat.spec().engines.start_s
			if s.warm >= 1.0:
				s.diesel = "running"
				w.raise("engine_started", "info", "%s engine running." % id.capitalize(), {"side": id})
	if not w.assist.engines and may_run:
		boat.propulsion = "diesel_charge" if charge_share() > 0.0 else ("diesel" if diesel_shafts() > 0 else "motor")


func _sailors(w: SimWorld, id: String, order: String) -> void:
	var s := side(id)
	if order == "motor":
		if s.diesel != "stopped":
			stop_diesel(w, id)
		s.clutch = false
		s.motor = "drive"
	elif s.diesel == "stopped":
		start_diesel(id)
	elif s.diesel == "running":
		s.clutch = not electric
		s.motor = _motor_for(order)


func open_valves() -> int:
	return VALVES.filter(func(v: String) -> bool: return valves[v]).size()


## With sailors on the valves, the main vents wait until the last one is shut.
func making_ready(w: SimWorld) -> bool:
	return w.assist.engines and w.boat.surfaced() and open_valves() > 0


## The engines breathe through the induction, or down the tower when every door on the way is open.
func breathes(w: SimWorld) -> bool:
	if valves.induction:
		return true
	return w.rooms.hatch_open and not ["control_room_conning_tower", "control_room_engine_room"].any(func(d: String) -> bool: return w.rooms.doors[d].shut)


func _tend_valves(w: SimWorld) -> void:
	var boat := w.boat
	for id in SIDES:
		if side(id).diesel == "running" and not (breathes(w) and valves["exhaust_" + id]):
			var why := "Her exhaust valve is shut." if not valves["exhaust_" + id] else "No air: the induction is shut, and so is the way up to the bridge."
			stop_diesel(w, id)
			w.raise("engine_stifled", "warning", "%s engine choked. %s" % [id.capitalize(), why], {"side": id})
			boat.compartments.engine_room.smoke = minf(1.0, boat.compartments.engine_room.smoke + 0.2)
			if w.assist.engines:
				boat.propulsion = "motor"
	var idle: bool = diesels_running() == 0 and SIDES.all(func(id: String) -> bool: return side(id).diesel == "stopped")
	if w.assist.engines and open_valves() > 0 and (boat.main_vents_open or idle):
		shutting_s += 1.0
		if shutting_s >= SHUT_S:
			shutting_s = 0.0
			for v: String in VALVES:
				if valves[v]:
					set_valve(w, v, false)
					break
	else:
		shutting_s = 0.0
	if open_valves() == 0 or boat.depth < boat.spec().draught_m + 1.5:
		under_s = 0.0
		return
	var room: Dictionary = boat.compartments.engine_room
	if under_s <= 0.0:
		w.raise("valve_flooding", "alarm", "Water in the engine room! An engine valve is open.", {"compartment": "engine_room"})
	under_s += 1.0
	var size: float = boat.spec().ballast.main_t / 270.0
	room.water = minf(boat.room("engine_room").volume_t, room.water + size * (0.2 * float(valves.induction) + 0.05 * (open_valves() - int(valves.induction))))
	if w.assist.repair and under_s > 8.0:
		for v: String in VALVES:
			set_valve(w, v, false)


func set_valve(w: SimWorld, id: String, open: bool) -> void:
	if valves[id] != open:
		valves[id] = open
		w.raise("valve_moved", "info", "", {"valve": id, "open": open})


func start_diesel(id: String) -> void:
	var s := side(id)
	if s.diesel == "stopped":
		s.diesel = "starting"
		s.warm = 0.0
		valves["exhaust_" + id] = true
		valves.induction = not by_tower


func stop_diesel(w: SimWorld, id: String) -> void:
	var s := side(id)
	var was: String = s.diesel
	s.diesel = "stopped"
	s.warm = 0.0
	if was == "running":
		w.raise("engine_stopped", "info", "%s engine stopped." % id.capitalize(), {"side": id})


## Puts the machinery straight into the state ordered, for the start of a patrol.
func settle(order: String, diesel_electric: bool) -> void:
	electric = diesel_electric
	for id in SIDES:
		var s := side(id)
		s.diesel = "stopped" if order == "motor" else "running"
		s.clutch = order != "motor" and not electric
		valves["exhaust_" + id] = order != "motor"
		valves.induction = order != "motor"
		s.motor = "drive" if order == "motor" else _motor_for(order)


## What a motor does while its diesel runs.
func _motor_for(order: String) -> String:
	return "charge" if order == "diesel_charge" else ("drive" if electric else "off")


func _count(test: Callable) -> int:
	return int(test.call(port)) + int(test.call(starboard))


func diesels_running() -> int:
	return _count(func(s: Dictionary) -> bool: return s.diesel == "running")


func diesel_shafts() -> int:
	if electric:
		return diesels_running()
	return _count(func(s: Dictionary) -> bool: return s.diesel == "running" and s.clutch)


## Shafts running off the battery.
func motor_shafts() -> int:
	if electric:
		return _count(func(s: Dictionary) -> bool: return s.motor != "off") if diesels_running() == 0 else 0
	return _count(func(s: Dictionary) -> bool: return s.motor == "drive" and not (s.diesel == "running" and s.clutch))


## 1 when both engines are charging, half for one.
func charge_share() -> float:
	return _count(func(s: Dictionary) -> bool: return s.diesel == "running" and (s.clutch or electric) and s.motor == "charge") * 0.5


## Share of the ordered speed the turning shafts can give.
func thrust(motor_power: bool) -> float:
	if electric:
		var turning := _count(func(s: Dictionary) -> bool: return s.motor != "off") if motor_power else 0
		return [0.0, ONE_SHAFT, 1.0][turning] * (ONE_ENGINE if diesels_running() == 1 else 1.0)
	var shafts := diesel_shafts() + (motor_shafts() if motor_power else 0)
	return [0.0, ONE_SHAFT, 1.0][mini(shafts, 2)]


func snapshot(w: SimWorld) -> Dictionary:
	var boat := w.boat
	var view := {"sailors": w.assist.engines, "drive": "electric" if electric else "direct", "valves": valves.duplicate(), "by_tower": by_tower and not valves.induction}
	for id in SIDES:
		var s := side(id)
		var driven: bool = (s.motor != "off" and boat.powered("motors")) if electric else (s.diesel == "running" and s.clutch) or (s.motor == "drive" and boat.powered("motors"))
		view[id] = {"on": s.diesel != "stopped", "diesel": s.diesel, "clutch": s.clutch, "motor": s.motor, "turning": driven and absf(boat.speed) > 0.3,
			"rpm": absf(boat.speed) * (24.0 if boat.surfaced() else 30.0) if driven else 0.0, "engine_rpm": 0.0 if s.diesel == "stopped" else 180.0 * (s.warm if s.diesel == "starting" else 1.0) + absf(boat.speed) * 12.0 * float(s.clutch or electric)}
	var rate := boat.charge_now(self)
	view.charge_per_h = rate
	view.hours_to_full = hours_to_full(boat) if rate > 0.0 else null
	return view


## Charging tails off as the battery fills, so this adds it up in steps.
func hours_to_full(boat: SimBoat) -> float:
	var level := boat.battery
	var full := boat.condition("battery") - 0.02
	var hours := 0.0
	while level < full and hours < 48.0:
		level += maxf(boat.charge_rate(charge_share(), level) - boat.spec().battery.hotel_per_hour, 0.001) * 0.25
		hours += 0.25
	return hours


## A patrol saved before there were valves comes back with them as the engines need them.
func _restored() -> void:
	for id in SIDES:
		if side(id).diesel != "stopped":
			valves["exhaust_" + id] = true
			valves.induction = not by_tower
