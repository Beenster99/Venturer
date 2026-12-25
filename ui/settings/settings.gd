extends Node
## Player settings: one place that stores, saves and applies every option.
##
##   Settings.get_value("graphics/fov")
##   Settings.shared_value("gameplay/difficulty")     follows the host during a patrol
##   Settings.changed(key, value)                     after a change has been applied
##   Settings.apply_viewport(sub_viewport)            for any SubViewport that draws a 3D scene
##   Settings.apply_environment(environment)          for any Environment, after it is loaded
##
## The rows themselves are in settings_schema.gd. ui/README.md says who acts on each key.

signal changed(key: String, value: Variant)
signal bindings_changed
signal device_changed(using_pad: bool)  ## The player picked up, or put down, a controller.

const FILE_PATH := "user://settings.cfg"
const PROFILE_PATH := "user://profile.cfg"
const BUS_KEYS := {
	"sound/master": "Master", "sound/hydrophone": "Hydrophone", "sound/engines": "Engines",
	"sound/voices": "Voices", "sound/effects": "Effects", "sound/music": "Music",
	"sound/interface": "Interface", "multiplayer/voice_volume": "Voice",
}
const DEFAULT_NAMES := ["Able Seaman", "Leading Seaman", "Stoker", "Telegraphist", "Coxswain", "Signalman"]

var items: Dictionary = {}
var shared: Dictionary = {}       ## Values sent by the host. Empty when playing alone or hosting.
var using_pad := false
var pad_is_playstation := false
var first_run := true             ## True until settings have been saved once on this computer.

var _values: Dictionary = {}
var _bindings: Dictionary = {}    ## action id -> [primary, secondary, controller]
var _profile := ConfigFile.new()
var _save_queued := false
var _batch := false
var _environments: Array[WeakRef] = []


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for row: Dictionary in SettingsSchema.ROWS:
		if row.has("default"):
			items[row.key] = row
			_values[row.key] = row.default
	_bindings = InputCatalogue.defaults()
	for id in InputCatalogue.action_ids():
		if not InputMap.has_action(id):
			InputMap.add_action(id, 0.2)
	# The engine gives menus the D-pad and stick, but no button to choose or go back with
	for button: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var event := InputEventJoypadButton.new()
		event.button_index = button[1]
		event.device = -1
		InputMap.action_add_event(button[0], event)
	_load()
	_apply_bindings()


func _ready() -> void:
	if _values["multiplayer/player_name"] == "":
		_values["multiplayer/player_name"] = DEFAULT_NAMES.pick_random()
	_note_pad()
	Input.joy_connection_changed.connect(func(_d: int, _c: bool) -> void: _note_pad())
	get_tree().root.size_changed.connect(_apply_scale)
	get_tree().node_added.connect(_on_node_added)
	apply_all()


# --- Reading and writing ------------------------------------------------------------------------

func get_value(key: String) -> Variant:
	return _values.get(key)


## The host's choice when this machine is a guest, otherwise this player's own.
func shared_value(key: String) -> Variant:
	return shared.get(key, get_value(key))


## Every shared value on this machine, for the host to send to the crew.
func shared_snapshot() -> Dictionary:
	var out := {}
	for key: String in items:
		if items[key].get("shared", false):
			out[key] = _values[key]
	return out


func set_value(key: String, value: Variant) -> void:
	if not items.has(key) or not is_valid(key, value) or _values[key] == value:
		return
	_values[key] = value
	if (key == "graphics/preset" or SettingsSchema.PRESETS.low.has(key)) and _values["graphics/automatic"]:
		_values["graphics/automatic"] = false       # The player has chosen, so the game no longer does
		changed.emit("graphics/automatic", false)
	if key == "graphics/preset" and value != "custom":
		_batch = true
		for other: String in SettingsSchema.PRESETS[value]:
			_values[other] = SettingsSchema.PRESETS[value][other]
			changed.emit(other, _values[other])
		_batch = false
	elif key.begins_with("graphics/") and SettingsSchema.PRESETS.low.has(key):
		var match_id := matching_preset()
		if _values["graphics/preset"] != match_id:
			_values["graphics/preset"] = match_id
			changed.emit("graphics/preset", match_id)
	_apply(key)
	changed.emit(key, value)
	queue_save()


## The game's own choice of quality. Unlike set_value() it leaves "graphics/automatic" on, and the preset
## keeps its name though fewer pixels are drawn.
func choose_graphics(preset: String, scale: float) -> void:
	var chosen: Dictionary = SettingsSchema.PRESETS[preset].duplicate()
	chosen["graphics/preset"] = preset
	chosen["graphics/render_scale"] = scale
	if scale < 1.0:
		chosen["graphics/upscaling"] = "fsr1" if preset == "low" else "fsr2"
	var different := chosen.keys().filter(func(key: String) -> bool: return not _same(_values[key], chosen[key]))
	_values.merge(chosen, true)
	_apply_quality()
	for key: String in different:
		changed.emit(key, _values[key])
	queue_save()


## The preset that matches the current detail options, or "custom".
func matching_preset() -> String:
	for id: String in SettingsSchema.PRESETS:
		var same := true
		for key: String in SettingsSchema.PRESETS[id]:
			if not _same(_values[key], SettingsSchema.PRESETS[id][key]):
				same = false
				break
		if same:
			return id
	return "custom"


func reset_page(page: String) -> void:
	for key: String in items:
		if key.begins_with(page + "/") and key != "multiplayer/player_name":
			set_value(key, items[key].default)
	if page == "graphics":
		set_value("graphics/automatic", true)       # The rows above will have turned it off
	if page == "controls":
		reset_bindings()


func is_changed(key: String) -> bool:
	return items.has(key) and not _same(_values[key], items[key].default)


func is_valid(key: String, value: Variant) -> bool:
	var row: Dictionary = items.get(key, {})
	match row.get("type", ""):
		"toggle":
			return value is bool
		"slider":
			return (value is float or value is int) and value >= row.min - 0.0001 and value <= row.max + 0.0001
		"choice":
			if row.options is String:
				return typeof(value) == typeof(row.default)
			for option: Array in row.options:
				if typeof(option[0]) == typeof(value) and option[0] == value:
					return true
			return false
		"number":
			return value is int and value >= row.min and value <= row.max
		"text":
			return value is String and value.length() <= row.max_length
		"device":
			return value is String
	return false


## Choices that depend on this computer. Returns [[value, label], ...].
func options_for(row: Dictionary) -> Array:
	if row.options is Array:
		return row.options
	var out: Array = []
	match row.options as String:
		"monitors":
			for i in DisplayServer.get_screen_count():
				var size := DisplayServer.screen_get_size(i)
				out.append([i, "%d  (%d × %d)" % [i + 1, size.x, size.y]])
		"resolutions":
			var screen := DisplayServer.screen_get_size(clampi(_values["graphics/monitor"], 0, maxi(DisplayServer.get_screen_count() - 1, 0)))
			out.append(["native", "Match the display (%d × %d)" % [screen.x, screen.y]])
			for size: Array in [[1280, 720], [1366, 768], [1600, 900], [1920, 1080], [1920, 1200], [2560, 1080], [2560, 1440], [3440, 1440], [3840, 2160]]:
				if size[0] < screen.x or (size[0] == screen.x and size[1] < screen.y):
					out.append(["%dx%d" % size, "%d × %d" % size])
		"output_devices":
			for device in AudioServer.get_output_device_list():
				out.append([device, "System default" if device == "Default" else device])
		"input_devices":
			for device in AudioServer.get_input_device_list():
				out.append([device, "System default" if device == "Default" else device])
	return out


# --- Profile: things remembered that are not options --------------------------------------------

func get_profile(section: String, key: String, fallback: Variant = null) -> Variant:
	# Asked for a missing value with null to fall back on, the file writes an error to the log, and the tuner asks every frame.
	return _profile.get_value(section, key, fallback) if _profile.has_section_key(section, key) else fallback


func set_profile(section: String, key: String, value: Variant) -> void:
	_profile.set_value(section, key, value)
	queue_save()


func clear_profile(section: String) -> void:
	if _profile.has_section(section):
		_profile.erase_section(section)
	queue_save()


## How loud one friend's voice is on this computer, 0 to 1.5.
func get_player_volume(player_name: String) -> float:
	return get_profile("player_volume", player_name, 1.0)


func set_player_volume(player_name: String, volume: float) -> void:
	set_profile("player_volume", player_name, clampf(volume, 0.0, 1.5))
	changed.emit("multiplayer/player_volumes", player_name)


# --- Saving -------------------------------------------------------------------------------------

func queue_save() -> void:
	if _save_queued or not is_inside_tree():
		return
	_save_queued = true
	await get_tree().create_timer(0.4, true, false, true).timeout
	if _save_queued:
		save()


func save() -> void:
	_save_queued = false
	first_run = false
	var cfg := ConfigFile.new()
	for key: String in _values:
		cfg.set_value("settings", key, _values[key])
	var defaults := InputCatalogue.defaults()
	for id: String in _bindings:
		if _bindings[id] != defaults[id]:
			cfg.set_value("bindings", id, _bindings[id])
	cfg.save(FILE_PATH)
	_profile.save(PROFILE_PATH)


func _load() -> void:
	_profile.load(PROFILE_PATH)
	var cfg := ConfigFile.new()
	if cfg.load(FILE_PATH) != OK:
		return
	first_run = false
	for key: String in items:
		var stored: Variant = cfg.get_value("settings", key, items[key].default)
		if is_valid(key, stored):
			_values[key] = stored
	if not cfg.has_section_key("settings", "graphics/automatic"):
		# Settings from before the game could choose. Any quality but the one it came with was the player's choice.
		_values["graphics/automatic"] = matching_preset() == "high"
	for id: String in _bindings:
		var stored: Variant = cfg.get_value("bindings", id, [])
		if stored is Array and stored.size() == 3:
			_bindings[id] = stored
	_yield_to_the_player(cfg.get_section_keys("bindings") if cfg.has_section("bindings") else PackedStringArray())


## An action that is new in this version doesn't take a key the player has already given to something else.
func _yield_to_the_player(chosen: PackedStringArray) -> void:
	for id: String in _bindings:
		if id in chosen: continue
		for i in 3:
			for other: String in chosen:
				if _bindings.has(other) and _bindings[id][i] != "" and _bindings[id][i] in _bindings[other] and not InputCatalogue.SHARED.get(_bindings[id][i], []).has(id):
					_bindings[id][i] = ""
					break


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		if _save_queued:
			save()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _values.get("sound/background_mute", false):
			AudioServer.set_bus_mute(0, true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and is_inside_tree():
		_apply_bus("sound/master")


# --- Bindings -----------------------------------------------------------------------------------

func get_binding(action: String, slot: int) -> String:
	return _bindings.get(action, ["", "", ""])[slot]


## Slot 0 and 1 are keyboard or mouse, slot 2 is the controller. Anything else already using the
## same input gives it up, and its action id is returned so the player can be told.
func set_binding(action: String, slot: int, event_text: String) -> String:
	var lost := ""
	if event_text != "":
		for other: String in _bindings:
			for i in 3:
				if _bindings[other][i] == event_text and not (other == action and i == slot):
					_bindings[other][i] = ""
					if other != action:
						lost = other
	_bindings[action][slot] = event_text
	_apply_bindings()
	bindings_changed.emit()
	queue_save()
	return lost


func reset_bindings() -> void:
	_bindings = InputCatalogue.defaults()
	_apply_bindings()
	bindings_changed.emit()
	queue_save()


func _apply_bindings() -> void:
	for id: String in _bindings:
		InputMap.action_erase_events(id)
		for text: String in _bindings[id]:
			var event := InputCatalogue.to_event(text)
			if event:
				InputMap.action_add_event(id, event)
		InputMap.action_set_deadzone(id, _values["controls/stick_deadzone"])


## The name to show for an action on the device in use, such as "E" or "A".
func key_name(action: String) -> String:
	var style: String = _values["controls/button_labels"]
	var pad := using_pad and style != "keyboard"
	var playstation := style == "playstation" or (style == "auto" and pad_is_playstation)
	var order := [2, 0, 1] if pad else [0, 1, 2]
	for slot: int in order:
		if _bindings.has(action) and _bindings[action][slot] != "":
			return InputCatalogue.label(_bindings[action][slot], playstation)
	return "Not set"


func _input(event: InputEvent) -> void:
	var pad := using_pad
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		pad = true
	elif event is InputEventKey or event is InputEventMouseButton or (event is InputEventMouseMotion and event.relative.length() > 6.0):
		pad = false
	if pad != using_pad:
		using_pad = pad
		device_changed.emit(pad)


func _note_pad() -> void:
	pad_is_playstation = false
	for id in Input.get_connected_joypads():
		var pad_name := Input.get_joy_name(id).to_lower()
		if "ps3" in pad_name or "ps4" in pad_name or "ps5" in pad_name or "dualse" in pad_name or "dualshock" in pad_name or "playstation" in pad_name:
			pad_is_playstation = true


## Vibrate the controller, scaled by the player's setting.
func vibrate(weak: float, strong: float, seconds: float) -> void:
	var scale: float = _values["controls/vibration"]
	if using_pad and scale > 0.0:
		for id in Input.get_connected_joypads():
			Input.start_joy_vibration(id, weak * scale, strong * scale, seconds)


# --- Applying -----------------------------------------------------------------------------------

func apply_all() -> void:
	_apply_window()
	_apply_quality()
	for key: String in BUS_KEYS:
		_apply_bus(key)
	_apply_devices()


func _apply(key: String) -> void:
	if BUS_KEYS.has(key):
		_apply_bus(key)
		return
	match key:
		"graphics/window_mode", "graphics/monitor", "graphics/vsync", "graphics/frame_limit":
			_apply_window()
		"graphics/resolution":
			_apply_window()
			_apply_scale()
		"multiplayer/voice_input_device":
			_apply_devices()
		"controls/stick_deadzone":
			_apply_bindings()
		_:
			if key.begins_with("graphics/"):
				_apply_quality()


func _apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode({"off": DisplayServer.VSYNC_DISABLED, "on": DisplayServer.VSYNC_ENABLED,
		"adaptive": DisplayServer.VSYNC_ADAPTIVE, "fast": DisplayServer.VSYNC_MAILBOX}[_values["graphics/vsync"]])
	Engine.max_fps = _values["graphics/frame_limit"]
	if OS.has_feature("editor") or "--windowed" in OS.get_cmdline_args() or "--resolution" in OS.get_cmdline_args():
		return
	var screen: int = _values["graphics/monitor"]
	if screen < DisplayServer.get_screen_count() and DisplayServer.window_get_current_screen() != screen:
		DisplayServer.window_set_current_screen(screen)
	var mode: int = {"windowed": DisplayServer.WINDOW_MODE_WINDOWED, "borderless": DisplayServer.WINDOW_MODE_FULLSCREEN,
		"fullscreen": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN}[_values["graphics/window_mode"]]
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
	if mode == DisplayServer.WINDOW_MODE_WINDOWED:
		var area := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		var size := _wanted_size(Vector2i(area.size * 0.85))
		size = size.min(area.size)
		DisplayServer.window_set_size(size)
		DisplayServer.window_set_position(area.position + (area.size - size) / 2)


func _wanted_size(fallback: Vector2i) -> Vector2i:
	var parts: PackedStringArray = (_values["graphics/resolution"] as String).split("x")
	return Vector2i(int(parts[0]), int(parts[1])) if parts.size() == 2 else fallback


## In full screen the chosen resolution is reached by scaling the 3D picture, so text stays sharp.
func render_scale() -> float:
	var scale: float = _values["graphics/render_scale"]
	if _values["graphics/window_mode"] != "windowed" and is_inside_tree():
		var window := Vector2(get_tree().root.size)
		var wanted := Vector2(_wanted_size(Vector2i(window)))
		scale *= clampf(wanted.y / maxf(window.y, 1.0), 0.25, 1.0)
	return clampf(scale, 0.25, 1.0)


func _apply_scale() -> void:
	apply_viewport(get_tree().root)
	_apply_soft_light()


## How many times finer than 1080 lines the picture is drawn, from 1 to 2.
func _fineness() -> float:
	return clampf(get_tree().root.size.y * render_scale() / 1080.0, 1.0, 2.0) if is_inside_tree() else 1.0


## Light thrown from one surface to another is soft. Near 4K, half size is still as fine as a whole 1080-line picture,
## and it saves a fifth of a room's drawing time. Smaller pictures keep it whole on High and Ultra.
## The soft edges of lamp shadows go the same way: four small pixels share the work that one large one did alone.
func _apply_soft_light() -> void:
	var light := maxi(_level("graphics/lighting"), 1)
	var fine := _fineness() > 1.6
	RenderingServer.environment_set_ssil_quality(light as RenderingServer.EnvironmentSSILQuality, light < 3 or fine, 0.5, 4, 50, 300)
	RenderingServer.gi_set_use_half_resolution(light < 2 or fine)
	RenderingServer.positional_soft_shadow_filter_set_quality(mini(_level("graphics/shadows"), 3 if fine else 4) as RenderingServer.ShadowQuality)


func _level(key: String) -> int:
	return {"off": 0, "low": 1, "medium": 2, "high": 3, "ultra": 4}[_values[key]]


func _apply_quality() -> void:
	if not is_inside_tree():
		return
	_apply_scale()
	var shadows := _level("graphics/shadows")
	RenderingServer.directional_shadow_atlas_set_size([0, 1024, 2048, 4096, 8192][shadows], shadows < 4)
	RenderingServer.directional_soft_shadow_filter_set_quality(shadows as RenderingServer.ShadowQuality)
	var light := maxi(_level("graphics/lighting"), 1)
	RenderingServer.environment_set_ssao_quality(light as RenderingServer.EnvironmentSSAOQuality, light < 3, 0.5, 2, 50, 300)
	RenderingServer.voxel_gi_set_quality(RenderingServer.VOXEL_GI_QUALITY_HIGH if light >= 3 else RenderingServer.VOXEL_GI_QUALITY_LOW)
	RenderingServer.environment_set_ssr_half_size(_level("graphics/reflections") < 3)
	var fog := _level("graphics/fog")
	RenderingServer.environment_set_volumetric_fog_volume_size([0, 48, 64, 96, 128][fog], [0, 48, 64, 64, 128][fog])
	RenderingServer.environment_set_volumetric_fog_filter_active(fog > 1)
	for ref in _environments.duplicate():
		var env: Environment = ref.get_ref()
		if env:
			_write_environment(env)
		else:
			_environments.erase(ref)


## Anti-aliasing, scaling, shadows and sharpness for one viewport. Call it for SubViewports too.
func apply_viewport(viewport: Viewport) -> void:
	var scale := render_scale()
	var upscaler: String = _values["graphics/upscaling"]
	var fsr2 := upscaler == "fsr2"
	var aa: String = _values["graphics/antialiasing"]
	# Before the scaler, because FSR 2 brings its own and complains if it meets this one
	viewport.use_taa = aa == "taa" and not fsr2
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	if fsr2:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	elif upscaler == "fsr1" and scale < 1.0:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	viewport.scaling_3d_scale = scale
	viewport.screen_space_aa = {"fxaa": Viewport.SCREEN_SPACE_AA_FXAA, "smaa": Viewport.SCREEN_SPACE_AA_SMAA}.get(aa, Viewport.SCREEN_SPACE_AA_DISABLED) if not fsr2 else Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.msaa_3d = {"msaa2": Viewport.MSAA_2X, "msaa4": Viewport.MSAA_4X}.get(aa, Viewport.MSAA_DISABLED) if not fsr2 else Viewport.MSAA_DISABLED
	viewport.positional_shadow_atlas_size = [0, 2048, 4096, 4096, 8192][_level("graphics/shadows")]
	var textures := _level("graphics/textures")
	viewport.anisotropic_filtering_level = [0, Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X][textures]
	viewport.texture_mipmap_bias = [0.0, 1.0, 0.4, 0.0, 0.0][textures]
	# In pixels, so a finer picture would draw far more triangles for corners nobody can see.
	viewport.mesh_lod_threshold = [0.0, 4.0, 2.0, 1.0, 0.5][_level("graphics/detail")] * _fineness()


## Apply the player's choices to an Environment. An effect the artist left off stays off.
func apply_environment(env: Environment) -> void:
	for ref in _environments:
		if ref.get_ref() == env:
			return
	for effect: String in ["ssao_enabled", "ssil_enabled", "ssr_enabled", "volumetric_fog_enabled", "glow_enabled"]:
		env.set_meta(effect, env.get(effect))
	_environments.append(weakref(env))
	_write_environment(env)


func _write_environment(env: Environment) -> void:
	var lighting := _level("graphics/lighting")
	env.ssao_enabled = env.get_meta("ssao_enabled") and lighting >= 1
	env.ssil_enabled = env.get_meta("ssil_enabled") and lighting >= 2
	env.ssr_enabled = env.get_meta("ssr_enabled") and _level("graphics/reflections") >= 1
	env.volumetric_fog_enabled = env.get_meta("volumetric_fog_enabled")
	env.glow_enabled = env.get_meta("glow_enabled") and _values["graphics/bloom"]


func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment and node.environment:
		apply_environment(node.environment)
	elif node is Camera3D and node.environment:
		apply_environment(node.environment)


func _apply_bus(key: String) -> void:
	var bus := AudioServer.get_bus_index(BUS_KEYS[key])
	if bus < 0:
		return
	var volume: float = _values[key]
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume * volume, 0.00001)))
	AudioServer.set_bus_mute(bus, volume <= 0.001)


## The Audio autoload acts on the output device and night mode.
func _apply_devices() -> void:
	var input: String = _values["multiplayer/voice_input_device"]
	if input in AudioServer.get_input_device_list() and AudioServer.input_device != input:
		AudioServer.input_device = input


func _same(a: Variant, b: Variant) -> bool:
	if a is float or b is float:
		return is_equal_approx(float(a), float(b))
	return typeof(a) == typeof(b) and a == b
