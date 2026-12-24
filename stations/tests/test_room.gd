extends Node3D
## A plain room that follows the boat-art rules, holding one of every control. For tests only.

const GAUGES := {"boat.depth_m": [0.0, 120.0], "boat.heading_deg": [0.0, 360.0], "systems.battery": [0.0, 1.0], "clock.hour": [0.0, 12.0]}


func _init() -> void:
	name = "Interior"
	_box(Vector3(4.4, 0.1, 9.0), Vector3(0, -0.05, 0), 0.25)
	_box(Vector3(4.4, 0.1, 9.0), Vector3(0, 2.3, 0), 0.4)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.1, 2.4, 9.0), Vector3(side * 2.2, 1.15, 0), 0.45)
		_box(Vector3(4.4, 2.4, 0.1), Vector3(0, 1.15, side * 4.5), 0.45)
	_box(Vector3(1.0, 0.2, 0.3), Vector3(0, 0.1, 3.0), 0.3)  # a sill to step over
	var elsewhere := ["battery_group", "battery_vent", "induction", "main_breaker", "hand_steering", "steering_change",
		"after_planes_hand", "reload_tackle", "klaxon_bridge", "signal_lamp", "deck_gun", "light_gun", "deck_gun_load", "light_gun_load"]  # tried in the whole boat
	var ids := ControlTable.ALL.keys().filter(func(id: String) -> bool: return id not in elsewhere) + ["tube_1", "tube_2", "pump_control_room"]
	for i in ids.size():
		var side := -1.0 if i % 2 == 0 else 1.0
		var at := Vector3(side * 2.05, 1.1 + 0.45 * (i / 2 % 2), -4.0 + 0.4 * (i / 2))
		_control(ids[i], Transform3D(Basis(Vector3.UP, side * -PI / 2.0), at))
	var n := 0
	for path: String in GAUGES:
		var needle := _part(Vector3(0.012, 0.16, 0.01), Color.ORANGE_RED)
		needle.position = Vector3(-0.6 + n * 0.4, 1.7, -4.4)
		needle.set_meta("gauge", path)
		needle.set_meta("axis", Vector3.BACK)
		needle.set_meta("min_deg", 0.0)
		needle.set_meta("max_deg", -360.0)
		needle.set_meta("min_value", GAUGES[path][0])
		needle.set_meta("max_value", GAUGES[path][1])
		add_child(needle)
		n += 1
	var spots := {"Stn_helm": Vector3(-1, 0, -3), "Stn_hydrophone": Vector3(1, 0, -2), "Stn_fruit_machine": Vector3(1, 0, 1),
		"Stn_ballast": Vector3(-1, 0, 1), "Spawn_1": Vector3(0, 0.02, 2), "Spawn_2": Vector3(0.5, 0.02, 1), "Spawn_3": Vector3(-0.5, 0.02, 1),
		"Crew_1": Vector3(-1.3, 0, 2.6)}
	for spot: String in spots:
		var marker := Marker3D.new()
		marker.name = spot
		marker.position = spots[spot]
		if spot.begins_with("Stn_"):
			marker.rotation.y = PI / 2.0 if spots[spot].x < 0.0 else -PI / 2.0
		add_child(marker)
	for z: float in [-3.0, 0.0, 3.0]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, 2.1, z)
		lamp.light_color = Color(1.0, 0.85, 0.65)
		lamp.shadow_enabled = true
		add_child(lamp)


func _control(id: String, at: Transform3D) -> void:
	var kind: String = ControlTable.find(id).kind
	var part := _part({"press": Vector3(0.06, 0.06, 0.05), "surface": Vector3(0.3, 0.2, 0.04)}.get(kind, Vector3(0.05, 0.24, 0.04)), Color.from_hsv(hash(id) % 100 / 100.0, 0.5, 0.7))
	part.name = "Ctl_" + id
	part.transform = at
	part.set_meta("control_id", id)
	part.set_meta("title", id)
	part.set_meta("axis", Vector3.FORWARD if kind == "press" else Vector3.BACK)
	if kind == "press":
		part.set_meta("slide_m", 0.02)
	else:
		part.set_meta("min_deg", 60.0)
		part.set_meta("max_deg", -60.0)
	var area := Area3D.new()
	area.collision_layer = 4
	area.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.32, 0.32, 0.12)
	shape.shape = box
	area.add_child(shape)
	part.add_child(area)
	add_child(part)


func _part(size: Vector3, colour: Color) -> Node3D:
	var root := Node3D.new()
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = colour
	box.material = paint
	mesh.mesh = box
	mesh.position.y = size.y * 0.3
	root.add_child(mesh)
	return root


func _box(size: Vector3, at: Vector3, shade: float) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	var mesh := MeshInstance3D.new()
	var look := BoxMesh.new()
	look.size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(shade, shade, shade * 0.95)
	look.material = paint
	mesh.mesh = look
	body.position = at
	body.add_child(shape)
	body.add_child(mesh)
	add_child(body)
