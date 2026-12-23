extends Node
## STUB by lead, replaced by the ui thread.
## Stored player settings. Read with Settings.get_value("graphics/fov"); write with set_value().
## Items marked "shared" follow the host during a patrol: use Settings.shared_value().

signal changed(key: String, value: Variant)

const SCHEMA_PATH := "res://ui/settings/settings_schema.json"
const FILE_PATH := "user://settings.cfg"

var schema: Dictionary = {}
var items: Dictionary = {}
var shared: Dictionary = {}  ## Filled from the host by Net; empty when playing alone.
var _values: Dictionary = {}
var _save_queued := false


func _init() -> void:
	schema = JSON.parse_string(FileAccess.get_file_as_string(SCHEMA_PATH))
	for page: Dictionary in schema.pages:
		for item: Dictionary in page["items"]:
			items[item.key] = item
			_values[item.key] = item.default
	_register_actions()
	var cfg := ConfigFile.new()
	if cfg.load(FILE_PATH) == OK:
		for key: String in items:
			var stored: Variant = cfg.get_value("settings", key, items[key].default)
			if _valid(items[key], stored):
				_values[key] = stored


func _ready() -> void:
	apply_bindings()
	apply_graphics()
	get_tree().root.size_changed.connect(_apply_scaling)


func get_value(key: String) -> Variant:
	return _values.get(key)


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
	if not items.has(key) or not _valid(items[key], value) or _values[key] == value:
		return
	_values[key] = value
	if key == "graphics/preset" and value != "custom":
		for other: String in items:
			if items[other].has("preset"):
				_values[other] = items[other].preset[value]
				changed.emit(other, _values[other])
	elif items[key].has("preset"):
		_values["graphics/preset"] = "custom"
		changed.emit("graphics/preset", "custom")
	if key.begins_with("graphics/"):
		apply_graphics()
	elif key == "controls/bindings":
		apply_bindings()
	changed.emit(key, value)
	_queue_save()


func reset_page(page_id: String) -> void:
	for page: Dictionary in schema.pages:
		if page.id == page_id:
			for item: Dictionary in page["items"]:
				set_value(item.key, item.default)


func _valid(item: Dictionary, value: Variant) -> bool:
	match item.type:
		"bool":
			return value is bool
		"range":
			return (value is float or value is int) and value >= item.min and value <= item.max
		"choice":
			return value is String and (item.has("dynamic") or value in item.options)
		"text":
			return value is String and value.length() <= 32
		"bindings":
			return value is Dictionary
	return false


func _queue_save() -> void:
	if _save_queued:
		return
	_save_queued = true
	await get_tree().create_timer(0.5).timeout
	save()


func save() -> void:
	_save_queued = false
	var cfg := ConfigFile.new()
	for key: String in _values:
		cfg.set_value("settings", key, _values[key])
	cfg.save(FILE_PATH)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _save_queued:
		save()


# --- Controls ---------------------------------------------------------------

func _register_actions() -> void:
	for action: Dictionary in schema.actions:
		if not InputMap.has_action(action.id):
			InputMap.add_action(action.id, 0.2)


func default_events(action: Dictionary) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	for key: String in action.get("keys", []):
		var ev := InputEventKey.new()
		ev.physical_keycode = OS.find_keycode_from_string(key)
		out.append(ev)
	if action.has("mouse"):
		var mouse := InputEventMouseButton.new()
		mouse.button_index = int(action.mouse) as MouseButton
		out.append(mouse)
	if action.has("pad"):
		var pad := InputEventJoypadButton.new()
		pad.button_index = int(action.pad) as JoyButton
		out.append(pad)
	if action.has("pad_axis"):
		var axis := InputEventJoypadMotion.new()
		axis.axis = int(action.pad_axis[0]) as JoyAxis
		axis.axis_value = action.pad_axis[1]
		out.append(axis)
	return out


## controls.bindings maps an action id to an Array of InputEvents that replace the defaults.
func apply_bindings() -> void:
	var custom: Dictionary = _values["controls/bindings"]
	for action: Dictionary in schema.actions:
		InputMap.action_erase_events(action.id)
		for ev: InputEvent in custom.get(action.id, default_events(action)):
			InputMap.action_add_event(action.id, ev)


# --- Graphics ---------------------------------------------------------------

func apply_graphics() -> void:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var modes := {
		"windowed": DisplayServer.WINDOW_MODE_WINDOWED,
		"borderless": DisplayServer.WINDOW_MODE_FULLSCREEN,
		"fullscreen": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN,
	}
	if not OS.has_feature("editor") and not "--windowed" in OS.get_cmdline_args():
		DisplayServer.window_set_mode(modes[_values["graphics/window_mode"]])
	if _values["graphics/window_mode"] == "windowed" and _values["graphics/resolution"] != "native":
		var parts: PackedStringArray = _values["graphics/resolution"].split("x")
		DisplayServer.window_set_size(Vector2i(int(parts[0]), int(parts[1])))
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if _values["graphics/vsync"] else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0 if _values["graphics/fps_limit"] == "off" else int(_values["graphics/fps_limit"])
	apply_viewport(get_tree().root)
	var shadow: int = {"low": 1024, "medium": 2048, "high": 4096, "ultra": 8192}[_values["graphics/shadows"]]
	RenderingServer.directional_shadow_atlas_set_size(shadow, false)
	var quality: int = {"low": 1, "medium": 2, "high": 3, "ultra": 4}[_values["graphics/shadows"]]
	RenderingServer.positional_soft_shadow_filter_set_quality(quality as RenderingServer.ShadowQuality)
	RenderingServer.directional_soft_shadow_filter_set_quality(quality as RenderingServer.ShadowQuality)


## Apply anti-aliasing, scaling and shadow size to a viewport. Call it for SubViewports too.
func apply_viewport(viewport: Viewport) -> void:
	var aa: String = _values["graphics/antialiasing"]
	var fsr2: bool = _values["graphics/upscaling"] == "fsr2" and _values["graphics/render_scale"] < 1.0
	viewport.use_taa = aa == "taa" and not fsr2
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa == "fxaa" else Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.msaa_3d = {"msaa2x": Viewport.MSAA_2X, "msaa4x": Viewport.MSAA_4X}.get(aa, Viewport.MSAA_DISABLED)
	viewport.positional_shadow_atlas_size = {"low": 2048, "medium": 4096, "high": 4096, "ultra": 8192}[_values["graphics/shadows"]]
	viewport.scaling_3d_mode = {
		"bilinear": Viewport.SCALING_3D_MODE_BILINEAR,
		"fsr1": Viewport.SCALING_3D_MODE_FSR,
		"fsr2": Viewport.SCALING_3D_MODE_FSR2,
	}[_values["graphics/upscaling"]] if _values["graphics/render_scale"] < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = _values["graphics/render_scale"]


func _apply_scaling() -> void:
	apply_viewport(get_tree().root)


## Apply the player's effect choices to an Environment (control room, sea, menu scene).
func apply_environment(env: Environment) -> void:
	var gi: String = _values["graphics/global_illumination"]
	env.ssao_enabled = gi != "off"
	env.ssil_enabled = gi in ["ssil", "full"]
	env.sdfgi_enabled = false
	env.ssr_enabled = _values["graphics/reflections"]
	env.volumetric_fog_enabled = env.volumetric_fog_enabled and _values["graphics/volumetrics"]
	env.adjustment_enabled = true
	env.adjustment_brightness = _values["graphics/brightness"]
