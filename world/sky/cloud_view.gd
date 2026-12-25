class_name CloudView
extends RefCounted
## The low clouds as one camera sees them. Working them out is the dearest thing in the sky, and they hardly change from
## one frame to the next, so each frame draws one point in sixteen afresh and carries the others over, moved to where the
## wind and the camera have put them. What is kept is how the cloud takes the light, not its colour, so lightning, dawn
## and dusk show on it at once.
## After a cut, and while a glass goes to the eye, there is nothing fit to carry over: four points in sixteen are drawn
## then, evenly spread, and the rest filled in between them. Single new points among old blurred ones would show as dots.

const BLOCK := 4
const HASTE := 4                ## points of a block drawn in each frame until the whole picture is new
const GLASS_FOV := 15.0
const MARGIN := 1.06          ## A little more than is in view, for a camera that moves again before the frame is drawn
## The order in which the points of a block take their turn, each far from the last.
const ORDER: Array[Vector2i] = [Vector2i(0, 0), Vector2i(2, 2), Vector2i(2, 0), Vector2i(0, 2), Vector2i(1, 1), Vector2i(3, 3), Vector2i(3, 1), Vector2i(1, 3),
	Vector2i(1, 0), Vector2i(3, 2), Vector2i(3, 0), Vector2i(1, 2), Vector2i(0, 1), Vector2i(2, 3), Vector2i(2, 1), Vector2i(0, 3)]

## What cloud_keep does with the points just drawn: begins a picture with them, carries the last one over round them,
## adds them to this frame's picture, or fills in between the four of each block that a new picture begins with.
enum { START, KEEP, ADD, FILL }

signal fitted(picture: Texture2D)      ## the clouds are drawn into this one from now on

var _shown: Texture2DRD
var axes: Array[Vector4] = [Vector4(1, 0, 0, 1), Vector4(0, 1, 0, 1), Vector4(0, 0, 1, 0)]   ## the camera of the picture: right, up, back

var _steps := 32
var _share := 0.5             # of the screen's own points, each way
var _shape: Texture
var _detail: Texture
var _turn := 0
var _behind := 0              # points of a block still to be drawn since the last fresh start
var _was: Array[Vector4] = []
var _drift := Vector4.ZERO
var _was_x := 0.0
var _was_z := 0.0
var _size := Vector2i.ZERO

var _rd: RenderingDevice
var _res := {}
var _made_for := Vector2i.ZERO


func setup(steps: int, share: float, shape: Texture, detail: Texture) -> void:
	_steps = steps
	_share = share
	_shape = shape
	_detail = detail
	RenderingServer.call_on_render_thread(_create)


## Forget the last picture, after a cut to another time or place.
func forget() -> void:
	_was.clear()


## light_dir and cloud as in SkySim's own list.
func step(camera: Camera3D, light_dir: Vector4, cloud: Vector4, drift_x: float, drift_z: float) -> void:
	var view := camera.get_viewport()
	var px := (Vector2(view.size) if view is SubViewport else Vector2((view as Window).size)) * view.scaling_3d_scale
	if px.x < 8.0 or px.y < 8.0:
		return
	var size := Vector2i((px * _share * MARGIN / BLOCK).ceil()) * BLOCK
	var tall := tan(deg_to_rad(camera.fov) * 0.5) * MARGIN
	var basis := camera.global_basis.orthonormalized()
	# Through a glass the long strides of High show as streaks in the gaps, so there it draws as closely as Ultra.
	var steps := maxi(_steps, 60) if _steps >= 30 and camera.fov < GLASS_FOV else _steps
	axes = [_four(basis.x, tall * px.x / px.y), _four(basis.y, tall), _four(basis.z, steps)]
	# Another magnification makes the last picture useless: its points lie too far apart, or were drawn for another size.
	var keep := size == _size and not _was.is_empty() and absf(_was[1].w / tall - 1.0) < 0.02
	var was := _was if keep else axes
	if not keep:
		_turn = 0
		_behind = ORDER.size()
	var points := HASTE if _behind > 0 else 1
	_behind = maxi(_behind - points, 0)
	var passes: Array[PackedByteArray] = []
	for i in points:
		passes.append(_say(was, KEEP if keep and i == 0 else (ADD if i > 0 else START), light_dir, cloud, drift_x, drift_z, size, ORDER[_turn % ORDER.size()]))
		_turn += 1
	if not keep:
		passes.append(_say(was, FILL, light_dir, cloud, drift_x, drift_z, size, Vector2i.ZERO))
	_was = axes
	_was_x = drift_x
	_was_z = drift_z
	_size = size
	RenderingServer.call_on_render_thread(_run.bind(passes, size, not keep))


func _say(was: Array[Vector4], what: float, light_dir: Vector4, cloud: Vector4, drift_x: float, drift_z: float, size: Vector2i, at: Vector2i) -> PackedByteArray:
	var p := PackedFloat32Array()
	for v: Vector4 in [axes[0], axes[1], axes[2], was[0], was[1], _four(Vector3(was[2].x, was[2].y, was[2].z), what), light_dir, cloud, Vector4(drift_x, drift_z, _was_x, _was_z)]:
		p.append_array([v.x, v.y, v.z, v.w])
	var bytes := p.to_byte_array()
	bytes.append_array(PackedInt32Array([size.x, size.y, at.x, at.y]).to_byte_array())
	return bytes


func free_all() -> void:
	if _shown:
		_shown.texture_rd_rid = RID()
	RenderingServer.call_on_render_thread(_destroy)


static func _four(v: Vector3, w: float) -> Vector4:
	return Vector4(v.x, v.y, v.z, w)


# --- Render thread ----------------------------------------------------------

func _create() -> void:
	_rd = RenderingServer.get_rendering_device()
	for file: String in ["cloud_march", "cloud_keep"]:
		var spirv := (load("res://world/sky/%s.glsl" % file) as RDShaderFile).get_spirv()
		if spirv.compile_error_compute != "":
			push_error(spirv.compile_error_compute)
		_res[file] = _rd.shader_create_from_spirv(spirv)
		_res[file + "_pipe"] = _rd.compute_pipeline_create(_res[file])
	var ss := RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_res.clamped = _rd.sampler_create(ss)
	ss.mip_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	ss.repeat_w = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	_res.wrapped = _rd.sampler_create(ss)
	_res.buffer = _rd.storage_buffer_create(160)


func _fit(size: Vector2i) -> void:
	# The old picture stays until the new one has taken its place on the screen.
	var old: Array[RID] = []
	for key: String in ["picture", "last", "fresh"]:
		if _res.has(key):
			old.append(_res[key])
	_made_for = size
	_res.picture = _texture(size)
	_res.last = _texture(size)
	_res.fresh = _texture(size / BLOCK)
	var buf := RDUniform.new()
	buf.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	buf.binding = 3
	buf.add_id(_res.buffer)
	_res.march_set = _rd.uniform_set_create([_image(0, _res.fresh), _sampled(1, RenderingServer.texture_get_rd_texture(_shape.get_rid()), _res.wrapped),
		_sampled(2, RenderingServer.texture_get_rd_texture(_detail.get_rid()), _res.wrapped), buf], _res.cloud_march, 0)
	_res.keep_set = _rd.uniform_set_create([_image(0, _res.picture), _sampled(1, _res.fresh, _res.clamped), _sampled(2, _res.last, _res.clamped), buf], _res.cloud_keep, 0)
	_attach.call_deferred(_res.picture, old)


func _attach(made: RID, old: Array[RID]) -> void:
	var texture := Texture2DRD.new()
	texture.texture_rd_rid = made
	_shown = texture
	fitted.emit(texture)
	RenderingServer.call_on_render_thread(func() -> void:
		for rid in old:
			_rd.free_rid(rid))      # and with it the sets that use it


func _run(passes: Array[PackedByteArray], size: Vector2i, anew: bool) -> void:
	if _res.is_empty():
		return
	if size != _made_for:
		_fit(size)
	elif not anew:
		_copy(size)
	for i in passes.size():
		var bytes := passes[i]
		_rd.buffer_update(_res.buffer, 0, bytes.size(), bytes)
		if anew and i == passes.size() - 1:
			_copy(size)
		else:
			_dispatch(_res.cloud_march_pipe, _res.march_set, size / BLOCK)
		_dispatch(_res.cloud_keep_pipe, _res.keep_set, size)


func _copy(size: Vector2i) -> void:
	_rd.texture_copy(_res.picture, _res.last, Vector3.ZERO, Vector3.ZERO, Vector3(size.x, size.y, 1), 0, 0, 0, 0)


func _dispatch(pipe: RID, uniforms: RID, size: Vector2i) -> void:
	var list := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, pipe)
	_rd.compute_list_bind_uniform_set(list, uniforms, 0)
	_rd.compute_list_dispatch(list, (size.x + 7) / 8, (size.y + 7) / 8, 1)
	_rd.compute_list_end()


func _texture(size: Vector2i) -> RID:
	var f := RDTextureFormat.new()
	f.width = size.x
	f.height = size.y
	f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	return _rd.texture_create(f, RDTextureView.new())


func _image(binding: int, tex: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u.binding = binding
	u.add_id(tex)
	return u


func _sampled(binding: int, tex: RID, sampler: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = binding
	u.add_id(sampler)
	u.add_id(tex)
	return u


func _destroy() -> void:
	if _res.is_empty():
		return
	for key: String in ["picture", "last", "fresh", "buffer", "clamped", "wrapped", "cloud_march", "cloud_keep"]:
		if _res.has(key):
			_rd.free_rid(_res[key])
	_res = {}
