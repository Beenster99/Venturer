class_name RoomCode
extends RefCounted
## Room codes, the keys derived from them, and sealed messages.
##
## A code is the only thing friends need to share. It names a private mailbox on the introduction service and
## encrypts everything put there, so the service never sees an address, a name or the code itself.

const ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  # no I, O, 0 or 1, which are easy to misread
const LENGTH := 10
const STRETCH_ROUNDS := 40000

var text := ""          ## Normalised, without the dash.
var topic := ""
var auth_key := PackedByteArray()
var _seal_key := PackedByteArray()
var _mac_key := PackedByteArray()


static func generate() -> RoomCode:
	var bytes := Crypto.new().generate_random_bytes(LENGTH)
	var out := ""
	for b in bytes:
		out += ALPHABET[b % ALPHABET.length()]
	return from_text(out)


## Returns null when the text cannot be a code.
static func from_text(raw: String) -> RoomCode:
	var clean := normalise(raw)
	if clean.length() != LENGTH:
		return null
	for c in clean:
		if not ALPHABET.contains(c):
			return null
	var code := RoomCode.new()
	code.text = clean
	code._derive()
	return code


static func normalise(raw: String) -> String:
	var out := raw.strip_edges().to_upper()
	for junk: String in ["-", " ", "_", "."]:
		out = out.replace(junk, "")
	return out


func display() -> String:
	return "%s-%s" % [text.substr(0, 5), text.substr(5)]


func _derive() -> void:
	var state := ("venturer-room-v1:" + text).sha256_buffer()
	for i in STRETCH_ROUNDS:
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(state)
		state = ctx.finish()
	topic = "vt" + _subkey(state, "topic").hex_encode().substr(0, 40)
	auth_key = _subkey(state, "auth")
	_seal_key = _subkey(state, "seal")
	_mac_key = _subkey(state, "mac")


static func _subkey(master: PackedByteArray, purpose: String) -> PackedByteArray:
	return hmac(master, purpose.to_utf8_buffer())


static func hmac(key: PackedByteArray, data: PackedByteArray) -> PackedByteArray:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, key, data)


static func same(a: PackedByteArray, b: PackedByteArray) -> bool:
	return Crypto.new().constant_time_compare(a, b)


## Encrypts a JSON-safe dictionary into plain text.
func seal(message: Dictionary) -> String:
	var plain := JSON.stringify(message).to_utf8_buffer()
	var pad := 16 - plain.size() % 16
	for i in pad:
		plain.append(pad)
	var iv := Crypto.new().generate_random_bytes(16)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, _seal_key, iv)
	var body := iv + aes.update(plain)
	aes.finish()
	return Marshalls.raw_to_base64(body + hmac(_mac_key, body))


## Returns an empty dictionary for anything not sealed with this code.
func unseal(sealed: String) -> Dictionary:
	if sealed.length() < 88 or sealed.length() > 6000 or not _is_base64(sealed):
		return {}
	var raw := Marshalls.base64_to_raw(sealed)
	if raw.size() < 64 or (raw.size() - 48) % 16 != 0:
		return {}
	var body := raw.slice(0, raw.size() - 32)
	if not same(hmac(_mac_key, body), raw.slice(raw.size() - 32)):
		return {}
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, _seal_key, body.slice(0, 16))
	var plain := aes.update(body.slice(16))
	aes.finish()
	var pad := plain[plain.size() - 1]
	if pad < 1 or pad > 16:
		return {}
	var parsed: Variant = JSON.parse_string(plain.slice(0, plain.size() - pad).get_string_from_utf8())
	return parsed if parsed is Dictionary else {}


static func _is_base64(s: String) -> bool:
	var re := RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$")
	return s.length() % 4 == 0 and re.search(s) != null
