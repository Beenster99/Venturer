class_name Introducer
extends Node
## Passes sealed introductions between two computers through a public message service (ntfy.sh).
## Only a handful of short encrypted messages are sent per session. No game traffic goes this way.

signal message_received(message: Dictionary)
signal reachable_changed(reachable: bool)
signal woke                ## The computer slept: every address and open line may be out of date.

const DEFAULT_URL := "https://ntfy.sh"
const MAX_LINE := 16384
const ASLEEP_S := 20.0     ## a gap this long between two frames means the computer slept, and the old line is dead

var base_url := DEFAULT_URL
var _code: RoomCode
var _http: HTTPClient
var _buffer := PackedByteArray()
var _since := ""
var _retry_in := 0.0
var _retry_delay := 1.0
var _requested := false
var _quiet_s := 0.0
var _connect_s := 0.0
var _seen := {}
var _reachable := false
var _last_frame := 0.0
var _host := ""
var _port := 443
var _tls := true
var _proxy := ""
var _proxy_port := 0


## since: "" for new messages only, or a span such as "12h" to include recent ones.
func open(code: RoomCode, since := "") -> void:
	close()
	_code = code
	_since = since
	_parse_url()
	_retry_in = 0.0
	_retry_delay = 1.0
	_last_frame = Time.get_unix_time_from_system()
	set_process(true)


func close() -> void:
	_code = null
	_http = null
	_buffer.clear()
	_seen.clear()
	_reachable = false
	set_process(false)


func use_proxy(host: String, port: int) -> void:
	_proxy = host
	_proxy_port = port


func is_reachable() -> bool:
	return _reachable


## Returns true once the service has accepted the message. Tries three times.
func send(message: Dictionary) -> bool:
	if _code == null:
		return false
	var url := "%s/%s" % [base_url, _code.topic]
	var body := _code.seal(message)
	for attempt in 3:
		var request := HTTPRequest.new()
		request.timeout = 8.0
		if not _proxy.is_empty():
			request.set_https_proxy(_proxy, _proxy_port)
		add_child(request)
		var ok := false
		if request.request(url, ["Content-Type: text/plain"], HTTPClient.METHOD_POST, body) == OK:
			var result: Array = await request.request_completed
			ok = result[0] == HTTPRequest.RESULT_SUCCESS and result[1] == 200
		request.queue_free()
		if ok:
			return true
		if not is_inside_tree():
			return false
		await get_tree().create_timer(1.0 + attempt * 2.0).timeout
		if _code == null:
			return false
	return false


func _ready() -> void:
	set_process(_code != null)


func _parse_url() -> void:
	_tls = base_url.begins_with("https://")
	var rest := base_url.trim_prefix("https://").trim_prefix("http://")
	var parts := rest.split(":")
	_host = parts[0]
	_port = int(parts[1]) if parts.size() > 1 else (443 if _tls else 80)


func _process(delta: float) -> void:
	if _code == null:
		return
	var now := Time.get_unix_time_from_system()
	if now - _last_frame > ASLEEP_S:
		_drop()
		_retry_in = 1.0
		woke.emit()
	_last_frame = now
	if _http == null:
		_retry_in -= delta
		if _retry_in <= 0.0:
			_start()
		return
	_http.poll()
	match _http.get_status():
		HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_REQUESTING:
			_connect_s += delta
			if _connect_s > 12.0:
				_drop()
		HTTPClient.STATUS_CONNECTED:
			if _requested:
				_drop()  # the response ended
			else:
				_requested = true
				var query := "?since=" + _since.uri_encode() if not _since.is_empty() else ""
				if _http.request(HTTPClient.METHOD_GET, "/%s/json%s" % [_code.topic, query], []) != OK:
					_drop()
		HTTPClient.STATUS_BODY:
			if _http.get_response_code() != 200:
				_drop()
				return
			_set_reachable(true)
			_quiet_s += delta
			var chunk := _http.read_response_body_chunk()
			while not chunk.is_empty():
				_quiet_s = 0.0
				_buffer.append_array(chunk)
				_take_lines()
				if _http == null:
					return
				chunk = _http.read_response_body_chunk()
			if _quiet_s > 100.0:  # the service sends a keepalive at least every 45 s
				_drop()
		_:
			_drop()


func _start() -> void:
	_http = HTTPClient.new()
	_requested = false
	_quiet_s = 0.0
	_connect_s = 0.0
	_buffer.clear()
	if _tls and not _proxy.is_empty():
		_http.set_https_proxy(_proxy, _proxy_port)
	if _http.connect_to_host(_host, _port, TLSOptions.client() if _tls else null) != OK:
		_drop()


func _drop() -> void:
	_http = null
	_set_reachable(false)
	_retry_in = _retry_delay
	_retry_delay = minf(_retry_delay * 2.0, 30.0)


func _set_reachable(value: bool) -> void:
	if value:
		_retry_delay = 1.0
	if value != _reachable:
		_reachable = value
		reachable_changed.emit(value)


func _take_lines() -> void:
	while _http != null:
		var end := _buffer.find(10)
		if end < 0:
			if _buffer.size() > MAX_LINE:
				_drop()
			return
		var line := _buffer.slice(0, end).get_string_from_utf8()
		_buffer = _buffer.slice(end + 1)
		var parsed: Variant = JSON.parse_string(line)
		if not parsed is Dictionary or parsed.get("event", "") != "message":
			continue
		var id := str(parsed.get("id", ""))
		if id.is_empty() or _seen.has(id):
			continue
		_seen[id] = true
		_since = id
		var message := _code.unseal(str(parsed.get("message", "")))
		if not message.is_empty():
			message_received.emit(message)
