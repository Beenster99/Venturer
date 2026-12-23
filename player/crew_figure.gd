class_name CrewFigure
extends Node3D
## One visible person. Positions arrive about 15 times a second and are drawn slightly late, so they move smoothly.

const DELAY_S := 0.13

var player_name := ""
var peer_id := 0
var _past: Array = []      # [time, pose]
var _hand := Vector3.INF


func become_player(called: String, id: int) -> void:
	player_name = called
	peer_id = id


func place(at: Transform3D) -> void:
	global_transform = at


func stand_at(at: Transform3D, _pose_name: String, _look: int, _busy := false) -> void:
	global_transform = at


func follow(pose: Dictionary, hand: Vector3) -> void:
	_past.append([Time.get_ticks_msec() / 1000.0, pose])
	_hand = hand
	if _past.size() > 12:
		_past.pop_front()


## The pose to draw now, between two that arrived.
func present() -> Dictionary:
	if _past.is_empty():
		return {}
	var now := Time.get_ticks_msec() / 1000.0 - DELAY_S
	while _past.size() > 2 and _past[1][0] < now:
		_past.pop_front()
	var a: Array = _past[0]
	var b: Array = _past[-1] if _past.size() < 2 else _past[1]
	if b[0] <= a[0]:
		return b[1]
	var t := clampf((now - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var out: Dictionary = b[1].duplicate()
	out.at = (a[1].at as Vector3).lerp(b[1].at, t)
	out.yaw = lerp_angle(a[1].yaw, b[1].yaw, t)
	out.pitch = lerpf(a[1].pitch, b[1].pitch, t)
	return out
