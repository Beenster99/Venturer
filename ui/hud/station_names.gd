class_name StationNames
extends Control
## The name of each station in this room, hanging over it, so that a new player can find their way about. A name
## stays away once its station has been looked at, and all of them come back for a moment when asked for.

const REACH := 6.5            ## Metres. Past that is the next room
const ASKED_S := 8.0
const EVERY := 0.15

## place: [name, and which of its fittings to hang the name over]
const NAMES := {
	"helm": ["Helm", "helm_wheel"], "planes": ["Planes and depth", "depth_order"], "ballast": ["Diving and surfacing", "main_vents"],
	"hydrophone": ["Hydrophone", "hydrophone_train"], "chart": ["Chart", "chart_table"], "periscope": ["Search periscope", "periscope_train"],
	"periscope_attack": ["Attack periscope", "periscope_train_attack"], "fruit_machine": ["Torpedo calculator", "solve"],
	"torpedo": ["Torpedo tubes and firing", "fire"], "damage": ["Damage board", "damage_board"], "tube_space": ["Tube doors", "tube_door_1"],
	"stowage": ["Loading tackle", "reload_tackle"], "engine_room": ["Diesels", "diesel_port"], "motor_room": ["Motors", "motor_port"],
	"after_ends": ["Hand steering", "hand_steering"], "ladder": ["Ladder to the bridge", "ladder_control_room"]}

var _labels: Dictionary = {}      ## place to its label
var _asked_until := 0
var _wait := 0.0


func _init() -> void:
	Kit.full_rect(self)
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	Events.control_focused.connect(func(id: String, _title: String) -> void:
		var place := _place(id)
		if place != "" and not known(place): Settings.set_profile("stations", place, true))


static func known(place: String) -> bool:
	return Settings.get_profile("stations", place, false)


static func _place(control_id: String) -> String:
	if control_id == "ladder_control_room": return "ladder"
	if control_id.begins_with("periscope") and control_id.ends_with("_attack"): return "periscope_attack"
	return ControlGuide.place_of(control_id)


func ask() -> void:
	_asked_until = Time.get_ticks_msec() + int(ASKED_S * 1000)
	_wait = 0.0


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not visible or camera == null:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = EVERY
		_choose(camera)
	var taken: Array[Rect2] = []
	for place: String in _labels:
		var label: PanelContainer = _labels[place]
		var at: Vector3 = label.get_meta("at")
		# Level with the eye there is no place on the screen for it, and asking for one is an error.
		# The camera glides between physics steps, so its drawn place counts and not the node's.
		label.visible = (at * camera.get_camera_transform()).z < -camera.near
		if not label.visible:
			continue
		var spot := camera.unproject_position(at) - Vector2(label.size.x * 0.5, label.size.y + 26)
		var rect := Rect2(spot.round(), label.size)
		for tries in 6:
			for other in taken:
				if rect.intersects(other):
					rect.position.y = other.position.y - rect.size.y - 4
		taken.append(rect)
		label.position = rect.position
		# The name of the thing the player is already looking at would sit on top of its own label
		label.modulate.a = clampf((rect.get_center().distance_to(size * 0.5) - 90.0) / 80.0, 0.0, 1.0)


func _choose(camera: Camera3D) -> void:
	var stations := get_tree().get_first_node_in_group("stations")
	if stations == null:
		return
	var asked := Time.get_ticks_msec() < _asked_until
	var full: bool = Settings.get_value("gameplay/hint_level") == "full"
	for place: String in NAMES:
		var control: BoatControl = stations.controls.get(NAMES[place][1])
		var show := control != null and is_instance_valid(control.part) and (asked or full and not known(place))
		if show:
			var at := control.part.global_position
			show = camera.global_position.distance_to(at) < REACH and not _hidden(camera, at)
			if show:
				if not _labels.has(place):
					_labels[place] = _make(NAMES[place][0])
				_labels[place].set_meta("at", at)
		if not show and _labels.has(place):
			_labels[place].queue_free()
			_labels.erase(place)


func _hidden(camera: Camera3D, at: Vector3) -> bool:
	var wall := camera.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(camera.global_position, at, 1))
	return not wall.is_empty() and wall.position.distance_to(at) > 0.8


func _make(text: String) -> PanelContainer:
	var box := PanelContainer.new()
	box.theme_type_variation = "Hud"
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(Kit.label(text, "Small"))
	add_child(box)
	Kit.appear(box, 0.3)
	return box
