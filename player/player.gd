class_name LocalPlayer
extends CharacterBody3D
## The person at this computer: walking, looking, and working whatever is in reach.

signal mode_changed(mode: Mode)

enum Mode { WALK, HOLD, PERISCOPE, OUTSIDE, PANEL, GLASS, GUN, BINOCULARS }

const WALK_SPEED := 1.55
const CROUCH_SPEED := 0.8
const STAND_EYE := 1.62
const CROUCH_EYE := 1.08
const STAND_HEIGHT := 1.74
const CROUCH_HEIGHT := 1.18
const REACH := 1.9
const CLIMB_SPEED := 0.85
const STEP_UP := 0.28
const LISTEN_AGAIN_S := 20.0
const HEAD_BELOW := 1.0         ## how far the first steps take him down from the bridge by themselves
const LEAN_REACH := 0.32
const RAIL_REACH := Vector3(0.0, 0.16, -0.80)
const PIXELS_PER_STEP := 11.0
const PIXELS_PER_CLICK := 55.0
const POSE_EVERY := 1.0 / 15.0
const UNDER_S := 7.0          ## how long he can keep his head under water
const LAMP_KEY := &"hand_lamp"
const BINOCULARS_KEY := &"binoculars"
const STEADY_ARMS := 0.95    ## how much of the boat's rolling a man takes out with binoculars at his eyes

var mode := Mode.WALK
var stations: Node
var held: BoatControl
var focused: BoatControl
var yaw := 0.0
var pitch := 0.0

var _eye := STAND_EYE
var _crouched := false
var _leaning := 0.0
var _lean := 0.0
var _over := 0.0               ## how far out over the bridge screen, 0 to 1
var _pushed_s := 0.0
var _walked_off_s := 0.0
var _lit: BoatControl = null
var _tilt := Basis.IDENTITY
var _shock := Vector3.ZERO
var _shock_speed := Vector3.ZERO
var _rattle := Vector3.ZERO    ## the light gun's shaking: radians across and up, and metres back
var _bob := 0.0
var _bob_size := 0.0
var _zoomed := false          # by one press, in the setting that keeps it so until the next
var _fov := 75.0
var _hold_time := 0.0
var _hold_moved := false
var _stroke_due := 0.0           # no stroke before this time, in seconds
var _stroke_stage := ""         # the step the key was pressed for
var _hold_tap_only := false
var _pose_wait := 0.0
var _step_wait := 0.0
var _label := {}
var _repeat := 0.0
var _turning_s := 0.0     ## how long a dial has been turned without letting go
var _step_ease := 0.0
var _scope := "search"
var _pushed := 0.0           ## how long the climber has been pushing at a shut hatch; below zero while he gets his breath
var _climbing := false      ## holding the ladder; everything in reach can still be used
var _going_down := false    ## stepping in at the hatch, until he is well on to the rungs
var _to_ladder := 0.0       ## seconds of turning to face the rungs
var _glass: BoatControl = null
var _glass_wait := 0.0
var _search_wait := 0.0
var gunner := Gunner.new()
var binoculars := Binoculars.new()
var _lamp := HandLamp.new(false)
var _lamp_wish: Variant = null     # what the lamp key last asked for, until the room's light changes
var _was_dark := false
var _water := 0.0                  # how deep he stands in it
var _under_s := 0.0                # how long his eyes have been under water
var _next_cough := 5.0
var _listen_wait := 0.0
var _slate := ListenerSlate.new()
var _phones: BoatControl = null    # the hydrophone, while its headphones are on
@onready var camera: Camera3D = $Camera
@onready var _shape: CollisionShape3D = $Shape


func _ready() -> void:
	add_to_group("local_player")
	add_to_group("players")
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.3
	camera.top_level = true
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.make_current()
	_fov = _setting("graphics/fov", 75.0)
	_lamp.top_level = true
	add_child(_lamp)
	add_child(gunner)
	add_child(GunSight.new(gunner))
	add_child(_slate)
	add_child(binoculars)
	Net.sim_event.connect(_on_event)


func place(at: Transform3D) -> void:
	global_position = at.origin
	yaw = at.basis.get_euler().y
	pitch = 0.0
	velocity = Vector3.ZERO
	_climbing = false
	reset_physics_interpolation()


func _setting(key: String, fallback: Variant) -> Variant:
	var v: Variant = Settings.get_value(key)
	return v if v != null else fallback


## True while a menu, the handbook or another window has the player's attention.
func _busy() -> bool:
	return UI.is_blocking() or Net.get_state() != "in_patrol"


# ---------------------------------------------------------------- Input

## Out of any sight or periscope with the key that everybody tries first. Pressed again, it opens the menu.
func _input(event: InputEvent) -> void:
	if mode in [Mode.GLASS, Mode.PERISCOPE, Mode.OUTSIDE, Mode.GUN, Mode.BINOCULARS] and not _busy() and event.is_action_pressed("menu"):
		leave_station()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _busy():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_steer(event.screen_relative, _setting("controls/mouse_sensitivity", 1.0), _setting("controls/invert_y", false))
		return
	if event.is_action_pressed("interact"):
		_use()
	elif event.is_action_released("interact"):
		_unuse()
	elif event.is_action_pressed("station_exit"):
		leave_station()
	elif event.is_action_pressed("zoom") and mode == Mode.PERISCOPE:
		stations.periscope.swap_power()
	elif event.is_action_pressed("zoom") and mode == Mode.GUN:
		gunner.zoomed = not gunner.zoomed
	elif event.is_action_pressed("zoom") and mode == Mode.WALK and _setting("controls/zoom_mode", "hold") == "toggle":
		_zoomed = not _zoomed
	elif InputMap.has_action(LAMP_KEY) and event.is_action_pressed(LAMP_KEY):
		_lamp_wish = not _lamp.on
	elif InputMap.has_action(BINOCULARS_KEY) and event.is_action_pressed(BINOCULARS_KEY):
		_raise_binoculars()
	elif event.is_action_pressed("control_increase"):
		_nudge(1.0)
	elif event.is_action_pressed("control_decrease"):
		_nudge(-1.0)
	elif InputMap.has_action("outside_view") and event.is_action_pressed("outside_view"):
		if mode == Mode.OUTSIDE:
			leave_station()
		elif mode in [Mode.WALK, Mode.PERISCOPE, Mode.BINOCULARS]:
			leave_station()
			stations.bridge.close()
			_go(Mode.OUTSIDE)
			stations.outside.look()
	else:
		return
	get_viewport().set_input_as_handled()


## pixels: mouse travel, or the stick turned into the same measure.
func _steer(pixels: Vector2, sensitivity: float, inverted := false) -> void:
	var up := pixels.y if inverted else -pixels.y
	var optics: float = _setting("controls/optics_sensitivity", 0.6)
	match mode:
		Mode.WALK:
			yaw = wrapf(yaw - deg_to_rad(pixels.x * 0.09 * sensitivity), -PI, PI)
			pitch = clampf(pitch + deg_to_rad(up * 0.09 * sensitivity), -1.45, 1.45)
		Mode.HOLD:
			var along := pixels.x - pixels.y
			if absf(along) > 0.0 and held.entry.kind != "work":
				var per := PIXELS_PER_CLICK if held.entry.kind == "detent" else PIXELS_PER_STEP
				held.turn(along / per)
				_hold_moved = _hold_moved or _hold_time > 0.15 or absf(along) > 6.0
		Mode.PERISCOPE:
			stations.periscope.turn(pixels.x * 0.083 * optics, up * 0.083 * optics)
		Mode.GLASS, Mode.BINOCULARS:
			yaw = wrapf(yaw - deg_to_rad(pixels.x * 0.03 * optics), -PI, PI)
			pitch = clampf(pitch + deg_to_rad(up * 0.03 * optics), -0.5, 1.2)
		Mode.GUN:
			gunner.steer(pixels.x * optics, up * optics)
		Mode.OUTSIDE:
			stations.outside.turn(pixels.x * 0.2 * optics, -up * 0.2 * optics)


func _use() -> void:
	match mode:
		Mode.HOLD:
			_release()  # second press, when controls are set to toggle
		Mode.PERISCOPE:
			stations.periscope.mark()
		Mode.GLASS:
			_point_glass()
			ControlTable.mark(Net.snapshot)
		Mode.BINOCULARS:
			leave_station()
		Mode.GUN:
			gunner.press()
		Mode.WALK:
			if focused == null:
				return
			_claim(focused)
			match focused.entry.kind:
				"press", "toggle":
					focused.tap()
					if focused.entry.has("panel"):
						_open_surface(focused)
				"dial", "detent", "work":
					if focused.entry.kind == "work":
						if not _begin_strokes():
							return
					held = focused
					_hold_time = 0.0
					_hold_moved = false
					_go(Mode.HOLD)
				"surface":
					_open_surface(focused)
				"gun":
					gunner.take(focused.entry.gun)
					_go(Mode.GUN)
				"ladder":
					_take_ladder()
				"glass":
					_glass = focused
					_glass_wait = 0.0
					_go(Mode.GLASS)


## The first stroke of a job done by hand. False if there is nothing to do here now.
func _begin_strokes() -> bool:
	var job := HandWork.now(focused.entry, Net.snapshot)
	_stroke_stage = job.get("stage", "")
	if not job.has("order"):
		return false
	_stroke(focused)
	return true


## A key that is held keeps the strokes coming, but only to the end of this step. The next one is begun with a press of its own.
func _keep_stroking() -> void:
	var job := HandWork.now(held.entry, Net.snapshot)
	if job.get("stage", "") != _stroke_stage or not job.has("order"):
		_release()
	elif Time.get_ticks_msec() * 0.001 >= _stroke_due:
		_stroke(held)


func _stroke(control: BoatControl) -> void:
	var clock := Time.get_ticks_msec() * 0.001
	if clock < _stroke_due - 0.1:
		return      # quicker than hands can go
	_stroke_due = clock + HandWork.STROKE_S
	control.work()
	stations.stroke(control)
	if not HandWork.now(control.entry, Net.snapshot).get("held", false):
		_shock_speed += Vector3(randf_range(-0.15, 0.15), -0.45, 0.0)      # his weight goes into it


## The pair round his neck: up to the eyes, or down again.
func _raise_binoculars() -> void:
	if mode == Mode.BINOCULARS:
		leave_station()
	elif mode == Mode.WALK and not _climbing:
		_search_wait = 0.0
		_go(Mode.BINOCULARS)


func _unuse() -> void:
	if mode == Mode.GUN:
		gunner.release()
	if mode != Mode.HOLD:
		return
	if _setting("controls/interact_mode", "hold") == "hold":
		if _hold_time < 0.25 and not _hold_moved:
			held.tap()
		_release()


func _release() -> void:
	held.let_go()
	held = null
	_go(Mode.WALK)


func _nudge(way: float) -> void:
	_repeat = 0.35
	match mode:
		Mode.HOLD:
			held.turn(way)
			_hold_moved = true
		Mode.WALK:
			if focused != null and focused.entry.kind in ["dial", "detent"]:
				_claim(focused)
				focused.turn(way)
		Mode.PERISCOPE:
			stations.periscope.raise(_scope if way > 0.0 else "none")
		Mode.OUTSIDE:
			stations.outside.pull(way)
		Mode.GUN:
			gunner.set_range(way)


func _glass_bearing() -> float:
	return fposmod(float(Net.snapshot.boat.heading_deg) - rad_to_deg(yaw), 360.0)


func _is_on_the_bridge() -> bool:
	return global_position.y > stations.upper_hatch and Net.snapshot.get("boat", {}).get("surfaced", false)


## Tells the boat where these eyes are looking.
func _point_glass() -> void:
	Net.send_command(_glass.entry.order[0], {_glass.entry.order[1]: _glass_bearing()})


func _open_surface(control: BoatControl) -> void:
	if control.entry.has("view"):
		_scope = "attack" if control.id.ends_with("_attack") else "search"
		_go(Mode.PERISCOPE)
		stations.periscope.look()
	elif control.entry.has("handbook"):
		Events.handbook_requested.emit("")
	elif UI.has_method("open_panel"):
		_go(Mode.PANEL)
		UI.call("open_panel", control.entry.panel)


func leave_station() -> void:
	if mode == Mode.WALK:
		_take_off_phones()
		if _climbing and global_position.y < 0.6:
			_climbing = false
	match mode:
		Mode.HOLD:
			_release()
		Mode.PERISCOPE:
			stations.periscope.close()
			_go(Mode.WALK)
		Mode.OUTSIDE:
			stations.outside.close()
			_go(Mode.WALK)
		Mode.GLASS:
			_glass = null
			_go(Mode.WALK)
		Mode.BINOCULARS:
			_go(Mode.WALK)
		Mode.GUN:
			yaw = -deg_to_rad(gunner.train)
			pitch = 0.0
			gunner.leave()
			_go(Mode.WALK)
		Mode.PANEL:
			if UI.has_method("close_panel"):
				UI.call("close_panel")
			_go(Mode.WALK)


func _go(next: Mode) -> void:
	_zoomed = false
	var seen := [Mode.PERISCOPE, Mode.OUTSIDE, Mode.GLASS, Mode.GUN, Mode.BINOCULARS]
	if mode in seen or next in seen:
		UI.set_station_view({Mode.PERISCOPE: "periscope", Mode.OUTSIDE: "outside", Mode.GLASS: "sight", Mode.BINOCULARS: "binoculars",
			Mode.GUN: "gun_" + gunner.gun}.get(next, ""))
	mode = next
	mode_changed.emit(mode)


## Holding the set still is work too: the boat is told now and then that he is still at it, so no sailor speaks for him.
func _keep_listening(delta: float) -> void:
	_listen_wait -= delta
	var sound: Dictionary = Net.snapshot.get("hydrophone", {})
	if _phones == null or sound.get("auto_sweep", true) or _listen_wait > 0.0:
		return
	_listen_wait = LISTEN_AGAIN_S
	if mode != Mode.HOLD:
		Net.send_command("hydrophone_train", {"bearing_deg": sound.bearing_deg})


func _take_off_phones() -> void:
	if _phones != null:
		_phones = null
		_slate.on = false
		Events.station_left.emit(&"hydrophone")


## Working a control at an empty station makes it yours, and the stand-in moves to the one you left.
func _claim(control: BoatControl) -> void:
	if control.id.begins_with("hydrophone") and _phones == null:
		_phones = control
		_slate.on = true
		Events.station_entered.emit(&"hydrophone")
	var station: String = control.entry.station
	if station.is_empty() or Net.local_station() == station or not Net.station_holder(station).is_empty():
		return
	var before := Net.local_station()
	if not before.is_empty():
		Events.station_left.emit(StringName(before))
	Net.set_station(station)
	Events.station_entered.emit(StringName(station))


# ---------------------------------------------------------------- Moving

## Hold of the rungs from wherever the player stands. From the deck of the bridge that is only possible through an open hatch.
func _take_ladder() -> void:
	if _climbing:
		return
	if global_position.y > stations.upper_hatch - 0.5 and not _hatch_open("conning_tower_bridge"):
		Net.command_refused.emit("ladder", "The hatch is shut.")
		return
	_climbing = true
	_going_down = global_position.y > stations.upper_hatch - 0.5
	_crouched = false
	_to_ladder = 0.5
	velocity = Vector3.ZERO


func _hatch_open(id: String) -> bool:
	return stations.controls.has("door_" + id) and stations.controls["door_" + id].current() == true


## Forward climbs and back goes down, wherever the head is turned. A shut hatch stops the climb.
func _climb(delta: float) -> void:
	var rung: Vector3 = stations.markers.ladder.global_position
	var way := 0.0
	if mode == Mode.WALK and not _busy():
		way = Input.get_axis("move_back", "move_forward")
	if way != 0.0 or global_position.y < stations.bridge_deck - HEAD_BELOW:
		_going_down = false
	elif _going_down:
		way = -1.0
	var feet := global_position
	var before := feet.y
	feet.y += way * CLIMB_SPEED * delta
	var head := STAND_HEIGHT + 0.04
	if before + head <= stations.lower_hatch + 0.01 and not _hatch_open("control_room_conning_tower"):
		feet.y = minf(feet.y, stations.lower_hatch - head)
	elif before >= stations.lower_hatch and not _hatch_open("control_room_conning_tower"):
		feet.y = maxf(feet.y, stations.lower_hatch + 0.12)
	if before + head <= stations.upper_hatch + 0.01 and not _hatch_open("conning_tower_bridge"):
		feet.y = minf(feet.y, stations.upper_hatch - head)
	_put_a_shoulder_to(delta, before, before + way * CLIMB_SPEED * delta - feet.y)
	var ease := 1.0 - exp(-delta * 7.0)
	feet.x = lerpf(feet.x, rung.x, ease)
	feet.z = lerpf(feet.z, rung.z, ease)
	velocity = Vector3(0.0, (feet.y - before) / delta, 0.0)
	_step_wait -= absf(feet.y - before)
	if _step_wait <= 0.0:
		_step_wait = 0.56
		_sound("step", feet)
	if feet.y >= stations.bridge_deck and way > 0.0:  # taking hold up here must not let go again
		var out := stations._interior.find_child("Climb_bridge", true, false) as Node3D
		feet = out.global_position + Vector3.UP * 0.02
		_climbing = false
	elif feet.y <= 0.02 and way < 0.0:
		feet.y = 0.02
		_climbing = false
	global_position = Vector3(feet.x, maxf(feet.y, 0.02), feet.z)


## Climbing on against a shut hatch, or down on to one, opens it. If it must stay shut the refusal says why.
func _put_a_shoulder_to(delta: float, height: float, held_back: float) -> void:
	_pushed = _pushed + delta if absf(held_back) > 0.0001 else minf(_pushed, 0.0)
	if _pushed < 0.7:
		return
	_pushed = -2.5
	var id := "conning_tower_bridge" if height > stations.lower_hatch + 1.0 else "control_room_conning_tower"
	Net.send_command("door", {"door": id, "shut": false})


## The sea closes over the bridge: whoever is still up there comes down the ladder with the watch.
func _clear_the_bridge() -> void:
	var boat: Dictionary = Net.snapshot.get("boat", {})
	if boat.get("surfaced", true) or boat.get("depth_m", 0.0) < 6.5:
		return
	if mode != Mode.WALK:
		leave_station()
	global_position = stations.markers.ladder.global_position + Vector3.UP * (stations.lower_hatch + 0.5)
	_climbing = true
	reset_physics_interpolation()
	Net.notice.emit("The boat is diving. You came down with the lookouts%s" % (", and the upper hatch is still open!" if _hatch_open("conning_tower_bridge") else "."))


func _physics_process(delta: float) -> void:
	if global_position.y > stations.upper_hatch - STAND_HEIGHT:
		_clear_the_bridge()
	if _climbing:
		_climb(delta)
		return
	var wish := Vector2.ZERO
	var crouching := false
	if mode in [Mode.WALK, Mode.BINOCULARS] and not _busy():
		wish = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if _setting("controls/crouch_mode", "toggle") == "hold":
			_crouched = Input.is_action_pressed("crouch")
		elif Input.is_action_just_pressed("crouch"):
			_crouched = not _crouched
	crouching = _crouched
	if not crouching and _eye < STAND_EYE - 0.02:
		crouching = _head_blocked()
	var capsule := _shape.shape as CapsuleShape3D
	capsule.height = move_toward(capsule.height, CROUCH_HEIGHT if crouching else STAND_HEIGHT, delta * 3.0)
	_shape.position.y = capsule.height * 0.5
	_eye = move_toward(_eye, CROUCH_EYE if crouching else STAND_EYE, delta * 2.6)

	_water = RoomState.depth_at(global_position)
	var direction := Basis(Vector3.UP, yaw) * Vector3(wish.x, 0.0, wish.y)
	var goal := direction * (CROUCH_SPEED if crouching else WALK_SPEED) * (0.4 if mode == Mode.BINOCULARS else 1.0) * RoomState.pace(_water)
	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(goal, delta * (9.0 if wish != Vector2.ZERO else 12.0))
	velocity = Vector3(flat.x, velocity.y - 9.8 * delta if not is_on_floor() else 0.0, flat.z)
	if is_on_floor() and flat.length() > 0.1:
		_step_up(flat * delta)
	move_and_slide()
	if global_position.y < -6.0:
		get_parent().call("rescue", self)

	var speed := Vector3(velocity.x, 0.0, velocity.z).length()
	_step_wait -= delta * speed
	if is_on_floor() and speed > 0.4 and _step_wait <= 0.0:
		_step_wait = 0.72 if _water < 0.12 else 0.55
		_sound("step" if _water < 0.12 or not SoundTable.SOUNDS.has("step_water") else "step_water", global_position)
	if _water > 0.05 and speed > 0.05:
		RoomState.wade(global_position, speed)
	_under_s = _under_s + delta if _water > _eye + 0.05 else 0.0
	if _under_s > UNDER_S:
		_under_s = 0.0
		get_parent().call("haul_out", self)


func _sound(what: String, at: Vector3) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio != null and audio.has_method("play"):
		audio.call("play", what, at)


func _head_blocked() -> bool:
	return test_move(global_transform, Vector3.UP * (STAND_HEIGHT - (_shape.shape as CapsuleShape3D).height))


## Door sills and low steps.
func _step_up(motion: Vector3) -> void:
	if not test_move(global_transform, motion):
		return
	# Look a little further than one tick's walk, so the round foot is properly over the edge.
	var ahead := motion.normalized() * 0.16
	var raised := global_transform.translated(Vector3.UP * STEP_UP)
	if test_move(global_transform, Vector3.UP * STEP_UP) or test_move(raised, ahead):
		return
	var down := KinematicCollision3D.new()
	raised.origin += ahead
	if test_move(raised, Vector3.DOWN * STEP_UP, down) and down.get_normal().y > 0.7:
		var up := STEP_UP + down.get_travel().y
		if up > 0.01:
			global_position.y += up
			_step_ease -= up  # the eye follows more gently than the foot


# ---------------------------------------------------------------- Seeing

func _process(delta: float) -> void:
	_mouse()
	if not _busy():
		_stick(delta)
	elif mode == Mode.HOLD:
		_release()
	if mode == Mode.PANEL and UI.has_method("is_panel_open") and not UI.call("is_panel_open"):
		_go(Mode.WALK)  # closed from the panel itself
	if _phones != null and _phones.part.global_position.distance_to(camera.global_position) > 2.2:
		_take_off_phones()
	_keep_listening(delta)
	_hold_time += delta
	if mode in [Mode.GLASS, Mode.GUN] and not _busy() and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.5:
		_walked_off_s += delta
		if _walked_off_s > (0.25 if mode == Mode.GLASS else 0.6):  # he simply walks away from it
			leave_station()
	else:
		_walked_off_s = 0.0
	if mode == Mode.GLASS:
		_glass_wait -= delta
		if _glass_wait <= 0.0:
			_glass_wait = 0.3
			_point_glass()
	if mode == Mode.BINOCULARS and _is_on_the_bridge():
		_search_wait -= delta
		if _search_wait <= 0.0:
			_search_wait = 1.0
			Net.send_command("look_out", {"bearing_deg": _glass_bearing()})
	if mode == Mode.GUN and not gunner.step(delta):
		_go(Mode.WALK)
	if mode == Mode.HOLD and held.entry.kind == "work":
		_keep_stroking()
	_move_camera(delta)
	_hold_lamp()
	_breathe(delta)
	_look_for_controls()
	_send_pose(delta)
	if _to_ladder > 0.0:
		_to_ladder -= delta
		yaw = lerp_angle(yaw, PI, 1.0 - exp(-delta * 9.0))


## His lamp comes on by itself where the boat's own have failed. The lamp key overrules that until the light changes.
func _hold_lamp() -> void:
	var dark := RoomState.is_dark(global_position)
	if dark != _was_dark:
		_was_dark = dark
		_lamp_wish = null
	var inside: bool = global_position.y < stations.upper_hatch - STAND_HEIGHT
	var wanted: bool = dark if _lamp_wish == null else _lamp_wish
	_lamp.on = wanted and inside and mode not in [Mode.PERISCOPE, Mode.OUTSIDE, Mode.GLASS, Mode.GUN, Mode.BINOCULARS]
	if _lamp.on:
		# Held at the shoulder, so that things throw their shadows a little to one side.
		var way := camera.global_transform
		_lamp.global_transform = Transform3D(way.basis * Basis(Vector3.UP, 0.05), way * Vector3(-0.24, -0.26, -0.05))


## Smoke makes him cough.
func _breathe(delta: float) -> void:
	var smoke := RoomState.smoke_at(global_position, _eye)
	if smoke < 0.3:
		return
	_next_cough -= delta * (0.5 + smoke)
	if _next_cough <= 0.0:
		_next_cough = randf_range(6.0, 14.0)
		_shock_speed += Vector3(0.0, -0.5, 0.0)
		RoomState.sound("cough", global_position + Vector3.UP * _eye, -4.0)


func _mouse() -> void:
	var wanted := Input.MOUSE_MODE_VISIBLE if _busy() or mode == Mode.PANEL else Input.MOUSE_MODE_CAPTURED
	if DisplayServer.get_name() != "headless" and get_window().has_focus() and Input.mouse_mode != wanted:
		Input.mouse_mode = wanted


func _stick(delta: float) -> void:
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if stick != Vector2.ZERO:
		# A squared curve: fine near the centre, quick at the edge.
		_steer(stick * stick.length() * 1500.0 * delta, _setting("controls/stick_sensitivity", 1.0),
			_setting("controls/invert_y_stick", false))
	var way := Input.get_axis("control_decrease", "control_increase")
	_turning_s = _turning_s + delta if absf(way) > 0.5 else 0.0
	if absf(way) > 0.5:
		_repeat -= delta
		if _repeat <= 0.0 and mode == Mode.GUN:
			_repeat = 0.08
			gunner.set_range(signf(way))
		elif _repeat <= 0.0 and mode in [Mode.HOLD, Mode.WALK]:
			_repeat = 0.05
			var target := held if mode == Mode.HOLD else focused
			if target != null and target.entry.kind == "dial":
				# A long turn runs on faster, so half way round the compass takes about four seconds.
				target.turn(signf(way) * (3.0 if _turning_s > 1.2 else 1.0))


func _move_camera(delta: float) -> void:
	var motion: float = _setting("accessibility/camera_motion", 1.0)
	var boat: Dictionary = Net.snapshot.get("boat", {})
	# The room never moves, so the boat's list and trim are shown by tilting the person instead.
	var lean := Basis(Vector3.RIGHT, deg_to_rad(boat.get("pitch_deg", 0.0))) \
		* Basis(Vector3.BACK, -deg_to_rad(boat.get("roll_deg", 0.0)))
	_tilt = _tilt.slerp(lean.inverse(), 1.0 - exp(-delta * 3.0)).orthonormalized()
	var tilt := Basis.IDENTITY.slerp(_tilt, motion)

	_shock_speed += (-_shock * 140.0 - _shock_speed * 11.0) * minf(delta, 0.03)
	_shock += _shock_speed * minf(delta, 0.03)

	var speed := Vector3(velocity.x, 0.0, velocity.z).length()
	_bob += delta * speed * 4.4
	_bob_size = lerpf(_bob_size, clampf(speed / WALK_SPEED, 0.0, 1.0), minf(1.0, delta * 8.0))
	var bob := Vector3(cos(_bob) * 0.008, sin(_bob * 2.0) * 0.012, 0.0) * _bob_size * float(_setting("accessibility/head_bob", true))
	_lean_over(delta)
	_look_over_the_side(delta)

	if mode != Mode.WALK or _busy():
		_zoomed = false
	var fov: float = _setting("graphics/fov", 75.0)
	if mode == Mode.HOLD:
		fov -= 10.0
		var to := camera.global_transform.basis.inverse() * (held.eye_point() - camera.global_position).normalized()
		var ease := minf(1.0, delta * 2.5)
		yaw += -to.x * ease * float(to.z < 0.0)
		if to.z >= 0.0 and held.look_at_point != Vector3.INF:      # the work itself is behind him: he turns round to it
			yaw += (-1.0 if to.x > 0.0 else 1.0) * minf(delta * 4.0, 0.3)
		pitch = clampf(pitch + to.y * ease * float(to.z < 0.0), -1.45, 1.45)
	elif mode == Mode.WALK and not _busy() and (_zoomed or (_setting("controls/zoom_mode", "hold") != "toggle" and Input.is_action_pressed("zoom"))):
		fov = 32.0
	elif mode == Mode.GLASS:
		fov = _glass.entry.fov
	elif mode == Mode.GUN:
		fov = gunner.fov()
	fov = binoculars.step(delta, mode == Mode.BINOCULARS and not _busy(), fov, _glass_bearing() if _is_on_the_bridge() else -1.0)
	_fov = lerpf(_fov, fov, 1.0 - exp(-delta * 10.0))
	camera.fov = _fov

	_step_ease *= exp(-delta * 9.0)
	var feet := get_global_transform_interpolated().origin + Vector3.UP * _step_ease
	var look := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, -_lean * 0.5) * Basis.from_euler(binoculars.sway * motion)
	var aside := Basis(Vector3.UP, yaw) * Vector3(_lean, -absf(_lean) * 0.18, 0.0) + Basis(Vector3.UP, yaw) * RAIL_REACH * _over
	var jolt := Basis.from_euler(Vector3(_shock.y, _shock.x * 0.6, _shock.z) * motion)
	camera.global_transform = Transform3D(tilt * look * jolt, feet + tilt * (Vector3.UP * _eye + aside + look * bob) + _shock * 0.25 * motion)
	if mode in [Mode.PERISCOPE, Mode.OUTSIDE]:
		return
	if feet.y + _eye > stations.bridge.head_out_m:
		# The sea world rolls the bridge itself, so the head keeps upright with the deck.
		var eye := Transform3D(look * jolt, feet + Vector3.UP * _eye + aside + look * bob)
		var people: Node3D = stations.bridge.people()
		if people != null and binoculars.up > 0.0:
			eye.basis = Basis.IDENTITY.slerp(_against_the_roll(people), binoculars.up * STEADY_ARMS) * eye.basis
		var mount := GunMount.of(people, gunner.gun) if people != null and mode == Mode.GUN else null
		if mount != null:
			var at_gun := gunner.eye(people, mount)
			at_gun.basis *= jolt * Basis.from_euler(Vector3(_rattle.y, _rattle.x, 0.0) * motion)
			at_gun.origin += at_gun.basis.z * _rattle.z * motion
			_rattle *= exp(-delta * 26.0)
			eye = eye.interpolate_with(at_gun, smoothstep(0.0, 1.0, gunner.into))
		stations.bridge.look(eye, _fov)
	else:
		stations.bridge.close()


## The turn that keeps a level gaze level while the deck rolls and pitches under it.
func _against_the_roll(deck: Node3D) -> Basis:
	var rolling := deck.global_basis.orthonormalized()
	return rolling.inverse() * Basis(Vector3.UP, rolling.get_euler().y)


## Leaning to see past a shipmate, as far as the pipes allow.
func _lean_over(delta: float) -> void:
	var wish := 0.0
	if mode == Mode.WALK and not _busy():
		var held_now := Input.get_axis("lean_left", "lean_right")
		if _setting("controls/lean_mode", "hold") == "hold":
			_leaning = signf(held_now)
		else:
			for way: Array in [["lean_left", -1.0], ["lean_right", 1.0]]:
				if Input.is_action_just_pressed(way[0]):
					_leaning = 0.0 if _leaning == way[1] else way[1]
		wish = _leaning * LEAN_REACH
	if wish != 0.0:
		var from := global_position + Vector3.UP * _eye
		var side := Basis(Vector3.UP, yaw).x * signf(wish)
		var hit := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, from + side * (LEAN_REACH + 0.15), 1))
		if not hit.is_empty():
			wish = signf(wish) * maxf(0.0, from.distance_to(hit.position) - 0.15)
	_lean = lerpf(_lean, wish, 1.0 - exp(-delta * 9.0))


## Walking on against the screen of the open bridge leans him out over it, to see the gun's crew, the casing and the
## water alongside.
func _look_over_the_side(delta: float) -> void:
	var pushing: bool = mode == Mode.WALK and not _busy() and not _climbing and not _crouched and is_on_floor() \
		and global_position.y > stations.upper_hatch and Input.is_action_pressed("move_forward") \
		and Vector2(velocity.x, velocity.z).length() < 0.3
	if pushing and _over < 0.05:
		var ahead := -Basis(Vector3.UP, yaw).z
		var space := get_world_3d().direct_space_state
		var waist := global_position + Vector3.UP * 0.9
		var head := global_position + Vector3.UP * (STAND_EYE + RAIL_REACH.y)
		pushing = not space.intersect_ray(PhysicsRayQueryParameters3D.create(waist, waist + ahead * 0.8, 1)).is_empty() \
			and space.intersect_ray(PhysicsRayQueryParameters3D.create(head, head + ahead * 1.0, 1)).is_empty()
	_pushed_s = _pushed_s + delta if pushing else 0.0
	_over = lerpf(_over, 1.0 if _pushed_s > 0.3 else 0.0, 1.0 - exp(-delta * 5.0))


## One round from the light gun in his hands. It shakes him, but the sight stays on what he aims at.
func feel_the_gun() -> void:
	var size := deg_to_rad(0.5) * clampf(_fov / 62.0, 0.0, 1.0)
	_rattle = Vector3(randf_range(-0.6, 0.6) * size, randf_range(0.5, 1.0) * size * (1.0 if randf() < 0.5 else -1.0), 0.014)
	Settings.vibrate(0.25, 0.5, 0.08)


func _on_event(event: Dictionary) -> void:
	if event.get("type") == "gun_fired" and event.get("by") == "us" and stations.bridge.showing:
		# At the gun it lifts him off his feet; from the bridge it is a thump under them.
		var at_it: bool = mode == Mode.GUN and gunner.gun == "deck"
		var through: float = lerpf(0.4, 1.0, clampf(_fov / 48.0, 0.0, 1.0))
		_shock_speed += (Vector3(randf_range(-0.25, 0.25), 1.7, 1.1) if at_it else Vector3(0.0, 0.5, 0.25)) * through
		Settings.vibrate(0.5 if at_it else 0.2, 1.0 if at_it else 0.4, 0.3)
	if event.get("type") == "shore_bearing" and mode in [Mode.PERISCOPE, Mode.GLASS]:
		Net.notice.emit(ControlTable.shore_bearing_words(event))
	if event.get("type") != "charge_explosion":
		return
	var shock: float = event.get("shock", 0.0)
	var from := deg_to_rad(float(event.get("bearing_deg", 0.0)) - float(Net.snapshot.get("boat", {}).get("heading_deg", 0.0)))
	_shock_speed += Vector3(-sin(from), -0.8, cos(from)) * shock * 3.2
	var strength: float = shock * float(_setting("accessibility/camera_motion", 1.0))
	Settings.vibrate(strength * 0.6, strength, 0.25 + shock * 0.6)


static func _is_meant(this: BoatControl, other: BoatControl, from: Vector3, ahead: Vector3) -> bool:
	if this.target_size < other.target_size * 0.6 or other.target_size < this.target_size * 0.6:
		return this.target_size < other.target_size
	return (this.middle() - from).cross(ahead).length() < (other.middle() - from).cross(ahead).length()


## The control on the line from his eye, or null.
func control_ahead(from: Vector3, ahead: Vector3) -> BoatControl:
	var found: BoatControl = null
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(from, from + ahead * REACH, 4)
	ray.collide_with_areas = true
	ray.collide_with_bodies = false
	# Everything along the line of sight counts, and a much smaller thing wins: a lever can be reached through the
	# spokes of a wheel, and a book lying on the chart table can be picked up. In a row of like things, seen from
	# the side, it is the one whose middle he looks at.
	var passed: Array[RID] = []
	var reach_end := INF
	for i in 6:
		ray.exclude = passed
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			break
		passed.append(hit.rid)
		if reach_end == INF:
			var gaze := PhysicsRayQueryParameters3D.create(from, from + ahead * REACH, 1)
			var stop := space.intersect_ray(gaze)
			if not stop.is_empty() and _is_wheel_stand(stop):
				# For the feet the wheel and its stand are one block. The eye sees past them, to the telegraphs and the klaxon.
				gaze.from = stop.position + ahead * 0.01
				stop = space.intersect_ray(gaze)
			# Simple collision shapes stand proud of the fittings on them, so allow a little overlap.
			reach_end = REACH if stop.is_empty() else from.distance_to(stop.position) + 0.4
		if from.distance_to(hit.position) > reach_end:
			break
		var control: BoatControl = stations.control_at(hit.collider)
		if control != null and control.id == "ladder_bridge" and not _hatch_open("conning_tower_bridge"):
			continue      # the shut lid is in the way, and it is the lid he wants
		if control != null and control.usable() and (found == null or _is_meant(control, found, from, ahead)):
			found = control
	return found


func _is_wheel_stand(stop: Dictionary) -> bool:
	var body := stop.collider as CollisionObject3D
	if body == null or not stations.controls.has("helm_wheel"):
		return false
	var block := body.shape_owner_get_owner(body.shape_find_owner(stop.shape)) as CollisionShape3D
	if block == null or not block.shape is BoxShape3D or (block.shape as BoxShape3D).size.x > 1.0:
		return false
	var wheel: Vector3 = block.global_transform.affine_inverse() * stations.controls.helm_wheel.middle()
	return AABB(-block.shape.size * 0.5, block.shape.size).grow(0.12).has_point(wheel)


## On the bridge, looking down at the open hatch or the deck close round it, even past the edge of the open lid.
func _means_the_hatch(from: Vector3, ahead: Vector3, within: float) -> bool:
	if from.y < stations.bridge.head_out_m or ahead.y > -0.3 or not stations.controls.has("ladder_bridge") or not _hatch_open("conning_tower_bridge"):
		return false
	var to: Vector3 = stations.controls.ladder_bridge.middle() - from
	if to.length() > HatchMouth.REACH_M or to.cross(ahead).length() > within:
		return false
	# Not through the periscope standard. The lid stands at the edge of the hatch, so it does not count.
	var stop := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + to, 1))
	return stop.is_empty() or (stop.position as Vector3).distance_to(from + to) < 0.6


func _look_for_controls() -> void:
	var found: BoatControl = held
	if mode == Mode.WALK and not _busy():
		var from := camera.global_position
		var ahead := -camera.global_transform.basis.z
		found = control_ahead(from, ahead)
		if found == null and _means_the_hatch(from, ahead, HatchMouth.NEAR_M) \
				or found != null and found.id == "door_conning_tower_bridge" and _means_the_hatch(from, ahead, HatchMouth.MOUTH_M):
			found = stations.controls.ladder_bridge
		if found == null and stations.bridge.showing:
			found = stations.gun_in_sight(from, ahead)
	elif mode == Mode.GLASS:
		found = _glass
	elif mode != Mode.HOLD:
		found = null
	var lit := found if mode in [Mode.WALK, Mode.HOLD] and _setting("gameplay/hint_level", "full") != "off" else null
	if lit != _lit:
		if is_instance_valid(_lit):
			_lit.light_up(false)
		_lit = lit
		if lit != null:
			if lit.id == "gun_pipe":
				lit.also_lit = GunCrew.guns(stations.bridge.people())
			lit.light_up(true)
	if found != focused:
		focused = found
		Events.control_focused.emit(focused.id if focused != null else "", focused.title if focused != null else "")
	_show_label()


func _show_label() -> void:
	var next := {}
	if focused != null:
		next = {"id": focused.id, "name": focused.title, "verb": ControlTable.verb(focused.entry, Net.snapshot), "action": "interact",
			"detail": focused.words(_setting("gameplay/units", "naval") == "metric"), "next": ControlTable.next_step(focused.entry, Net.snapshot)}
		var steps: Dictionary = HandWork.now(focused.entry, Net.snapshot).get("steps", {})
		if not steps.is_empty():
			next.steps = steps
		if mode == Mode.GLASS:
			next.verb = "Mark target"
			next.detail = "Bearing %03d°. %s to step back" % [roundi(_glass_bearing()) % 360, Settings.key_name("station_exit")]
	if next == _label:
		return
	_label = next
	if next.is_empty():
		if UI.has_method("clear_control_label"):
			UI.call("clear_control_label")
	elif UI.has_method("show_control_label"):
		UI.call("show_control_label", next)


# ---------------------------------------------------------------- Telling the others

func _send_pose(delta: float) -> void:
	_pose_wait -= delta
	if _pose_wait > 0.0:
		return
	_pose_wait = POSE_EVERY
	var people: Node3D = stations.bridge.people() if mode == Mode.GUN else null
	var mount := GunMount.of(people, gunner.gun) if people != null else null
	if mount != null:  # friends see him at the gun
		Net.send_pose(CrewPose.pack(mount.gunner(people), -deg_to_rad(gunner.train), deg_to_rad(gunner.elevation), false, mode, int(gunner.gun == "light")))
		return
	Net.send_pose(CrewPose.pack(global_position, yaw, pitch, _eye < (STAND_EYE + CROUCH_EYE) * 0.5, mode,
		stations.controls.keys().find(held.id) if held != null else -1, _lamp.on))


func _exit_tree() -> void:
	_take_off_phones()
	RoomState.rooms = null
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
