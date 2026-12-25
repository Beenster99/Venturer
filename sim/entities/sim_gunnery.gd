class_name SimGunnery
extends SimObject
## The guns when a player works them: the deck gun, and the light gun on the bridge. He lays, fires and corrects from the fall
## of shot. Shells and bullets really fly, so nothing is decided by the pull of the trigger. The sailors' own way of working the
## deck gun is in SimWeapons, and rests while a player has it.

const GRAVITY := 9.81
const MUZZLE_M := 5.0          ## height of the guns above the water
const SPREAD_DEG := 0.11      ## how far shells scatter in elevation, in a calm
const SAILORS_MAN_IT_M := 4000.0
const BURST_S := 2.0
const PAUSE_S := 1.2
const STROKES := {"deck": ["breech", "shell", "shut"], "light": ["off", "on"]}   ## one order each, in this order
const LET_GO_S := 8.0          ## a drum half changed is put back after so long

var guns := {}               ## "deck"/"light" -> {player, train, elevation, train_to, elevation_to, load, trigger, loaders, wait, fired_s}
var shells: Array = []       ## {x, y, bearing, along, up, drag, t, gun}
var in_drum := 0
var light_rounds := 0

var _deck := {}
var _light := {}
static var _drag := {}       ## weapon id -> air drag, found once from its longest range


func setup(w: SimWorld) -> void:
	for id: String in ["deck", "light"]:
		guns[id] = {"player": 0, "train": 0.0 if id == "deck" else 180.0, "elevation": 0.0, "train_to": 0.0 if id == "deck" else 180.0, "elevation_to": 0.0,
			"load": 0.0, "trigger": false, "loaders": {}, "wait": 0.0, "fired_s": -INF}
	_find(w)
	light_rounds = _light.rounds
	in_drum = _light.drum


## Called after setup and after loading a save, when the boat is known. A save from before this has no guns in it.
func fit(w: SimWorld) -> void:
	if guns.is_empty():
		setup(w)
	_find(w)


func _find(w: SimWorld) -> void:
	_deck = SimData.weapon(w.boat.spec().gun.id)
	_light = SimData.weapon("oerlikon_20mm" if w.boat.spec().has("light_gun") else "vickers_k")


func weapon(id: String) -> Dictionary:
	return _deck if id == "deck" else _light


func works(w: SimWorld, id: String) -> bool:
	return w.boat.surfaced() and (id == "light" or w.boat.works("gun"))


## Whether a player has the gun, so that the sailors leave the aiming to him.
func manned(id: String) -> bool:
	return guns[id].player != 0


func firing_lately(w: SimWorld) -> bool:
	return not shells.is_empty() or guns.values().any(func(g: Dictionary) -> bool: return w.clock.time_s() - g.fired_s < 20.0)


# --- orders -----------------------------------------------------------------

func take(w: SimWorld, id: String, on: bool, player: int) -> Dictionary:
	var g: Dictionary = guns[id]
	if not on:
		if g.player == player:
			_leave(g)
		return SimCommands.OK
	if not w.boat.surfaced():
		return SimCommands.no("The guns are under water.")
	if not works(w, id):
		return SimCommands.no("The gun is out of action.")
	if g.player != 0 and g.player != player:
		return SimCommands.no("Somebody has that gun already.")
	for other: Dictionary in guns.values():
		if other != g and other.player == player:
			_leave(other)
	_trigger(w, g, false)  # whoever has it hands it over
	g.sailors = false
	g.player = player
	return SimCommands.OK


func lay(id: String, train: float, elevation: float, player: int) -> Dictionary:
	var g: Dictionary = guns[id]
	if g.player != player:
		return SimCommands.no("You are not at that gun.")
	var kind := weapon(id)
	g.train_to = clampf(SimUnits.wrap180(train), -kind.train_arc_deg, kind.train_arc_deg)
	g.elevation_to = clampf(elevation, kind.elevation_deg[0], kind.elevation_deg[1])
	return SimCommands.OK


func pull(w: SimWorld, id: String, on: bool, player: int) -> Dictionary:
	var g: Dictionary = guns[id]
	if g.player != player:
		return SimCommands.no("You are not at that gun.")
	if id == "light":
		_trigger(w, g, on)
	elif on:
		if g.load < 1.0:
			return SimCommands.no("She is not loaded." if w.tubes.gun_rounds > 0 else "There is no ammunition left.")
		_fire_shell(w, g)
	return SimCommands.OK


## One stroke by whoever is loading: breech, shell and shut for the deck gun; the old drum off and a new one on for the light.
func load_by_hand(w: SimWorld, id: String, player: int) -> Dictionary:
	if not works(w, id):
		return SimCommands.no("The guns are under water." if not w.boat.surfaced() else "The gun is out of action.")
	if (w.tubes.gun_rounds if id == "deck" else light_rounds) <= 0:
		return SimCommands.no("There is no ammunition left.")
	var g: Dictionary = guns[id]
	if g.load >= 1.0 if id == "deck" else in_drum >= mini(_light.drum, light_rounds):
		return SimCommands.OK if w.clock.time_s() < g.get("stroke_s", -INF) + 3.0 else SimCommands.no("She is loaded.")
	if g.get("strokes", 0) >= STROKES[id].size():
		return SimCommands.OK  # all done but the last second of it
	if not w.may_stroke(player):
		return SimCommands.OK
	g.strokes = g.get("strokes", 0) + 1
	g.loaders[player] = w.clock.time_s() + 2.5
	if g.strokes == 1:
		g.begun_s = w.clock.time_s()
		if id == "light":
			_trigger(w, g, false)
	g.stroke_s = w.clock.time_s()
	return SimCommands.OK


## Everybody off the casing and the bridge.
func clear_away(w: SimWorld) -> void:
	for g: Dictionary in guns.values():
		_trigger(w, g, false)
		_leave(g)


func _leave(g: Dictionary) -> void:
	g.player = 0
	g.trigger = false
	g.sailors = false


func _trigger(w: SimWorld, g: Dictionary, on: bool) -> void:
	on = on and in_drum > 0
	if on and g.get("strokes", 0) > 0:
		g.strokes = 0  # the drum goes back on
	if on != g.trigger:
		g.trigger = on
		w.raise("light_gun", "info", "", {"firing": on, "gun": "light", "train_deg": g.train, "elevation_deg": g.elevation})


# --- time -------------------------------------------------------------------

func step(w: SimWorld, dt: float) -> void:
	for id: String in guns:
		var g: Dictionary = guns[id]
		if g.player == 0:
			if id == "light":
				_sailors_at_the_light_gun(w, g, dt)
			continue
		if not works(w, id) or not g.player in w.clock.players:
			_trigger(w, g, false)
			_leave(g)
			continue
		_swing(g, weapon(id), dt)
	_load(w, dt)
	if guns.light.trigger:
		var count := _spend(w, dt)
		if manned("light"):
			_burst(w, count)
		if in_drum <= 0:
			_trigger(w, guns.light, false)
	for i in range(shells.size() - 1, -1, -1):
		if _fly(w, shells[i], dt):
			shells.remove_at(i)


func _swing(g: Dictionary, kind: Dictionary, dt: float) -> void:
	# A gun that turns all the way round takes the short way. The deck gun may not cross the tower.
	var turn: float = SimUnits.wrap180(g.train_to - g.train) if kind.train_arc_deg >= 180 else g.train_to - g.train
	g.train = SimUnits.wrap180(g.train + clampf(turn, -kind.train_rate_dps * dt, kind.train_rate_dps * dt))
	g.elevation = move_toward(g.elevation, g.elevation_to, kind.elevate_rate_dps * dt)


## With no player there, the lookouts man the light gun against any aircraft they can see, follow it, and fire in short bursts.
## What comes of it is settled in SimAir when the aircraft is over the boat.
func _sailors_at_the_light_gun(w: SimWorld, g: Dictionary, dt: float) -> void:
	var mark := {}
	if w.boat.surfaced() and not w.boat.main_vents_open and light_rounds > 0:
		for p: Dictionary in w.air.in_sight(w):
			if p.state != "falling" and (mark.is_empty() or w.distance_to_point(p.x, p.y) < w.distance_to_point(mark.x, mark.y)):
				mark = p
	g.sailors = not mark.is_empty() and w.distance_to_point(mark.x, mark.y) < SAILORS_MAN_IT_M
	if not g.sailors:
		_trigger(w, g, false)
		return
	var to := lead(w, Vector3(mark.x, mark.y, mark.height), plane_way(mark))
	g.train_to = SimUnits.wrap180(SimUnits.bearing(to.x, to.y) - w.boat.heading)
	g.elevation_to = clampf(rad_to_deg(asin(to.z / to.length())), _light.elevation_deg[0], _light.elevation_deg[1])
	_swing(g, _light, dt)
	var on: bool = to.length() < _light.reach_m * 1.2 and absf(SimUnits.wrap180(g.train_to - g.train)) < 8.0 and absf(g.elevation_to - g.elevation) < 8.0
	_trigger(w, g, on and fposmod(w.clock.time_s(), BURST_S + PAUSE_S) < BURST_S)


## Whether the light gun can answer an aircraft, whoever is at it.
func light_answers(w: SimWorld) -> bool:
	return w.boat.surfaced() and light_rounds > 0


func _hands(w: SimWorld, g: Dictionary) -> int:
	return g.loaders.values().filter(func(until: float) -> bool: return until > w.clock.time_s()).size()


func crewed(w: SimWorld) -> bool:
	return w.tubes.gun_manned and w.tubes.gun_progress >= 1.0


## The sailors load at their own pace, and a player's strokes help them on, but nobody gets a shell in sooner than they could.
func _load(w: SimWorld, dt: float) -> void:
	var t := w.clock.time_s()
	var deck: Dictionary = guns.deck
	if works(w, "deck") and deck.load < 1.0 and w.tubes.gun_rounds > 0:
		var pace: float = _deck.rate_per_min / 60.0
		if crewed(w) and (manned("deck") or _hands(w, deck) > 0):
			deck.load += pace * dt
		var by_hand: float = deck.get("strokes", 0) / 3.0
		var soonest: float = (t - deck.fired_s) * pace
		deck.load = minf(maxf(deck.load, by_hand), maxf(soonest, 0.0))
		if deck.load >= 0.999:
			deck.load = 1.0
		deck.strokes = maxi(deck.get("strokes", 0), floori(deck.load * 3.0 + 0.001))
	var light: Dictionary = guns.light
	var strokes: int = light.get("strokes", 0)
	var full: int = mini(_light.drum, light_rounds)
	if in_drum >= full or not works(w, "light"):
		light.load = 0.0
		light.strokes = 0
		return
	if strokes > 0 and strokes < 2 and in_drum > 0 and t - light.stroke_s > LET_GO_S:
		light.strokes = 0
	if in_drum == 0 and not light.trigger and (manned("light") or light.get("sailors", false)):
		light.load = minf(1.0, light.load + dt / _light.change_s)
	elif strokes == 0:
		light.load = 0.0
	if light.load >= 0.999 or strokes >= 2 and t - light.begun_s >= _light.change_s / 1.6:
		in_drum = full
		light.load = 0.0
		light.strokes = 0
	elif strokes > 0:
		light.load = maxf(light.load, minf(strokes * 0.5, (t - light.begun_s) * 1.6 / _light.change_s))


# --- the deck gun -----------------------------------------------------------

## Air drag that makes her furthest shot come out at the range in the books.
static func drag(kind: Dictionary) -> float:
	if not _drag.has(kind.id):
		var low := 0.0001
		var high := 1.0
		for i in 50:
			var middle := (low + high) * 0.5
			if _flight(kind, kind.elevation_deg[1], middle).x > kind.range_m:
				low = middle
			else:
				high = middle
		_drag[kind.id] = low
	return _drag[kind.id]


## (range in metres, seconds) of a shell that meets nothing on its way to the sea.
static func flight(kind: Dictionary, elevation: float) -> Vector2:
	return _flight(kind, elevation, drag(kind))


static func _flight(kind: Dictionary, elevation: float, k: float) -> Vector2:
	var along: float = kind.muzzle_mps * cos(deg_to_rad(elevation))
	var up: float = kind.muzzle_mps * sin(deg_to_rad(elevation))
	var low := 0.0
	var high := 1.0
	while _height(up, k, high) > 0.0:
		high *= 2.0
	for i in 40:
		var middle := (low + high) * 0.5
		if _height(up, k, middle) > 0.0:
			low = middle
		else:
			high = middle
	return Vector2(along / k * (1.0 - exp(-k * low)), low)


static func _height(up: float, k: float, t: float) -> float:
	return MUZZLE_M + (up + GRAVITY / k) / k * (1.0 - exp(-k * t)) - GRAVITY * t / k


func _fire_shell(w: SimWorld, g: Dictionary) -> void:
	g.load = 0.0
	g.strokes = 0
	g.fired_s = w.clock.time_s()
	w.tubes.gun_rounds -= 1
	var loose: float = SPREAD_DEG * (1.0 + w.environment.sea_state * 0.22)
	var elevation: float = g.elevation + w.rng.randfn(0.0, loose)
	var bearing := SimUnits.wrap360(w.boat.heading + g.train)
	shells.append({"x": w.boat.x, "y": w.boat.y, "bearing": bearing + w.rng.randfn(0.0, loose), "along": _deck.muzzle_mps * cos(deg_to_rad(elevation)),
		"up": _deck.muzzle_mps * sin(deg_to_rad(elevation)), "t": 0.0})
	w.raise("gun_fired", "info", "", {"bearing_deg": bearing, "range_m": flight(_deck, g.elevation).x, "by": "us", "gun": "deck", "train_deg": g.train, "elevation_deg": g.elevation})
	w.alarm_everyone(w.boat.x, w.boat.y, 200.0, 12000.0)


## Moves one shell on. Returns true when it has come down.
func _fly(w: SimWorld, s: Dictionary, dt: float) -> bool:
	var k := drag(_deck)
	var way := Vector2(sin(deg_to_rad(s.bearing)), cos(deg_to_rad(s.bearing)))
	var parts := 40
	for i in parts:
		s.t += dt / parts
		var gone: float = s.along / k * (1.0 - exp(-k * s.t))
		var height := _height(s.up, k, s.t)
		var at := Vector2(s.x, s.y) + way * gone
		if height < 14.0:
			for ship: SimShip in w.ships:
				if height < hull_height(ship) and not ship.submerged() and not ship.sunk and _within(ship, at):
					_fallen(w, s, at, gone, true)
					strike_ship(w, ship)
					return true
		for r: Dictionary in w.requests.list:
			if r.kind == "shell" and r.has("target") and r.target.health > 0.0 and at.distance_to(Vector2(r.target.x, r.target.y)) < 20.0 \
					and height < maxf(0.0, w.terrain.land_m(at.x, at.y)) + 12.0:
				_fallen(w, s, at, gone, true)
				strike_shore(w, r, at)
				return true
		if height <= 0.0 or w.terrain.has_coast() and height <= w.terrain.land_m(at.x, at.y):
			_fallen(w, s, at, gone, false)
			return true
	return false


static func hull_height(ship: SimShip) -> float:
	return clampf(ship.spec().mast_height_m * 0.3, 2.5, 12.0)


func _within(ship: SimShip, at: Vector2) -> bool:
	var rad := deg_to_rad(ship.heading)
	var axis := Vector2(sin(rad), cos(rad))
	var gap := at - Vector2(ship.x, ship.y)
	return absf(gap.dot(axis)) < ship.length() * 0.5 and absf(gap.dot(Vector2(axis.y, -axis.x))) < ship.spec().beam_m * 0.5


## What the gunner sees of it: where it fell, and on which side of whatever lies nearest to his line of fire.
func _fallen(w: SimWorld, s: Dictionary, at: Vector2, gone: float, hit: bool) -> void:
	var from := Vector2(w.boat.x, w.boat.y)
	var range_m := at.distance_to(from)
	var word := "hit" if hit else ""
	if not hit:
		var closest := 15.0
		var marks: Array = w.ships.filter(func(one: SimShip) -> bool: return w.sensors.can_see(w, one)).map(func(one: SimShip) -> Array:
			return [Vector2(one.x, one.y), one.length() * 0.5 + 15.0])
		marks.append_array(w.requests.list.filter(func(r: Dictionary) -> bool: return r.kind == "shell" and r.has("target") and r.target.seen and r.target.health > 0.0)
			.map(func(r: Dictionary) -> Array: return [Vector2(r.target.x, r.target.y), 25.0]))
		for mark: Array in marks:
			var gap: Vector2 = mark[0] - from
			var off := absf(SimUnits.wrap180(SimUnits.bearing(gap.x, gap.y) - s.bearing))
			if off < closest:
				closest = off
				word = "wide" if sin(deg_to_rad(off)) * gap.length() > mark[1] else ("short" if range_m < gap.length() else "over")
	var seen: bool = range_m < w.sight_range(12000.0, 3000.0)
	w.raise("shell_fall", "info", "", {"gun": "deck", "bearing_deg": w.bearing_to_point(at.x, at.y), "range_m": range_m, "flight_s": s.t, "hit": hit and seen,
		"fall": word if seen else "", "seen": seen})
	for r: Dictionary in w.requests.list:
		if r.kind == "shell" and r.has("target") and at.distance_to(Vector2(r.target.x, r.target.y)) < 600.0:
			rouse_shore(w, r)


## A shell of the deck gun's on a ship, whoever laid it.
func strike_ship(w: SimWorld, ship: SimShip) -> void:
	ship.hurt(w, _deck.damage * pow(5000.0 / ship.spec().displacement_t, 0.4), "gun")
	w.raise("gun_hit", "notice", "Hit!", {"bearing_deg": w.bearing_to(ship), "range_m": w.distance_to(ship), "by": "us"})


func strike_shore(w: SimWorld, r: Dictionary, at: Vector2) -> void:
	var bearing := w.bearing_to_point(at.x, at.y)
	var distance := w.distance_to_point(at.x, at.y)
	w.raise("gun_hit", "notice", "Hit!", {"bearing_deg": bearing, "range_m": distance, "by": "us"})
	w.raise("shore_shell", "info", "", {"request": r.id, "bearing_deg": bearing, "range_m": distance, "hit": true})
	SimErrands.shell_hit(w, r, _deck.damage)


func rouse_shore(w: SimWorld, r: Dictionary) -> void:
	if w.clock.time_s() - r.alert_s > 3600.0:
		r.alert_s = w.clock.time_s()
		w.signals.append({"at_s": w.clock.time_s() + w.rng.randf_range(120.0, 500.0), "from": "", "x": w.boat.x, "y": w.boat.y, "error_m": 900.0})


# --- the light gun ----------------------------------------------------------

## Rounds gone in this moment.
func _spend(w: SimWorld, dt: float) -> int:
	var g: Dictionary = guns.light
	g.wait += _light.rate_per_min / 60.0 * dt
	var count := mini(int(g.wait), in_drum)
	g.wait -= int(g.wait)
	in_drum -= count
	light_rounds -= count
	g.fired_s = w.clock.time_s()
	return count


func _burst(w: SimWorld, count: int) -> void:
	var g: Dictionary = guns.light
	var aim := _direction(w.boat.heading + g.train, g.elevation)
	for p: Dictionary in w.air.planes:
		_at_plane(w, p, aim, count)
	for ship: SimShip in w.ships:
		if not ship.sunk and not ship.submerged() and w.distance_to(ship) < _light.reach_m:
			_at_ship(w, ship, count)
	if w.tick_second % 5 == 0:
		w.alarm_everyone(w.boat.x, w.boat.y, 200.0, 6000.0)


static func _direction(bearing: float, elevation: float) -> Vector3:
	var flat := cos(deg_to_rad(elevation))
	return Vector3(sin(deg_to_rad(bearing)) * flat, cos(deg_to_rad(bearing)) * flat, sin(deg_to_rad(elevation)))


## Where to point so that bullets and target meet: ahead of her, and a little high.
func lead(w: SimWorld, at: Vector3, moving: Vector3) -> Vector3:
	var gap := at - Vector3(w.boat.x, w.boat.y, MUZZLE_M)
	var seconds := 0.0
	for i in 4:
		seconds = (gap + moving * seconds).length() / (_light.muzzle_mps * 0.78)
	return gap + moving * seconds + Vector3(0.0, 0.0, 0.5 * GRAVITY * seconds * seconds)


static func plane_way(p: Dictionary) -> Vector3:
	var flat: float = p.speed * SimUnits.KN_TO_MPS
	return Vector3(sin(deg_to_rad(p.heading)) * flat, cos(deg_to_rad(p.heading)) * flat, 0.0)


func _at_plane(w: SimWorld, p: Dictionary, aim: Vector3, count: int) -> void:
	var to := lead(w, Vector3(p.x, p.y, p.height), plane_way(p))
	var distance := to.length()
	if distance > _light.reach_m * 1.6 or p.state == "falling":
		return
	var off := rad_to_deg(aim.angle_to(to))
	p.shaken = clampf(p.get("shaken", 0.0) + 0.02 * count * exp(-off * off / 18.0), 0.0, 1.0)
	if distance > _light.reach_m:
		return
	var width := 0.8 + rad_to_deg(6.0 / distance)  # the stream spreads, and she is a big mark close to
	var chance := 0.22 * exp(-off * off / (2.0 * width * width)) * clampf(1.25 - distance / _light.reach_m, 0.0, 1.0)
	for i in count:
		if w.rng.randf() < chance:
			w.air.struck(w, p, _light.plane_damage)


func _at_ship(w: SimWorld, ship: SimShip, count: int) -> void:
	var g: Dictionary = guns.light
	var distance := maxf(w.distance_to(ship), 10.0)
	var to := lead(w, Vector3(ship.x, ship.y, hull_height(ship) * 0.5), Vector3.ZERO)
	var off := absf(SimUnits.wrap180(w.bearing_to(ship) - w.boat.heading - g.train))
	var half := rad_to_deg(atan2(ship.length() * 0.5 * maxf(0.2, absf(sin(deg_to_rad(ship.heading - w.bearing_to(ship))))), distance))
	var high := absf(g.elevation - rad_to_deg(asin(to.z / to.length())))
	if off > half + 0.6 or high > rad_to_deg(atan2(hull_height(ship) * 0.5, distance)) + 0.5:
		return
	var hits := 0
	for i in count:
		hits += int(w.rng.randf() < 0.5 * clampf(1.2 - distance / _light.reach_m, 0.0, 1.0))
	if hits == 0:
		return
	ship.alarm(w, w.boat.x, w.boat.y, 100.0)
	ship.gun_wait = maxf(ship.gun_wait, minf(ship.gun_wait + hits * 1.5, 12.0))  # her gun's crew keep their heads down
	if ship.spec().displacement_t < 1200.0:
		ship.hurt(w, _light.damage * hits * pow(5000.0 / ship.spec().displacement_t, 0.4), "light")


# --- view -------------------------------------------------------------------

func snapshot(w: SimWorld) -> Dictionary:
	var view := {}
	for id: String in guns:
		var g: Dictionary = guns[id]
		var deck := id == "deck"
		var kind := weapon(id)
		view[id] = {"weapon": kind.id, "name": kind.name, "gunner": g.player if g.player != 0 else null, "crewed": crewed(w) if deck else g.get("sailors", false), "works": works(w, id),
			"loaded": g.load >= 1.0 if deck else in_drum > 0, "load": g.load, "strokes": 0 if deck and g.load >= 1.0 else mini(g.get("strokes", 0), STROKES[id].size() - 1), "strokes_of": STROKES[id].size(), "stage": STROKES[id][g.get("strokes", 0)] if g.get("strokes", 0) < STROKES[id].size() and not (g.load >= 1.0 and deck) else null, "train_deg": g.train, "elevation_deg": g.elevation, "firing": g.trigger,
			"rounds": w.tubes.gun_rounds if deck else light_rounds, "in_drum": (1 if g.load >= 1.0 else 0) if deck else in_drum,
			"range_m": flight(kind, g.elevation).x if deck else float(kind.reach_m), "elevation_limits_deg": kind.elevation_deg.duplicate(), "train_limit_deg": kind.train_arc_deg}
	return view
