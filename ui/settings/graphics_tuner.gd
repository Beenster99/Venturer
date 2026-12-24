class_name GraphicsTuner
extends Node
## Chooses the picture quality for a player who has not chosen it themselves.
##
## A first guess comes from the graphics card and the screen. The first patrol then shows what the
## computer can do: once in a room and once looking at the sea. If the card cannot keep up, quality goes
## down the ladder a step at a time. It never goes up by itself, so it cannot swing to and fro, and it stops
## for good once the player touches a quality setting. Nothing here runs when drawing is done in software.

const REPORT := "user://graphics-report.txt"
const WANTED_FPS := 58.0           ## 60, with room for a screen that is a little slower
const SAMPLE_S := 5.0
const SETTLE_START_S := 8.0       ## After the patrol opens, while shaders and sailors arrive
const SETTLE_S := 3.0
const PLACES := {"room": "In a room", "sea": "Looking at the sea"}

## Best first. Each step is lighter than the one before it. [quality preset, share of the screen's resolution]
const LADDER := [["ultra", 1.0], ["high", 1.0], ["high", 0.77], ["high", 0.67], ["medium", 0.67], ["medium", 0.59], ["low", 0.59], ["low", 0.5]]
const LOWEST := 7

var pretend := {}                 ## Tests only: {name, type} of a card to act for
var _driver := PackedStringArray()
var _place := ""
var _settled_at := 0.0
var _frames := PackedFloat32Array()
var _gpu_ms := 0.0
var _last_usec := 0
var _watched: Array[RID] = []


func _ready() -> void:
	Settings.changed.connect(func(key: String, value: Variant) -> void:
		if key == "graphics/automatic" and value: begin())
	if is_on() and Settings.get_profile("graphics", "card", "") != card():
		begin()


func is_on() -> bool:
	return can_run() and Settings.get_value("graphics/automatic")


func can_run() -> bool:
	return not pretend.is_empty() or DisplayServer.get_name() != "headless" and not is_software(card(), RenderingServer.get_video_adapter_type())


func card() -> String:
	return pretend.get("name", RenderingServer.get_video_adapter_name())


## Forget what was measured, choose afresh for this card, and measure again on patrol.
func begin() -> void:
	if not can_run():
		return
	Settings.clear_profile("graphics")
	Settings.set_profile("graphics", "card", card())
	_use(first_step(card(), pretend.get("type", RenderingServer.get_video_adapter_type()), _pixels()))
	_leave_place()
	if _driver.is_empty() and pretend.is_empty():
		# Windows can take most of a second to answer this
		WorkerThreadPool.add_task(func() -> void:
			_driver_found.call_deferred(OS.get_video_adapter_driver_info()))
	write_report()


func _driver_found(info: PackedStringArray) -> void:
	_driver = info
	write_report()


func _use(step: int) -> void:
	Settings.set_profile("graphics", "step", step)
	Settings.choose_graphics(LADDER[step][0], LADDER[step][1])


func _pixels() -> int:
	var size := get_tree().root.size
	if Settings.get_value("graphics/window_mode") != "windowed":
		size = size.max(DisplayServer.screen_get_size())
	return size.x * size.y


static func is_software(name: String, type: int) -> bool:
	var plain := name.to_lower()
	return type == RenderingDevice.DEVICE_TYPE_CPU or ["llvmpipe", "swiftshader", "basic render"].any(func(word: String) -> bool: return word in plain)


## Where on the ladder to start. Godot does not say how much memory a card has, so its model number has to do.
static func first_step(name: String, type: int, pixels: int) -> int:
	var step := 3
	var model := RegEx.create_from_string("(RTX|GTX|RX|Arc)\\D*?([AB]?)(\\d{3,4})").search(name)
	if model:
		var number := int(model.get_string(3))
		var rank := number % 100
		match model.get_string(1):
			"RTX":
				if number >= 4070 and rank >= 70 or number in [3080, 3090]: step = 0
				elif number >= 3000 and rank >= 60 or number in [2070, 2080]: step = 1
				else: step = 2
			"GTX":
				step = 3 if number >= 1600 or number in [1070, 1080] else 4
			"RX":
				if number >= 9070 or number >= 6800 and number % 1000 >= 800: step = 0
				elif number >= 6600 and number % 1000 >= 600 or number >= 9000: step = 1
				elif number in [5600, 5700]: step = 2
				else: step = 3 if number >= 1000 else 4
			"Arc":
				step = 2 if number >= 500 else 3
		if "laptop" in name.to_lower() or "max-q" in name.to_lower():
			step += 1
	elif type == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		step = 6
	if pixels > 6000000:
		step += 2
	elif pixels > 3000000:
		step += 1
	return mini(step, LOWEST)


## What a few seconds of drawing say: "smooth", "card" when the graphics card is what holds it up, or "processor".
## gpu_ms is 0 when the driver does not tell.
static func judge(fps: float, gpu_ms: float, wanted: float) -> String:
	if fps >= wanted:
		return "smooth"
	return "processor" if gpu_ms > 0.0 and gpu_ms < 700.0 / wanted else "card"


## Screens and limits that never reach 50 must not look like a slow card.
static func wanted_fps(refresh: float, limit: int) -> float:
	var out := WANTED_FPS
	if refresh > 1.0: out = minf(out, refresh * 0.85)
	if limit > 0: out = minf(out, limit * 0.85)
	return out


# --- Measuring ----------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var frame_ms := (now - _last_usec) / 1000.0
	_last_usec = now
	var place := _where()
	if place == "" or not is_on() or Settings.get_profile("graphics", place) != null:
		_leave_place()
		return
	if place != _place:
		_leave_place()
		_settled_at = now / 1e6 + (SETTLE_START_S if UI.patrol_seconds() < SETTLE_START_S else SETTLE_S)
		_place = place
		_watch()
	if now / 1e6 < _settled_at:
		return
	_frames.append(frame_ms)
	for view in _watched:
		_gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(view)
	if now / 1e6 >= _settled_at + SAMPLE_S and _frames.size() >= 10:
		_finish_sample()


## Only while the player has the boat in front of them: menus and boards cover the picture or stop it.
func _where() -> String:
	if not UI.is_playing() or not (get_window().has_focus() or not pretend.is_empty()):
		return ""
	return "sea" if UI.station_view in ["periscope", "outside"] else "room"


func _watch() -> void:
	_watched = [get_tree().root.get_viewport_rid()]
	for view: SubViewport in get_tree().root.find_children("*", "SubViewport", true, false):
		if view.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			_watched.append(view.get_viewport_rid())
	for view in _watched:
		RenderingServer.viewport_set_measure_render_time(view, true)


func _leave_place() -> void:
	for view in _watched:
		RenderingServer.viewport_set_measure_render_time(view, false)
	_watched.clear()
	_place = ""
	_frames.clear()
	_gpu_ms = 0.0


func _finish_sample() -> void:
	var gpu := _gpu_ms / _frames.size()
	_frames.sort()
	# The slowest few are hitches from loading, which a lower quality would not cure
	var usual := _frames.slice(0, maxi(int(_frames.size() * 0.95), 1))
	var total := 0.0
	for ms in usual: total += ms
	var fps := 1000.0 * usual.size() / total
	var wanted := wanted_fps(DisplayServer.screen_get_refresh_rate(), Engine.max_fps)
	var verdict := judge(fps, gpu, wanted)
	var step: int = Settings.get_profile("graphics", "step", LOWEST)
	var result := {"fps": snappedf(fps, 0.1), "slow_ms": snappedf(usual[-1], 0.1), "gpu_ms": snappedf(gpu, 0.1), "verdict": verdict,
		"quality": LADDER[step][0], "scale": LADDER[step][1]}
	var history: Array = Settings.get_profile("graphics", "history", [])
	history.append(result.merged({"place": _place}))
	Settings.set_profile("graphics", "history", history)
	var place := _place
	_leave_place()
	if verdict == "card" and step < LOWEST:
		var next := mini(step + (2 if fps < wanted * 0.55 else 1), LOWEST)
		_use(next)
		UI.notice(_step_words(step, next))
	else:
		Settings.set_profile("graphics", place, result)
	write_report()


static func _step_words(from: int, to: int) -> String:
	if LADDER[from][0] == LADDER[to][0]:
		return "Render scale lowered to %d%% to keep the picture smooth. You can change it in Settings, Graphics." % roundi(LADDER[to][1] * 100)
	return "Quality preset lowered to %s to keep the picture smooth. You can change it in Settings, Graphics." % LADDER[to][0].capitalize()


# --- Telling ------------------------------------------------------------------------------------

## For the card beside the settings.
func words() -> String:
	if not can_run():
		return "This computer draws in software, so the game leaves the quality as it is."
	var out := PackedStringArray(["Graphics card: %s." % card()])
	for place: String in PLACES:
		var result: Variant = Settings.get_profile("graphics", place)
		if result is Dictionary:
			out.append("%s: %d frames a second%s." % [PLACES[place], roundi(result.fps), ", held back by the processor" if result.verdict == "processor" else ""])
		elif Settings.get_value("graphics/automatic"):
			out.append("%s: to be measured on patrol." % PLACES[place])
	return "\n".join(out)


## Nothing that says whose computer this is: no names of people or machines, and no folders.
func report() -> String:
	var rate := DisplayServer.screen_get_refresh_rate()
	var out := PackedStringArray(["Venturer %s, graphics report" % Version.number, "",
		"Card: %s (%s)" % [card(), RenderingServer.get_video_adapter_vendor()],
		"Kind: %s" % {RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU: "part of the processor", RenderingDevice.DEVICE_TYPE_DISCRETE_GPU: "separate card"}.get(RenderingServer.get_video_adapter_type(), "other"),
		"Driver: %s, %s %s" % [" ".join(_driver) if not _driver.is_empty() else "not known", RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_api_version()],
		"Processor: %s, %d threads" % [OS.get_processor_name(), OS.get_processor_count()],
		"System: %s %s" % [OS.get_name(), OS.get_version()],
		"Screen: %d x %d at %s, window %d x %d" % [DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y, "%d Hz" % roundi(rate) if rate > 1.0 else "an unknown rate", get_tree().root.size.x, get_tree().root.size.y],
		"", "Measured on patrol:"])
	var history: Array = Settings.get_profile("graphics", "history", [])
	for r: Dictionary in history:
		out.append("  %s, %s quality at %d%%: %.1f frames a second, slowest usual frame %.1f ms, graphics card %.1f ms (%s)" % [PLACES[r.place], r.quality, roundi(r.scale * 100), r.fps, r.slow_ms, r.gpu_ms, r.verdict])
	if history.is_empty():
		out.append("  nothing yet")
	out.append("")
	out.append("Settings now:")
	for key: String in Settings.items:
		if key.begins_with("graphics/"):
			out.append("  %s: %s" % [key.trim_prefix("graphics/"), Settings.get_value(key)])
	return "\n".join(out) + "\n"


func write_report() -> void:
	var file := FileAccess.open(REPORT, FileAccess.WRITE)
	if file:
		file.store_string(report())


func show_report() -> void:
	write_report()
	OS.shell_show_in_file_manager(ProjectSettings.globalize_path(REPORT))
