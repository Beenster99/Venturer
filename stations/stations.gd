extends Node
## Finds every control, needle and station marker in the boat and makes them work.
## Players use controls through `control_at`; everything they do becomes a Net command.

var controls := {}             ## control_id -> BoatControl
var gauges: Array[Gauge] = []
var markers := {}              ## "helm" -> Marker3D, from Stn_helm
var periscope: Node            ## PeriscopeView
var outside: Node              ## OutsideView
var _interior: Node3D


func _ready() -> void:
	add_to_group("stations")
	periscope = $PeriscopeView
	outside = $OutsideView
	_interior = get_parent().get_node_or_null("Interior")
	if _interior != null:
		_adopt(_interior)
	Net.sim_event.connect(_on_event)
	Net.snapshot_changed.connect(_on_snapshot)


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
	if node is Node3D and node.has_meta("gauge"):
		var gauge := Gauge.new()
		add_child(gauge)
		gauge.setup(node)
		gauges.append(gauge)
	for child in node.get_children():
		_adopt(child)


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


func _on_snapshot() -> void:
	if _interior != null and _interior.has_method("set_lighting"):
		var wanted: String = Net.snapshot.get("systems", {}).get("lighting", "white")
		if _interior.get_meta("lighting_shown", "") != wanted:
			_interior.set_meta("lighting_shown", wanted)
			_interior.call("set_lighting", wanted)


func _on_event(event: Dictionary) -> void:
	if event.get("type") == "charge_explosion":
		for gauge in gauges:
			gauge.shake(float(event.get("shock", 0.0)))
