class_name GraphicsCheck
extends Screen
## Measures this computer by drawing a lit scene at each preset, best first, and keeps the first one
## that holds 60 frames a second.

const SECONDS := 2.5
const ORDER := ["ultra", "high", "medium", "low"]

var _text: Label
var _view: SubViewport
var _done := false


func _init() -> void:
	super()
	hints = []


func build() -> void:
	var holder := SubViewportContainer.new()
	holder.stretch = true
	add_child(Kit.full_rect(holder))
	_view = SubViewport.new()
	_view.own_world_3d = true
	holder.add_child(_view)
	_fill_scene()
	add_child(wash(0.7))
	var col := Kit.column(12)
	col.position = Vector2(134, 190)
	col.custom_minimum_size.x = 760
	col.add_child(Kit.label("Checking this computer", "Display"))
	_text = Kit.label("", "", true)
	col.add_child(_text)
	add_child(col)
	_measure.call_deferred()


func _measure() -> void:
	var vsync := DisplayServer.window_get_vsync_mode()
	var limit := Engine.max_fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var chosen := "low"
	var speed := 0.0
	for id: String in ORDER:
		Settings.set_value("graphics/preset", id)
		Settings.apply_viewport(_view)
		_text.text = "Trying %s quality." % id
		await get_tree().create_timer(0.7, true, false, true).timeout
		if not is_inside_tree():
			return
		var frames := 0
		var from := Time.get_ticks_usec()
		while Time.get_ticks_usec() - from < SECONDS * 1000000.0:
			await get_tree().process_frame
			if not is_inside_tree():
				return
			frames += 1
		speed = frames * 1000000.0 / (Time.get_ticks_usec() - from)
		# The test scene is lighter than a full control room, so ask for headroom.
		if speed >= 95.0:
			chosen = id
			break
	Settings.set_value("graphics/preset", chosen)
	DisplayServer.window_set_vsync_mode(vsync)
	Engine.max_fps = limit
	_done = true
	_text.text = "%s quality suits this computer. You can change any part of it on the Graphics page." % chosen.capitalize()
	set_hints([["ui_cancel", "Back to settings"]])
	UI.sound("stamp")


func on_back() -> bool:
	return not _done


func _fill_scene() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("05080a")
	env.ssao_enabled = true
	env.ssil_enabled = true
	env.ssr_enabled = true
	env.glow_enabled = true
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.03
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var world := WorldEnvironment.new()
	world.environment = env
	_view.add_child(world)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("5c6a62")
	steel.metallic = 0.7
	steel.roughness = 0.35
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("b98d43")
	brass.metallic = 1.0
	brass.roughness = 0.25
	var pipe := CylinderMesh.new()
	pipe.top_radius = 0.07
	pipe.bottom_radius = 0.07
	pipe.height = 14.0
	pipe.radial_segments = 48
	var ring := TorusMesh.new()
	ring.inner_radius = 0.10
	ring.outer_radius = 0.24
	ring.rings = 48
	ring.ring_segments = 24
	for i in 90:
		var angle := TAU * i / 45.0
		var body := MeshInstance3D.new()
		body.mesh = pipe if i % 2 == 0 else ring
		body.material_override = steel if i % 2 == 0 else brass
		body.position = Vector3(cos(angle) * 1.7, sin(angle) * 1.7, -2.0 - (i % 9) * 1.1)
		body.rotation = Vector3(PI * 0.5, 0, 0)
		_view.add_child(body)
	for i in 8:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0.9 if i % 2 == 0 else -0.9, 1.0, -1.0 - i * 1.4)
		lamp.light_color = Color("ffd3a0")
		lamp.light_energy = 1.6
		lamp.omni_range = 4.5
		lamp.shadow_enabled = true
		_view.add_child(lamp)
	var camera := Camera3D.new()
	camera.fov = 75
	_view.add_child(camera)
	create_tween().set_loops().tween_property(camera, "rotation:z", TAU, 30.0).from(0.0)
