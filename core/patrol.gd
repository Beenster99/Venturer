extends Node3D
## Assembles one patrol from each area's scene. The boat interior sits still at the origin.
## The sea is a separate World3D inside SeaView, shown through the periscope.

@onready var sea_view: SubViewport = $SeaView
var interior: Node3D
var sea: Node3D
var stations: Node
var crew: Node


func _ready() -> void:
	interior = Scenes.instance(Game.interior_path()) as Node3D
	if interior == null:
		interior = _stand_in()
	interior.name = "Interior"
	add_child(interior)
	sea = Scenes.instance(Scenes.SEA_WORLD) as Node3D
	if sea:
		sea.name = "Sea"
		sea_view.add_child(sea)
	stations = _add(Scenes.STATIONS, "Stations")
	crew = _add(Scenes.CREW, "Crew")
	_add(Scenes.BOAT_SOUND, "BoatSound")
	_spare_the_graphics_card()
	Net.snapshot_changed.connect(_on_snapshot)
	Net.sim_event.connect(_on_event)


## Anything marked as moving makes the baked room light redraw itself every frame, which cost more than the
## rest of the picture put together. Moving things still receive that light; they just no longer add to it.
func _spare_the_graphics_card() -> void:
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if mesh.gi_mode == GeometryInstance3D.GI_MODE_DYNAMIC:
			mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


func _add(path: String, node_name: String) -> Node:
	var node := Scenes.instance(path)
	if node:
		node.name = node_name
		add_child(node)
	return node


func _on_snapshot() -> void:
	if sea and not Net.scene.is_empty():
		sea.apply_scene(Net.scene)


func _on_event(event: Dictionary) -> void:
	if sea:
		sea.play_event(event)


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
