class_name SimRooms
extends SimObject
## What passes between compartments: water, smoke and fire through open doors, and electric power.
## The figures for each compartment live in SimBoat.compartments.

const SILL := 0.1            ## share of a compartment that floods before water comes over the door sill
const RESET_S := 45.0        ## how long sailors take to find and reset a tripped breaker

const HATCH := "conning_tower_bridge"

const UNTENDED_S := 40.0     ## how long the sailors wait for somebody to give the order
const QUIET_WATER_T := 5.0
const EXTINGUISHER := [0.0102, 0.21]   ## a second of it puts out so much, and this share of the fire: eight seconds for a usual one, fifteen for the worst
const NEEDED := ["motors", "after_planes", "fore_planes", "steering", "ballast_pump", "hp_air"]
var untended := {}           ## seconds that something has waited for hands; below nothing, a player has called them off
var hatch_open := false       ## the way up to the bridge
var doors := {}              ## "<from>_<to>" -> {from, to, shut, by_sailors}
var clear_s := {}            ## compartment id -> seconds since it was last in trouble
var dark_s := {}             ## compartment id -> seconds without power


func setup(boat: SimBoat) -> void:
	hatch_open = boat.surfaced()
	for pair in boat.spec().doors:
		doors["%s_%s" % pair] = {"from": pair[0], "to": pair[1], "shut": false, "by_sailors": false}


func step_second(w: SimWorld) -> void:
	var rooms: Dictionary = w.boat.compartments
	for id in rooms:
		_burn(w, id, rooms[id])
		_wiring(w, id, rooms[id])
	if hatch_open and w.boat.depth > w.boat.spec().draught_m + 1.5:
		if w.assist.repair:
			move_hatch(w, true)  # the last man down pulls it shut behind him
		elif not w.boat.surfaced():
			_sea_down_the_hatch(w)
	for id in doors:
		if not doors[id].shut:
			_through(w.boat, doors[id].from, doors[id].to)
	for pair in w.boat.spec().openings:
		_through(w.boat, pair[0], pair[1])
	if w.assist.repair:
		_sailors_at_doors(w)
		if w.assist.initiative:
			_sailors_mend(w)


## Starved of air: every door shut, and no open archway to the next compartment.
func shut_in(boat: SimBoat, id: String) -> bool:
	if boat.spec().openings.any(func(pair: Array) -> bool: return id in pair):
		return false
	for d in doors.values():
		if (d.from == id or d.to == id) and not d.shut:
			return false
	return true


func ignite(w: SimWorld, id: String, size: float) -> void:
	var c: Dictionary = w.boat.compartments[id]
	if c.fire <= 0.0 and c.water < w.boat.room(id).volume_t * 0.3:
		w.raise("fire_started", "alarm", "Fire in the %s!" % w.boat.room(id).name.to_lower(), {"compartment": id})
		c.fire = size


func cut_power(w: SimWorld, id: String) -> void:
	var c: Dictionary = w.boat.compartments[id]
	if c.power:
		c.power = false
		dark_s[id] = 0.0
		w.raise("power_lost", "warning", "%s has lost power." % w.boat.room(id).name, {"compartment": id})


func restore_power(w: SimWorld, id: String) -> void:
	w.boat.compartments[id].power = true
	w.raise("power_restored", "notice", "Power back in the %s." % w.boat.room(id).name.to_lower(), {"compartment": id})


## A breaker will not hold in a burning or flooded compartment.
func can_have_power(boat: SimBoat, id: String) -> bool:
	var c: Dictionary = boat.compartments[id]
	return c.fire < 0.4 and c.water < boat.room(id).volume_t * 0.4


func _burn(w: SimWorld, id: String, c: Dictionary) -> void:
	var boat := w.boat
	if c.fire > 0.0:
		c.fire += 0.007 * c.fire * (1.0 - c.fire) if not shut_in(boat, id) else -0.0015
		c.fire -= c.teams * 0.0045 * boat.work_rate(id)
		if c.hand > 0.3:
			c.fire -= EXTINGUISHER[0] + EXTINGUISHER[1] * c.fire
		if c.water > boat.room(id).volume_t * 0.3:
			c.fire = 0.0
		c.smoke = minf(1.0, c.smoke + c.fire * 0.012)
		boat.air = maxf(0.0, boat.air - c.fire * 0.00004)
		for e in boat.spec().equipment:
			if e.compartment == id and c.fire > 0.15:
				boat.wear(w, e.id, c.fire * 0.0012)
		if c.fire <= 0.0:
			c.fire = 0.0
			w.raise("fire_out", "notice", "Fire out in the %s." % boat.room(id).name.to_lower(), {"compartment": id})
	if c.smoke > 0.0:
		var clearing := 0.0002
		if boat.surfaced():
			clearing = 0.002 if w.machinery.diesels_running() == 0 else (0.006 if w.machinery.valves.induction else 0.02)  # breathing by the tower, the engines draw a gale through the boat
		c.smoke = maxf(0.0, c.smoke - clearing)


func _wiring(w: SimWorld, id: String, c: Dictionary) -> void:
	if c.power:
		if not can_have_power(w.boat, id):
			cut_power(w, id)
		return
	dark_s[id] = dark_s.get(id, 0.0) + 1.0
	if w.assist.repair and dark_s[id] > RESET_S and can_have_power(w.boat, id):
		restore_power(w, id)


func _through(boat: SimBoat, from: String, to: String) -> void:
	var a: Dictionary = boat.compartments[from]
	var b: Dictionary = boat.compartments[to]
	var va: float = boat.room(from).volume_t
	var vb: float = boat.room(to).volume_t
	var la: float = a.water / va
	var lb: float = b.water / vb
	# The conning tower stands above the control room, so water only runs down out of it.
	var downhill: bool = to == "conning_tower"
	if maxf(la, lb) > SILL or (downhill and lb > 0.0):
		var flow := (la - lb) * minf(va, vb) * 0.02
		if downhill:
			flow = -minf(b.water, 0.5)
		a.water -= flow
		b.water += flow
	var drift: float = (a.smoke - b.smoke) * 0.01
	a.smoke -= drift
	b.smoke += drift


## Shut the doors round trouble, and open them again once it has been clear for a while.
func _sailors_at_doors(w: SimWorld) -> void:
	for id in w.boat.compartments:
		var c: Dictionary = w.boat.compartments[id]
		var trouble: bool = c.fire > 0.12 or c.water > w.boat.room(id).volume_t * SILL
		clear_s[id] = 0.0 if trouble else clear_s.get(id, 999.0) + 1.0
	for id in doors:
		var d: Dictionary = doors[id]
		var quiet: float = minf(clear_s[d.from], clear_s[d.to])
		if not d.shut and quiet == 0.0:
			move_door(w, id, true)
			d.by_sailors = true
		elif d.shut and d.by_sailors and quiet > 60.0:
			move_door(w, id, false)
			d.by_sailors = false


## What nobody has seen to for a while, the nearest sailors see to by themselves: first water and fire, then gear the boat
## can't do without. A player who has called them off is left alone for some minutes.
func _sailors_mend(w: SimWorld) -> void:
	var b := w.boat
	var worst := ""
	var most := 0.0
	for id: String in b.compartments:
		var c: Dictionary = b.compartments[id]
		var trouble: float = c.fire * 2.0 + c.leak * 20.0
		var waited: float = untended.get(id, 0.0) + 1.0 if trouble > 0.0 and c.teams == 0 and c.hand <= 0.0 else minf(untended.get(id, 0.0) + 1.0, 0.0)
		untended[id] = waited
		if waited > UNTENDED_S and 1.0 + trouble > most:
			most = 1.0 + trouble
			worst = id
		var pump := id + " pump"
		# While she is being quiet the pumps wait until the water begins to weigh on her.
		var wet: bool = c.water > (0.5 if not b.silent or b.water_t() > QUIET_WATER_T else INF)
		untended[pump] = untended.get(pump, 0.0) + 1.0 if wet and not c.pump else minf(untended.get(pump, 0.0) + 1.0, 0.0)
		if untended[pump] > UNTENDED_S:
			c.pump = true
	for id: String in NEEDED:
		if b.equipment.has(id):
			var idle: bool = not b.works(id) and b.equipment[id].teams == 0 and b.equipment[id].hand <= 0.0
			untended[id] = untended.get(id, 0.0) + 1.0 if idle else minf(untended.get(id, 0.0) + 1.0, 0.0)
			if untended[id] > UNTENDED_S * 2.0 and most < 1.0:
				most = 0.5
				worst = id
	if worst != "" and b.teams_busy() < int(b.spec().repair_teams):
		(b.compartments[worst] if b.compartments.has(worst) else b.equipment[worst]).teams = 1


func called_off(id: String) -> void:
	untended[id] = -300.0


func move_door(w: SimWorld, id: String, shut: bool) -> void:
	if doors[id].shut != shut:
		doors[id].shut = shut
		w.raise("door_moved", "info", "", {"door": id, "shut": shut})


## Forgotten in a dive. The tower fills, and the control room after it unless the lower hatch is shut.
func _sea_down_the_hatch(w: SimWorld) -> void:
	var c: Dictionary = w.boat.compartments.conning_tower
	if c.water <= 0.0:
		w.raise("hatch_flooding", "alarm", "The bridge hatch is open! Water is pouring down the tower.", {"compartment": "conning_tower"})
	c.water = minf(w.boat.room("conning_tower").volume_t, c.water + 1.5)


func move_hatch(w: SimWorld, shut: bool) -> void:
	if hatch_open == shut:
		hatch_open = not shut
		w.raise("door_moved", "info", "", {"door": HATCH, "shut": shut})


func light(w: SimWorld, id: String) -> float:
	var c: Dictionary = w.boat.compartments[id]
	var lamps := 0.15 if not c.power else (1.0 if w.boat.works("lighting") else 0.3)
	return lamps * (1.0 - c.smoke * 0.6)


func snapshot() -> Dictionary:
	var view := {HATCH: not hatch_open}
	for id in doors:
		view[id] = doors[id].shut
	return view
