class_name SimBoat
extends SimObject
## The submarine: movement, ballast, battery, air, noise, damage and repairs.
## A purpose-built model tuned for clear cause and effect, not a naval architect's one.

const GRAVITY := 9.81
const PLANE_LIMIT := 25.0
const RUDDER_LIMIT := 30.0
const DEPTH_CHARGE_LEAK := 0.35

var spec_id := "t_class"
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
var q_tank := 0.0
var q_flood := false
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
var flood_t := 0.0           ## tonnes of water inside, weighed once a second
var flood_moment := 0.0
var compartments := {}      ## id -> {water, leak, pump, teams, hand}
var equipment := {}         ## id -> {condition, teams, hand}
var noise_db := 100.0
var noise_causes: Array = []
var cavitating := false
var alive := true
var lost_reason := ""
var was_surfaced := true
var bottomed := false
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


func setup(id: String) -> void:
	spec_id = id
	_restored()
	for c in _spec.compartments:
		compartments[c.id] = {"water": 0.0, "leak": 0.0, "pump": false, "teams": 0, "hand": 0.0}
	for e in _spec.equipment:
		equipment[e.id] = {"condition": 1.0, "teams": 0, "hand": 0.0}


func _restored() -> void:
	_spec = SimData.boat(spec_id)
	_surfaced_speeds = _spec.speeds.surfaced
	_submerged_speeds = _spec.speeds.submerged
	var e: Array = _spec.battery.endurance
	_drain_n = log(e[0][1] / e[1][1]) / log(e[1][0] / e[0][0])
	_drain_k = 1.0 / (e[1][1] * pow(e[1][0], _drain_n))
	for c in _spec.compartments:
		_layout[c.id] = c


func spec() -> Dictionary:
	return _spec


func works(id: String) -> bool:
	return equipment[id].condition > 0.35


func condition(id: String) -> float:
	return equipment[id].condition


func surfaced() -> bool:
	return depth < _spec.awash_depth_m - 0.8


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
	if order == "stop":
		return 0.0
	var on_top := surfaced()
	var table := _surfaced_speeds if on_top and propulsion != "motor" else _submerged_speeds
	var wanted: float = table[order]
	if propulsion == "diesel_charge" and on_top:
		wanted *= 0.7
	var machine := condition("diesels") if on_top and propulsion != "motor" else condition("motors")
	wanted *= sqrt(clampf(machine, 0.0, 1.0))
	if not on_top or propulsion == "motor":
		wanted *= clampf(battery / 0.04, 0.0, 1.0)
		# A nearly flat battery cannot give the current for high speed.
		var most := lerpf(4.0, table.full, clampf(battery / 0.3, 0.0, 1.0))
		wanted = clampf(wanted, -most, most)
	return wanted


func battery_drain(knots: float) -> float:
	return _drain_k * pow(absf(knots), _drain_n) + _spec.battery.hotel_per_hour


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
	_repairs(w)
	_noise(w)
	_report(w)


# --- movement ---------------------------------------------------------------

func _move(w: SimWorld, dt: float) -> void:
	var wanted := speed_for(telegraph)
	if bottomed:
		wanted = 0.0
	var tau: float = _spec.acceleration_time_s * (0.6 if absf(wanted) < absf(speed) else 1.0)
	speed += (wanted - speed) * dt / tau
	if auto_helm:
		var error := SimUnits.wrap180(heading_order - heading)
		rudder_order = clampf(error * 2.2 - turn_rate * 28.0, -RUDDER_LIMIT, RUDDER_LIMIT) * (1.0 if speed >= 0.0 else -1.0)
	var rudder_speed := 4.0 * clampf(condition("steering"), 0.12, 1.0)
	rudder = move_toward(rudder, rudder_order, rudder_speed * dt)
	var turn_wanted := rad_to_deg(speed * SimUnits.KN_TO_MPS / turning_radius()) * rudder / RUDDER_LIMIT
	turn_rate += (turn_wanted - turn_rate) * dt / 7.0
	heading = SimUnits.wrap360(heading + turn_rate * dt)
	var ahead := speed * SimUnits.KN_TO_MPS * cos(deg_to_rad(pitch)) * dt
	x += sin(deg_to_rad(heading)) * ahead
	y += cos(deg_to_rad(heading)) * ahead
	var sea: float = w.environment.sea_state if surfaced() else 0.0
	var beam_on := absf(sin(deg_to_rad(heading - w.environment.wind_deg)))
	roll = turn_rate * speed * 0.35 + sin(w.clock.time_s() * 0.85) * sea * (0.4 + beam_on * 1.6)


func _ballast(w: SimWorld, dt: float) -> void:
	var b: Dictionary = _spec.ballast
	if main_vents_open:
		main_ballast = minf(1.0, main_ballast + dt / b.main_flood_s)
	if blowing:
		if hp_air > 0.0 and works("hp_air"):
			main_ballast = maxf(0.0, main_ballast - dt / b.main_blow_s) if not main_vents_open else main_ballast
			hp_air = maxf(0.0, hp_air - _spec.hp_air.blow_per_s * (1.0 + depth / 60.0) * dt)
		if main_ballast <= 0.0 or hp_air <= 0.0:
			blowing = false
	if q_flood and q_tank < 1.0:
		q_tank = minf(1.0, q_tank + dt / b.q_flood_s)
	elif not q_flood and q_tank > 0.0:
		q_tank = maxf(0.0, q_tank - dt / (b.q_flood_s * 1.5))
	var rate: float = b.trim_pump_tps * dt * (condition("ballast_pump") if works("ballast_pump") else 0.0)
	if trim_auto and main_ballast > 0.98:
		var excess := weight_excess() if not surfaced() else trim_t + water_t()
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
	var grip := way * way / (way * way + 2.4) if under else 0.0
	if auto_depth:
		_work_planes(way)
	fore_planes = move_toward(fore_planes, fore_order, 5.0 * dt * clampf(condition("fore_planes"), 0.1, 1.0))
	after_planes = move_toward(after_planes, after_order, 5.0 * dt * clampf(condition("after_planes"), 0.1, 1.0))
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
		if heave + absf(way) > 1.6:
			_strike(w, 0.05 * (heave + absf(way)))
		depth = bottom
		heave = minf(heave, 0.0)


func _work_planes(way: float) -> void:
	var error := depth_order - depth
	var going_down := clampf(error * 0.045, -1.1, 1.3) - heave
	var pace := maxf(absf(way), 0.6)
	var steep := 10.0 if absf(error) > 12.0 else 5.0
	pitch_bias = clampf(pitch_bias - error * 0.0004, -3.0, 3.0) if absf(error) < 6.0 else pitch_bias * 0.995
	var wanted := clampf(-rad_to_deg(asin(clampf(going_down / pace, -0.5, 0.5))), -steep, steep) + pitch_bias
	var push := (wanted - pitch) * 5.0 + wanted * 1.6
	fore_order = clampf(push, -PLANE_LIMIT, PLANE_LIMIT) * (signf(way) if way != 0.0 else 1.0)
	after_order = fore_order


# --- once a second ----------------------------------------------------------

func _stores(w: SimWorld) -> void:
	var on_top := surfaced()
	battery_load = _spec.battery.hotel_per_hour
	if propulsion != "motor" and (not on_top or not works("diesels") or fuel <= 0.0):
		propulsion = "motor"
		w.raise("order_ack", "notice", "Engines stopped. Main motors in hand.", {"command": "propulsion"})
	if propulsion == "motor":
		battery_load = battery_drain(speed)
	if compressor:
		battery_load += 0.01
		hp_air = minf(1.0, hp_air + 1.0 / (_spec.hp_air.recharge_hours * 3600.0) * (1.0 if on_top else 0.35))
	if trim_pump != "off":
		battery_load += 0.004
	battery = maxf(0.0, battery - battery_load / 3600.0 / maxf(0.2, condition("battery")))
	if propulsion != "motor":
		var share := 1.0 if propulsion == "diesel_charge" else 0.35
		battery = minf(condition("battery"), battery + share * minf(1.0, (1.05 - battery) * 3.0) / (_spec.battery.charge_hours * 3600.0))
		fuel = maxf(0.0, fuel - pow(absf(speed) / _spec.fuel_range_at_kn, 2.0) * _spec.fuel_range_at_kn / _spec.fuel_range_nm / 3600.0)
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


func _repairs(w: SimWorld) -> void:
	var slow := 0.45 if silent else 1.0
	for id in equipment:
		var e: Dictionary = equipment[id]
		var hands: float = e.teams + e.hand
		e.hand = maxf(0.0, e.hand - 0.34)
		if hands > 0.0 and e.condition < 0.95:
			var before: bool = e.condition > 0.35
			e.condition = minf(0.95, e.condition + hands * slow * crew_factor() / 620.0)
			if not before and e.condition > 0.35:
				w.raise("equipment_repaired", "notice", "%s working again." % equipment_name(id), {"equipment": id})
		elif e.condition >= 0.95:
			e.teams = 0
	for id in compartments:
		var c: Dictionary = compartments[id]
		var hands: float = c.teams + c.hand
		c.hand = maxf(0.0, c.hand - 0.34)
		if c.leak > 0.0 and hands > 0.0:
			c.leak = maxf(0.0, c.leak - hands * slow * crew_factor() * 0.00055)
			if c.leak <= 0.0:
				c.teams = 0
				w.raise("leak_stopped", "notice", "%s: leak stopped." % _layout[id].name, {"compartment": id})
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
	if on_top and propulsion != "motor":
		sources.append(["diesels", "The diesels carry a long way", n.diesel_db])
	if compressor:
		sources.append(["compressor", "The air compressor is running", n.compressor_db])
	if blowing or (q_tank > 0.0 and not q_flood):
		sources.append(["blowing", "We are blowing tanks", n.blow_db])
	if trim_pump != "off" and works("ballast_pump"):
		sources.append(["trim_pump", "The trim pump is running", n.ballast_pump_db - (3.0 if silent else 0.0)])
	var pumping := false
	var hammering := false
	for c in compartments.values():
		pumping = pumping or c.pump
		hammering = hammering or c.teams > 0
	for e in equipment.values():
		hammering = hammering or e.teams > 0
	if pumping:
		sources.append(["bilge_pump", "The bilge pumps are running", n.bilge_pump_db])
	if hammering:
		sources.append(["repairs", "Repair work is making a noise", n.repair_db - (4.0 if silent else 0.0)])
	if w.tubes.is_loading():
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
	for e in _spec.equipment:
		if e.id == id:
			return e.name
	return id


## An explosion. `where` runs from +1 at the bow to -1 at the stern.
func blast(w: SimWorld, distance: float, lethal: float, where: float) -> float:
	var force := pow(lethal / maxf(distance, lethal), 2.1)
	var shock := clampf(pow(lethal * 2.2 / maxf(distance, 1.0), 1.25), 0.0, 1.0)
	if force > 0.015:
		# Even the closest charge leaves a sound boat a chance, though never two.
		_strike(w, minf(force, 0.95) * w.rng.randf_range(0.4, 0.8), where, shock)
	return shock


func _strike(w: SimWorld, amount: float, where: float = 0.0, shock: float = -1.0) -> void:
	hull = maxf(0.0, hull - amount)
	if shock < 0.0:
		shock = clampf(amount * 6.0, 0.0, 1.0)
		where = w.rng.randf_range(-1.0, 1.0)
	transient_db = maxf(transient_db, 14.0 * shock)
	for id in compartments:
		var near := 1.0 - minf(1.0, absf(_layout[id].arm - where) * 0.8)
		if w.rng.randf() < amount * 3.4 * (0.2 + near):
			var opened: float = w.rng.randf_range(0.3, 1.0) * amount * DEPTH_CHARGE_LEAK * _spec.ballast.main_t / 270.0
			compartments[id].leak = minf(0.25, compartments[id].leak + opened)
			w.raise("leak", "alarm" if opened > 0.03 else "warning", "%s: water coming in." % _layout[id].name, {"compartment": id})
	for e in _spec.equipment:
		var near := 1.0 - minf(1.0, absf(_layout[e.compartment].arm - where) * 0.8)
		if w.rng.randf() < shock * shock * 0.5 * (0.25 + near):
			var before := works(e.id)
			equipment[e.id].condition = maxf(0.0, equipment[e.id].condition - w.rng.randf_range(0.15, 0.8) * (0.4 + shock))
			if before and not works(e.id):
				w.raise("equipment_damaged", "warning", "%s out of action." % e.name, {"equipment": e.id, "compartment": e.compartment})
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
