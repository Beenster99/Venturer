class_name Manner
extends RefCounted
## How a sailor carries himself while he stands or sits at his place: which leg he rests on, what his hands do, where he
## looks, and how he takes depth charges, great depth, silent running and red light. It decides; CrewBody does the moving.

const REACH := 0.60             ## a hand rests on something no further than this from the shoulder
const SEES_DIALS := 2.4
const NEAR := 2.0               ## a player this close is noticed
const WARY_S := 45.0            ## how long he stays tense after a depth charge
const HOLDS_ON_S := 5.0

## What a man does with his arms when nothing presses: [left, right]. "rest" is a hand on a wheel or fitting within reach.
const AT_EASE := [["rest", "loose"], ["loose", "rest"], ["rest", "hip"], ["hip", "rest"], ["rest", "rest"], ["folded", "folded"],
	["behind", "behind"], ["loose", "belt"], ["belt", "hip"], ["hip", "loose"]]
const TENSE := [["rest", "rest"], ["rest", "belt"], ["belt", "rest"], ["rest", "loose"], ["loose", "rest"]]

var arms: Array = ["loose", "loose"]
var hands: Array = [null, null]  ## world points to rest a hand on, or null
var flat: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  ## which way that thing faces, where the palm lies flat on it
var weight := 0.0
var stoop := 0.0
var breathing := 1.0
var focus := Vector3.INF         ## what he looks at now
var nod := 0.0                   ## 1 at the start of a nod to somebody, dying away

var _place := Transform3D.IDENTITY
var _seated := false
var _dials: Array[Node3D] = []
var _rests: Array = [[], []]     # for each hand, [world point, the way it faces or zero for something to grip]
var _next_posture := 0.0
var _next_look := 0.0
var _wary := 0.0
var _holding := 0.0
var _hushed := false
var _blast := Vector3.ZERO
var _met := {}                   # those near him: instance id -> seconds until he looks at them again


## Finds what is around his place. Done once each time he comes to one.
func settle(at: Transform3D, seated: bool, work: Array[BoatControl], tree: SceneTree) -> void:
	_place = at
	_seated = seated
	_dials.clear()
	_rests = [[], []]
	_next_posture = 0.0
	_next_look = randf_range(0.5, 3.0)
	var eyes := at * Vector3(0.0, 1.25 if seated else 1.6, 0.0)
	for dial: Node3D in tree.get_nodes_in_group("dials"):
		var way := at.basis.inverse() * (dial.global_position - eyes)
		if way.length() < SEES_DIALS and -way.z > absf(way.x) * 0.45:
			_dials.append(dial)
	for control: BoatControl in work:
		if _dials.size() < 3:
			_dials.append(control.part)
	for control: BoatControl in tree.get_nodes_in_group("fittings"):
		if not control.usable() or control.entry.get("kind") == "surface":
			continue
		if control.part.global_position.distance_to(at.origin) < 2.0:
			_consider(control.part)
	_feel_around(tree)


## Bench tops, casings, rails and the hull itself: whatever solid thing a hand would come to rest on.
func _feel_around(tree: SceneTree) -> void:
	var space := tree.root.get_world_3d().direct_space_state
	for side in 2:
		var out := -1.0 if side == 0 else 1.0
		for ahead: float in [0.24, 0.34, 0.44]:
			for across: float in [0.18, 0.32]:
				_touch(space, side, Vector3(out * across, 1.12 if _seated else 1.34, -ahead), Vector3.DOWN, 0.44, 0.7)
		if _seated:
			continue
		for height: float in [1.08, 1.24]:
			for way: Vector3 in [Vector3(out, 0.0, -0.5), Vector3(out * 0.35, 0.0, -1.0)]:
				_touch(space, side, Vector3(out * 0.12, height, 0.0), way.normalized(), 0.58, 0.45)


func _touch(space: PhysicsDirectSpaceState3D, side: int, from: Vector3, way: Vector3, reach: float, flat: float) -> void:
	var start := _place * from
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + _place.basis * way * reach, 1))
	if hit.is_empty() or hit.collider is RigidBody3D or (hit.normal as Vector3).dot(_place.basis * -way) < flat \
			or start.distance_to(hit.position) < 0.05:
		return
	var hold: Vector3 = hit.position + hit.normal * 0.02
	var away := (_place.affine_inverse() * hold).distance_to(Vector3(-0.19 if side == 0 else 0.19, 1.02 if _seated else 1.40, -0.02))
	if away > 0.27 and away < REACH:
		_rests[side].append([hold, hit.normal])


func _consider(part: Node3D) -> void:
	var size := CrewFigure.wheel_size(part)
	for side in 2:
		var out := -1.0 if side == 0 else 1.0
		var shoulder := Vector3(out * 0.19, 1.02 if _seated else 1.40, -0.02)
		# The near side of a rim, towards the top, or the fitting itself.
		var hold := part.global_position + (_place.basis.x * out * 0.55 + Vector3.UP * 0.8) * size * 0.95 + Vector3.UP * 0.03
		var from := _place.affine_inverse() * hold
		if from.distance_to(shoulder) < REACH and from.distance_to(shoulder) > 0.24 and from.z < -0.16 \
				and from.x * out > -0.05 and from.y > (0.6 if _seated else 0.78) and from.y < 1.5:
			_rests[side].append([hold, Vector3.ZERO])


## A depth charge has gone off. `way` points towards it, level, in the world.
func feel(shock: float, way: Vector3) -> void:
	_wary = maxf(_wary, WARY_S * clampf(shock * 2.0, 0.2, 1.0))
	if shock > 0.12:
		_holding = HOLDS_ON_S * clampf(shock * 1.6, 0.4, 1.0)
		_blast = way
		_next_posture = 0.0
		_next_look = randf_range(0.25, 0.7)
		focus = Vector3.INF


func is_wary() -> bool:
	return _wary > 0.0


func attend(delta: float, me: CrewFigure) -> void:
	var boat: Dictionary = Net.snapshot.get("boat", {})
	var systems: Dictionary = Net.snapshot.get("systems", {})
	var depth: float = boat.get("depth_m", 0.0)
	var limit: float = boat.get("test_depth_m", 90.0)
	# From two thirds of her test depth the hull begins to talk, and everybody listens to it.
	var strain := smoothstep(0.65, 1.0, depth / maxf(limit, 1.0))
	var hushed: bool = systems.get("silent_running", false) or boat.get("telegraph", "") == "silent"
	var red: bool = systems.get("lighting", "white") != "white"
	_wary = maxf(0.0, _wary - delta)
	_holding = maxf(0.0, _holding - delta)
	nod = maxf(0.0, nod - delta * 1.6)
	breathing = 1.0 + 0.5 * strain + (0.7 if _wary > 0.0 else 0.0) + 0.6 * clampf(1.0 - systems.get("air_quality", 1.0) * 1.6, 0.0, 1.0)
	stoop = 0.09 if red and not _dials.is_empty() and focus == Vector3.INF else 0.0
	if hushed != _hushed:
		_hushed = hushed
		_next_posture = minf(_next_posture, randf_range(0.4, 2.5))
	_next_posture -= delta
	if _next_posture <= 0.0:
		_take_up_posture(strain, hushed)
	_next_look -= delta
	_notice(delta, me)
	if _next_look <= 0.0:
		_look_about(me, strain, hushed, red)


func _take_up_posture(strain: float, hushed: bool) -> void:
	var tense := _holding > 0.0 or _wary > 0.0 or strain > 0.5
	# In silent running nobody fidgets: a boot on a plate carries.
	_next_posture = _holding if _holding > 0.0 else randf_range(9.0, 26.0) * (2.2 if hushed else 1.0)
	weight = 0.0 if _holding > 0.0 else [-1.0, 1.0, -0.8, 0.8, 0.0].pick_random() * (0.5 if tense else 1.0)
	arms = (TENSE if tense or hushed else AT_EASE).pick_random().duplicate()
	if _holding > 0.0:
		arms = ["rest", "rest"]
	for side in 2:
		hands[side] = null
		if arms[side] == "rest":
			if _rests[side].is_empty():
				arms[side] = "loose" if _holding > 0.0 else ["loose", "belt", "hip"].pick_random()
			else:
				var rest: Array = _rests[side].pick_random()
				hands[side] = rest[0]
				flat[side] = rest[1]
	if hands[0] != null and hands[1] != null and (hands[0] as Vector3).distance_to(hands[1]) < 0.14:
		hands[0] = null
		arms[0] = "loose"


## Somebody who comes close gets a look and a nod, and now and then another look while they stay.
func _notice(delta: float, me: CrewFigure) -> void:
	for one: Node3D in me.get_tree().get_nodes_in_group("players"):
		if not one.is_visible_in_tree() or one == me:
			continue
		var id := one.get_instance_id()
		var way := one.global_position - _place.origin
		if way.length() > NEAR + (0.5 if _met.has(id) else 0.0) or absf(way.y) > 1.0:
			_met.erase(id)
			continue
		var first := not _met.has(id)
		_met[id] = _met.get(id, 0.0) - delta
		if _met[id] <= 0.0 and _holding <= 0.0:
			_met[id] = randf_range(12.0, 30.0)
			focus = one.global_position + Vector3.UP * 1.6
			_next_look = randf_range(1.6, 3.0)
			if first:
				nod = 1.0


## Mostly his own dials and work. Under strain, the hull above him and the men around him.
func _look_about(me: CrewFigure, strain: float, hushed: bool, red: bool) -> void:
	if _holding > 0.0 or (focus == Vector3.INF and randf() < maxf(0.45 * strain, 0.5 if _wary > 0.0 else 0.0)):
		# Up at the hull, towards the last one if there was one
		focus = _place.origin + Vector3.UP * randf_range(2.3, 2.7) + _place.basis * Vector3(randf_range(-0.5, 0.5), 0.0, -0.8) + _blast * 0.7
		_next_look = randf_range(1.8, 4.5)
		return
	if _wary <= 0.0:
		_blast = Vector3.ZERO
	var chance := randf()
	if chance < 0.62 and not _dials.is_empty():
		focus = _dials.pick_random().global_position
		_next_look = randf_range(1.8, 5.0) * (1.6 if red else 1.0)
	elif chance < 0.80:
		var others := me.get_tree().get_nodes_in_group("crew_eyes").filter(func(n: Node) -> bool:
			return n != me and n.visible and n.global_position.distance_to(me.global_position) < 5.0)
		focus = others.pick_random().body.eyes() if not others.is_empty() else Vector3.INF
		_next_look = randf_range(1.0, 2.4)
	else:
		focus = Vector3.INF   # back to the work in front of him
		_next_look = randf_range(3.0, 8.0) * (1.4 if hushed else 1.0)
