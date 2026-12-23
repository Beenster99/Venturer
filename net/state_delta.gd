class_name StateDelta
extends RefCounted
## Sends only what changed between two plain dictionaries.

const MAX_PACKET := 1 << 20


static func diff(base: Dictionary, now: Dictionary) -> Dictionary:
	var changed := {}
	var nested := {}
	var removed := []
	for key: Variant in now:
		if not base.has(key):
			changed[key] = now[key]
			continue
		var a: Variant = base[key]
		var b: Variant = now[key]
		if a is Dictionary and b is Dictionary:
			var inner := diff(a, b)
			if not inner.is_empty():
				nested[key] = inner
		elif typeof(a) != typeof(b) or a != b:
			changed[key] = b
	for key: Variant in base:
		if not now.has(key):
			removed.append(key)
	var out := {}
	if not changed.is_empty():
		out["c"] = changed
	if not nested.is_empty():
		out["n"] = nested
	if not removed.is_empty():
		out["r"] = removed
	return out


## Never alters base: earlier states stay valid as baselines.
static func apply(base: Dictionary, delta: Dictionary) -> Dictionary:
	var out := base.duplicate(false)
	for key: Variant in delta.get("r", []):
		out.erase(key)
	var changed: Dictionary = delta.get("c", {})
	for key: Variant in changed:
		out[key] = changed[key]
	var nested: Dictionary = delta.get("n", {})
	for key: Variant in nested:
		var before: Variant = out.get(key, {})
		out[key] = apply(before if before is Dictionary else {}, nested[key])
	return out


## The first four bytes hold the uncompressed size, which decompression needs.
static func pack(delta: Dictionary) -> PackedByteArray:
	var raw := var_to_bytes(delta)
	var out := PackedByteArray()
	out.resize(4)
	out.encode_u32(0, raw.size())
	out.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return out


## Returns null when the packet is damaged.
static func unpack(bytes: PackedByteArray) -> Variant:
	if bytes.size() < 5:
		return null
	var size := bytes.decode_u32(0)
	if size == 0 or size > MAX_PACKET:
		return null
	var raw := bytes.slice(4).decompress(size, FileAccess.COMPRESSION_ZSTD)
	return bytes_to_var(raw) if raw.size() == size else null
