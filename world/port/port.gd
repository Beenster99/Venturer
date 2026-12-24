class_name Port
extends Node3D
## Setting out and coming home: a short film of our own boat leaving or reaching her base. Malta for the Mediterranean,
## Lerwick in Shetland for Norway and for training. Nothing here changes the patrol.
##
##   var port := Port.new()
##   add_child(port)
##   port.finished.connect(...)
##   port.begin(Port.for_theatre("norway"), "t_class", false)
##
## It owns its camera and ends by itself; skip() ends it at once.

signal finished

const LENGTH_S := 27.0
const PLACES := {
	"malta": {"scene": "res://world/harbour/malta.tscn", "latitude": 35.9, "hills": 26.0, "bare": 1.0, "snow": 0.0, "mouth": 8.0, "aim": -34.0,
		"out": {"sun": [17.0, 262.0], "cloud": 0.32, "weather": "fair", "visibility_m": 26000.0, "sea_state": 1.0, "wind_kn": 5.0},
		"home": {"sun": [6.0, 284.0], "cloud": 0.42, "weather": "fair", "visibility_m": 22000.0, "sea_state": 1.0, "wind_kn": 4.0}},
	"lerwick": {"scene": "res://world/harbour/lerwick.tscn", "latitude": 60.2, "hills": 95.0, "bare": 0.0, "snow": 0.55, "mouth": -14.0, "aim": 1.0,
		"out": {"sun": [7.0, 236.0], "cloud": 0.62, "weather": "fair", "visibility_m": 16000.0, "sea_state": 1.5, "wind_kn": 9.0},
		"home": {"sun": [6.0, 250.0], "cloud": 0.7, "weather": "light snow", "visibility_m": 9000.0, "sea_state": 1.5, "wind_kn": 7.0}}}

var sea: SeaWorld
var _land := Node3D.new()
var _time := 0.0
var _next := 0.0
var _home := false
var _over := false
var _sway := 1.0
var _aim := 0.0
var _class := "t_class"
var _scene: Dictionary = {}
var _moored: Array[Node3D] = []


static func for_theatre(theatre: String) -> String:
	return "malta" if theatre == "mediterranean" else "lerwick"


func begin(place: String, class_id: String, coming_home: bool) -> void:
	process_priority = 5          # after the sea has moved the boat
	_class = class_id
	_home = coming_home
	var p: Dictionary = PLACES.get(place, PLACES.malta)
	_aim = p.aim
	var w: Dictionary = p.home if coming_home else p.out
	sea = (load("res://world/sea_world.tscn") as PackedScene).instantiate()
	add_child(sea)
	sea.set_view("free")
	_scene = {"environment": {"latitude": p.latitude, "visibility_m": w.visibility_m, "sea_state": w.sea_state, "wind_deg": 250.0, "wind_kn": w.wind_kn, "moon": 0.4, "cloud": w.cloud, "weather": w.weather},
		"ships": [], "sun_elevation_deg": w.sun[0], "sun_azimuth_deg": w.sun[1]}
	_report()
	sea.sky.refresh()
	add_child(_land)
	_land.add_child((load(p.scene) as PackedScene).instantiate())
	_land.add_child(_shore(p))
	if place == "lerwick":
		_moor("trawler", Vector3(9.9, 0, -72.0), 0.0)
		_moor("trawler", Vector3(-62.0, 0, -120.0), 34.0)
	var settings := get_node_or_null("/root/Settings")
	if settings:
		_sway = float(settings.call("get_value", "accessibility/camera_motion"))
	_process(0.0)


func skip() -> void:
	if not _over:
		_over = true
		finished.emit()


## For pictures: jump to a moment.
func show_at(seconds: float) -> void:
	_time = seconds
	_next = 0.0
	_process(0.0)


## How far along the fairway she is (metres past her berth) and how fast she goes (metres a second).
func _way(t: float) -> Vector2:
	const TOP := 2.6
	const RISE := 14.0
	var u := LENGTH_S - t if _home else t
	u = maxf(u - 1.5, 0.0)
	var run := TOP * (u - RISE * 0.5) if u > RISE else TOP * u * u / (2.0 * RISE)
	return Vector2(-run if _home else run, TOP * minf(u / RISE, 1.0))


func _report() -> void:
	var way := _way(_time)
	_scene.boat = {"class_id": _class, "x_m": 0.0, "y_m": way.x, "heading_deg": 0.0, "depth_m": _draught(), "speed_kn": way.y / 0.5144}
	sea.apply_scene(_scene)


func _draught() -> float:
	var spec := SimData.boat(_class) if ResourceLoader.exists("res://data/boats/%s.json" % _class) or FileAccess.file_exists("res://data/boats/%s.json" % _class) else {}
	return float(spec.get("draught_m", 4.5))


func _process(delta: float) -> void:
	if sea == null:
		return
	_time += delta
	_next -= delta
	if _next <= 0.0:
		_next = 0.1
		_report()
	var boat := -sea._origin_z
	_land.position = Vector3(0, 0, boat)
	for m in _moored:
		m.position.y = 0.05 * sin(_time * 0.7 + m.position.z)
		m.rotation.z = 0.012 * sin(_time * 0.5 + m.position.x)
	_look(boat)
	if _time >= LENGTH_S:
		skip()


## Three shots. Places are given from the berth, x to starboard (the quay side) and z towards the stern.
func _look(boat: float) -> void:
	var cam := sea.camera
	var third := LENGTH_S / 3.0
	var shot := mini(int(_time / third), 2)
	var f := (_time - shot * third) / third
	var hand := Vector3(sin(_time * 0.9) * 0.05, sin(_time * 1.3) * 0.04, 0) * _sway
	var from: Vector3
	var at: Vector3
	var fov := 42.0
	if _home:
		shot = [2, 0, 1][shot]
	match shot:
		0:      # low on the water off her port bow, the buildings behind
			from = Vector3(-31.0 + f * 5.0, 3.0, -62.0 + f * 4.0)
			at = Vector3(3.0, 5.0, -4.0 - boat * 0.5)
		1:      # from the quay, with the hands who came to see her
			from = Vector3(12.6, 4.6, 26.0 - f * 2.0)
			at = Vector3(-3.0, 3.6, -18.0 - boat * 0.75)
			fov = 50.0
		2:      # high astern, the way to the open sea before her, or behind her on the way in
			from = Vector3(-13.0 - f * 3.0, 11.0 + f * 5.0, 66.0 - boat)
			at = Vector3(_aim, 4.0, -60.0 - boat)
			fov = 48.0
	cam.position = from + hand + Vector3(0, 0, boat)
	cam.look_at(at + hand * 2.0 + Vector3(0, 0, boat))
	cam.fov = fov


func _moor(id: String, at: Vector3, heading: float) -> void:
	var m: ShipModel = (load("res://assets/ships/%s.tscn" % id) as PackedScene).instantiate()
	m.position = at
	m.rotation.y = -deg_to_rad(heading)
	_land.add_child(m)
	_moored.append(m)


## Low hills round the anchorage, open where the boat goes out to sea.
func _shore(p: Dictionary) -> MeshInstance3D:
	var noise := FastNoiseLite.new()
	noise.seed = 31
	noise.frequency = 1.0 / 700.0
	noise.fractal_octaves = 6
	const ROWS := 12
	const COLS := 300
	var tall: float = p.hills
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in ROWS:
		for c in COLS:
			var a := TAU * c / (COLS - 1.0)
			var f := r / (ROWS - 1.0)
			var d := lerpf(620.0, 2300.0, f * f * 0.6 + f * 0.4) + 130.0 * sin(a * 3.0 + 1.0) + 60.0 * sin(a * 8.0)
			var at := Vector3(sin(a) * d, 0, -cos(a) * d)
			var open := smoothstep(0.10, 0.34, absf(angle_difference(a, deg_to_rad(p.mouth))))
			at.y = lerpf(-6.0, 1.5 + smoothstep(0.0, 0.7, f) * tall * (1.0 + 1.6 * noise.get_noise_2d(at.x, at.z)), open) if r > 0 else -4.0
			st.add_vertex(at)
	for r in ROWS - 1:
		for c in COLS - 1:
			var i := r * COLS + c
			for k: int in [i, i + COLS, i + 1, i + 1, i + COLS, i + COLS + 1]:
				st.add_index(k)
	st.generate_normals()
	var land := MeshInstance3D.new()
	land.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://world/harbour/land.gdshader")
	m.set_shader_parameter("noise_tex", load("res://world/sky/cloud_shape.res"))
	m.set_shader_parameter("bare", p.bare)
	m.set_shader_parameter("snow", p.snow)
	land.material_override = m
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return land
