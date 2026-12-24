class_name GunCrew
extends Node3D
## The men at the deck gun. They come up out of the gun hatch one after another when the gun is manned, train the gun on
## its target, load and fire it, and go below again. They live in the sea world, on the boat that is drawn there.

const TRAIN_MAX := 1.95        ## radians either side of the bow before the bridge is in the way
const TRAIN_SPEED := 0.32
const RISE_S := 1.8
const WALK := 1.3
const LOAD_S := 3.4            ## from the shot until the next round is home
const BREECH := Vector3(0.0, 0.84, 1.0)      ## where a gun has no mark of its own

## who, his place beside the gun (forward is -Z), whether he goes round with the gun, and when he comes up
const HANDS := [
	["seaman", Vector3(-0.60, 0.0, 0.30), true, 2.0],
	["leading_seaman", Vector3(0.60, 0.0, 0.30), true, 4.5],
	["torpedoman", Vector3(0.52, 0.0, 1.12), true, 8.0],
	["stoker", Vector3(-0.66, 0.0, 1.42), true, 11.0],
	["messenger", Vector3(0.95, 0.0, 1.75), false, 14.0],
]
const FLOOR := {"t_class": -0.22, "s_class": -0.35, "u_class": -0.41, "v_class": -0.35}
const HATCH := Vector3(-0.75, 0.0, 1.75)

var _gun: Node3D
var _floor := -0.35
var _breech := BREECH
var _men: Array[Dictionary] = []   # {body, up (0 below, 1 on deck), at}
var _since := 0.0                  # seconds since the gun was manned, or was left
var _manned := false
var _train := 0.0
var _turning := false
var _target := NAN                 # true bearing of the last shot or the target, degrees
var _fired := 100.0
var _round: MeshInstance3D


## The gun's crew of the boat drawn round `inside`, or null if she has no gun. Asking again costs nothing.
static func of(inside: Node3D) -> GunCrew:
	var boat := inside.get_parent() as BoatView if inside != null else null
	if boat == null or not boat.model.parts.has("gun"):
		return null
	var known := boat.get_node_or_null("GunCrew") as GunCrew
	if known == null:
		known = GunCrew.new()
		known.name = "GunCrew"
		known._gun = boat.model.parts.gun
		boat.add_child(known)
	return known


## The deck gun drawn outside, in a list, or nothing.
static func guns(inside: Node3D) -> Array:
	var crew := of(inside)
	return [crew._gun] if crew != null else []


## Whether somebody on the bridge looks at the gun. `from` and `ahead` are in the boat's inside places.
static func is_in_sight(inside: Node3D, from: Vector3, ahead: Vector3) -> bool:
	var crew := of(inside)
	if crew == null:
		return false
	var to := crew._gun.position + Vector3.UP * 0.8 - inside.position - from
	var along := to.dot(ahead)
	return along > 0.5 and along < 9.0 and (to - ahead * along).length() < 1.1


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	position = _gun.position


func fired(bearing_deg: float) -> void:
	_target = bearing_deg
	_fired = 0.0


func is_empty() -> bool:
	return _men.is_empty()


func step(delta: float, snapshot: Dictionary) -> void:
	var gun: Dictionary = snapshot.get("weapons", {}).get("gun", {})
	var boat: Dictionary = snapshot.get("boat", {})
	var manned: bool = gun.get("manned", false)
	if manned != _manned:
		_manned = manned
		_since = 0.0
	_since += delta
	_fired += delta
	if manned and _men.is_empty():
		_floor = _mark("layer", Vector3(0.0, FLOOR.get(str(boat.get("class_id", "")), -0.35), 0.0)).y
		_call_up(gun.get("ready", false))
	var gunner := Gunner.holder("deck")
	if gunner != 0:
		_train = _gun.rotation.y
	if _men.is_empty():
		if gunner == 0 and absf(_train) > 0.001:
			_turn_gun(0.0, delta)
		return
	for contact: Dictionary in snapshot.get("contacts", []):
		if contact.get("id") == gun.get("target") and contact.get("bearing_deg") != null:
			_target = contact.bearing_deg
	var want := 0.0
	if manned and not is_nan(_target):
		want = clampf(wrapf(-deg_to_rad(_target - boat.get("heading_deg", 0.0)), -PI, PI), -TRAIN_MAX, TRAIN_MAX)
	if gunner == 0 and _men[0].up >= 1.0 and _men[1].up >= 1.0:
		_turn_gun(want, delta)
	var anyone := false
	_breech = _mark("breech", BREECH)
	for i in _men.size():
		_work(i, delta)
		anyone = anyone or _men[i].up > 0.0
	_show_round()
	# Nobody swims for it: when the sea is over the casing they are below.
	if not manned and (not anyone or float(boat.get("depth_m", 0.0)) > 6.5):
		for man in _men:
			man.body.queue_free()
		_men.clear()
		_round.queue_free()
		_round = null
		_target = NAN


func _call_up(at_once: bool) -> void:
	for i in HANDS.size():
		var body := CrewBody.new()
		add_child(body)
		body.dress(HANDS[i][0])
		_men.append({"body": body, "up": 1.0 if at_once else 0.0, "at": _post(i) if at_once else HATCH, "yaw": 0.0})
		body.visible = at_once
	if at_once:
		_since = 100.0
	_round = _make_round()
	add_child(_round)


func _turn_gun(want: float, delta: float) -> void:
	_turning = absf(_train - want) > 0.002
	if _turning:
		_train = move_toward(_train, want, delta * TRAIN_SPEED)
		_gun.rotation.y = _train


## A place marked on the gun as it stands level, from the gun's own foot.
func _mark(called: String, instead: Vector3) -> Vector3:
	var found := _gun.find_child(called, true, false) as Node3D
	return _gun.global_transform.affine_inverse() * found.global_position if found != null else instead


func _post(i: int) -> Vector3:
	return (HANDS[i][1] as Vector3).rotated(Vector3.UP, _train) if HANDS[i][2] else HANDS[i][1]


func _work(i: int, delta: float) -> void:
	var man := _men[i]
	var body: CrewBody = man.body
	var called: bool = _manned and _since > HANDS[i][3]
	var leaving: bool = not _manned and _since > (HANDS.size() - 1 - i) * 1.1
	var goal := _post(i) if _manned or not leaving else HATCH
	var there := (man.at as Vector3).distance_to(goal) < 0.05
	body.hands = [null, null]
	body.stoop_more = 0.0
	body.crouched = false
	body.speed = 0.0
	if _manned:
		if called:
			man.up = move_toward(man.up, 1.0, delta / RISE_S)
	elif leaving and there:
		man.up = move_toward(man.up, 0.0, delta / RISE_S)
	body.visible = man.up > 0.0 and not (i == 0 and Gunner.holder("deck") != 0)      # a player has the gunlayer's place
	if not body.visible:
		return
	var way := goal - (man.at as Vector3)
	if man.up >= 1.0 and not there:
		man.at = (man.at as Vector3).move_toward(goal, delta * WALK)
		if way.length() > 0.25:
			body.speed = WALK
			man.yaw = lerp_angle(man.yaw, atan2(-way.x, -way.z), 1.0 - exp(-delta * 7.0))
	if way.length() <= 0.25:
		man.yaw = lerp_angle(man.yaw, _facing(i), 1.0 - exp(-delta * 7.0))
		if _manned:
			_busy(i, body)
	body.upright = Basis(Vector3.UP, man.yaw)
	body.basis = body.upright
	body.position = (man.at as Vector3) + Vector3(0.0, _floor - 1.75 * (1.0 - smoothstep(0.0, 1.0, man.up)), 0.0)
	body.move(delta)


func _facing(i: int) -> float:
	match i:
		2: return _train + 1.25          # the breech, on his left hand as he faces forward
		3: return _train - 1.05
		4: return 0.75
	return _train


func _on_gun(at: Vector3) -> Vector3:
	return _gun.global_transform * at


func _busy(i: int, body: CrewBody) -> void:
	match i:
		0, 1:
			# One lays, the other trains, each with both hands on his wheel.
			var side := -1.0 if i == 0 else 1.0
			var turn := Time.get_ticks_msec() * 0.004 if i == 0 or _turning else 0.0
			var hub := Vector3(side * 0.40, 0.66, -0.06)
			body.hands = [_on_gun(hub + Vector3(-0.10, sin(turn) * 0.05, cos(turn) * 0.05)), _on_gun(hub + Vector3(0.10, -sin(turn) * 0.05, -cos(turn) * 0.05))]
			body.stoop_more = 0.16
			body.look_pitch = -0.02
		2:
			body.hands = [_on_gun(_breech + Vector3(0.12, 0.04, -0.12)), null]
			body.stoop_more = 0.10
			body.look_pitch = -0.25
		3:
			var at := _round_at()
			var along := global_basis * _round_way()
			body.hands = [to_global(at) + along * 0.13, to_global(at) - along * 0.17]
			body.stoop_more = 0.12
			body.look_pitch = -0.2
		4:
			body.arms = ["hip", "loose"]
			body.look_yaw = 0.2
			if _fired > 0.8 and _fired < 2.0:
				body.hands = [to_global(_round_at()), null]
	if _fired < 0.25:
		body.shake(0.12, Vector2(0.0, 0.0))


## Where the next round is: in the loader's arms, then home in the breech, then handed to him by the last man.
func _round_at() -> Vector3:
	var held := Vector3(-0.30, 0.80, 1.24).rotated(Vector3.UP, _train)
	var home := _breech.rotated(Vector3.UP, _train)
	if _fired < 0.8:
		return home
	if _fired < 2.0:
		return Vector3(0.45, 0.80, 1.62).lerp(held, smoothstep(0.8, 2.0, _fired))
	if _fired < LOAD_S:
		return held.lerp(home, smoothstep(2.4, LOAD_S, _fired))
	return held


func _round_way() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _train)


func _show_round() -> void:
	_round.visible = _manned and _men[3].up >= 1.0 and (_men[3].at as Vector3).distance_to(_post(3)) < 0.3 and _fired > 0.8
	_round.position = _round_at()
	_round.rotation = Vector3(-PI / 2.0, _train, 0.0)


static func _make_round() -> MeshInstance3D:
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.66, 0.48, 0.20)
	brass.metallic = 0.9
	brass.roughness = 0.38
	var case := CylinderMesh.new()
	case.top_radius = 0.043
	case.bottom_radius = 0.050
	case.height = 0.46
	case.radial_segments = 16
	case.rings = 1
	case.material = brass
	var out := MeshInstance3D.new()
	out.mesh = case
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.44, 0.37, 0.16)
	paint.roughness = 0.55
	var nose := CylinderMesh.new()
	nose.top_radius = 0.008
	nose.bottom_radius = 0.041
	nose.height = 0.22
	nose.radial_segments = 16
	nose.rings = 1
	nose.material = paint
	var head := MeshInstance3D.new()
	head.mesh = nose
	head.position.y = 0.34
	out.add_child(head)
	return out
