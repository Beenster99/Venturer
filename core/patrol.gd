extends Node3D
## Assembles one patrol from each area's scene. The boat interior sits still at the origin.
## The sea is a separate World3D inside SeaView, shown through the periscope.

@onready var sea_view: SubViewport = $SeaView
var interior: Node3D
var sea: Node3D
var stations: Node
var crew: Node
var hud: Node


func _ready() -> void:
	var boat: Dictionary = Data.boats[Game.session.boat]
	interior = Scenes.instance(boat.interior_scene) as Node3D
	if interior == null:
		interior = _stand_in()
	interior.name = "Interior"
	add_child(interior)
	sea = Scenes.instance(Scenes.SEA_WORLD) as Node3D
	if sea:
		sea_view.add_child(sea)
	Settings.apply_viewport(sea_view)
	stations = _add(Scenes.STATIONS)
	crew = _add(Scenes.CREW)
	_add(Scenes.BOAT_SOUND)
	hud = _add(Scenes.HUD)
	_add(Scenes.HINTS)
	Events.view_updated.connect(_on_view)
	Events.sim_event.connect(_on_event)
	Events.handbook_requested.connect(func(_page: String) -> void: Game.open_overlay(&"handbook"))


func _add(path: String) -> Node:
	var node := Scenes.instance(path)
	if node:
		add_child(node)
	return node


func _on_view(view: Dictionary) -> void:
	if sea and sea.has_method("apply_view"):
		sea.apply_view(view)


func _on_event(event: Dictionary) -> void:
	if event.type == "patrol_ended":
		await get_tree().create_timer(4.0).timeout
		if Game.state == &"PATROL":
			Game.end_patrol()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		Events.menu_requested.emit(&"pause")
	elif event.is_action_pressed("handbook"):
		Events.handbook_requested.emit("")
	elif event.is_action_pressed("time_faster"):
		Sim.order("time.request", {"scale": Sim.next_scale(1)})
	elif event.is_action_pressed("time_slower"):
		Sim.order("time.request", {"scale": Sim.next_scale(-1)})


func _stand_in() -> Node3D:
	var root := Node3D.new()
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 0.1, 8)
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = box.size
	mesh.mesh = plane
	body.add_child(mesh)
	root.add_child(body)
	var lamp := OmniLight3D.new()
	lamp.position.y = 2.0
	root.add_child(lamp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.6, 2)
	root.add_child(cam)
	return root
