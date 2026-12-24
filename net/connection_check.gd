class_name ConnectionCheck
extends Node
## "Test my connection": tries, with nobody else there, everything that hosting and joining need, and says plainly what
## it found. The report never holds an address, a name or a room code, because players send it to each other.

signal changed(report: Dictionary)

var stun_servers := AddressFinder.STUN_SERVERS
var use_upnp := true
var port := 24642
var firewall_look := WindowsFirewall.look   ## replaced in tests
var _introducer := Introducer.new()
var _finder := AddressFinder.new()
var _rows: Array[Dictionary] = []


func introduce_through(other: Introducer) -> void:
	_introducer.base_url = other.base_url
	_introducer.use_proxy(other._proxy, other._proxy_port)


func _ready() -> void:
	_finder.stun_servers = stun_servers
	_finder.use_upnp = use_upnp
	add_child(_introducer)
	add_child(_finder)
	_run()


func _exit_tree() -> void:
	_finder.close_router_port()


func _run() -> void:
	_tell("Asking the internet to answer")
	var outside := await _finder.look_up_public(port, 3.0)
	var sends := not outside.is_empty()
	if sends:
		_row("Game traffic", "good", "Game traffic gets out and answers come back.")
	else:
		_row("Game traffic", "poor", "No answer came back to the kind of traffic the game uses.",
			"Check that you are online. If you use a VPN, turn it off. Networks at work, in schools and in hotels often block games: try another, such as your phone's hotspot.")

	_tell("Trying the service that introduces friends")
	var took := await _try_introduction()
	if took >= 0.0:
		_row("Introductions", "good" if took < 4.0 else "fair", "The service that introduces friends answered in %.1f seconds." % took,
			"" if took < 4.0 else "Joining may take a little longer. Nothing to do.")
	else:
		_row("Introductions", "poor", "The service that introduces friends didn't answer.",
			"Try again in a few minutes. If it stays away, the host can press “Copy the long code” in the lobby. It works without the service.")

	# Listening now makes Windows ask its question today, and not when friends are waiting.
	_tell("Checking the firewall. If Windows asks about Venturer, choose Allow")
	var ear := PacketPeerUDP.new()
	var listening := ear.bind(port) == OK
	var wall := await _look_at_firewall()
	match wall:
		"allowed":
			_row("Windows Firewall", "good", "Windows lets friends reach Venturer.")
		"private":
			_row("Windows Firewall", "fair", "Windows lets friends reach Venturer only on networks it calls private.", WindowsFirewall.FIX)
		"blocked":
			_row("Windows Firewall", "poor", "Windows is set to keep friends out of Venturer.", WindowsFirewall.FIX)
		"unasked":
			_row("Windows Firewall", "unknown", "Windows has no rule for Venturer yet.",
				"This only matters if you host. If Windows asks whether Venturer may use the network, choose Allow.")

	_tell("Asking your router to open port %d" % port)
	var router := await _finder.open_router_port(port)
	var state: String = router.state
	if state == "open" and listening and not str(router.address).is_empty():
		_tell("Sending a message round through the router")
		var came := await _send_round(ear, router.address, router.port)
		_row("Your router", "good", "Your router opens the port by itself" + (", and a test message came through it." if came else "."))
	elif state == "open":
		_row("Your router", "good", "Your router opens the port by itself.")
	elif state == "behind":
		_row("Your router", "fair", "Your router has no address of its own on the internet: there is a second router in front of it, or your provider shares one address between homes.",
			"You can join as usual. Let someone else host if friends can't reach you. With a second router of your own, opening UDP port %d on both also works." % port)
	elif state == "refused":
		_row("Your router", "fair", "Your router answered but would not open the port.",
			"To host, open UDP port %d to this computer in the router's settings, often called port forwarding." % port)
	else:
		_row("Your router", "fair", "Your router doesn't open ports by itself.",
			"To host, turn on UPnP in the router's settings, or open UDP port %d to this computer there, often called port forwarding." % port)
	ear.close()
	_finder.close_router_port()
	var other_way: bool = state == "open" and sends and not str(router.address).is_empty() and router.address != outside.address
	if other_way:
		_row("Way out", "fair", "This computer reaches the internet by another way than your router's, as it does with a VPN.", "To host, turn the VPN off.")
	if sends and state != "open":
		if _finder.strict_nat:
			_row("Without an open port", "poor", "Your router changes the port for everyone you talk to, so friends can't get through unless the port is opened.")
		else:
			_row("Without an open port", "fair", "Friends can usually still get through, though not from every home.")

	var hosting := ["good", "You can host. Friends should be able to join with the code alone."]
	if not sends and took < 0.0:
		hosting = ["poor", "This computer seems to be offline."]
	elif wall == "blocked":
		hosting = ["poor", "Friends can't be sure to reach you until Windows Firewall lets them in."]
	elif not sends and state != "open":
		hosting = ["poor", "Friends will not reach this computer from outside your home."]
	elif state != "open" and _finder.strict_nat:
		hosting = ["poor", "Better that someone else hosts: friends are not likely to get through to you."]
	elif state == "behind":
		hosting = ["fair", "You can probably host, but some friends may not get through. If one can't, let someone else host."]
	elif state != "open" or other_way:
		hosting = ["fair", "You can probably host, but some friends may not get through. Opening the port makes it sure."]
	elif took < 0.0:
		hosting = ["fair", "You can host, but until the introduction service answers friends need the long code."]
	var joining := ["good", "You can join a friend whose lobby says that the port is open."]
	if not sends and took < 0.0:
		joining = ["poor", "This computer seems to be offline."]
	elif not sends:
		joining = ["poor", "This network seems to block game traffic, so joining is not likely to work from here."]
	elif took < 0.0:
		joining = ["fair", "You can join, but for now only with the host's long code."]
	_tell("", hosting, joining)


func _tell(doing: String, hosting := ["", ""], joining := ["", ""]) -> void:
	var order := ["good", "fair", "poor"]
	var done := doing.is_empty()
	var report := {"running": not done, "doing": doing, "rows": _rows.duplicate(true), "hosting": hosting[1], "joining": joining[1],
		"hosting_state": hosting[0], "joining_state": joining[0], "copy": "",
		"verdict": order[maxi(order.find(hosting[0]), order.find(joining[0]))] if done else ""}
	if done:
		var lines := PackedStringArray(["Venturer %s connection test (%s %s)" % [ProjectSettings.get_setting("application/config/version", ""), OS.get_name(), OS.get_version()],
			"Hosting: " + hosting[1], "Joining: " + joining[1], ""])
		for row in _rows:
			lines.append("%s [%s]: %s" % [row.name, row.state, row.text])
		var six := AddressFinder.local_candidates(1).any(func(c: Dictionary) -> bool: return c.k == "v6")
		lines.append("Address servers that answered: %d of %d. Port kept: %s. IPv6: %s." % [_finder.answered, stun_servers.size(),
			"no" if _finder.strict_nat else "yes" if _finder.answered > 1 else "not known", "yes" if six else "no"])
		report.copy = "\n".join(lines)
	changed.emit(report)


func _row(name_of: String, state: String, text: String, fix := "") -> void:
	_rows.append({"name": name_of, "state": state, "text": text, "fix": fix})


## Sends a sealed message to a mailbox nobody else knows and waits for it. Returns the seconds taken, or -1.
func _try_introduction() -> float:
	var token := Crypto.new().generate_random_bytes(8).hex_encode()
	var back := [false]
	_introducer.message_received.connect(func(message: Dictionary) -> void: back[0] = back[0] or message.get("test") == token)
	var started := Time.get_ticks_msec()
	_introducer.open(RoomCode.generate(), "1m")
	_introducer.send({"type": "test", "test": token})
	while not back[0] and Time.get_ticks_msec() - started < 15000:
		await get_tree().process_frame
	_introducer.close()
	return (Time.get_ticks_msec() - started) / 1000.0 if back[0] else -1.0


## Gives the player a moment to answer Windows.
func _look_at_firewall() -> String:
	var found := ""
	for i in 8:
		var thread := Thread.new()
		thread.start(firewall_look)
		while thread.is_alive():
			await get_tree().process_frame
		found = thread.wait_to_finish()
		if found != "unasked":
			break
		await get_tree().create_timer(1.0).timeout
	return found


## Many routers will pass on a message sent from inside to their own outside address. Hearing it proves the opening
## works; not hearing it proves nothing.
func _send_round(ear: PacketPeerUDP, address: String, outer_port: int) -> bool:
	var mouth := PacketPeerUDP.new()
	var token := Crypto.new().generate_random_bytes(12)
	mouth.set_dest_address(address, outer_port)
	for i in 5:
		mouth.put_packet(token)
		await get_tree().create_timer(0.2).timeout
		while ear.get_available_packet_count() > 0:
			if ear.get_packet() == token:
				return true
	return false
