class_name WorkEffects
extends Node3D
## What is seen and heard of jobs done by hand, by everybody aboard: the water leaving a tube, the spanner on a flange,
## the jet of an extinguisher. Sounds of the tubes follow the boat's own state, so one stroke is heard once by all.

const JUMP := 0.03             ## progress in one snapshot that only a stroke can make; the sailors creep
const GUN_SOUNDS := {"deck": ["breech_open", "shell_ram", "breech_shut"], "light": ["drum_off", "drum_on"]}
const TUBE_SOUNDS := {"rig": "tackle_heave", "haul": "torpedo_slide", "draw": "torpedo_slide", "check": "small_tool", "home": "torpedo_slide"}

var at_work := {}              ## peer id -> the BoatControl a friend has hold of, or null
var _stations: Node
var _was := {}                 # tube id -> {state, stage, progress}
var _leaks := {}               # compartment -> tons a second
var _spanners := {}            # BoatControl -> {node, swing}
var _jets := {}                # BoatControl -> GPUParticles3D
var _drain: GPUParticles3D
var _shell: MeshInstance3D
var _gun_strokes := {"deck": 0, "light": 0}
var _shell_in := 0.0           # 0 held behind the breech, 1 home

static var _drop: StandardMaterial3D
static var _powder: StandardMaterial3D


func setup(stations: Node) -> void:
	_stations = stations
	name = "WorkEffects"
	Net.snapshot_changed.connect(_on_snapshot)


func _on_snapshot() -> void:
	for t: Dictionary in Net.snapshot.get("weapons", {}).get("tubes", []):
		var now := {"state": t.state, "stage": t.get("stage"), "progress": t.get("progress", 0.0), "draining": t.get("draining", false)}
		if _was.has(t.id):
			_hear_tube(t.id, _was[t.id], now)
		_was[t.id] = now
	for gun: String in _gun_strokes:
		var now: int = Net.snapshot.get("weapons", {}).get("guns", {}).get(gun, {}).get("strokes", 0)
		if now != _gun_strokes[gun]:
			var mount := GunMount.of(_people(), gun) if _people() != null else null
			if mount != null and (gun == "light" or GunCrew.of(_people()).is_empty()):      # the sailors' own loading is heard as it was
				RoomState.sound(GUN_SOUNDS[gun][_gun_strokes[gun]], _people().to_local(mount.node.global_position + Vector3.UP * 0.9))
			_gun_strokes[gun] = now
	for c: Dictionary in Net.snapshot.get("damage", {}).get("compartments", []):
		_leaks[c.id] = c.get("leak_tps", 0.0)


func _hear_tube(id: int, was: Dictionary, now: Dictionary) -> void:
	var door: BoatControl = _stations.controls.get("tube_door_%d" % id)
	if door == null:
		return
	var at := door.middle()
	if now.draining and not was.draining:
		RoomState.sound("tube_drain", (_stations.controls["tube_drain_%d" % id] as BoatControl).middle())
	if was.state == "loading" and was.stage == "open" and now.stage == "rig":
		RoomState.sound("tube_door_open", at)
	elif was.state == "loading" and now.state == "loaded":
		RoomState.sound("tube_door_shut", at)
	elif was.stage == "haul" and now.stage == "shut" or was.state == "service" and now.state == "loaded":
		RoomState.sound("torpedo_home", at)
	elif was.state == "loaded" and now.state == "service":
		RoomState.sound("tube_door_open", at)
	elif now.progress - was.progress > JUMP and TUBE_SOUNDS.has(was.stage):
		var tackle: BoatControl = _stations.controls.get("reload_tackle")
		RoomState.sound(TUBE_SOUNDS[was.stage], tackle.middle() if was.stage == "rig" and tackle != null else at)


## One heave by the player here, seen at once. A friend's is seen while his figure is at it.
func stroke(control: BoatControl) -> void:
	if control.entry.has("leak"):
		_spanner(control).swing = 1.0
		RoomState.sound("spanner_turn", control.middle())


func _process(delta: float) -> void:
	_run_out(_draining())
	_show_shell(delta)
	var player := get_tree().get_first_node_in_group("local_player") as LocalPlayer
	var busy: Array = at_work.values().filter(func(c: Variant) -> bool: return c != null and is_instance_valid(c))
	var mine: BoatControl = player.held if player != null else null
	var fires := busy.filter(func(c: BoatControl) -> bool: return c.entry.has("fire"))
	if mine != null and mine.entry.has("fire"):
		fires.append(mine)
	for c: BoatControl in fires:
		_spray_from(c, player.camera.global_position if c == mine else Vector3.INF)
	for c: BoatControl in _jets:
		(_jets[c] as GPUParticles3D).emitting = c in fires
	for c: BoatControl in busy:
		if c.entry.has("leak") and _leaks.get(c.entry.leak, 0.0) > 0.0 and _spanner(c).swing <= 0.0:
			_spanner(c).swing = 1.0
			RoomState.sound("spanner_turn", c.middle())
	for c: BoatControl in _spanners.keys():
		var s: Dictionary = _spanners[c]
		s.swing = maxf(0.0, s.swing - delta / 0.7)
		s.idle = 0.0 if s.swing > 0.0 or c == mine else s.idle + delta
		# A quick heave down, and slowly back for the next.
		(s.node as Node3D).rotation.z = s.rest - 0.9 * smoothstep(0.0, 0.35, 1.0 - s.swing) * smoothstep(0.0, 0.5, s.swing)
		(s.node as Node3D).visible = s.idle < 1.2


func _people() -> Node3D:
	return _stations.bridge.people() if _stations.bridge != null else null


## A shell held behind the open breech, and pushed home by the next stroke.
func _show_shell(delta: float) -> void:
	var strokes: int = _gun_strokes.deck
	_shell_in = move_toward(_shell_in, 1.0 if strokes == 2 else 0.0, delta / 0.35) if strokes > 0 else 0.0
	var mount := GunMount.of(_people(), "deck") if strokes > 0 and _people() != null else null
	if mount == null or not GunCrew.of(_people()).is_empty():
		if is_instance_valid(_shell):
			_shell.hide()
		return
	if not is_instance_valid(_shell):
		_shell = GunCrew._make_round()
		mount.node.add_child(_shell)
	var mark := mount._child("breech")
	var home := mount.node.to_local(mark.global_position) if mark != null else GunCrew.BREECH
	_shell.position = home + Vector3(0.0, 0.0, 0.55 - 0.75 * smoothstep(0.0, 1.0, _shell_in))
	_shell.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	_shell.visible = _shell_in < 1.0


func _draining() -> BoatControl:
	for t: Dictionary in Net.snapshot.get("weapons", {}).get("tubes", []):
		if t.get("draining", false):
			return _stations.controls.get("tube_drain_%d" % t.id)
	return null


# ------------------------------------------------------------------------------------------------ What is drawn

func _run_out(from: BoatControl) -> void:
	if from != null and _drain == null:
		_ready_materials()
		_drain = _particles(160, 0.55, Vector3.DOWN, 7.0, Vector2(1.6, 2.6), _drop, Vector2(0.016, 0.085), 0.018, 9.8)
	if _drain != null:
		_drain.emitting = from != null
		if from != null:
			var inward := -signf(from.middle().x)
			_drain.global_position = from.middle() + Vector3(inward * 0.03, -0.09, 0.0)


func _spray_from(control: BoatControl, eye: Vector3) -> void:
	if not _jets.has(control):
		_ready_materials()
		_jets[control] = _particles(420, 0.85, Vector3.FORWARD, 7.0, Vector2(4.2, 5.8), _powder, Vector2(0.26, 0.26), 0.02, 1.5)
	var jet: GPUParticles3D = _jets[control]
	var fire := RoomState.fire_at(control.entry.fire)
	var from := eye + Vector3(0.0, -0.35, 0.0) if eye != Vector3.INF else control.middle() + Vector3.UP * 0.3
	jet.global_position = from
	control.look_at_point = fire + Vector3.UP * 0.3 if fire != Vector3.INF else Vector3.INF      # his eye is on the fire
	if fire != Vector3.INF and from.distance_to(fire + Vector3.UP * 0.3) > 0.05:
		jet.look_at(fire + Vector3.UP * 0.3 + Vector3(0.001, 0.0, 0.0))
	if Audio.has_method("hold"):
		Audio.call("hold", "extinguisher", "jet_" + control.id, from)


func _spanner(control: BoatControl) -> Dictionary:
	if not _spanners.has(control):
		_ready_materials()
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color(0.36, 0.36, 0.35)
		steel.metallic = 0.8
		steel.roughness = 0.42
		var holder := Node3D.new()
		add_child(holder)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.018
		ring.outer_radius = 0.036
		ring.rings = 20
		ring.ring_segments = 10
		var shank := CapsuleMesh.new()
		shank.radius = 0.0105
		shank.height = 0.34
		for part: Array in [[ring, Vector3.ZERO, Vector3(PI / 2.0, 0.0, 0.0)], [shank, Vector3(0.0, 0.195, 0.0), Vector3.ZERO]]:
			var piece := MeshInstance3D.new()
			piece.mesh = part[0]
			piece.position = part[1]
			piece.rotation = part[2]
			piece.material_override = steel
			holder.add_child(piece)
		var at := control.middle()
		holder.global_transform = Transform3D(Basis(Vector3.UP, -signf(at.x) * PI / 2.0), at + Vector3(-signf(at.x) * 0.07, 0.05, 0.0))
		_spanners[control] = {"node": holder, "swing": 0.0, "idle": 0.0, "rest": 0.75}
	return _spanners[control]


func _particles(amount: int, life: float, way: Vector3, spread: float, speed: Vector2, mat: Material, size: Vector2, from: float, falls: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emitting = false
	p.fixed_fps = 0
	p.interpolate = false
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD if size.x == size.y else GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	p.visibility_aabb = AABB(Vector3(-5, -5, -5), Vector3(10, 10, 10))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var m := ParticleProcessMaterial.new()
	m.direction = way
	m.spread = spread
	m.initial_velocity_min = speed.x
	m.initial_velocity_max = speed.y
	m.gravity = Vector3(0.0, -falls, 0.0)
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = from
	m.scale_min = 0.5
	m.scale_max = 1.4
	if size.x == size.y:           # a cloud: small at the nozzle, wide and gone at the end
		var grows := Curve.new()
		grows.add_point(Vector2(0.0, 0.15))
		grows.add_point(Vector2(1.0, 1.0))
		var grown := CurveTexture.new()
		grown.curve = grows
		m.scale_curve = grown
		var fades := Gradient.new()
		fades.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
		var faded := GradientTexture1D.new()
		faded.gradient = fades
		m.color_ramp = faded
	p.process_material = m
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = mat
	p.draw_pass_1 = quad
	add_child(p)
	return p


static func _ready_materials() -> void:
	if _drop != null:
		return
	var disc := GradientTexture2D.new()
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)
	disc.gradient = Gradient.new()
	disc.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	disc.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	_drop = StandardMaterial3D.new()
	_drop.albedo_texture = disc
	_drop.albedo_color = Color(0.86, 0.88, 0.86, 0.75)
	_drop.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_drop.cull_mode = BaseMaterial3D.CULL_DISABLED
	_drop.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	_drop.roughness = 0.5
	_drop.backlight_enabled = true
	_drop.backlight = Color(0.5, 0.5, 0.5)
	_powder = _drop.duplicate()
	_powder.albedo_color = Color(0.90, 0.91, 0.90, 0.30)
	_powder.vertex_color_use_as_albedo = true
	_powder.proximity_fade_enabled = true
	_powder.proximity_fade_distance = 0.2
