class_name SimShip
extends SimObject
## A surface ship and the officers aboard it. They act only on what they have seen or heard:
## `datum` is where they believe the submarine is, and `sigma` how unsure they are.

const ODDITIES := ["tick", "flutter", "whine", "even"]
const LOST_AFTER_S := 300.0   ## without a sign of us for this long, she has lost us

var id := ""
var spec_id := ""
var side := "enemy"
var x := 0.0
var y := 0.0
var depth := 0.0            ## how far below her normal waterline; 0 for a ship on the surface
var heading := 0.0
var turn_rate := 0.0
var speed := 0.0
var heading_order := 0.0
var speed_order := 0.0

var health := 1.0
var others_harm := 0.0      ## how much of the damage somebody else did
var sunk_by_others := false
var sinking := 0.0
var sunk := false
var burning := false
var list_deg := 0.0

var state := "steady"        ## steady, investigate, sprint, listen, attack, open_out, dodge
var state_since := 0.0
var state_for := 0.0
var base_course := 0.0
var base_speed := 0.0
var zigzag := true
var practice := false        ## a friendly target for exercises: sees nothing, minds nothing
var route: Array = []        ## [x, y] points still to visit
var route_loops := false
var reported_at := -9999.0
var ward := ""               ## the ship this one protects
var alert := 0.0
var datum_x := 0.0
var datum_y := 0.0
var datum_vx := 0.0
var datum_vy := 0.0
var sigma := -1.0            ## metres; below zero means no idea at all
var last_contact := -99999.0
var last_visual := -99999.0
var alarmed_at := -1.0
var goal_x := 0.0
var goal_y := 0.0
var depth_guess := 40.0
var charges := 0
var attacks := 0
var search_leg := 0
var gun_wait := 0.0
var gun_flash_s := -99.0
var heard_now := false
var pinging := false
var creeping := false
var patience_factor := 1.0
var rest_until := -1.0       ## has given up; a faint sound will not bring her back before then
var hunt_since := -1.0       ## when this hunt began
var times_lost := 0          ## how often she has had us and lost us again
var hunt_zeal := 1.0         ## how much of her usual time she gives to this hunt
var wary_until := -1.0       ## shot at: keeps her distance until then

var loiter := false         ## fishing: goes nowhere in particular
var anchored := false       ## lying in an anchorage with her fires low
var unmasked := false       ## a trap that has dropped her screens
var tells := false          ## a fisherman who will report what he saw
var saw_us_s := -1.0
var oddity := ""            ## what is wrong with her screws, for a good ear: one of ODDITIES
var heard_us := false       ## has had her for certain in this hunt
## The officer in command. No two are alike, and nothing tells the crew which one it has met.
var temper := {"patience": 1.0, "guile": 0.0, "dash": 1.0, "nerve": 1.0, "eyes": 1.0, "alarm": "away"}

var _spec := {}


## Gives her a captain. The same patrol always meets the same people.
func man(rng: RandomNumberGenerator, theatre: String) -> void:
	var reactions := ["away", "away", "away", "press_on", "press_on", "inshore", "inshore", "towards"]
	temper = {"patience": rng.randf_range(0.55, 1.45), "guile": rng.randf(), "dash": rng.randf_range(0.65, 1.5), "nerve": rng.randf_range(0.5, 1.6),
		"eyes": rng.randf_range(0.75, 1.25), "alarm": reactions[rng.randi() % reactions.size()]}
	for t: Array in _spec.get("tells", []):
		tells = tells or t[0] == theatre and rng.randf() < t[1]


func setup(new_id: String, kind: String) -> void:
	id = new_id
	spec_id = kind
	_restored()
	if _spec.weapons.has("charges"):
		charges = _spec.weapons.charges.count


func _restored() -> void:
	_spec = SimData.ship(spec_id)


## Names the sound of her, and nothing else about her.
func sound_key(w: SimWorld) -> String:
	return "s%d" % (hash([w.seed_value, id]) % 1000000)


func spec() -> Dictionary:
	return _spec


func length() -> float:
	return _spec.length_m


## Escorts hunt. Everything else ("merchant", "warship") keeps its course and relies on them.
func is_escort() -> bool:
	return _spec.type == "escort"


func submerged() -> bool:
	return depth > 0.0


func hears_torpedoes() -> bool:
	return is_escort() and speed < 15.0


## What our hydrophones make of her.
func sound_kind() -> String:
	return "electric" if creeping else _spec.noise.kind


func top_speed() -> float:
	return _spec.max_speed_kn * clampf(health * 1.5 - 0.15, 0.0, 1.0)


func noise_db() -> float:
	if sunk:
		return 0.0
	if anchored or state == "wait" or loiter and speed < 0.4:
		return 88.0  # everything stopped, and nobody speaks
	if creeping:
		return _spec.hunt.creep_db
	return _spec.noise.base_db + _spec.noise.per_knot_db * speed


func hunting() -> bool:
	return state in ["investigate", "sprint", "listen", "attack", "open_out", "wait"]


## Does the short path from (px, py) along `move` cross the hull?
func crossed_by(px: float, py: float, move: Vector2) -> bool:
	var rad := deg_to_rad(heading)
	var axis := Vector2(sin(rad), cos(rad))
	var side_axis := Vector2(axis.y, -axis.x)
	var start := Vector2(px - x, py - y)
	if start.length_squared() > pow(length() + 20.0, 2.0):
		return false
	for f in [0.0, 0.5, 1.0]:
		var p: Vector2 = start + move * f
		if absf(p.dot(axis)) < length() * 0.5 and absf(p.dot(side_axis)) < _spec.beam_m * 0.5 + 1.2:
			return true
	return false


func step(dt: float) -> void:
	if sunk:
		return
	var wanted := minf(speed_order, top_speed())
	speed += (wanted - speed) * dt / _spec.acceleration_time_s
	var error := SimUnits.wrap180(heading_order - heading)
	var limit := rad_to_deg(speed * SimUnits.KN_TO_MPS / _spec.turning_radius_m)
	var turn := clampf(error * 0.12, -limit, limit)
	turn_rate += (turn - turn_rate) * dt / 5.0
	heading = SimUnits.wrap360(heading + turn_rate * dt)
	var ahead := speed * SimUnits.KN_TO_MPS * dt
	x += sin(deg_to_rad(heading)) * ahead
	y += cos(deg_to_rad(heading)) * ahead


func hurt_by_us() -> bool:
	return not sunk and 1.0 - health - others_harm > 0.2


## Sinking, or flooding slowly. True once she is past doing anything else.
func doomed() -> bool:
	return sinking > 0.0 or health < 0.25


## Up anchor and out to sea, slanting away along the coast.
func weigh(w: SimWorld) -> void:
	anchored = false
	base_course = SimUnits.wrap360(w.terrain.coast().bearing_deg + 180.0 + (60.0 if hash(id + str(w.seed_value)) % 2 == 0 else -60.0))
	base_speed = _spec.cruise_speed_kn


func _sink_or_settle(w: SimWorld) -> bool:
	if sinking > 0.0:
		sinking += 1.0 / (90.0 + _spec.displacement_t * 0.045)
		list_deg += 0.05
		speed_order = 0.0
		if sinking >= 1.0:
			sunk = true
			w.ship_sunk(self)
		return true
	if health < 0.25:
		# Holed too badly to save: she settles over the next quarter of an hour or so.
		health -= 0.25 / 900.0
		if health <= 0.0:
			hurt(w, 0.01, "flooding")
	return false


func step_second(w: SimWorld) -> void:
	if sunk or _sink_or_settle(w):
		return
	_follow_route()
	if practice:
		_command_merchant(w)
		_keep_off_shore(w)
		return
	_look(w)
	if anchored:
		# A merchant ship cannot raise steam in time to matter. An escort is under way in some minutes.
		speed_order = 0.0
		heading_order = heading
		if is_escort() and alarmed_at >= 0.0 and w.clock.time_s() - alarmed_at > 900.0:
			anchored = false
		elif _spec.type == "warship" and alarmed_at >= 0.0 and w.clock.time_s() - alarmed_at > 1200.0:
			weigh(w)  # she kept steam up, and will not wait for a second attack
		return
	if is_escort():
		_listen_for_boat(w)
		if sigma >= 0.0:
			datum_x += datum_vx
			datum_y += datum_vy
			sigma += 0.9 if hunting() else 1.4
		_command_escort(w)
	else:
		_command_merchant(w)
	_keep_off_shore(w)
	_shoot(w)


# --- senses -----------------------------------------------------------------

func _look(w: SimWorld) -> void:
	var boat := w.boat
	var eyes: float = _spec.sensors.lookout * temper.eyes
	var distance := w.distance_to(self)
	var chance := 0.0
	var accuracy := 120.0
	if boat.surfaced():
		var aspect := lerpf(0.65, 1.0, absf(sin(deg_to_rad(w.bearing_to(self) - boat.heading))))
		var reach: float = w.sight_range(11000.0, 1900.0) * aspect * (0.7 + 0.3 * eyes)
		if w.sensors.lamp:
			reach = maxf(reach, minf(3000.0 if SimErrands.shaded(w) else 9000.0, w.environment.visibility_m))  # a lamp shows further than a hull
		chance = 0.07 * clampf(1.3 - distance / reach, 0.0, 1.0) * (1.6 if alert > 0.3 else 1.0)
		accuracy = 60.0 + distance * 0.05
	elif w.sensors.eye_height > 0.15 and w.sensors.scope != "":
		var mast := 1.0 if w.sensors.scope == "search" else 0.6
		var reach: float = w.sight_range(1500.0, 220.0) * mast * clampf(0.6 + w.sensors.eye_height * 0.35, 0.6, 1.4) \
			* (0.7 + absf(boat.speed) * 0.16) / (0.35 + w.environment.sea_state * 0.31)  # a periscope shows for miles on a flat sea
		chance = 0.05 * clampf(1.15 - distance / reach, 0.0, 1.0) * eyes * (3.0 if alert > 0.3 else 1.0)
		accuracy = 90.0
	if boat.surfaced() and w.radar_fitted(self) and w.boat.depth < boat.spec().draught_m + 1.0:
		# Radar finds a surfaced boat in the dark as easily as by day; a rough sea hides her small echo.
		var reach: float = _spec.sensors.radar_range_m * (1.0 - w.environment.sea_state * 0.08)
		chance = maxf(chance, 0.05 * clampf(1.2 - distance / reach, 0.0, 1.0))
	if chance > 0.0 and w.rng.randf() < chance:
		last_visual = w.clock.time_s()
		times_lost = 0  # seeing is believing
		alarm(w, boat.x, boat.y, accuracy)
		_sighted(w)
		w.enemy_has_us(self, "sight")


## Seeing her shows which way she is going. Only a submarine makes use of that.
func _sighted(_w: SimWorld) -> void:
	pass


func _listen_for_boat(w: SimWorld) -> void:
	heard_now = false
	var sensors: Dictionary = _spec.sensors
	var boat := w.boat
	var distance := maxf(w.distance_to(self), 20.0)
	pinging = false
	var skill: float = _spec.hunt.skill * w.enemy_skill
	var own_db: float = sensors.hydrophone_db + maxf(0.0, speed - sensors.self_noise_from_kn) * sensors.self_noise_db_per_kn + (w.environment.sea_state - 2.0) * 2.2
	if w.clock.time_s() < w.ordnance.reverb_until:
		own_db += 14.0
	if not boat.surfaced() and w.below_layer(boat.depth):
		own_db += 8.0
	# Straight overhead she hears mostly herself, and has no bearing to follow.
	if speed < 15.0 and distance < 11000.0 and (distance > boat.depth * 1.1 or boat.surfaced()):
		var excess: float = boat.noise_db - 15.0 * log(distance) / log(10.0) - own_db
		if excess > -6.0 and w.rng.randf() < 0.09 * skill / (1.0 + exp(-excess / 1.6)):
			_fix(w, (distance * 0.2 + 60.0) * (1.5 if w.below_layer(boat.depth) else 1.0), clampf(0.4 + excess * 0.035, 0.4, 0.92))  # a loud boat gives away her course too
	if w.active_sonar_fitted(self) and hunting() and state != "wait" and speed < sensors.active_max_kn:
		pinging = w.tick_second % 4 == 0
		if pinging and distance < sensors.active_range_m * 2.5 and not boat.surfaced():
			w.raise("asdic_ping", "warning", "", {"bearing_deg": w.bearing_to(self), "strength": clampf(500.0 / distance, 0.05, 1.0)})
		var dead_zone := boat.depth * 2.2
		if pinging and distance < sensors.active_range_m and distance > dead_zone and boat.depth > 6.0:
			var aspect := lerpf(0.3, 1.0, absf(sin(deg_to_rad(w.bearing_to(self) - boat.heading))))
			var chance: float = 0.34 * skill * aspect * (1.0 - distance / sensors.active_range_m) * (0.06 if w.below_layer(boat.depth) else 1.0)
			# In shallow water the bottom answers as well, and a boat lying on it is one lump among many.
			chance *= clampf(w.chart_depth(boat.x, boat.y) / 90.0, 0.35, 1.0) * (0.4 if boat.bottomed else 1.0)
			if w.rng.randf() < chance:
				_fix(w, 30.0 + distance * 0.04, 0.8)
				depth_guess = clampf(boat.depth * 0.8 + w.rng.randfn(0.0, 24.0), 15.0, 110.0)


## A sign of us. If it is the first for a good while, she had lost us, and wonders whether this one is real.
func _touch(w: SimWorld) -> void:
	if hunting() and w.clock.time_s() - last_contact > LOST_AFTER_S:
		times_lost += 1
	last_contact = w.clock.time_s()


## Every time she loses us she believes a little less in finding us again.
func _zeal() -> float:
	return pow(0.6, mini(times_lost, 4))


## Has had enough: goes back to her work, and a faint sound will not bring her round for some time.
func _give_up(w: SimWorld) -> void:
	times_lost += 1
	rest_until = w.clock.time_s() + 1200.0
	sigma = -1.0
	alert = 0.35
	alarmed_at = -1.0
	_enter(w, "steady")


## A sound bearing or echo, folded into what they already believe.
func _fix(w: SimWorld, error_m: float, course_sense: float) -> void:
	error_m *= w.enemy_error()
	heard_now = true
	heard_us = true
	_touch(w)
	alert = 1.0
	var mx := w.boat.x + w.rng.randfn(0.0, error_m)
	var my := w.boat.y + w.rng.randfn(0.0, error_m)
	if sigma < 0.0:
		datum_x = mx
		datum_y = my
		sigma = error_m
	else:
		var gain := sigma * sigma / (sigma * sigma + error_m * error_m)
		datum_x += (mx - datum_x) * gain
		datum_y += (my - datum_y) * gain
		sigma = maxf(error_m * 0.6, sigma * sqrt(1.0 - gain * 0.7))
	var way := w.boat.speed * SimUnits.KN_TO_MPS * course_sense
	datum_vx = sin(deg_to_rad(w.boat.heading)) * way + w.rng.randfn(0.0, 0.25)
	datum_vy = cos(deg_to_rad(w.boat.heading)) * way + w.rng.randfn(0.0, 0.25)
	_react(w, true)
	_tell_partners(w, error_m)
	_report(w)
	w.enemy_has_us(self, "sound")


## Escorts hunting together pass bearings by voice and lamp, so one can listen while another runs in.
func _tell_partners(w: SimWorld, error_m: float) -> void:
	if not is_escort():
		return
	for s: SimShip in w.ships:
		if s == self or not s.is_escort() or s.sunk or not s.hunting() or Vector2(s.x - x, s.y - y).length() > 3500.0:
			continue
		var passed := error_m * 1.5 + 60.0
		s._touch(w)
		if s.sigma < 0.0 or s.sigma > passed:
			s.datum_x = datum_x
			s.datum_y = datum_y
			s.datum_vx = datum_vx
			s.datum_vy = datum_vy
			s.sigma = passed


## What she does about a new idea of where we are.
func _react(w: SimWorld, heard: bool) -> void:
	if not is_escort() or hunting() and state != "wait":
		return
	if _spec.has("disguise") and not unmasked and not _worth_unmasking(w):
		return
	if state == "wait" or not heard or (state != "dodge" and w.clock.time_s() > rest_until):
		_enter(w, "investigate")


## Somebody has told them, or shown them, roughly where to look.
## Goes after submarines: an escort or a U-boat.
func is_hunter() -> bool:
	return _spec.has("hunt")


func alarm(w: SimWorld, at_x: float, at_y: float, error_m: float) -> void:
	if sunk or sinking > 0.0 or practice:
		return
	alert = 1.0
	last_contact = w.clock.time_s()
	if alarmed_at < 0.0:
		alarmed_at = w.clock.time_s()
	if sigma < 0.0 or error_m < sigma:
		datum_x = at_x + w.rng.randfn(0.0, error_m)
		datum_y = at_y + w.rng.randfn(0.0, error_m)
		datum_vx = 0.0
		datum_vy = 0.0
		sigma = error_m
	_react(w, false)
	if error_m <= 600.0:
		_report(w)


func _report(w: SimWorld) -> void:
	if _spec.get("mute", false):
		return
	if _spec.get("protected", "") == "fishing":
		_gossip(w)
		return
	if w.clock.time_s() - reported_at > 900.0:
		reported_at = w.clock.time_s()
		w.report_submarine(self)


## He may tell, and it takes him a while. What his crew does meanwhile can be seen, and proves nothing.
func _gossip(w: SimWorld) -> void:
	if saw_us_s >= 0.0:
		return
	saw_us_s = w.clock.time_s()
	if tells:
		w.signals.append({"at_s": saw_us_s + w.rng.randf_range(600.0, 1800.0), "from": id, "x": w.boat.x, "y": w.boat.y, "error_m": 1500.0})
	if w.sensors.can_see(w, self):
		var hasty := w.rng.randf() < (0.65 if tells else 0.3)
		w.raise("sighting", "notice", "The fishing boat has seen us. " + ("They are hauling in their nets in a hurry." if hasty else ["Someone aboard her is waving.", "They have gone back to their nets.", "They are standing and looking at us."][w.rng.randi() % 3]),
			{"kind": "fishing", "contact": w.sensors.id_for(id), "bearing_deg": w.bearing_to(self), "range_m": w.distance_to(self)})


## The screens stay up until she is sure of a surfaced boat close enough for her guns, or a torpedo has been fired at her.
func _worth_unmasking(w: SimWorld) -> bool:
	var near: bool = w.boat.surfaced() and w.clock.time_s() - last_visual < 20.0 and w.distance_to(self) < 2600.0 * temper.dash
	if near or state == "dodge" or health < 1.0:
		unmasked = true
		if w.sensors.can_see(w, self):
			w.raise("sighting", "alarm", "Her sides are dropping! She has guns behind there!", {"kind": "trap", "contact": w.sensors.id_for(id), "bearing_deg": w.bearing_to(self), "range_m": w.distance_to(self)})
	return unmasked


## A wireless report from another ship. An escort with nobody to protect comes to help if it can
## get there in a couple of hours; one with a convoy stays unless it is close; others keep clear.
func hear_report(w: SimWorld, at_x: float, at_y: float, error_m: float) -> void:
	var gap := Vector2(at_x - x, at_y - y).length()
	var guarding := ward != "" and w.ship(ward) != null and not w.ship(ward).sunk
	if is_escort() and gap < (5000.0 if guarding else 60000.0):
		alarm(w, at_x, at_y, error_m)
	elif not is_escort() and gap < 15000.0:
		alarm(w, at_x, at_y, error_m)


func _follow_route() -> void:
	if route.is_empty():
		return
	var gap := Vector2(route[0][0] - x, route[0][1] - y)
	if gap.length() < 600.0:
		if route_loops:
			route.append(route[0])
		if route_loops or route.size() > 1:
			route.pop_front()
	base_course = SimUnits.bearing(route[0][0] - x, route[0][1] - y)


## Nobody steers onto rocks, however keen the hunt: takes the clear heading nearest to the one wanted.
func _keep_off_shore(w: SimWorld) -> void:
	if not w.terrain.has_coast():
		return
	var ahead := 60.0 + speed * 8.0
	if w.chart_depth(x + sin(deg_to_rad(heading)) * ahead, y + cos(deg_to_rad(heading)) * ahead) - depth < 5.0:
		# Too near to turn in time: engines astern, and she is worked round on the spot.
		# The way to the deepest water does not change its mind, so she can't swing to and fro until she is ashore.
		speed = maxf(minf(speed, 1.0), speed * 0.88) if w.chart_depth(x, y) - depth > 7.0 else 0.0
		heading_order = _deepest_way(w)
		speed_order = 5.0
		heading = SimUnits.wrap360(heading + clampf(SimUnits.wrap180(heading_order - heading), -3.0, 3.0))
		return
	var best := heading_order
	var most := -1.0
	for off: float in [0.0, 20.0, -20.0, 45.0, -45.0, 75.0, -75.0, 110.0, -110.0, 160.0, -160.0]:
		var way := deg_to_rad(heading_order + off)
		var clear := true
		var room := 0.0
		for out: float in [60.0, 130.0, 200.0, 280.0, 360.0, 450.0, 600.0, 800.0, 1000.0, 1400.0, 1800.0]:
			var under_her := w.chart_depth(x + sin(way) * out, y + cos(way) * out) - depth
			clear = clear and under_her > 15.0
			if under_her < 5.0:
				break
			room += minf(under_her, 15.0)
		if clear:
			heading_order += off
			return
		if room > most:
			most = room
			best = heading_order + off
	# Shoals all round: the way with the most water, and slowly.
	heading_order = best
	speed_order = minf(speed_order, 5.0)


func _deepest_way(w: SimWorld) -> float:
	var best := heading
	var most := -INF
	for i in 16:
		var way := deg_to_rad(i * 22.5)
		var water := 0.0
		for out: float in [80.0, 200.0, 400.0, 800.0]:
			water += minf(w.chart_depth(x + sin(way) * out, y + cos(way) * out), 60.0)
		if water > most:
			most = water
			best = i * 22.5
	return best


func dodge_torpedo(w: SimWorld, t: Dictionary) -> void:
	if practice:
		return
	if anchored:
		alarm(w, t.from_x, t.from_y, 350.0)
		return
	var comb := SimUnits.wrap360(t.heading + 180.0)
	if absf(SimUnits.wrap180(comb - heading)) > 90.0:
		comb = t.heading
	heading_order = comb
	speed_order = _spec.max_speed_kn
	times_lost = 0
	alarm(w, t.from_x, t.from_y, 350.0)
	_enter(w, "dodge", 60.0 if is_escort() else 45.0)
	if is_escort():
		# Turning away at full speed loses the submarine, and nobody hurries back into torpedoes.
		sigma = maxf(sigma, 320.0)
		wary_until = w.clock.time_s() + 480.0 / temper.nerve
	# The others learn of it by flag, lamp or siren, which takes a little while.
	w.enemy_has_us(self, "torpedo")
	w.signals.append({"at_s": w.clock.time_s() + w.rng.randf_range(25.0, 60.0), "from": id, "x": t.from_x, "y": t.from_y, "error_m": 500.0})


# --- decisions --------------------------------------------------------------

func _enter(w: SimWorld, next: String, seconds: float = 0.0) -> void:
	state = next
	state_since = w.clock.time_s()
	state_for = seconds
	creeping = false


func _elapsed(w: SimWorld) -> float:
	return w.clock.time_s() - state_since


func _steer_to(px: float, py: float) -> float:
	heading_order = SimUnits.bearing(px - x, py - y)
	return Vector2(px - x, py - y).length()


func _command_merchant(w: SimWorld) -> void:
	var t := w.clock.time_s()
	if state == "dodge" and _elapsed(w) < state_for:
		return
	if alarmed_at >= 0.0 and t - alarmed_at < 2400.0 * temper.nerve and not loiter:
		_take_fright(w)
		return
	state = "steady"
	speed_order = base_speed
	heading_order = base_course
	if loiter:
		# Hauls, drifts, and moves on a little.
		var turn := int((t + absf(x)) / 900.0)
		speed_order = [0.0, base_speed, 0.0, base_speed * 1.6][turn % 4]
		heading_order = base_course + [0.0, 70.0, 70.0, 200.0][turn % 4]
	elif zigzag:
		heading_order += [0.0, 25.0, 0.0, -25.0][int((t + 200.0) / 420.0) % 4]


## Masters differ: most turn away, some hold on for port, some make for shallow water, and a few put their bows to it.
func _take_fright(w: SimWorld) -> void:
	var t := w.clock.time_s()
	var away := SimUnits.bearing(x - datum_x, y - datum_y)
	speed_order = _spec.max_speed_kn
	state = "steady"
	match temper.alarm:
		"press_on":
			heading_order = base_course + (35.0 if int(t / 180.0) % 2 == 0 else -35.0)
			return
		"inshore":
			var coast: Variant = w.seabed.get("coast", {}).get("bearing_deg")
			if coast != null and absf(SimUnits.wrap180(float(coast) - away - 180.0)) > 50.0:
				heading_order = float(coast)
				return
		"towards":
			if t - alarmed_at < 420.0:
				heading_order = away + 180.0
				return
	heading_order = away + (22.0 if int(t / 240.0) % 2 == 0 else -22.0)


func _command_escort(w: SimWorld) -> void:
	var t := w.clock.time_s()
	var hunt: Dictionary = _spec.hunt
	var charge_of := w.ship(ward) if ward != "" else null
	var guarding := charge_of != null and not charge_of.sunk
	# Whoever is left behind by a great ship to keep a submarine down takes their time over it.
	var hurried: bool = guarding and charge_of.spec().type != "warship"
	var patience: float = hunt.patience_s * 0.6 * _zeal() * patience_factor / w.enemy_error() * (0.55 if hurried else 1.0) * (1.0 if charges > 0 else 0.4) * temper.patience
	if state == "wait":
		speed_order = 0.0
		if _elapsed(w) > state_for:
			_give_up(w)
		return
	if not hunting() and state != "dodge":
		hunt_since = -1.0
	elif hunt_since < 0.0:
		hunt_since = t
		hunt_zeal = _zeal()
	var longest: float = hunt.patience_s * hunt_zeal * patience_factor / w.enemy_error() * (1.1 if hurried else 2.3) * temper.patience
	if charges <= 0:
		longest = minf(longest, 420.0 if hurried else 1500.0)
	if hunting() and not state in ["attack", "wait"] and ((t - last_contact > patience and state != "investigate") or t - hunt_since > longest):
		if temper.guile > 0.62 and not guarding and sigma >= 0.0 and heard_us:
			# He makes a show of leaving, or simply stops, and listens in the dark for somebody to come up.
			heard_us = false
			_enter(w, "wait", 700.0 + 1000.0 * temper.guile)
			return
		_give_up(w)
	if hunting() and not state in ["attack", "open_out"] and _enough_hunting(w, guarding):
		# Half a convoy's screen hunts, and nowhere more than two together: the rest have ships to guard and a beat to keep.
		rest_until = t + 600.0
		sigma = -1.0
		_enter(w, "steady")
	match state:
		"steady":
			_keep_station(w, charge_of)
		"dodge":
			if _elapsed(w) > state_for:
				_enter(w, "investigate")
		"investigate":
			speed_order = hunt.search_kn + 7.0
			var gap := _steer_to(datum_x, datum_y)
			if gap < maxf(700.0, sigma * 1.2):
				_start_listening(w)
		"listen":
			_listen(w)
		"sprint":
			speed_order = hunt.search_kn
			if _steer_to(goal_x, goal_y) < 220.0 or _elapsed(w) > 260.0:
				_start_listening(w)
			elif heard_now and sigma < 150.0 and charges > 0 and w.clock.time_s() > wary_until:
				_begin_attack(w)
		"attack":
			_press_attack(w)
		"open_out":
			speed_order = hunt.search_kn + 2.0
			if _elapsed(w) > state_for:
				_start_listening(w)


func _keep_station(w: SimWorld, charge_of: SimShip) -> void:
	var t := w.clock.time_s()
	if charge_of == null:
		speed_order = base_speed
		heading_order = base_course + sin(t / 170.0) * 28.0
		return
	var rad := deg_to_rad(charge_of.heading)
	var ahead := 1250.0
	var across := sin(t / 210.0) * 1100.0
	# Two escorts take a bow each; a third covers the rear.
	var screen := w.ships.filter(func(s: SimShip) -> bool: return s.ward == ward and not s.sunk and s.sinking <= 0.0)
	var place := screen.find(self)
	if screen.size() > 1 and place < 2:
		across = across * 0.45 + (850.0 if place == 0 else -850.0)
	elif place >= 2:
		ahead = -1100.0 - 300.0 * (place - 2)
	var gx := charge_of.x + sin(rad) * ahead + cos(rad) * across
	var gy := charge_of.y + cos(rad) * ahead - sin(rad) * across
	var gap := _steer_to(gx, gy)
	speed_order = clampf(charge_of.speed + gap / 130.0, 6.0, 18.0)


func _start_listening(w: SimWorld) -> void:
	var seconds := w.rng.randf_range(80.0, 130.0)
	_enter(w, "listen", seconds)
	if _spec.hunt.creep and attacks > 0 and w.rng.randf() < 0.45:
		creeping = true
		state_for = w.rng.randf_range(300.0, 600.0)


func _listen(w: SimWorld) -> void:
	speed_order = _spec.hunt.creep_kn if creeping else _spec.hunt.listen_kn
	_steer_to(datum_x, datum_y)
	var sure_enough: float = (110.0 if attacks == 0 else 150.0) * temper.dash
	var bold := w.clock.time_s() > wary_until
	if heard_now and sigma < sure_enough and charges > 0 and _elapsed(w) > 15.0 and bold:
		_begin_attack(w)
	elif _elapsed(w) > state_for:
		if w.clock.time_s() - last_contact < 60.0 and sigma < 260.0 and charges > 0 and bold:
			_begin_attack(w)
			return
		search_leg += 1
		var spread := clampf(sigma * 1.1, 250.0 if bold else 1400.0, 2600.0)
		var angle := deg_to_rad(search_leg * 137.0 + w.rng.randf_range(-20.0, 20.0))
		goal_x = datum_x + sin(angle) * spread
		goal_y = datum_y + cos(angle) * spread
		_enter(w, "sprint")


## Others with a better idea of where she is are already seeing to it.
func _enough_hunting(w: SimWorld, guarding: bool) -> bool:
	var better := 0
	var screen := 1
	for s: SimShip in w.ships:
		if s == self or s.sunk or not s.is_escort():
			continue
		var beside := guarding and s.ward == ward
		screen += int(beside)
		if s.hunting() and (beside or Vector2(s.x - x, s.y - y).length() < 6000.0) and (s.state in ["attack", "open_out"] or s.sigma < sigma or (s.sigma == sigma and s.id < id)):
			better += 1
	return better >= (mini(ceili(screen * 0.5), 2) if guarding else 2)


## Only one runs in at a time: the others would deafen it, and lose her in the noise. They stand off and listen.
func _begin_attack(w: SimWorld) -> void:
	if w.ships.any(func(s: SimShip) -> bool: return s != self and s.is_escort() and not s.sunk and s.state in ["attack", "open_out"] and Vector2(s.x - x, s.y - y).length() < 2500.0):
		if state != "listen":
			_start_listening(w)
		return
	_enter(w, "attack")
	goal_x = 99999999.0


func _press_attack(w: SimWorld) -> void:
	speed_order = _spec.hunt.attack_kn
	var gap := Vector2(datum_x - x, datum_y - y).length()
	var seconds := gap / maxf(speed * SimUnits.KN_TO_MPS, 3.0)
	# Aim ahead by the time the run and the sinking charges will take.
	seconds += depth_guess / 2.6 * 0.7
	var ax := datum_x + datum_vx * minf(seconds, 90.0)
	var ay := datum_y + datum_vy * minf(seconds, 90.0)
	var left := _steer_to(ax, ay)
	if gap > 380.0:
		heading_order += sin(w.clock.time_s() / 7.0) * 20.0  # weaves, in case of torpedoes
	if left < 45.0 or (left < 160.0 and left > goal_x):
		_drop_pattern(w)
		_enter(w, "open_out", w.rng.randf_range(65.0, 100.0))
		heading_order = heading + w.rng.randf_range(-15.0, 15.0)
	elif _elapsed(w) > 240.0:
		_start_listening(w)
	goal_x = left


func _drop_pattern(w: SimWorld) -> void:
	attacks += 1
	w.stats.patterns += 1
	var kit: Dictionary = _spec.weapons.charges
	var weapon := SimData.weapon(kit.weapon)
	var count: int = mini(int(kit.pattern), charges)
	charges -= count
	if not w.active_sonar_fitted(self):
		depth_guess = clampf(w.rng.randfn(minf(36.0 + attacks * 7.0, 78.0), 20.0), 15.0, 110.0)
	var rad := deg_to_rad(heading)
	var settings: Array = weapon.settings_m
	var best := 0
	for i in settings.size():
		if absf(settings[i] - depth_guess) < absf(settings[best] - depth_guess):
			best = i
	for i in count:
		var pick := clampi(best + (w.rng.randi_range(-1, 1) if i % 2 == 1 else 0), 0, settings.size() - 1)
		var out: float = [0.0, 1.0, -1.0][i % 3] * weapon.thrower_range_m * w.rng.randf_range(0.8, 1.1)
		var run := float(i / 3) * 4.0
		var forward := run * speed * SimUnits.KN_TO_MPS - 25.0
		w.ordnance.drop(w, x + sin(rad) * forward + cos(rad) * out, y + cos(rad) * forward - sin(rad) * out, kit.weapon, settings[pick] + w.rng.randfn(0.0, 3.0), run + w.rng.randf_range(0.0, 2.0))


func _shoot(w: SimWorld) -> void:
	gun_wait -= 1.0
	var gun: Dictionary = _spec.weapons.get("gun", {})
	if gun.is_empty() or gun_wait > 0.0 or not w.boat.surfaced() or w.clock.time_s() - last_visual > 25.0:
		return
	var distance := w.distance_to(self)
	if distance > gun.range_m * lerpf(0.4, 1.0, w.environment.daylight):
		return
	gun_wait = 60.0 / (gun.rate_per_min * gun.count)
	gun_flash_s = w.clock.time_s()
	var bearing := w.bearing_to(self)
	w.raise("gun_fired", "warning", "", {"bearing_deg": bearing, "range_m": distance, "by": "enemy"})
	var chance: float = 0.28 * exp(-distance / 3000.0) * (1.0 - w.environment.sea_state * 0.09) * lerpf(0.45, 1.0, w.environment.daylight)
	if w.rng.randf() < chance:
		w.raise("gun_hit", "alarm", "We are hit!", {"bearing_deg": bearing, "range_m": distance, "by": "enemy"})
		w.boat._strike(w, gun.damage * w.rng.randf_range(0.6, 1.4), w.rng.randf_range(-1.0, 1.0), 0.5)
	else:
		w.raise("shell_splash", "warning", "", {"bearing_deg": bearing, "range_m": w.rng.randf_range(20.0, 220.0), "by": "enemy"})


func hurt(w: SimWorld, amount: float, how: String) -> void:
	if sunk or practice:
		return
	health = maxf(0.0, health - amount / _spec.toughness)
	list_deg += amount * w.rng.randf_range(-14.0, 14.0)
	if amount > 0.3 or w.rng.randf() < 0.15:
		burning = true
	if health <= 0.0 and sinking <= 0.0:
		sinking = 0.01
		_enter(w, "steady")
		w.raise("contact_sunk", "notice", "She's going down.", {"contact": w.sensors.id_for(id), "bearing_deg": w.bearing_to(self)})
	elif how == "torpedo":
		w.raise("order_ack", "notice", "She's hit but still afloat.", {"command": ""})
