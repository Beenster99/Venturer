class_name VoiceCodec
extends RefCounted
## IMA ADPCM speech at 16 kHz: four bits a sample, 64 kbit/s, no native library to ship.
## Every frame carries its own starting state, so a lost frame never spoils the next one.

const RATE := 16000
const FRAME := 320            # 20 ms
const PACKET_BYTES := 164     # 4 header + 160 data

const _INDEX: PackedInt32Array = [-1, -1, -1, -1, 2, 4, 6, 8]
const _STEP: PackedInt32Array = [
	7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107,
	118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876, 963,
	1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894,
	6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794,
	32767]

var _predictor := 0
var _index := 0


## samples: FRAME floats, -1 to 1.
func encode(samples: PackedFloat32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(PACKET_BYTES)
	out.encode_s16(0, _predictor)
	out[2] = _index
	var pred := _predictor
	var index := _index
	var pos := 4
	for i in FRAME:
		var step := _STEP[index]
		var delta := int(clampf(samples[i], -1.0, 1.0) * 32767.0) - pred
		var nibble := 0
		if delta < 0:
			nibble = 8
			delta = -delta
		var change := step >> 3
		if delta >= step:
			nibble |= 4
			delta -= step
			change += step
		if delta >= step >> 1:
			nibble |= 2
			delta -= step >> 1
			change += step >> 1
		if delta >= step >> 2:
			nibble |= 1
			change += step >> 2
		pred = clampi(pred - change if nibble & 8 else pred + change, -32768, 32767)
		index = clampi(index + _INDEX[nibble & 7], 0, 88)
		if i & 1:
			out[pos] |= nibble << 4
			pos += 1
		else:
			out[pos] = nibble
	_predictor = pred
	_index = index
	return out


static func decode(packet: PackedByteArray) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if packet.size() != PACKET_BYTES:
		return out
	out.resize(FRAME)
	var pred := packet.decode_s16(0)
	var index := clampi(packet[2], 0, 88)
	for i in FRAME:
		var byte := packet[4 + (i >> 1)]
		var nibble := byte >> 4 if i & 1 else byte & 15
		var step := _STEP[index]
		var change := step >> 3
		if nibble & 4:
			change += step
		if nibble & 2:
			change += step >> 1
		if nibble & 1:
			change += step >> 2
		pred = clampi(pred - change if nibble & 8 else pred + change, -32768, 32767)
		index = clampi(index + _INDEX[nibble & 7], 0, 88)
		out[i] = pred / 32768.0
	return out
