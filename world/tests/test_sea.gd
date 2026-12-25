extends RefCounted
## The sea must accept everything the sim says, with no graphics card present.

func test_shows_a_real_patrol() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var sea: SeaWorld = (load("res://world/sea_world.tscn") as PackedScene).instantiate()
	tree.root.add_child(sea)
	var world := SimWorld.create("first_contact", {"boat": "t_class", "seed": 5, "difficulty": "normal"})
	for i in 6:
		world.advance(0.2)
		sea.apply_scene(world.scene_state())
		await tree.process_frame
	if sea._ships.size() != world.scene_state().ships.size():
		return "ships shown: %d" % sea._ships.size()
	for kind: String in ["torpedo_hit", "charge_splash", "charge_explosion", "shell_splash", "gun_hit", "gun_fired", "asdic_ping", "unknown"]:
		sea.play_event({"type": kind, "bearing_deg": 40.0, "range_m": 900.0, "distance_m": 120.0, "above_m": -20.0, "by": "us"})
	sea.set_view("outside")
	sea.set_outside(30.0, -10.0, 90.0)
	await tree.process_frame
	sea.set_view("eye")
	sea.set_eye(90.0, 1.0, -0.5, 6.0)
	await tree.process_frame
	await tree.process_frame
	sea.queue_free()
	await tree.process_frame
	return ""


func test_unseen_ships_stay_hidden_outside() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var sea: SeaWorld = (load("res://world/sea_world.tscn") as PackedScene).instantiate()
	tree.root.add_child(sea)
	var ship := {"id": "a", "ship_id": "orsa", "seen": false, "x_m": 300.0, "y_m": 500.0, "heading_deg": 10.0, "speed_kn": 9.0}
	sea.apply_scene({"boat": {"x_m": 0.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 20.0}, "ships": [ship], "environment": {}})
	sea.set_view("outside")
	await tree.process_frame
	await tree.process_frame
	var view: ShipView = sea._ships["a"]
	var hidden := not view.visible and not view.trail.visible
	sea.queue_free()
	return "" if hidden else "the outside view gives away an unseen ship"


func test_every_scenario_ship_has_a_model() -> String:
	for id: String in SimData.ids("scenarios"):
		for s: Dictionary in SimData.scenario(id).get("ships", []):
			if not ResourceLoader.exists("res://assets/ships/%s.tscn" % s.ship):
				return "no model for " + String(s.ship)
	return ""


func test_our_own_boat_is_drawn() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var sea: SeaWorld = (load("res://world/sea_world.tscn") as PackedScene).instantiate()
	tree.root.add_child(sea)
	sea.set_view("outside")
	for depth: float in [4.5, 8.8, 12.2, 60.0]:
		sea.apply_scene({"boat": {"class_id": "t_class", "x_m": 0.0, "y_m": 0.0, "heading_deg": 40.0, "depth_m": depth, "speed_kn": 5.0, "periscope": "attack", "periscope_height": 1.0, "main_vents_open": true}, "ships": []})
		await tree.process_frame
		await tree.process_frame
	var missing := ""
	if sea._boat == null:
		missing = "no boat"
	else:
		for part: String in ["fore_plane_p", "fore_plane_s", "after_planes", "rudder", "screw_p", "screw_s", "periscope_fwd", "periscope_aft", "gun", "watch"]:
			if not sea._boat.model.parts.has(part):
				missing += part + " missing "
	sea.queue_free()
	return missing


func test_sea_floor_matches_the_rules() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var bed := SeaBed.new()
	tree.root.add_child(bed)
	var land := SimTerrain.create("first_contact", 5)
	bed.use(land)
	# A shoal with a wreck on sand.
	bed.step(-18862.0, 30537.0, Vector3(0, -20, 0), 0.0, 42.0, -20.0)
	bed.finish(Vector3(0, -20, 0))
	var bad := ""
	if bed._tiles.size() != 25:
		bad = "floor tiles: %d" % bed._tiles.size()
	elif bed._features.is_empty():
		bad = "no wreck, ridge or boulders"
	elif absf(bed.height_at(Vector2.ZERO) + land.depth_m(-18862.0, -30537.0)) > 0.75:      # swells of sand, no more
		bad = "floor drawn at the wrong depth"
	bed.queue_free()
	await tree.process_frame
	return bad


func test_harbour_opens() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var harbour: Node = (load("res://world/harbour.tscn") as PackedScene).instantiate()
	tree.root.add_child(harbour)
	for i in 3:
		await tree.process_frame
	var ok: bool = harbour.sea._boat != null
	harbour.queue_free()
	await tree.process_frame
	return "" if ok else "no boat alongside"


func test_u_boat_dives_and_shows_her_periscope() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var sea: SeaWorld = (load("res://world/sea_world.tscn") as PackedScene).instantiate()
	tree.root.add_child(sea)
	var ship := {"id": "u", "ship_id": "type_viic", "seen": true, "x_m": 300.0, "y_m": 500.0, "heading_deg": 10.0, "speed_kn": 4.0, "depth_m": 0.0}
	var scene := {"boat": {"x_m": 0.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 20.0}, "ships": [ship], "environment": {}}
	sea.apply_scene(scene)
	await tree.process_frame
	var view: ShipView = sea._ships["u"]
	var problem := ""
	for stage: Array in [[0.0, true, false], [8.5, false, true], [30.0, false, false]]:
		ship.depth_m = stage[0]
		for i in 300:
			if i % 2 == 0:
				view.receive(ship, 0.1)
			view.step(0.05, 0.0, 0.0, sea.ocean, Vector3.ZERO)
		var watch: bool = (view.model.parts.watch as Node3D).visible
		var lens := (view.model.parts.periscope_fwd as Node3D).position.y + 0.22 + view.position.y
		if watch != stage[1]:
			problem = "bridge watch wrong at %s m" % stage[0]
		if stage[2] and (lens < 0.3 or lens > 2.5):
			problem = "periscope lens %.1f m above the water" % lens
		if stage[0] > 20.0 and lens > -10.0:
			problem = "still in sight when deep"
	sea.queue_free()
	return problem


func test_open_bridge_rides_the_boat() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var sea: SeaWorld = (load("res://world/sea_world.tscn") as PackedScene).instantiate()
	tree.root.add_child(sea)
	sea.apply_scene({"boat": {"class_id": "t_class", "x_m": 0.0, "y_m": 0.0, "heading_deg": 90.0, "depth_m": 4.5, "speed_kn": 10.0, "roll_deg": 12.0}, "ships": []})
	sea.set_view("bridge")
	sea.set_bridge(Transform3D(Basis.IDENTITY, BoatView.BRIDGE_DECK.t_class + Vector3(0, 1.6, 0)), 70.0)
	var fine := Node3D.new()
	await tree.process_frame
	sea.fit_bridge(fine)
	await tree.process_frame
	var cam := sea.camera
	var problem := ""
	if (-cam.global_basis.z).dot(Vector3.RIGHT) < 0.95:
		problem = "looking ahead on an easterly course does not look east"
	elif cam.position.y < 4.5 or cam.position.y > 8.0:
		problem = "eye %.1f m above the sea" % cam.position.y
	elif absf(cam.global_basis.x.y) < 0.1:
		problem = "the view does not roll with her"
	elif not sea._boat.model.parts.has("bridge") or (sea._boat.model.parts.bridge as Node3D).visible:
		problem = "the plain bridge is still there"
	sea.queue_free()
	return problem


func test_coast_is_the_same_everywhere() -> String:
	var a := CoastShape.new({"distance_m": 12000.0, "bearing_deg": 90.0}, 4)
	var b := CoastShape.new({"distance_m": 12000.0, "bearing_deg": 90.0}, 4)
	var top := 0.0
	for i in 200:
		var y := i * 150.0 - 15000.0
		if a.height(18000.0, y) != b.height(18000.0, y):
			return "two machines would see different land"
		top = maxf(top, a.height(20000.0, y))
		if a.height(0.0, y) > 0.0:
			return "land in the middle of the patrol area"
	return "" if top > 300.0 else "the highest mountain is only %.0f m" % top


func test_northern_winter_is_accepted() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var sea: SeaWorld = (load("res://world/sea_world.tscn") as PackedScene).instantiate()
	tree.root.add_child(sea)
	sea.set_coast(CoastShape.new({"distance_m": 9000.0, "bearing_deg": 90.0}, 4))
	sea.apply_scene({"boat": {"x_m": 0.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 4.5}, "ships": [], "sun_elevation_deg": -30.0, "environment": {"latitude": 68.0, "weather": "heavy snow", "cloud": 0.9}})
	await tree.process_frame
	await tree.process_frame
	var ok: bool = sea.coast.get_child_count() >= 2 and sea.sky.state.aurora > 0.3 and sea._cold == 1.0 and sea._rain != null
	sea.queue_free()
	return "" if ok else "coast, northern lights, cold water or snow missing"


func test_aircraft_flies_leans_and_leaves() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var sea: SeaWorld = (load("res://world/sea_world.tscn") as PackedScene).instantiate()
	tree.root.add_child(sea)
	var plane := {"id": "p1", "type": "he115", "x_m": 900.0, "y_m": 0.0, "height_m": 250.0, "heading_deg": 0.0, "speed_kn": 130.0, "seen": false}
	var scene := {"boat": {"x_m": 0.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 4.5}, "ships": [], "aircraft": [plane], "environment": {}}
	sea.apply_scene(scene)
	await tree.process_frame
	var v: PlaneView = sea._planes.p1
	var wrong := ""
	if absf(v.position.y - 250.0) > 2.0 or absf(v.position.x - 900.0) > 2.0:
		wrong = "the aircraft is at %s" % v.position
	v.receive({"id": "p1", "x_m": 1000.0, "y_m": 200.0, "height_m": 250.0, "heading_deg": 60.0, "speed_kn": 130.0, "seen": false}, 5.0)
	for i in 40:
		v.step(0.1, 0.0, 0.0, Vector3.ZERO)
	if v.rotation.z > -0.2:
		wrong = "turning right without leaning right (%.2f)" % v.rotation.z
	sea.set_view(&"outside")
	await tree.process_frame
	if v.visible:
		wrong = "the outside view shows an aircraft nobody has seen"
	scene.aircraft = []
	sea.apply_scene(scene)
	if not sea._planes.is_empty():
		wrong = "the aircraft stayed after it had gone"
	sea.queue_free()
	return wrong


func test_every_submarine_has_her_working_parts() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	for boat: String in ["t_class", "u_class", "v_class", "s_class"]:
		var m: ShipModel = (load("res://assets/boats/%s/exterior.tscn" % boat) as PackedScene).instantiate()
		tree.root.add_child(m)
		var missing: Array = ["screw_p", "screw_s", "rudder", "after_planes", "fore_plane_p", "fore_plane_s", "periscope_fwd", "periscope_aft", "bridge", "watch", "ensign", "gun"].filter(func(n: String) -> bool: return not m.parts.has(n))
		m.queue_free()
		if not missing.is_empty():
			return "%s lacks %s" % [boat, missing]
		if not (BoatView.INSIDE.has(boat) and BoatView.BRIDGE_DECK.has(boat)):
			return "nobody could stand on the bridge of the " + boat
	return ""


func test_a_bomb_falls_from_the_aircraft_to_its_mark() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var sea: SeaWorld = (load("res://world/sea_world.tscn") as PackedScene).instantiate()
	tree.root.add_child(sea)
	var scene := {"boat": {"x_m": 0.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 4.5}, "ships": [], "environment": {},
		"aircraft": [{"id": "a", "type": "he115", "x_m": 60.0, "y_m": 0.0, "height_m": 45.0, "heading_deg": 0.0, "speed_kn": 130.0, "seen": true}],
		"charges": [{"id": "b", "x_m": 60.0, "y_m": 0.0, "depth_m": -12.0}]}
	sea.apply_scene(scene)
	await tree.process_frame
	var c: Dictionary = sea._charges.b
	var wrong := ""
	if c.body.position.y < 25.0:
		wrong = "the bomb starts only %.0f m up" % c.body.position.y
	c.d = 0.0
	c.body.position = Vector3(60, 0, 0)
	sea._fly_bomb(c.body, c)
	if c.body.position.distance_to(Vector3(60, 0, 0)) > 0.1:
		wrong = "the bomb misses its own splash"
	sea.queue_free()
	return wrong


func test_a_harbour_film_takes_her_out_and_brings_her_home() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	for place: String in Port.PLACES:
		for home: bool in [false, true]:
			var port := Port.new()
			tree.root.add_child(port)
			port.set_process(false)
			var ended := [0]
			port.finished.connect(func() -> void: ended[0] += 1)
			port.begin(place, "t_class", home)
			var berth := port._way(Port.LENGTH_S if home else 0.0)
			var away := port._way(0.0 if home else Port.LENGTH_S)
			port.skip()
			port.skip()
			port.queue_free()
			if berth.length() > 0.01:
				return "%s: she does not lie still at her berth" % place
			if (away.x < 0.0) != home or absf(away.x) < 30.0:
				return "%s: she is only %.0f m off" % [place, away.x]
			if ended[0] != 1:
				return "%s: the film ended %d times" % [place, ended[0]]
	return ""


func test_a_decoy_looks_like_the_coaster_until_she_fires() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var sea: SeaWorld = (load("res://world/sea_world.tscn") as PackedScene).instantiate()
	tree.root.add_child(sea)
	var decoy := {"id": "d", "ship_id": "decoy_steamer", "seen": true, "x_m": 300.0, "y_m": 500.0, "heading_deg": 10.0, "speed_kn": 6.0, "gun_flash_s": -99.0}
	var coaster := decoy.duplicate()
	coaster.merge({"id": "c", "ship_id": "coaster", "x_m": 600.0}, true)
	var scene := {"boat": {"x_m": 0.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 12.0}, "ships": [decoy, coaster], "environment": {}}
	sea.apply_scene(scene)
	for i in 5:
		sea._process(0.1)
	var d: ShipView = sea._ships["d"]
	var c: ShipView = sea._ships["c"]
	var wrong := ""
	for name: String in c.model.parts:
		if not d.model.parts.has(name) or not (d.model.parts[name] as Node3D).transform.is_equal_approx((c.model.parts[name] as Node3D).transform):
			wrong = "the decoy's %s gives her away" % name
	if wrong == "" and not (d.model.parts.cover_top_fore as Node3D).visible:
		wrong = "the decoy shows her guns too soon"
	decoy.gun_flash_s = 40.0
	sea.apply_scene(scene)
	for i in 25:
		sea._process(0.1)
	if wrong == "" and ((d.model.parts.cover_top_fore as Node3D).visible or absf((d.model.parts.cover_p_fore as Node3D).rotation.z) < 1.4):
		wrong = "the walls round her guns do not fall"
	sea.queue_free()
	return wrong


func test_lamps_burn_only_when_she_is_lit() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var sea: SeaWorld = (load("res://world/sea_world.tscn") as PackedScene).instantiate()
	tree.root.add_child(sea)
	var ship := {"id": "h", "ship_id": "hospital_ship", "seen": true, "x_m": 300.0, "y_m": 500.0, "heading_deg": 10.0, "speed_kn": 9.0}
	var scene := {"boat": {"x_m": 0.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 12.0}, "ships": [ship], "environment": {}}
	var wrong := ""
	for lit: bool in [false, true, false]:
		ship.lit = lit
		sea.apply_scene(scene)
		for i in 25:
			sea._process(0.1)
		if (sea._ships["h"] as ShipView).glints().is_empty() == lit:
			wrong = "her lamps do not follow: lit is %s" % lit
	sea.queue_free()
	return wrong


func test_weather_never_jumps() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var sea: SeaWorld = (load("res://world/sea_world.tscn") as PackedScene).instantiate()
	tree.root.add_child(sea)
	var boat := {"x_m": 0.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 12.0}
	var fair := {"weather": "fair", "cloud": 0.3, "visibility_m": 24000.0, "sea_state": 2.0, "wind_kn": 10.0, "wind_deg": 350.0}
	var foul := {"weather": "squall", "cloud": 0.9, "visibility_m": 800.0, "sea_state": 5.0, "wind_kn": 34.0, "wind_deg": 20.0}
	sea.apply_scene({"boat": boat, "ships": [], "environment": fair})
	var wrong := ""
	var was: Dictionary = sea.sky.state.duplicate()
	for i in 1200:
		sea._since = 0.1
		sea.apply_scene({"boat": boat, "ships": [], "environment": foul})
		var now: Dictionary = sea.sky.state
		if absf(now.cloud - was.cloud) > 0.02 or absf(now.rain - was.rain) > 0.01 or absf(now.wind_kn - was.wind_kn) > 0.3 or now.visibility_m < was.visibility_m * 0.95 or absf(now.cloud_top - was.cloud_top) > 30.0:
			wrong = "the weather jumps at step %d" % i
			break
		was = now.duplicate()
	if wrong == "" and (absf(was.visibility_m - 800.0) > 1.0 or was.rain < 0.59):
		wrong = "the weather never gets there"
	# A loaded game somewhere else shows its own weather at once.
	sea.apply_scene({"boat": {"x_m": 9000.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 12.0}, "ships": [], "environment": fair})
	if wrong == "" and (sea.sky.state.visibility_m < 23999.0 or sea.sky.state.rain > 0.0):
		wrong = "old weather follows us into a new patrol"
	sea.queue_free()
	return wrong


func test_morse_is_sent_as_written() -> String:
	# K is long, short, long: 9 dots' time, then dark until the letter starts again.
	var sent := ""
	for i in int(ShoreLight.EVERY_S / ShoreLight.DOT_S):
		sent += "#" if ShoreLight.on_at("K", (i + 0.5) * ShoreLight.DOT_S) else "."
	if not sent.begins_with("###.#.###.") or sent.count("#") != 7:
		return "K is flashed as " + sent
	for l: String in ShoreLight.CODE:
		var last := 0.0
		for i in 400:
			if ShoreLight.on_at(l, i * 0.02):
				last = i * 0.02
		if last > ShoreLight.EVERY_S - 2.0:
			return "no pause after " + l
	return ""


func test_a_night_landing_is_drawn() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var sea: SeaWorld = (load("res://world/sea_world.tscn") as PackedScene).instantiate()
	tree.root.add_child(sea)
	sea.set_coast(CoastShape.new({"distance_m": 4000.0, "bearing_deg": 90.0, "skerries": 0.3, "fjords": 0.2}, 7))
	var canoe := {"id": "f", "kind": "folboat", "x_m": 2700.0, "y_m": 0.0, "heading_deg": 90.0, "people": 3, "speed_kn": 3.0, "seen": true}
	var ship := {"id": "s", "ship_id": "coaster", "seen": true, "x_m": 3200.0, "y_m": 300.0, "heading_deg": 10.0, "speed_kn": 0.0, "anchored": true}
	var scene := {"boat": {"x_m": 2600.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 2.0}, "ships": [ship], "environment": {}, "objects": [canoe],
		"shore_lights": [{"id": "l", "x_m": 3850.0, "y_m": -240.0, "letter": "K", "since_s": 0.0}], "anchorage": {"x_m": 3500.0, "y_m": -100.0}}
	sea.apply_scene(scene)
	for i in 20:
		canoe.x_m += 0.15
		sea._since = 0.1
		sea.apply_scene(scene)
		sea._process(0.1)
	var wrong := ""
	var f := sea._objects.f as Folboat
	if f == null or absf(f.x - float(canoe.x_m)) > 1.0:
		wrong = "the canoe is not where the rules have it"
	elif (f._model.parts.man_2 as Node3D).visible != true:
		wrong = "a man is missing from the canoe"
	elif not (sea._ships.s as ShipView)._cable.visible:
		wrong = "no chain on a ship at anchor"
	elif sea.coast._patch == null or sea.coast._hamlet == null:
		wrong = "the shore near by is not drawn finely, or has no huts"
	elif (sea._shore_lights.l as ShoreLight).up < 1.4:
		wrong = "the signal light is under the water"
	scene.shore_lights = []
	scene.anchorage = null
	ship.anchored = false
	sea.apply_scene(scene)
	sea._process(0.1)
	if wrong == "" and (not sea._shore_lights.is_empty() or sea.coast._hamlet != null or (sea._ships.s as ShipView)._cable.visible):
		wrong = "what is over is still drawn"
	sea.play_event({"type": "sighting", "kind": "flare", "bearing_deg": 90.0, "range_m": 1300.0})
	if wrong == "" and sea._shore_lights.size() != 1:
		wrong = "no flare"
	for i in 160:
		sea._process(0.1)
	if wrong == "" and not sea._shore_lights.is_empty():
		wrong = "the flare never goes out"
	sea.queue_free()
	return wrong


func test_the_land_close_to_keeps_the_true_shore() -> String:
	var shape := CoastShape.new({"distance_m": 4000.0, "bearing_deg": 90.0, "skerries": 0.5, "fjords": 0.5, "snow_line_m": 250.0}, 7)
	var detail := CoastDetail.new(shape, 0.0, 1.0)
	for i in 4000:
		var x := 2000.0 + (i * 37) % 4000
		var y := -3000.0 + (i * 101) % 6000
		var rules := shape.height(x, y)
		var drawn := detail.height(x, y)
		if (rules > 0.0) != (drawn > 0.0) or (rules < 3.0 and rules != drawn):
			return "the shore moved at %d, %d: %.1f against %.1f" % [x, y, drawn, rules]
		if absf(rules - drawn) > 45.0:
			return "a hill of %.0f m is drawn as %.0f m" % [rules, drawn]
	var one := {"along": 0.0}
	var two := {"along": 480.0}
	var low := {"along": 0.0}
	detail.work_out(one)
	detail.work_out(two)
	CoastDetail.new(shape, 0.0, 0.25).work_out(low)
	for t: Transform3D in one.trees:
		if t.origin.y < 2.0:
			return "a tree stands in the sea"
	if low.trees.size() > one.trees.size() * 0.6 or low.meshes[2].surface_get_array_len(0) > one.meshes[2].surface_get_array_len(0) * 0.5:
		return "low detail costs too much"
	var seen := {}
	for t: Transform3D in two.trees:
		seen[t.origin.round()] = true
	var both := 0
	for t: Transform3D in one.trees:
		both += 1 if seen.has(t.origin.round()) else 0
	return "" if both > one.trees.size() * 0.7 else "only %d of %d trees stay as the boat moves on" % [both, one.trees.size()]


func test_shore_targets_stand_burn_and_fall() -> String:
	var w: Node = load("res://world/sea_world.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(w)
	var why := ""
	w.set_coast(CoastShape.new({"distance_m": 4000.0, "bearing_deg": 90.0, "skerries": 0.1, "fjords": 0.0, "snow_line_m": 5000.0}, 7))
	var kinds := ["viaduct", "store", "wireless", "factory", "bridge"]
	var scene := {"boat": {"x_m": 2600.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 5.0, "speed_kn": 0.0}, "environment": {"weather": "fair"}}
	for health: float in [1.0, 0.4, 0.0]:
		var list := []
		for i in kinds.size():
			list.append({"id": "Q%d" % i, "kind": kinds[i], "x_m": 4090.0, "y_m": -400.0 + i * 200.0, "heading_deg": 270.0, "health": health})
		scene.shore_targets = list
		w.apply_scene(scene)
		w._process(0.1)
		if w._targets.size() != kinds.size():
			why = "not every target is there"
		for t: ShoreTarget in w._targets.values():
			if (t._fire != null) != (health < 0.55):
				why = "%s burns wrongly at %.1f" % [t.kind, health]
			if t._body.mesh != ShoreTarget.model(t.kind, health <= 0.0):
				why = "%s does not look her state at %.1f" % [t.kind, health]
	w.play_event({"type": "shore_explosion", "request": "Q0", "bearing_deg": 90.0, "range_m": 1490.0})
	w.play_event({"type": "shore_shell", "request": "Q1", "bearing_deg": 95.0, "range_m": 1500.0, "hit": true})
	w.play_event({"type": "shore_shell", "request": "gone", "bearing_deg": 95.0, "range_m": 700.0, "hit": false})
	w.play_event({"type": "sighting", "kind": "flare", "red": true, "bearing_deg": 20.0, "range_m": 900.0})
	w._process(0.1)
	scene.shore_targets = []
	w.apply_scene(scene)
	if not w._targets.is_empty():
		why = "a target stays when the rules drop it"
	w.queue_free()
	return why


func test_a_gun_action_leaves_its_marks() -> String:
	var w: Node = load("res://world/sea_world.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(w)
	var ship := {"id": "c", "ship_id": "coaster", "seen": true, "x_m": 500.0, "y_m": 0.0, "heading_deg": 10.0, "speed_kn": 9.0}
	w.apply_scene({"boat": {"class_id": "t_class", "x_m": 0.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 4.5, "speed_kn": 8.0}, "environment": {"weather": "fair"}, "ships": [ship]})
	w._process(0.1)
	var why := ""
	w.play_event({"type": "gun_fired", "by": "us", "bearing_deg": 90.0})
	for i in 5:
		w.play_event({"type": "gun_hit", "by": "us", "bearing_deg": 90.0, "range_m": 500.0})
	w.play_event({"type": "gun_hit", "by": "enemy", "bearing_deg": 0.0, "range_m": 5.0})
	w._process(0.1)
	var view: ShipView = w._ships["c"]
	if view._hurt.size() != 3:
		why = "she smokes from %d places" % view._hurt.size()
	if view.model._way < 4.0:
		why = "no bow wave at nine knots"
	w.queue_free()
	return why


func test_every_boat_has_guns_that_can_be_worked() -> String:
	for id: String in ["t_class", "s_class", "u_class", "v_class"]:
		var boat := (load("res://assets/boats/%s/exterior.tscn" % id) as PackedScene).instantiate() as ShipModel
		(Engine.get_main_loop() as SceneTree).root.add_child(boat)
		for heavy: bool in [false, true, false]:
			boat.arm(heavy)
			for wanted: Array in [["gun", ["elevate", "elevate/recoil", "elevate/muzzle", "elevate/eye", "elevate/breech", "layer", "trainer", "loader", "wheel_layer", "wheel_trainer"]],
					["gun_aa", ["elevate", "elevate/drum", "elevate/muzzle", "elevate/eye", "elevate/breech", "elevate/grip_l", "elevate/grip_r", "layer", "loader"]]]:
				for path: String in wanted[1]:
					if not (boat.parts[wanted[0]] as Node3D).has_node(path):
						boat.free()
						return "%s: %s has no %s" % [id, wanted[0], path]
			var muzzle := boat.parts.gun_aa.get_node("elevate/muzzle") as Node3D
			if (-muzzle.global_basis.z).z < 0.99:
				boat.free()
				return id + ": the light gun does not rest facing aft"
		boat.free()
	return ""


## The light gun's rounds fly out, and once she holds her fire the last of them is soon gone.
func test_tracer_flies_and_ends() -> String:
	var world := (load("res://world/sea_world.tscn") as PackedScene).instantiate() as SeaWorld
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	var muzzle := Node3D.new()
	world.add_child(muzzle)
	muzzle.position = Vector3(0, 6, 0)
	if not world._light_gun().has("rate_per_min"):
		world.free()
		return "the light gun has no figures"
	world.play_event({"type": "light_gun", "firing": true})
	for i in 60:
		world.tracer.step(0.05, muzzle, {}, Vector2.ZERO, world.ocean, 0.22)
	var flew := not world.tracer.resting()
	world.play_event({"type": "light_gun", "firing": false})
	for i in 400:
		world.tracer.step(0.05, muzzle, {}, Vector2.ZERO, world.ocean, 0.22)
	var ended := world.tracer.resting()
	world.free()
	if not flew:
		return "nothing flew from the light gun"
	return "" if ended else "rounds still in the air twenty seconds after the last was fired"


## Landmarks stand on the ground as drawn, near the boat and far along the coast, face the sea, and no other lighthouse is there to be taken for one.
func test_landmarks_stand_on_the_shore() -> String:
	var w := (load("res://world/sea_world.tscn") as PackedScene).instantiate() as SeaWorld
	(Engine.get_main_loop() as SceneTree).root.add_child(w)
	var why := ""
	w.set_coast(CoastShape.new({"distance_m": 4000.0, "bearing_deg": 90.0, "skerries": 0.15, "fjords": 0.0, "snow_line_m": 5000.0}, 7))
	var marks := [{"key": "a", "kind": "lighthouse", "x": 3375.0, "y": -800.0}, {"key": "b", "kind": "signal_station", "x": 3780.0, "y": -400.0},
		{"key": "c", "kind": "battery", "x": 3920.0, "y": -150.0}, {"key": "d", "kind": "watch_tower", "x": 4370.0, "y": 400.0}]
	for y: float in [0.0, 7000.0]:
		w.apply_scene({"boat": {"x_m": 0.0, "y_m": y, "heading_deg": 0.0, "depth_m": 5.0, "speed_kn": 0.0}, "environment": {"weather": "fair"}, "landmarks": marks})
		for i in 200:
			w._process(0.02)
			OS.delay_msec(10)
			if w.coast._job < 0 and i > 2:
				break
		if w._targets.size() != marks.size():
			why = "%d landmarks drawn of %d" % [w._targets.size(), marks.size()]
		for t: ShoreTarget in w._targets.values():
			var land := w.coast._shape.height(t.x, -t.z)
			if t.position.y < 3.0 or absf(t.position.y - land) > 30.0:
				why = "%s stands at %.0f m where the land is %.0f m high" % [t.kind, t.position.y, land]
			if (-t.global_basis.x).x > -0.99:
				why = "%s does not face the sea" % t.kind
			if y == 0.0 and not is_equal_approx(t.position.y, w.coast.ground(t.x, -t.z)):
				why = "%s is off the ground close to" % t.kind
	# The battery's shots show, and only those fired since we came.
	w.apply_scene({"boat": {"x_m": 0.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 5.0, "speed_kn": 0.0}, "environment": {"weather": "fair"}, "landmarks": marks})
	w._process(0.02)
	var before := w.fx.get_child_count()
	w.apply_scene({"boat": {"x_m": 0.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 5.0, "speed_kn": 0.0}, "environment": {"weather": "fair"}, "landmarks": marks.map(func(m: Dictionary) -> Dictionary: return m.merged({"gun_flash_s": 12.0 if m.kind == "battery" else -99.0}))})
	if w.fx.get_child_count() <= before:
		why = "the battery fires without a flash"
	w.free()
	return why
