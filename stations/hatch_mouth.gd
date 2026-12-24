class_name HatchMouth
extends RefCounted
## The way down from the open bridge: the whole mouth of the open hatch can be pointed at to take the ladder, and a line
## round its rim shows it. A little of the deck round it counts too, so nobody has to find the top rung in the dark.

const WIDE := Vector3(0.96, 0.44, 0.96)
const NEAR_M := 0.8          ## how far from the middle a man may look and still mean the hatch
const MOUTH_M := 0.38       ## the same past the open lid, which shuts it
const REACH_M := 3.2


static func fit(bridge: Node3D) -> void:
	var foot := bridge.find_child("Climb_bridge", true, false) as Node3D
	var hatch := bridge.find_child("Door_conning_tower_bridge", true, false) as Node3D
	if hatch == null:
		return
	var mouth := Node3D.new()
	mouth.name = "HatchMouth"
	mouth.set_meta("control_id", "ladder_bridge")
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = WIDE
	var lid := hatch.find_children("*", "CollisionShape3D", true, false)[0] as Node3D
	var at := HeavingLine._place(lid, bridge)
	mouth.position = Vector3(at.x, HeavingLine._place(foot, bridge).y if foot != null else at.y, at.z)
	var area := Area3D.new()
	area.collision_layer = 1 << 2
	area.collision_mask = 0
	area.add_child(shape)
	mouth.add_child(area)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.36
	rim.outer_radius = 0.41
	rim.rings = 48
	rim.ring_segments = 8
	var line := Outline.shape_for(rim)
	line.position.y = at.y - mouth.position.y + 0.06
	mouth.add_child(line)
	bridge.add_child(mouth)
