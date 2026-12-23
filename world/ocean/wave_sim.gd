class_name WaveSim
extends RefCounted
## Runs the sea surface on the graphics card: three patches of waves of different size, each an inverse FFT.
## The same seed gives the same sea on every machine. Also keeps the biggest waves on the processor, so
## ships and the camera can ride them.

const LAYERS := 3
const PERIOD := 1800.0  ## The sea repeats after this many seconds.
const G := 9.81

var patch_len := Vector3(521.0, 89.0, 15.7)
var choppiness := 1.15
var displacement := Texture2DArrayRD.new()
var slopes := Texture2DArrayRD.new()
var ready := false

var _size := 256
var _rd: RenderingDevice
var _shaders: Array[RID] = []
var _pipes: Array[RID] = []
var _textures: Array[RID] = []
var _params: RID
var _sets: Dictionary = {}
var _mips := 0
var _wind := Vector4.ZERO   # height, peak frequency, direction, spread
var _swell := Vector4.ZERO
var _seed := 1
var _spectrum_dirty := true
var _long := PackedFloat32Array()  # kx, kz, w, re, im for the biggest waves


func setup(size: int, sea_seed: int) -> void:
	_size = size
	_seed = sea_seed & 0xFFFF
	if RenderingServer.get_rendering_device():
		RenderingServer.call_on_render_thread(_create)


## Directions are in radians in the x-z plane. Heights are significant wave heights in metres.
func set_sea(wave_height: float, direction: float, swell_height: float, swell_dir: float, swell_period: float) -> void:
	var h := maxf(wave_height, 0.02)
	var wind := Vector4(h, TAU / (4.2 * sqrt(h)), direction, 7.0)
	var swell := Vector4(swell_height, TAU / swell_period, swell_dir, 24.0)
	if wind.is_equal_approx(_wind) and swell.is_equal_approx(_swell):
		return
	_wind = wind
	_swell = swell
	_spectrum_dirty = true
	_pick_long_waves()


func step(time: float, delta: float) -> void:
	if ready:
		RenderingServer.call_on_render_thread(_run.bind(fposmod(time, PERIOD), clampf(delta, 0.0, 0.1), _spectrum_dirty))
		_spectrum_dirty = false


func free_all() -> void:
	ready = false
	displacement.texture_rd_rid = RID()
	slopes.texture_rd_rid = RID()
	if _rd:
		RenderingServer.call_on_render_thread(_destroy)


# --- Processor side ---------------------------------------------------------

func height_at(x: float, z: float, time: float) -> float:
	var t := fposmod(time, PERIOD)
	var h := 0.0
	for i in range(0, _long.size(), 5):
		var ph := _long[i] * x + _long[i + 1] * z - _long[i + 2] * t
		h += _long[i + 3] * cos(ph) - _long[i + 4] * sin(ph)
	return h


func _pcg(a: int, b: int, c: int) -> Vector2i:
	const M := 0xFFFFFFFF
	a = (a * 1664525 + 1013904223) & M
	b = (b * 1664525 + 1013904223) & M
	c = (c * 1664525 + 1013904223) & M
	a = (a + b * c) & M; b = (b + c * a) & M; c = (c + a * b) & M
	a ^= a >> 16; b ^= b >> 16; c ^= c >> 16
	a = (a + b * c) & M; b = (b + c * a) & M
	return Vector2i(a >> 8, b >> 8)


func _energy(sea: Vector4, w: float, theta: float, gamma: float) -> float:
	if sea.x <= 0.0001:
		return 0.0
	var wp := sea.y
	var sigma := 0.07 if w <= wp else 0.09
	var r := exp(-pow((w - wp) / (sigma * wp), 2.0) * 0.5)
	var s := 0.3125 * sea.x * sea.x * pow(wp, 4.0) * pow(w, -5.0) * exp(-1.25 * pow(wp / w, 4.0))
	s *= pow(gamma, r) * (1.0 - 0.287 * log(gamma))
	var ratio := w / wp
	var spread := sea.w * (pow(ratio, 5.0) if ratio < 1.0 else pow(ratio, -2.5)) + 0.35
	return s * (0.5 / sqrt(PI)) * sqrt(spread + 0.32) * pow(absf(cos((theta - sea.z) * 0.5)), 2.0 * spread)


func _pick_long_waves() -> void:
	var dk := TAU / patch_len.x
	var all: Array = []
	for nz in range(-18, 19):
		for nx in range(-18, 19):
			if nx == 0 and nz == 0:
				continue
			var k := Vector2(nx, nz) * dk
			var l := k.length()
			var w := sqrt(G * l * (1.0 + pow(l / 370.0, 2.0)))
			var theta := atan2(k.y, k.x)
			var p := (_energy(_wind, w, theta, 3.3) + _energy(_swell, w, theta, 5.0)) * G / (2.0 * w) / l
			if p < 1e-7:
				continue
			var r := _pcg(nx + 1024, nz + 1024, _seed * 16)
			var mag := sqrt(-2.0 * log((r.x + 1.0) / 16777217.0)) * sqrt(p) * dk  # both halves of the wave, so 2 x 0.5
			var ang := TAU * r.y / 16777216.0
			var w0 := TAU / PERIOD
			all.append([mag, k.x, k.y, maxf(floorf(w / w0 + 0.5), 1.0) * w0, mag * cos(ang), mag * sin(ang)])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	_long.clear()
	for i in mini(all.size(), 90):
		_long.append_array(PackedFloat32Array([all[i][1], all[i][2], all[i][3], all[i][4], all[i][5]]))


# --- Render thread ----------------------------------------------------------

func _create() -> void:
	_rd = RenderingServer.get_rendering_device()
	for file: String in ["spectrum", "modulate", "fft", "assemble", "mips"]:
		var spirv := (load("res://world/ocean/%s.glsl" % file) as RDShaderFile).get_spirv()
		_shaders.append(_rd.shader_create_from_spirv(spirv))
		_pipes.append(_rd.compute_pipeline_create(_shaders[-1]))
	var usage := RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	_mips = int(log(_size) / log(2.0)) - 1
	for i in 5:   # h0, field a, field b, displacement, slopes
		var f := RDTextureFormat.new()
		f.width = _size
		f.height = _size
		f.array_layers = LAYERS
		f.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY
		f.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT if i < 3 else RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
		f.usage_bits = usage
		f.mipmaps = _mips if i == 4 else 1
		_textures.append(_rd.texture_create(f, RDTextureView.new()))
		_rd.texture_clear(_textures[-1], Color(0, 0, 0, 0), 0, f.mipmaps, 0, LAYERS)
	var bytes := PackedByteArray()
	bytes.resize(96)
	_params = _rd.storage_buffer_create(96, bytes)
	var slope_mips: Array[RID] = []
	for m in _mips:
		slope_mips.append(_rd.texture_create_shared_from_slice(RDTextureView.new(), _textures[4], 0, m, 1, 3 as RenderingDevice.TextureSliceType))
	_sets.spectrum = _uniforms(0, [_textures[0]], _params)
	_sets.modulate = _uniforms(1, [_textures[0], _textures[1], _textures[2]])
	_sets.fft = _uniforms(2, [_textures[1], _textures[2]])
	_sets.assemble = _uniforms(3, [_textures[1], _textures[2], _textures[3], slope_mips[0]])
	_sets.mips = []
	for m in _mips - 1:
		_sets.mips.append(_uniforms(4, [slope_mips[m], slope_mips[m + 1]]))
	_textures.append_array(slope_mips)
	_attach.call_deferred(_textures[3], _textures[4])


func _attach(disp: RID, slope: RID) -> void:
	displacement.texture_rd_rid = disp
	slopes.texture_rd_rid = slope
	ready = true


func _uniforms(shader: int, images: Array, buffer := RID()) -> RID:
	var list: Array[RDUniform] = []
	for i in images.size():
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		u.binding = i
		u.add_id(images[i])
		list.append(u)
	if buffer.is_valid():
		var b := RDUniform.new()
		b.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		b.binding = images.size()
		b.add_id(buffer)
		list.append(b)
	return _rd.uniform_set_create(list, _shaders[shader], 0)


## Each step is its own list, so it waits for the one before.
func _dispatch(pipe: int, uniform_set: RID, push: PackedByteArray, x: int, y: int) -> void:
	var list := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, _pipes[pipe])
	_rd.compute_list_bind_uniform_set(list, uniform_set, 0)
	if not push.is_empty():
		_rd.compute_list_set_push_constant(list, push, push.size())
	_rd.compute_list_dispatch(list, x, y, LAYERS)
	_rd.compute_list_end()


func _run(time: float, delta: float, new_spectrum: bool) -> void:
	if not _params.is_valid():
		return
	var g := _size / 8
	if new_spectrum:
		var k1 := TAU / patch_len.y * 5.0
		var k2 := TAU / patch_len.z * 5.0
		var data := PackedFloat32Array([
			patch_len.x, 0.0, k1, 0.0, patch_len.y, k1, k2, 0.0, patch_len.z, k2, 1e6, 0.0,
			_wind.x, _wind.y, _wind.z, _wind.w, _swell.x, _swell.y, _swell.z, _swell.w, float(_seed), PERIOD, 0.0, 0.0])
		_rd.buffer_update(_params, 0, 96, data.to_byte_array())
	if new_spectrum:
		_dispatch(0, _sets.spectrum, PackedByteArray(), g, g)
	_dispatch(1, _sets.modulate, PackedFloat32Array([patch_len.x, patch_len.y, patch_len.z, 1.0, time, PERIOD, 0.0, 0.0]).to_byte_array(), g, g)
	var bits := int(round(log(_size) / log(2.0)))
	for vertical in 2:
		_dispatch(2, _sets.fft, PackedFloat32Array([_size, bits, vertical, 0]).to_byte_array(), 1, _size)
	var foam_bias := 0.86
	_dispatch(3, _sets.assemble, PackedFloat32Array([choppiness, delta, foam_bias, 3.6]).to_byte_array(), g, g)
	for m in _sets.mips.size():
		var n := maxi(_size >> (m + 4), 1)
		_dispatch(4, _sets.mips[m], PackedByteArray(), n, n)


func _destroy() -> void:
	for i in range(_textures.size() - 1, -1, -1):
		_rd.free_rid(_textures[i])
	if _params.is_valid():
		_rd.free_rid(_params)
	for s in _shaders:
		_rd.free_rid(s)
	_textures.clear()
	_shaders.clear()
