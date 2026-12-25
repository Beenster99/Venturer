extends Node
## What the heaviest moments of the game cost to draw, at each quality. On software Vulkan only the ratios mean anything.
## godot --path . --resolution 640x360 res://world/tests/cost_worst.tscn -- low,medium,high,ultra convoy,shore,night,room,fire [parts]
## Runs against older versions of the game too, so that they can be compared.

const SHIPS := ["ankara", "ore_steamer", "orsa", "ankara", "hermes", "ore_steamer", "trawler", "ankara", "m35", "ore_steamer", "gabbiano", "ankara", "ore_steamer", "orsa", "trawler", "ankara", "z_1936a", "ore_steamer"]

var _view: RID
var _rooms: Node3D
var _damage: Node3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_view = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_view, true)
	var settings := get_node("/root/Settings")
	for q: String in args[0].split(","):
		settings.call("set_value", "graphics/preset", q)
		for s: String in args[1].split(","):
			var w: Node = await _open(s)
			seed(1)
			for i in 22:                                     # smoke needs time to rise
				Engine.time_scale = 7.0
				await RenderingServer.frame_post_draw
			Engine.time_scale = 1.0
			await _report(q, s, "")
			if args.size() > 2:
				await _take_apart(q, s, w)
			w.queue_free()
			for i in 3:
				await get_tree().process_frame
	get_tree().quit()


func _open(s: String) -> Node:
	if s in ["room", "fire"]:
		return await _room(s == "fire")
	var w: Node = load("res://world/sea_world.tscn").instantiate()
	add_child(w)
	var scene := {"boat": {"class_id": "t_class", "x_m": 0.0, "y_m": 0.0, "heading_deg": 40.0, "depth_m": 4.5, "speed_kn": 9.0}, "ships": [], "torpedoes": [], "charges": [],
		"environment": {"visibility_m": 24000.0, "sea_state": 2.5, "wind_kn": 13.0, "wind_deg": 300.0, "cloud": 0.4, "weather": "fair", "moon": 0.6, "latitude": 36.0}, "sun_elevation_deg": 35.0, "sun_azimuth_deg": 210.0}
	var ship := {"seen": true, "smoke": 0.7, "speed_kn": 9.0, "heading_deg": 350.0, "depth_m": 0.0, "roll_deg": 0.0, "pitch_deg": 0.0, "list_deg": 0.0, "sinking": 0.0, "sunk": false, "burning": false}
	var bearing := 60.0
	var fov := 60.0
	match s:
		"convoy":
			scene.environment.merge({"sea_state": 5.5, "wind_kn": 34.0, "cloud": 0.75, "weather": "gale"}, true)
			for i in 18:
				var at := Vector2(2000.0, 0).rotated(deg_to_rad(30.0)) + Vector2(-(i / 6) * 330.0, (i % 6 - 2.5) * 420.0).rotated(deg_to_rad(-20.0))
				scene.ships.append(ship.merged({"id": "s%d" % i, "ship_id": SHIPS[i], "x_m": at.x, "y_m": at.y}, true))
		"shore", "landmarks":
			bearing = 95.0
			scene.boat.x_m = 2700.0
			if s == "landmarks":
				scene.landmarks = [{"key": "a", "kind": "lighthouse", "x": 3375.0, "y": -250.0}, {"key": "b", "kind": "signal_station", "x": 3780.0, "y": -400.0},
					{"key": "c", "kind": "battery", "x": 3920.0, "y": -150.0}, {"key": "d", "kind": "watch_tower", "x": 4370.0, "y": 400.0}]
		"night":
			scene.environment.merge({"sea_state": 4.0, "wind_kn": 24.0, "cloud": 0.95, "weather": "rain", "visibility_m": 7000.0}, true)
			scene.sun_elevation_deg = -25.0
			scene.ships.append(ship.merged({"id": "a", "ship_id": "ankara", "x_m": 520.0, "y_m": 300.0, "burning": true, "sinking": 0.3, "list_deg": 9.0}, true))
			scene.ships.append(ship.merged({"id": "b", "ship_id": "orsa", "x_m": 700.0, "y_m": -100.0, "searchlight_deg": 250.0, "speed_kn": 20.0}, true))
	w.apply_scene(scene)
	if s in ["shore", "landmarks"] and w.has_method("set_coast"):
		w.set_coast(CoastShape.new({"distance_m": 4000.0, "bearing_deg": 90.0, "skerries": 0.15, "fjords": 0.35, "snow_line_m": 250.0}, 7))
	w.set_view("eye")
	w.set_eye(bearing, 0.0, 9.0, fov)      # clear of the bridge plating
	w.sky.refresh()
	w._process(0.01)
	w.bed.finish(w.camera.position)
	for i in 30:                                             # a wake behind every ship
		for b: Dictionary in [scene.boat] + scene.ships:
			b.x_m += sin(deg_to_rad(b.heading_deg)) * b.speed_kn * 0.5144
			b.y_m += cos(deg_to_rad(b.heading_deg)) * b.speed_kn * 0.5144
		w.apply_scene(scene)
		w._process(1.0)
	return w


func _room(at_fire: bool) -> Node:
	var all := Node3D.new()
	add_child(all)
	var boat: Node3D = load("res://assets/boats/t_class/interior.tscn").instantiate()
	all.add_child(boat)
	boat.set_lighting("white", true)
	var cam := Camera3D.new()
	cam.near = 0.03
	cam.fov = 75.0
	all.add_child(cam)
	cam.make_current()
	var from := Vector3(0.3, 1.6, -4.0)
	var to := Vector3(0, 1.2, 4.0)
	for c: Dictionary in boat.get_node("Rooms").compartments:
		if c.name == "control_room":
			from = Vector3(0.25, float(c.get("floor", 0.0)) + 1.62, float(c.z) - 0.8)
			to = from + Vector3(-0.15, -0.35, -4.0)
	cam.position = from
	cam.look_at(to)
	if ResourceLoader.exists("res://assets/damage/damage_view.tscn"):
		_damage = load("res://assets/damage/damage_view.tscn").instantiate()
		all.add_child(_damage)
		_damage.setup(boat)
		_damage.show_damage({"compartments": [{"id": "control_room", "water": 0.0 if at_fire else 0.35, "leak_tps": 0.0 if at_fire else 0.5, "fire": 0.6, "smoke": 0.6, "power": 1.0}], "doors": {}}, {"pitch_deg": 2.0, "roll_deg": 1.0}, true)
	if at_fire:                                              # the first place in the control room that burns
		cam.look_at_from_position(Vector3(0.1, from.y, 3.3), Vector3(1.31, 0.25, 0.70))
	return all


func _report(q: String, s: String, part: String) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	var sum := 0.0
	var best := INF
	var start := Time.get_ticks_usec()
	for i in 4:
		await RenderingServer.frame_post_draw
		var t := RenderingServer.viewport_get_measured_render_time_gpu(_view)
		sum += t / 4.0
		best = minf(best, t)
	var whole := (Time.get_ticks_usec() - start) / 4000.0
	var bits := 0
	var emitters := 0
	for p: GPUParticles3D in get_tree().root.find_children("*", "GPUParticles3D", true, false):
		if p.is_visible_in_tree() and p.emitting:
			bits += int(p.amount * p.amount_ratio)
			emitters += 1
	var seen := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
	var dark := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	var tris := RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME
	var calls := RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
	print("COST %s,%s,%s,%.0f,%.0f,%.0f,%d,%d,%d,%d,%d,%d" % [q, s, part, whole, sum, best, RenderingServer.viewport_get_render_info(_view, seen, tris), RenderingServer.viewport_get_render_info(_view, seen, calls),
		RenderingServer.viewport_get_render_info(_view, dark, tris), RenderingServer.viewport_get_render_info(_view, dark, calls), bits, emitters])


## Turns parts off one after another; what the time falls by is what that part cost.
func _take_apart(q: String, s: String, w: Node) -> void:
	for p: GPUParticles3D in get_tree().root.find_children("*", "GPUParticles3D", true, false):
		p.visible = false
	await _report(q, s, "-particles")
	if s in ["room", "fire"]:
		if _damage:
			# By the name of what draws it: water, flames, jets, drips, smoke
			var by := {}
			for n: VisualInstance3D in _damage.find_children("*", "VisualInstance3D", true, false):
				var m: Material = n.material_override if n is GeometryInstance3D else null
				var name_of: String = m.shader.resource_path.get_file() if m is ShaderMaterial and m.shader else n.get_class()
				by.get_or_add(name_of, []).append(n)
			for name_of: String in by:
				for n: VisualInstance3D in by[name_of]:
					n.layers = 0
				await _report(q, s, "-" + name_of)
			_damage.visible = false
			await _report(q, s, "-damage")
		return
	w.process_mode = Node.PROCESS_MODE_DISABLED
	await _report(q, s, "-simulating")
	if "coast" in w and w.coast:
		for n: Node3D in w.coast.find_children("*", "MultiMeshInstance3D", true, false):
			n.visible = false
		await _report(q, s, "-trees")
		w.coast.visible = false
		await _report(q, s, "-coast")
	for v: Node3D in w._ships.values():
		v.hide()
		if "trail" in v:
			v.trail.visible = false
	await _report(q, s, "-ships")
	w.ocean.visible = false
	await _report(q, s, "-water")
	w.sky.env.background_mode = Environment.BG_COLOR
	await _report(q, s, "-sky")
