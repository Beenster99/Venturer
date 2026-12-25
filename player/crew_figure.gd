class_name CrewFigure
extends Node3D
## One visible person: a friend, drawn from the positions they send, or a sailor at his work.
## Positions arrive about 15 times a second and are drawn slightly late, so they move smoothly.

const DELAY_S := 0.13
const WALK_SPEED := 1.25
const _GRIPPING: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
const TO_DOOR := 1.7
const DRY_S := 420.0      ## a soaked jersey takes this long to look dry again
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
var task := ""                   ## what he is busy at: "leak", "fire", "mend", or "" for a watch or a rest
var aim := Vector3.INF           ## the fire he plays his extinguisher on
var hurrying := false            ## called to trouble, or getting away from it
var opens_doors := false         ## goes through shut doors, shutting them behind him
var _strokes := 0.0
var _spray: GPUParticles3D
var _pair: Node3D
var _lamp: HandLamp
var _wet := Vector2.ZERO         ## how high his clothes are wet, and how wet they still are
var _water := 0.0                ## how deep he stands in it
var _smoke := 0.0
var _coughing := 0.0
var _next_cough := 3.0
var _look_round := randf()
var _settled := false             # he knows what is around the place he stands at
var manner := Manner.new()
var _aside := Vector3.ZERO       ## how far he has stepped out of a player's way
var _aside_to := Vector3.ZERO
var going := Vector3.ZERO        ## a friend's pace
var _makes_way := 0.0            ## seconds until he steps back
var _passer: Array = []          ## who he makes way for: [where, going]

## Every player aboard, as [where he stands, how fast he goes], and where the sailors stand. Kept up by the crew.
static var passers: Array = []
static var standing := {}

const PASSING_S := 1.6           ## he sees somebody coming this long before they reach him
const ROOM_TO_PASS := 0.52
const SIDE_STEP := 0.85          ## metres a second


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(body)


# ---------------------------------------------------------------- A friend

func become_player(called: String, id: int, who: String) -> void:
	player_name = called
	peer_id = id
	add_to_group("players")
	body.dress(who)


func place(at: Transform3D) -> void:
	position = at.origin
	_aside = Vector3.ZERO
	_aside_to = Vector3.ZERO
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
	going = Vector3(moved.x, 0.0, moved.z)
	position = pose.at
	# The head turns first; the feet follow when it has gone far enough, or when they walk.
	var walking := Vector2(moved.x, moved.z).length() > 0.25
	var off := wrapf(pose.yaw - rotation.y, -PI, PI)
	if walking or absf(off) > 0.9 or _hand != Vector3.INF or pose.mode in [LocalPlayer.Mode.GLASS, LocalPlayer.Mode.GUN, LocalPlayer.Mode.BINOCULARS]:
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
	elif pose.mode == LocalPlayer.Mode.GUN:
		var mount := GunMount.of(get_parent() as Node3D, "light" if pose.control == 1 else "deck")
		if mount != null:
			body.hands = mount.grips()
			body.stoop_more = 0.14
	elif pose.mode == LocalPlayer.Mode.PANEL:
		body.look_pitch = -0.6
		body.hands = [null, _in_front(0.16, 1.02, 0.42)]
	elif _hand != Vector3.INF:
		_reach_for(_hand)
	_raise_pair(pose.mode == LocalPlayer.Mode.BINOCULARS, pose.yaw, pose.pitch)
	_carry_lamp(pose.get("lamp", false), pose.yaw, pose.pitch)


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
	place(at)
	body.stance = stance
	if not work.is_empty():
		_grip_size = wheel_size(work[0].part)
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
			_aside = Vector3.ZERO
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


func is_off_watch() -> bool:
	return _off_watch


## Where he works when he has the watch.
func post_at() -> Vector3:
	return _post.at.origin if not _post.is_empty() else _place.origin


func berth() -> Vector3:
	return _berth.origin


func move_berth(to: Transform3D) -> void:
	_berth = to
	if _off_watch:
		go_to(to, [] as Array[BoatControl])


## Where he is, or is on his way to.
func bound_for() -> Vector3:
	return _place.origin


func _settle(at: Transform3D, stance: String, work: Array, grip: BoatControl) -> void:
	_settled = false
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
func go_to(place: Transform3D, work: Array[BoatControl], busy := false, what := "") -> void:
	_path = plan.path(position, place.origin)
	if _path.is_empty():
		return
	task = what
	_place = place
	_stance = "stand"
	_work = work
	_grip_size = wheel_size(work[0].part) if busy and not work.is_empty() else 0.0
	_grip = work[0] if _grip_size > 0.0 else null
	_doing = COMING


## A shut door ahead stops him, and he waits a moment for a player in his way.
func _is_held_up(delta: float) -> bool:
	if plan == null:
		return false
	body.crouched = plan.must_stoop(position)
	if _smoke > 0.45 and _water < 0.5:
		body.crouched = true  # it is thinner near the plates
	var door := plan.door_ahead(position.z, _path[0].z)
	if door != null:
		if not opens_doors:
			return true
		door.let_by()
		if not door.is_open_enough():
			return true
	if _makes_way > 0.0 or _is_met():
		_held_up += delta
		return _held_up < 2.5  # then he squeezes past
	_held_up = maxf(0.0, _held_up - delta * 0.5)
	return false


## Whether a player stands in front of him, or comes towards him.
func _is_met() -> bool:
	var ahead := position + (_path[0] - position).normalized() * 0.5
	return passers.any(func(p: Array) -> bool: return p[0].distance_to(ahead) < 0.45)


## Steps out of the way of a player coming through, with his back to the side of the boat, and steps back after them.
func _make_way(delta: float) -> void:
	_makes_way = maxf(0.0, _makes_way - delta)
	var coming := _who_comes(position)
	if coming.is_empty() and _aside != Vector3.ZERO:
		coming = _who_comes(position + _aside)
	if not coming.is_empty():
		_passer = coming
		if _makes_way <= 0.0 or (_aside - _aside_to).length() < 0.02:
			_aside_to = _room_beside()
		if _aside_to != Vector3.ZERO:
			_makes_way = 0.9
	elif _makes_way <= 0.0:
		_aside_to = Vector3.ZERO
	if _aside == _aside_to:
		return
	var before := _aside
	_aside = _aside.move_toward(_aside_to, delta * SIDE_STEP)
	if _path.is_empty() or _makes_way > 0.0:
		var step := Basis(Vector3.UP, rotation.y).inverse() * (_aside - before) / maxf(delta, 0.001)
		body.speed = -step.z
		body.sideways = step.x


## The player who will brush against him within the next second or so, or who stands on his toes.
func _who_comes(home: Vector3) -> Array:
	for p: Array in passers:
		var to: Vector3 = home - p[0]
		if absf(to.y) > 1.0:
			continue
		to.y = 0.0
		if to.length() < ROOM_TO_PASS * 0.75:
			return p
		var pace: float = p[1].length()
		if pace > 0.4 and to.dot(p[1]) > 0.0 and to.length() < pace * PASSING_S and _off_line(home, p) < ROOM_TO_PASS:
			return p
	return []


## How far a place is from the way a player is about to go.
static func _off_line(at: Vector3, p: Array) -> float:
	var from := Vector2(p[0].x, p[0].z)
	return Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), from, from + Vector2(p[1].x, p[1].z) * 2.6).distance_to(Vector2(at.x, at.z))


## Whether he would have to cross in front of them to get there.
func _crosses(to: Vector3) -> bool:
	var going: Vector3 = _passer[1]
	var here := going.cross(position + _aside - _passer[0]).y / maxf(going.length(), 0.1)
	return absf(here) > 0.12 and here * going.cross(to - _passer[0]).y < 0.0


## The nearest floor that leaves them room, as a step from where he belongs. Working men only shift as far as they can reach.
func _room_beside() -> Vector3:
	var too_late := 0.06 if position.distance_to(_passer[0]) > 1.6 else 0.4       # to step across in front of them
	var busy := _path.is_empty() and (_grip != null or task != "")
	var others: Array[Vector3] = []
	for one: CrewFigure in standing:
		if one != self and one.position.distance_to(position) < 2.0:
			others.append(one.position)
	var step := plan.step_aside(position, 0.36 if busy else 1.1, others, func(at: Vector3) -> float: return maxf(0.0, ROOM_TO_PASS - _off_line(at, _passer)) + (too_late if _crosses(at) else 0.0))
	# He makes himself thin against the side.
	var to := position + step
	var line := Geometry2D.get_closest_point_to_segment(Vector2(to.x, to.z), Vector2(_passer[0].x, _passer[0].z), Vector2(_passer[0].x + _passer[1].x * 2.6, _passer[0].z + _passer[1].z * 2.6))
	var off := Vector3(to.x - line.x, 0.0, to.z - line.y)
	if off.length() > 0.02 and off.length() < ROOM_TO_PASS and not busy:
		step += off.normalized() * minf(0.09, ROOM_TO_PASS - off.length())
	return step


func _walk(delta: float) -> void:
	_settled = false
	body.weight = 0.0
	body.stoop_more = 0.0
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
	var pace := WALK_SPEED * (1.35 if hurrying else 1.0) * RoomState.pace(_water) * clampf(1.2 - absf(off), 0.15, 1.0)
	body.speed = pace
	body.sideways = 0.0
	body.look_yaw = clampf(off, -0.8, 0.8)
	body.look_pitch = -0.1
	_carry_lamp(RoomState.is_dark(position), rotation.y, -0.25)
	position = position.move_toward(Vector3(_path[0].x, position.y, _path[0].z), delta * pace)
	position.y = move_toward(position.y, _path[0].y, delta * 0.4)


func _attend(delta: float) -> void:
	position = position.lerp(_place.origin, 1.0 - exp(-delta * 5.0))
	var facing := _place.basis.get_euler().y
	var stepped := clampf(_aside.length() / 0.25, 0.0, 1.0) if _grip == null and task == "" else 0.0
	if stepped > 0.0:
		facing = lerp_angle(facing, atan2(_aside.x, _aside.z), stepped * 0.8)      # his back to the side, his front to the gangway
	rotation.y = lerp_angle(rotation.y, facing, 1.0 - exp(-delta * 4.0))
	body.stance = "stand" if stepped > 0.2 and _stance == "lean" else _stance
	body.speed = 0.0
	body.sideways = 0.0
	if not _settled:
		_settled = true
		manner.settle(_place, _stance == "sit", _work, get_tree())
	manner.attend(delta, self)
	body.breathing = manner.breathing
	body.stoop_more = manner.stoop
	body.weight = manner.weight if _grip == null else 0.0
	body.arms = manner.arms
	var focus := manner.focus
	if focus == Vector3.INF:
		focus = _work[0].part.global_position + Vector3.UP * 0.25 if not _work.is_empty() else _in_front(0.0, 1.45, 2.0)
	if stepped > 0.5 and _makes_way > 0.0 and not _passer.is_empty():
		focus = _passer[0] + Vector3.UP * EYE_M
	var way := to_local(focus) - to_local(body.eyes())
	body.look_yaw = atan2(-way.x, -way.z)
	if absf(body.look_yaw) > 1.9:
		body.look_yaw = 0.0
	body.look_pitch = clampf(atan2(way.y, Vector2(way.x, way.z).length()) * 0.8, -0.7, 0.75) - 0.22 * sin(manner.nod * PI)

	_carry_lamp(task != "" and RoomState.is_dark(position), rotation.y + body.look_yaw, body.look_pitch)
	if task in ["leak", "fire", "mend"]:
		_labour(delta)
	elif _grip != null:
		body.flat = _GRIPPING
		# Both hands on the wheel; it turns in them, and they shift back when it has gone far enough.
		var hub := _grip.part.global_position
		var angle := pingpong(_grip.angle() + 0.5, 1.0) - 0.5
		var across := global_transform.basis.x
		for side in 2:
			var out := -1.0 if side == 0 else 1.0
			body.hands[side] = hub + (across * cos(angle) * out + Vector3.UP * sin(angle) * out) * _grip_size + Vector3.UP * 0.03
	elif _stance == "lean" or stepped > 0.2:
		body.hands = [null, null]
	else:
		body.hands = manner.hands.duplicate()
		body.flat = manner.flat


## Work that can be seen to be work: a spanner on a flange, a hand pump of an extinguisher, a repair on the bench.
func _labour(delta: float) -> void:
	_strokes = fposmod(_strokes + delta * (0.55 if task == "leak" else 0.8), 1.0)
	body.flat = _GRIPPING
	body.crouched = false
	body.weight = 0.0
	body.breathing = maxf(body.breathing, 1.9)
	if task == "fire":
		var at := aim if aim != Vector3.INF else _in_front(0.0, 0.4, 2.2)
		var way := to_local(at)
		way.y = 0.0
		way = way.normalized() if way.length() > 0.1 else Vector3.FORWARD
		var side := Vector3(-way.z, 0.0, way.x)
		# The cylinder under one arm, the nozzle in the other hand, sweeping across the foot of the fire.
		var sweep := sin(_strokes * TAU) * 0.10
		body.hands = [global_transform * (way * 0.24 - side * 0.13 + Vector3.UP * 1.02), global_transform * (way * 0.42 + side * (0.10 + sweep) + Vector3.UP * 1.12)]
		body.stoop_more = 0.16
		body.look_yaw = clampf(atan2(-way.x, -way.z), -1.2, 1.2)
		body.look_pitch = -0.35
		_play_on(at, body.hands[1])
		return
	if _work.is_empty():
		return
	var part := _work[0].part.global_position
	var low := part.y - position.y
	body.crouched = low < 0.75
	body.stoop_more = clampf((1.25 - low) * 0.45, 0.0, 0.4)
	# One hand steadies him against the pipe. The other hauls the spanner round and goes back for another bite.
	var haul := smoothstep(0.0, 0.62, _strokes) - smoothstep(0.70, 1.0, _strokes)
	var swing := lerpf(-0.7, 0.6, haul)
	var across := global_transform.basis.x
	var arm := 0.20 if task == "leak" else 0.11
	body.hands = [part - across * 0.10 + Vector3.UP * 0.07, part + (across * cos(swing) + Vector3.UP * sin(swing)) * arm + global_transform.basis.z * 0.05]
	body.look_yaw = clampf(body.look_yaw, -0.6, 0.6)
	if _strokes < delta * 0.6 and body.visible:
		RoomState.sound("spanner", part, -8.0)


func _play_on(at: Vector3, from: Vector3) -> void:
	if _spray == null:
		_spray = _make_spray()
		add_child(_spray)
		RoomState.sound("extinguisher", from)
	_spray.emitting = body.visible
	_spray.global_transform = Transform3D(Basis.looking_at((at - from).normalized() + Vector3.UP * 0.12), from)


static func _make_spray() -> GPUParticles3D:
	var out := GPUParticles3D.new()
	out.amount = 70
	out.lifetime = 0.75
	out.local_coords = false
	out.visibility_aabb = AABB(Vector3(-3, -3, -4), Vector3(6, 6, 8))
	var how := ParticleProcessMaterial.new()
	how.direction = Vector3.FORWARD
	how.spread = 5.0
	how.initial_velocity_min = 4.0
	how.initial_velocity_max = 5.0
	how.gravity = Vector3(0.0, -3.5, 0.0)
	how.scale_min = 0.5
	how.scale_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(1.0, 1.0))
	how.scale_curve = CurveTexture.new()
	how.scale_curve.curve = grow
	var fade := Gradient.new()
	fade.colors = [Color(1, 1, 1, 0.34), Color(1, 1, 1, 0.0)]
	how.color_ramp = GradientTexture1D.new()
	how.color_ramp.gradient = fade
	out.process_material = how
	var puff := QuadMesh.new()
	puff.size = Vector2(0.30, 0.30)
	var look := StandardMaterial3D.new()
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.vertex_color_use_as_albedo = true
	look.albedo_color = Color(0.86, 0.88, 0.88)
	look.roughness = 1.0
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.gradient = Gradient.new()
	soft.gradient.colors = [Color.WHITE, Color(1, 1, 1, 0)]
	look.albedo_texture = soft
	puff.material = look
	out.draw_pass_1 = puff
	return out


## A lamp in his left hand, or hung on his chest when both are busy.
## Binoculars at his eyes, a hand round each barrel.
func _raise_pair(raised: bool, yaw: float, pitch: float) -> void:
	if _pair == null:
		if not raised:
			return
		_pair = Binoculars.model()
		add_child(_pair)
	_pair.visible = raised
	if not raised:
		return
	var way := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var at := body.eyes() + way * Vector3(0.0, -0.026, -0.042)
	_pair.global_transform = Transform3D(way, at)
	for side in 2:
		var out := -1.0 if side == 0 else 1.0
		body.hands[side] = at + way * Vector3(out * 0.088, -0.022, -0.088)


func _carry_lamp(lit: bool, yaw: float, pitch: float) -> void:
	if _lamp == null:
		if not lit:
			return
		_lamp = HandLamp.new()
		add_child(_lamp)
	_lamp.on = lit
	if not lit:
		return
	var hung := task != ""
	if not hung and body.hands[0] == null:
		body.hands[0] = _in_front(-0.17, 1.12, 0.36)
		body.flat = body.flat.duplicate()
		body.flat[0] = Vector3.ZERO
	var at := body.chest() if hung else body.palm(0) + Vector3.UP * 0.02
	_lamp.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch - 0.05), at)


## Water, smoke and what they do to him. Friends and sailors alike.
func _suffer(delta: float) -> void:
	_look_round -= delta
	if _look_round <= 0.0:
		_look_round = 0.25
		_water = RoomState.depth_at(position)
		_smoke = RoomState.smoke_at(position, 1.1 if body.crouched else 1.6)
	if _water > _wet.x or (_water > 0.03 and _wet.y < 0.5):
		_wet = Vector2(maxf(_water, _wet.x if _wet.y > 0.3 else 0.0), 1.0)
	elif _water < _wet.x - 0.02:
		_wet.y = maxf(0.0, _wet.y - delta / DRY_S)
		if _wet.y == 0.0:
			_wet.x = 0.0
	body.soaked = _wet
	if _water > 0.05 and body.visible:
		RoomState.wade(position, Vector2(body.speed, body.sideways).length())
	_coughing = maxf(0.0, _coughing - delta)
	if _smoke > 0.22:
		_next_cough -= delta * (0.6 + _smoke)
		if _next_cough <= 0.0:
			_next_cough = randf_range(4.0, 11.0)
			_coughing = 1.5
			body.shake(0.22, Vector2(0.0, 0.5))
			if body.visible:
				RoomState.sound("cough", body.eyes())
	if _coughing > 0.0 and task == "":
		body.hands[1] = body.eyes() + global_transform.basis * Vector3(0.02, -0.075, -0.07)
		body.flat = body.flat.duplicate()
		body.flat[1] = Vector3.ZERO
		body.stoop_more = maxf(body.stoop_more, 0.18)


## The boat is shaken by a depth charge that burst in this direction.
func feel(shock: float, way: Vector3) -> void:
	if peer_id != 0 or _doing == AWAY:
		return
	manner.feel(shock, way)
	var push := global_basis.inverse() * -way
	body.shake(shock * (0.45 if body.stance == "sit" else 1.0) * randf_range(0.7, 1.15), Vector2(push.x, -push.z))


## The radius to hold a wheel by, or 0 for anything smaller than two hands.
static func wheel_size(part: Node3D) -> float:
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
	else:
		position -= _aside
		if _path.is_empty():
			_attend(delta)
		else:
			_walk(delta)
		if plan != null and _stance != "sit":
			_make_way(delta)
		position += _aside
	_suffer(delta)
	if _spray != null and (task != "fire" or not _path.is_empty()):
		_spray.queue_free()
		_spray = null
	var boat: Dictionary = Net.snapshot.get("boat", {})
	var lean := Basis(Vector3.UP, -rotation.y) * Basis(Vector3.RIGHT, -deg_to_rad(boat.get("pitch_deg", 0.0))) \
		* Basis(Vector3.BACK, deg_to_rad(boat.get("roll_deg", 0.0))) * Basis(Vector3.UP, rotation.y)
	body.upright = lean if body.stance == "stand" else Basis.IDENTITY
	if body.visible:
		body.move(delta)
