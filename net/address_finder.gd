class_name AddressFinder
extends Node
## Finds every address at which this computer might be reached: home network, IPv6, the router's public side, and a
## router port opened automatically where the router allows it.

const STUN_SERVERS: PackedStringArray = ["stun.l.google.com:19302", "stun.cloudflare.com:3478"]
const MAGIC := 0x2112A442

var stun_servers := STUN_SERVERS
var use_upnp := true
var strict_nat := false          ## True when the router gives each destination its own port.
var stun_targets: Array = []     ## [ip, port] pairs, resolved.
var _upnp_thread: Thread
var _mapped_port := 0
var _upnp: UPNP


## Asks public servers how this port looks from outside. The port must be free: call before the game binds it.
## Returns {address, port} or an empty dictionary.
func look_up_public(local_port: int, wait_s := 2.0) -> Dictionary:
	var socket := PacketPeerUDP.new()
	if socket.bind(local_port, "*") != OK:
		return {}
	var targets := []  # its own list: another look-up may begin while this one waits
	var ids := {}
	for server in stun_servers:
		var split := server.rfind(":")
		var ip := await _resolve(server.substr(0, split))
		if ip.is_empty():
			continue
		var id := Crypto.new().generate_random_bytes(12)
		ids[id.hex_encode()] = targets.size()
		targets.append([ip, int(server.substr(split + 1))])
	stun_targets = targets
	var answers := {}
	var waited := 0.0
	var resend := 0.0
	while waited < wait_s and answers.size() < targets.size():
		if resend <= 0.0:
			resend = 0.4
			for id: String in ids:
				if not answers.has(ids[id]):
					socket.set_dest_address(targets[ids[id]][0], targets[ids[id]][1])
					socket.put_packet(stun_request(id.hex_decode()))
		await get_tree().process_frame
		var step := get_process_delta_time()
		waited += step
		resend -= step
		while socket.get_available_packet_count() > 0:
			var packet := socket.get_packet()
			if packet.size() < 20:
				continue
			var key := packet.slice(8, 20).hex_encode()
			if ids.has(key):
				var found := read_stun(packet)
				if not found.is_empty():
					answers[ids[key]] = found
		if not answers.is_empty() and waited > 1.0:
			break  # one answer is enough; the second only checks the router type
	socket.close()
	strict_nat = false
	var first := {}
	for index: int in answers:
		if first.is_empty():
			first = answers[index]
		elif first.port != answers[index].port:
			strict_nat = true
	return first


func _resolve(host: String) -> String:
	if host.is_valid_ip_address():
		return host
	var id := IP.resolve_hostname_queue_item(host, IP.TYPE_IPV4)
	if id == IP.RESOLVER_INVALID_ID:
		return ""
	var waited := 0.0
	while IP.get_resolve_item_status(id) == IP.RESOLVER_STATUS_WAITING and waited < 3.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	var ip := IP.get_resolve_item_address(id) if IP.get_resolve_item_status(id) == IP.RESOLVER_STATUS_DONE else ""
	IP.erase_resolve_item(id)
	return ip


static func stun_request(id := PackedByteArray()) -> PackedByteArray:
	if id.is_empty():
		id = Crypto.new().generate_random_bytes(12)
	var out := PackedByteArray([0, 1, 0, 0, 0x21, 0x12, 0xA4, 0x42])
	out.append_array(id)
	return out


static func read_stun(p: PackedByteArray) -> Dictionary:
	if p.size() < 20 or p[0] != 1 or p[1] != 1:
		return {}
	var pos := 20
	while pos + 4 <= p.size():
		var kind := p[pos] << 8 | p[pos + 1]
		var length := p[pos + 2] << 8 | p[pos + 3]
		var v := pos + 4
		if v + length > p.size():
			break
		if (kind == 0x0020 or kind == 0x0001) and length >= 8 and p[v + 1] == 1:
			var mask := PackedByteArray([0x21, 0x12, 0xA4, 0x42] if kind == 0x0020 else [0, 0, 0, 0])
			return {
				"address": "%d.%d.%d.%d" % [p[v + 4] ^ mask[0], p[v + 5] ^ mask[1], p[v + 6] ^ mask[2], p[v + 7] ^ mask[3]],
				"port": (p[v + 2] << 8 | p[v + 3]) ^ (MAGIC >> 16 if kind == 0x0020 else 0)}
		pos = v + length + (4 - length % 4) % 4
	return {}


## Addresses on this computer's own network cards, as {k, a, p}.
static func local_candidates(port: int) -> Array:
	var out := []
	var v6 := []
	for address in IP.get_local_addresses():
		if address.contains(":"):
			var head := address.split(":")[0]
			if head.length() == 4 and (head.begins_with("2") or head.begins_with("3")) and v6.size() < 3:
				v6.append({"k": "v6", "a": address, "p": port})
		elif not address.begins_with("127.") and not address.begins_with("169.254.") and out.size() < 5:
			out.append({"k": "lan", "a": address, "p": port})
	return out + v6


static func is_private(address: String) -> bool:
	var a := address.trim_prefix("::ffff:").trim_prefix("::FFFF:")
	if a == "::1" or a == "0:0:0:0:0:0:0:1" or a.begins_with("0:0:0:0:0:ffff:"):
		a = "127.0.0.1" if a.ends_with(":1") else a.get_slice(":", 6)
	if a.begins_with("127.") or a.begins_with("10.") or a.begins_with("192.168."):
		return true
	var parts := a.split(".")
	if parts.size() != 4:
		return false
	var second := int(parts[1])
	return parts[0] == "172" and second >= 16 and second <= 31


## Asks the router to open the port. Runs on a thread and returns {address, port} or an empty dictionary.
func open_router_port(port: int) -> Dictionary:
	if not use_upnp or _upnp_thread != null:
		return {}
	_upnp_thread = Thread.new()
	_upnp_thread.start(_map_port.bind(port))
	while _upnp_thread.is_alive():
		await get_tree().process_frame
	var found: Dictionary = _upnp_thread.wait_to_finish()
	_upnp_thread = null
	return found


func _map_port(port: int) -> Dictionary:
	var upnp := UPNP.new()
	if upnp.discover(2000, 2, "InternetGatewayDevice") != UPNP.UPNP_RESULT_SUCCESS:
		return {}
	var gateway := upnp.get_gateway()
	if gateway == null or not gateway.is_valid_gateway():
		return {}
	# Some routers only accept permanent openings, so try a timed one first. Closed again on leaving.
	if upnp.add_port_mapping(port, port, "Venturer", "UDP", 43200) != UPNP.UPNP_RESULT_SUCCESS \
			and upnp.add_port_mapping(port, port, "Venturer", "UDP", 0) != UPNP.UPNP_RESULT_SUCCESS:
		return {}
	_upnp = upnp
	_mapped_port = port
	var address := upnp.query_external_address()
	return {"address": address, "port": port} if address.is_valid_ip_address() and not is_private(address) else {}


func close_router_port() -> void:
	if _upnp == null or _mapped_port == 0:
		return
	var upnp := _upnp
	var port := _mapped_port
	_upnp = null
	_mapped_port = 0
	WorkerThreadPool.add_task(func() -> void: upnp.delete_port_mapping(port, "UDP"))


func _exit_tree() -> void:
	if _upnp_thread != null:
		_upnp_thread.wait_to_finish()
		_upnp_thread = null
	if _upnp != null and _mapped_port != 0:
		_upnp.delete_port_mapping(_mapped_port, "UDP")  # wait here: the game is closing
