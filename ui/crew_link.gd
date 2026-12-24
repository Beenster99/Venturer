class_name CrewLink
extends Node
## The menus' view of Net. Fills in quiet defaults for anything Net does not offer, so a screen never
## has to ask. All names follow the interface agreed with the coop thread.

signal roster_changed
signal options_changed
signal connection_changed(state: String)
signal connection_text(text: String)
signal join_failed(reason: String)
signal vote_changed
signal host_link_changed
signal connection_check_changed(report: Dictionary)
signal join_requested(id: int, player_name: String)  ## The host is asked to let somebody in
signal join_request_ended(id: int)
signal page_shared(from_name: String, page_id: String)


var _station := ""      ## Chosen by the host before Net had a seat to put it on


func _ready() -> void:
	connection_changed.connect(func(now: String) -> void:
		if now == "lobby" and is_host() and _station != "":
			Net.set_station(_station)
		if now != "hosting":
			_station = "")
	_link("roster_changed", func() -> void: roster_changed.emit())
	_link("options_changed", func() -> void: options_changed.emit())
	_link("speed_vote_changed", func() -> void: vote_changed.emit())
	_link("host_link_changed", func(_status: String, _text: String) -> void: host_link_changed.emit())
	_link("connection_check_changed", func(report: Dictionary) -> void: connection_check_changed.emit(report))
	_link("join_failed", func(reason: String) -> void: join_failed.emit(reason))
	_link("page_shared", func(who: String, page: String) -> void: page_shared.emit(who, page))
	_link("join_requested", func(id: int, player_name: String) -> void: join_requested.emit(id, player_name))
	_link("join_request_ended", func(id: int) -> void: join_request_ended.emit(id))
	_link("connection_progress", func(text: String) -> void: connection_text.emit(text))
	_link("notice", func(text: String) -> void: UI.notice(text))
	for info in Net.get_signal_list():
		if info.name == "state_changed":
			if info.args.is_empty():
				Net.state_changed.connect(func() -> void: connection_changed.emit(state()))
			else:
				Net.state_changed.connect(func(new_state: String) -> void: connection_changed.emit(new_state))


func _link(signal_name: String, target: Callable) -> void:
	if Net.has_signal(signal_name):
		Net.connect(signal_name, target)


func _call(method: String, args: Array = [], fallback: Variant = null) -> Variant:
	return Net.callv(method, args) if Net.has_method(method) else fallback


func state() -> String:
	return _call("get_state", [], Net.get("state"))


func is_host() -> bool:
	return Net.is_host()


func host(options: Dictionary) -> int:
	if Net.has_method("host_session"):
		var result: Variant = Net.host_session(options)
		return result if result is int else OK
	Net.callv("host_game", [options.get("solo", false)])
	return OK


func join(code: String) -> int:
	if Net.has_method("join_session"):
		var result: Variant = Net.join_session(code)
		return result if result is int else OK
	Net.callv("join_game", [code])
	return OK


func leave() -> void:
	if Net.has_method("leave_session"):
		Net.leave_session()
	else:
		Net.callv("leave", [])


func code() -> String:
	return _call("get_join_code", [], "")


## [{peer_id, name, station, ready, is_host, is_local, ping_ms, load_progress, load_label, connected, talking, stand_in}]
func roster() -> Array:
	var out: Array = _call("get_roster", [], [])
	if out.is_empty() and (is_host() or state() == "offline"):
		# Net seats the host once the router has answered; until then we are here all the same
		out = [{"peer_id": 1, "name": Settings.get_value("multiplayer/player_name"), "station": _station, "ready": true,
			"is_host": true, "is_local": true, "ping_ms": 0, "load_progress": 0.0, "connected": true}]
	return out


func me() -> Dictionary:
	for player: Dictionary in roster():
		if player.get("is_local", false):
			return player
	return {}


func is_alone() -> bool:
	return roster().size() <= 1


## Whether this copy can test the way to the others. It can't while a game is open.
func can_check_connection() -> bool:
	return Net.has_method("check_connection") and state() == "offline"


func check_connection() -> void:
	_call("check_connection")


func stop_connection_check() -> void:
	_call("stop_connection_check")


## How the router took the request to let friends in: {status, text, port}. Host only.
func host_link() -> Dictionary:
	return _call("get_host_link", [], {}) if is_host() else {}


func options() -> Dictionary:
	return _call("get_options", [], {})


func set_options(changes: Dictionary) -> void:
	_call("set_options", [changes])


func set_ready(on: bool) -> void:
	_call("set_ready", [on])


func set_station(id: String) -> void:
	if state() == "hosting":
		_station = id
	elif Net.has_method("set_station"):
		Net.set_station(id)
	else:
		_call("claim_station", [id])


func remove(peer_id: int) -> void:
	_call("remove_player", [peer_id])


func set_muted(peer_id: int, on: bool) -> void:
	_call("set_player_muted", [peer_id, on])


func set_load_progress(ratio: float, label: String) -> void:
	_call("set_load_progress", [ratio, label])


func share_page(page_id: String) -> void:
	_call("share_page", [page_id])


func request_rate(rate: int) -> void:
	if Net.has_method("request_time_rate"):
		Net.request_time_rate(rate)
	else:
		Net.send_command("time_vote", {"multiplier": rate})


func vote() -> Dictionary:
	return _call("get_speed_vote", [], {})


func answer_vote(yes: bool) -> void:
	_call("answer_speed_vote", [yes])


func pause_vote(on: bool) -> void:
	if Net.has_method("set_pause_vote"):
		Net.set_pause_vote(on)
	else:
		Net.send_command("pause_vote", {"on": on})


func mic_level() -> float:
	return _call("get_mic_level", [], 0.0)
