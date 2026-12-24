class_name CrewPose
extends RefCounted
## Where a player is and what they are doing, in thirteen bytes.

const SIZE := 13


static func pack(at: Vector3, yaw: float, pitch: float, crouched: bool, mode: int, control: int, lamp := false) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(SIZE)
	out.encode_s16(0, clampi(roundi(at.x * 1000.0), -32768, 32767))
	out.encode_s16(2, clampi(roundi(at.y * 1000.0), -32768, 32767))
	out.encode_s32(4, roundi(at.z * 1000.0))  # a T-class is 84 m long
	out.encode_s16(8, roundi(wrapf(yaw, -PI, PI) / PI * 32767.0))
	out.encode_s8(10, roundi(pitch / 1.6 * 127.0))
	out[11] = mode | (128 if crouched else 0) | (64 if lamp else 0)
	out[12] = control + 1 if control >= 0 and control < 255 else 0
	return out


## Empty when the packet is not a pose.
static func unpack(data: PackedByteArray) -> Dictionary:
	if data.size() != SIZE:
		return {}
	return {"at": Vector3(data.decode_s16(0), data.decode_s16(2), data.decode_s32(4)) / 1000.0,
		"yaw": data.decode_s16(8) / 32767.0 * PI, "pitch": data.decode_s8(10) / 127.0 * 1.6,
		"crouched": data[11] & 128 != 0, "mode": data[11] & 63, "lamp": data[11] & 64 != 0, "control": data[12] - 1}
