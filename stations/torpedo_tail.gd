class_name TorpedoTail
extends Node3D
## A 21-inch torpedo on the move: a spare hoisted off the rack, swung into line and heaved home, or one drawn back out of
## its tube to be looked over. It rides on the tube's own axis; the sim says how far it has come.

const OUT_M := 0.80            ## how far it stands out of the tube while it is worked on
const FROM_HINGE_M := 0.409    ## the tube's middle from the hinge of its rear door
const SHAPE := preload("res://assets/parts/torpedo_mesh.glb")
const LONG_M := 6.58
const IN_LINE_M := 6.45        ## out this far, its nose is at the mouth of the tube
const RACK := Vector3(1.02, 0.62, 0.0)     ## where a spare lies if the room does not show one: out from the middle, and up
const RAIL_M := 2.15           ## what the slings hang from
const CHALK := Vector3(0.10, 0.13, 0.300)

var tube := 0
var _out := 0.0
var _shafts: Array[Node3D] = []
var _seat := Vector3.ZERO
var _reach := Area3D.new()
var _box := BoxShape3D.new()
var _box_at: CollisionShape3D
var _slings: Array[MeshInstance3D] = []
var _at := Vector3.INF
var rack := Vector3.INF        ## where the tail of the spare that is being hoisted lay
var _chalk := Label3D.new()    # on the door, once somebody has looked this one over


## The tail for the tube behind this rear door. Forward is -Z in the bow, and the other way at the stern.
static func behind(door: Node3D, id: int) -> TorpedoTail:
	var tail := TorpedoTail.new()
	tail.name = "TorpedoTail%d" % id
	tail.tube = id
	var way := -1.0 if door.global_position.z < 0.0 else 1.0
	var boxes := door.find_children("*", "CollisionShape3D", true, false)
	var side := signf((boxes[0] as Node3D).global_position.x - door.global_position.x) if not boxes.is_empty() else 1.0
	tail._seat = Vector3(door.global_position.x + side * FROM_HINGE_M, door.global_position.y, door.global_position.z + way * 0.10)
	tail.basis = Basis.IDENTITY if way < 0.0 else Basis(Vector3.UP, PI)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.40, 0.41, 0.40)
	steel.metallic = 0.45
	steel.roughness = 0.38
	var body := SHAPE.instantiate() as Node3D
	tail.add_child(body)
	for i in 2:
		tail._shafts.append(body.find_child("Screw_%d" % (i + 1), true, false) as Node3D)
	# The door has swung aside with its handle, so the torpedo itself can be taken hold of.
	tail.set_meta("control_id", "tube_door_%d" % id)
	tail._reach.collision_mask = 0
	tail._reach.collision_layer = 0
	tail._box_at = CollisionShape3D.new()
	tail._box_at.shape = tail._box
	tail._reach.add_child(tail._box_at)
	var wire := CylinderMesh.new()
	wire.top_radius = 0.012
	wire.bottom_radius = 0.012
	wire.height = 1.0
	wire.radial_segments = 6
	for i in 2:
		var sling := MeshInstance3D.new()
		sling.mesh = wire
		sling.material_override = steel
		tail.add_child(sling)
		tail._slings.append(sling)
	tail.add_child(tail._reach)
	tail._chalk.text = "OK"
	tail._chalk.font_size = 96
	tail._chalk.pixel_size = 0.0011
	tail._chalk.outline_size = 0
	tail._chalk.modulate = Color(0.93, 0.93, 0.90, 0.95)
	tail._chalk.shaded = true
	tail._chalk.visible = false
	door.add_child(tail._chalk)
	tail._chalk.global_transform = Transform3D(tail.basis * Basis(Vector3.BACK, 0.16), tail._seat + tail.basis * CHALK)
	tail.visible = false
	return tail


## How far it stands out of its tube, in metres, or -1 when there is nothing to be seen. t: the tube's part of the snapshot.
static func wanted_out(t: Dictionary) -> float:
	var p: float = t.get("progress", 0.0)
	match [t.get("state", ""), t.get("stage")]:
		["service", "draw"]: return OUT_M * smoothstep(0.0, 0.3, p)
		["service", "check"]: return OUT_M
		["service", "home"]: return OUT_M * (1.0 - smoothstep(0.7, 1.0, p))
		["loading", "rig"]: return IN_LINE_M
		["loading", "haul"]: return IN_LINE_M * (1.0 - clampf(inverse_lerp(0.5, 0.9, p), 0.0, 1.0))
		["loading", "shut"]: return 0.0
	return -1.0


## Where the tip of its shaft belongs: on the tube's axis, or on the way there from the rack.
func _wanted_at(t: Dictionary, out: float) -> Vector3:
	var line := _seat + basis.z * (out - 0.06)
	if t.get("stage") != "rig":
		return line
	var from := rack
	if from == Vector3.INF:
		from = Vector3((signf(_seat.x) if absf(_seat.x) > 0.05 else 1.0) * RACK.x, RACK.y, line.z)
	var h: float = clampf(inverse_lerp(0.2, 0.5, t.get("progress", 0.0)), 0.0, 1.0)
	var over := maxf(line.y, from.y) + 0.12
	var up := smoothstep(0.0, 0.4, h)
	var across := smoothstep(0.35, 0.9, h)
	return Vector3(lerpf(from.x, line.x, across), lerpf(lerpf(from.y, over, up), line.y, smoothstep(0.75, 1.0, h)), lerpf(from.z, line.z, across))


func step(delta: float, t: Dictionary) -> void:
	var want := wanted_out(t)
	_chalk.visible = t.get("checked", false)
	_reach.collision_layer = 1 << 2 if want >= 0.0 else 0
	if want < 0.0:
		_at = Vector3.INF
		visible = false
		return
	var goal := _wanted_at(t, want)
	_at = goal if _at == Vector3.INF else _at.lerp(goal, 1.0 - exp(-delta * 3.2))
	visible = true
	global_position = _at
	var hoisted: bool = t.get("stage") == "rig"
	set_meta("control_id", "reload_tackle" if hoisted else "tube_door_%d" % tube)
	# All of it can be taken hold of on its way in. Once it is home, only what shows in the open tube.
	var whole: bool = hoisted or t.get("stage") == "haul"
	var checked_over: bool = t.get("state") == "service"
	_box.size = Vector3(0.6, 0.6, LONG_M if whole else (0.5 if checked_over else 1.1))
	_box_at.position.z = -LONG_M / 2.0 if whole else (-0.3 if checked_over else 0.45)      # from where he heaved it home he reaches the door
	for i in 2:
		var top := RAIL_M - _at.y
		_slings[i].visible = whole and top > 0.3
		_slings[i].position = Vector3(0.0, top / 2.0, -2.2 - i * 2.0)
		_slings[i].scale.y = maxf(top, 0.01)
	if t.get("stage") == "check" and t.get("hands", 0) > 0:      # he runs the engine over by hand
		for shaft in _shafts:
			shaft.rotation.z += delta * 1.4 * float(shaft.get_meta("turns", 1.0))


## A man within half a metre of its path stands in its way.
func is_in_the_way(at: Vector3) -> bool:
	var along := (at.z - _seat.z) * basis.z.z
	return visible and absf(at.x - _seat.x) < 0.55 and along > -0.5 and along < IN_LINE_M + 0.5


## The part of a slung torpedo that hangs nearest to this place, a little forward of it.
func beside(at: Vector3) -> Vector3:
	var along := clampf((at.z - global_position.z) * -basis.z.z + 0.9, 0.3, LONG_M)
	return global_position - basis.z * along


## The middle of the tube, where whoever works at it looks.
func mouth() -> Vector3:
	return _seat
