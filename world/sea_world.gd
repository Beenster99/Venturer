class_name SeaWorld
extends Node3D
## Everything outside the boat. Draws what the sim says is there and never decides anything.
## The boat stays at the origin; north is -Z.

var sky := SkySim.new()
var ocean := Ocean.new()
var environment := WorldEnvironment.new()
var camera := Camera3D.new()

var _origin_x := 0.0   # the boat's true place: x east, z south
var _origin_z := 0.0
var _eye := {"bearing": 0.0, "elevation": 0.0, "height": 6.0, "fov": 40.0}


func _ready() -> void:
	var quality := _setting("graphics/water", "high")
	add_child(environment)
	add_child(sky)
	sky.setup(quality)
	environment.environment = sky.env
	add_child(ocean)
	ocean.setup(quality, 1)
	add_child(camera)
	camera.near = 0.08
	camera.far = 60000.0
	camera.current = true
	_apply_sea({})


static func _setting(key: String, fallback: String) -> String:
	var s := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Settings")
	if s:
		var v: Variant = s.call("get_value", key)
		if v is String:
			return v
	return fallback


func set_eye(bearing_deg: float, elevation_deg: float, height_m: float, fov_deg: float) -> void:
	_eye = {"bearing": bearing_deg, "elevation": elevation_deg, "height": height_m, "fov": fov_deg}


func _process(delta: float) -> void:
	camera.position = Vector3(0, _eye.height, 0)
	camera.rotation = Vector3(deg_to_rad(_eye.elevation), -deg_to_rad(_eye.bearing), 0)
	camera.fov = _eye.fov
	sky.step(delta)
	ocean.step(delta, _origin_x, _origin_z, camera)


const HEIGHTS := [0.03, 0.12, 0.45, 0.95, 1.9, 3.2, 5.0]

func _apply_sea(e: Dictionary) -> void:
	var state: float = clampf(e.get("sea_state", 3.0), 0.0, 6.0)
	var i := mini(int(state), 5)
	var h: float = lerpf(HEIGHTS[i], HEIGHTS[i + 1], state - i)
	var wind_kn: float = e.get("wind_kn", 12.0)
	var wind_deg: float = e.get("wind_deg", 300.0)
	var to := deg_to_rad(wind_deg + 180.0)
	var dir := Vector2(sin(to), -cos(to))
	ocean.sim.set_sea(h, dir.angle(), 0.18 + h * 0.18, dir.angle() + 0.7, 7.5 + h * 0.6)
	var wind01 := clampf(wind_kn / 45.0, 0.0, 1.0)
	var rs := RenderingServer
	var l := ocean.sim.patch_len
	rs.global_shader_parameter_set("sea_patch", Vector4(l.x, l.y, l.z, h))
	rs.global_shader_parameter_set("sea_origin_b", Vector4(fposmod(_origin_x, l.z * 34.0), fposmod(_origin_z, l.z * 34.0), dir.x, dir.y))
	rs.global_shader_parameter_set("sea_state", Vector4(smoothstep(8.0, 26.0, wind_kn) + smoothstep(26.0, 45.0, wind_kn) * 0.7, wind01, 0.0007 + wind_kn * 0.00042, _eye.height))
	rs.global_shader_parameter_set("sea_deep", Vector4(0.0035, 0.016, 0.030, 0.045))
	ocean.sim.choppiness = 1.2
	sky.state.wind_kn = wind_kn
	sky.state.wind_deg = wind_deg
