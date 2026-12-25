class_name GunSound
extends Node
## The boat's own guns. In the open a shot comes from the gun itself; below it is a blow on the hull, with what
## the open hatches let down. The light gun is a loop that keeps time with the weapon's own rate, and ends on a whole round.

const AIR_DB := {"oerlikon": -5.0, "vickers": -9.0}
const HULL_DB := {"oerlikon": -19.0, "vickers": -26.0}
const DECK_BELOW_DB := 0.0
const LOST_PER_METRE_DB := 0.3      ## along the hull, from under the gun
const FAR_VIEW_DB := -5.0           ## from the outside view, some way off
const TRUST_S := 0.6                ## how long a burst may run on before the boat's own state is asked whether it does

var outside := false
var _acoustics: BoatAcoustics
var _air := AudioStreamPlayer3D.new()
var _hull := AudioStreamPlayer3D.new()
var _firing := false
var _kind := ""
var _gap := 0.1
var _burst_s := 0.0
var _stop_in := -1.0
var _loaded := true


func _init(acoustics: BoatAcoustics) -> void:
	_acoustics = acoustics


func _ready() -> void:
	for p: AudioStreamPlayer3D in [_air, _hull]:
		p.attenuation_filter_db = 0.0
		p.unit_size = 14.0
		p.panning_strength = 0.8
		p.bus = &"Sea" if p == _air else &"HullEffects"
		add_child(p)


func _exit_tree() -> void:
	for p: AudioStreamPlayer3D in [_air, _hull]:
		p.stop()
		p.stream = null


func deck_fired() -> void:
	var db := _air_db()
	var at := _offset("deck")
	var small := 1.0 if _calibre() > 90.0 else 1.12
	Audio.play("deck_gun", at, db, small)
	Audio.play("gun_fire", at, db, small)
	if _is_below():
		Audio.play("deck_gun_below", _toward("deck"), DECK_BELOW_DB - _along("deck"), small)
		if _along("deck") < 5.0:
			Audio.play("rattle", _acoustics.ear + Vector3(randf_range(-1.2, 1.2), 0.4, randf_range(-1.2, 1.2)), -6.0)


func light_gun(on: bool) -> void:
	if not on:
		if _firing and _stop_in < 0.0:
			_stop_in = _gap - fmod(_air.get_playback_position(), _gap)
		return
	_stop_in = -1.0
	if _firing:
		return
	var weapon: String = Gunner.state("light").get("weapon", "vickers_k")
	_kind = "oerlikon" if weapon.begins_with("oerlikon") else "vickers"
	_gap = 60.0 / float(SimData.weapon(weapon).rate_per_min)
	_firing = true
	_burst_s = 0.0
	_air.stream = SoundTable.stream(_kind + "_loop", true)
	_hull.stream = SoundTable.stream(_kind + "_below", true)
	_place()
	_air.play()
	_hull.play()


func is_firing() -> bool:
	return _firing


func _process(delta: float) -> void:
	_breech()
	if not _firing:
		return
	_place()
	_burst_s += delta
	if _burst_s > TRUST_S and _stop_in < 0.0 and not Gunner.state("light").get("firing", false):
		light_gun(false)
	if _stop_in >= 0.0:
		_stop_in -= delta
		if _stop_in <= 0.0:
			_firing = false
			_stop_in = -1.0
			_air.stop()
			_hull.stop()
			Audio.play(_kind + "_last", _offset("light"), _air_db())


func _place() -> void:
	_air.position = _acoustics.ear + _offset("light")
	_air.volume_db = AIR_DB[_kind] + _air_db()
	_hull.position = _acoustics.ear + _toward("light")
	_hull.volume_db = HULL_DB[_kind] - _along("light") if _is_below() else -80.0


## The shell going home and the block closing, for those near enough to hear it. A player who loads makes his own sounds.
func _breech() -> void:
	var loaded: bool = Gunner.state("deck").get("loaded", true)
	if loaded and not _loaded and not _is_below() and not outside and Audio.since("breech_shut") > 1.5:
		Audio.play("breech", _offset("deck"))
	_loaded = loaded


func _is_below() -> bool:
	return not outside and _acoustics.room != "bridge"


## The Sea bus is dulled below decks already; the plating takes something more.
func _air_db() -> float:
	return FAR_VIEW_DB if outside else (-6.0 if _is_below() else 0.0)


func _where(gun: String) -> Vector3:
	return _acoustics.bridge_at + (Vector3(0.4, -1.0, -7.5) if gun == "deck" else Vector3(0.0, 1.2, 2.6))


func _along(gun: String) -> float:
	return absf(_acoustics.ear.z - _where(gun).z) * LOST_PER_METRE_DB


## Overhead, and from the end of the room nearer the gun.
func _toward(gun: String) -> Vector3:
	return Vector3(0.0, 2.0, clampf(_where(gun).z - _acoustics.ear.z, -6.0, 6.0))


## From the listener to the gun. Whoever works it has it just in front of him, whichever way it points.
func _offset(gun: String) -> Vector3:
	if outside:
		return Vector3(0.0, 0.0, -6.0)
	if Gunner.holder(gun) == Net.local_peer_id():
		var train := deg_to_rad(float(Gunner.state(gun).get("train_deg", 0.0)))
		return Vector3(sin(train), 0.1, -cos(train)) * 2.0
	return _where(gun) - _acoustics.ear


static func _calibre() -> float:
	return 76.0 if Gunner.state("deck").get("weapon", "") == "qf3in" else 102.0
