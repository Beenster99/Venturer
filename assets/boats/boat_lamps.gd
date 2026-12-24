class_name BoatLamps
extends RefCounted
## How the electric light behaves room by room: a room that loses its power flickers and goes dark, the red lamps and
## a hand lamp come on there, fire and flood make lamps unsteady, and a close charge bursts some of the glass.

const HAND_LAMP := preload("res://assets/parts/hand_lamp_mesh.glb")
const SHARDS := preload("res://assets/boats/lamp_shards.gd")
const REMAINS := preload("res://assets/parts/broken_lamp.gdshader")
## Share of full brightness that each kind of lamp gives in each state. "dark" is a room without power: only what
## runs from its own battery is left.
const LEVELS := {
	"white": {"white": 1.0, "chart": 1.0, "shade": 1.0, "dial": 1.0, "red": 0.0, "hand": 0.0},
	"red": {"white": 0.0, "chart": 0.0, "shade": 0.0, "dial": 0.9, "red": 1.0, "hand": 0.0},
	"emergency": {"white": 0.0, "chart": 0.35, "shade": 0.12, "dial": 0.5, "red": 0.28, "hand": 0.6},
	"dark": {"white": 0.0, "chart": 0.0, "shade": 0.0, "dial": 0.35, "red": 0.22, "hand": 1.0},
}
const FAILS_IN := 0.8       # seconds of flicker as the power goes
const HAND_LAMP_AFTER := 2.6 # then darkness, until somebody has found the hand lamp
const BURST_FROM := 0.45    # the weakest shock that breaks glass
const NEW_BULBS_AFTER_S := 900.0  # of the boat's own time, once things are quiet

var _rooms: Dictionary = {}    # compartment: {power, uneasy}
var _broken: Array[Dictionary] = []
var _last_blow_s := 0.0


## Hangs a hand lamp, still unlit, beside the first red lamp of each compartment.
static func hang_hand_lamps(rooms: BoatRooms) -> void:
	var hung := {}
	for bulb: Node3D in rooms.find_children("Lamp_red_*", "Node3D", true, false):
		var at := rooms.to_local(bulb.global_position)
		var id := rooms.compartment_at(at)
		if hung.has(id) or _in_tower(rooms, id):
			continue
		hung[id] = true
		var lamp: Node3D = HAND_LAMP.instantiate()
		lamp.name = "Hand_lamp_" + id
		var side := 1.0 if at.x >= 0.0 else -1.0
		_room_of(bulb, rooms).add_child(lamp)
		var along := 0.3 if rooms.compartment_at(at + Vector3(0, 0, 0.35)) == id else -0.3
		lamp.global_position = rooms.to_global(Vector3(side * maxf(absf(at.x), 0.55), at.y + 0.02, at.z + along))
		lamp.visible = false


static func _in_tower(rooms: BoatRooms, id: String) -> bool:
	return rooms.towers.any(func(t: Dictionary) -> bool: return t.name == id)


static func _room_of(node: Node, rooms: BoatRooms) -> Node:
	while node.get_parent() != rooms:
		node = node.get_parent()
	return node


## Reads the snapshot's damage. Returns true when any room's light has to change.
func read(damage: Dictionary) -> bool:
	var changed := false
	for c: Dictionary in damage.get("compartments", []):
		var now := {"power": bool(c.get("power", true)), "uneasy": clampf(maxf(float(c.get("fire", 0.0)) * 1.6, float(c.get("water", 0.0)) * 2.0 - 0.3), 0.0, 1.0)}
		var was: Dictionary = _rooms.get(c.id, {"power": true, "uneasy": 0.0})
		if now.power != was.power or absf(now.uneasy - was.uneasy) > 0.03 or (now.uneasy == 0.0 and was.uneasy > 0.0):
			_rooms[c.id] = now
			changed = true
	return changed


func has_power(room: String) -> bool:
	return _rooms.get(room, {}).get("power", true)


## How unsteady the light is in this room, 0 to 1.
func uneasy(room: String) -> float:
	return _rooms.get(room, {}).get("uneasy", 0.0)


func any_uneasy() -> bool:
	return _rooms.values().any(func(r: Dictionary) -> bool: return r.power and r.uneasy > 0.0)


## Share of full brightness this lamp should come to.
func wanted(lamp: Dictionary, mode: String) -> float:
	return 0.0 if lamp.get("broken", false) else LEVELS["dark" if not has_power(lamp.room) else mode][lamp.kind]


## A close charge bursts some glass. Everyone aboard sees the same lamps go, because the event alone decides.
## A third of a room's lamps at most, so no room is left without light for good.
func burst(lamps: Array[Dictionary], event: Dictionary) -> int:
	var shock := float(event.get("shock", 0.0))
	_last_blow_s = maxf(_last_blow_s, float(event.get("t", 0.0)))
	if shock < BURST_FROM:
		return 0
	var chance := inverse_lerp(BURST_FROM, 1.0, shock) * 0.22 + 0.03
	var rooms := {}
	for lamp in lamps:
		if lamp.kind in ["white", "shade"] and lamp.bulb:
			rooms.get_or_add(lamp.space, []).append(lamp)
	var gone := 0
	for id: String in rooms:
		var here: Array = rooms[id]
		var left := here.size() / 3 - here.filter(func(l: Dictionary) -> bool: return l.get("broken", false)).size()
		for lamp: Dictionary in here:
			var luck := RandomNumberGenerator.new()
			luck.seed = hash([int(event.get("id", 0)), str(lamp.bulb.name)])
			luck.randf()
			if left > 0 and not lamp.get("broken", false) and luck.randf() < chance:
				_break(lamp, luck)
				left -= 1
				gone += 1
	return gone


func _break(lamp: Dictionary, luck: RandomNumberGenerator) -> void:
	lamp.broken = true
	lamp.level = 0.0
	var bulb: MeshInstance3D = lamp.bulb
	var box := bulb.mesh.get_aabb()
	var remains := ShaderMaterial.new()
	remains.shader = REMAINS
	remains.set_shader_parameter("seed", luck.randf() * 50.0)
	remains.set_shader_parameter("rim_m", box.end.z)
	bulb.set_surface_override_material(0, remains)
	var shards: Node3D = SHARDS.new()
	bulb.get_parent().add_child(shards)
	shards.global_position = bulb.to_global(box.get_center())
	shards.burst(luck)
	lamp.shards = shards
	_broken.append(lamp)


## New bulbs and glasses are fitted when it has been quiet for a while. Returns true when some were.
func mend(now_s: float) -> bool:
	if _broken.is_empty() or now_s < _last_blow_s + NEW_BULBS_AFTER_S:
		return false
	for lamp in _broken:
		lamp.broken = false
		(lamp.bulb as MeshInstance3D).set_surface_override_material(0, lamp.glow)
		if is_instance_valid(lamp.shards):
			lamp.shards.queue_free()
	_broken.clear()
	return true
