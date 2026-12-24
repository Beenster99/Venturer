class_name Flotsam
extends Node3D
## Small things that float: wreckage, rafts with or without men, and mines that broke loose. They ride the waves.

const MODEL := "res://assets/ships/flotsam.tscn"
const WRECKAGE: Array[String] = ["hatch", "planks", "cask", "crate", "planks", "boat", "belt", "hatch"]
const MEN := 6

var x := 0.0          ## true place: east, south
var z := 0.0
var life := INF       ## seconds until it is waterlogged and gone
var _turn := 0.0
var _span := 1.0      ## how far apart the water is felt, metres
var _low := 0.0       ## how deep it floats
var _moored := -1.0   ## depth of a mine on its cable; below 0 = afloat
var _age := 0.0
var _keep: Array[String] = []
var _model: ShipModel


## kind: "wreckage", "raft" or "mine". people: how many men are on the raft.
func setup(kind: String, luck: int, people := 0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = luck
	_turn = rng.randf() * TAU
	match kind:
		"raft":
			_keep = ["body"]
			for i in mini(people, MEN):
				_keep.append("man_%d" % i)
			_span = 1.3
			_low = 0.02 * mini(people, MEN)
		"mine":
			_keep = ["mine"]
			_span = 0.6
			_low = 0.30
		_:
			_keep = [WRECKAGE[rng.randi() % WRECKAGE.size()]]
	_model = (load(MODEL) as PackedScene).instantiate()
	add_child(_model)


## The model holds one of each thing; all but ours go.
func _ready() -> void:
	for part: String in _model.parts:
		var n: Node3D = _model.parts[part]
		if part in _keep:
			if not part.begins_with("man"):
				n.position = Vector3.ZERO
		else:
			n.queue_free()


## A mine still on its cable, so many metres down, over a bottom at bed_y.
func moor(depth: float, bed_y: float) -> void:
	setup("mine", int(depth * 100.0))
	_moored = depth
	var length := clampf(-depth - bed_y, 1.0, 90.0)
	var cable := CylinderMesh.new()
	cable.top_radius = 0.018
	cable.bottom_radius = 0.018
	cable.height = length
	cable.radial_segments = 6
	var n := MeshInstance3D.new()
	n.mesh = cable
	n.material_override = TorpedoMesh.paint()
	n.position.y = -0.55 - length * 0.5
	add_child(n)


func step(delta: float, ox: float, oz: float, ocean: Ocean, eye: Vector3) -> void:
	_age += delta
	var rel := Vector2(x - ox, z - oz)
	if _moored >= 0.0:
		position = Vector3(rel.x + 0.3 * sin(_age * 0.4), -_moored, rel.y + 0.2 * cos(_age * 0.31))
		visible = eye.y < 0.0 and position.distance_squared_to(eye) < 150.0 * 150.0
		return
	var a := ocean.height_at(rel)
	var e := ocean.height_at(rel + Vector2(_span, 0))
	var s := ocean.height_at(rel + Vector2(0, _span))
	var up := Vector3(a - e, _span * 1.5, a - s).normalized()
	var drop := (Vector2(eye.x, eye.z) - rel).length_squared() / (2.0 * 7400000.0)
	var gone := maxf(_age - life, 0.0) * 0.05
	position = Vector3(rel.x, a - _low - drop - gone, rel.y)
	basis = Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, _turn)
	if gone > 2.0:
		queue_free()
