extends Node
## STUB by lead: solo play only. Owned by the coop thread. The public members are the contract.

signal crew_changed  ## `crew` changed: someone joined, left, renamed, or took a station.
signal connection_failed(reason: String)
signal order_refused(order_name: String, reason: String)

## peer_id -> {"name": String, "station": StringName, "ready": bool, "ping_ms": int}
var crew: Dictionary = {}
var join_code := ""


func host_solo() -> void:
	crew = {1: {"name": Settings.get_value("multiplayer.player_name"), "station": &"", "ready": true, "ping_ms": 0}}
	crew_changed.emit()

func host_online() -> void:
	host_solo()

func join(_code: String) -> void:
	connection_failed.emit("Online play is not in this build yet.")

func leave() -> void:
	crew = {}
	join_code = ""

func is_host() -> bool:
	return true

func my_id() -> int:
	return 1

func broadcast_start(session: Dictionary) -> void:
	Game.load_patrol(session)

func everyone_ready() -> void:
	await get_tree().process_frame

func send_order(order_name: String, args: Dictionary) -> void:
	var refusal: String = Sim.execute(order_name, args, my_id())
	if refusal != "":
		order_refused.emit(order_name, refusal)

func take_station(station: StringName) -> void:
	crew[my_id()].station = station
	crew_changed.emit()
	Events.station_entered.emit(station)

func leave_station() -> void:
	var old: StringName = crew[my_id()].station
	crew[my_id()].station = &""
	crew_changed.emit()
	Events.station_left.emit(old)
