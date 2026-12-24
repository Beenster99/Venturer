class_name SkySim
extends Node
## Sky, sun, moon, stars and clouds for one place and moment. Works out the light once and hands it to
## the visible sky, the sea, the ships and Godot's own lights, so they always agree.

var env := Environment.new()
var sun_light: DirectionalLight3D
var haze_col := Color.BLACK
var eye_depth := 0.0          ## how far below the surface the eye is
var exposure := 1.0
## Everything about the look of the moment. Change values, then call refresh().
var sky_on_deck := Vector3.ZERO       # the sky's light, for ordinary materials
var state := {
	"sun_elevation_deg": 40.0, "sun_azimuth_deg": 160.0, "moon_elevation_deg": -20.0, "moon_azimuth_deg": 90.0,
	"moon": 0.5, "cloud": 0.35, "cloud_kind": 1.0, "cloud_top": 2300.0, "visibility_m": 25000.0, "haze": 1.0,
	"wind_deg": 300.0, "wind_kn": 10.0, "rain": 0.0, "lightning": 0.0, "aurora": 0.0,
}

const LUT_SIZE := Vector2i(256, 128)
const PANO_SIZE := Vector2i(1024, 512)
const SUN_POWER := 20.0
const CLOUD_SHARE := 0.5     # points of cloud for each point of the screen, each way

var _rd: RenderingDevice
var _res: Dictionary = {}
var _lut_tex := Texture2DRD.new()
var _pano_tex := Texture2DRD.new()
var _ready_gpu := false
var _sky_mat := ShaderMaterial.new()
var _live: ImageTexture
var _live_img := Image.create_empty(16, 1, false, Image.FORMAT_RGBAF)
var _params := PackedFloat32Array()
var _drift_x := 0.0           # how far the wind has carried the clouds, in metres
var _drift_z := 0.0
var _row := 0
var _clouds: CloudView
var _cloud_detail: Texture = load("res://world/sky/cloud_detail.res")
var _mirror_steps := 20       # how closely the clouds that the sea mirrors are drawn
var _bands := 64              # rows of that picture renewed each frame
var _lut_for := Vector4(9, 9, 9, 9)
var _sky_time := 0.0
var _eye_adapt := -1.0
var _cpu_for := Vector4(9, 9, 9, 9)
var _cpu: Dictionary = {}


func setup(quality: String) -> void:
	sun_light = DirectionalLight3D.new()
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_max_distance = 400.0
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	# The nearest share of the shadow covers the bridge and the guns, so that its edges are fine there.
	sun_light.directional_shadow_split_1 = 0.03
	sun_light.directional_shadow_split_2 = 0.12
	sun_light.directional_shadow_split_3 = 0.4
	sun_light.light_angular_distance = 0.5
	sun_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun_light)
	if quality in ["low", "medium"]:
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun_light.directional_shadow_split_1 = 0.06
		_mirror_steps = 10 if quality == "low" else 14
		_bands = 32
	_live = ImageTexture.create_from_image(_live_img)
	_sky_mat.shader = load("res://world/sky/sky.gdshader")
	_sky_mat.set_shader_parameter("shape_tex", load("res://world/sky/cloud_shape.res"))
	_sky_mat.set_shader_parameter("stars", load("res://world/sky/stars.png"))
	_sky_mat.set_shader_parameter("live", _live)
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.6
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	if RenderingServer.get_rendering_device():
		RenderingServer.call_on_render_thread(_create)
		_clouds = CloudView.new()
		_clouds.setup({"low": 10, "medium": 17, "high": 32, "ultra": 60}.get(quality, 32), CLOUD_SHARE, load("res://world/sky/cloud_shape.res"), _cloud_detail)
		_clouds.fitted.connect(func(picture: Texture2D) -> void: _sky_mat.set_shader_parameter("clouds", picture))


static func direction(elevation_deg: float, azimuth_deg: float) -> Vector3:
	var e := deg_to_rad(elevation_deg)
	var a := deg_to_rad(azimuth_deg)
	return Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e))


func step(delta: float, camera: Camera3D = null, rest := false) -> void:
	_sky_time += delta
	var wind_to := deg_to_rad(state.wind_deg + 180.0)
	# Plain numbers and never folded back. A Vector2 holds millions of metres only to the half metre, so the small
	# steps of a fast computer were lost, or threw the whole sky from one place to another and back every frame.
	_drift_x -= sin(wind_to) * (4.0 + state.wind_kn * 0.5) * delta
	_drift_z += cos(wind_to) * (4.0 + state.wind_kn * 0.5) * delta
	_light(camera)
	if _ready_gpu and (not rest or _row < 0):
		var sun := direction(state.sun_elevation_deg, state.sun_azimuth_deg)
		var key := Vector4(sun.x, sun.y, sun.z, state.haze)
		var new_lut := not key.is_equal_approx(_lut_for)
		_lut_for = key
		var bands := PANO_SIZE.y if _row < 0 else _bands
		RenderingServer.call_on_render_thread(_run.bind(new_lut, key, _params.duplicate(), maxi(_row, 0), bands))
		_row = (maxi(_row, 0) + bands) % PANO_SIZE.y


## Redraws the whole sky at once, for a cut to a new time or place.
func refresh() -> void:
	_row = -1
	_eye_adapt = -1.0
	if _clouds:
		_clouds.forget()


func _light(camera: Camera3D) -> void:
	var sun := direction(state.sun_elevation_deg, state.sun_azimuth_deg)
	var moon := direction(state.moon_elevation_deg, state.moon_azimuth_deg)
	var key := Vector4(sun.x, sun.y, sun.z, state.haze)
	if not key.is_equal_approx(_cpu_for):
		_cpu_for = key
		_cpu = _sample_air(sun, state.haze)
	var cover: float = state.cloud
	var hidden := smoothstep(0.42, 0.92, cover)
	var moon_up := smoothstep(-0.02, 0.10, moon.y) * pow(state.moon, 1.5)
	var night := 1.0 - smoothstep(-0.20, -0.02, sun.y)
	var sun_t: Vector3 = _cpu.sun
	var moon_t := Vector3(0.62, 0.79, 1.0) * SUN_POWER * 0.00055 * moon_up
	var use_moon := sun.y < -0.05
	var light_dir := moon if use_moon else sun
	var cloud_light := moon_t if use_moon else (_cpu.cloud_sun as Vector3)
	# A low sun paints the clouds gold and rose, not poster red.
	var plain := cloud_light.dot(Vector3(0.2126, 0.7152, 0.0722)) * Vector3(1.22, 0.96, 0.76)
	cloud_light = cloud_light.lerp(plain, 0.8 * (1.0 - smoothstep(0.02, 0.22, sun.y)) * (0.0 if use_moon else 1.0))
	# Under a full layer of cloud the light loses its colour.
	var grey_sun := cloud_light.dot(Vector3(0.2126, 0.7152, 0.0722)) * Vector3(0.96, 1.0, 1.05)
	cloud_light = cloud_light.lerp(grey_sun, hidden * 0.97)
	var fog := clampf(1.0 - (state.visibility_m - 600.0) / 7000.0, 0.0, 1.0)
	var direct := (moon_t if use_moon else sun_t) * (1.0 - hidden * 0.985) * (1.0 - fog * 0.94) / PI
	var night_sky := Vector3(0.10, 0.165, 0.29) * 0.0015 * night * (1.0 + moon_up * 3.2) * (1.0 + hidden * (0.5 - moon_up))
	var zenith: Vector3 = (_cpu.zenith as Vector3) + night_sky
	var horizon: Vector3 = (_cpu.horizon as Vector3) + night_sky
	var above := cloud_light * maxf(light_dir.y, 0.0) / PI
	# A grey sky is lit from the light that soaks down through the cloud.
	var dark := lerpf(1.0, 0.5, smoothstep(0.75, 1.0, cover)) * (1.0 - 0.45 * float(state.rain))
	# At night there is so little to take away that sky and sea would run together into one black.
	dark = lerpf(dark, 1.0, night * 0.85)
	var grey_v := (above * 0.52 + zenith * 0.8 + horizon * 0.15) * dark
	var grey_l := grey_v.dot(Vector3(0.2126, 0.7152, 0.0722))
	var grey := grey_v.lerp(Vector3(0.95, 1.0, 1.06) * grey_l, 0.85)
	var mean_sky := (zenith * 0.6 + horizon * 0.4).lerp(grey, hidden)
	var flash := Vector3(0.8, 0.9, 1.0) * float(state.lightning) * 0.9
	mean_sky += flash
	var haze_v := (horizon * 0.85).lerp(grey * 0.95, hidden) + flash * 0.5
	haze_v = haze_v.lerp((mean_sky + sun_t * maxf(light_dir.y, 0.0) * 0.16 * (1.0 - hidden)) * 0.95, fog)
	# No sunset colours in air that the sun does not reach.
	haze_v = haze_v.lerp(Vector3(0.95, 1.0, 1.05) * haze_v.dot(Vector3(0.2126, 0.7152, 0.0722)), hidden * 0.8)
	haze_col = Color(haze_v.x, haze_v.y, haze_v.z)
	var haze_amount := clampf(maxf(0.25 + fog * 0.75, lerpf(0.25, 0.7, smoothstep(0.4, 0.6, hidden))), 0.0, 1.0)
	var haze_height := lerpf(14.0, 0.9, fog)
	# Rain hangs in curtains below the cloud and shuts the horizon in.
	haze_amount = lerpf(haze_amount, 0.96, smoothstep(0.1, 0.6, state.rain))
	haze_height = lerpf(haze_height, minf(haze_height, 5.0), smoothstep(0.1, 0.6, state.rain))
	# In thick fog there is no sky at all, only a paler place overhead.
	var thick := 1.0 - smoothstep(900.0, 3200.0, state.visibility_m)
	haze_amount = lerpf(haze_amount, 1.0, thick)
	haze_height = lerpf(haze_height, 0.10, thick)
	var amb_top := (zenith * 0.9 + horizon * 0.25).lerp(grey, hidden * 0.5) + flash
	var amb_low := mean_sky * 0.45 + direct * maxf(light_dir.y, 0.0) * 0.06
	if hidden > 0.0:
		var weights := Vector3(0.2126, 0.7152, 0.0722)
		amb_top = amb_top.lerp(Vector3(0.95, 1.0, 1.05) * amb_top.dot(weights), hidden * 0.8)
		amb_low = amb_low.lerp(Vector3(0.95, 1.0, 1.05) * amb_low.dot(weights), hidden * 0.8)
		amb_top *= dark
		amb_low *= lerpf(1.0, dark, hidden)
	var clouds := Vector4(cover, state.cloud_kind, state.cloud_top, dark)
	var aurora: float = state.aurora * (1.0 - smoothstep(-0.26, -0.14, sun.y))
	_params = PackedFloat32Array([
		sun.x, sun.y, sun.z, 1.0,
		light_dir.x, maxf(light_dir.y, 0.03), light_dir.z, 0.0,
		cloud_light.x * dark, cloud_light.y * dark, cloud_light.z * dark, 0.0,
		amb_top.x, amb_top.y, amb_top.z, 0.0,
		amb_low.x, amb_low.y, amb_low.z, 0.0,
		night_sky.x, night_sky.y, night_sky.z, haze_amount,
		clouds.x, clouds.y, clouds.z, clouds.w,
		_drift_x, _drift_z, aurora * (1.0 - moon_up * 0.4), fmod(_sky_time, 100000.0),
		haze_col.r, haze_col.g, haze_col.b, haze_height])
	for i in 9:
		_live_img.set_pixel(i, 0, Color(_params[i * 4], _params[i * 4 + 1], _params[i * 4 + 2], _params[i * 4 + 3]))
	_live_img.set_pixel(9, 0, Color(night * 0.028 * (1.0 - moon_up * 0.6), _sky_time * TAU / 86164.0, _sky_time, 0))
	var disc := sun_t * 160.0 * (1.0 - fog)
	_live_img.set_pixel(10, 0, Color(disc.x, disc.y, disc.z, 0))
	_live_img.set_pixel(11, 0, Color(moon.x, moon.y, moon.z, 0))
	var moon_face := Vector3(1.0, 0.95, 0.86) * (0.05 + 0.35 * (1.0 - night)) * smoothstep(-0.03, 0.12, moon.y)
	_live_img.set_pixel(12, 0, Color(acos(clampf(state.moon * 2.0 - 1.0, -1.0, 1.0)), moon_face.x, moon_face.y, moon_face.z))
	if _clouds and (camera == null or eye_depth > 0.0):
		_clouds.forget()
	elif _clouds:
		_clouds.step(camera, Vector4(_params[4], _params[5], _params[6], 0.0), clouds, _drift_x, _drift_z)
		for i in 3:
			var a := _clouds.axes[i]
			_live_img.set_pixel(13 + i, 0, Color(a.x, a.y, a.z, a.w))
	_live.update(_live_img)

	sun_light.basis = Basis.looking_at(-light_dir, Vector3.UP if absf(light_dir.y) < 0.99 else Vector3.RIGHT)
	var peak := maxf(maxf(direct.x, direct.y), maxf(direct.z, 1e-6))
	sun_light.light_color = Color(direct.x / peak, direct.y / peak, direct.z / peak).linear_to_srgb()
	sun_light.shadow_enabled = hidden < 0.97      # under a closed sky nothing throws a shadow
	sun_light.light_energy = peak * smoothstep(-0.02, 0.03, light_dir.y)
	# Eyes adjust, but night stays dark.
	var lum := (mean_sky + direct * 0.35 * maxf(light_dir.y, 0.0)).dot(Vector3(0.2126, 0.7152, 0.0722))
	lum *= 1.0 + 0.25 * float(state.rain)   # rain should feel dark
	lum += haze_v.dot(Vector3(0.2126, 0.7152, 0.0722)) * 0.25
	var target := minf(0.46 / pow(maxf(lum, 0.0006), 0.80), 34.0)
	_eye_adapt = target if _eye_adapt < 0.0 else lerpf(_eye_adapt, target, 0.03)
	# Below the surface the eye opens wider as the light goes, though never enough to lose the gloom.
	exposure = _eye_adapt
	if eye_depth > 0.0:
		exposure *= lerpf(1.0, 4.4, smoothstep(0.0, 3.0, eye_depth)) * exp(minf(eye_depth, 90.0) * 0.017) * lerpf(1.0, 0.6, smoothstep(22.0, 60.0, eye_depth))
		# In dull light or on the blackest night the boat still shows as a shape.
		exposure = maxf(exposure, lerpf(lerpf(1.3, 2.6, smoothstep(0.003, 0.05, lum)), 1.2, smoothstep(1.0, 1.9, lum)) / (maxf(lum, 0.0002) * exp(-0.03 * minf(eye_depth, 90.0))) * smoothstep(0.0, 6.0, eye_depth))
	env.tonemap_exposure = exposure

	var rs := RenderingServer
	rs.global_shader_parameter_set("sea_air", Vector4(2.3 / maxf(state.visibility_m, 50.0), _sky_time, state.rain, state.lightning))
	if _ready_gpu:
		rs.global_shader_parameter_set("sea_pano", _pano_tex)
	rs.global_shader_parameter_set("sea_sun_dir", Vector4(light_dir.x, light_dir.y, light_dir.z, 1.0 - hidden))
	var direct_s := direct * smoothstep(-0.02, 0.03, light_dir.y)
	rs.global_shader_parameter_set("sea_sun_col", Vector4(direct_s.x, direct_s.y, direct_s.z, 0.0))
	sky_on_deck = mean_sky
	rs.global_shader_parameter_set("sea_amb", Vector4(mean_sky.x, mean_sky.y, mean_sky.z, 0.0))


# The same sums as the shader, for the few directions the lights need.
func _optical(r: float, mu: float, haze: float) -> Vector3:
	var len := -r * mu + sqrt(r * r * (mu * mu - 1.0) + 6460000.0 * 6460000.0)
	var sum := Vector3.ZERO
	var last := 0.0
	for i in range(1, 13):
		var t := len * i * i / 144.0
		var m := 0.5 * (t + last)
		var h := maxf(sqrt(r * r + m * m + 2.0 * r * m * mu) - 6360000.0, 0.0)
		sum += Vector3(exp(-h / 8000.0), exp(-h / 1200.0) * haze, maxf(0.0, 1.0 - absf(h - 25000.0) / 15000.0)) * (t - last)
		last = t
	return sum


func _trans(d: Vector3) -> Vector3:
	return Vector3(
		exp(-(5.802e-6 * d.x + 4.436e-6 * d.y + 0.650e-6 * d.z)),
		exp(-(13.558e-6 * d.x + 4.436e-6 * d.y + 1.881e-6 * d.z)),
		exp(-(33.1e-6 * d.x + 4.436e-6 * d.y + 0.085e-6 * d.z)))


func _sun_at(h: float, mu: float, haze: float) -> Vector3:
	var r := 6360000.0 + h
	var edge := -sqrt(maxf(1.0 - pow(6360000.0 / r, 2.0), 0.0))
	return _trans(_optical(r, maxf(mu, edge + 0.0005), haze)) * smoothstep(edge - 0.01, edge + 0.01, mu)


func _radiance(dir: Vector3, sun: Vector3, haze: float) -> Vector3:
	var r0 := 6360020.0
	var len := -r0 * dir.y + sqrt(r0 * r0 * (dir.y * dir.y - 1.0) + 6460000.0 * 6460000.0)
	var c := dir.dot(sun)
	var pr := 3.0 / (16.0 * PI) * (1.0 + c * c)
	var g := 0.78
	var pm := 3.0 / (8.0 * PI) * ((1.0 - g * g) * (1.0 + c * c)) / ((2.0 + g * g) * pow(1.0 + g * g - 2.0 * g * c, 1.5))
	var depth := Vector3.ZERO
	var sum := Vector3.ZERO
	var last := 0.0
	for i in range(1, 13):
		var t := len * i * i / 144.0
		var dt := t - last
		var p := Vector3(0, r0, 0) + dir * (last + dt * 0.5)
		last = t
		# Vector3 is 32-bit, so take the height from the angle instead.
		var m := t - dt * 0.5
		var r := sqrt(r0 * r0 + m * m + 2.0 * r0 * m * dir.y)
		var h := r - 6360000.0
		var dens := Vector3(exp(-h / 8000.0), exp(-h / 1200.0) * haze, maxf(0.0, 1.0 - absf(h - 25000.0) / 15000.0))
		var mu_s := p.dot(sun) / r
		var view_t := _trans(depth + dens * dt * 0.5)
		depth += dens * dt
		var up := clampf(mu_s * 2.2 + 0.32, 0.0, 1.0)
		var ray := Vector3(5.802e-6, 13.558e-6, 33.1e-6) * dens.x
		var mie := Vector3.ONE * 3.996e-6 * dens.y
		sum += view_t * ((ray * pr + mie * pm) * _sun_at(h, mu_s, haze) + (ray + mie) * Vector3(0.028, 0.034, 0.040) * up * up * 1.9) * dt
	return sum * SUN_POWER


func _sample_air(sun: Vector3, haze: float) -> Dictionary:
	var side := Vector3(sun.x, 0, sun.z).normalized()
	var across := Vector3(-side.z, 0, side.x)
	var hz := Vector3.ZERO
	for d: Vector3 in [side, -side, across]:
		hz += _radiance((d + Vector3(0, 0.05, 0)).normalized(), sun, haze) / 3.0
	return {
		"sun": _sun_at(20.0, sun.y, haze) * SUN_POWER,
		"cloud_sun": _sun_at(1900.0, sun.y, haze) * SUN_POWER,
		"zenith": _radiance((-side * 0.5 + Vector3(0, 1, 0)).normalized(), sun, haze),
		"horizon": hz,
	}


# --- Render thread ----------------------------------------------------------

func _create() -> void:
	_rd = RenderingServer.get_rendering_device()
	for file: String in ["sky_lut", "sky_pano"]:
		var spirv := (load("res://world/sky/%s.glsl" % file) as RDShaderFile).get_spirv()
		if spirv.compile_error_compute != "":
			push_error(spirv.compile_error_compute)
		_res[file] = _rd.shader_create_from_spirv(spirv)
		_res[file + "_pipe"] = _rd.compute_pipeline_create(_res[file])
	var mip := (load("res://world/sky/mip2d.glsl") as RDShaderFile).get_spirv()
	_res.mip = _rd.shader_create_from_spirv(mip)
	_res.mip_pipe = _rd.compute_pipeline_create(_res.mip)
	_res.lut = _texture(LUT_SIZE, 1)
	_res.pano = _texture(PANO_SIZE, 7)
	var ss := RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.mip_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	ss.repeat_w = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	_res.sampler = _rd.sampler_create(ss)
	ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_res.sampler_lut = _rd.sampler_create(ss)
	_res.buffer = _rd.storage_buffer_create(144)
	var mips: Array[RID] = []
	for m in 7:
		mips.append(_rd.texture_create_shared_from_slice(RDTextureView.new(), _res.pano, 0, m))
	_res.mips = mips
	_res.lut_set = _rd.uniform_set_create([_image(0, _res.lut)], _res.sky_lut, 0)
	var shape := RenderingServer.texture_get_rd_texture((_sky_mat.get_shader_parameter("shape_tex") as Texture).get_rid())
	var detail := RenderingServer.texture_get_rd_texture(_cloud_detail.get_rid())
	var buf := RDUniform.new()
	buf.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	buf.binding = 4
	buf.add_id(_res.buffer)
	_res.pano_set = _rd.uniform_set_create([_image(0, mips[0]), _sampled(1, _res.lut, _res.sampler_lut),
		_sampled(2, shape, _res.sampler), _sampled(3, detail, _res.sampler), buf], _res.sky_pano, 0)
	var sets: Array[RID] = []
	for m in 6:
		sets.append(_rd.uniform_set_create([_image(0, mips[m]), _image(1, mips[m + 1])], _res.mip, 0))
	_res.mip_sets = sets
	_attach.call_deferred()


func _attach() -> void:
	_lut_tex.texture_rd_rid = _res.lut
	_pano_tex.texture_rd_rid = _res.pano
	_sky_mat.set_shader_parameter("lut", _lut_tex)
	_sky_mat.set_shader_parameter("pano", _pano_tex)
	RenderingServer.global_shader_parameter_set("sea_pano", _pano_tex)
	_ready_gpu = true
	_row = -1


func _texture(size: Vector2i, mips: int) -> RID:
	var f := RDTextureFormat.new()
	f.width = size.x
	f.height = size.y
	f.mipmaps = mips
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


func _run(new_lut: bool, sun: Vector4, params: PackedFloat32Array, row: int, rows: int) -> void:
	if _res.is_empty():
		return
	_rd.buffer_update(_res.buffer, 0, 144, params.to_byte_array())
	if new_lut:
		_dispatch(_res.sky_lut_pipe, _res.lut_set, PackedFloat32Array([sun.x, sun.y, sun.z, 0.0, sun.w, 0.0, 0.0, 0.0]).to_byte_array(), LUT_SIZE)
	_dispatch(_res.sky_pano_pipe, _res.pano_set, PackedFloat32Array([row, _mirror_steps, 0, 0]).to_byte_array(), Vector2i(PANO_SIZE.x, rows))
	if row + rows >= PANO_SIZE.y:
		for m in 6:
			_dispatch(_res.mip_pipe, _res.mip_sets[m], PackedByteArray(), PANO_SIZE / (1 << (m + 1)))


## Each step is its own list, so it waits for the one before.
func _dispatch(pipe: RID, uniforms: RID, push: PackedByteArray, size: Vector2i) -> void:
	var list := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, pipe)
	_rd.compute_list_bind_uniform_set(list, uniforms, 0)
	if not push.is_empty():
		_rd.compute_list_set_push_constant(list, push, push.size())
	_rd.compute_list_dispatch(list, maxi(size.x / 8, 1), maxi(size.y / 8, 1), 1)
	_rd.compute_list_end()


func _destroy() -> void:
	for m: RID in _res.mips:
		_rd.free_rid(m)
	for key: String in ["lut", "pano", "buffer", "sampler", "sampler_lut", "sky_lut", "sky_pano", "mip"]:
		_rd.free_rid(_res[key])
	_res = {}


func _exit_tree() -> void:
	if _clouds:
		_clouds.free_all()
		_clouds = null
	if _ready_gpu:
		_ready_gpu = false
		_lut_tex.texture_rd_rid = RID()
		_pano_tex.texture_rd_rid = RID()
		RenderingServer.call_on_render_thread(_destroy)
