extends Node
## Films the shots of the teaser, one numbered picture for each frame at 24 a second. tools/teaser/README.md says how.
## args: folder shot,shot,... [--size=3840x1608]    Add --stills to keep only one picture in twelve, for a quick look.

const FPS := 24.0
const KN := 0.5144

## length in seconds, where the sun stands, the weather, and the run-in before the first picture.
const DUSK := {"latitude": 35.0, "visibility_m": 24000.0, "sea_state": 2.6, "wind_deg": 300.0, "wind_kn": 13.0, "moon": 0.4, "cloud": 0.42, "weather": "fair"}
const DAY := {"latitude": 35.0, "visibility_m": 26000.0, "sea_state": 2.2, "wind_deg": 300.0, "wind_kn": 11.0, "moon": 0.4, "cloud": 0.35, "weather": "fair"}
const SNOW := {"latitude": 69.0, "visibility_m": 9000.0, "sea_state": 4.0, "wind_deg": 320.0, "wind_kn": 24.0, "moon": 0.2, "cloud": 0.85, "weather": "light snow"}
const NIGHT := {"latitude": 36.0, "visibility_m": 24000.0, "sea_state": 2.0, "wind_deg": 300.0, "wind_kn": 9.0, "moon": 0.95, "cloud": 0.38, "weather": "fair"}
const SEA := {
	"passing": {"s": 4.2, "sun": [3.0, 236.0], "air": DUSK, "run_in": 40},
	"diving": {"s": 2.8, "sun": [3.5, 122.0], "air": DUSK, "run_in": 20},
	"periscope": {"s": 2.8, "sun": [2.6, 88.0], "air": DUSK, "run_in": 20},
	"torpedo": {"s": 1.8, "sun": [42.0, 200.0], "air": DAY, "run_in": 0},
	"hit": {"s": 2.6, "sun": [3.0, 292.0], "air": DUSK, "run_in": 16},
	"hunter": {"s": 2.4, "sun": [48.0, 190.0], "air": DAY, "run_in": 12},
	"charges": {"s": 2.4, "sun": [44.0, 190.0], "air": DAY, "run_in": 0},
	"raider": {"s": 1.6, "sun": [5.0, 190.0], "air": SNOW, "run_in": 16},
	"moonlight": {"s": 5.2, "sun": [-18.0, 60.0], "air": NIGHT, "run_in": 60},
}

var screen := SubViewport.new()      ## what is filmed, whatever the size of the window
var _out := ""
var _stills := false
var _sea: SeaWorld
var _scene := {}
var _t := 0.0
var _said := {}
var _noise := FastNoiseLite.new()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	_stills = "--stills" in args
	_noise.frequency = 0.6
	await get_tree().process_frame
	get_tree().current_scene = null
	Settings.set_value("graphics/automatic", false)
	Settings.choose_graphics("high" if _stills else "ultra", 1.0)
	Settings.set_value("accessibility/camera_motion", 1.0)
	screen.size = Vector2i(1920, 804)
	for a in args:
		if a.begins_with("--size="):
			var n := a.trim_prefix("--size=").split("x")
			screen.size = Vector2i(int(n[0]), int(n[1]))
	screen.own_world_3d = true
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(screen)
	Settings.apply_viewport(screen)
	for quarter in 4:
		screen.set_positional_shadow_atlas_quadrant_subdiv(quarter, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16)
	get_tree().root.disable_3d = true
	var inside: Array[String] = []
	for shot in args[1].split(","):
		if SEA.has(shot):
			await _film_sea(shot)
		else:
			inside.append(shot)
	if not inside.is_empty():
		await (load("res://tools/teaser/inside.gd").new() as Node).call("film", self, inside)
	get_tree().quit()


## Saves the picture on the screen as frame n of a shot.
func keep(shot: String, n: int) -> void:
	await RenderingServer.frame_post_draw
	if _stills and n % 12 != 6:
		return
	DirAccess.make_dir_recursive_absolute(_out.path_join(shot))
	screen.get_texture().get_image().save_jpg(_out.path_join(shot).path_join("%04d.jpg" % n), 0.94)


## A camera held by hand: small slow drifts.
func hand(t: float, size: float) -> Vector3:
	return Vector3(_noise.get_noise_2d(t, 0.0), _noise.get_noise_2d(t, 50.0), _noise.get_noise_2d(t, 90.0)) * size


func _film_sea(shot: String) -> void:
	var plan: Dictionary = SEA[shot]
	_said.clear()
	seed(hash(shot))
	_sea = (load("res://world/sea_world.tscn") as PackedScene).instantiate()
	screen.add_child(_sea)
	# Under water, edge smoothing by samples leaves thin white outlines, so a larger picture is drawn and shrunk instead.
	Settings.apply_viewport(screen)
	if shot in ["torpedo", "hunter", "charges"]:
		screen.msaa_3d = Viewport.MSAA_DISABLED
		screen.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
		screen.scaling_3d_scale = 1.0 if _stills else 1.5
	_sea.set_process(false)      # moved by hand below, one exact step for each picture
	_sea.set_view("free")
	_scene = {"boat": {"class_id": "t_class", "x_m": 0.0, "y_m": 0.0, "heading_deg": 0.0, "depth_m": 4.5, "speed_kn": 0.0, "pitch_deg": 0.0, "roll_deg": 0.0},
		"environment": plan.air, "ships": [], "torpedoes": [], "charges": [], "sun_elevation_deg": plan.sun[0], "sun_azimuth_deg": plan.sun[1]}
	if shot == "charges" or shot == "hunter":
		_scene.merge({"scenario_id": "first_contact", "seed": 5})
	var glass: CanvasLayer = null
	if shot == "periscope":
		glass = _eyepiece()
	# Runs in before the first picture, so that wakes and spray are there already.
	var lead := int(plan.run_in)
	for i in range(-lead, 0):
		_step(shot, i * 0.25, 0.25)
	print("TEASER %s run in at %.0f s" % [shot, Time.get_ticks_msec() / 1000.0])
	for i in range(-14, 0):
		_step(shot, i / FPS * 0.05, 0.05 / FPS)      # lets the picture settle while the scene all but stands still
		await RenderingServer.frame_post_draw
	var began := Time.get_ticks_msec()
	for i in int(plan.s * FPS):
		_step(shot, i / FPS, 1.0 / FPS)
		await keep(shot, i)
	print("TEASER ", shot, " ", snappedf((Time.get_ticks_msec() - began) / plan.s / FPS, 1.0), " ms a picture")
	if glass:
		glass.queue_free()
	_sea.queue_free()
	await get_tree().process_frame


func _step(shot: String, t: float, delta: float) -> void:
	_t = t
	call("_" + shot, t)
	_sea.apply_scene(_scene)
	# Exactly where the scene says, with no easing between two reports.
	_sea._span = maxf(delta, 0.0001)
	_sea._process(delta)


func _once(what: String, t: float, when: float, event: Dictionary) -> void:
	if t >= when and not _said.has(what):
		_said[what] = true
		_sea.play_event(event)


func _look(from: Vector3, at: Vector3, fov: float) -> void:
	_sea.camera.position = from
	_sea.camera.look_at(at)
	_sea.camera.fov = fov


func _ship(id: String, x: float, y: float, heading: float, knots: float, more := {}) -> Dictionary:
	var s := {"id": id, "ship_id": id, "model": id, "x_m": x, "y_m": y, "depth_m": 0.0, "heading_deg": heading, "speed_kn": knots, "roll_deg": sin(_t * 0.7) * 1.5, "pitch_deg": sin(_t * 0.5) * 0.6, "list_deg": 0.0,
		"sinking": 0.0, "sunk": false, "burning": false, "smoke": 0.6, "seen": true, "searchlight_deg": null, "gun_flash_s": 0.0, "lit": false, "guns_out": false, "anchored": false}
	s.merge(more, true)
	return s


# --- The shots. Our boat heads north (-Z), and places are given from her. --------------------------------

## She comes past a camera that floats low on the water, against the sinking sun.
func _passing(t: float) -> void:
	var b: Dictionary = _scene.boat
	b.speed_kn = 12.0
	b.y_m = 12.0 * KN * t
	b.pitch_deg = sin(t * 0.8) * 0.8
	b.roll_deg = sin(t * 0.6 + 1.0) * 1.6
	var from := Vector3(25.0, 1.9 + sin(t * 0.9) * 0.25, -58.0 + b.y_m)
	_look(from + hand(t, 0.3), Vector3(-6.0, 4.8, -18.0) + hand(t + 9.0, 0.8), 40.0)


## The tower goes under.
func _diving(t: float) -> void:
	var b: Dictionary = _scene.boat
	b.speed_kn = 7.0
	b.y_m = 7.0 * KN * t
	b.depth_m = 6.4 + maxf(t, -1.0) * 1.35
	b.pitch_deg = -4.0
	b.main_vents_open = true
	_look(Vector3(-15.0, 2.2, -17.0 + b.y_m * 0.6) + hand(t, 0.25), Vector3(0.0, 2.0 - maxf(t, 0.0) * 0.4, -2.0) + hand(t + 5.0, 0.6), 40.0)


func _periscope(t: float) -> void:
	_scene.boat.depth_m = 9.5
	_scene.ships = [_ship("ankara", 1500.0, 60.0 - 10.0 * KN * t, 186.0, 10.0), _ship("orsa", 1950.0, 330.0 - 12.0 * KN * t, 184.0, 12.0)]
	_scene.boat.speed_kn = 2.0
	_look(Vector3(0, 1.5 + sin(t * 0.8) * 0.15, 0), Vector3(1500.0, 14.0 + sin(t * 0.7) * 3.0, -78.0 + 34.0 * exp(-maxf(t, 0.0) * 1.3) * cos(t * 2.0)), 11.0)


## Behind a running torpedo.
func _torpedo(t: float) -> void:
	var run := 260.0 + 21.0 * t
	_scene.torpedoes = [{"id": 1, "x_m": 0.0, "y_m": run, "depth_m": 3.2, "heading_deg": 0.0, "wake": 1.0}]
	_scene.boat.depth_m = 11.0
	var side := 2.1 - t * 0.35
	_look(Vector3(side, -4.4, -run + 7.5 - t * 1.4) + hand(t * 3.0, 0.12), Vector3(-0.2, -2.7, -run - 9.0), 52.0)


func _hit(t: float) -> void:
	_scene.boat.depth_m = 10.5
	_scene.ships = [_ship("ankara", -230.0, 60.0 + 4.0 * t, 8.0, 9.0, {"burning": t > 1.3, "list_deg": clampf((t - 1.0) * 1.4, 0.0, 5.0)})]
	_scene.torpedoes = [] if t > 0.75 else [{"id": 1, "x_m": -230.0 + 9.0 + 21.0 * (0.75 - t), "y_m": 66.0, "depth_m": 3.0, "heading_deg": 270.0, "wake": 1.0}]
	_once("hit", t, 0.75, {"type": "torpedo_hit", "bearing_deg": rad_to_deg(atan2(-230.0, 66.0)), "range_m": Vector2(230.0, 66.0).length()})
	_once("second", t, 1.5, {"type": "torpedo_hit", "bearing_deg": rad_to_deg(atan2(-230.0, 32.0)), "range_m": Vector2(230.0, 32.0).length()})
	var jolt := exp(-maxf(t - 0.8, 0.0) * 3.0) if t > 0.8 else 0.0
	_look(Vector3(-40.0, 3.0 + sin(t) * 0.2, -40.0) + hand(t, 0.3) + hand(t * 14.0, 1.4 * jolt), Vector3(-230.0, 24.0, -66.0) + hand(t * 14.0 + 7.0, 4.0 * jolt), 31.0)


## From below: the escort's hull goes over our boat.
func _hunter(t: float) -> void:
	_scene.boat.depth_m = 26.0
	_scene.boat.speed_kn = 2.0
	_scene.ships = [_ship("orsa", -14.0 + 1.6 * t, 66.0 - 9.1 * t, 170.0, 18.0)]
	_look(Vector3(31.0, -33.0, 24.0 - t * 1.5) + hand(t, 0.4), Vector3(-6.0, -14.0, -14.0), 64.0)


func _charges(t: float) -> void:
	var b: Dictionary = _scene.boat
	b.depth_m = 34.0
	b.speed_kn = 3.0
	b.roll_deg = 6.0 * sin(t * 5.0) * exp(-absf(t - 1.1)) if t > 1.0 else 0.0
	var falling := []
	for c: Array in [[1, -14.0, 20.0, 0.6], [2, 12.0, -16.0, 1.4], [3, 17.0, 26.0, 2.1], [4, -9.0, -30.0, 2.7]]:
		var place := Vector2(c[1], c[2])
		if t < c[3]:
			falling.append({"id": c[0], "x_m": place.x, "y_m": place.y, "depth_m": 30.0 - 3.6 * (c[3] - t)})
		_once("charge %d" % c[0], t, c[3], {"type": "charge_explosion", "bearing_deg": rad_to_deg(atan2(place.x, place.y)), "distance_m": place.length(), "above_m": 4.0, "shock": 0.9})
	_scene.charges = falling
	var jolt := 0.0
	for at: float in [0.6, 1.4, 2.1, 2.7]:
		if t > at:
			jolt += exp(-(t - at) * 4.0)
	_look(Vector3(38.0, -40.0, -44.0 + t * 1.5) + hand(t * 13.0, 0.9 * jolt), Vector3(0.0, -30.5, -2.0) + hand(t * 13.0 + 5.0, 2.0 * jolt), 60.0)


## The great ship in the north, out of the snow.
func _raider(t: float) -> void:
	_scene.boat.depth_m = 10.5
	_scene.ships = [_ship("scharnhorst", 60.0 - 11.0 * t, 330.0 - 5.0 * t, 246.0, 24.0)]
	_look(Vector3(0, 2.6 + sin(t * 1.1) * 0.6, 0) + hand(t, 0.3), Vector3(38.0, 20.0, -330.0), 30.0)


func _moonlight(t: float) -> void:
	var b: Dictionary = _scene.boat
	b.speed_kn = 10.0
	b.y_m = 10.0 * KN * t
	b.pitch_deg = sin(t * 0.7) * 0.7
	b.roll_deg = sin(t * 0.5) * 1.4
	var m := deg_to_rad(_sea.sky.state.moon_azimuth_deg)
	var way := Vector3(sin(m), 0.0, -cos(m))
	var side := way.cross(Vector3.UP)
	b.heading_deg = rad_to_deg(m) + 28.0
	_look(-way * (74.0 - t * 1.2) - side * 12.0 + Vector3.UP * (4.2 + t * 0.35), Vector3(0, 13.0, 0) + side * 2.0, 42.0)


# --- The view through the periscope ------------------------------------------------------------------------

## The game's own eyepiece over the whole picture height, with the sea drawn full screen behind it.
func _eyepiece() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 5
	screen.add_child(layer)
	var size := Vector2(screen.size)
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	layer.add_child(copy)
	var glass := ColorRect.new()
	glass.size = Vector2(size.x, size.x)
	glass.position = Vector2(0.0, (size.y - size.x) * 0.5)
	var paint := ShaderMaterial.new()
	paint.shader = load("res://tools/teaser/eyepiece.gdshader")
	glass.material = paint
	layer.add_child(glass)
	return layer
