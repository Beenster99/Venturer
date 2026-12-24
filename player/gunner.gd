class_name Gunner
extends Node
## A player at one of the guns. The mouse trains it and the gun follows at its own pace; the player looks along the sight.
## The deck gun's range is set on the sight, so the cross only has to lie on the target. The light gun shoots where it points.

const LAY_EVERY_S := 0.06
const LOAD_EVERY_S := 1.0
const STEP_IN_S := 0.7
const AHEAD_DEG := 7.0            ## how far the hand may run ahead of the gun
const RANGE_STEP_M := 50.0
const FOV := {"deck": [48.0, 11.0], "light": [62.0, 38.0]}      ## the open sight, and through the glass or a closer look
const SPOT_S := 6.0

var gun := ""                      ## "deck", "light", or "" when at neither
var train := 0.0                   ## where the gun points now, as this computer reckons it
var elevation := 0.0               ## the light gun's barrel; for the deck gun, how high he looks
var range_m := 1500.0
var zoomed := false
var spot := ""                     ## the last fall of shot, as he sees it
var lands_in := 0.0                ## seconds until the shell in the air comes down
var into := 0.0                    ## 0 on the bridge, 1 at the gun

var _train_to := 0.0
var _elevation_to := 0.0
var _sent := Vector2.INF
var _lay_wait := 0.0
var _load_wait := 0.0
var _loading := false
var _firing := false
var _spot_s := 0.0
var _lost_s := 0.0
var _weapon := {}


func _ready() -> void:
	Net.sim_event.connect(_on_event)


static func state(id: String) -> Dictionary:
	return Net.snapshot.get("weapons", {}).get("guns", {}).get(id, {})


## Who has this gun: a player's number, or 0.
static func holder(id: String) -> int:
	var who: Variant = state(id).get("gunner")
	return int(who) if who != null else 0


func is_at_one() -> bool:
	return gun != ""


func take(id: String) -> void:
	gun = id
	var now := state(id)
	_weapon = SimData.weapon(now.weapon)
	train = now.train_deg
	_train_to = train
	elevation = now.elevation_deg if id == "light" else 0.0
	_elevation_to = elevation
	_sent = Vector2.INF
	_lost_s = 0.0
	into = 0.0
	zoomed = false
	spot = ""
	lands_in = 0.0
	_loading = false
	_firing = false
	if id == "deck":
		var plotted := plot_range()
		range_m = plotted if plotted > 0.0 else clampf(now.range_m, 800.0, most_range())
	Net.send_command("gun_take", {"gun": id, "on": true})


func leave() -> void:
	if gun == "":
		return
	release()
	Net.send_command("gun_take", {"gun": gun, "on": false})
	gun = ""


func most_range() -> float:
	return floorf(SimGunnery.flight(_weapon, _weapon.elevation_deg[1]).x / RANGE_STEP_M) * RANGE_STEP_M


## The elevation that drops a shell at this range.
func elevation_for(metres: float) -> float:
	var low: float = maxf(0.0, _weapon.elevation_deg[0])
	var high: float = _weapon.elevation_deg[1]
	for i in 14:
		var middle := (low + high) * 0.5
		if SimGunnery.flight(_weapon, middle).x < metres:
			low = middle
		else:
			high = middle
	return (low + high) * 0.5


## The plot's range to whatever lies nearest the line of sight, or 0 when it has none.
func plot_range() -> float:
	var best := 0.0
	var least := 6.0
	var heading: float = Net.snapshot.get("boat", {}).get("heading_deg", 0.0)
	for c: Dictionary in Net.snapshot.get("contacts", []):
		if c.get("bearing_deg") == null or c.get("range_m") == null:
			continue
		var off := absf(SimUnits.wrap180(c.bearing_deg - heading - train))
		if off < least:
			least = off
			best = c.range_m
	return best


## pixels: mouse travel, right and up.
func steer(right: float, up: float) -> void:
	var fine: float = 0.055 * FOV[gun][int(zoomed)] / 48.0
	var arc: float = state(gun).get("train_limit_deg", 180.0)
	_train_to = train + clampf(SimUnits.wrap180(_train_to + right * fine - train) if arc >= 180.0 else _train_to + right * fine - train, -AHEAD_DEG, AHEAD_DEG)
	if arc < 180.0:
		_train_to = clampf(_train_to, -arc, arc)
	var limits: Array = [-12.0, 14.0] if gun == "deck" else _weapon.elevation_deg
	_elevation_to = clampf(clampf(_elevation_to + up * fine, elevation - AHEAD_DEG, elevation + AHEAD_DEG), limits[0], limits[1])


func set_range(steps: float) -> void:
	if gun == "deck":
		range_m = clampf(snappedf(range_m, RANGE_STEP_M) + steps * RANGE_STEP_M * (1.0 if zoomed else 2.0), 200.0, most_range())


## The trigger: fires when she is loaded, and otherwise loads her.
func press() -> void:
	var now := state(gun)
	if now.get("loaded", false):
		_firing = true
		Net.send_command("gun_trigger", {"gun": gun, "on": true})
	else:
		_loading = true
		_load_wait = 0.0


func release() -> void:
	if _firing and gun == "light":
		Net.send_command("gun_trigger", {"gun": gun, "on": false})
	_firing = false


## Returns false when the gun has been taken from him: she is diving, or it is wrecked.
func step(delta: float) -> bool:
	var now := state(gun)
	_lost_s = _lost_s + delta if holder(gun) != Net.local_peer_id() else 0.0
	if _lost_s > 1.5:
		gun = ""
		return false
	if now.is_empty():
		return true
	into = move_toward(into, 1.0, delta / STEP_IN_S)
	var turn: float = SimUnits.wrap180(_train_to - train) if now.train_limit_deg >= 180.0 else _train_to - train
	var pace: float = _weapon.train_rate_dps * delta
	train = SimUnits.wrap180(train + clampf(turn * (1.0 - exp(-delta * 14.0)), -pace, pace))
	elevation += clampf((_elevation_to - elevation) * (1.0 - exp(-delta * 14.0)), -_weapon.elevate_rate_dps * delta, _weapon.elevate_rate_dps * delta)
	_lay_wait -= delta
	var lay := Vector2(train, elevation_for(range_m) if gun == "deck" else elevation)
	if _lay_wait <= 0.0 and (_sent == Vector2.INF or absf(lay.x - _sent.x) > 0.004 or absf(lay.y - _sent.y) > 0.004):
		_lay_wait = LAY_EVERY_S
		_sent = lay
		Net.send_command("gun_lay", {"gun": gun, "train_deg": lay.x, "elevation_deg": lay.y})
	if now.get("loaded", false) or now.get("rounds", 0) <= 0:
		_loading = false
	elif gun == "light" and now.get("in_drum", 0) <= 0:
		_loading = true          # he changes the drum without being told
	_load_wait -= delta
	if _loading and _load_wait <= 0.0:
		_load_wait = LOAD_EVERY_S
		Net.send_command("gun_load", {"gun": gun})
	_spot_s -= delta
	if _spot_s <= 0.0:
		spot = ""
	lands_in = maxf(0.0, lands_in - delta)
	return true


## How high the barrel points, which for the deck gun is not where he looks.
func barrel() -> float:
	return elevation_for(range_m) if gun == "deck" else elevation


func fov() -> float:
	return FOV[gun][int(zoomed)]


## His eye, in the boat's inside places. The sight keeps level while the boat rolls under it.
func eye(inside: Node3D, mount: GunMount) -> Transform3D:
	var boat := inside.global_transform.basis.orthonormalized()
	var bow := -boat.z
	var level := Basis(Vector3.UP, atan2(-bow.x, -bow.z) - deg_to_rad(train)) * Basis(Vector3.RIGHT, deg_to_rad(elevation))
	return Transform3D(boat.inverse() * level, mount.eye(inside, zoomed))


func is_loading() -> bool:
	return _loading


func _on_event(event: Dictionary) -> void:
	if gun != "deck":
		return
	match event.get("type"):
		"gun_fired" when event.get("by") == "us" and event.has("elevation_deg"):
			lands_in = SimGunnery.flight(_weapon, event.elevation_deg).y
			spot = ""
		"shell_fall":
			var word: String = event.get("fall", "")
			spot = {"hit": "Hit!", "short": "Short. Add range", "over": "Over. Take off range", "wide": "Wide of her"}.get(word, "Splash" if event.get("seen", false) else "Not seen to fall")
			_spot_s = SPOT_S
