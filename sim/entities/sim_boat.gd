class_name SimBoat
extends SimObject
## The submarine: movement, ballast, battery, air, noise, damage and repairs.
## A purpose-built model tuned for clear cause and effect, not a naval architect's one.

const Q_BLOW_M := 20.0       ## the sailors blow the Q tank on passing this
const GRAVITY := 9.81
const PLANE_LIMIT := 25.0
const RUDDER_LIMIT := 30.0
const DEPTH_CHARGE_LEAK := 0.35

var spec_id := "t_class"
var fit := {}                ## her name and refits, see SimData.fitted
var x := 0.0
var y := 0.0
var heading := 0.0
var turn_rate := 0.0
var speed := 0.0            ## knots, negative astern
var depth := 4.5
var heave := 0.0            ## metres a second from weight alone, positive down
var depth_rate := 0.0
var pitch := 0.0
var roll := 0.0

var telegraph := "stop"
var propulsion := "motor"
var rudder := 0.0
var rudder_order := 0.0
var heading_order := 0.0
var auto_helm := true
var fore_planes := 0.0
var after_planes := 0.0
var fore_order := 0.0
var after_order := 0.0
var depth_order := 4.5
var auto_depth := true
var pitch_bias := 0.0

var main_ballast := 0.0
var main_vents_open := false
var blowing := false
var rising := false          ## ordered to the surface: she drives up, blows near the top, and the blower finishes the tanks
var blower := false          ## the low-pressure blower, which needs no stored air but works only near the surface
var q_tank := 0.0
var q_flood := false
var q_by_hand := false      ## a player flooded it, so blowing it again is his affair
var trim_t := 0.0           ## tonnes heavy
var trim_moment := 0.0      ## positive is heavy forward
var trim_pump := "off"
var trim_auto := true
var compressor := false
var silent := false

var battery := 1.0
var battery_load := 0.0     ## fraction an hour
var fuel := 1.0
var hp_air := 1.0
var air := 1.0

var hull := 1.0
var stress := 0.0
var creak_t := 0.0
var saving_s := 0.0          ## how long she has been falling with nobody doing anything; below nothing, the sailors are blowing
var flood_t := 0.0           ## tonnes of water inside, weighed once a second
var flood_moment := 0.0
var hand_steering := false
var hand_planes := false
var compartments := {}      ## id -> {water, leak, pump, teams, hand, fire, smoke, power}
var equipment := {}         ## id -> {condition, teams, hand}
var noise_db := 100.0
var noise_causes: Array = []
var cavitating := false
var alive := true
var lost_reason := ""
var was_surfaced := true
const LIFT_OFF_T := 6.0
var bottomed := false
var aground := false         ## held by a shoal; cleared when she moves again
var held_s := 0.0            ## how long the ground has held her with a speed ahead ordered
var aground_told_s := -INF
var bumped_s := -INF         ## when she last struck the bottom
var measured_layer := false
var depth_reported := true
var heading_reported := true
var transient_db := 0.0     ## short bangs and clangs, fading

var _spec := {}
var _surfaced_speeds := {}
var _submerged_speeds := {}
var _drain_k := 0.0
var _drain_n := 3.0
var _layout := {}           ## compartment id -> its data
var _gear := {}             ## equipment id -> its data


func setup(id: String, fitting: Dictionary = {}) -> void:
	spec_id = id
	fit = fitting
	_restored()
	for c in _spec.compartments:
		compartments[c.id] = {"water": 0.0, "leak": 0.0, "pump": false, "teams": 0, "hand": 0.0, "fire": 0.0, "smoke": 0.0, "power": true}
	for e in _spec.equipment:
		equipment[e.id] = {"condition": 1.0, "teams": 0, "hand": 0.0}


func _restored() -> void:
	_spec = SimData.fitted(spec_id, fit)
	_surfaced_speeds = _spec.speeds.surfaced
	_submerged_speeds = _spec.speeds.submerged
	var e: Array = _spec.battery.endurance
	_drain_n = log(e[0][1] / e[1][1]) / log(e[1][0] / e[0][0])
	_drain_k = 1.0 / (e[1][1] * pow(e[1][0], _drain_n))
	for c in _spec.compartments:
		_layout[c.id] = c
	for item in _spec.equipment:
		_gear[item.id] = item


func spec() -> Dictionary:
	return _spec


func works(id: String) -> bool:
	return equipment[id].condition > 0.35 and powered(id)


## Hand-worked gear needs no current. Electrical gear needs its compartment's breaker in.
func powered(id: String) -> bool:
	return not _gear[id].get("electric", false) or compartments[_gear[id].compartment].power


func room(id: String) -> Dictionary:
	return _layout[id]


## How fast hands can work in a compartment: foul air and smoke both slow them.
func work_rate(id: String) -> float:
	return (0.45 if silent else 1.0) * crew_factor() * (1.0 - compartments[id].smoke * 0.6)


func wear(w: SimWorld, id: String, amount: float) -> void:
	var before := works(id)
	equipment[id].condition = maxf(0.0, equipment[id].condition - amount)
	if before and not works(id):
		w.raise("equipment_damaged", "warning", "%s out of action." % _gear[id].name, {"equipment": id, "compartment": _gear[id].compartment})


func condition(id: String) -> float:
	return equipment[id].condition


func surfaced() -> bool:
	return depth < _spec.awash_depth_m - (0.4 if was_surfaced else ON_TOP_M)  # lying just awash she is one or the other, not both by turns


func water_t() -> float:
	return flood_t


func _weigh_water() -> void:
	flood_t = 0.0
	flood_moment = 0.0
	for id in compartments:
		var water: float = compartments[id].water
		flood_t += water
		flood_moment += water * _layout[id].arm
	flood_moment /= _spec.ballast.main_t * 0.12


## Crew performance falls as the air goes foul.
func crew_factor() -> float:
	return clampf(0.45 + air * 1.4, 0.45, 1.0)


func speed_for(order: String) -> float:
	return speed_in(order, propulsion if surfaced() else "motor")


## Speed for a telegraph order on "motor", "diesel" or "diesel_charge", with the battery and machinery as they are now.
func speed_in(order: String, mode: String) -> float:
	if order == "stop":
		return 0.0
	var on_diesels := mode != "motor"
	var table := _surfaced_speeds if on_diesels else _submerged_speeds
	var wanted: float = table[order]
	if mode == "diesel_charge":
		wanted *= 0.7
	var machine := condition("diesels") if on_diesels else condition("motors")
	if _spec.engines.get("drive", "") == "electric":
		machine = minf(machine, condition("motors"))
	wanted *= sqrt(clampf(machine, 0.0, 1.0))
	if not on_diesels:
		wanted *= clampf(battery / 0.04, 0.0, 1.0)
		# A nearly flat battery cannot give the current for high speed.
		var most := lerpf(4.0, table.full, clampf(battery / 0.3, 0.0, 1.0))
		wanted = clampf(wanted, -most, most)
	return wanted


func battery_drain(knots: float) -> float:
	return _drain_k * pow(absf(knots), _drain_n) + _spec.battery.hotel_per_hour


## Share of the fuel burnt in an hour at a surface speed. Charging burns more on top of this.
func fuel_drain(knots: float) -> float:
	return pow(absf(knots) / _spec.fuel_range_at_kn, 2.0) * _spec.fuel_range_at_kn / _spec.fuel_range_nm


## Share of the battery put back in an hour, tailing off as it fills.
func charge_rate(share: float, level: float) -> float:
	return share * minf(1.0, (1.05 - level) * 3.0) / _spec.battery.charge_hours


func charge_now(machinery: SimMachinery) -> float:
	var share := machinery.charge_share()
	if share <= 0.0:
		share = 0.175 * machinery.diesel_shafts()  # the motors float on the line and take a little
	return charge_rate(share, battery) if battery < condition("battery") else 0.0


func turning_radius() -> float:
	return _spec.turning_radius_surfaced_m if surfaced() else _spec.turning_radius_submerged_m


func step(w: SimWorld, dt: float) -> void:
	_move(w, dt)
	_ballast(w, dt)
	_vertical(w, dt)
	transient_db = maxf(0.0, transient_db - dt * 3.0)


## Slower business, once a second.
func step_second(w: SimWorld) -> void:
	_stores(w)
	_flooding(w)
	_pressure(w)
	_save_her(w)
	_repairs(w)
	_noise(w)
	_report(w)


# --- movement ---------------------------------------------------------------

## The speed that the telegraph's order comes to, with the engines, motors and battery as they are now. She takes a minute or two to get there.
func ordered_speed(w: SimWorld) -> float:
	var on_diesels := w.machinery.diesel_shafts() > 0 and surfaced()
	var wanted := speed_in(telegraph, propulsion if on_diesels else "motor") * w.machinery.thrust(powered("motors"))
	if on_diesels:
		return wanted
	var most := w.battery.top_knots(self)
	return clampf(wanted, -most, most)


func _move(w: SimWorld, dt: float) -> void:
	var on_diesels := w.machinery.diesel_shafts() > 0 and surfaced()
	var wanted := ordered_speed(w) if on_diesels or w.battery.regroup_s <= 0.0 else 0.0
	if bottomed:
		wanted = minf(wanted, 0.0) if depth < _spec.periscope_depth_m + 8.0 else 0.0  # she can back off a shoal, not out of deep mud
	var tau: float = _spec.acceleration_time_s * (0.6 if absf(wanted) < absf(speed) else 1.0)
	speed += (wanted - speed) * dt / tau
	if auto_helm:
		var error := SimUnits.wrap180(heading_order - heading)
		rudder_order = clampf(error * 2.2 - turn_rate * 28.0, -RUDDER_LIMIT, RUDDER_LIMIT) * (1.0 if speed >= 0.0 else -1.0)
	var rudder_speed := 1.4 if hand_steering else 4.0 * clampf(condition("steering"), 0.12, 1.0)
	rudder = move_toward(rudder, rudder_order, rudder_speed * dt)
	var turn_wanted := rad_to_deg(speed * SimUnits.KN_TO_MPS / turning_radius()) * rudder / RUDDER_LIMIT
	turn_rate += (turn_wanted - turn_rate) * dt / 7.0
	heading = SimUnits.wrap360(heading + turn_rate * dt)
	var ahead := speed * SimUnits.KN_TO_MPS * cos(deg_to_rad(pitch)) * dt
	var next_x := x + sin(deg_to_rad(heading)) * ahead
	var next_y := y + cos(deg_to_rad(heading)) * ahead
	var water := w.chart_depth(next_x, next_y)
	var blocked: bool = water < _spec.draught_m and water <= w.chart_depth(x, y)
	if blocked:
		_run_aground(w)
	else:
		x = next_x
		y = next_y
	_feel_ground(w, blocked or bottomed and depth < _spec.periscope_depth_m + 8.0, dt)
	var sea: float = w.environment.sea_state if surfaced() else 0.0
	var beam_on := absf(sin(deg_to_rad(heading - w.environment.wind_deg)))
	roll = turn_rate * speed * 0.35 + sin(w.clock.time_s() * 0.85) * sea * (0.4 + beam_on * 1.6)


func _run_aground(w: SimWorld) -> void:
	var way := absf(speed) * SimUnits.KN_TO_MPS
	speed = 0.0
	if way > 0.6:
		_strike(w, 0.03 * way)
		_say_aground(w)


## She may slide on too gently to feel it. Somebody says so once the ground has held her for some seconds, and again each minute
## while the engines go on driving her ahead.
func _feel_ground(w: SimWorld, touching: bool, dt: float) -> void:
	if absf(speed) > 0.5:
		aground = false
	var driving := speed_in(telegraph, "motor") > 0.0
	held_s = held_s + dt if touching and driving and absf(speed) < 0.3 else 0.0
	if held_s > 5.0:
		aground = true
		if w.clock.time_s() - aground_told_s >= 60.0:
			_say_aground(w)


func _say_aground(w: SimWorld) -> void:
	aground = true
	aground_told_s = w.clock.time_s()
	w.raise("aground", "alarm", "Aground! Go astern to get her off.", {})


func _ballast(w: SimWorld, dt: float) -> void:
	var b: Dictionary = _spec.ballast
	if main_vents_open and not w.machinery.making_ready(w):
		main_ballast = minf(1.0, main_ballast + dt / b.main_flood_s * w.skill("handling", 0.12))
	blower = rising and not main_vents_open and main_ballast > 0.0 and depth < _spec.awash_depth_m + 2.0
	if blower:
		main_ballast = maxf(0.0, main_ballast - dt / (b.main_blow_s * 2.0))
		blowing = blowing and depth > _spec.awash_depth_m
	elif rising and not blowing and (depth < _spec.periscope_depth_m + 3.0 or telegraph == "stop" and absf(speed) < 1.2) and hp_air > 0.0 and works("hp_air"):
		blowing = true
	if rising and main_ballast <= 0.0:
		rising = false
	if blowing:
		if hp_air > 0.0 and works("hp_air"):
			main_ballast = maxf(0.0, main_ballast - dt / b.main_blow_s) if not main_vents_open else main_ballast
			hp_air = maxf(0.0, hp_air - _spec.hp_air.blow_per_s * (1.0 + depth / 60.0) * dt)
		if main_ballast <= 0.0 or hp_air <= 0.0:
			blowing = false
	if q_flood and not q_by_hand and depth > maxf(_spec.awash_depth_m, minf(Q_BLOW_M, depth_order - 3.0)):
		blow_q()  # the sailors never take her down with it full
	if q_flood and q_tank < 1.0:
		q_tank = minf(1.0, q_tank + dt / b.q_flood_s)
	elif not q_flood and q_tank > 0.0:
		q_tank = maxf(0.0, q_tank - dt / (b.q_flood_s * 1.5))
	var rate: float = b.trim_pump_tps * dt * (condition("ballast_pump") if works("ballast_pump") else 0.0)
	if trim_auto:
		# With the main tanks empty the pump still works towards what she will need when they are full.
		var excess: float = weight_excess() - q_tank * b.q_t if not surfaced() and main_ballast > 0.98 else trim_t + water_t()
		if bottomed and (rising or auto_depth and depth_order < depth - 2.0):
			excess += LIFT_OFF_T  # lying on the bottom she must be made light before she will leave it
		elif not surfaced() and auto_depth and absf(speed) < 1.2:
			# With no way on her the planes do nothing, so the pump must hold her: she is made lighter as she sinks.
			excess += heave * 12.0 + clampf((depth - depth_order) * 0.3, -1.5, 1.5)
		trim_pump = "out" if excess > 0.6 else ("in" if excess < -0.6 else trim_pump)
		if absf(excess) < 0.3:
			trim_pump = "forward" if trim_moment < -0.06 else ("aft" if trim_moment > 0.06 else "off")
	match trim_pump:
		"in": trim_t += rate
		"out": trim_t -= rate
		"forward": trim_moment += rate * 0.08
		"aft": trim_moment -= rate * 0.08
	trim_t = clampf(trim_t, -b.trim_range_t, b.trim_range_t)
	trim_moment = clampf(trim_moment, -1.0, 1.0)


func blow_q() -> void:
	if q_flood and q_tank > 0.0:
		hp_air = maxf(0.0, hp_air - _spec.hp_air.q_blow)
	q_flood = false
	q_by_hand = false


## Tonnes heavier (+) or lighter (-) than the water she displaces.
func weight_excess() -> float:
	var b: Dictionary = _spec.ballast
	var reserve: float = b.main_t
	var out_of_water := clampf((_spec.awash_depth_m - depth) / (_spec.awash_depth_m - _spec.draught_m), 0.0, 1.4)
	return (main_ballast - 1.0) * reserve + q_tank * b.q_t + trim_t + water_t() \
		+ maxf(0.0, depth - _spec.periscope_depth_m) * b.compress_t_per_m + out_of_water * reserve


func _vertical(w: SimWorld, dt: float) -> void:
	var under := not surfaced()
	var way := speed * SimUnits.KN_TO_MPS
	# The planes lose their hold as they come near the surface, so they can't drive her out of the water by themselves.
	var grip := way * way / (way * way + 2.4) * clampf((depth - _spec.awash_depth_m) / ON_TOP_M + 1.0, 0.0, 1.0) if under else 0.0
	if auto_depth:
		_work_planes(way)
	fore_planes = move_toward(fore_planes, fore_order, 5.0 * dt * clampf(condition("fore_planes"), 0.1, 1.0))
	after_planes = move_toward(after_planes, after_order, dt * (1.7 if hand_planes else 5.0 * clampf(condition("after_planes"), 0.1, 1.0)))
	var pitch_wanted := grip * (fore_planes * 0.22 + after_planes * 0.33) * signf(way) - (trim_moment + flood_moment) * 9.0 * (1.0 - 0.5 * grip)
	if not under:
		pitch_wanted = clampf(pitch_wanted, -4.0, 4.0) + sin(w.clock.time_s() * 0.6) * w.environment.sea_state * 0.35
	pitch += (clampf(pitch_wanted, -35.0, 35.0) - pitch) * dt / 9.0
	var mass: float = _spec.displacement_submerged_t * 1.9
	var acceleration := weight_excess() * GRAVITY / mass - 0.07 * heave * absf(heave) - heave * (0.45 if depth < _spec.awash_depth_m else 0.05)
	heave += acceleration * dt
	var lift := -grip * fore_planes * 0.0035 * way
	var swell := 0.0
	if under and depth < 18.0:
		swell = sin(w.clock.time_s() * 0.7) * w.environment.sea_state * 0.03 * (18.0 - depth) / 8.0
	depth_rate = heave + lift + swell - (way * sin(deg_to_rad(pitch)) if under else 0.0)
	depth += depth_rate * dt
	if depth < _spec.draught_m * 0.85:
		depth = _spec.draught_m * 0.85
		heave = maxf(heave, 0.0)
	var bottom: float = w.chart_depth(x, y)
	bottomed = depth >= bottom - 0.05
	if bottomed:
		var blow := heave + absf(way)
		if blow > 1.6 and w.clock.time_s() > bumped_s + 5.0:
			# One blow, and the mud takes most of the way off her. She is not broken up by sliding along it.
			bumped_s = w.clock.time_s()
			_strike(w, 0.022 * blow)
			speed *= 0.35
			w.raise("bottomed", "warning", "She has touched the bottom.", {"depth_m": bottom})
		depth = bottom
		heave = minf(heave, 0.0)


func _work_planes(way: float) -> void:
	var error := depth_order - depth
	var going_down := clampf(error * 0.045, -1.1, 1.3) - heave
	var pace := maxf(absf(way), 0.6)
	var steep := 10.0 if absf(error) > 12.0 else 5.0
	var sense := signf(way) if way != 0.0 else 1.0  # going astern, bow up takes her down
	pitch_bias = clampf(pitch_bias - error * 0.0004 * sense, -3.0, 3.0) if absf(error) < 6.0 else pitch_bias * 0.995
	var wanted := clampf(-rad_to_deg(asin(clampf(going_down / pace, -0.5, 0.5))) * sense, -steep, steep) + pitch_bias
	var push := (wanted - pitch) * 5.0 + wanted * 1.6
	fore_order = clampf(push, -PLANE_LIMIT, PLANE_LIMIT) * sense
	after_order = fore_order


# --- once a second ----------------------------------------------------------

func _stores(w: SimWorld) -> void:
	var on_top := surfaced()
	battery_load = _spec.battery.hotel_per_hour
	var on_motors := w.machinery.motor_shafts()
	if on_motors > 0:
		battery_load += (battery_drain(speed) * w.battery.waste(self) - battery_load) * on_motors / float(on_motors + w.machinery.diesel_shafts())
	if compressor:
		battery_load += 0.01
		hp_air = minf(1.0, hp_air + 1.0 / (_spec.hp_air.recharge_hours * 3600.0) * (1.0 if on_top else 0.35))
	if trim_pump != "off":
		battery_load += 0.004
	battery = maxf(0.0, battery - battery_load / 3600.0 / maxf(0.2, condition("battery")))
	if w.machinery.diesels_running() > 0:
		battery = minf(condition("battery"), battery + charge_now(w.machinery) / 3600.0)
		fuel = maxf(0.0, fuel - (fuel_drain(speed) + 0.0015 * w.machinery.charge_share()) / 3600.0)
	if on_top:
		air = minf(1.0, air + 1.0 / 900.0)
	else:
		air = maxf(0.0, air - 1.0 / (_spec.air_endurance_h * 3600.0))
	if air <= 0.0:
		_lose(w, "The air gave out.")
	if not on_top and trim_auto == false:
		trim_t += w.rng.randf_range(-0.012, 0.012)


func _flooding(w: SimWorld) -> void:
	for id in compartments:
		var c: Dictionary = compartments[id]
		if c.leak > 0.0:
			c.water = minf(_layout[id].volume_t, c.water + c.leak * sqrt(maxf(depth, 2.0) / 50.0))
		if c.pump and c.water > 0.0:
			c.water = maxf(0.0, c.water - _layout[id].pump_tps * clampf(1.3 - depth / 200.0, 0.4, 1.0))
			battery = maxf(0.0, battery - 0.000004)
			if c.water <= 0.0:
				c.pump = false
	_weigh_water()
	if flood_t > _spec.ballast.main_t * 0.8:
		_lose(w, "She was flooded beyond saving.")


func _pressure(w: SimWorld) -> void:
	var safe: float = _spec.test_depth_m
	var crush: float = safe + (_spec.collapse_depth_m - safe) * (0.35 + 0.65 * hull)
	stress = clampf(depth / safe, 0.0, 1.0) * 0.5 if depth <= safe else 0.5 + 0.5 * (depth - safe) / (crush - safe)
	creak_t -= 1.0
	if depth > safe * 0.92 and creak_t <= 0.0:
		creak_t = w.rng.randf_range(25.0, 110.0) * (1.3 - minf(stress, 1.0))
		w.raise("hull_creak", "info", "The hull groans under the pressure.", {"strength": clampf(stress, 0.0, 1.0)})
	if depth > safe:
		var danger := (depth - safe) / (crush - safe)
		if w.rng.randf() < danger * danger * 0.02:
			_strike(w, 0.02 + danger * 0.05)
		if danger >= 1.0:
			_lose(w, "She went too deep and the hull gave way.")


## She is falling past the depth she was built for, and nobody has given an order. The sailors at the panel put air in the
## tanks rather than go with her, and flood them again when she is back where she was told to be.
func _save_her(w: SimWorld) -> void:
	if not w.assist.depth or not auto_depth or surfaced() or rising:
		saving_s = 0.0
		return
	if saving_s < 0.0:
		if depth_rate < -0.3 and blowing:
			blowing = false
		if depth < depth_order + 3.0:
			main_vents_open = true
			blowing = false
			saving_s = 0.0
		elif not blowing and depth_rate > 0.1 and hp_air > 0.02 and works("hp_air"):
			blowing = true
		return
	if not w.assist.initiative:
		return
	var falling: bool = depth > _spec.test_depth_m * (0.83 + 0.17 * hull) and depth > depth_order + 6.0 and depth_rate > 0.02 and not blowing
	saving_s = saving_s + 1.0 if falling else 0.0
	if saving_s > 15.0 and hp_air > 0.02 and works("hp_air"):
		main_vents_open = false
		blowing = true
		saving_s = -1.0


const ON_TOP_M := 1.2         ## so far above awash a boat that comes up counts as surfaced
const WORST_LEAK := 0.25
const WORST_STROKES := 12.0
const STROKES_BY_SIZE := 0.39


## How many strokes on the joints stop a leak: a usual one four to eight, the worst twelve.
static func strokes_to_stop(leak: float) -> int:
	return 0 if leak <= 0.0 else maxi(1, ceili(WORST_STROKES * pow(minf(leak / WORST_LEAK, 1.0), STROKES_BY_SIZE) - 0.01))


## One stroke by a player on a leaking joint.
func tighten(w: SimWorld, id: String, player: int) -> Dictionary:
	if not compartments.has(id):
		return SimCommands.no("There is no such compartment.")
	var c: Dictionary = compartments[id]
	if c.leak <= 0.0:
		return SimCommands.OK if c.hand > 0.0 else SimCommands.no("Nothing is leaking there.")
	if c.fire > 0.0:
		return SimCommands.no("Put the fire out first.")
	if not w.may_stroke(player):
		return SimCommands.OK
	c.hand = 1.0
	var left := strokes_to_stop(c.leak) - 1
	_close_leak(w, id, minf(c.leak, WORST_LEAK * pow(left / WORST_STROKES, 1.0 / STROKES_BY_SIZE)))
	return SimCommands.OK


func _close_leak(w: SimWorld, id: String, leak: float) -> void:
	compartments[id].leak = maxf(0.0, leak)
	if leak <= 0.0:
		compartments[id].teams = 0
		w.raise("leak_stopped", "notice", "%s: leak stopped." % _layout[id].name, {"compartment": id})


func _repairs(w: SimWorld) -> void:
	for id in equipment:
		var e: Dictionary = equipment[id]
		var hands: float = e.teams + e.hand
		e.hand = maxf(0.0, e.hand - 0.34)
		if hands > 0.0 and e.condition < 0.95:
			var before := works(id)
			e.condition = minf(0.95, e.condition + hands * work_rate(_gear[id].compartment) * w.skill("engines", 0.2) / 620.0)
			if not before and works(id):
				w.raise("equipment_repaired", "notice", "%s working again." % equipment_name(id), {"equipment": id})
		elif e.condition >= 0.95:
			e.teams = 0
	for id in compartments:
		var c: Dictionary = compartments[id]
		var hands: float = c.teams + c.hand
		c.hand = maxf(0.0, c.hand - 0.34)
		if c.fire > 0.0:
			continue  # the fire comes first; see SimRooms
		if c.leak > 0.0 and hands > 0.0:
			_close_leak(w, id, c.leak - hands * work_rate(id) * w.skill("engines", 0.2) * 0.00055)
		elif c.leak <= 0.0:
			c.teams = 0


func _noise(w: SimWorld) -> void:
	var n: Dictionary = _spec.noise
	var on_top := surfaced()
	var knots := absf(speed)
	var sources: Array = []
	var screws: float = n.base_db + n.per_knot_db * knots
	var quiet_speed: float = n.cavitation_kn + maxf(0.0, depth - 5.0) * n.cavitation_per_m
	cavitating = knots > quiet_speed
	if cavitating:
		screws += n.cavitation_db * minf(1.0, (knots - quiet_speed) / 1.5)
	if silent:
		screws -= 2.0
	sources.append(["speed", "Speed is making us easy to hear", screws])
	if on_top and w.machinery.diesels_running() > 0:
		sources.append(["diesels", "The diesels carry a long way", n.diesel_db])
	if compressor:
		sources.append(["compressor", "The air compressor is running", n.compressor_db])
	if w.battery.fans and not on_top:
		sources.append(["battery_fans", "The battery fans are running", n.repair_db + 1.0])
	if blowing or (q_tank > 0.0 and not q_flood):
		sources.append(["blowing", "We are blowing tanks", n.blow_db])
	elif blower:
		sources.append(["blower", "The blower is emptying the tanks", n.blow_db - 4.0])
	if trim_pump != "off" and works("ballast_pump"):
		sources.append(["trim_pump", "The trim pump is running", n.ballast_pump_db - (3.0 if silent else 0.0)])
	var pumping := false
	var hammering := false
	for c in compartments.values():
		pumping = pumping or c.pump
		hammering = hammering or c.teams > 0
	for e in equipment.values():
		hammering = hammering or e.teams > 0
	if w.tubes.moving_a_torpedo(w):
		sources.append(["torpedo_service", "A torpedo is being moved", n.tube_load_db])
	if pumping:
		sources.append(["bilge_pump", "The bilge pumps are running", n.bilge_pump_db])
	if hammering:
		sources.append(["repairs", "Repair work is making a noise", n.repair_db - (4.0 if silent else 0.0)])
	if w.tubes.is_loading(w):
		sources.append(["loading", "Torpedoes are being loaded", n.tube_load_db])
	if transient_db > 0.0:
		sources.append(["knock", "Something just made a loud noise", 100.0 + transient_db])
	var power := 0.0
	for s in sources:
		power += pow(10.0, s[2] / 10.0)
	noise_db = 10.0 * log(power) / log(10.0)
	sources.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	noise_causes.clear()
	for s in sources:
		var share := pow(10.0, s[2] / 10.0) / power
		if share > 0.08:
			noise_causes.append({"id": s[0], "text": s[1], "share": share})


func noise_level() -> float:
	return clampf((noise_db - 102.0) / 22.0, 0.0, 1.0)


func _report(w: SimWorld) -> void:
	var on_top := surfaced()
	if on_top != was_surfaced:
		was_surfaced = on_top
		if on_top:
			w.raise("surfaced", "notice", "Surfaced. Hatch open.", {})
		else:
			w.raise("dived", "notice", "Dived. Depth %d feet." % roundi(SimUnits.feet(depth)), {})
	if auto_depth and not depth_reported and absf(depth - depth_order) < 1.0 and absf(depth_rate) < 0.25:
		depth_reported = true
		w.raise("depth_reached", "info", "Depth %d feet, sir." % roundi(SimUnits.feet(depth_order)), {})
	if auto_helm and not heading_reported and absf(SimUnits.wrap180(heading - heading_order)) < 1.5:
		heading_reported = true
		w.raise("heading_reached", "info", "Course %03d, sir." % (roundi(heading_order) % 360), {})
	if w.environment.layer_depth_m != null and depth > w.environment.layer_depth_m + 3.0:
		measured_layer = true


# --- damage -----------------------------------------------------------------

func equipment_name(id: String) -> String:
	return _gear[id].name if _gear.has(id) else id


## An explosion. `where` runs from +1 at the bow to -1 at the stern.
func blast(w: SimWorld, distance: float, lethal: float, where: float) -> float:
	var force := pow(lethal / maxf(distance, lethal), 2.1)
	var shock := clampf(pow(lethal * 2.2 / maxf(distance, 1.0), 1.25), 0.0, 1.0)
	if force > 0.015:
		# Even the closest charge leaves a sound boat a chance, though never two.
		_strike(w, minf(force, 0.95) * w.rng.randf_range(0.4, 0.8) * (0.65 if w.difficulty == "calm" else 1.0), where, shock)
	return shock


func _strike(w: SimWorld, amount: float, where: float = 0.0, shock: float = -1.0) -> void:
	hull = maxf(0.0, hull - amount)
	if shock < 0.0:
		shock = clampf(amount * 6.0, 0.0, 1.0)
		where = w.rng.randf_range(-1.0, 1.0)
	transient_db = maxf(transient_db, 14.0 * shock)
	for id in compartments:
		var near := 1.0 - minf(1.0, absf(_layout[id].arm - where) * 0.8)
		# The hull opens near the blow. The far end of the boat only shakes.
		var opens := 1.0 - minf(1.0, absf(_layout[id].arm - where) * 1.5)
		if w.rng.randf() < amount * 3.4 * (0.04 + opens):
			var opened: float = w.rng.randf_range(0.3, 1.0) * amount * DEPTH_CHARGE_LEAK * _spec.ballast.main_t / 270.0
			compartments[id].leak = minf(0.25, compartments[id].leak + opened)
			w.raise("leak", "alarm" if opened > 0.03 else "warning", "%s: water coming in." % _layout[id].name, {"compartment": id})
		if w.rng.randf() < shock * shock * 0.3 * (0.2 + near):
			w.rooms.cut_power(w, id)
		if w.rng.randf() < shock * shock * 0.14 * _layout[id].fire_risk * (0.2 + near):
			w.rooms.ignite(w, id, w.rng.randf_range(0.08, 0.25))
	w.battery.spark(w, shock)
	for e in _spec.equipment:
		var near := 1.0 - minf(1.0, absf(_layout[e.compartment].arm - where) * 0.8)
		if w.rng.randf() < shock * shock * 0.5 * (0.25 + near):
			wear(w, e.id, w.rng.randf_range(0.15, 0.8) * (0.4 + shock))
	if hull <= 0.0:
		_lose(w, "The hull was broken.")


func _lose(w: SimWorld, reason: String) -> void:
	if alive:
		alive = false
		lost_reason = reason
		w.raise("warning", "alarm", reason, {"code": "lost"})


func teams_busy() -> int:
	var busy := 0
	for thing in compartments.values() + equipment.values():
		busy += thing.teams
	return busy
