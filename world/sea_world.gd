class_name SeaWorld
extends Node3D
## Everything outside the boat. Draws what the sim says is there and never decides anything.
## The boat stays at the origin; north is -Z. See INTERFACES.md, "Sea world methods".

const HEIGHTS := [0.03, 0.12, 0.45, 0.95, 1.9, 3.2, 5.0]   # wave height for sea states 0 to 6

var sky := SkySim.new()
var ocean := Ocean.new()
var environment := WorldEnvironment.new()
var camera := Camera3D.new()
var fx := SeaFx.new()
var tracer := Tracer.new()

const IDLE_EVERY := 10          # frames, while the sea is out of sight

var _idle_frames := 0
var _origin_x := 0.0   # the boat's true place: x east, z south
var _origin_z := 0.0
var _heading := 0.0
var _depth := 0.0
var _boat_from := {}
var _boat_to := {}
var _blend := 1.0
var _span := 0.1
var _since := 0.0
var _eye := {"bearing": 0.0, "elevation": 0.0, "height": 6.0, "fov": 40.0}
var _view := &"eye"
var _bridge := Transform3D(Basis.IDENTITY, Vector3(0, 7.45, -1.53))
var _bridge_fov := 70.0
var _outside := {"yaw": 140.0, "pitch": 12.0, "distance": 110.0}
var _view_above := true     # which side of the surface the outside view is on
var _wave_height := 0.5
var _ships: Dictionary = {}
var _lamplit := false
var _planes: Dictionary = {}
var _objects: Dictionary = {}
var _shore_lights: Dictionary = {}
var _targets: Dictionary = {}
var _mines: Dictionary = {}
var _torpedoes: Dictionary = {}
var _charges: Dictionary = {}
var _have_scene := false
var _moved := false            # this scene is somewhere else altogether
var _air: Dictionary = {}      # the weather as shown just now
var _boat: BoatView
var _boat_tried := ""
var _lightning_wait := 8.0
var _rain: MultiMeshInstance3D
var _fallen := 0.0
var bed := SeaBed.new()
var deep := DeepWater.new()
var coast := Coast.new()
var _bed_for := ""


func _ready() -> void:
	var quality := _setting("graphics/water", "high")
	add_child(environment)
	add_child(sky)
	sky.setup(quality)
	environment.environment = sky.env
	add_child(ocean)
	ocean.setup(quality, 1)
	fx.amount = {"low": 0.4, "medium": 0.7, "high": 1.0, "ultra": 1.4}.get(quality, 1.0)
	add_child(fx)
	tracer.setup(fx)
	add_child(tracer)
	bed.amount = {"low": 0.35, "medium": 0.7, "high": 1.0, "ultra": 1.5}.get(_setting("graphics/detail", "high"), 1.0)
	add_child(bed)
	coast.amount = {"low": 0.25, "medium": 0.5, "high": 1.0, "ultra": 1.4}.get(_setting("graphics/detail", "high"), 1.0)
	add_child(deep)
	add_child(coast)
	deep.setup(quality)
	add_child(camera)
	camera.near = 0.1
	camera.far = 60000.0
	camera.current = true
	_apply_sea({})
	var settings := get_node_or_null("/root/Settings")
	if settings:
		for key: String in ["accessibility/reduce_flashes", "graphics/shadows"]:
			_on_setting(key, settings.call("get_value", key))
		settings.connect("changed", _on_setting)


func _on_setting(key: String, value: Variant) -> void:
	if key == "graphics/shadows":
		# A round thing is made of flats, and where the sun grazes it they shade each other in saw teeth unless
		# the shadow starts a little way off. This is counted in the shadow map's pixels, and Ultra's are half the size.
		sky.sun_light.shadow_normal_bias = {"high": 3.0, "ultra": 6.0}.get(value, 2.0)
	if key == "accessibility/reduce_flashes":
		fx.calm = value == true


static func _setting(key: String, fallback: String) -> String:
	var s := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Settings")
	if s:
		var v: Variant = s.call("get_value", key)
		if v is String:
			return v
	return fallback


# --- What the rest of the game calls ----------------------------------------

func set_eye(bearing_deg: float, elevation_deg: float, height_m: float, fov_deg: float) -> void:
	_eye = {"bearing": bearing_deg, "elevation": elevation_deg, "height": height_m, "fov": fov_deg}


## Where somebody on the open bridge stands and looks, in the interior's coordinates, so a player's own head
## transform can be passed straight in. The view rides the boat, so it rolls and pitches with her. Deck: BoatView.BRIDGE_DECK.
func set_bridge(eye: Transform3D, fov_deg: float) -> void:
	_bridge = eye
	_bridge_fov = fov_deg


## Parent for people and things on our own deck, in the interior's coordinates. They move with the boat. Null until she is built.
func on_deck() -> Node3D:
	return _boat.inside if _boat else null


## Puts the finely made bridge in place of the plain one that is part of the exterior.
func fit_bridge(fine: Node3D) -> void:
	if _boat:
		_boat.fit_bridge(fine)


## "eye" looks from the periscope; "bridge" from the open bridge; "outside" circles the boat.
func set_view(mode: String) -> void:
	_view = StringName(mode)


func set_outside(yaw_deg: float, pitch_deg: float, distance_m: float) -> void:
	_outside = {"yaw": yaw_deg, "pitch": clampf(pitch_deg, -80.0, 85.0), "distance": clampf(distance_m, 25.0, 400.0)}


func apply_scene(scene: Dictionary) -> void:
	_span = clampf(_since, 0.05, 0.5) if _have_scene else 0.1
	_since = 0.0
	var boat: Dictionary = scene.get("boat", {})
	_boat_from = _boat_now() if _have_scene else boat
	# A new patrol or a loaded game moves her at a stroke.
	_moved = Vector2(float(boat.get("x_m", 0.0)) - _origin_x, float(boat.get("y_m", 0.0)) + _origin_z).length() > 400.0
	if _moved:
		_boat_from = boat
	_boat_to = boat
	_blend = 0.0 if _have_scene else 1.0
	if not _have_scene:
		_take_boat(1.0)
	_apply_weather(scene)
	if scene.has("scenario_id") and scene.has("seed"):
		var key := "%s/%s" % [scene.scenario_id, scene.seed]
		if key != _bed_for:
			_bed_for = key
			set_terrain(SimTerrain.create(scene.scenario_id, scene.seed))
			var land: Dictionary = SimData.scenario(scene.scenario_id).get("seabed", {}).get("coast", {})
			set_coast(CoastShape.new(land, scene.seed) if not land.is_empty() else null)
	_sync_boat(String(boat.get("class_id", "t_class")))
	_sync_ships(scene.get("ships", []))
	_sync_planes(scene.get("aircraft", []))
	_sync_objects(scene.get("objects", []))
	_sync_mines(scene.get("mines", []))
	_sync_shore(scene.get("shore_lights", []), scene.get("anchorage"))
	_sync_targets(scene.get("shore_targets", []) + coast.marks(scene.get("landmarks", [])))
	_sync_torpedoes(scene.get("torpedoes", []))
	_sync_charges(scene.get("charges", []))
	if not _have_scene:
		sky.refresh()
	_have_scene = true


## The sea floor comes from the sim's own terrain.
func set_terrain(terrain: SimTerrain) -> void:
	bed.use(terrain)


## Land in sight, or none.
func set_coast(shape: CoastShape) -> void:
	for t: ShoreTarget in _targets.values():
		t.queue_free()
	_targets.clear()
	coast.build(shape, 1.0 - _cold)


func play_event(event: Dictionary) -> void:
	match event.get("type", ""):
		"torpedo_hit":
			var at := _place(event)
			var near := _nearest_ship(at)
			if near:
				at = Vector2(near.position.x, near.position.z)
				var to_us := -at.normalized()
				at += to_us * near.model.beam_m * 0.4
			fx.torpedo_hit(Vector3(at.x, _drop(at), at.y))
			ocean.add_boil(at.x + _origin_x, at.y + _origin_z, 34.0, 1.0, 26.0)
		"charge_splash":
			pass   # the falling charge itself makes the splash
		"charge_explosion":
			var at := _place(event)
			var deep: float = _depth - float(event.get("above_m", 0.0))
			fx.depth_charge(Vector3(at.x, _drop(at), at.y), deep)
			fx.deep_blast(Vector3(at.x, -maxf(deep, 3.0), at.y))
			ocean.add_boil(at.x + _origin_x, at.y + _origin_z, 24.0, 0.95, 24.0)
		"shell_splash":
			var at := _place(event)
			fx.shell_splash(Vector3(at.x, _drop(at), at.y), 102.0)
			ocean.add_boil(at.x + _origin_x, at.y + _origin_z, 6.0, 0.8, 8.0)
		"shell_fall":      # our own shell that missed: tall and white, for the gunner to correct by
			if not event.get("hit", false):
				var at := _place(event)
				var land := _ground_at(at)
				if land > 1.0:
					_blast_ashore(at, 0.5)
				else:
					fx.shell_fall(Vector3(at.x, _drop(at), at.y))
					ocean.add_boil(at.x + _origin_x, at.y + _origin_z, 9.0, 0.9, 12.0)
		"light_gun":
			tracer.firing = event.get("firing", false)
		"aircraft_shot_down":
			var at := _place(event)
			for p: PlaneView in _planes.values():
				if Vector2(p.position.x, p.position.z).distance_to(at) < 400.0:
					fx.flash(p.position, Color(1.0, 0.62, 0.3), 30.0, 90.0, 0.5)
		"gun_hit":
			var at := _place(event)
			var near := _nearest_ship(at)
			if near and event.get("by", "us") == "us":
				near.struck()
			else:
				fx.shell_hit(Vector3(at.x, 5.0 + _drop(at), at.y), Vector3.UP)
		"shore_shell":
			var at := _place(event)
			var mark: ShoreTarget = _targets.get(event.get("request", ""))
			if event.get("hit", false) and mark:
				at = Vector2(mark.x - _origin_x, mark.z - _origin_z) + at.normalized() * -8.0 + Vector2(randf_range(-9, 9), randf_range(-9, 9))
			var land := _ground_at(at)
			if land > 1.0:
				_blast_ashore(at, 0.7 if event.get("hit", false) else 0.5)
			else:
				fx.shell_splash(Vector3(at.x, _drop(at), at.y), 102.0)
		"shore_explosion":
			var at := _place(event)
			_blast_ashore(at, 1.5)
		"sighting":
			if event.get("kind", "") == "flare":
				var at := _place(event) + Vector2(_origin_x, _origin_z)
				var n := ShoreLight.new()
				n.fire(at, coast.ground(at.x, -at.y) + 2.0, event.get("red", false))
				add_child(n)
				_shore_lights["flare %d" % n.get_instance_id()] = n
		"gun_fired":
			if event.get("by", "us") == "us":
				var b := deg_to_rad(event.get("bearing_deg", 0.0))
				var dir := Vector3(sin(b), 0.05, -cos(b))
				var muzzle := _muzzle("gun")
				if muzzle and _view == &"bridge":
					dir = -muzzle.global_basis.z
				fx.gun_flash(muzzle.global_position + dir * 0.4 if muzzle else Vector3(0, 5.0, 0) + dir * 3.7, dir, 102.0)


## The figures of the light gun she carries, as the rules have them, so that flash, sound and kick keep one beat.
func _light_gun() -> Dictionary:
	var net := get_node_or_null("/root/Net")
	var state: Dictionary = net.get("snapshot") if net else {}
	var id: String = state.get("weapons", {}).get("guns", {}).get("light", {}).get("weapon", "")
	if id.is_empty():
		id = "oerlikon_20mm" if _boat and _boat.model.top_gun_stays() else "vickers_k"
	return SimData.weapon(id)


## The end of one of our guns' barrels, "gun" or "gun_aa", or null.
func _muzzle(part: String) -> Node3D:
	return (_boat.model.parts[part] as Node3D).get_node_or_null("elevate/muzzle") if _boat and _boat.model.parts.has(part) else null


# --- Reading the sim ---------------------------------------------------------

func _place(e: Dictionary) -> Vector2:
	var b := deg_to_rad(e.get("bearing_deg", 0.0))
	var r: float = e.get("range_m", e.get("distance_m", 300.0))
	return Vector2(sin(b), -cos(b)) * r


func _blast_ashore(at: Vector2, size: float) -> void:
	var up := _ground_at(at) + 3.0
	fx.shore_blast(Vector3(at.x, up + _drop(at), at.y), size)
	coast.light_up(Vector3(at.x + _origin_x, up + 6.0 * size, at.y + _origin_z), size)


## Height of the land at a place given from our boat, 0 at sea.
func _ground_at(at: Vector2) -> float:
	return coast.ground(at.x + _origin_x, -(at.y + _origin_z))


func _drop(at: Vector2) -> float:
	return -at.length_squared() / (2.0 * 7400000.0)


func _nearest_ship(at: Vector2) -> ShipView:
	var best: ShipView = null
	var d := 400.0
	for s: ShipView in _ships.values():
		var q := Vector2(s.position.x, s.position.z).distance_to(at)
		if q < d:
			d = q
			best = s
	return best


func _boat_now() -> Dictionary:
	var d := _boat_to.duplicate()
	d.x_m = _origin_x
	d.y_m = -_origin_z
	d.heading_deg = rad_to_deg(_heading)
	d.depth_m = _depth
	return d


func _take_boat(f: float) -> void:
	_origin_x = lerpf(_boat_from.get("x_m", 0.0), _boat_to.get("x_m", 0.0), f)
	_origin_z = -lerpf(_boat_from.get("y_m", 0.0), _boat_to.get("y_m", 0.0), f)
	_heading = lerp_angle(deg_to_rad(_boat_from.get("heading_deg", 0.0)), deg_to_rad(_boat_to.get("heading_deg", 0.0)), f)
	_depth = lerpf(_boat_from.get("depth_m", 0.0), _boat_to.get("depth_m", 0.0), f)


func _apply_weather(scene: Dictionary) -> void:
	var e: Dictionary = scene.get("environment", {})
	if e.is_empty():
		return
	var s := sky.state
	# The rules may change the weather by a word, and time may be running fast. What is seen always takes its time,
	# except when we come into a new patrol or a loaded game.
	var sun: float = scene.get("sun_elevation_deg", e.get("sun_elevation_deg", 40.0))
	e = _ease_weather(e, not _have_scene or _moved or absf(sun - float(s.sun_elevation_deg)) > 6.0)
	s.sun_elevation_deg = sun
	s.sun_azimuth_deg = scene.get("sun_azimuth_deg", e.get("sun_azimuth_deg", 180.0))
	s.moon = e.get("moon", 0.3)
	# The moon trails the sun across the sky by an angle set by its phase.
	var latitude: float = e.get("latitude", 36.0)
	_cold = smoothstep(48.0, 60.0, latitude)
	s.aurora = smoothstep(60.0, 68.0, latitude) * float(e.get("aurora", 0.6))
	var pole := Vector3(0, sin(deg_to_rad(latitude)), -cos(deg_to_rad(latitude)))
	var m := SkySim.direction(s.sun_elevation_deg, s.sun_azimuth_deg).rotated(pole, acos(clampf(1.0 - 2.0 * float(s.moon), -1.0, 1.0)))
	s.moon_elevation_deg = rad_to_deg(asin(clampf(m.y, -1.0, 1.0)))
	s.moon_azimuth_deg = rad_to_deg(atan2(m.x, -m.z))
	s.cloud = clampf(e.get("cloud", 0.3), 0.0, 1.0)
	s.visibility_m = e.get("visibility_m", 15000.0)
	s.haze = clampf(16000.0 / maxf(s.visibility_m, 2500.0), 0.7, 5.0)
	var wet: float = e.wet
	_snow = e.snow
	s.cloud = maxf(s.cloud, 0.96 * smoothstep(0.0, 0.5, wet))
	s.rain = wet
	var cover: float = s.cloud
	s.cloud_kind = lerpf(1.0, 0.15, smoothstep(0.55, 0.95, cover))
	s.cloud_top = lerpf(2300.0, 1900.0, smoothstep(0.6, 1.0, cover)) + 1500.0 * float(e.towering)
	_apply_sea(e)


## The environment as it is to be shown: what the rules say, reached at a pace the eye can follow.
func _ease_weather(e: Dictionary, at_once: bool) -> Dictionary:
	var weather := String(e.get("weather", "fair")).to_lower()
	var snowing := weather.contains("snow")
	var wet := 0.0
	if weather.contains("rain") or weather.contains("squall") or snowing:
		wet = 0.6
	if weather.contains("storm") or weather.contains("gale"):
		wet = maxf(wet, 0.5)
	if weather.contains("heavy") or weather.contains("thunder"):
		wet = 1.0
	var want := e.duplicate()
	want.wet = wet
	want.towering = 1.0 if weather.contains("thunder") or weather.contains("squall") else 0.0
	want.snow = snowing
	want.merge({"cloud": 0.3, "visibility_m": 15000.0, "sea_state": 3.0, "wind_kn": 12.0, "wind_deg": 300.0})
	if at_once or _air.is_empty():
		_air = want
		return want
	# How far each may move in one second.
	var paces := {"wet": 0.022, "towering": 0.015, "cloud": 0.015, "sea_state": 0.12, "wind_kn": 1.2}
	for key: String in paces:
		want[key] = move_toward(_air[key], want[key], float(paces[key]) * _span)
	want.wind_deg = fposmod(rad_to_deg(rotate_toward(deg_to_rad(_air.wind_deg), deg_to_rad(want.wind_deg), deg_to_rad(3.0) * _span)), 360.0)
	want.visibility_m = exp(move_toward(log(maxf(_air.visibility_m, 50.0)), log(maxf(want.visibility_m, 50.0)), 0.10 * _span))
	# Rain has to stop before snow can fall, and the other way round.
	if want.snow != _air.snow:
		want.wet = move_toward(_air.wet, 0.0, 0.10 * _span)
		if want.wet > 0.0:
			want.snow = _air.snow
	_air = want
	return want


func _apply_sea(e: Dictionary) -> void:
	var state: float = clampf(e.get("sea_state", 3.0), 0.0, 6.0)
	var i := mini(int(state), 5)
	var h: float = lerpf(HEIGHTS[i], HEIGHTS[i + 1], state - i)
	var wind_kn: float = e.get("wind_kn", 12.0)
	var wind_deg: float = e.get("wind_deg", 300.0)
	var to := deg_to_rad(wind_deg + 180.0)
	var dir := Vector2(sin(to), -cos(to))
	ocean.sim.set_sea(snappedf(h, 0.02), snappedf(dir.angle(), 0.02), 0.18 + snappedf(h, 0.02) * 0.18, snappedf(dir.angle(), 0.02) + 0.7, 7.5 + snappedf(h, 0.1) * 0.6)
	_wave_height = h
	bed.cold = _cold
	var rs := RenderingServer
	var l := ocean.sim.patch_len
	rs.global_shader_parameter_set("sea_patch", Vector4(l.x, l.y, l.z, h))
	rs.global_shader_parameter_set("sea_state", Vector4(smoothstep(5.0, 23.0, wind_kn) + smoothstep(26.0, 45.0, wind_kn) * 0.7, clampf(wind_kn / 45.0, 0.0, 1.0), 0.0007 + wind_kn * 0.00042, 0.0))
	rs.global_shader_parameter_set("sea_deep", Vector4(0.0035, 0.016, 0.030, 0.0175).lerp(Vector4(0.0045, 0.0175, 0.0180, 0.023), _cold))
	_wind_dir = dir
	sky.state.wind_kn = wind_kn
	sky.state.wind_deg = wind_deg
	fx.wind = Vector3(dir.x, 0, dir.y) * wind_kn * 0.5144

var _wind_dir := Vector2(0, 1)
var _cold := 0.0      # 0 = Mediterranean water, 1 = Norwegian
var _snow := false
var _blown := Vector2.ZERO


func _sync_boat(class_id: String) -> void:
	if class_id == _boat_tried:
		return
	_boat_tried = class_id
	if _boat:
		_boat.trail.queue_free()
		_boat.feather.queue_free()
		_boat.queue_free()
		_boat = null
	var b := BoatView.new()
	add_child(b)
	if b.setup(class_id, fx):
		add_child(b.trail)
		add_child(b.feather)
		_boat = b
	else:
		b.queue_free()


func _sync_ships(list: Array) -> void:
	var here := {}
	for s: Dictionary in list:
		here[s.id] = true
		if _ships.has(s.id):
			(_ships[s.id] as ShipView).receive(s, _span)
		else:
			var v := ShipView.new()
			add_child(v)
			v.setup(s, fx)
			v.receive(s, 0.1)
			add_child(v.trail)
			_ships[s.id] = v
	for id: Variant in _ships.keys():
		if not here.has(id):
			(_ships[id] as ShipView).leave()
			_ships.erase(id)


## aircraft: [{id, type, x_m, y_m, height_m, heading_deg, speed_kn, seen}], bank_deg optional.
func _sync_planes(list: Array) -> void:
	var here := {}
	for p: Dictionary in list:
		here[p.id] = true
		if _planes.has(p.id):
			(_planes[p.id] as PlaneView).receive(p, _span)
		else:
			var v := PlaneView.new()
			add_child(v)
			v.setup(p)
			v.receive(p, 0.1)
			_planes[p.id] = v
	for id: Variant in _planes.keys():
		if not here.has(id):
			var gone := _planes[id] as PlaneView
			if gone.down():
				_plane_in_the_sea(gone)
			gone.leave_smoke(self)
			gone.queue_free()
			_planes.erase(id)


func _plane_in_the_sea(p: PlaneView) -> void:
	var at := Vector2(p.position.x, p.position.z)
	if _ground_at(at) > 1.0:
		_blast_ashore(at, 1.2)
		return
	fx.plane_strikes(Vector3(at.x, _drop(at), at.y))
	ocean.add_boil(at.x + _origin_x, at.y + _origin_z, 16.0, 1.0, 40.0)


## objects: [{id, kind, x_m, y_m, heading_deg, seen}], kind "raft" (with people > 0), "mine", "wreckage" or "folboat" (with people and speed_kn).
func _sync_objects(list: Array) -> void:
	var here := {}
	for o: Dictionary in list:
		here[o.id] = true
		if not _objects.has(o.id):
			var kind: String = o.get("kind", "wreckage")
			var f := Folboat.new() if kind == "folboat" else Flotsam.new()
			f.setup(kind, hash(o.id), int(o.get("people", 0)))
			add_child(f)
			_objects[o.id] = f
		var n: Flotsam = _objects[o.id]
		if n is Folboat:
			(n as Folboat).receive(o)
		else:
			n.x = o.x_m
			n.z = -float(o.y_m)
		n.visible = _view != &"outside" or o.get("seen", true)
	for id: Variant in _objects.keys():
		if not here.has(id):
			(_objects[id] as Flotsam).queue_free()
			_objects.erase(id)


## shore_lights: [{id, x_m, y_m, letter, since_s}] lit now. place: {x_m, y_m} of an anchorage, or null.
func _sync_shore(list: Array, place: Variant) -> void:
	var here := {}
	for l: Dictionary in list:
		here[l.id] = true
		if not _shore_lights.has(l.id):
			var n := ShoreLight.new()
			n.x = l.x_m
			n.z = -float(l.y_m)
			n.setup(String(l.get("letter", "K")), float(l.get("since_s", 0.0)))
			add_child(n)
			_shore_lights[l.id] = n
		(_shore_lights[l.id] as ShoreLight).up = coast.ground(l.x_m, l.y_m) + 1.5
	for id: Variant in _shore_lights.keys():
		if not here.has(id) and not (_shore_lights[id] as ShoreLight).flare:
			(_shore_lights[id] as ShoreLight).queue_free()
			_shore_lights.erase(id)
	coast.settle(place)


## shore_targets: [{id, kind, x_m, y_m, heading_deg, health}], and landmarks after them in the same words.
func _sync_targets(list: Array) -> void:
	var here := {}
	var changed := false
	for t: Dictionary in list:
		here[t.id] = true
		if _targets.has(t.id):
			if (_targets[t.id] as ShoreTarget).receive(t):
				coast.light_up(Vector3(t.x_m, coast.ground(t.x_m, t.y_m) + 5.0, -float(t.y_m)), 1.3)
			continue
		var n := ShoreTarget.new()
		add_child(n)
		n.setup(t, fx, coast.snow_line(), coast.ground(t.x_m, t.y_m) > coast.snow_line())
		_targets[t.id] = n
		changed = true
	for id: Variant in _targets.keys():
		if not here.has(id):
			(_targets[id] as ShoreTarget).queue_free()
			_targets.erase(id)
			changed = true
	if changed:
		coast.make_room(list)


## mines: [{x_m, y_m, depth_m}], moored below the surface. They never move, so their place is their name.
func _sync_mines(list: Array) -> void:
	var here := {}
	for m: Dictionary in list:
		var key := Vector2(m.x_m, m.y_m)
		here[key] = true
		if not _mines.has(key):
			var f := Flotsam.new()
			f.x = m.x_m
			f.z = -float(m.y_m)
			f.moor(m.depth_m, -bed.terrain.depth_m(m.x_m, m.y_m) if bed.terrain else -120.0)
			add_child(f)
			_mines[key] = f
	for key: Vector2 in _mines.keys():
		if not here.has(key):
			(_mines[key] as Flotsam).queue_free()
			_mines.erase(key)


func _sync_torpedoes(list: Array) -> void:
	var here := {}
	for t: Dictionary in list:
		here[t.id] = true
		if not _torpedoes.has(t.id):
			var body := MeshInstance3D.new()
			body.mesh = TorpedoMesh.shape()
			body.material_override = TorpedoMesh.paint()
			var trail := FoamTrail.new()
			trail.setup(true)
			trail.life = 70.0
			trail.start_width = 1.3
			trail.end_width = 5.0
			trail.spacing = 22.0
			add_child(body)
			add_child(trail)
			_torpedoes[t.id] = {"body": body, "trail": trail, "x": float(t.x_m), "z": -float(t.y_m), "vx": 0.0, "vz": 0.0, "data": t}
		var o: Dictionary = _torpedoes[t.id]
		var span := maxf(_span, 0.05)
		o.vx = (float(t.x_m) - o.x) / span
		o.vz = (-float(t.y_m) - o.z) / span
		o.data = t
	for id: Variant in _torpedoes.keys():
		if not here.has(id):
			_torpedoes[id].body.queue_free()
			_torpedoes[id].trail.dead = true
			_torpedoes.erase(id)


func _sync_charges(list: Array) -> void:
	var here := {}
	for c: Dictionary in list:
		here[c.id] = true
		if not _charges.has(c.id):
			var n := MeshInstance3D.new()
			var bomb := float(c.depth_m) < -5.0          # first seen high up: from an aircraft, not off a ship's stern
			var way := Vector3.ZERO
			if bomb:
				n.mesh = TorpedoMesh.shape()
				way = _dropped_by(Vector2(c.x_m, -float(c.y_m)))
			else:
				var drum := CylinderMesh.new()
				drum.top_radius = 0.24
				drum.bottom_radius = 0.24
				drum.height = 0.75
				n.mesh = drum
			n.material_override = TorpedoMesh.paint()
			add_child(n)
			_charges[c.id] = {"body": n, "x": float(c.x_m), "z": -float(c.y_m), "d": float(c.depth_m), "vd": 0.0, "wet": float(c.depth_m) > 0.0, "bomb": bomb, "way": way}
		var o: Dictionary = _charges[c.id]
		var span := maxf(_span, 0.05)
		o.vd = (float(c.depth_m) - o.d) / span
		o.vx = (float(c.x_m) - o.x) / span
		o.vz = (-float(c.y_m) - o.z) / span
	for id: Variant in _charges.keys():
		if not here.has(id):
			_charges[id].body.queue_free()
			_charges.erase(id)


## The way the nearest aircraft is going: a bomb keeps its forward speed as it falls.
func _dropped_by(at: Vector2) -> Vector3:
	var best := 2000.0
	var way := Vector3(0, 0, -1)
	for p: PlaneView in _planes.values():
		var d := Vector2(p.x, p.z).distance_to(at)
		if d < best:
			best = d
			way = Vector3(sin(p.heading), 0, -cos(p.heading))
	return way


## The rules only time the last moments of a bomb's fall. Here it comes down from the height the aircraft attacks at, on a slant, nose first.
func _fly_bomb(body: Node3D, c: Dictionary) -> void:
	var up := maxf(-c.d, 0.0)
	body.position -= c.way * up * 5.0
	body.position.y += up * 2.75
	var nose: Vector3 = (c.way * (1.1 if up > 0.0 else 0.4) + Vector3.DOWN).normalized()
	body.look_at_from_position(body.position, body.position + nose, c.way.cross(nose).normalized())
	body.scale = Vector3(0.7, 0.7, 0.25)


# --- Every frame --------------------------------------------------------------

func _process(delta: float) -> void:
	_since += delta
	if _have_scene:
		_blend = minf(_blend + delta / _span, 1.6)
		_take_boat(_blend)
	_move_camera()
	var l := ocean.sim.patch_len
	RenderingServer.global_shader_parameter_set("sea_origin_b", Vector4(fposmod(_origin_x, l.z * 34.0), fposmod(_origin_z, l.z * 34.0), _wind_dir.x, _wind_dir.y))
	_lightning(delta)
	sky.eye_depth = maxf(-camera.position.y, 0.0)
	# With nobody looking, the waves and the mirrored sky only need to tick over, so the card is left to the rooms.
	var view := get_viewport() as SubViewport
	var idle := view != null and view.render_target_update_mode == SubViewport.UPDATE_DISABLED
	_idle_frames = _idle_frames + 1 if idle else 0
	var rest := idle and _idle_frames % IDLE_EVERY != 0
	sky.step(delta, null if idle else camera, rest)
	bed.step(_origin_x, _origin_z, camera.position, _heading, _boat.model.length_m * 0.5 if _boat else 1.0, -_depth)
	deep.step(Vector2(_origin_x, _origin_z), camera.position.y)
	coast.step(_origin_x, _origin_z)
	ocean.step(delta, _origin_x, _origin_z, camera, rest)
	var hulls: Array = []
	if _boat:
		_boat.step(delta, _boat_to, _origin_x, _origin_z, _heading, _depth, ocean, _view == &"eye")
		_boat.manned(_view == &"bridge")
		_boat.seen_from(camera.position.y < -0.3)
		_light_deck()
		if _view == &"bridge":
			_move_camera()
		var under := _depth - _boat.model.draught_m
		if under < 3.0:
			hulls.append({"pos": Vector2.ZERO, "yaw": _heading, "length": _boat.model.length_m, "beam": _boat.model.beam_m * 0.7, "speed_mps": absf(_boat_to.get("speed_kn", 0.0)) * 0.5144 * (1.0 - clampf(under / 3.0, 0.0, 1.0))})
	ShipView.sharp = camera.get_viewport().get_visible_rect().size.y * 0.5 / tan(deg_to_rad(camera.fov) * 0.5)
	for s: ShipView in _ships.values():
		s.step(delta, _origin_x, _origin_z, ocean, camera.position)
		s.trail.step(delta, _origin_x, _origin_z)
		var show := _view != &"outside" or s.seen
		s.visible = show
		s.trail.visible = show
		if show and s.position.y > -8.0:
			hulls.append({"pos": Vector2(s.position.x, s.position.z), "yaw": s.heading, "length": s.model.length_m, "beam": s.model.beam_m, "speed_mps": s.speed})
	for p: PlaneView in _planes.values():
		p.step(delta, _origin_x, _origin_z, camera.position)
		p.trail_smoke(fx)
		p.visible = _view != &"outside" or p.seen
	if not tracer.resting():
		tracer.step(delta, _muzzle("gun_aa"), _light_gun(), Vector2(_origin_x, _origin_z), ocean, sky.exposure)
	for f: Node in get_children():
		if f is Flotsam:
			(f as Flotsam).step(delta, _origin_x, _origin_z, ocean, camera.position)
	for t: Dictionary in _torpedoes.values():
		t.x += t.vx * delta
		t.z += t.vz * delta
		var body: Node3D = t.body
		body.position = Vector3(t.x - _origin_x, -float(t.data.get("depth_m", 3.0)), t.z - _origin_z)
		body.rotation = Vector3(0, -deg_to_rad(t.data.heading_deg), 0)
		var wake: Variant = t.data.get("wake", 1.0)
		t.trail.lay(t.x, t.z, float(wake))
		t.trail.step(delta, _origin_x, _origin_z)
	for c: Dictionary in _charges.values():
		c.d += c.vd * delta
		c.x += c.get("vx", 0.0) * delta
		c.z += c.get("vz", 0.0) * delta
		var n: Node3D = c.body
		n.position = Vector3(c.x - _origin_x, -c.d, c.z - _origin_z)
		if c.bomb:
			_fly_bomb(n, c)
		else:
			n.rotate_x(delta * 3.0)
		if c.d > 0.0 and not c.wet:
			c.wet = true
			if c.bomb:
				fx.shell_splash(Vector3(n.position.x, 0, n.position.z), 200.0)
			else:
				fx.small_splash(Vector3(n.position.x, 0, n.position.z))
			ocean.add_boil(c.x, c.z, 3.5, 0.8, 6.0)
	for id: Variant in get_children():
		if id is FoamTrail and (id as FoamTrail).dead:
			(id as FoamTrail).step(delta, _origin_x, _origin_z)
	hulls.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.length_squared() < b.pos.length_squared())
	ocean.set_ships(hulls)
	for id: Variant in _shore_lights.keys():
		var n: ShoreLight = _shore_lights[id]
		n.step(delta, _origin_x, _origin_z, camera.position)
		if n.over:
			n.queue_free()
			_shore_lights.erase(id)
	for t: ShoreTarget in _targets.values():
		t.step(delta, _origin_x, _origin_z, coast.stands(t.x, -t.z))
	var lamplight := PackedVector4Array()
	var nearest := INF
	for s: ShipView in _ships.values():
		if s.position.length_squared() < nearest and s.visible:
			var lights := s.glints()
			if not lights.is_empty():
				nearest = s.position.length_squared()
				lamplight = lights
	for n: ShoreLight in _shore_lights.values():
		if n.bright > 0.02:
			lamplight.insert(0, n.glint())
			nearest = 0.0
	if nearest < INF or _lamplit:
		ocean.set_lamps(lamplight)
	_lamplit = nearest < INF
	_rainfall(delta)


## The sky's light for things on our own deck made of ordinary Godot materials. Ships and sea light themselves, and the sun reaches all.
func _light_deck() -> void:
	var up := _view == &"bridge"
	sky.env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if up else Environment.AMBIENT_SOURCE_DISABLED
	if up:
		var a := sky.sky_on_deck
		var most := maxf(maxf(a.x, a.y), maxf(a.z, 0.00001))
		sky.env.ambient_light_color = Color(a.x / most, a.y / most, a.z / most).linear_to_srgb()
		sky.env.ambient_light_energy = most


func _move_camera() -> void:
	if _view == &"free":
		return      # someone else holds the camera, as in the harbour
	if _view == &"bridge" and _boat:
		camera.transform = _boat.transform * _boat.inside.transform * _bridge
		camera.fov = _bridge_fov
		return
	if _view == &"outside":
		var yaw := deg_to_rad(_outside.yaw) + _heading
		var pitch := deg_to_rad(_outside.pitch)
		var d: float = _outside.distance
		var centre := Vector3(0, 2.0 - _depth, 0)
		var pos := centre + Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)) * d
		# Keep clear of the ground, and never hang half in and half out of the water: between wind and water
		# the view holds to the side it was on, then slips through at once.
		pos.y = maxf(pos.y, bed.height_at(Vector2(pos.x, pos.z)) + 3.0)
		var wash := 0.8 + _wave_height * 0.6
		if absf(pos.y) > wash:
			_view_above = pos.y > 0.0
		var top := ocean.height_at(Vector2(pos.x, pos.z))
		pos.y = maxf(pos.y, maxf(wash, top + 0.8)) if _view_above else minf(pos.y, minf(-wash, top - 1.2))
		camera.position = pos
		camera.look_at(centre)
		camera.fov = 55.0
	else:
		# A crest passing over a raised periscope lifts the view with it; it never opens a hole in the sea.
		var eye_y: float = _eye.height
		if eye_y > 0.2:
			eye_y = maxf(eye_y, ocean.height_at(Vector2.ZERO) + 0.25)
		camera.position = Vector3(0, eye_y, 0)
		camera.rotation = Vector3(deg_to_rad(_eye.elevation), -deg_to_rad(_eye.bearing), 0)
		camera.fov = _eye.fov


func _lightning(delta: float) -> void:
	sky.state.lightning = move_toward(sky.state.lightning, 0.0, delta * 5.0)
	if sky.state.rain > 0.8 and not _snow:
		_lightning_wait -= delta
		if _lightning_wait < 0.0:
			sky.state.lightning = randf_range(0.5, 1.3) * (0.15 if fx.calm else 1.0)
			_lightning_wait = 0.12 if randf() < 0.4 else randf_range(7.0, 26.0)


func _rainfall(delta: float) -> void:
	var wet: float = sky.state.rain
	if wet < 0.02 or camera.position.y < 0.0:
		if _rain:
			_rain.visible = false
		return
	if _rain == null:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = QuadMesh.new()
		mm.instance_count = 11000
		var rng := RandomNumberGenerator.new()
		rng.seed = 8
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf(), rng.randf(), rng.randf())))
			mm.set_instance_custom_data(i, Color(rng.randf(), float(i) / mm.instance_count, 0))      # so a lighter rain is simply fewer of them
		_rain = MultiMeshInstance3D.new()
		_rain.multimesh = mm
		var mat := ShaderMaterial.new()
		mat.shader = load("res://world/fx/rain.gdshader")
		_rain.material_override = mat
		_rain.custom_aabb = AABB(Vector3.ONE * -50000, Vector3.ONE * 100000)
		_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_rain)
	_rain.visible = true
	var box := Vector3(13, 10, 13) if _snow else Vector3(20, 14, 20)
	_fallen = fposmod(_fallen + delta * (1.3 if _snow else 9.0), box.y)
	var m := _rain.material_override as ShaderMaterial
	m.set_shader_parameter("fall", _fallen)
	m.set_shader_parameter("box", box)
	m.set_shader_parameter("snow", 1.0 if _snow else 0.0)
	m.set_shader_parameter("share", 1.0)
	_rain.multimesh.visible_instance_count = int(_rain.multimesh.instance_count * clampf(wet, 0.1, 1.0) * clampf(fx.amount, 0.5, 1.0))
	if _snow:
		_blown = (_blown + Vector2(fx.wind.x, fx.wind.z) * delta * 0.7).posmod(box.x)
	m.set_shader_parameter("drift", Vector3(fposmod(_origin_x - _blown.x, box.x), 0, fposmod(_origin_z - _blown.y, box.z)))
