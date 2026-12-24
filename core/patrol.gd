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
	if ResourceLoader.exists(Scenes.DAMAGE):
		var damage := _add(Scenes.DAMAGE, "Damage")
		damage.call("setup", interior)
	_spare_the_graphics_card()
	Net.snapshot_changed.connect(_on_snapshot)
	Net.sim_event.connect(_on_event)


## Anything marked as moving makes the baked room light redraw itself every frame, which cost more than the
## rest of the picture put together. Moving things still receive that light; they just no longer add to it.
func _spare_the_graphics_card() -> void:
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if mesh.gi_mode == GeometryInstance3D.GI_MODE_DYNAMIC:
			mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# With every door open the whole boat is in view, and moving sailors redraw the shadows of every lamp near them.
	# Beyond about nine metres, through a doorway, the shadows are too small to miss.
	for lamp: Light3D in interior.find_children("*", "Light3D", true, false):
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 40.0
		lamp.distance_fade_length = 10.0
		lamp.distance_fade_shadow = 9.0


func _add(path: String, node_name: String) -> Node:
	var node := Scenes.instance(path)
	if node:
		node.name = node_name
		add_child(node)
	return node


func _on_snapshot() -> void:
	if sea and not Net.scene.is_empty():
		sea.apply_scene(Net.scene)
		if interior.has_method("set_daylight"):
			_shine_down_the_hatch(sea.sky.state.sun_elevation_deg)


## Blue before sunrise, warm at low sun, near white at noon.
func _shine_down_the_hatch(sun_deg: float) -> void:
	var warm := Color(0.45, 0.6, 1.0).lerp(Color(1.0, 0.72, 0.48), smoothstep(-6.0, 3.0, sun_deg))
	interior.call("set_daylight", warm.lerp(Color(0.93, 0.96, 1.0), smoothstep(5.0, 30.0, sun_deg)), smoothstep(-8.0, 40.0, sun_deg))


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
