extends RefCounted
## A tiny world with the simulation's shape, for testing the network without it.

signal event_raised(event: Dictionary)

class Clock:
	var multiplier := 1
	func drop() -> void: multiplier = 1
	var players: Array = []
	func set_players(ids: Array) -> void:
		players = ids

var clock := Clock.new()
var time := 0.0
var rudder := 0.0
var votes := {}
var assist := {}
var log: Array = []


static func create(_scenario: String, _options: Dictionary) -> Object:
	return load("res://net/tests/fake_world.gd").new()


func advance(delta: float) -> void:
	var before := int(time)
	time += delta
	if int(time) != before:
		event_raised.emit({"id": int(time), "type": "tick", "t": time, "severity": "info", "text": "Tick"})


func command(command_name: String, args: Dictionary, player: int) -> Dictionary:
	log.append([command_name, player])
	match command_name:
		"rudder":
			if absf(args.get("angle_deg", 0.0)) > 30.0:
				return {"ok": false, "reason": "The rudder only goes to 30 degrees."}
			rudder = args.angle_deg
		"assist":
			assist[args.job] = args.on
		"time_vote":
			votes[player] = args.multiplier
	return {"ok": true, "reason": ""}


func snapshot(_sections: Array = []) -> Dictionary:
	return {"clock": {"time_s": time, "multiplier": 1.0, "votes": votes, "players": clock.players},
		"boat": {"rudder_deg": rudder, "depth_m": 20.0 + sin(time)}, "crew": {"assist": assist},
		"filler": range(200)}


func scene_state() -> Dictionary:
	return {"ships": [{"id": 1, "x_m": time * 5.0}], "boat": {"speed_kn": 3.0}}
