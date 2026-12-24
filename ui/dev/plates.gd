extends Node
## Developer tool: photographs each ship model for the handbook's recognition pages.
##   godot --path . --resolution 640x360 res://ui/dev/plates.tscn        (needs a display; writes help/plates/; add -- and names for only those)
## A plate holds ink in its alpha: a black side view on top, and the ship from the bow below it.

const WIDTH := 1600
const BOW := 960
const SEA := Color(1, 0, 1)      ## Painted on the water, then cut out, so hulls end at the waterline


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://help/plates")
	var only := OS.get_cmdline_user_args()      # Name some to photograph just those
	for file in DirAccess.get_files_at("res://assets/ships"):
		if file.ends_with(".tscn") and (only.is_empty() or file.get_basename() in only):
			await _plate(file.get_basename())
	for id in Library.data_ids("boats"):
		if ResourceLoader.exists("res://assets/boats/%s/exterior.tscn" % id) and (only.is_empty() or id in only):
			await _plate(id, "boats")
	get_tree().quit()


func _plate(id: String, kind := "ships") -> void:
	var spec := Library.data(kind, id)
	if spec.is_empty():
		return
	var scene: PackedScene = load("res://assets/ships/%s.tscn" % id if kind == "ships" else "res://assets/boats/%s/exterior.tscn" % id)
	var ship := scene.instantiate() as Node3D
	# Some lengths in the data are between perpendiculars, and the hull runs on beyond them
	var length := maxf(spec.length_m, _long(ship)) if kind == "ships" else float(spec.length_m)
	# Metres across the picture, and from the water to a little above the masts
	var across := length * HandbookFigure.PLATE_MARGIN
	var up: float = spec.mast_height_m * 1.32 if kind == "ships" else HandbookFigure.PLATE_TOP_M
	# Our own boats are shown whole, down to the keel
	var down: float = HandbookFigure.PLATE_KEEL_M if kind == "boats" else 0.0
	var tall := int(WIDTH * (up + down) / across)
	var side := await _photo(ship, Vector2i(WIDTH, tall), func(camera: Camera3D) -> void:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		camera.size = across
		camera.look_at_from_position(Vector3(length, (up - down) * 0.5, 0), Vector3(0, (up - down) * 0.5, 0)))
	ship = scene.instantiate() as Node3D
	var bow := await _photo(ship, Vector2i(WIDTH, BOW), func(camera: Camera3D) -> void:
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		camera.fov = 15.5 * maxf(1.0, spec.mast_height_m / length / 0.38)      # Small craft have tall masts for their length
		camera.look_at_from_position(Vector3(length * 1.9, length * 0.30, -length * 2.7), Vector3(0, maxf(length * 0.075, spec.mast_height_m * 0.4 if kind == "ships" and spec.mast_height_m > length * 0.38 else 0.0), 0)))
	for y in BOW:
		for x in WIDTH:
			var c := bow.get_pixel(x, y)
			var water := c.g < 0.62 * minf(c.r, c.b)
			bow.set_pixel(x, y, Color(1, 1, 1, 0.0 if water else c.a * clampf(1.08 - c.get_luminance() * 1.05, 0.06, 1.0)))
	var used := bow.get_used_rect()
	var plate := Image.create(WIDTH, tall + 50 + used.size.y, false, Image.FORMAT_RGBA8)
	for y in tall:
		for x in WIDTH:
			plate.set_pixel(x, y, Color(1, 1, 1, side.get_pixel(x, y).a))
	plate.fill_rect(Rect2i(0, tall, WIDTH, 2), Color(1, 1, 1, 0.8))
	plate.blit_rect(bow, used, Vector2i((WIDTH - used.size.x) / 2, tall + 50))
	plate.save_png("res://help/plates/%s.png" % id)
	print("plate ", id)


## The length of a model from stem to stern, in metres.
func _long(ship: Node3D) -> float:
	add_child(ship)
	var reach := 0.0
	for mesh: MeshInstance3D in ship.find_children("*", "MeshInstance3D", true, false):
		var box := mesh.global_transform * mesh.get_aabb()
		reach = maxf(reach, maxf(-box.position.z, box.end.z))
	remove_child(ship)
	return reach * 2.0


func _photo(ship: Node3D, size: Vector2i, aim: Callable) -> Image:
	var view := SubViewport.new()
	view.size = size
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	view.add_child(ship)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.55
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 100, 0)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	view.add_child(sun)
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	# From the far end of the ship towards the camera, so it stays below the rigging in the picture
	plane.size = Vector2(500, 300)
	plane.center_offset = Vector3(0, 0, 105)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = SEA
	plane.material = paint
	water.mesh = plane
	water.visible = size.y == BOW
	water.rotation.y = atan2(1.9, -2.7)
	view.add_child(water)
	var camera := Camera3D.new()
	camera.far = 3000.0
	view.add_child(camera)
	aim.call(camera)
	camera.current = true
	for i in 6:
		await RenderingServer.frame_post_draw
	var out := view.get_texture().get_image()
	out.convert(Image.FORMAT_RGBA8)
	view.queue_free()
	return out
