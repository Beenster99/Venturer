class_name CrewFigure
extends Node3D
## One visible person: a friend, drawn from the positions they send, or a sailor at his work.
## Positions arrive about 15 times a second and are drawn slightly late, so they move smoothly.

const DELAY_S := 0.13
const WALK_SPEED := 1.25
const TO_DOOR := 1.7
const EYE_M := 1.62

enum { STAYING, GOING, AWAY, COMING }

var player_name := ""
var peer_id := 0
var body := CrewBody.new()

var _past: Array = []      # [time, pose]
var _hand := Vector3.INF
var _drawn_at := Vector3.INF

var _place := Transform3D.IDENTITY
var _stance := "stand"
var _work: Array[BoatControl] = []
var _grip: BoatControl = null
var _grip_size := 0.0
var _door := Vector3.ZERO
var _aisle := 0.0
var _path: Array[Vector3] = []
var plan: DeckPlan = null       ## the boat's floor, for a man who may be sent anywhere
var _held_up := 0.0
var _post := {}                  ## {at, stance, work, grip}: where he belongs, once he has somewhere to go when relieved
var _berth := Transform3D.IDENTITY
var _off_watch := false
var _doing := STAYING
var _wait := 0.0
var _glance := 0.0
var _glancing := false
var _look_at := Vector3.INF


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(body)


# ---------------------------------------------------------------- A friend

func become_player(called: String, id: int, who: String) -> void:
	player_name = called
	peer_id = id
	body.dress(who)


func place(at: Transform3D) -> void:
	position = at.origin
	rotation = Vector3(0.0, at.basis.get_euler().y, 0.0)


func follow(pose: Dictionary, hand: Vector3) -> void:
	_past.append([Time.get_ticks_msec() / 1000.0, pose])
	_hand = hand
	if _past.size() > 12:
		_past.pop_front()


## The pose to draw now, between two that arrived.
func present() -> Dictionary:
	if _past.is_empty():
		return {}
	var now := Time.get_ticks_msec() / 1000.0 - DELAY_S
	while _past.size() > 2 and _past[1][0] < now:
		_past.pop_front()
	var a: Array = _past[0]
	var b: Array = _past[-1] if _past.size() < 2 else _past[1]
	if b[0] <= a[0]:
		return b[1]
	var t := clampf((now - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var out: Dictionary = b[1].duplicate()
	out.at = (a[1].at as Vector3).lerp(b[1].at, t)
	out.yaw = lerp_angle(a[1].yaw, b[1].yaw, t)
	out.pitch = lerpf(a[1].pitch, b[1].pitch, t)
	return out


func _draw_friend(delta: float) -> void:
	var pose := present()
	if pose.is_empty():
		return
	var moved: Vector3 = Vector3.ZERO if _drawn_at == Vector3.INF else (pose.at - _drawn_at) / maxf(delta, 0.001)
	if moved.length() > 6.0:
		moved = Vector3.ZERO  # put somewhere else, not walked there
	_drawn_at = pose.at
	position = pose.at
	# The head turns first; the feet follow when it has gone far enough, or when they walk.
	var walking := Vector2(moved.x, moved.z).length() > 0.25
	var off := wrapf(pose.yaw - rotation.y, -PI, PI)
	if walking or absf(off) > 0.9 or _hand != Vector3.INF or pose.mode == LocalPlayer.Mode.GLASS:
		rotation.y += off * (1.0 - exp(-delta * 7.0))
	var local := Basis(Vector3.UP, rotation.y).inverse() * moved
	body.speed = -local.z
	body.sideways = local.x
	body.crouched = pose.crouched
	body.look_yaw = wrapf(pose.yaw - rotation.y, -PI, PI)
	body.look_pitch = pose.pitch
	body.hands = [null, null]
	if pose.mode == LocalPlayer.Mode.PERISCOPE:
		body.look_pitch = 0.0
		body.hands = [_in_front(-0.27, 1.38, 0.34), _in_front(0.27, 1.38, 0.34)]
	elif pose.mode == LocalPlayer.Mode.GLASS:
		body.hands = [_in_front(-0.12, 1.50, 0.42), _in_front(0.12, 1.50, 0.42)]
	elif pose.mode == LocalPlayer.Mode.PANEL:
		body.look_pitch = -0.6
		body.hands = [null, _in_front(0.16, 1.02, 0.42)]
	elif _hand != Vector3.INF:
		_reach_for(_hand)


func _in_front(right: float, up: float, ahead: float) -> Vector3:
	return global_transform * Vector3(right, up, -ahead)


func _reach_for(point: Vector3) -> void:
	var side := 1 if to_local(point).x > -0.05 else 0
	body.hands[side] = point


# ---------------------------------------------------------------- A sailor

## work: the controls he looks after. door: where he goes when somebody relieves him. aisle: the clear way there, across the boat.
func stand_at(at: Transform3D, stance: String, who: String, work: Array[BoatControl], door: Vector3, aisle: float) -> void:
	body.dress(who)
	_place = at
	_stance = stance
	_work = work
	_door = door
	_aisle = aisle
	_glance = randf_range(2.0, 7.0)
	place(at)
	body.stance = stance
	if not work.is_empty():
		_grip_size = _wheel_size(work[0].part)
		if _grip_size > 0.0:
			_grip = work[0]


func is_here() -> bool:
	return _doing != AWAY


## Somebody has taken his place, or nobody has it any more.
func relieve(relieved: bool, at_once := false) -> void:
	if not _post.is_empty():
		if relieved != _off_watch:
			_change_watch(relieved)
		return
	if relieved == (_doing in [GOING, AWAY]):
		return
	if at_once:
		_doing = AWAY if relieved else STAYING
		visible = not relieved
		place(_place)
		body.stance = _stance
		return
	visible = true
	# Along the clear way down the boat, then square to the door.
	var turn_out := Vector3(_door.x, _door.y, _door.z - TO_DOOR)
	var turn_in := Vector3(_aisle, _place.origin.y, _place.origin.z) if _place.origin.z < turn_out.z - 0.4 else turn_out
	if relieved:
		_path = [turn_in, turn_out, _door]
		_doing = GOING
	else:
		if _doing == AWAY:
			position = _door
		_path = [turn_out, turn_in, _place.origin]
		if _doing == GOING:
			_path = [turn_in, _place.origin]
		_doing = COMING


## Gives him somewhere to be when a player has his place, so that he walks there instead of leaving the scene.
func give_berth(berth: Transform3D, floor_plan: DeckPlan) -> void:
	_off_watch = _doing in [GOING, AWAY]
	plan = floor_plan
	_post = {"at": _place, "stance": _stance, "work": _work.duplicate(), "grip": _grip, "size": _grip_size}
	_berth = berth
	if _doing == AWAY:
		_doing = STAYING
		visible = true
		place(berth)
		_settle(berth, "stand", [], null)
	elif _doing != STAYING:
		_change_watch(_off_watch)


func _settle(at: Transform3D, stance: String, work: Array, grip: BoatControl) -> void:
	_place = at
	_stance = stance
	_work = []
	_work.assign(work)
	_grip = grip


func _change_watch(relieved: bool) -> void:
	_off_watch = relieved
	var no_work: Array[BoatControl] = []
	go_to(_berth if relieved else _post.at, no_work)
	if not relieved:
		_settle(_post.at, _post.stance, _post.work, _post.grip)
		_grip_size = _post.size


## Walks to another place of work, by way of the open doors.
func go_to(place: Transform3D, work: Array[BoatControl], busy := false) -> void:
	_path = plan.path(position, place.origin)
	if _path.is_empty():
		return
	_place = place
	_stance = "stand"
	_work = work
	_grip_size = _wheel_size(work[0].part) if busy and not work.is_empty() else 0.0
	_grip = work[0] if _grip_size > 0.0 else null
	_glancing = false
	_doing = COMING


## A shut door ahead stops him, and he waits a moment for a player in his way.
func _is_held_up(delta: float) -> bool:
	if plan == null:
		return false
	body.crouched = plan.must_stoop(position)
	if plan.door_ahead(position.z, _path[0].z) != null:
		return true
	var player := get_tree().get_first_node_in_group("local_player") as Node3D
	var ahead := position + (_path[0] - position).normalized() * 0.5
	if player != null and player.global_position.distance_to(ahead) < 0.45:
		_held_up += delta
		return _held_up < 2.5  # then he squeezes past
	_held_up = maxf(0.0, _held_up - delta * 0.5)
	return false


func _walk(delta: float) -> void:
	body.stance = "stand"
	body.hands = [null, null]
	if _is_held_up(delta):
		body.speed = 0.0
		return
	var to := _path[0] - position
	to.y = 0.0
	if to.length() < 0.10:
		_path.pop_front()
		if _path.is_empty():
			body.speed = 0.0
			body.crouched = false
			if _doing == GOING:
				_doing = AWAY
				visible = false
			else:
				_doing = STAYING
				body.stance = _stance
		return
	var off := wrapf(atan2(-to.x, -to.z) - rotation.y, -PI, PI)
	rotation.y += clampf(off, -delta * 4.0, delta * 4.0)
	var pace := WALK_SPEED * clampf(1.2 - absf(off), 0.15, 1.0)
	body.speed = pace
	body.sideways = 0.0
	body.look_yaw = clampf(off, -0.8, 0.8)
	body.look_pitch = -0.1
	position = position.move_toward(Vector3(_path[0].x, position.y, _path[0].z), delta * pace)
	position.y = move_toward(position.y, _path[0].y, delta * 0.4)


func _attend(delta: float) -> void:
	position = position.lerp(_place.origin, 1.0 - exp(-delta * 5.0))
	rotation.y = lerp_angle(rotation.y, _place.basis.get_euler().y, 1.0 - exp(-delta * 4.0))
	body.speed = 0.0
	body.sideways = 0.0
	_glance -= delta
	if _glance <= 0.0:
		_glancing = not _glancing
		_glance = randf_range(1.0, 2.6) if _glancing else randf_range(4.0, 14.0)
		_look_at = Vector3.INF
		if _glancing:
			var others := get_tree().get_nodes_in_group("crew_eyes").filter(func(n: Node) -> bool: return n != self and n.visible)
			var player := get_tree().get_first_node_in_group("local_player") as Node3D
			if player != null and (others.is_empty() or randf() < 0.4):
				_look_at = player.global_position + Vector3.UP * 1.6
			elif not others.is_empty():
				_look_at = others.pick_random().body.eyes()
		elif _work.size() > 1:
			_look_at = _work.pick_random().part.global_position
	var focus := _look_at
	if focus == Vector3.INF:
		focus = _work[0].part.global_position + Vector3.UP * 0.25 if not _work.is_empty() else _in_front(0.0, 1.45, 2.0)
	var way := to_local(focus) - to_local(body.eyes())
	body.look_yaw = atan2(-way.x, -way.z)
	if absf(body.look_yaw) > 1.9:
		body.look_yaw = 0.0
	body.look_pitch = atan2(way.y, Vector2(way.x, way.z).length()) * 0.8

	body.hands = [null, null]
	if _grip != null:
		# Both hands on the wheel; it turns in them, and they shift back when it has gone far enough.
		var hub := _grip.part.global_position
		var angle := pingpong(_grip.angle() + 0.5, 1.0) - 0.5
		var across := global_transform.basis.x
		for side in 2:
			var out := -1.0 if side == 0 else 1.0
			body.hands[side] = hub + (across * cos(angle) * out + Vector3.UP * sin(angle) * out) * _grip_size + Vector3.UP * 0.03
	elif not _work.is_empty() and not _glancing and _stance != "lean":
		_wait -= delta
		if _wait < -4.0:
			_wait = randf_range(3.0, 9.0)
		if _wait < 0.0:
			var near := _work[0].part.global_position
			if near.distance_to(global_position + Vector3.UP * (1.0 if _stance == "sit" else 1.35)) < 0.85:
				_reach_for(near)


## The radius to hold a wheel by, or 0 for anything smaller than two hands.
static func _wheel_size(part: Node3D) -> float:
	var box := AABB()
	for mesh: Node in [part] + part.find_children("*", "MeshInstance3D", true, false):
		if mesh is MeshInstance3D:
			var own: AABB = (part.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
			box = own if box.size == Vector3.ZERO else box.merge(own)
	var across := box.size[box.size.max_axis_index()]
	return across * 0.46 if across > 0.24 else 0.0


# ---------------------------------------------------------------- Both

func _ready() -> void:
	add_to_group("crew_eyes")


## Set by the crew: nobody can see into the room he is in, so there is no need to draw or move his limbs.
func hide_from_view(hidden: bool) -> void:
	body.visible = not hidden


func _process(delta: float) -> void:
	if _doing == AWAY:
		return
	if peer_id != 0:
		_draw_friend(delta)
	elif _path.is_empty():
		_attend(delta)
	else:
		_walk(delta)
	var boat: Dictionary = Net.snapshot.get("boat", {})
	var lean := Basis(Vector3.UP, -rotation.y) * Basis(Vector3.RIGHT, -deg_to_rad(boat.get("pitch_deg", 0.0))) \
		* Basis(Vector3.BACK, deg_to_rad(boat.get("roll_deg", 0.0))) * Basis(Vector3.UP, rotation.y)
	body.upright = lean if body.stance == "stand" else Basis.IDENTITY
	if body.visible:
		body.move(delta)
