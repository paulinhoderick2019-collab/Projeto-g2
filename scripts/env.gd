class_name Env
extends Node3D
## Céu HDRI, sol, neblina, tonemap, chuva e relâmpagos.

var we: WorldEnvironment
var env: Environment
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var sky_mat: PanoramaSkyMaterial
var rain: GPUParticles3D
var mist: GPUParticles3D
var follow: Node3D
var mode := "dusk"
var raining := true
var sun_dir := Vector3(-0.785, 0.2266, -0.5766)
var sun_col := Color(1.0, 0.64, 0.38)
var _flash := 0.0
var _next_flash := 14.0
var _thunder_t := -1.0
var base_sun_energy := 2.4
var base_amb := 1.0
var wet := 1.0

func setup(m: String, rain_on: bool) -> void:
	mode = m
	raining = rain_on
	var js := G._json("res://assets/sky/sun.json")
	if js.has("sun_dir"):
		sun_dir = Vector3(js.sun_dir[0], js.sun_dir[1], js.sun_dir[2]).normalized()
		var rgb: Array = js.sun_rgb
		var mx := maxf(rgb[0], maxf(rgb[1], rgb[2]))
		sun_col = Color(rgb[0] / mx, rgb[1] / mx, rgb[2] / mx)
	sky_mat = PanoramaSkyMaterial.new()
	sky_mat.panorama = load("res://assets/sky/sky.hdr")
	sky_mat.filter = true
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_white = 5.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.88
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.6
	we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.directional_shadow_blend_splits = true
	sun.shadow_normal_bias = 1.2
	sun.shadow_bias = 0.04
	sun.light_angular_distance = 0.6
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.shadow_enabled = false
	add_child(moon)
	match mode:
		"night":
			base_sun_energy = 0.0
			base_amb = 0.22
			env.background_energy_multiplier = 0.03
			env.ambient_light_energy = 0.30
			env.ambient_light_color = Color(0.4, 0.5, 0.75)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.fog_light_color = Color(0.03, 0.04, 0.06)
			env.fog_density = 0.012
			env.fog_sky_affect = 1.0
			env.tonemap_exposure = 1.1
			env.adjustment_saturation = 0.75
			sun.visible = false
			moon.light_color = Color(0.55, 0.65, 0.95)
			moon.light_energy = 0.4
			moon.basis = Basis.looking_at(Vector3(0.4, -0.75, -0.5).normalized(), Vector3.UP)
			moon.shadow_enabled = true
			moon.light_angular_distance = 0.2
			base_sun_energy = 0.4
		"dawn":
			base_sun_energy = 1.1
			env.background_energy_multiplier = 0.8
			env.ambient_light_energy = 0.8
			env.fog_light_color = Color(0.55, 0.62, 0.72)
			env.fog_density = 0.011
			env.fog_aerial_perspective = 0.2
			sun.light_color = Color(0.85, 0.82, 0.9)
			sun.basis = Basis.looking_at(-Vector3(0.5, 0.28, 0.6).normalized(), Vector3.UP)
		_:
			sun.light_color = sun_col
			sun.light_energy = base_sun_energy
			sun.basis = Basis.looking_at(-sun_dir, Vector3.UP)
			env.fog_light_color = Color(0.62, 0.5, 0.42)
			env.fog_density = 0.0065
			env.fog_aerial_perspective = 0.35
			env.ambient_light_energy = 1.0
			env.background_energy_multiplier = 1.0
			moon.visible = false
	if mode != "night":
		sun.light_energy = base_sun_energy
		moon.visible = false
	else:
		sun.visible = false
	if raining:
		env.fog_density *= 1.35
		_make_rain()

func _make_rain() -> void:
	rain = GPUParticles3D.new()
	rain.amount = 2200 if G.cfg.quality > 0 else 1200
	rain.lifetime = 0.9
	rain.preprocess = 1.0
	rain.visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 40, 60))
	rain.local_coords = false
	rain.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24, 0.5, 24)
	pm.direction = Vector3(0.14, -1.0, 0.06)
	pm.spread = 2.0
	pm.initial_velocity_min = 24.0
	pm.initial_velocity_max = 30.0
	pm.gravity = Vector3(0, -6, 0)
	pm.particle_flag_align_y = true
	rain.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.014, 0.55)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.8, 0.85, 0.92, 0.3)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	q.material = m
	rain.draw_pass_1 = q
	rain.position = Vector3(0, 14, 0)
	add_child(rain)
	# névoa de chuva próxima ao chão
	mist = GPUParticles3D.new()
	mist.amount = 90
	mist.lifetime = 4.0
	mist.preprocess = 4.0
	mist.visibility_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 8, 80))
	mist.local_coords = false
	var mp := ParticleProcessMaterial.new()
	mp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mp.emission_box_extents = Vector3(30, 0.3, 30)
	mp.direction = Vector3(1, 0, 0.3)
	mp.initial_velocity_min = 0.5
	mp.initial_velocity_max = 1.5
	mp.gravity = Vector3.ZERO
	mp.scale_min = 6.0
	mp.scale_max = 12.0
	var mq := QuadMesh.new()
	mq.size = Vector2(1, 1)
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.albedo_texture = G.tex("res://assets/decals/smoke.png")
	mm.albedo_color = Color(0.7, 0.66, 0.62, 0.07) if mode != "night" else Color(0.2, 0.22, 0.28, 0.08)
	mm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mm.billboard_keep_scale = true
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mm.proximity_fade_enabled = false
	mm.proximity_fade_distance = 2.0
	mq.material = mm
	mist.process_material = mp
	mist.draw_pass_1 = mq
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.position = Vector3(0, 1.2, 0)
	add_child(mist)

func _process(delta: float) -> void:
	if follow and is_instance_valid(follow):
		var p := follow.global_position
		if rain:
			rain.global_position = p + Vector3(0, 14, 0)
		if mist:
			mist.global_position = Vector3(p.x, maxf(p.y, 0.0) + 1.2, p.z)
	# relâmpagos
	if raining and mode != "dawn" or raining:
		_next_flash -= delta
		if _next_flash <= 0.0:
			_next_flash = randf_range(18.0, 50.0)
			lightning()
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 2.2, 0.0)
		var f := _flash
		var k := f * f * (0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.05))
		var add := k * (3.0 if mode != "night" else 5.0)
		if mode == "night":
			moon.light_energy = base_sun_energy + add
		else:
			sun.light_energy = base_sun_energy + add * 0.5
		env.ambient_light_energy = (base_amb if mode == "night" else 1.0) + k * 1.2
	if _thunder_t > 0.0:
		_thunder_t -= delta
		if _thunder_t <= 0.0:
			G.play("thunder_%d" % randi_range(1, 3), -2.0, randf_range(0.9, 1.05), "Amb")

func lightning() -> void:
	_flash = 1.0
	_thunder_t = randf_range(0.5, 3.5)

func set_indoor_dim(f: float) -> void:
	pass
