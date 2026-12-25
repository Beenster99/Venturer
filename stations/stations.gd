extends Node
## Finds every control, needle and station marker in the boat and makes them work.
## Players use controls through `control_at`; everything they do becomes a Net command.

var controls := {}             ## control_id -> BoatControl
var gauges: Array[Gauge] = []
var markers := {}              ## "helm" -> Marker3D, from Stn_helm
var periscope: Node            ## PeriscopeView
var outside: Node              ## OutsideView
var bridge: BridgeView
var lower_hatch := 2.47         ## heights of the two hatches, and of the bridge deck above them
var upper_hatch := 5.75
var bridge_deck := 5.85
var _interior: Node3D
var _tails: Array[TorpedoTail] = []
var _effects := WorkEffects.new()
var _spares: Array[Node3D] = []      # on the rack, the first to be taken first
var _hook: Node3D                    # the chain and hook of the loading tackle
var _table: Node3D                   # the mess table that hangs where a torpedo has to pass, in some boats


func _ready() -> void:
	add_to_group("stations")
	periscope = $PeriscopeView
	outside = $OutsideView
	_interior = get_parent().get_node_or_null("Interior")
	bridge = $BridgeView
	if _interior != null:
		_adopt(_interior)
		_rig_ladder()
		var deck := bridge.lay_out() if markers.has("ladder") else null
		if deck != null:
			add_child(deck)
			_adopt(deck)
	Net.sim_event.connect(_on_event)
	Net.snapshot_changed.connect(_on_snapshot)
	for id: String in controls.keys():
		if id.begins_with("tube_door_"):
			var tail := TorpedoTail.behind(controls[id].part, int(id.get_slice("_", 2)))
			add_child(tail)
			_tails.append(tail)
	_effects.setup(self)
	_table = _interior.find_child("Mess_table", true, false) as Node3D if _interior != null else null
	_hook = _interior.find_child("Tackle_hook", true, false) as Node3D if _interior != null else null
	for i in 12:
		var spare := _interior.find_child("Spare_%d" % (i + 1), true, false) as Node3D if _interior != null else null
		if spare != null:
			_spares.append(spare)
	add_child(_effects)


func _process(delta: float) -> void:
	_lay_out_spares()
	var slung: TorpedoTail = null
	for tail in _tails:
		var t := ControlTable.tube(Net.snapshot, tail.tube)
		tail.step(delta, t)
		var door: BoatControl = controls["tube_door_%d" % tail.tube]
		door.look_at_point = tail.mouth() if tail.visible else Vector3.INF
		if tail.visible and t.get("stage") == "rig":
			slung = tail
	if controls.has("reload_tackle"):      # he watches what he hoists, not the block above him
		controls.reload_tackle.look_at_point = slung.beside(controls.reload_tackle.middle()) if slung != null else Vector3.INF


## Whether a sailor standing here is in the way of a player at the tubes: the next step of a loading is done close by.
func is_wanted_by_a_player(at: Vector3, players: Array[Vector3]) -> bool:
	for t: Dictionary in Net.snapshot.get("weapons", {}).get("tubes", []):
		if t.kind != "internal" or t.state not in ["loading", "empty", "service"]:
			continue
		var place: String = HandWork.PLACE.get(t.get("stage"), "door" if t.state == "service" else "drain")
		var control: BoatControl = controls.get("reload_tackle" if place == "tackle" else "tube_%s_%d" % [place, t.id])
		if control == null:
			continue
		var there := Vector3(control.middle().x, at.y, control.middle().z)
		if there.distance_to(at) < 1.3 and players.any(func(p: Vector3) -> bool: return Vector3(p.x, at.y, p.z).distance_to(there) < 2.4):
			return true
	return false


## Whether a man standing here is in the way of a torpedo that hangs in the slings or stands out of its tube.
func torpedo_passes(at: Vector3) -> bool:
	return _tails.any(func(tail: TorpedoTail) -> bool: return tail.is_in_the_way(at))


## The rack shows what is left on it. The one that is being hoisted has left it, and the slung torpedo starts from its place.
func _lay_out_spares() -> void:
	if _spares.is_empty() or not Net.snapshot.has("weapons"):
		return
	var left: int = Net.snapshot.weapons.get("reloads", 0)
	var slung := false
	for t: Dictionary in Net.snapshot.weapons.get("tubes", []):
		if t.state == "loading":
			slung = t.get("stage") in ["rig", "haul", "shut"]
			if not slung:
				left += 1
	var gone := maxi(0, _spares.size() - left)
	for i in _spares.size():
		_spares[i].visible = i >= gone
	if slung and gone > 0:
		for tail in _tails:
			tail.rack = _spares[gone - 1].global_position
	if _table != null:
		_table.visible = not slung
	if _hook != null:
		_hook.visible = not slung      # the slings take its place


## The ladder through the conning tower. Its head on the bridge is HatchMouth's. boat-art marks where a climber stands at each level; the rungs are just aft.
func _rig_ladder() -> void:
	var foot := _interior.find_child("Climb_control_room", true, false) as Marker3D
	if foot == null:
		return
	markers["ladder"] = foot
	lower_hatch = _interior.get_node("Rooms").towers[0].floor
	bridge_deck = (_interior.find_child("Climb_bridge", true, false) as Node3D).global_position.y
	upper_hatch = bridge_deck - 0.1
	bridge.head_out_m = bridge_deck + 0.2
	for part: Array in [["ladder_control_room", 1.7, 1.6], ["ladder_conning_tower", (lower_hatch + upper_hatch) / 2.0 + 0.3, 1.6]]:
		var rungs := Node3D.new()
		rungs.name = part[0]
		rungs.set_meta("control_id", part[0])
		var area := Area3D.new()
		area.collision_layer = 4
		area.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.44, part[2], 0.16)
		shape.shape = box
		area.add_child(shape)
		rungs.add_child(area)
		var seen := BoxMesh.new()
		seen.size = Vector3(0.37, part[2], 0.05)
		rungs.add_child(Outline.shape_for(seen))
		foot.get_parent().add_child(rungs)
		rungs.global_position = Vector3(foot.global_position.x, part[1], foot.global_position.z + 0.3)
		_adopt(rungs)


func _adopt(node: Node) -> void:
	if node is Marker3D and node.name.begins_with("Stn_"):
		markers[str(node.name).trim_prefix("Stn_")] = node
	if node is Node3D and node.has_meta("control_id"):
		var id := str(node.get_meta("control_id"))
		if controls.has(id):
			controls[id].add_part(node)
			for child in node.get_children():
				_adopt(child)
			return
		var control := BoatControl.new()
		add_child(control)
		control.setup(node)
		controls[control.id] = control
		if control.entry.is_empty():
			push_warning("No use is defined for control " + control.id)
	if node is Node3D and (node.has_meta("gauge") or node.has_meta("telegraph")):
		var gauge := Gauge.new()
		add_child(gauge)
		gauge.setup(node)
		gauges.append(gauge)
	for child in node.get_children():
		_adopt(child)


## A friend's figure is at this control, or at none.
func friend_at(peer_id: int, control: BoatControl) -> void:
	_effects.at_work[peer_id] = control


## The player here gives one stroke.
func stroke(control: BoatControl) -> void:
	_effects.stroke(control)


## The control a click area belongs to, or null.
func control_at(area: Node) -> BoatControl:
	var node := area
	while node != null and node != _interior:
		if node.has_meta("control_id"):
			return controls.get(str(node.get_meta("control_id")))
		node = node.get_parent()
	return null


## Where a stand-in for this crew job stands.
func marker_for(station: String) -> Marker3D:
	for id: String in {"helm": ["helm", "planes"], "sensors": ["hydrophone", "chart"], "attack": ["fruit_machine", "periscope", "torpedo"],
			"engineering": ["ballast"]}.get(station, []):
		if markers.has(id):
			return markers[id]
	return null


## The guns stand outside, so what is pointed at is only a place in the air where the gun is drawn.
func _rig_guns() -> void:
	if bridge.deck == null or controls.has("deck_gun") or bridge.people() == null:
		return
	for id: String in ["deck", "light"]:
		var mount := GunMount.of(bridge.people(), id)
		if mount == null or id == "light" and mount._child("eye") == null:      # the plain model has nowhere to look from
			continue
		for use: String in ["%s_gun" % id, "%s_gun_load" % id]:
			var place := Node3D.new()
			place.name = use
			place.set_meta("control_id", use)
			add_child(place)
			place.global_position = bridge.people().to_local(mount.node.global_transform * Vector3(0.0, 0.9, 0.0))
			_adopt(place)
			controls[use].also_lit = [mount.node]


## The gun somebody on the bridge looks at: to work it, or to load it for the friend who has it.
func gun_in_sight(from: Vector3, ahead: Vector3) -> BoatControl:
	for id: String in ["deck", "light"]:
		var mount := GunMount.of(bridge.people(), id) if controls.has(id + "_gun") else null
		if mount != null and mount.is_in_sight(bridge.people(), from, ahead):
			return controls[id + ("_gun" if Gunner.holder(id) in [0, Net.local_peer_id()] else "_gun_load")]
	return null


func _on_snapshot() -> void:
	bridge.fit(controls)
	_rig_guns()
	bridge.show_canoe(Net.snapshot.get("requests", {}).get("folboat", "aboard") == "aboard")
	if _interior != null and _interior.has_method("set_lighting"):
		var wanted: String = Net.snapshot.get("systems", {}).get("lighting", "white")
		if _interior.get_meta("lighting_shown", "") != wanted:
			_interior.set_meta("lighting_shown", wanted)
			_interior.call("set_lighting", wanted)


func _on_event(event: Dictionary) -> void:
	if event.get("type") == "charge_explosion":
		for gauge in gauges:
			gauge.shake(float(event.get("shock", 0.0)))
