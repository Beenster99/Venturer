class_name SimWorld
extends SimObject
## One engagement or patrol. The host owns it; everyone else sees snapshots. See sim/INTERFACE.md.

signal event_raised(event: Dictionary)

const MAX_TICKS_PER_CALL := 90
const SKILL := {"calm": 0.65, "normal": 0.85, "hard": 1.1}
const SECTIONS := ["clock", "boat", "systems", "noise", "damage", "weapons", "hydrophone", "periscope", "contacts", "solution",
	"environment", "aircraft", "threat", "evidence", "warnings", "objective", "crew", "route", "machinery", "sea", "requests"]

var scenario_id := ""
var seed_value := 0
var difficulty := "normal"
var enemy_skill := 1.0
var environment := {}
var assist := {"helm": true, "depth": true, "trim": true, "hydrophone": true, "periscope": true, "plot": true, "tubes": true, "repair": true, "engines": true, "initiative": true}
var stats := {}
var outcome := {}
var signals: Array = []      ## enemy wireless reports on their way
var stakes := {}
var seabed := {}
var traffic: Array = []      ## other sailings through these waters: {ships, every_h, next_s, count}
var tick_second := 0
var last_ping_s := -INF
var last_blast_s := -INF
var spotted_told := false
var next_event := 1
var oddities := 0            ## how many hunters have been given a sound of their own
var lighting := "white"

var clock := SimClock.new()
var boat := SimBoat.new()
var machinery := SimMachinery.new()
var battery := SimBattery.new()
var rooms := SimRooms.new()
var route := SimRoute.new()
var tubes := SimWeapons.new()
var gunnery := SimGunnery.new()
var ordnance := SimOrdnance.new()
var air := SimAir.new()
var sensors := SimSensors.new()
var fire_control := SimFireControl.new()
var advice := SimAdvice.new()
var weather := SimWeather.new()
var flotsam := SimFlotsam.new()
var wireless := SimWireless.new()
var requests := SimRequests.new()
var shore := SimShore.new()
var ships: Array = []
var rng := RandomNumberGenerator.new()
var terrain: SimTerrain
var skills := {"listening": 0.5, "lookout": 0.5, "torpedoes": 0.5, "engines": 0.5, "handling": 0.5}  ## the sailors' experience, 0 to 1
var theatre := ""            ## "mediterranean", "norway" or "home"
const STROKE_S := 0.6
var _strokes := {}           ## player -> when he last put his back into something
var training := false         ## an exercise in home waters: practice torpedoes, and nobody hunts us

const BOAT_HOME := 40.0       ## what a sound boat and her crew are worth: nearly as much as a supply ship

const UNHEARD_S := 180.0      ## a contact not heard or seen for so long holds nobody at a slow clock
const MINDED_S := 900.0       ## and after so long away she is news again

const SAVE_FORMAT := 3        ## raise it whenever an older save would no longer make sense
const _PARTS := ["clock", "boat", "machinery", "battery", "rooms", "route", "tubes", "gunnery", "ordnance", "air", "sensors", "fire_control", "advice", "weather", "flotsam", "wireless", "requests", "shore"]


static func scenario_ids() -> PackedStringArray:
	return SimData.ids("scenarios")


static func create(scenario: String, options: Dictionary = {}) -> SimWorld:
	var data: Dictionary = options.scenario_data if options.has("scenario_data") else SimData.scenario(scenario)
	if data.is_empty():
		return null
	var world := SimWorld.new()
	world._build(scenario, data, options)
	return world


func _build(scenario: String, data: Dictionary, options: Dictionary) -> void:
	scenario_id = scenario
	seed_value = int(options.get("seed", 1))
	if seed_value == 0:
		seed_value = 1
	rng.seed = seed_value
	difficulty = options.get("difficulty", "normal")
	var date: String = options.get("date", "")
	if date == "":
		date = data.date
	data = SimTraffic.on_date(data, date)
	var lively: bool = data.has("area") and not data.get("training", false) and options.get("strays", true)
	if lively:
		SimTraffic.uneven(data, date, seed_value)
		var strays := SimTraffic.strays(data, scenario, date, seed_value)
		data.ships.append_array(strays.ships)
		data.traffic.append_array(strays.traffic)
	# What the staff asks comes with the campaign. A single patrol may have a request of its own.
	var asked: Array = options.get("requests", options.campaign.get("requests", []) if options.has("campaign") else (SimRequests.for_patrol(data, seed_value, date) if lively else []))
	theatre = data.get("area", {}).get("theatre", "")
	asked = SimErrands.planned(asked, data, date, seed_value)
	enemy_skill = SKILL.get(difficulty, 0.85) * data.get("skill", 1.0)
	stakes = data.stakes.duplicate(true)
	stakes.title = data.title
	stakes.brief = data.brief
	seabed = data.get("seabed", {}).duplicate(true)
	terrain = SimTerrain.new(seabed, seed_value)
	training = data.get("training", false)
	clock.start_unix = Time.get_unix_time_from_datetime_string(date + "T" + data.time + ":00")
	var e: Dictionary = data.environment.duplicate(true)
	var month_climate := {}
	if data.has("climate"):
		month_climate = climate_of(data, int(date.get_slice("-", 1)))
		e.merge(month_climate, true)
		e.moon = _moonlight(clock.start_unix)
		e.weather = e.weather[rng.randi() % e.weather.size()]
	environment = {"visibility_m": _pick(e.visibility_m), "sea_state": _pick(e.sea_state), "wind_deg": _pick(e.get("wind_deg", [0, 360])),
		"wind_kn": 0.0, "moon": _pick(e.get("moon", 0.5)), "cloud": _pick(e.get("cloud", 0.3)), "weather": e.get("weather", "clear"),
		"layer_depth_m": _pick(e.layer_depth_m) if e.get("layer_depth_m") != null else null, "daylight": 1.0, "sun_elevation_deg": 0.0, "sun_azimuth_deg": 0.0,
		"latitude": e.get("latitude", 35.5)}
	if "rain" in environment.weather or "snow" in environment.weather:
		environment.visibility_m *= 0.6
		environment.cloud = maxf(environment.cloud, 0.85)
	environment.wind_kn = 2.0 + environment.sea_state * 5.0
	_sunlight()
	stats = {"first_contact_s": INF, "patterns": 0, "closest_charge_m": INF, "fired": 0, "sunk": [], "sunk_names": [], "hits": 0, "charges": 0, "detected": 0, "first_detected_s": INF}
	var b: Dictionary = data.boat
	var carried: Dictionary = options.get("campaign", {})
	boat.setup(options.get("boat", data.get("boat_id", "t_class")), carried.get("fit", {}))
	skills.merge(carried.get("skills", {}), true)
	boat.heading = SimUnits.wrap360(_pick(b.get("heading_deg", [0, 360])))
	boat.heading_order = boat.heading
	boat.battery = _pick(b.get("battery", 0.9))
	boat.air = _pick(b.get("air", 0.95))
	boat.hp_air = _pick(b.get("hp_air", 1.0))
	tubes.setup(boat.spec_id, boat.fit, carried.get("torpedoes", {}))
	gunnery.setup(self)
	if not carried.is_empty():
		_carry(carried)
	if b.get("surfaced", false):
		boat.depth = boat.spec().draught_m
		boat.depth_order = boat.depth
		boat.propulsion = "diesel"
	else:
		boat.main_ballast = 1.0
		boat.main_vents_open = true
		boat.depth = _pick(b.depth_m) if b.has("depth_m") else boat.spec().periscope_depth_m
		boat.depth_order = boat.depth
		boat.was_surfaced = false
	boat.telegraph = b.get("telegraph", "slow")
	boat.speed = boat.speed_for(boat.telegraph)
	sensors.hydrophone_wanted = boat.heading
	sensors.scope_bearing = boat.heading
	sensors.scope_wanted_bearing = boat.heading
	for s in data.ships:
		if s.has("chance") and rng.randf() >= s.chance or s.has("near") and ship(s.near) == null:
			continue  # not every patrol meets the same traffic
		_add_ship(s)
	for sailing in data.get("traffic", []) + carried.get("sailings", []) + SimRequests.sailings(asked, data):
		traffic.append({"ships": sailing.ships.duplicate(true), "every_h": sailing.every_h, "next_s": _pick(sailing.first_h) * 3600.0, "count": 0})
	air.setup(self, data.get("aircraft", {}))
	rooms.setup(boat)
	machinery.settle(boat.propulsion, boat.spec().engines.get("drive", "") == "electric")
	battery.telegraph_seen = boat.telegraph
	boat._noise(self)
	weather.setup(self, month_climate if lively else {})
	flotsam.setup(self, data, SimData.record("sea", "encounters").sea if lively else {})
	wireless.setup(self, lively)
	shore.setup(self, lively)
	requests.setup(self, data, asked)
	shore.clear_of(requests.list)


## The state she sailed in, from the campaign.
func _carry(from: Dictionary) -> void:
	boat.hull = from.hull
	tubes.gun_rounds = mini(int(from.gun_rounds), int(boat.spec().gun.rounds))
	for id: String in from.equipment:
		boat.equipment[id].condition = from.equipment[id]
	for id: String in from.leaks:
		boat.compartments[id].leak = from.leaks[id]


## How well the sailors do a job: 1 for an ordinary crew, up to `spread` more or less for the best and the newest.
func skill(name: String, spread: float) -> float:
	return 1.0 + (skills[name] - 0.5) * 2.0 * spread


## What the sea and sky are like in a place in one month. A scenario gives a few months; the rest lie between them.
## {weather: words it may be, sea_state, visibility_m, cloud: [low, high], layer_depth_m: [low, high] or null, water_depth_m}
static func climate(scenario: String, month: int) -> Dictionary:
	return climate_of(SimData.scenario(scenario), month)


static func climate_of(data: Dictionary, month: int) -> Dictionary:
	var known: Dictionary = data.get("climate", {})
	var found := {"water_depth_m": data.get("seabed", {}).get("depth_m", 180.0)}
	if known.is_empty():
		for key in ["sea_state", "visibility_m", "cloud", "layer_depth_m"]:
			found[key] = data.environment.get(key)
		found.weather = [data.environment.get("weather", "clear")]
		return found
	var before := 12
	var after := 12
	for key: String in known:
		before = mini(before, posmod(month - int(key), 12))
		after = mini(after, posmod(int(key) - month, 12))
	var a: Dictionary = known[str(posmod(month - before - 1, 12) + 1)]
	var b: Dictionary = known[str(posmod(month + after - 1, 12) + 1)]
	var part := float(before) / float(before + after) if before + after > 0 else 0.0
	var nearest := a if part <= 0.5 else b
	found.weather = nearest.weather
	for key in ["sea_state", "visibility_m", "cloud", "layer_depth_m"]:
		if a[key] == null or b[key] == null:
			found[key] = nearest[key]
		else:
			found[key] = [lerpf(a[key][0], b[key][0], part), lerpf(a[key][1], b[key][1], part)]
	return found


## How much of the moon is lit on a date, 0 to 1, counted from a known new moon.
static func _moonlight(unix: float) -> float:
	var days := (unix - 947182440.0) / 86400.0
	return 0.5 - 0.5 * cos(TAU * days / 29.530589)


## Scenario numbers may be a plain value or a [low, high] range.
func _pick(value: Variant) -> float:
	return rng.randf_range(value[0], value[1]) if value is Array else float(value)


static func _new_ship(kind: String) -> SimShip:
	return SimUboat.new() if SimData.ship(kind).type == "submarine" else SimShip.new()


func _add_ship(s: Dictionary) -> void:
	var ship_object := _new_ship(s.ship)
	var centre := Vector2.ZERO  # the middle of the patrol area, wherever the boat has got to
	ship_object.setup(s.get("id", "S%d" % (ships.size() + 1)), s.ship)
	var from := ship(s.near) if s.has("near") else null
	var rad := deg_to_rad(_pick(s.bearing_deg) + (from.heading if from != null else (boat.heading if s.get("relative", false) else 0.0)))
	var out := _pick(s.range_m)
	ship_object.x = (from.x if from != null else centre.x) + sin(rad) * out
	ship_object.y = (from.y if from != null else centre.y) + cos(rad) * out
	if terrain.has_coast() and not s.get("anchored", false):
		# Nobody starts ashore: whoever would is as far out as the water needs.
		var seaward := deg_to_rad(terrain.coast().bearing_deg + 180.0)
		for i in 60:
			if terrain.depth_m(ship_object.x, ship_object.y) > 15.0:
				break
			ship_object.x += sin(seaward) * 400.0
			ship_object.y += cos(seaward) * 400.0
	var course: float
	if from != null and not s.has("course_deg") and not s.has("aim_off_deg") and not s.has("pass_m"):
		course = from.base_course
	elif s.has("aim_off_deg"):
		course = SimUnits.bearing(boat.x - ship_object.x, boat.y - ship_object.y) + _pick(s.aim_off_deg)
	else:
		course = _pick(s.get("course_deg", [0, 360]))
	if s.has("pass_m"):
		# A passage from port to port that goes by the patrol area at some distance, wherever that is.
		var side := _pick(s.pass_m)
		var line := deg_to_rad(SimUnits.bearing(centre.x - ship_object.x, centre.y - ship_object.y))
		var nearest := Vector2(centre.x + cos(line) * side, centre.y - sin(line) * side)
		var onward := line + deg_to_rad(_pick(s.get("bend_deg", 0.0)))
		ship_object.route = [[nearest.x, nearest.y], [nearest.x + sin(onward) * 90000.0, nearest.y + cos(onward) * 90000.0]]
		course = SimUnits.bearing(nearest.x - ship_object.x, nearest.y - ship_object.y)
	elif s.has("beat_m"):
		# A patrol line, up and down.
		var beat := deg_to_rad(course)
		var half := _pick(s.beat_m) * 0.5
		ship_object.route = [[ship_object.x + sin(beat) * half, ship_object.y + cos(beat) * half], [ship_object.x - sin(beat) * half, ship_object.y - cos(beat) * half]]
		ship_object.route_loops = true
	ship_object.base_course = SimUnits.wrap360(course)
	ship_object.heading = ship_object.base_course
	ship_object.heading_order = ship_object.heading
	ship_object.base_speed = _pick(s.get("speed_kn", ship_object.spec().cruise_speed_kn))
	ship_object.speed = ship_object.base_speed
	ship_object.speed_order = ship_object.speed
	ship_object.zigzag = s.get("zigzag", true)
	ship_object.practice = s.get("practice", false)
	ship_object.ward = s.get("ward", "")
	ship_object.patience_factor = s.get("patience", 1.0)
	if s.has("charges"):
		ship_object.charges = int(s.charges)
	if s.has("hurt"):
		ship_object.others_harm = s.hurt
		ship_object.health = 1.0 - s.hurt
	ship_object.loiter = s.get("loiter", false)
	ship_object.anchored = s.get("anchored", false)
	var people := RandomNumberGenerator.new()
	people.seed = hash([seed_value, ship_object.id])
	ship_object.man(people, theatre)
	_give_oddity(ship_object)
	if s.get("homeward", false) and ship_object is SimUboat:
		(ship_object as SimUboat).going_home(people)
	ships.append(ship_object)
	if s.has("knows_within_m"):
		ship_object.alarm(self, boat.x, boat.y, _pick(s.knows_within_m))


## Ships sail to their own timetable, whatever the submarine does.
## Escorts take turns, so that those who hunt together never sound alike. Of the others, most run true.
func _give_oddity(s: SimShip) -> void:
	var kinds := SimShip.ODDITIES
	if s.is_hunter():
		oddities += 1
		s.oddity = kinds[(oddities + absi(seed_value)) % kinds.size()]
	else:
		s.oddity = kinds[mini(hash([seed_value, s.id, "screws"]) % 8, 3)]


func _sail_on_time() -> void:
	for sailing in traffic:
		if clock.time_s() < sailing.next_s:
			continue
		sailing.next_s += _pick(sailing.every_h) * 3600.0
		sailing.count += 1
		for s in sailing.ships:
			if s.has("chance") and rng.randf() >= s.chance:
				continue
			var one: Dictionary = s.duplicate(true)
			for key in ["id", "near", "ward"]:
				if one.has(key):
					one[key] = "%s %d" % [one[key], sailing.count]
			if one.has("near") and ship(one.near) == null:
				continue
			if not one.has("near"):
				# They come in from beyond the horizon, never out of the sea beside the boat.
				for attempt in 8:
					one.bearing_deg = _pick(s.bearing_deg)
					one.range_m = _pick(s.range_m)
					var from: Vector2 = Vector2(sin(deg_to_rad(one.bearing_deg)), cos(deg_to_rad(one.bearing_deg))) * one.range_m
					if distance_to_point(from.x, from.y) > 16000.0:
						break
			_add_ship(one)


# --- running ----------------------------------------------------------------

## Moves the engagement on by real seconds, times the multiplier.
func advance(real_delta: float) -> void:
	var due := mini(clock.ticks_due(real_delta), MAX_TICKS_PER_CALL)
	for i in due:
		if not outcome.is_empty():
			return
		var before := clock.multiplier
		tick()
		if clock.multiplier < before:
			clock.backlog_s = 0.0
			return


func tick() -> void:
	clock.tick_count += 1
	var dt := SimClock.TICK
	boat.step(self, dt)
	sensors.step(self, dt)
	for s: SimShip in ships:
		s.step(dt)
	air.step(self, dt)
	gunnery.step(self, dt)
	ordnance.step(self, dt)
	fire_control.step(self)
	if clock.tick_count % 5 == 0:
		_second()


func _second() -> void:
	tick_second += 1
	if tick_second % 20 == 1:
		_sunlight()
	weather.step_second(self)
	route.step_second(self)
	machinery.step_second(self)
	battery.step_second(self)
	boat.step_second(self)
	rooms.step_second(self)
	tubes.step_second(self)
	air.step_second(self)
	ordnance.step_second(self)
	for s: SimShip in ships:
		s.step_second(self)
	sensors.step_second(self)
	if assist.plot and fire_control.target != "" and tick_second % 5 == 0:
		var c := sensors.contact(fire_control.target)
		if not c.is_empty() and c.status == "tracked" and fire_control.order.is_empty() and (fire_control.input_at < c.last_mark_s or fire_control.input_at < 0.0):
			fire_control.from_plot(self)
			fire_control.solve(self)
	if assist.tubes and tick_second % 5 == 0:
		_sailors_load()
	flotsam.step_second(self)
	wireless.step_second(self)
	requests.step_second(self)
	shore.step_second(self)
	_deliver_signals()
	_sail_on_time()
	advice.step_second(self)
	_limit_time()
	_judge()


func _sailors_load() -> void:
	if tubes.loading == 0 and tubes.in_service() == 0 and tubes.reloads > 0 and not boat.silent:
		for t in tubes.tubes:
			if t.state == "empty" and tubes.tube_spec(t.id).kind == "internal":
				SimCommands.load_tube(self, t.id)
				return


## An enemy ship reports a submarine by wireless. Others act on it as they see fit.
func report_submarine(from: SimShip) -> void:
	signals.append({"at_s": clock.time_s() + rng.randf_range(60.0, 200.0), "from": from.id, "x": from.datum_x, "y": from.datum_y, "error_m": maxf(from.sigma, 700.0)})


func _deliver_signals() -> void:
	for i in range(signals.size() - 1, -1, -1):
		var message: Dictionary = signals[i]
		if clock.time_s() < message.at_s:
			continue
		signals.remove_at(i)
		for s: SimShip in ships:
			if s.id != message.from:
				s.hear_report(self, message.x, message.y, message.error_m)


func _sunlight() -> void:
	var day: float = Time.get_datetime_dict_from_unix_time(clock.start_unix).month * 30.4 - 15.0
	var tilt := deg_to_rad(-23.44 * cos(TAU * (day + 10.0) / 365.0))
	var lat := deg_to_rad(environment.latitude)
	var hour := deg_to_rad((clock.time_of_day_h() - 12.0) * 15.0)
	var up := asin(sin(lat) * sin(tilt) + cos(lat) * cos(tilt) * cos(hour))
	environment.sun_elevation_deg = rad_to_deg(up)
	environment.sun_azimuth_deg = SimUnits.wrap360(180.0 + rad_to_deg(atan2(sin(hour), cos(hour) * sin(lat) - tan(tilt) * cos(lat))))
	environment.daylight = smoothstep(-9.0, 4.0, environment.sun_elevation_deg)


## Whether there is something about a contact that the crew has not had a chance to think about: she is new, or come back
## after a long while, or near now, or has turned our way. Each is told once, from what the plot says and not from what is true.
func _worth_a_look(c: Dictionary, gap: float, t: float) -> String:
	var news := ""
	if t - c.get("minded_s", -INF) > MINDED_S:
		news = "Contact %s is new" % c.id if not c.has("minded_s") else "Contact %s is back" % c.id
	c.minded_s = t
	if gap < 3000.0 and not c.get("minded_near", false):
		news = "Contact %s is close" % c.id
	c.minded_near = gap < (4000.0 if c.get("minded_near", false) else 3000.0)
	if c.course_err < 30.0 and gap < 9000.0:
		var off := absf(SimUnits.wrap180(c.course - bearing_to_point(c.x, c.y) - 180.0))
		if off < 20.0 and c.get("minded_course", 0.0) > 45.0 and news == "":
			news = "Contact %s has turned towards us" % c.id
		if off < 20.0 or off > 45.0:
			c.minded_course = off
	return news


## Deep, periscope down and nothing of ours to be heard far off: waiting is all there is to do, and it may be done faster.
func _lying_low() -> bool:
	return boat.depth > boat.spec().periscope_depth_m + 8.0 and boat.noise_level() < 0.3


func _limit_time() -> void:
	var most := 60
	var reason := ""
	var t := clock.time_s()
	if not ordnance.charges.is_empty() or t - last_blast_s < 60.0 or not ordnance.known_torpedoes().is_empty():
		most = 1
		reason = "Weapons are in the water"
	elif t - shore.shelled_s < 60.0:
		most = 1
		reason = "We are being shelled"
	elif gunnery.firing_lately(self):
		most = 1
		reason = "The gun is firing"
	elif not air.in_sight(self).is_empty():
		most = 1
		reason = "Aircraft in sight"
	elif t - last_ping_s < 60.0 or t - advice.last_hunt_s < 90.0 or advice.level in ["hunted", "under_attack"] and not _lying_low():
		most = 1
		reason = "We are being hunted"
	else:
		if advice.level == "hunted":
			most = 5
			reason = "They were hunting for us a few minutes ago"
		var hidden := _lying_low() and advice.level != "hunted"
		var news := ""
		for c in sensors.contacts:
			if not c.status in ["tracked", "fading"] or t - c.last_s > UNHEARD_S:
				continue  # nobody has heard or seen her for some minutes, so she holds nobody up
			var gap := sensors.range_to(self, c)
			var limit := 5 if gap < (4000.0 if hidden else 9000.0) else 15
			if gap < 4000.0 and advice.is_warship(self, c):
				limit = 5 if _lying_low() else 1
			if limit < most:
				most = limit
				reason = "Contact %s is close" % c.id if limit < 15 else "Contact %s is being tracked" % c.id
			var told := _worth_a_look(c, gap, t)
			news = told if news == "" else news
		# Something has changed: everybody is brought back to real time once, and may then agree to go on faster.
		if news != "" and most > 1 and clock.multiplier > 1:
			clock.drop()
			raise("time_changed", "notice", "%s. Real time." % news, {"multiplier": 1, "reason": news})
	if clock.limit(most, reason):
		raise("time_changed", "notice", "%s. Real time." % reason if most == 1 else "%s. Slowing down." % reason, {"multiplier": clock.multiplier, "reason": reason})


func _judge() -> void:
	if not boat.alive:
		_count_the_doomed()
		_finish("lost", "The boat is lost", [boat.lost_reason])
		return


## A ship that is going down, or holed too badly to save, is ours whether or not we stay to watch.
func _count_the_doomed() -> void:
	for s: SimShip in ships:
		if not s.sunk and s.doomed():
			s.sunk = true
			stats.sunk.append(s.id)


## The crew decides when a patrol is over. They must have shaken off whoever is near first.
func head_home() -> Dictionary:
	if advice.level in ["hunted", "under_attack"]:
		return SimCommands.no("Not while they are hunting us.")
	if not ordnance.known_torpedoes().is_empty() or not ordnance.charges.is_empty():
		return SimCommands.no("Not while there are weapons in the water.")
	for c in sensors.contacts:
		if c.status == "tracked" and sensors.range_to(self, c) < 6000.0 and advice.is_warship(self, c):
			return SimCommands.no("Contact %s is too close. Get clear first." % c.id)
	_count_the_doomed()
	var prizes: Array = stats.sunk.filter(func(id: String) -> bool: return ship(id).spec().type in ["merchant", "warship"] and not ship(id).spec().has("protected"))
	if not prizes.is_empty():
		_finish("victory", "Home, with a ship sunk" if prizes.size() == 1 else "Home, with %d ships sunk" % prizes.size(), ["We got away."])
	elif stats.sunk.any(func(id: String) -> bool: return not ship(id).spec().has("protected")):
		_finish("fought_off", "Home after a fight", ["We sank an enemy warship and got away."])
	else:
		_finish("escaped", "Home safe", ["We brought the boat back."])
	return SimCommands.OK


## What the patrol was worth: what was sunk, what was hurt, what was learnt, and the state of the boat.
## Time counts for nothing either way, so there is no reward for going home early.
func _achievements() -> Array:
	var list: Array = []
	for s: SimShip in ships:
		var worth: float = s.spec().worth
		if s.sunk_by_others:
			continue
		if s.sunk:
			list.append({"text": ("Sank: %s" if worth > 0.0 else "Sank a ship we should have let go: %s") % s.spec().name, "points": worth})
		elif s.hurt_by_us():
			list.append({"text": "Damaged: %s" % s.spec().name, "points": worth * 0.35})
	for r: Dictionary in flotsam.rescued:
		list.append({"text": "Picked up %d %s" % [r.people, r.who if r.who == "airmen" else "enemy sailors"], "points": 10.0 if r.who == "airmen" else 4.0})
	list.append_array(requests.achievements(self))
	list.append_array(shore.achievements())
	var known := 0
	var followed := 0
	for c in sensors.contacts:
		known += 1 if c.identity >= 0.62 else 0
		followed += 1 if c.marks >= 2 or c.listen_s >= 900.0 else 0
	if known > 0:
		list.append({"text": "Identified %d %s" % [known, "contact" if known == 1 else "contacts"], "points": minf(known * 3.0, 12.0)})
	if followed > 0:
		list.append({"text": "Followed %d closely enough for a useful report" % followed, "points": minf(followed * 4.0, 12.0)})
	return list


func _finish(result: String, title: String, reasons: Array) -> void:
	var achievements := _achievements()
	var score := 0.0
	for a in achievements:
		score += a.points
	if result == "lost":
		score *= 0.25
	else:
		achievements.append({"text": "Brought the boat home" if boat.hull > 0.8 else "Brought a damaged boat home", "points": BOAT_HOME * boat.hull})
		score += BOAT_HOME * boat.hull - stats.fired * 0.5
		if boat.hull < 0.6:
			reasons.append("She needs a dockyard.")
	stats.hits = ordnance.hits
	stats.charges = ordnance.charges_dropped
	stats.sunk_names = stats.sunk.map(func(id: String) -> String: return ship(id).spec().name)
	outcome = {"result": result, "title": title, "score": snappedf(maxf(0.0, score), 0.1), "reasons": reasons, "achievements": achievements,
		"stats": stats.duplicate(true), "time_s": clock.time_s()}
	raise("ended", "notice", title + ".", {"outcome": outcome.duplicate(true)})


# --- shared questions -------------------------------------------------------

func ship(id: String) -> SimShip:
	for s: SimShip in ships:
		if s.id == id:
			return s
	return null


func distance_to(s: SimShip) -> float:
	return distance_to_point(s.x, s.y)


func distance_to_point(px: float, py: float) -> float:
	return Vector2(px - boat.x, py - boat.y).length()


func bearing_to(s: SimShip) -> float:
	return bearing_to_point(s.x, s.y)


func bearing_to_point(px: float, py: float) -> float:
	return SimUnits.bearing(px - boat.x, py - boat.y)


func chart_depth(px: float, py: float) -> float:
	return terrain.depth_m(px, py)


func below_layer(depth: float) -> bool:
	return environment.layer_depth_m != null and depth > environment.layer_depth_m


## How far an object can be made out, given how far it shows by day and by a dark night.
func sight_range(day_m: float, night_m: float) -> float:
	var moonlight: float = environment.moon * (1.0 - environment.cloud * 0.8)
	return minf(lerpf(night_m * (0.7 + 1.1 * moonlight), day_m, environment.daylight), environment.visibility_m)


## How much worse than usual the enemy judges where we are: more on Calm, less on Demanding.
func enemy_error() -> float:
	return SKILL.normal / SKILL.get(difficulty, SKILL.normal)


func month() -> String:
	return Time.get_date_string_from_unix_time(clock.start_unix).left(7)


func active_sonar_fitted(s: SimShip) -> bool:
	return month() >= s.spec().sensors.get("active_from", "9999")


func radar_fitted(s: SimShip) -> bool:
	return month() >= s.spec().sensors.get("radar_from", "9999")


func alarm_everyone(px: float, py: float, error_m: float, reach_m: float) -> void:
	for s: SimShip in ships:
		if Vector2(s.x - px, s.y - py).length() < reach_m:
			s.alarm(self, px, py, error_m)
	stats.first_detected_s = minf(stats.first_detected_s, clock.time_s())
	stats.detected = maxi(stats.detected, 1)


func enemy_has_us(_s: SimShip, _how: String) -> void:
	stats.detected += 1
	stats.first_detected_s = minf(stats.first_detected_s, clock.time_s())


func ship_sunk(s: SimShip) -> void:
	stats.sunk.append(s.id)
	ordnance.reverb_until = maxf(ordnance.reverb_until, clock.time_s() + 10.0)


func fire_tube(id: int) -> void:
	var t := tubes.tube(id)
	if t.is_empty() or t.state != "ready":
		return
	t.state = "empty"
	t.progress = 0.0
	tubes.fired_total += 1
	stats.fired += 1
	boat.trim_t -= 0.4
	boat.trim_moment += 0.05 if tubes.tube_spec(id).facing == "stern" else -0.05
	boat.transient_db = maxf(boat.transient_db, 13.0)
	ordnance.launch(self, id)


func raise(type: String, severity: String, text: String, extra: Dictionary) -> void:
	var e := {"id": next_event, "type": type, "t": clock.time_s(), "severity": severity, "text": text}
	next_event += 1
	e.merge(extra)
	if type == "asdic_ping":
		last_ping_s = clock.time_s()
	elif type == "charge_explosion":
		last_blast_s = clock.time_s()
	elif type in ["contact_new", "contact_regained", "torpedo_incoming", "sighting", "wire_scrape", "shore_light", "request_received", "aground"] or (type == "folboat" and extra.state in ["away", "lost"]) or (type == "waypoint_reached" and extra.last):
		if clock.multiplier > 1:
			clock.drop()
			event_raised.emit({"id": next_event, "type": "time_changed", "t": clock.time_s(), "severity": "notice", "text": "Real time.", "multiplier": 1, "reason": {"torpedo_incoming": "Torpedo", "waypoint_reached": "End of our route", "sighting": "Something in sight", "wire_scrape": "A noise against the hull", "shore_light": "A light ashore", "request_received": "A signal", "aground": "Aground", "folboat": "The folboat"}.get(type, "New contact")})
			next_event += 1
	event_raised.emit(e)


func command(name: String, args: Dictionary = {}, player: int = 1) -> Dictionary:
	return SimCommands.run(self, name, args, player)


# --- views ------------------------------------------------------------------

func snapshot(sections: Array = SECTIONS) -> Dictionary:
	var view := {}
	for section in sections:
		match section:
			"clock": view.clock = clock.snapshot()
			"boat": view.boat = _boat_view()
			"systems": view.systems = _systems_view()
			"noise":
				view.noise = {"level": boat.noise_level(), "label": _noise_label(), "causes": boat.noise_causes.duplicate(true), "cavitating": boat.cavitating,
					"layer_depth_m": environment.layer_depth_m if boat.measured_layer else null, "below_layer": boat.measured_layer and below_layer(boat.depth)}
			"route": view.route = route.snapshot()
			"machinery": view.machinery = machinery.snapshot(self)
			"damage": view.damage = _damage_view()
			"weapons": view.weapons = tubes.snapshot(self)
			"hydrophone": view.hydrophone = sensors.hydrophone_view(self)
			"periscope": view.periscope = sensors.periscope_view(self)
			"contacts": view.contacts = sensors.contacts_view(self)
			"solution": view.solution = fire_control.snapshot(self)
			"environment": view.environment = _environment_view()
			"aircraft": view.aircraft = air.snapshot(self)
			"threat": view.threat = advice.threat_view(self)
			"evidence": view.evidence = advice.evidence_view(self)
			"warnings": view.warnings = advice.warnings.values()
			"objective": view.objective = _objective_view()
			"sea": view.sea = {"objects": flotsam.seen_view(self), "mines_reported": flotsam.reported.duplicate(true), "signals": wireless.snapshot(), "marks": shore.snapshot(),
				"barometer_hpa": snappedf(weather.glass, 0.1), "barometer_trend": weather.tendency()}
			"requests": view.requests = requests.snapshot()
			"crew": view.crew = {"assist": assist.duplicate()}
	return view


func _noise_label() -> String:
	var level := boat.noise_level()
	return "silent" if level < 0.08 else ("quiet" if level < 0.3 else ("noticeable" if level < 0.6 else "loud"))


func _boat_view() -> Dictionary:
	var spec := boat.spec()
	return {"class_id": boat.spec_id, "name": spec.name, "x_m": boat.x, "y_m": boat.y, "heading_deg": boat.heading, "turn_rate_dps": boat.turn_rate,
		"speed_kn": boat.speed, "ordered_speed_kn": boat.ordered_speed(self), "depth_m": boat.depth, "depth_rate_mps": boat.depth_rate, "pitch_deg": boat.pitch, "roll_deg": boat.roll, "surfaced": boat.surfaced(),
		"at_periscope_depth": absf(boat.depth - spec.periscope_depth_m) < 1.2, "under_keel_m": chart_depth(boat.x, boat.y) - boat.depth, "bottomed": boat.bottomed, "aground": boat.aground,
		"test_depth_m": spec.test_depth_m, "periscope_depth_m": spec.periscope_depth_m, "rudder_deg": boat.rudder, "ordered_heading_deg": boat.heading_order if boat.auto_helm else null,
		"ordered_depth_m": boat.depth_order if boat.auto_depth else null, "fore_planes_deg": boat.fore_planes, "after_planes_deg": boat.after_planes,
		"telegraph": boat.telegraph, "propulsion": boat.propulsion, "rpm": absf(boat.speed) * (24.0 if boat.surfaced() else 30.0), "alive": boat.alive,
		"lost_reason": boat.lost_reason}


func _systems_view() -> Dictionary:
	return {"battery": boat.battery, "battery_hours": minf(99.0, boat.battery / maxf(boat.battery_load, 0.0001)), "fuel": boat.fuel, "hp_air": boat.hp_air,
		"air_quality": boat.air, "air_hours": maxf(0.0, boat.air - 0.25) * boat.spec().air_endurance_h, "charging": machinery.charge_share() > 0.0 and boat.battery < boat.condition("battery"), "hand_steering": boat.hand_steering, "hand_planes": boat.hand_planes,
		"radar": {"on": sensors.radar and boat.surfaced(), "works": boat.powered("hydrophone")} if boat.spec().has("radar") else null,
		"battery_gas": battery.gas, "battery_fans": battery.fans, "battery_grouping": battery.grouping, "motors_ready": battery.regroup_s <= 0.0,
		"compressor": boat.compressor, "main_ballast": boat.main_ballast, "main_vents_open": boat.main_vents_open, "blowing": boat.blowing, "blower": boat.blower, "q_tank": boat.q_tank,
		"trim_error_t": boat.weight_excess() if not boat.surfaced() else boat.trim_t, "trim_moment": boat.trim_moment, "trim_pump": boat.trim_pump, "trim_auto": boat.trim_auto,
		"silent_running": boat.silent, "lighting": "emergency" if not boat.works("lighting") else lighting}


func _damage_view() -> Dictionary:
	var list: Array = []
	for c in boat.spec().compartments:
		var now: Dictionary = boat.compartments[c.id]
		list.append({"id": c.id, "name": c.name, "water_t": now.water, "water": now.water / c.volume_t, "leak_tps": now.leak, "strokes_left": SimBoat.strokes_to_stop(now.leak), "pump": now.pump, "teams": now.teams,
			"fire": now.fire, "smoke": now.smoke, "power": now.power, "light": rooms.light(self, c.id)})
	var gear: Array = []
	for e in boat.spec().equipment:
		var now: Dictionary = boat.equipment[e.id]
		gear.append({"id": e.id, "name": e.name, "compartment": e.compartment, "condition": now.condition, "works": boat.works(e.id), "repair": inverse_lerp(0.0, 0.95, minf(now.condition, 0.95)), "teams": now.teams})
	return {"hull": boat.hull, "hull_stress": clampf(boat.stress, 0.0, 1.0), "compartments": list, "doors": rooms.snapshot(), "equipment": gear, "teams_total": int(boat.spec().repair_teams), "teams_free": int(boat.spec().repair_teams) - boat.teams_busy()}


func _environment_view() -> Dictionary:
	var e := {}
	for key in ["daylight", "visibility_m", "sea_state", "wind_deg", "wind_kn", "moon", "cloud", "weather"]:
		e[key] = environment[key]
	e.chart_depth_m = chart_depth(boat.x, boat.y)
	return e


func _objective_view() -> Dictionary:
	var sunk: bool = stats.sunk.any(func(id: String) -> bool: return ship(id).spec().type == "merchant" and not ship(id).spec().has("protected"))
	var items: Array = []
	for i in stakes.get("items", []):
		items.append({"id": i.id, "text": i.text, "done": sunk if i.id == "sink" else not outcome.is_empty() and boat.alive})
	return {"title": stakes.title, "brief": stakes.brief, "state": "active" if outcome.is_empty() else ("failed" if outcome.result == "lost" else "complete"),
		"items": items, "outcome": outcome.duplicate(true) if not outcome.is_empty() else null}


## Whether a player has his breath back for another stroke of hand work, whatever he is working at.
func may_stroke(player: int, count: bool = true) -> bool:
	if clock.time_s() - _strokes.get(player, -INF) < STROKE_S - 0.01:
		return false
	if count:
		_strokes[player] = clock.time_s()
	return true


func scene_state() -> Dictionary:
	var ship_list: Array = []
	var t := clock.time_s()
	for s: SimShip in ships:
		var sea: float = environment.sea_state
		var c := sensors.contact_for(s.id)
		var seen: bool = not c.is_empty() and t - c.last_sight_s < 4.0
		ship_list.append({"id": s.id, "ship_id": s.spec_id, "model": s.spec().get("model", s.spec_id), "x_m": s.x, "y_m": s.y, "depth_m": s.depth, "heading_deg": s.heading, "speed_kn": s.speed,
			"roll_deg": sin(t * 0.7 + s.length()) * sea * 1.3 + s.list_deg, "pitch_deg": sin(t * 0.5 + s.length()) * sea * 0.4, "list_deg": s.list_deg,
			"sinking": s.sinking, "sunk": s.sunk, "burning": s.burning, "smoke": clampf(s.speed / s.spec().max_speed_kn, 0.05, 1.0), "seen": seen,
			"searchlight_deg": SimUnits.bearing(s.datum_x - s.x, s.datum_y - s.y) if s.is_escort() and s.hunting() and environment.daylight < 0.1 and t - s.last_visual < 60.0 else null,
			"gun_flash_s": s.gun_flash_s, "lit": s.spec().get("lit", false) and environment.daylight < 0.5 and not s.sunk, "guns_out": s.unmasked, "anchored": s.anchored})
	var runs: Array = []
	for r in ordnance.torpedoes:
		runs.append({"id": r.id, "x_m": r.x, "y_m": r.y, "depth_m": r.depth, "heading_deg": r.heading, "wake": SimData.weapon(r.kind).wake})
	var falling: Array = []
	for c in ordnance.charges:
		falling.append({"id": c.id, "x_m": c.x, "y_m": c.y, "depth_m": c.depth})
	var env := _environment_view()
	env.sun_elevation_deg = environment.sun_elevation_deg
	env.sun_azimuth_deg = environment.sun_azimuth_deg
	return {"t": t, "scenario_id": scenario_id, "seed": seed_value, "boat": {"class_id": boat.spec_id, "refits": boat.fit.get("refits", []).duplicate(), "x_m": boat.x, "y_m": boat.y, "depth_m": boat.depth, "heading_deg": boat.heading, "pitch_deg": boat.pitch, "roll_deg": boat.roll,
			"speed_kn": boat.speed, "telegraph": boat.telegraph, "fore_planes_deg": boat.fore_planes, "after_planes_deg": boat.after_planes, "rudder_deg": boat.rudder,
			"periscope": sensors.scope, "periscope_height": sensors.scope_height, "periscope_bearing_deg": sensors.scope_bearing, "blowing": boat.blowing, "main_vents_open": boat.main_vents_open},
		"ships": ship_list, "torpedoes": runs, "charges": falling, "aircraft": air.scene(self), "objects": flotsam.scene(self), "mines": flotsam.scene_mines(self), "shore_lights": requests.lights(self), "anchorage": requests.anchorage, "shore_targets": SimErrands.scene_targets(requests), "landmarks": shore.scene(), "environment": env,
		"sun_elevation_deg": environment.sun_elevation_deg, "sun_azimuth_deg": environment.sun_azimuth_deg}


# --- saving -----------------------------------------------------------------

## A plain Dictionary. Store it with FileAccess.store_var so whole numbers stay whole.
func save_state() -> Dictionary:
	var own := {}
	for key in ["scenario_id", "seed_value", "difficulty", "enemy_skill", "environment", "assist", "stats", "outcome", "signals", "stakes", "seabed", "traffic",
			"training", "theatre", "skills", "tick_second", "last_ping_s", "last_blast_s", "spotted_told", "next_event", "lighting", "oddities"]:
		var value: Variant = get(key)
		own[key] = value.duplicate(true) if value is Dictionary or value is Array else value
	var parts := {}
	for part in _PARTS:
		parts[part] = get(part).to_state()
	return {"format": SAVE_FORMAT, "world": own, "parts": parts, "ships": ships.map(func(s: SimShip) -> Dictionary: return s.to_state()), "rng": rng.state, "rng_seed": rng.seed}


static func from_save(save: Dictionary) -> SimWorld:
	if save.get("format", 0) != SAVE_FORMAT or not save.has_all(["world", "parts", "ships", "rng", "rng_seed"]):
		return null
	if not (save.world is Dictionary and save.parts is Dictionary and save.ships is Array) or not SimData.ids("boats").has(save.parts.get("boat", {}).get("spec_id", "")) \
			or not save.ships.all(func(s: Variant) -> bool: return s is Dictionary and SimData.ids("ships").has(s.get("spec_id", ""))):
		return null  # from a version that knew other ships
	var world := SimWorld.new()
	world.from_state(save.world)
	world.assist.merge({"initiative": true})  # not known before 0.7.1
	for part in _PARTS:
		world.get(part).from_state(save.parts.get(part, {}))
	world.gunnery.fit(world)
	for state in save.ships:
		var s := _new_ship(state.spec_id)
		s.from_state(state)
		if s.oddity == "":
			world._give_oddity(s)
		world.ships.append(s)
	world.rng.seed = save.rng_seed
	world.rng.state = save.rng
	world.terrain = SimTerrain.new(world.seabed, world.seed_value)
	if not world.shore.laid:  # from before anything stood on the coast. Guns are not to appear beside a boat already at sea
		world.shore.setup(world, world.theatre != "" and not world.training)
		world.shore.landmarks = world.shore.landmarks.filter(func(m: Dictionary) -> bool: return m.kind != "battery")
		for r: Dictionary in world.requests.list:
			if r.get("battery", false):
				world.shore.guard(world, r)
	return world
