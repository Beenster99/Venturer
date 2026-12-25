class_name GunMount
extends RefCounted
## The two guns as they are drawn outside: turning them, their recoil, and where a player stands to work them.
## world-art draws them; until a boat's gun has the moving parts, stand-in places round it are used.

const PIVOTS := {"deck": "gun", "light": "gun_aa"}
## Where things are on a gun that has no marks of its own: forward is -Z, the pivot at its foot.
const EYE := {"deck": Vector3(-0.38, 1.32, 0.42), "light": Vector3(0.0, 1.45, 0.62)}
const GRIPS := {"deck": [Vector3(-0.50, 0.66, -0.06), Vector3(-0.30, 0.66, -0.06)], "light": [Vector3(-0.16, 1.18, 0.30), Vector3(0.16, 1.18, 0.30)]}
const GUNNER := {"deck": Vector3(-0.60, 0.0, 0.30), "light": Vector3(0.0, 0.0, 0.70)}
const LOADER := {"deck": Vector3(-0.66, 0.0, 1.42), "light": Vector3(0.75, 0.0, 0.35)}
## From the deck gun's "eye": just before the telescope's front glass, and the top of the ring sight.
const FRONT_GLASS := Vector3(0.0, -0.097, -0.64)
const RING_TOP := Vector3(0.0, 0.04, -0.52)
const RECOIL_M := {"deck": 0.36, "light": 0.06}
const SHAKE_M := 0.026            ## a light gun with no barrel of its own that moves jolts back whole in its pivot
const JUMP_DEG := {"deck": 1.1, "light": 0.35}     ## how far the barrel is thrown up by a shot
const RUN_OUT_S := 0.9           ## the deck gun's barrel, back to where it was

var id := ""
var node: Node3D
var rest_deg := 0.0              ## how it points when nobody has it: 0 forward, 180 aft
var train := 0.0                 ## degrees from the bow, starboard positive
var elevation := 0.0
var _elevate: Node3D
var _recoil: Node3D
var _drum: Node3D
var _recoil_rest := Vector3.ZERO
var _elevate_rest := Vector3.ZERO
var _up := 0.0                   # the barrel's angle without the jump of the shot
var _kick := 0.0
var _throw := Vector2.ZERO       # this shot's jump of the barrel, across and up, in radians
var _next := 0.0                 # rounds due from the light gun


## This gun on the boat drawn round `inside`, or null if she has none to be seen.
static func of(inside: Node3D, gun: String) -> GunMount:
	var boat := inside.get_parent() as BoatView if inside != null else null
	if boat == null or not boat.model.parts.has(PIVOTS[gun]):
		return null
	var known: Dictionary = boat.get_meta("gun_mounts", {})
	if not known.has(gun):
		var mount := GunMount.new()
		mount.id = gun
		mount.node = boat.model.parts[PIVOTS[gun]]
		mount.rest_deg = -rad_to_deg(mount.node.rotation.y)
		mount.train = mount.rest_deg
		known[gun] = mount
		boat.set_meta("gun_mounts", known)
	(known[gun] as GunMount)._find_parts()
	return known[gun]


## The parts are looked for again when they are gone: a refit puts another light gun on the same mounting.
func _find_parts() -> void:
	if is_instance_valid(_elevate) and _elevate.is_inside_tree():
		return
	_elevate = _child("elevate")
	_recoil = _child("recoil")
	_drum = _child("drum")
	if _elevate != null:
		_elevate_rest = _elevate.position
	if _recoil != null:
		_recoil_rest = _recoil.position


func _child(called: String) -> Node3D:
	return node.find_child(called, true, false) as Node3D


## `held` is a gun with somebody at it: he keeps it on its aim against the horizon while the boat rolls and pitches
## under him. A gun left alone moves with the boat.
func lay(train_deg: float, elevation_deg: float, held := false) -> void:
	train = train_deg
	elevation = elevation_deg
	var turn := -deg_to_rad(train)
	var up := deg_to_rad(elevation)
	if held:
		var deck := (node.get_parent() as Node3D).global_basis.orthonormalized()
		var ahead := Basis(Vector3.UP, atan2(deck.z.x, deck.z.z) + turn) * Basis(Vector3.RIGHT, up) * Vector3.FORWARD
		var on_deck := deck.inverse() * ahead
		turn = atan2(-on_deck.x, -on_deck.z)
		up = asin(clampf(on_deck.y, -1.0, 1.0))
	node.rotation.y = turn
	_up = up
	if _elevate != null:
		_elevate.rotation = Vector3(up + _throw.y * _kick, _throw.x * _kick, 0.0)


func fired() -> void:
	_kick = 1.0
	_throw = Vector2(randf_range(-0.6, 0.6) if id == "light" else 0.0, randf_range(0.4, 1.0) if id == "light" else 1.0) * deg_to_rad(JUMP_DEG[id])


## The barrel runs back in an instant and out again slowly. The light gun kicks with every round, at its own rate.
## Returns how many rounds have gone since the last frame.
func step(delta: float, state: Dictionary) -> int:
	var rounds := 0
	_kick = move_toward(_kick, 0.0, delta / RUN_OUT_S if id == "deck" else delta * 22.0)
	if id == "light" and state.get("firing", false):
		_next += delta * float(SimData.weapon(state.weapon).rate_per_min) / 60.0
		rounds = floori(_next)
		_next -= rounds
		if rounds > 0:
			fired()
	else:
		_next = 0.9
	if _recoil != null:
		_recoil.position = _recoil_rest + Vector3(0.0, 0.0, RECOIL_M[id] * smoothstep(0.0, 1.0, _kick))
	elif id == "light" and _elevate != null:
		_elevate.position = _elevate_rest + _elevate.basis.z * SHAKE_M * _kick
	if _drum != null:
		_drum.visible = state.get("in_drum", 1) > 0 and state.get("strokes", 0) == 0
	return rounds


## A place on the gun, in the boat's inside coordinates: a mark of its own, or the stand-in for it.
func place(inside: Node3D, mark: String, instead: Vector3) -> Vector3:
	var found := _child(mark)
	return inside.to_local(found.global_position) if found != null else inside.to_local(node.global_transform * instead)


## The deck gun's sight stays on the horizon while the barrel goes up for range, so the gunner looks over the sight as
## it tips, or through the telescope from its front glass: nothing of his own gun may stand in the way.
func eye(inside: Node3D, through_telescope := false) -> Vector3:
	var mark := _child("eye")
	if mark == null or _elevate == null:
		return place(inside, "eye", EYE[id])
	if id == "light":      # his head keeps still while the gun shakes in front of it
		return inside.to_local(node.global_transform * (_elevate_rest + Basis(Vector3.RIGHT, _up) * mark.position))
	if through_telescope:
		return inside.to_local(mark.global_transform * FRONT_GLASS)
	var tips := deg_to_rad(maxf(elevation, 0.0))
	var at_rest := node.global_transform * (_elevate.position + mark.position)
	var ring := (node.global_transform.basis * (_elevate.basis * (mark.position + RING_TOP) - mark.position)).y
	return inside.to_local(at_rest + Vector3.UP * maxf(0.0, ring + 0.02) * smoothstep(0.0, deg_to_rad(3.0), tips))


func gunner(inside: Node3D) -> Vector3:
	return place(inside, "layer", GUNNER[id])


func loader(inside: Node3D) -> Vector3:
	return place(inside, "loader", LOADER[id])


## Where the gunner's hands go, in the world.
func grips() -> Array:
	var wheel := _child("wheel_layer")
	if id == "deck" and wheel != null:
		return [wheel.global_transform * Vector3(-0.10, 0.0, 0.0), wheel.global_transform * Vector3(0.10, 0.0, 0.0)]
	var out := []
	for side in 2:
		var grip := _child(["grip_l", "grip_r"][side])
		out.append(grip.global_position if grip != null else node.global_transform * (GRIPS[id][side] as Vector3))
	return out


## Whether somebody on the bridge looks at it. `from` and `ahead` are in the boat's inside places.
func is_in_sight(inside: Node3D, from: Vector3, ahead: Vector3) -> bool:
	var to := inside.to_local(node.global_transform * Vector3(0.0, 0.9, 0.0)) - from
	var along := to.dot(ahead)
	return node.is_visible_in_tree() and along > 0.3 and along < 9.0 and (to - ahead * along).length() < 1.1
