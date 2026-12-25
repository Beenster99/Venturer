extends Node
## Autoload "Net". Hosting, joining, the crew list, and everything that travels between players.
##
## The host's computer runs the only simulation. Everyone, the host included, reads `snapshot`, `scene_state` and
## `sim_event`, and acts through `send_command`, so stations never need to know who is hosting. Playing alone is hosting
## with nobody else aboard.

signal roster_changed
signal state_changed(state: String)
signal join_failed(reason: String)
signal connection_progress(text: String)
signal host_link_changed(status: String, text: String)  ## See get_host_link().
signal connection_check_changed(report: Dictionary)  ## See check_connection().
signal options_changed
signal speed_vote_changed
signal page_shared(from_name: String, page_id: String)
signal notice(text: String)
signal snapshot_changed
signal scene_state_changed
signal sim_event(event: Dictionary)
signal command_result(command: String, ok: bool, reason: String)
signal command_refused(command: String, reason: String)
signal patrol_starting(session: Dictionary)  ## On every machine: load now.
signal patrol_ready                          ## This machine may show the patrol.
signal desk_changed(key: String, value: Variant)  ## A small crew-wide setting that the simulation doesn't track.
signal pose_received(peer_id: int, pose: PackedByteArray)
signal join_requested(id: int, player_name: String)  ## The host has asked to approve newcomers. Reply with answer_join.
signal join_request_ended(id: int)           ## Answered, given up or timed out.
signal voice_received(peer_id: int, sequence: int, packet: PackedByteArray)

const PROTOCOL := 2
const DEFAULT_PORT := 24642
const MAX_PLAYERS := 3
const STATIONS: PackedStringArray = ["helm", "sensors", "attack", "engineering"]
const STATION_NAMES := {
	"helm": "Helm and depth", "sensors": "Hydrophone and chart", "attack": "Periscope and attack", "engineering": "Engineering"}
const STATION_JOBS := {
	"helm": ["helm", "depth"], "sensors": ["hydrophone", "plot"], "attack": ["periscope", "tubes"],
	"engineering": ["trim", "repair", "engines"]}

const STATE_INTERVAL := 0.2
const HISTORY := 40
const REJOIN_LIMIT_S := 1200.0    ## long enough for the host to start the computer again and go on from the save
const HOST_GONE_S := 25.0         ## after this it is more than a hiccup, and the friends are told so
const CODE_FILE := "user://crew_code"
const CODE_KEPT_S := 30.0 * 86400.0
const LOAD_LIMIT_S := 120.0
const AUTH_LIMIT_S := 10.0
const SILENCE_S := 20.0           ## the introduction service may be quiet this long before the host hears of it
const RENEW_WAY_S := 10800.0
const KNOCK_AGAIN_MS := 60000
const ASK_LIMIT_S := 60.0
const GIVE_BACK_S := 30.0      ## with full help from the crew, a job left alone this long goes back to the sailors
const JOB_ORDERS := {
	"rudder": "helm", "helm": "helm", "planes": "depth", "depth": "depth", "trim_pump": "trim", "hydrophone_train": "hydrophone",
	"hydrophone_sweep": "hydrophone", "periscope": "periscope", "periscope_train": "periscope", "periscope_zoom": "periscope",
	"observe": "periscope", "tube_load": "tubes", "tube_ready": "tubes", "bilge_pump": "repair", "diesel": "engines", "engine_clutch": "engines",
	"main_motor": "engines"}
const CH_STATE := 1
const CH_POSE := 2
const CH_VOICE := 3

var snapshot := {}       ## What the crew can know. Same on every machine.
var scene_state := {}    ## The truth, for drawing and spatial sound only. Never show it as text.
var scene: Dictionary:
	get: return scene_state
var roster: Array:
	get: return get_roster()
var room_code: String:
	get: return get_join_code()
var state: String:
	get: return _state
var introducer: Introducer
var finder: AddressFinder
## Tests put their own simulation here: func(options: Dictionary) -> Object
var world_factory := Callable()
var player_id := ""
var voice: VoiceChat

var _state := "offline"
var _epoch := 0
var _code: RoomCode
var _code_ready := false
var _hosting := false
var _solo := false
var _host_link := {"status": "", "text": "", "port": 0, "long_code": ""}
var _way := {}                 ## host: what is known of the way in: outside, router, firewall, introduced
var _finding_way := false
var _way_age := 0.0
var _silence := 0.0
var _check: ConnectionCheck
var _loaded_session := ""               # the patrol this machine already has in memory
var _options := {}
var _campaign_options := {}   # host only: what the campaign brings to this patrol, passed on to the sim as it is
var _progress_sent := -1000
var _resume := {}              ## a saved patrol about to go on, known to the host alone
var _seats: Array[Dictionary] = []      # host only, the authority
var _roster: Array = []                 # what everyone sees
var _pings := {}
var _peer: ENetMultiplayerPeer
var _port := 0
var _banned := {}
var _challenges := {}
var _vote_memory := {}
var _desk := {}

# Host: simulation and state sending
var _world: Object
var _stand_in: Object
var _stand_in_stations: Array = []
var _stand_in_clock := 0.0
var _state_timer := 0.0
var _sequence := 0
var _history := {}
var _acked := {}
var _acked_at := {}
var _budget := {}
var _asking := {}          # newcomers waiting for the host's yes
var _allowed := {}         # player ids the host has said yes to
var _worked_at := {}       # job -> when a player last worked it
var _give_back_timer := 0.0
var _punches: Array[Dictionary] = []
var _punch_timer := 0.0
var _keepalive := 0.0
var _ping_timer := 0.0
var _load_started := 0.0
var _offer := {}
var _offer_age := 0.0

# Client
var _received := {}
var _latest := 0
var _ending := {}                  ## How the patrol ended, for whoever comes aboard after that. A friend's copy: the one already told
var _entering := false             ## The host has let us aboard, but nothing is known of the boat yet
var _last_route := {}
var _auth_reply := {}
var _client_nonce := PackedByteArray()
var _connected := false
var _knocked_at := -1000000
var _knocked_for := 0.0        # the host's introduction that the last knock answered
var _progress_quiet := false   # the steps of calling again would hide what matters more
var _talk := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	introducer = Introducer.new()
	finder = AddressFinder.new()
	voice = VoiceChat.new()
	add_child(voice)
	add_child(introducer)
	add_child(finder)
	introducer.message_received.connect(_on_introduction)
	introducer.reachable_changed.connect(_on_introducer_reachable)
	introducer.woke.connect(func() -> void: _way_age = maxf(_way_age, 60.0))
	player_id = _load_player_id()
	var api := multiplayer as SceneMultiplayer
	api.server_relay = false
	api.allow_object_decoding = false
	api.auth_callback = _on_auth
	api.auth_timeout = AUTH_LIMIT_S
	api.peer_authentication_failed.connect(_stop_asking)
	api.peer_authenticating.connect(_on_peer_authenticating)
	api.peer_connected.connect(_on_peer_connected)
	api.peer_disconnected.connect(_on_peer_disconnected)
	api.connected_to_server.connect(func() -> void: _connected = true)
	api.server_disconnected.connect(_on_server_lost)
	var settings := get_node_or_null("/root/Settings")
	if settings != null:
		settings.connect("changed", func(key: String, _value: Variant) -> void:
			if key == "gameplay/crew_help" and _hosting:
				_crew_changed())


# ---------------------------------------------------------------- What other areas call

func get_state() -> String:
	return _state


func get_join_code() -> String:
	return _code.display() if _code != null and _code_ready else ""


## How friends can reach this host. status is "checking", "open" (the router opened the port), "manual" (something may
## stand in the way, and text says what to do) or "offline" (no internet address found). long_code lets a friend join
## without the introduction service. It holds this computer's address, so it is for copying, not for showing.
func get_host_link() -> Dictionary:
	return _host_link.duplicate()


func is_host() -> bool:
	return _hosting


func local_peer_id() -> int:
	return multiplayer.get_unique_id() if _peer != null else 1


## Tries everything that joining and hosting need, while no game is open. Each step sends connection_check_changed.
## The report has running, doing, verdict, hosting, joining, hosting_state, joining_state, rows [{name, state, text, fix}]
## and copy, a plain text without any address, name or code.
func check_connection() -> void:
	if _state != "offline" or _check != null:
		return
	_check = ConnectionCheck.new()
	_check.stun_servers = finder.stun_servers
	_check.use_upnp = finder.use_upnp
	_check.port = _free_port()
	_check.introduce_through(introducer)
	_check.changed.connect(func(report: Dictionary) -> void:
		connection_check_changed.emit(report)
		if not report.running:
			stop_connection_check())
	add_child(_check)


func stop_connection_check() -> void:
	if _check != null:
		_check.queue_free()
		_check = null


func host_game(solo := false) -> void:
	host_session({"solo": solo})


func join_game(code: String) -> void:
	join_session(code)


func leave() -> void:
	leave_session()


func claim_station(id: String) -> void:
	set_station(id)


## With solo set, nothing touches the network.
func host_session(options: Dictionary = {}) -> Error:
	if _state != "offline":
		return ERR_ALREADY_IN_USE
	stop_connection_check()
	_epoch += 1
	_hosting = true
	_reset_session()
	_resume = {}
	_options = {"boat_id": "t_class", "scenario_id": "first_contact", "difficulty": "normal", "aids": {},
		"max_rate": 60}
	_options.merge(options, true)
	_solo = _options.get("solo", false)
	_options.erase("solo")
	if _solo:
		_add_seat(1, player_id, _player_name())
		_push_roster()
		_set_state("lobby")
		return OK
	_set_state("hosting")
	_open_session(_epoch)
	return OK


func join_session(code_or_address: String) -> Error:
	if _state != "offline":
		return ERR_ALREADY_IN_USE
	var target := parse_target(code_or_address)
	if target.is_empty():
		join_failed.emit("That isn't a room code or an address. A room code has ten letters and numbers, like ABCDE-23456.")
		return ERR_INVALID_PARAMETER
	stop_connection_check()
	_epoch += 1
	_hosting = false
	_reset_session()
	_code = target.code
	_last_route = {"address": target.address, "port": target.port} if not target.address.is_empty() else {}
	_set_state("joining")
	_join(_epoch, target)
	return OK


## Accepts a room code, an address on the home network, or CODE@address:port for a port opened by hand.
static func parse_target(raw: String) -> Dictionary:
	var text := raw.strip_edges()
	var code: RoomCode = null
	var address := ""
	var at := text.find("@")
	if at >= 0:
		code = RoomCode.from_text(text.substr(0, at))
		if code == null:
			return {}
		address = text.substr(at + 1)
	else:
		code = RoomCode.from_text(text)
		if code == null:
			address = text
	var port := DEFAULT_PORT
	if not address.is_empty():
		if address.begins_with("["):
			var end := address.find("]")
			if address.substr(end + 1).begins_with(":"):
				port = int(address.substr(end + 2))
			address = address.substr(1, end - 1)
		elif address.count(":") == 1:
			port = int(address.get_slice(":", 1))
			address = address.get_slice(":", 0)
		var named := address.contains(".") and not address.contains(" ") and not address.begins_with(".")
		if port < 1 or port > 65535 or not (address.is_valid_ip_address() or named or address == "localhost"):
			return {}
	return {"code": code, "address": address, "port": port} if code != null or not address.is_empty() else {}


func leave_session() -> void:
	if _state == "offline":
		return
	_epoch += 1
	if _hosting and _peer != null:
		_closing.rpc(_farewell())
		if not _offer.is_empty():
			introducer.send({"type": "closed", "t": Time.get_unix_time_from_system()})
	_shut_peer(true)
	finder.close_router_port()
	_end_world()
	_hosting = false
	_loaded_session = ""
	_reset_session()
	_set_state("offline")
	if not _offer.is_empty():
		_offer = {}
		await get_tree().create_timer(9.0).timeout  # let the goodbye reach the service
	if _state == "offline":
		introducer.close()


func get_roster() -> Array:
	var out := _roster.duplicate(true)
	var me := local_peer_id()
	var now := Time.get_ticks_msec()
	for seat: Dictionary in out:
		seat.is_local = seat.peer_id == me
		seat.ping_ms = _pings.get(seat.peer_id, 0)
		seat.talking = seat.connected and now - int(_talk.get(seat.peer_id, -10000)) < 350
	return out


func local_station() -> String:
	for seat: Dictionary in _roster:
		if seat.peer_id == local_peer_id():
			return seat.station
	return ""


func station_holder(station: String) -> Dictionary:
	for seat: Dictionary in _roster:
		if seat.station == station and seat.connected:
			return seat
	return {}


func set_ready(ready: bool) -> void:
	_to_host(_ask_ready, [ready])


## Take a station. An empty id steps away from the current one.
func set_station(id: String) -> void:
	_to_host(_ask_station, [id])


func set_load_progress(progress: float, label := "") -> void:
	# A loading screen may call this every frame, and the host only listens to so many messages a second.
	if Time.get_ticks_msec() - _progress_sent < 200:
		return
	_progress_sent = Time.get_ticks_msec()
	_to_host(_ask_load, [clampf(progress, 0.0, 0.99), label])


## The boat is in memory and ready to show.
func report_loaded() -> void:
	_loaded_session = str(_options.get("session_id", ""))
	# Said again until the host lets this machine in, in case it was not heard.
	var loading := _loaded_session
	while _state == "loading" and _loaded_session == loading:
		_to_host(_ask_load, [1.0, "Ready"])
		await get_tree().create_timer(1.0).timeout


func set_options(options: Dictionary) -> void:
	if not _hosting:
		return
	_options.merge(options, true)
	_take_options.rpc(_options)
	options_changed.emit()


func get_options() -> Dictionary:
	return _options.duplicate(true)


func start_patrol(session: Dictionary = {}) -> void:
	if not _hosting or _state not in ["lobby", "hosting"]:
		return
	while _state == "hosting":
		await get_tree().process_frame
	if _state != "lobby":
		return
	_options.merge(session, true)
	for key: String in ["resume", "campaign_options"]:
		_options.erase(key)  # friends need only the area and the seed
	_campaign_options = session.get("campaign_options", {})
	_resume = session.get("resume", {})
	if not _resume.is_empty():
		_options.merge(_resume.get("session", {}), true)
		_give_back_stations(_resume.get("crew", []))
	_options["session_id"] = Crypto.new().generate_random_bytes(8).hex_encode()
	if not _options.has("seed"):
		_options["seed"] = randi() & 0x7fffffff
	for seat in _seats:
		seat.load_progress = 0.0
		seat.load_label = ""
	_load_started = Time.get_ticks_msec() / 1000.0
	_push_roster()
	_share_settings()
	for seat in _seats:
		if seat.connected and seat.peer_id != 1:
			_begin_loading.rpc_id(seat.peer_id, _options)
	_enter_loading()


## Host: everything needed to go on with this patrol another day, or empty when there is nothing to keep.
func save_patrol() -> Dictionary:
	if not _hosting or _state != "in_patrol" or _world == null or not _world.has_method("save_state"):
		return {}
	var session := {}
	for key: String in ["scenario_id", "boat_id", "seed", "difficulty", "date", "aids"]:
		if _options.has(key):
			session[key] = _options[key]
	var crew := []
	for seat in _seats:
		crew.append({"key": seat.id, "name": seat.name, "station": seat.station})
	return {"session": session, "state": _world.call("save_state"), "crew": crew}.duplicate(true)


## Everyone who was aboard when the patrol was saved gets their place back, unless they have picked another since.
func _give_back_stations(crew: Array) -> void:
	for was: Dictionary in crew:
		for seat in _seats:
			if seat.id != was.key or seat.get("chose", false) or seat.station == was.station:
				continue
			var holder := {}
			for other in _seats:
				if other != seat and other.station == was.station and was.station != "":
					holder = other
			if holder.is_empty():
				seat.station = was.station
			elif not holder.get("chose", false):
				holder.station = seat.station
				seat.station = was.station


## Host: back to the lobby after a patrol, keeping the crew together.
func return_to_lobby() -> void:
	if not _hosting or _state not in ["in_patrol", "loading"]:
		return
	_end_world()
	for key in ["seed", "resume_title"]:
		_options.erase(key)
	_resume = {}
	_campaign_options = {}
	for i in range(_seats.size() - 1, -1, -1):
		_seats[i].ready = false
		if not _seats[i].connected:
			_seats.remove_at(i)
	_go_lobby.rpc()
	_go_lobby()
	_push_roster()


func remove_player(peer_id: int) -> void:
	if not _hosting or peer_id == 1:
		return
	for i in _seats.size():
		if _seats[i].peer_id == peer_id:
			_banned[_seats[i].id] = true
			notice.emit("%s was removed from the crew." % _seats[i].name)
			var connected: bool = _seats[i].connected
			_seats.remove_at(i)
			if connected:
				_closing.rpc_id(peer_id, "The host removed you from the crew.")
				DirAccess.remove_absolute(CODE_FILE)  # they know this code, so the next crew gets another
				_disconnect_soon(peer_id)
			_crew_changed()
			return


## Plain data only. The answer arrives as command_result; accepted orders also show in the next snapshot.
func send_command(command: String, args: Dictionary = {}) -> void:
	if _hosting:
		_run_command(1, command, args)
	elif _state == "in_patrol":
		_ask_command.rpc_id(1, command, args)


func request_time_rate(rate: float) -> void:
	send_command("time_vote", {"multiplier": rate})


func answer_speed_vote(yes: bool) -> void:
	var vote := get_speed_vote()
	if vote.is_empty():
		return
	send_command("time_vote", {"multiplier": vote.requested if yes else snapshot.get("clock", {}).get("multiplier", 1)})


## Empty when nobody is waiting for an answer.
func get_speed_vote() -> Dictionary:
	var clock: Dictionary = snapshot.get("clock", {})
	var votes: Dictionary = clock.get("votes", {})
	var wanted: float = clock.get("multiplier", 1.0)
	for id: Variant in votes:
		wanted = maxf(wanted, votes[id])
	if wanted <= float(clock.get("multiplier", 1.0)):
		return {}
	var agreed := []
	var by := ""
	var needed := 0
	for seat: Dictionary in _roster:
		if not seat.connected:
			continue
		needed += 1
		if float(votes.get(seat.peer_id, 0.0)) >= wanted:
			agreed.append(seat.peer_id)
			if by.is_empty() or seat.peer_id == _vote_memory.get("by_id", 0):
				by = seat.name
	if agreed.size() >= needed:
		return {}
	return {"requested": wanted, "by": by, "agreed": agreed, "needed": needed}


func set_pause_vote(on: bool) -> void:
	send_command("pause_vote", {"on": on})


func share_page(page_id: String) -> void:
	if _peer == null:
		return
	_to_host(_ask_page, [page_id.left(120)])


func set_player_muted(peer_id: int, muted: bool) -> void:
	voice.set_muted(peer_id, muted)


func send_pose(pose: PackedByteArray) -> void:
	if _peer == null or _state != "in_patrol":
		return
	if _hosting:
		for seat in _seats:
			if seat.live and seat.connected and seat.peer_id != 1:
				_pose_from.rpc_id(seat.peer_id, 1, pose)
	else:
		_ask_pose.rpc_id(1, pose)


## Whether this player's microphone is being heard by the others at this moment.
func is_talking() -> bool:
	return voice.is_open()


func send_voice(sequence: int, packet: PackedByteArray) -> void:
	if _peer == null or _state not in ["lobby", "loading", "in_patrol"]:
		return
	_talk[local_peer_id()] = Time.get_ticks_msec()
	if _hosting:
		_spread_voice(1, sequence, packet)
	else:
		_ask_voice.rpc_id(1, sequence, packet)


## Crew-wide odds and ends, such as how many torpedoes the next salvo has.
func get_desk(key: String, fallback: Variant = null) -> Variant:
	return _desk.get(key, fallback)


func set_desk(key: String, value: Variant) -> void:
	_to_host(_ask_desk, [key, value])


## The live simulation. Host only, null elsewhere. For saving and tests.
func get_world() -> Object:
	return _world


# ---------------------------------------------------------------- Hosting

func _open_session(epoch: int) -> void:
	_code = _code_to_go_on_with()
	if _code == null:
		_code = RoomCode.generate()
	_add_seat(1, player_id, _player_name())
	await get_tree().process_frame
	_port = _free_port()
	_way = {"outside": {}, "router": {"state": ""}, "firewall": "", "introduced": true}
	_way_age = 0.0
	_silence = 0.0
	_finding_way = false
	_set_host_link("checking", "Asking your router to open port %d." % _port)
	var outside := await finder.look_up_public(_port)
	if epoch != _epoch:
		return
	var peer := ENetMultiplayerPeer.new()
	if _port == 0 or peer.create_server(_port, MAX_PLAYERS + 2) != OK:
		_fail("The game could not open a network port. Another copy may be running.")
		return
	_peer = peer
	multiplayer.multiplayer_peer = peer
	_way.outside = outside
	_code_ready = true
	_set_state("lobby")
	_push_roster()
	introducer.open(_code)
	_make_offer()
	introducer.send(_offer)
	_watch_firewall(epoch)
	await _ask_router(epoch)


func _ask_router(epoch: int) -> void:
	_finding_way = true
	_way_age = 0.0
	var answer := await finder.open_router_port(_port)
	if epoch != _epoch:
		finder.close_router_port()
		return
	_finding_way = false
	if answer.state != "":
		_way.router = answer
	_make_offer()
	_describe_way()
	_introduce(epoch)


## Host: after a sleep, a restarted router or a long evening the address may be another one.
func _find_way_again() -> void:
	if _finding_way or _way_age < 60.0:
		return
	var epoch := _epoch
	_finding_way = true
	var outside := await finder.look_up_public(0)
	if epoch != _epoch:
		return
	if not outside.is_empty():
		var before: Dictionary = _way.outside
		_way.outside = {"address": outside.address, "port": before.get("port", _port)}
	await _ask_router(epoch)


func _introduce(epoch: int) -> void:
	var sent := await introducer.send(_offer)
	if epoch != _epoch:
		return
	if sent != _way.introduced:
		_way.introduced = sent
		_describe_way()


func _on_introducer_reachable(yes: bool) -> void:
	if _hosting and yes and _state != "offline" and not _way.is_empty():
		_silence = 0.0
		if not _way.introduced:
			_introduce(_epoch)
		_find_way_again()


## Windows asks its question when the game first hosts, perhaps behind a full screen, so look again for the answer.
func _watch_firewall(epoch: int) -> void:
	for pause: float in [0.0, 5.0, 10.0, 20.0, 40.0, 80.0]:
		await get_tree().create_timer(pause + 0.1).timeout
		if epoch != _epoch:
			return
		var thread := Thread.new()
		thread.start(WindowsFirewall.look)
		while thread.is_alive():
			await get_tree().process_frame
		var found: String = thread.wait_to_finish()
		if epoch != _epoch:
			return
		if found != _way.firewall:
			_way.firewall = found
			_make_offer()
			_describe_way()
			introducer.send(_offer)
		if found not in ["unasked", "blocked"]:
			return


## Where friends can try to reach this host, the surest first.
func _candidates() -> Array:
	var out := []
	var router: Dictionary = _way.router
	var outside: Dictionary = _way.outside
	if router.state == "open":
		var address: String = router.address if not router.address.is_empty() else outside.get("address", "")
		if not address.is_empty():
			out.append({"k": "map", "a": address, "p": router.port})
	if not outside.is_empty():
		if outside.port != _port:
			out.append({"k": "map", "a": outside.address, "p": _port})  # a rule the player made by hand
		out.append({"k": "wan", "a": outside.address, "p": outside.port})
	return out + AddressFinder.local_candidates(_port)


## Tells the host in plain words how friends can get in, and what to do if they can't.
func _describe_way() -> void:
	var router: Dictionary = _way.router
	var outside: Dictionary = _way.outside
	var ways := _candidates()
	var long_code := ""
	if not ways.is_empty() and ways[0].k != "v6":
		long_code = "%s@%s:%d" % [_code.display(), ways[0].a, ways[0].p]
	var status := "manual"
	var text := ""
	if outside.is_empty() and router.get("address", "").is_empty() and not _way.introduced:
		status = "offline"
		text = "No internet connection was found. Friends on your home network can still join: send them the long code."
	elif _way.firewall == "blocked":
		text = "Windows Firewall is set to keep friends out of Venturer. " + WindowsFirewall.FIX
	elif router.state == "open":
		status = "open"
		text = "Your router has opened port %d. Friends can join with the code." % _port
		if not outside.is_empty() and not router.address.is_empty() and router.address != outside.address:
			status = "manual"
			text = "Your router has opened port %d, but this computer reaches the internet by another way, as it does with a VPN. If friends can't join, turn the VPN off and host again." % _port
	elif router.state == "behind":
		text = ("Your router has no address of its own on the internet: there is a second router in front of it, or your provider shares one address between homes. "
			+ "Friends may still get through. If they can't, let someone else host. With a second router of your own, opening UDP port %d on both also works.") % _port
	elif router.state == "refused":
		text = ("Your router answered but would not open the port. Friends may still get through. If they can't, open UDP port %d to this "
			+ "computer in your router's settings, often called port forwarding, or let someone else host.") % _port
	else:
		text = ("Your router did not open the port by itself. Friends may still get through. If they can't, turn on UPnP in your router's settings and host again, "
			+ "or open UDP port %d to this computer there, often called port forwarding.") % _port
	if status != "offline" and not _way.introduced:
		status = "manual"
		var quiet := "The service that introduces friends isn't answering, so the short code won't work for now. " \
			+ ("Send friends the long code instead. " if not long_code.is_empty() else "") + "The game keeps trying."
		text = quiet if router.state == "open" and text.begins_with("Your router has opened port %d. " % _port) else quiet + "\n" + text
	if _way.firewall == "unasked":
		text += " If Windows asks whether Venturer may use the network, choose Allow."
	_host_link["long_code"] = long_code
	_set_host_link(status, text)


## A crew that carries on with a patrol or a campaign keeps the code its friends already have.
func _code_to_go_on_with() -> RoomCode:
	if not (_options.has("resume_title") or _options.has("campaign")) or not FileAccess.file_exists(CODE_FILE):
		return null
	var kept: Variant = JSON.parse_string(FileAccess.get_file_as_string(CODE_FILE))
	if not kept is Dictionary or Time.get_unix_time_from_system() - float(kept.get("t", 0.0)) > CODE_KEPT_S:
		return null
	return RoomCode.from_text(str(kept.get("code", "")))


func _keep_code() -> void:
	if not _hosting or _solo or _code == null:
		return
	var file := FileAccess.open(CODE_FILE, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"code": _code.text, "t": Time.get_unix_time_from_system()}))


## The host's last words to the crew.
func _farewell() -> String:
	var name_of := _name_of_host()
	if _state != "in_patrol" or _world == null or _options.get("scenario_id", "") == "training" or not Net.snapshot.get("boat", {}).get("alive", true):
		return "%s has closed the crew." % name_of
	return ("%s has stopped the game. The patrol is saved on %s's computer. When it goes on, join again with the same code: %s."
		% [name_of, name_of, _code.display() if _code != null else ""])


func _name_of_host() -> String:
	for seat: Dictionary in _roster:
		if seat.get("is_host", seat.peer_id == 1):
			return seat.name
	return "The host"


func _set_host_link(status: String, text: String) -> void:
	_host_link = {"status": status, "text": text, "port": _port, "long_code": _host_link.get("long_code", "") if status != "checking" else ""}
	host_link_changed.emit(status, text)


func _make_offer() -> void:
	_offer = {"type": "offer", "v": PROTOCOL, "ver": _version(), "t": Time.get_unix_time_from_system(), "c": _candidates(),
		"way": "firewall" if _way.firewall == "blocked" else _way.router.state, "port": _port}
	_offer_age = 0.0


func _free_port() -> int:
	var settings := get_node_or_null("/root/Settings")
	var chosen: Variant = settings.call("get_value", "multiplayer/host_port") if settings != null else null
	var first := int(chosen) if chosen != null and int(chosen) >= 1024 and int(chosen) < 65500 else DEFAULT_PORT
	for offset in 12:
		var probe := PacketPeerUDP.new()
		var ok := probe.bind(first + offset) == OK
		probe.close()
		if ok:
			return first + offset
	return 0


func _on_introduction(message: Dictionary) -> void:
	if not _hosting or message.get("type") != "knock" or not message.get("c") is Array:
		return
	var theirs := str(message.get("ver", "")).left(12)
	if not theirs.is_empty() and theirs != _version():
		notice.emit("A friend tried to join with version %s of the game. Yours is %s. Everyone needs the same one." % [clean_name(theirs), _version()])
		return
	var knocks := (message.c as Array).slice(0, 10)
	var home: String = _way.outside.get("address", "")
	var same_home := not home.is_empty() and knocks.any(func(c: Variant) -> bool: return c is Dictionary and c.get("a") == home)
	for candidate: Variant in knocks:
		if not candidate is Dictionary or not str(candidate.get("a", "")).is_valid_ip_address():
			continue
		var kind: String = str(candidate.get("k", ""))
		# Home addresses only mean something to a friend behind the same router.
		if kind in ["wan", "v6"] or kind == "lan" and same_home and AddressFinder.is_private(str(candidate.a)):
			_punches.append({"a": str(candidate.a), "p": clampi(int(candidate.get("p", 0)), 1, 65535), "left": 30.0})
	while _punches.size() > 16:
		_punches.pop_front()


func _add_seat(peer_id: int, id: String, player_name: String) -> Dictionary:
	var used := []
	for seat in _seats:
		used.append(seat.station)
	var station := ""
	for candidate in STATIONS:
		if candidate not in used:
			station = candidate
			break
	var seat := {"peer_id": peer_id, "id": id, "name": _unique_name(player_name), "station": station, "ready": false,
		"connected": true, "load_progress": 0.0, "load_label": "", "live": peer_id == 1, "heard": Time.get_ticks_msec()}
	_seats.append(seat)
	return seat


func _unique_name(wanted: String) -> String:
	var taken := []
	for seat in _seats:
		taken.append(seat.name)
	var out := wanted
	var n := 2
	while out in taken:
		out = "%s %d" % [wanted, n]
		n += 1
	return out


func _seat_of(peer_id: int) -> Dictionary:
	for seat in _seats:
		if seat.peer_id == peer_id:
			return seat
	return {}


func _push_roster() -> void:
	var out := []
	for seat in _seats:
		out.append({"peer_id": seat.peer_id, "name": seat.name, "station": seat.station, "ready": seat.ready,
			"is_host": seat.peer_id == 1, "is_local": false, "ping_ms": 0, "load_progress": seat.load_progress,
			"load_label": seat.load_label, "connected": seat.connected, "talking": false, "stand_in": not seat.connected})
	_take_roster(out)
	for seat in _seats:
		if seat.connected and seat.peer_id != 1:
			_take_roster.rpc_id(seat.peer_id, out)


## Someone came, went or changed station: tell the clock, the stand-in crew and everyone's list.
func _crew_changed() -> void:
	_push_roster()
	if _world == null:
		return
	var ids := []
	var manned := []
	for seat in _seats:
		if seat.connected:
			ids.append(seat.peer_id)
			manned.append(seat.station)
	var help: String = _shared("gameplay/crew_help", "balanced")
	var empty := []
	for station in STATIONS:
		# With the least help, sailors only fill in for a player who dropped out.
		if station not in manned and (help != "minimal" or _seats.any(func(s: Dictionary) -> bool: return s.station == station)):
			empty.append(station)
	_world.get("clock").call("set_players", ids)
	# Mending, pumping and catching a falling boat unasked. With the least help, only while somebody who dropped out is away.
	var unasked: bool = help != "minimal" or _seats.any(func(s: Dictionary) -> bool: return not s.connected)
	if _world.get("assist").get("initiative", true) != unasked:
		_world.call("command", "assist", {"job": "initiative", "on": unasked}, 1)
	if empty != _stand_in_stations:
		for station: String in empty:
			if station not in _stand_in_stations:
				for job: String in STATION_JOBS[station]:
					_give_to_sailor(job)
		_stand_in_stations = empty
		_make_stand_in()


## Sailors carry on with a standing course: leaving the helm must not stop a turn half way.
func _give_to_sailor(job: String) -> void:
	var course: Variant = _world.call("snapshot").get("boat", {}).get("ordered_heading_deg")
	_world.call("command", "assist", {"job": job, "on": true}, 1)
	if job == "helm" and course != null:
		_world.call("command", "helm", {"heading_deg": course}, 1)


## Host: something a sailor does without being asked. Unlike a player's order, a refusal is nobody's business.
func sailor_order(command: String, args: Dictionary = {}) -> void:
	if _hosting and _world != null and _shared("gameplay/crew_help", "balanced") != "minimal":
		_world.call("command", command, args, 1)


func _make_stand_in() -> void:
	var script := _global_script("SimStandIn")
	# Sailors can only work a real patrol, not the small world the network tests use.
	var real: bool = _world != null and _world.get_script() == _global_script("SimWorld")
	_stand_in = script.new(_world, _stand_in_stations) if script != null and real and not _stand_in_stations.is_empty() else null


func _start_world() -> void:
	if world_factory.is_valid():
		_world = world_factory.call(_options)
	else:
		var script := _global_script("SimWorld")
		if script == null:
			push_warning("Stand-in used for SimWorld")
			script = load("res://net/tests/fake_world.gd")
		if _resume.is_empty():
			var about := {"boat": _options.boat_id, "seed": _options.seed, "difficulty": _options.difficulty, "aids": _options.aids}
			if str(_options.get("date", "")) != "":
				about["date"] = _options.date
			about.merge(_campaign_options, true)
			_world = script.call("create", _options.scenario_id, about)
		else:
			_world = script.call("from_save", _resume.get("state", {}))
	if _world == null and not _resume.is_empty():
		_fail("This patrol was saved by a different version of the game and cannot be continued.")
		return
	_resume = {}
	if _world == null:
		_fail("The patrol could not be started.")
		return
	_ending = {}
	_world.connect("event_raised", _on_world_event)
	_stand_in_stations = []
	_stand_in_clock = 0.0
	_history.clear()
	_acked.clear()
	_sequence = 0
	_crew_changed()
	_send_state()
	_set_state("in_patrol")
	_keep_code()
	patrol_ready.emit()
	for seat in _seats:
		if seat.connected and seat.peer_id != 1 and seat.load_progress >= 1.0:
			_enter_patrol.rpc_id(seat.peer_id)


static func _global_script(wanted: String) -> GDScript:
	for entry in ProjectSettings.get_global_class_list():
		if entry["class"] == wanted:
			return load(entry.path)
	return null


func _end_world() -> void:
	_stand_in = null
	_world = null
	_stand_in_stations = []


func _on_world_event(event: Dictionary) -> void:
	if event.get("type") == "ended":
		_ending = event
	for seat in _seats:
		if seat.connected and seat.peer_id != 1 and seat.load_progress >= 1.0:
			_take_event.rpc_id(seat.peer_id, event)
	sim_event.emit(event)


func _run_command(peer_id: int, command: String, args: Dictionary) -> void:
	if _world == null:
		return
	if command == "time_vote":
		var rate: Variant = args.get("multiplier")
		if rate is float or rate is int:
			args["multiplier"] = minf(rate, _shared("gameplay/max_time_rate", 60.0))
		_vote_memory["by_id"] = peer_id if get_speed_vote().is_empty() else _vote_memory.get("by_id", peer_id)
	var result: Dictionary = _world.call("command", command, args, peer_id)
	if JOB_ORDERS.has(command):
		_worked_at[JOB_ORDERS[command]] = Time.get_ticks_msec()
	if peer_id == 1:
		_take_result(command, result.get("ok", false), str(result.get("reason", "")))
	else:
		_take_result.rpc_id(peer_id, command, result.get("ok", false), str(result.get("reason", "")))


func _send_state() -> void:
	_sequence += 1
	var now := {"n": _world.call("snapshot"), "s": _world.call("scene_state")}
	now = now.duplicate(true)  # baselines must not change when the simulation reuses its arrays
	_history[_sequence] = now
	_history.erase(_sequence - HISTORY)
	_show_state(now)
	var packed := {}
	var time := Time.get_ticks_msec()
	for seat in _seats:
		var id: int = seat.peer_id
		if id == 1 or not seat.live or not seat.connected or seat.load_progress < 1.0:
			continue
		var base: int = _acked.get(id, 0)
		if base != 0 and not _history.has(base):
			base = 0
		if base == 0 and time - int(_acked_at.get(id, -10000)) < 1000:
			continue  # a complete copy is already on its way
		if not packed.has(base):
			packed[base] = StateDelta.pack(StateDelta.diff(_history[base] if base != 0 else {}, now))
		if base == 0:
			_acked_at[id] = time
			_take_state_sure.rpc_id(id, _sequence, packed[base])
		else:
			_take_state.rpc_id(id, _sequence, base, packed[base])


func _process(delta: float) -> void:
	if not _hosting or (_peer == null and not _solo):
		return
	if _peer != null:
		_tend_links(delta)
	for id: int in _budget:
		_budget[id] = minf(_budget[id] + delta * 40.0, 80.0)
	if _state == "loading":
		_check_loaded()
	if _state == "in_patrol" and _world != null:
		_run_world(delta)


func _tend_links(delta: float) -> void:
	_punch_timer -= delta
	if _punch_timer <= 0.0 and not _punches.is_empty():
		_punch_timer = 0.3
		for i in range(_punches.size() - 1, -1, -1):
			var punch := _punches[i]
			punch.left -= 0.3
			_peer.host.socket_send(punch.a, punch.p, PackedByteArray([0]))
			if punch.left <= 0.0:
				_punches.remove_at(i)
	_keepalive -= delta
	if _keepalive <= 0.0:
		_keepalive = 15.0
		for target: Array in finder.stun_targets:  # keeps the router's path open while waiting for friends
			_peer.host.socket_send(target[0], target[1], AddressFinder.stun_request())
	_offer_age += delta
	if _offer_age > 10000.0 and not _offer.is_empty():  # the service forgets after twelve hours
		_make_offer()
		_introduce(_epoch)
	_way_age += delta
	if _way_age > RENEW_WAY_S:
		_find_way_again()
	_silence = 0.0 if introducer.is_reachable() else _silence + delta
	if _silence > SILENCE_S and _way.introduced:
		_way.introduced = false
		_describe_way()
	elif _way.introduced == false and _silence == 0.0 and _offer_age > 60.0:  # it listens but would not take the message
		_offer_age = 0.0
		_introduce(_epoch)
	_ping_timer -= delta
	if _ping_timer <= 0.0:
		_ping_timer = 1.0
		_measure_pings()


func _run_world(delta: float) -> void:
	_world.call("advance", minf(delta, 0.25))
	if _stand_in != null:
		var now: float = snapshot.get("clock", {}).get("time_s", 0.0)
		var steps := mini(int(now - _stand_in_clock), 60)
		if steps > 0:
			_stand_in_clock = now if steps == 60 else _stand_in_clock + steps
			# Orders between two states see the same picture, so one step per state is as good as many.
			_stand_in.call("step")
	_give_back_timer += delta
	if _give_back_timer > 1.0:
		_give_back_timer = 0.0
		if not _worked_at.is_empty() and _shared("gameplay/crew_help", "balanced") == "full":
			for job: String in _worked_at.keys():
				if Time.get_ticks_msec() - int(_worked_at[job]) > GIVE_BACK_S * 1000.0:
					_worked_at.erase(job)
					_give_to_sailor(job)
	_state_timer += delta
	if _state_timer >= STATE_INTERVAL:
		_state_timer = fmod(_state_timer, STATE_INTERVAL)
		_send_state()


func _check_loaded() -> void:
	var host_ready := false
	var all_ready := true
	for seat in _seats:
		if seat.connected:
			if seat.load_progress < 1.0:
				all_ready = false
			elif seat.peer_id == 1:
				host_ready = true
	if all_ready or (host_ready and Time.get_ticks_msec() / 1000.0 - _load_started > LOAD_LIMIT_S):
		_start_world()


func _measure_pings() -> void:
	var out := {1: 0}
	for seat in _seats:
		if seat.connected and seat.peer_id != 1:
			var link := _peer.get_peer(seat.peer_id)
			if link != null:
				out[seat.peer_id] = int(link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
	_take_pings(out)
	for seat in _seats:
		if seat.live and seat.connected and seat.peer_id != 1:
			_take_pings.rpc_id(seat.peer_id, out)


## Loading can freeze a computer for a while, so links are given more patience then.
func _set_patience(peer_id: int) -> void:
	if _peer == null:
		return
	var link := _peer.get_peer(peer_id)
	if link != null:
		if _state in ["in_patrol", "lobby"]:
			link.set_timeout(32, 5000, 10000)
		else:
			link.set_timeout(64, 40000, 60000)


# ---------------------------------------------------------------- Joining

func _join(epoch: int, target: Dictionary) -> void:
	await get_tree().process_frame
	var result := ""
	if not target.address.is_empty():
		_progress("Calling the boat")
		result = await _try_route(epoch, target.address, target.port, 0, 8.0)
	else:
		result = await _find_and_connect(epoch)
	if epoch != _epoch or result == "ok":
		return
	_fail(result if not result.is_empty() else "Nobody answered at that address. Check that the host has the crew lobby open. If they have, "
		+ "their router or Windows Firewall may be in the way: their lobby says what to do.")


## Returns "ok", or a sentence saying why it failed.
func _find_and_connect(epoch: int) -> String:
	_progress("Looking for the boat")
	var inbox := {"offer": {}}
	var on_message := func(message: Dictionary) -> void:
		if message.get("type") in ["offer", "closed"] and message.get("t", 0.0) >= inbox.offer.get("t", 0.0):
			inbox.offer = message
	introducer.message_received.connect(on_message)
	introducer.open(_code, "12h")
	var waited := 0.0
	var heard := false
	while waited < 15.0 and inbox.offer.is_empty() and epoch == _epoch:
		await get_tree().process_frame
		waited += get_process_delta_time()
		heard = heard or introducer.is_reachable()
		if waited > 5.0 and not heard:
			_progress("The introduction service is slow to answer. Still trying")
	await get_tree().create_timer(0.5).timeout  # newer offers follow older ones
	var result := "Nobody is using that code. Check it with the host, and that their crew lobby is open."
	if not heard and inbox.offer.is_empty():
		result = "The service that introduces friends didn't answer. Check that this computer is online. If it is, ask the host to press " \
			+ "“Copy the long code” in their lobby and send it to you. It works without the service."
	var probe := PacketPeerUDP.new()
	probe.bind(0)
	var port := probe.get_local_port()
	probe.close()
	for attempt in 3:
		if epoch != _epoch:
			break
		if inbox.offer.get("type", "") == "closed":
			result = "That crew has gone home. If the host carries on with the patrol, this code will work again. For a new one, ask for the new code."
			break
		if inbox.offer.is_empty():
			break
		if int(inbox.offer.get("v", 0)) != PROTOCOL or str(inbox.offer.get("ver", "")) != _version():
			result = _version_words(str(inbox.offer.get("ver", "")), _version())
			await introducer.send({"type": "knock", "ver": _version(), "t": Time.get_unix_time_from_system(), "c": []})
			break
		_progress("Finding a way through" if attempt == 0 else "Trying again to find a way through, %d of 3" % (attempt + 1))
		var outside := await finder.look_up_public(port)
		if epoch != _epoch:
			break
		var mine := []
		if not outside.is_empty():
			mine.append({"k": "wan", "a": outside.address, "p": outside.port})
		for candidate: Dictionary in AddressFinder.local_candidates(port):
			mine.append(candidate)
		# The service takes a limited number of messages a day from each home, so a long wait for the host knocks sparingly.
		# Nobody waits for the knock to be taken: with an open port the host can be reached without it.
		var news: float = inbox.offer.get("t", 0.0)
		if _state != "reconnecting" or news != _knocked_for or Time.get_ticks_msec() - _knocked_at > KNOCK_AGAIN_MS:
			_knocked_at = Time.get_ticks_msec()
			_knocked_for = news
			introducer.send({"type": "knock", "ver": _version(), "t": Time.get_unix_time_from_system(), "c": mine})
		_progress("Calling the boat")
		for route: Dictionary in _order_routes(inbox.offer.get("c", []), outside):
			if epoch != _epoch:
				break
			var answer := await _try_route(epoch, route.a, int(route.p), port, 2.5 if route.k == "lan" else 6.0)
			if answer == "ok" or not answer.is_empty():
				result = answer
				break
		if result == "ok" or _auth_reply.has("no"):
			break
		result = _blocked_words(str(inbox.offer.get("way", "")), int(inbox.offer.get("port", DEFAULT_PORT)), not outside.is_empty())
	introducer.message_received.disconnect(on_message)
	if epoch == _epoch:
		introducer.close()
	return result


## Why a friend who found the boat could not reach it, judged by what both ends know.
static func _blocked_words(way: String, port: int, i_can_send: bool) -> String:
	var start := "The boat was found, but the connection was blocked. "
	if not i_can_send:
		return start + "This computer's own network seems to stop game traffic, as those at work, in schools and in hotels often do. " \
			+ "If you use a VPN, turn it off. Or try another network, such as your phone's hotspot."
	match way:
		"firewall":
			return start + "Windows Firewall on the host's computer is keeping friends out. The host's lobby says how to let you in."
		"open":
			return start + "The host's router is open, so the likely cause is Windows Firewall or another security program on the host's computer. " \
				+ WindowsFirewall.FIX + " If that is right already, try another network at your end, such as your phone's hotspot."
		"behind":
			return start + "The host's router has no address of its own on the internet. Press Join once more, and if that fails let someone else host."
	return start + "Press Join once more. If that fails, the host can turn on UPnP in their router's settings or open UDP port %d there, or someone else can host." % port


static func _version_words(host: String, friend: String) -> String:
	if host.is_empty():
		return "The host has an older version of the game than yours, %s. Everyone needs the same one, so the host should get the newer one." % friend
	if host == friend:
		return "You and the host have different versions of the game. Use the same zip."
	var newer := host if host.naturalnocasecmp_to(friend) > 0 else friend
	return "The host has version %s of the game and you have %s. Everyone needs the same one, so %s should get %s." \
		% [host, friend, "you" if newer == host else "the host", newer]


func _version() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pretend-version="):  # for tests
			return arg.get_slice("=", 1)
	return str(ProjectSettings.get_setting("application/config/version", ""))


static func _order_routes(candidates: Variant, outside: Dictionary) -> Array:
	var out := []
	if not candidates is Array:
		return out
	var same_home := false
	for c: Variant in candidates:
		if c is Dictionary and c.get("k") in ["wan", "map"] and c.get("a") == outside.get("address", "-"):
			same_home = true
	var order := ["lan", "wan", "map", "v6"] if same_home or outside.is_empty() else ["map", "wan", "v6", "lan"]
	for kind: String in order:
		for c: Variant in candidates:
			if c is Dictionary and c.get("k") == kind and str(c.get("a", "")).is_valid_ip_address() \
					and int(c.get("p", 0)) in range(1, 65536) and out.size() < 10:
				var twin := false
				for other: Dictionary in out:
					twin = twin or (other.a == c.a and int(other.p) == int(c.p))
				if not twin:
					out.append(c)
	return out


## Returns "ok", "" when nothing answered, or a sentence when the host refused.
func _try_route(epoch: int, address: String, port: int, local_port: int, wait_s: float) -> String:
	_shut_peer(false)
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, port, 0, 0, 0, local_port) != OK:
		return ""
	_peer = peer
	_connected = false
	_auth_reply = {}
	(multiplayer as SceneMultiplayer).auth_timeout = AUTH_LIMIT_S
	multiplayer.multiplayer_peer = peer
	var waited := 0.0
	while epoch == _epoch:
		await get_tree().process_frame
		waited += get_process_delta_time()
		if epoch != _epoch:
			return ""
		if _connected:
			_last_route = {"address": address, "port": port}
			_set_patience(1)
			return "ok"
		if _auth_reply.has("no"):
			var reason: String = _auth_reply.no
			_shut_peer(false)
			# A wrong key can mean a stranger's computer at the same home address, so keep looking.
			if reason == "key":
				_auth_reply = {}
				return ""
			return reason
		var status := peer.get_connection_status()
		if status == MultiplayerPeer.CONNECTION_DISCONNECTED:
			break
		if waited > (ASK_LIMIT_S + 5.0 if _auth_reply.has("wait") else wait_s if status == MultiplayerPeer.CONNECTION_CONNECTING else wait_s + 10.0):
			break
	if epoch == _epoch:
		_shut_peer(false)
	return ""


func _on_server_lost() -> void:
	if _hosting or _state in ["offline", "joining", "reconnecting"]:
		return
	_epoch += 1
	_shut_peer(false)
	_progress_quiet = false
	_set_state("reconnecting")
	_reconnect(_epoch)


func _reconnect(epoch: int) -> void:
	var started := Time.get_ticks_msec()
	var host := _name_of_host()
	var pause := 0.5
	while epoch == _epoch and Time.get_ticks_msec() - started < REJOIN_LIMIT_S * 1000.0:
		var gone := Time.get_ticks_msec() - started > HOST_GONE_S * 1000.0
		_progress(("%s's game has stopped answering. Nothing is lost: the patrol is saved on their computer every few minutes. "
			+ "Stay here and you'll be taken aboard again when they carry on. If you'd rather leave, the same code will let you back in.") % host
			if gone else "Connection lost. Calling the boat again")
		var result := ""
		if not _last_route.is_empty():
			result = await _try_route(epoch, _last_route.address, _last_route.port, 0, 5.0)
		if epoch != _epoch or result == "ok":
			return
		if result.is_empty() and _code != null:
			result = await _find_and_connect(epoch)
			if epoch != _epoch or result == "ok":
				return
			if _auth_reply.has("no") or result.begins_with("That crew"):
				_fail(result)
				return
			_progress_quiet = Time.get_ticks_msec() - started > HOST_GONE_S * 1000.0
		await get_tree().create_timer(pause).timeout
		pause = minf(pause * 1.6, 12.0)
	if epoch == _epoch:
		_fail("%s's game never came back. The patrol is saved on their computer. When they carry on with it, join with the same code%s."
			% [host, ": " + _code.display() if _code != null else ""])


func _progress(text: String) -> void:
	if not _progress_quiet or _state != "reconnecting" or text.contains("stopped answering"):
		connection_progress.emit(text)


func _fail(reason: String) -> void:
	_epoch += 1
	_shut_peer(false)
	introducer.close()
	finder.close_router_port()
	_end_world()
	_hosting = false
	_offer = {}
	_loaded_session = ""
	_reset_session()
	_set_state("offline")
	join_failed.emit(reason)


# ---------------------------------------------------------------- Proving you know the code

func _on_peer_authenticating(id: int) -> void:
	if _hosting:
		_challenges[id] = Crypto.new().generate_random_bytes(16)
		(multiplayer as SceneMultiplayer).send_auth(id, var_to_bytes({"s": _challenges[id]}))


func _on_auth(id: int, data: PackedByteArray) -> void:
	if data.size() > 1024:
		return
	var message: Variant = bytes_to_var(data)
	if not message is Dictionary:
		return
	if _hosting:
		_judge(id, message)
	elif message.has("s") and message.s is PackedByteArray and _client_nonce.is_empty():
		_client_nonce = Crypto.new().generate_random_bytes(16)
		var who := {"v": PROTOCOL, "ver": _version(), "id": player_id, "name": _player_name(), "c": _client_nonce, "open": _code == null}
		who["proof"] = RoomCode.hmac(_key(), "join".to_utf8_buffer() + message.s + _client_nonce + player_id.to_utf8_buffer())
		_auth_reply["s"] = message.s
		(multiplayer as SceneMultiplayer).send_auth(1, var_to_bytes(who))
	elif message.has("wait"):
		_auth_reply["wait"] = true
		(multiplayer as SceneMultiplayer).auth_timeout = ASK_LIMIT_S + 10.0
		_progress("Waiting for the host to let you in")
	elif message.has("no"):
		_auth_reply["no"] = str(message.no).left(200)
	elif message.get("proof") is PackedByteArray and _auth_reply.has("s"):
		if RoomCode.same(message.proof, RoomCode.hmac(_key(), "host".to_utf8_buffer() + _client_nonce + _auth_reply.s)):
			(multiplayer as SceneMultiplayer).complete_auth(1)
		else:
			_auth_reply["no"] = "key"


func _key() -> PackedByteArray:
	return _code.auth_key if _code != null else "venturer-home-network".to_utf8_buffer()


func _judge(id: int, who: Dictionary) -> void:
	if not _challenges.has(id):
		return
	var challenge: PackedByteArray = _challenges[id]
	_challenges.erase(id)
	var well_formed: bool = who.get("v") is int and who.get("id") is String and who.get("name") is String \
		and who.get("c") is PackedByteArray and who.get("proof") is PackedByteArray and who.id.length() == 64
	if not well_formed:
		_refuse(id, "key")
		return
	var theirs := clean_name(str(who.get("ver", "")).left(12)) if who.has("ver") else ""
	if who.v != PROTOCOL or theirs != _version():
		_refuse(id, _version_words(_version(), theirs) if not theirs.is_empty() else
			"The host has version %s of the game and yours is older. Everyone needs the same one, so you should get %s." % [_version(), _version()])
		return
	var key := _code.auth_key
	if who.get("open", false) == true:
		# Joining by bare address is only for the host's own home network.
		var link := _peer.get_peer(id)
		if link == null or not AddressFinder.is_private(link.get_remote_address()):
			_refuse(id, "Joining by address from outside the host's home needs the room code too, as CODE@address.")
			return
		key = "venturer-home-network".to_utf8_buffer()
	if not RoomCode.same(who.proof, RoomCode.hmac(key, "join".to_utf8_buffer() + challenge + who.c + who.id.to_utf8_buffer())):
		_refuse(id, "key")
		return
	if _banned.has(who.id):
		_refuse(id, "The host removed you from this crew.")
		return
	var seat := {}
	for candidate in _seats:
		if candidate.id == who.id:
			seat = candidate
	var now := Time.get_ticks_msec()
	if not seat.is_empty() and (seat.peer_id == 1 or (seat.connected and now - int(seat.heard) < 2500)):
		seat = {}  # a second copy of the game on the same computer, not someone returning
		who.id = (who.id + str(id)).sha256_text()
	if seat.is_empty():
		var policy: String = _shared("multiplayer/join_policy", "code")
		if policy == "closed":
			_refuse(id, "The host has closed the crew to new players.")
			return
		var aboard := 0
		for candidate in _seats:
			aboard += int(candidate.connected)
		if aboard >= MAX_PLAYERS:
			_refuse(id, "That boat already has a full crew of three.")
			return
		if policy == "ask" and not _allowed.has(who.id):
			_ask_host(id, who, key, challenge)
			return
	_let_in(id, who, key, challenge)


func _let_in(id: int, who: Dictionary, key: PackedByteArray, challenge: PackedByteArray) -> void:
	_challenges[-id] = {"id": who.id, "name": clean_name(who.name)}
	var api := multiplayer as SceneMultiplayer
	api.send_auth(id, var_to_bytes({"proof": RoomCode.hmac(key, "host".to_utf8_buffer() + who.c + challenge)}))
	api.complete_auth(id)


## Keeps a newcomer waiting at the hatch while the host decides.
func _ask_host(id: int, who: Dictionary, key: PackedByteArray, challenge: PackedByteArray) -> void:
	var api := multiplayer as SceneMultiplayer
	api.auth_timeout = ASK_LIMIT_S + 10.0
	api.send_auth(id, var_to_bytes({"wait": true}))
	_asking[id] = {"who": who, "key": key, "challenge": challenge}
	join_requested.emit(id, clean_name(who.name))
	var epoch := _epoch
	await get_tree().create_timer(ASK_LIMIT_S).timeout
	if epoch == _epoch and _asking.has(id):
		_stop_asking(id)
		_refuse(id, "The host didn't answer. Try again in a moment.")


## The host's reply to join_requested.
func answer_join(id: int, yes: bool) -> void:
	if not _hosting or not _asking.has(id):
		return
	var asked: Dictionary = _asking[id]
	_stop_asking(id)
	if not yes:
		_refuse(id, "The host didn't let you in this time.")
		return
	_allowed[asked.who.id] = true
	var aboard := 0
	for seat in _seats:
		aboard += int(seat.connected)
	if aboard >= MAX_PLAYERS:
		_refuse(id, "That boat already has a full crew of three.")
	elif id in (multiplayer as SceneMultiplayer).get_authenticating_peers():
		_let_in(id, asked.who, asked.key, asked.challenge)


func _stop_asking(id: int) -> void:
	if _asking.erase(id):
		join_request_ended.emit(id)
	if _asking.is_empty():
		(multiplayer as SceneMultiplayer).auth_timeout = AUTH_LIMIT_S


func _shared(key: String, fallback: Variant) -> Variant:
	var settings := get_node_or_null("/root/Settings")
	var value: Variant = settings.call("shared_value", key) if settings != null else null
	return value if value != null else fallback


func _refuse(id: int, reason: String) -> void:
	(multiplayer as SceneMultiplayer).send_auth(id, var_to_bytes({"no": reason}))
	_disconnect_soon(id)


func _disconnect_soon(id: int) -> void:
	var peer := _peer
	await get_tree().create_timer(0.7).timeout
	if peer != null and peer == _peer:
		var link := peer.get_peer(id) if id in multiplayer.get_peers() \
			or id in (multiplayer as SceneMultiplayer).get_authenticating_peers() else null
		if link != null:
			link.peer_disconnect_later()


func _on_peer_connected(id: int) -> void:
	if not _hosting:
		return
	var who: Dictionary = _challenges.get(-id, {})
	_challenges.erase(-id)
	if who.is_empty():
		_peer.disconnect_peer(id)
		return
	var seat := {}
	for candidate in _seats:
		if candidate.id == who.id:
			seat = candidate
	var back := not seat.is_empty()
	if back:
		var old: int = seat.peer_id
		if seat.connected and old != id and old in multiplayer.get_peers():
			seat.peer_id = id  # first, so the old link's farewell isn't taken for this player leaving
			_peer.disconnect_peer(old, true)
			_peer.peer_disconnected.emit(old)  # nobody else says so after a forced end, and we would go on sending to a dead link
		seat.peer_id = id
		seat.connected = true
		seat.name = who.name if who.name == seat.name else seat.name
	else:
		var aboard := 0
		for candidate in _seats:
			aboard += int(candidate.connected)
		if aboard >= MAX_PLAYERS:
			_peer.disconnect_peer(id)
			return
		for i in _seats.size():
			if _seats.size() >= MAX_PLAYERS and not _seats[i].connected:
				_seats.remove_at(i)  # a newcomer takes the place of someone who left
				break
		seat = _add_seat(id, who.id, who.name)
	seat.heard = Time.get_ticks_msec()
	seat.load_progress = 0.0
	seat.ready = false
	seat.live = false
	# If a stand-in's station was taken by someone else meanwhile, find a free one.
	for other in _seats:
		if other != seat and other.connected and other.station == seat.station:
			seat.station = _spare_station()
			break
	_acked.erase(id)
	_acked_at.erase(id)
	_budget[id] = 80.0
	_set_patience(id)
	_welcome.rpc_id(id, "lobby" if _state == "lobby" else "loading", _options)
	for key: String in _desk:
		_take_desk.rpc_id(id, key, _desk[key])
	_crew_changed()
	_tell_all("%s is back aboard." % seat.name if back else "%s has come aboard." % seat.name)


func _spare_station() -> String:
	for station in STATIONS:
		var free := true
		for seat in _seats:
			if seat.station == station and seat.connected:
				free = false
		if free:
			return station
	return ""


func _on_peer_disconnected(id: int) -> void:
	if not _hosting:
		return
	_budget.erase(id)
	_acked.erase(id)
	var seat := _seat_of(id)
	if seat.is_empty():
		return
	seat.connected = false
	seat.ready = false
	if _state == "lobby":
		_seats.erase(seat)
		_tell_all("%s has gone ashore." % seat.name)
	elif seat.station.is_empty():
		_tell_all("%s has dropped out." % seat.name)
	else:
		_tell_all("%s has dropped out. The crew is covering %s." % [seat.name, STATION_NAMES[seat.station].to_lower()])
	_crew_changed()


func _tell_all(text: String) -> void:
	notice.emit(text)
	for seat in _seats:
		if seat.connected and seat.peer_id != 1:
			_take_notice.rpc_id(seat.peer_id, text)


# ---------------------------------------------------------------- Messages to the host

func _to_host(method: Callable, args: Array) -> void:
	if _hosting:
		method.callv(args)
	elif _peer != null and _connected:
		method.rpc_id.callv([1] + args)


## The seat of whoever sent the current message, or empty if it should be ignored.
func _sender() -> Dictionary:
	if not _hosting:
		return {}
	var id := multiplayer.get_remote_sender_id()
	var seat := _seat_of(1 if id == 0 else id)
	if not seat.is_empty():
		seat.heard = Time.get_ticks_msec()
	return seat


## Chatter leaves some of the allowance for messages the game waits for.
func _spend(seat: Dictionary, chatter := false) -> bool:
	if seat.peer_id == 1:
		return true
	if _budget.get(seat.peer_id, 0.0) < (30.0 if chatter else 1.0):
		return false
	_budget[seat.peer_id] -= 1.0
	return true


## Until this arrives the newcomer is still finishing its handshake, and hears nothing but ordered messages.
@rpc("any_peer", "call_remote", "reliable")
func _ask_hello() -> void:
	var seat := _sender()
	if not seat.is_empty():
		seat.live = true


@rpc("any_peer", "call_remote", "reliable")
func _ask_ready(ready: bool) -> void:
	var seat := _sender()
	if not seat.is_empty() and _spend(seat):
		seat.ready = ready
		_push_roster()


@rpc("any_peer", "call_remote", "reliable")
func _ask_station(id: String) -> void:
	var seat := _sender()
	if seat.is_empty() or not _spend(seat) or (not id.is_empty() and id not in STATIONS) or seat.station == id:
		return
	for other in _seats:
		if other != seat and other.connected and other.station == id and not id.is_empty():
			return
	seat.station = id
	seat["chose"] = true
	_crew_changed()


@rpc("any_peer", "call_remote", "reliable")
func _ask_load(progress: float, label: String) -> void:
	var seat := _sender()
	if seat.is_empty() or not _spend(seat, progress < 1.0) or not is_finite(progress):
		return
	if seat.load_progress >= 1.0 and progress < 1.0:
		return  # a late report from the loading screen must not undo "ready"
	seat.load_progress = clampf(progress, 0.0, 1.0)
	seat.load_label = label.left(80)
	_push_roster()
	if seat.load_progress >= 1.0 and _state == "in_patrol" and seat.peer_id != 1:
		# Going faster needs everybody's word, and this one has not been asked.
		var clock: Object = _world.get("clock")
		if clock.get("multiplier") > 1:
			clock.call("drop")
			_tell_all("Real time again, now that %s is here." % seat.name)
		if not _ending.is_empty():
			_take_event.rpc_id(seat.peer_id, _ending)
		_enter_patrol.rpc_id(seat.peer_id)


@rpc("any_peer", "call_remote", "reliable")
func _ask_page(page_id: String) -> void:
	var seat := _sender()
	if seat.is_empty() or not _spend(seat):
		return
	for other in _seats:
		if other != seat and other.connected:
			if other.peer_id == 1:
				page_shared.emit(seat.name, page_id.left(120))
			else:
				_take_page.rpc_id(other.peer_id, seat.name, page_id.left(120))


@rpc("any_peer", "call_remote", "reliable")
func _ask_desk(key: String, value: Variant) -> void:
	var seat := _sender()
	for old: String in _desk.keys():  # what somebody pointed at goes when they do
		if old.begins_with("point_") and _seat_of(old.trim_prefix("point_").to_int()).is_empty():
			_desk.erase(old)
	if seat.is_empty() or not _spend(seat) or not _is_plain({key: value}) or (_desk.size() > 16 and not _desk.has(key)):
		return
	_take_desk(key, value)
	for other in _seats:
		if other.connected and other.peer_id != 1:
			_take_desk.rpc_id(other.peer_id, key, value)


@rpc("any_peer", "call_remote", "reliable")
func _ask_command(command: String, args: Dictionary) -> void:
	var seat := _sender()
	if seat.is_empty() or _state != "in_patrol" or not _spend(seat):
		return
	if command.length() > 40 or not _is_plain(args):
		return
	_run_command(seat.peer_id, command, args)


static func _is_plain(args: Dictionary) -> bool:
	if args.size() > 8:
		return false
	for key: Variant in args:
		if not key is String:
			return false
		var values: Array = args[key] if args[key] is Array else [args[key]]
		if values.size() > 16:
			return false
		for value: Variant in values:
			if not (value is int or value is bool or value == null or (value is float and is_finite(value)) \
					or (value is String and value.length() <= 80)):
				return false
	return true


@rpc("any_peer", "call_remote", "unreliable", CH_STATE)
func _ack_state(sequence: int) -> void:
	var seat := _sender()
	if not seat.is_empty() and sequence <= _sequence and sequence > int(_acked.get(seat.peer_id, 0)):
		_acked[seat.peer_id] = sequence


@rpc("any_peer", "call_remote", "unreliable_ordered", CH_POSE)
func _ask_pose(pose: PackedByteArray) -> void:
	var seat := _sender()
	if seat.is_empty() or pose.size() > 32:
		return
	pose_received.emit(seat.peer_id, pose)
	for other in _seats:
		if other != seat and other.live and other.connected and other.peer_id != 1:
			_pose_from.rpc_id(other.peer_id, seat.peer_id, pose)


@rpc("any_peer", "call_remote", "unreliable", CH_VOICE)
func _ask_voice(sequence: int, packet: PackedByteArray) -> void:
	var seat := _sender()
	if not seat.is_empty() and packet.size() == VoiceCodec.PACKET_BYTES:
		_spread_voice(seat.peer_id, sequence, packet)
		_voice_from(seat.peer_id, sequence, packet)


func _spread_voice(from: int, sequence: int, packet: PackedByteArray) -> void:
	for other in _seats:
		if other.live and other.connected and other.peer_id != 1 and other.peer_id != from:
			_voice_from.rpc_id(other.peer_id, from, sequence, packet)


# ---------------------------------------------------------------- Messages from the host

@rpc("authority", "call_remote", "reliable")
func _welcome(state: String, options: Dictionary) -> void:
	_ask_hello.rpc_id(1)
	_options = options
	options_changed.emit()
	if state == "lobby":
		_go_lobby()
	else:
		_enter_loading()


@rpc("authority", "call_remote", "reliable")
func _begin_loading(options: Dictionary) -> void:
	_options = options
	_enter_loading()


func _enter_loading() -> void:
	_entering = false
	snapshot = {}
	scene_state = {}
	_received.clear()
	_latest = 0
	_share_settings()
	_set_state("loading")
	if not _loaded_session.is_empty() and _loaded_session == _options.get("session_id", ""):
		report_loaded.call_deferred()  # back after a dropout, with the boat still in memory
	else:
		_ending = {}
		patrol_starting.emit(_options.duplicate(true))


## Difficulty, aids and time limits follow the host.
func _share_settings() -> void:
	var settings := get_node_or_null("/root/Settings")
	if settings == null:
		return
	if _hosting:
		_options["shared"] = settings.call("shared_snapshot")
	else:
		settings.set("shared", _options.get("shared", {}))


@rpc("authority", "call_remote", "reliable")
func _enter_patrol() -> void:
	if _state != "loading":
		return
	# The menus ask at once how long the boat has been out, so nobody goes aboard before the first report of her is here.
	_entering = snapshot.is_empty()
	if not _entering:
		_set_state("in_patrol")
		patrol_ready.emit()
		if not _ending.is_empty() and not _ending.has("told"):
			_take_event(_ending)


@rpc("authority", "call_remote", "reliable")
func _go_lobby() -> void:
	snapshot = {}
	scene_state = {}
	_received.clear()
	_latest = 0
	_set_state("lobby")


@rpc("authority", "call_remote", "reliable")
func _take_options(options: Dictionary) -> void:
	_options = options
	options_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _take_roster(roster: Array) -> void:
	_roster = roster
	roster_changed.emit()


@rpc("authority", "call_remote", "unreliable")
func _take_pings(pings: Dictionary) -> void:
	_pings = pings


@rpc("authority", "call_remote", "reliable")
func _take_notice(text: String) -> void:
	notice.emit(text)


@rpc("authority", "call_remote", "reliable")
func _take_page(from_name: String, page_id: String) -> void:
	page_shared.emit(from_name, page_id)


@rpc("authority", "call_remote", "reliable")
func _take_desk(key: String, value: Variant) -> void:
	_desk[key] = value
	desk_changed.emit(key, value)


@rpc("authority", "call_remote", "reliable")
func _take_event(event: Dictionary) -> void:
	if event.get("type") == "ended":
		if _ending.has("told"):
			return  # back after a dropout, having heard it before
		_ending = event.duplicate()
		if _state != "in_patrol":
			return  # told as soon as we are aboard
		_ending["told"] = true
	sim_event.emit(event)


@rpc("authority", "call_remote", "reliable")
func _take_result(command: String, ok: bool, reason: String) -> void:
	command_result.emit(command, ok, reason)
	if not ok:
		command_refused.emit(command, reason)


@rpc("authority", "call_remote", "reliable")
func _closing(reason: String) -> void:
	_fail(reason)


@rpc("authority", "call_remote", "reliable", CH_STATE)
func _take_state_sure(sequence: int, packed: PackedByteArray) -> void:
	_accept_state(sequence, {}, packed)


@rpc("authority", "call_remote", "unreliable", CH_STATE)
func _take_state(sequence: int, base: int, packed: PackedByteArray) -> void:
	if sequence > _latest and _received.has(base):
		_accept_state(sequence, _received[base], packed)


func _accept_state(sequence: int, base: Dictionary, packed: PackedByteArray) -> void:
	var delta: Variant = StateDelta.unpack(packed)
	if not delta is Dictionary:
		return
	var now := StateDelta.apply(base, delta)
	_received[sequence] = now
	for old: int in _received.keys():
		if old < sequence - HISTORY:
			_received.erase(old)
	_ack_state.rpc_id(1, sequence)
	if sequence > _latest:
		_latest = sequence
		_show_state(now)


func _show_state(now: Dictionary) -> void:
	var before: Dictionary = snapshot.get("clock", {})
	snapshot = now.get("n", {})
	scene_state = now.get("s", {})
	if _entering:
		_enter_patrol()
	snapshot_changed.emit()
	scene_state_changed.emit()
	var clock: Dictionary = snapshot.get("clock", {})
	if before.get("votes") != clock.get("votes") or before.get("multiplier") != clock.get("multiplier"):
		speed_vote_changed.emit()


@rpc("authority", "call_remote", "unreliable_ordered", CH_POSE)
func _pose_from(peer_id: int, pose: PackedByteArray) -> void:
	pose_received.emit(peer_id, pose)


@rpc("authority", "call_remote", "unreliable", CH_VOICE)
func _voice_from(peer_id: int, sequence: int, packet: PackedByteArray) -> void:
	_talk[peer_id] = Time.get_ticks_msec()
	voice_received.emit(peer_id, sequence, packet)


# ---------------------------------------------------------------- Odds and ends

func _set_state(state: String) -> void:
	_state = state
	if _peer != null:
		if _hosting:
			for seat in _seats:
				if seat.connected and seat.peer_id != 1:
					_set_patience(seat.peer_id)
		elif _connected:
			_set_patience(1)
	state_changed.emit(state)


func _reset_session() -> void:
	var settings := get_node_or_null("/root/Settings")
	if settings != null:
		settings.set("shared", {})
	_seats.clear()
	_roster = []
	_code = null
	_code_ready = false
	_solo = false
	snapshot = {}
	scene_state = {}
	_received.clear()
	_latest = 0
	_pings.clear()
	_talk.clear()
	_punches.clear()
	_banned.clear()
	_challenges.clear()
	_asking.clear()
	_allowed.clear()
	_worked_at.clear()
	_history.clear()
	_acked.clear()
	_acked_at.clear()
	_budget.clear()
	_vote_memory.clear()
	_desk.clear()
	roster_changed.emit()


func _shut_peer(gently: bool) -> void:
	_client_nonce = PackedByteArray()
	_connected = false
	var peer := _peer
	_peer = null
	if peer == null:
		return
	if gently and peer.host != null:
		multiplayer.poll()
		for link in peer.host.get_peers():
			link.peer_disconnect_later()
		# Give the last words a moment to leave, without holding up the game.
		for i in 3:
			peer.host.service()
			OS.delay_msec(15)
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	peer.close()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _peer != null:
		if _hosting:
			_closing.rpc(_farewell())
		_shut_peer(true)


func _player_name() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--player-name="):
			return clean_name(arg.get_slice("=", 1))
	var settings := get_node_or_null("/root/Settings")
	var chosen: Variant = settings.call("get_value", "multiplayer/player_name") if settings != null else ""
	return clean_name(str(chosen) if chosen != null else "")


static func clean_name(raw: String) -> String:
	var out := ""
	for c in raw.strip_edges().left(24):
		if c.unicode_at(0) >= 32 and c not in "[]<>":
			out += c
	return out if not out.is_empty() else "Submariner"


## A random number kept on this computer, so the host can give a returning player their place back.
func _load_player_id() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--player-id="):
			return arg.get_slice("=", 1).sha256_text()
	var path := "user://crew_id"
	var id := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	if id.length() != 64 or not id.is_valid_hex_number():
		id = Crypto.new().generate_random_bytes(32).hex_encode()
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_string(id)
	return id
