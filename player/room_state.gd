class_name RoomState
extends RefCounted
## What it is like in the place where somebody stands: how deep the water is, how thick the smoke, whether the lamps
## have gone. Everyone aboard asks here, so that legs, lamps and coughs agree with what is drawn.

const CEILING_M := 2.3          ## a room full of water is full to here
const BILGE := 0.10             ## this share of a room's water lies under the floor plates
const OUTSIDE_M := 1.2          ## this far up the tower is the open bridge
const DARK := 0.35              ## with less light than this in a room, a man wants a lamp
const WAIST_M := 1.0
const CHEST_M := 1.35

static var rooms: BoatRooms     ## the boat being walked about in, or null


## The compartment here as the boat reports it, or empty.
static func at(place: Vector3) -> Dictionary:
	var id := name_at(place)
	if id == "":
		return {}
	for c: Dictionary in Net.snapshot.get("damage", {}).get("compartments", []):
		if c.id == id:
			return c
	return {}


static func name_at(place: Vector3) -> String:
	if not is_instance_valid(rooms) or not rooms.is_inside_tree():
		return ""
	var here := rooms.to_local(place) + Vector3.UP * 0.5
	for tower: Dictionary in rooms.towers:
		if here.y > float(tower.floor) + 0.5 + CEILING_M + OUTSIDE_M:
			return ""
	return rooms.compartment_at(here)


## Height of the water's surface here. -INF where it is dry.
static func water_top(place: Vector3) -> float:
	if not is_instance_valid(rooms) or not rooms.is_inside_tree():
		return -INF
	var drawn := rooms.get_tree().get_first_node_in_group("damage_view")
	if drawn != null and drawn.has_method("water_top"):
		return drawn.call("water_top", place)
	var c := at(place)
	if float(c.get("water", 0.0)) <= BILGE:
		return -INF
	var sole := 0.0
	for tower: Dictionary in rooms.towers:
		if tower.name == c.id:
			sole = tower.floor
	return sole + remap(c.water, BILGE, 1.0, 0.05, CEILING_M)


## How far up somebody standing here the water comes, in metres.
static func depth_at(feet: Vector3) -> float:
	return maxf(0.0, water_top(feet) - feet.y)


## The smoke a man breathes with his head at this height. It hangs under the deckhead and comes lower as it thickens.
static func smoke_at(feet: Vector3, head_m := 1.6) -> float:
	var smoke: float = at(feet).get("smoke", 0.0)
	return smoke * lerpf(clampf(head_m / 1.6, 0.4, 1.0), 1.0, smoothstep(0.55, 0.9, smoke))


## Tells whoever draws the water that somebody is moving through it.
static func wade(feet: Vector3, speed: float) -> void:
	var drawn := rooms.get_tree().get_first_node_in_group("damage_view") if is_instance_valid(rooms) and rooms.is_inside_tree() else null
	if drawn != null and drawn.has_method("wade"):
		drawn.call("wade", feet, speed)


## Where the fire is in a compartment, or INF when nobody knows.
static func fire_at(id: String) -> Vector3:
	var drawn := rooms.get_tree().get_first_node_in_group("damage_view") if is_instance_valid(rooms) and rooms.is_inside_tree() else null
	return drawn.call("fire_at", id) if drawn != null and drawn.has_method("fire_at") else Vector3.INF


static func is_dark(place: Vector3) -> bool:
	return at(place).get("light", 1.0) < DARK


## No place to stay in: too deep, burning hard, or thick with smoke. A man with the watch stands more.
static func is_bad(place: Vector3, on_watch := false) -> bool:
	var c := at(place)
	return depth_at(place) > WAIST_M or c.get("fire", 0.0) > (0.75 if on_watch else 0.35) or c.get("smoke", 0.0) > (0.92 if on_watch else 0.7)


## What water does to a walk: hardly anything at the ankles, a third of the pace at the chest.
static func pace(depth: float) -> float:
	return lerpf(1.0, 0.33, smoothstep(0.08, 1.25, depth))


## Plays a sound if the boat has it.
static func sound(id: String, place: Vector3, db := 0.0) -> void:
	if SoundTable.SOUNDS.has(id):
		Audio.play(id, place, db)
