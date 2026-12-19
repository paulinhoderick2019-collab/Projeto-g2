extends Node
## Autoload "G": dados globais, itens, materiais, áudio, tema de UI, salvamento.

const TEXD := "res://assets/textures/"
const SAVE_PATH := "user://sampa_zero_save.json"
const ACCENT := Color("e8892b")
const ACCENT2 := Color("c9422f")
const BG := Color(0.06, 0.065, 0.07, 0.92)
const ALIAS := {
	"int_wall": ["reboco", Color(0.46, 0.43, 0.40)],
	"int_wall2": ["concreto", Color(0.40, 0.42, 0.40)],
	"int_floor": ["piso", Color(0.42, 0.42, 0.42)],
	"int_ceil": ["concreto2", Color(0.36, 0.36, 0.36)],
	"roof": ["concreto", Color(0.62, 0.6, 0.57)],
	"telha": ["ferrugem", Color(1.0, 0.62, 0.45)],
}

var tiles := {}
var snd_meta := {}
var I := {}                 # definições de item
var save := {}
var cfg := {"sens": 1.0, "quality": 1, "volume": 1.0, "inv_y": false, "left": false, "name": "Sobrevivente", "fov": 75, "hud": 1.0, "autofire": true}
var theme: Theme
var font_b: FontFile
var font_r: FontFile
var rng := RandomNumberGenerator.new()
var is_mobile := false
var test_mode := ""

var _mats := {}
var _snd := {}
var _tex := {}
var _p2: Array[AudioStreamPlayer] = []
var _p3: Array[AudioStreamPlayer3D] = []
var _i2 := 0
var _i3 := 0
var reverb: AudioEffectReverb

func _ready() -> void:
	rng.randomize()
	is_mobile = OS.has_feature("mobile") or OS.has_feature("android")
	process_mode = Node.PROCESS_MODE_ALWAYS
	tiles = _json("res://assets/textures/manifest.json")
	snd_meta = _json("res://assets/audio/manifest.json")
	_make_buses()
	for i in 14:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_p2.append(p)
	for i in 28:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "SFX"
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
		add_child(p3)
		_p3.append(p3)
	_defs()
	load_game()
	_theme()
	var a := OS.get_cmdline_user_args()
	for s in a:
		if s.begins_with("--test="):
			test_mode = s.substr(7)
	apply_audio()

func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var j = JSON.parse_string(f.get_as_text())
	return j if j is Dictionary else {}

# ───────────────────────────── áudio ─────────────────────────────
func _make_buses() -> void:
	for n in ["SFX", "Amb", "Mus", "UI"]:
		if AudioServer.get_bus_index(n) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, n)
			AudioServer.set_bus_send(idx, "Master")
	var sfx := AudioServer.get_bus_index("SFX")
	reverb = AudioEffectReverb.new()
	reverb.room_size = 0.55
	reverb.damping = 0.55
	reverb.wet = 0.16
	reverb.dry = 1.0
	reverb.spread = 0.8
	AudioServer.add_bus_effect(sfx, reverb)
	var comp := AudioEffectCompressor.new()
	comp.threshold = -12.0
	comp.ratio = 3.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Master"), comp)
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Master"), AudioEffectLimiter.new())

func apply_audio() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), linear_to_db(clampf(cfg.volume, 0.0, 1.5)))

func set_indoor(v: bool) -> void:
	if reverb:
		reverb.room_size = 0.25 if v else 0.6
		reverb.wet = 0.22 if v else 0.15
	var amb := AudioServer.get_bus_index("Amb")
	AudioServer.set_bus_effect_enabled(amb, 0, false) if AudioServer.get_bus_effect_count(amb) > 0 else null

func stream(n: String) -> AudioStream:
	if _snd.has(n):
		return _snd[n]
	var s = load("res://assets/audio/%s.ogg" % n)
	if s == null:
		return null
	if snd_meta.get(n, {}).get("loop", false) and s is AudioStreamOggVorbis:
		s.loop = true
	_snd[n] = s
	return s

func play(n: String, vol := 0.0, pitch := 1.0, bus := "SFX") -> AudioStreamPlayer:
	var s := stream(n)
	if s == null:
		return null
	var p := _p2[_i2]
	_i2 = (_i2 + 1) % _p2.size()
	p.stream = s
	p.volume_db = vol
	p.pitch_scale = pitch
	p.bus = bus
	p.play()
	return p

func ui(n := "ui_click") -> void:
	play(n, -4.0, 1.0, "UI")

func play3(n: String, pos: Vector3, vol := 0.0, pitch := 1.0, maxd := 80.0, unit := 6.0) -> AudioStreamPlayer3D:
	var s := stream(n)
	if s == null:
		return null
	var p := _p3[_i3]
	_i3 = (_i3 + 1) % _p3.size()
	p.stream = s
	p.global_position = pos
	p.volume_db = vol
	p.pitch_scale = pitch
	p.max_distance = maxd
	p.unit_size = unit
	p.play()
	return p

func pick(base: String, n: int) -> String:
	return "%s_%d" % [base, rng.randi_range(1, n)]

# ───────────────────────────── materiais ─────────────────────────────
func tex(path: String) -> Texture2D:
	if _tex.has(path):
		return _tex[path]
	var t = load(path)
	_tex[path] = t
	return t

func mat(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	var bkey: String = key
	if ALIAS.has(key):
		bkey = ALIAS[key][0]
		m.albedo_color = ALIAS[key][1]
	var base := TEXD + bkey
	if ResourceLoader.exists(base + "_a.jpg"):
		m.albedo_texture = tex(base + "_a.jpg")
		if ResourceLoader.exists(base + "_n.jpg"):
			m.normal_enabled = true
			m.normal_texture = tex(base + "_n.jpg")
		if ResourceLoader.exists(base + "_r.jpg"):
			m.roughness_texture = tex(base + "_r.jpg")
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		if ResourceLoader.exists(base + "_ao.jpg"):
			m.ao_enabled = true
			m.ao_texture = tex(base + "_ao.jpg")
			m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			m.ao_light_affect = 0.5
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 1.0
	match key:
		"asfalto":
			m.roughness = 0.78
			m.metallic_specular = 0.7
		"calcada", "piso":
			m.roughness = 0.9
		"zinco":
			m.metallic = 0.55
			m.roughness = 0.8
		"ferrugem":
			m.metallic = 0.45
			m.roughness = 0.9
		"fac_vidro":
			m.roughness = 0.45
			m.metallic_specular = 0.8
	_mats[key] = m
	return m

func solid(c: Color, rough := 0.8, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var key := "s%s_%s_%s_%s" % [c.to_html(true), rough, metal, emit]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.vertex_color_use_as_albedo = true
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	if c.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m

func decal_mat(name: String) -> StandardMaterial3D:
	var key := "d" + name
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex("res://assets/decals/%s.png" % name)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	m.roughness = 0.9
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_BACK
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[key] = m
	return m

func alpha_mat(path: String, tint := Color.WHITE, double := true, scissor := 0.45) -> StandardMaterial3D:
	var key := "a" + path + tint.to_html() + str(double)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(path)
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = scissor
	m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	m.cull_mode = BaseMaterial3D.CULL_DISABLED if double else BaseMaterial3D.CULL_BACK
	m.roughness = 0.85
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	m.backlight_enabled = false
	_mats[key] = m
	return m



# ───────────────────────────── chão destruído (shader) ─────────────────────────────
var _ground_mats := {}

func ground_mat(road: bool) -> ShaderMaterial:
	var key := "road" if road else "walk"
	if _ground_mats.has(key):
		return _ground_mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/ground.gdshader")
	var base := "res://assets/textures/%s" % ("asf" if road else "cal")
	m.set_shader_parameter("is_road", road)
	m.set_shader_parameter("alb", tex(base + "_a.jpg"))
	m.set_shader_parameter("nrm", tex(base + "_n.jpg"))
	m.set_shader_parameter("rgh", tex(base + "_r.jpg"))
	m.set_shader_parameter("hgt", tex(base + "_h.jpg"))
	m.set_shader_parameter("moss_a", tex("res://assets/textures/mato_a.jpg"))
	m.set_shader_parameter("moss_n", tex("res://assets/textures/mato_n.jpg"))
	m.set_shader_parameter("dirt_a", tex("res://assets/textures/terra_a.jpg"))
	m.set_shader_parameter("macro", tex("res://assets/textures/macro.png"))
	m.set_shader_parameter("tile", 8.0)
	m.set_shader_parameter("minh_z", -208.0 + 2 * 83.2)
	_ground_mats[key] = m
	return m

func set_wet(v: float) -> void:
	for k in _ground_mats:
		_ground_mats[k].set_shader_parameter("wet", v)

# ───────────────────────────── kit (Blender → GLB) ─────────────────────────────
var _kit := {}

func kit_mat(name: String) -> Material:
	var key := "kit:" + name
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D
	match name:
		"veg_leaf", "veg_blade":
			m = StandardMaterial3D.new()
			m.albedo_texture = tex("res://assets/veg/folha_a.jpg") if name == "veg_leaf" else null
			m.vertex_color_use_as_albedo = true
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.62
			m.metallic_specular = 0.35
			m.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
			m.backlight_enabled = true
			m.backlight = Color(0.30, 0.38, 0.12)
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		"veg_twig":
			m = StandardMaterial3D.new()
			m.albedo_texture = tex("res://assets/veg/ramo_a.png")
			# Depth pre-pass + blend: scissor/A2C/hash renderizavam PRETO depois do aquecimento dos pipelines (lavapipe)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			m.vertex_color_use_as_albedo = true
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.6
			m.metallic_specular = 0.3
			m.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
			m.backlight_enabled = true
			m.backlight = Color(0.32, 0.40, 0.12)
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		"win_frame":
			m = StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.6
			m.metallic = 0.05
			m.albedo_texture = tex("res://assets/textures/par_cinza_a.jpg")
			m.normal_enabled = true
			m.normal_texture = tex("res://assets/textures/par_cinza_n.jpg")
			m.uv1_scale = Vector3(0.6, 0.6, 1)
		"win_glass":
			m = StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.07
			m.metallic = 0.0
			m.metallic_specular = 1.0
			m.albedo_color = Color(1, 1, 1)
			m.clearcoat_enabled = true
			m.clearcoat = 0.6
			m.clearcoat_roughness = 0.15
		"win_dark":
			m = StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.albedo_color = Color(1, 1, 1)
			m.roughness = 1.0
			m.metallic_specular = 0.0
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"win_conc":
			m = mat("concreto").duplicate()
			m.vertex_color_use_as_albedo = true
		"win_metal":
			m = mat("ferrugem").duplicate()
			m.vertex_color_use_as_albedo = true
		"win_wood":
			m = StandardMaterial3D.new()
			m.albedo_texture = tex("res://assets/veg/madeira_a.jpg")
			m.normal_enabled = true
			m.normal_texture = tex("res://assets/veg/madeira_n.jpg")
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.9
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		"win_cloth":
			m = StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.roughness = 1.0
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"ac_body":
			m = StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.5
			m.metallic = 0.25
			m.albedo_texture = tex("res://assets/textures/par_cinza_a.jpg")
			m.uv1_scale = Vector3(0.5, 0.5, 1)
		"rub_conc":
			m = mat("concreto").duplicate()
			m.vertex_color_use_as_albedo = true
			m.uv1_scale = Vector3(1, 1, 1)
		"rub_brick":
			m = mat("tijolo").duplicate()
			m.vertex_color_use_as_albedo = true
		"rub_rebar":
			m = mat("ferrugem").duplicate()
			m.vertex_color_use_as_albedo = true
		"road_chunk":
			m = StandardMaterial3D.new()
			m.albedo_texture = tex("res://assets/textures/asf_a.jpg")
			m.normal_enabled = true
			m.normal_texture = tex("res://assets/textures/asf_n.jpg")
			m.normal_scale = 0.8
			m.roughness = 0.75
			m.vertex_color_use_as_albedo = true
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		"rub_soil":
			m = StandardMaterial3D.new()
			m.albedo_texture = tex("res://assets/textures/terra_a.jpg")
			m.vertex_color_use_as_albedo = true
			m.roughness = 1.0
			m.albedo_color = Color(0.55, 0.5, 0.45)
		"rub_rubber":
			m = StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.85
			m.metallic_specular = 0.3
		"rub_bag":
			m = StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.35
			m.metallic_specular = 0.7
			m.clearcoat_enabled = true
			m.clearcoat = 0.4
		"rub_card":
			m = StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.95
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"rub_cone":
			m = StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.6
		"veg_bark", "veg_palmtrunk":
			m = StandardMaterial3D.new()
			m.albedo_texture = tex("res://assets/veg/casca_a.jpg")
			m.normal_enabled = true
			m.normal_texture = tex("res://assets/veg/casca_n.jpg")
			m.normal_scale = 1.3
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.95
			m.uv1_scale = Vector3(2, 2, 1) if name == "veg_bark" else Vector3(1.5, 2.5, 1)
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_:
			if name.begins_with("#"):
				m = solid(Color(name), 0.85)
			else:
				m = mat(name)
	_mats[key] = m
	return m

## Carrega malha do kit e troca os materiais pelos do jogo (pelo nome do material do GLB).
func kit_mesh(name: String) -> ArrayMesh:
	if _kit.has(name):
		return _kit[name]
	var ps: PackedScene = load("res://assets/kit/%s.glb" % name)
	var root := ps.instantiate()
	var out := ArrayMesh.new()
	var stack: Array = [root]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D and n.mesh != null:
			var src: Mesh = n.mesh
			var xf: Transform3D = n.transform
			for si in src.get_surface_count():
				var arr := src.surface_get_arrays(si)
				if xf != Transform3D.IDENTITY:
					var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
					for i in v.size():
						v[i] = xf * v[i]
					arr[Mesh.ARRAY_VERTEX] = v
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				var mt := src.surface_get_material(si)
				var mn := mt.resource_name if mt else ""
				out.surface_set_material(out.get_surface_count() - 1, kit_mat(mn))
	root.queue_free()
	_kit[name] = out
	return out

# ───────────────────────────── qualidade ─────────────────────────────
func apply_quality(vp: Viewport, sun: DirectionalLight3D = null) -> void:
	var q: int = cfg.quality
	match q:
		0:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = 0.66
			vp.msaa_3d = Viewport.MSAA_DISABLED
		1:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = 0.82
			vp.msaa_3d = Viewport.MSAA_2X
		_:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_4X
	vp.use_debanding = true
	if sun:
		sun.directional_shadow_max_distance = [55.0, 90.0, 130.0][clampi(q, 0, 2)]
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q < 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][clampi(q, 0, 2)], true)

func mob_budget() -> int:
	return [26, 40, 60][clampi(cfg.quality, 0, 2)]

# ───────────────────────────── itens ─────────────────────────────
func _d(id: String, nm: String, cat: String, price: int, stack: int, extra := {}) -> void:
	var d := {"id": id, "name": nm, "cat": cat, "price": price, "stack": stack, "desc": ""}
	d.merge(extra, true)
	I[id] = d

func _defs() -> void:
	# armas corpo a corpo
	_d("faca", "Faca Tática", "weapon", 60, 1, {"type": "melee", "dmg": 38, "rof": 0.5, "range": 1.8, "model": "facao", "mscale": 0.62, "desc": "Silenciosa. Boa contra infectados isolados."})
	_d("facao", "Facão", "weapon", 160, 1, {"type": "melee", "dmg": 70, "rof": 0.85, "range": 2.1, "model": "facao", "desc": "Pesado. Acerta forte, recupera devagar."})
	_d("katana", "Katana", "weapon", 2400, 1, {"type": "melee", "dmg": 105, "rof": 0.62, "range": 2.5, "model": "katana", "desc": "Lâmina de aço dobrado. Corta o que aparecer."})
	# armas de fogo
	_d("pistola_9", "Pistola 9mm", "weapon", 420, 1, {"type": "pistol", "ammo": "ammo_9", "mag": 15, "dmg": 25, "rof": 0.16, "spread": 1.1, "recoil": 1.3, "reload": 1.7, "snd": "gun_pistol", "pitch": 1.0, "model": "pistola", "auto": false, "noise": 55.0, "desc": "Confiável e silenciosa o bastante para começar."})
	_d("pistola_45", "Pistola .45", "weapon", 680, 1, {"type": "pistol", "ammo": "ammo_45", "mag": 8, "dmg": 38, "rof": 0.23, "spread": 1.0, "recoil": 2.3, "reload": 1.8, "snd": "gun_pistol", "pitch": 0.82, "model": "pistola", "mscale": 1.06, "auto": false, "noise": 62.0, "desc": "Dano alto por tiro, poucos tiros por pente."})
	_d("rifle_556", "Fuzil 5.56", "weapon", 1900, 1, {"type": "rifle", "ammo": "ammo_556", "mag": 30, "dmg": 31, "rof": 0.1, "spread": 1.5, "recoil": 1.15, "reload": 2.5, "snd": "gun_rifle", "pitch": 1.0, "model": "fuzil", "auto": true, "noise": 85.0, "desc": "Automático, estável. A arma ideal para a cidade."})
	_d("rifle_762", "Fuzil 7.62", "weapon", 2900, 1, {"type": "rifle", "ammo": "ammo_762", "mag": 20, "dmg": 50, "rof": 0.15, "spread": 1.7, "recoil": 2.1, "reload": 2.8, "snd": "gun_rifle", "pitch": 0.78, "model": "fuzil", "auto": true, "noise": 95.0, "desc": "Derruba infectados de um ou dois tiros. Coice forte."})
	_d("rifle_caca", "Rifle de Caça c/ Luneta", "weapon", 3400, 1, {"type": "rifle", "ammo": "ammo_762", "mag": 8, "dmg": 92, "rof": 0.36, "spread": 0.55, "recoil": 2.9, "reload": 3.0, "snd": "gun_rifle", "pitch": 0.7, "model": "rifle_caca", "auto": false, "noise": 92.0, "zoom": 3.2, "desc": "Semiautomático com luneta. Um tiro na cabeça resolve."})
	_d("granada", "Granada", "throw", 240, 4, {"dmg": 160, "radius": 7.5, "desc": "Fragmentação. Atrai tudo em volta."})
	# munição
	_d("ammo_9", "Munição 9mm", "ammo", 4, 60, {"desc": "Para pistolas 9mm."})
	_d("ammo_45", "Munição .45", "ammo", 6, 40, {"desc": "Para pistolas .45."})
	_d("ammo_556", "Munição 5.56", "ammo", 7, 60, {"desc": "Para fuzis 5.56."})
	_d("ammo_762", "Munição 7.62", "ammo", 10, 40, {"desc": "Para fuzis 7.62."})
	# médicos
	_d("bandagem", "Bandagem", "med", 40, 5, {"heal": 10, "bleed": true, "time": 2.0, "snd": "bandage", "desc": "Estanca sangramento."})
	_d("analgesico", "Analgésico", "med", 70, 4, {"hot": 30, "time": 1.0, "snd": "pills", "desc": "Recupera vida aos poucos."})
	_d("adrenalina", "Adrenalina", "med", 180, 3, {"heal": 25, "boost": 12.0, "time": 1.0, "snd": "syringe", "desc": "Cura um pouco e acelera por 12 s."})
	_d("antibiotico", "Antibiótico", "med", 130, 3, {"cure": true, "time": 1.2, "snd": "pills", "desc": "Trata a infecção dos mordidos."})
	_d("kit_medico", "Kit Médico", "med", 320, 1, {"heal": 70, "bleed": true, "cure": true, "time": 4.0, "snd": "bandage", "desc": "Cura quase tudo."})
	# comida
	_d("enlatado", "Feijoada em Lata", "food", 25, 3, {"heal": 12, "time": 2.2, "snd": "eat", "desc": "Gordurosa. Mas vale."})
	_d("agua", "Água Mineral", "food", 15, 4, {"heal": 5, "stam": 40, "time": 1.4, "snd": "drink", "desc": "Recupera fôlego."})
	_d("barra", "Barra de Cereal", "food", 12, 5, {"heal": 6, "time": 1.2, "snd": "eat", "desc": ""})
	# equipamento
	_d("colete_leve", "Colete Leve", "armor", 520, 1, {"armor": 0.3, "dur": 80, "desc": "Absorve 30% do dano."})
	_d("colete_pesado", "Colete Balístico", "armor", 1500, 1, {"armor": 0.5, "dur": 120, "desc": "Absorve 50% do dano. Pesado."})
	_d("mochila", "Mochila Tática", "pack", 650, 1, {"slots": 8, "desc": "+8 espaços."})
	_d("sinalizador", "Sinalizador", "tool", 55, 3, {"time": 0.8, "desc": "Ilumina por 60 s. Atrai atenção."})
	# valores
	_d("relogio", "Relógio Suíço", "loot", 450, 1)
	_d("joia", "Joias", "loot", 720, 1)
	_d("celular", "Celular", "loot", 180, 1)
	_d("notebook", "Notebook", "loot", 540, 1)
	_d("radio", "Rádio HT", "loot", 260, 1)
	_d("bateria", "Bateria de Carro", "loot", 230, 1)
	_d("cobre", "Fios de Cobre", "loot", 90, 3)
	_d("pendrive", "Pendrive Criptografado", "loot", 950, 1)
	_d("pinga", "Cachaça Envelhecida", "loot", 260, 1)
	_d("ouro", "Barra de Ouro", "loot", 2600, 1)
	_d("placa", "Placa de Vídeo", "loot", 640, 1)
	_d("maco", "Maço de Dinheiro", "loot", 300, 1)

func item(id: String) -> Dictionary:
	return I.get(id, {"id": id, "name": id, "cat": "loot", "price": 1, "stack": 1})

func mk(id: String, n := 1) -> Dictionary:
	var d := {"id": id, "n": n}
	var def := item(id)
	if def.get("type", "") in ["pistol", "rifle"]:
		d["mag"] = 0
	if def.cat == "armor":
		d["dur"] = def.dur
	return d

func cat_color(cat: String) -> Color:
	match cat:
		"weapon", "throw": return Color("c9422f")
		"ammo": return Color("c8a24a")
		"med": return Color("3aa86b")
		"food": return Color("7aa33a")
		"armor", "pack": return Color("4a7fb0")
		"tool": return Color("d07a2a")
		_: return Color("8a7fb5")

# ───────────────────────────── salvamento ─────────────────────────────
func new_save() -> void:
	save = {"money": 2500, "stash": [mk("pistola_9"), mk("ammo_9", 45), mk("bandagem", 3), mk("enlatado", 2), mk("agua", 2), mk("faca")], "kit": [], "raids": 0, "extracts": 0, "deaths": 0, "kills": 0, "best": 0}

func load_game() -> void:
	new_save()
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f:
		var j = JSON.parse_string(f.get_as_text())
		if j is Dictionary:
			if j.has("save"):
				save.merge(j.save, true)
			if j.has("cfg"):
				cfg.merge(j.cfg, true)
	# JSON transforma int em float
	for k in ["stash", "kit"]:
		for it in save[k]:
			it["n"] = int(it.get("n", 1))
			if it.has("mag"):
				it["mag"] = int(it.mag)
	save.money = int(save.money)

func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"save": save, "cfg": cfg}))

# itens: ordenar/mesclar pilhas
func add_to(list: Array, id: String, n: int, extra := {}) -> int:
	var def := item(id)
	var left := n
	var st: int = def.stack
	if st > 1:
		for it in list:
			if it.id == id and it.n < st:
				var t: int = mini(st - it.n, left)
				it.n += t
				left -= t
				if left <= 0:
					return 0
	while left > 0:
		var t2: int = mini(st, left)
		var d := mk(id, t2)
		d.merge(extra, true)
		list.append(d)
		left -= t2
	return 0

func count_of(list: Array, id: String) -> int:
	var c := 0
	for it in list:
		if it.id == id:
			c += it.n
	return c

func take_from(list: Array, id: String, n: int) -> int:
	var need := n
	var i := list.size() - 1
	while i >= 0 and need > 0:
		if list[i].id == id:
			var t: int = mini(list[i].n, need)
			list[i].n -= t
			need -= t
			if list[i].n <= 0:
				list.remove_at(i)
		i -= 1
	return n - need

# ───────────────────────────── tema de UI ─────────────────────────────
func sb(col: Color, border := Color(0, 0, 0, 0), bw := 0, r := 6, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	return s

func _theme() -> void:
	font_b = FontFile.new()
	font_b.data = FileAccess.get_file_as_bytes("res://assets/ui/font_b.ttf")
	font_r = FontFile.new()
	font_r.data = FileAccess.get_file_as_bytes("res://assets/ui/font.ttf")
	theme = Theme.new()
	theme.default_font = font_r
	theme.default_font_size = 22
	theme.set_font("font", "Button", font_b)
	theme.set_font_size("font_size", "Button", 24)
	theme.set_stylebox("normal", "Button", sb(Color(0.13, 0.14, 0.15, 0.95), Color(1, 1, 1, 0.12), 1, 5, 16))
	theme.set_stylebox("hover", "Button", sb(Color(0.2, 0.19, 0.17, 0.97), ACCENT, 1, 5, 16))
	theme.set_stylebox("pressed", "Button", sb(ACCENT.darkened(0.25), ACCENT, 1, 5, 16))
	theme.set_stylebox("disabled", "Button", sb(Color(0.1, 0.1, 0.1, 0.6), Color(1, 1, 1, 0.05), 1, 5, 16))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Button", Color(0.92, 0.9, 0.86))
	theme.set_color("font_disabled_color", "Button", Color(0.5, 0.5, 0.5))
	theme.set_color("font_pressed_color", "Button", Color.WHITE)
	theme.set_stylebox("panel", "PanelContainer", sb(BG, Color(1, 1, 1, 0.1), 1, 8, 14))
	theme.set_stylebox("panel", "Panel", sb(BG, Color(1, 1, 1, 0.1), 1, 8, 14))
	theme.set_color("font_color", "Label", Color(0.93, 0.92, 0.9))
	theme.set_font_size("font_size", "Label", 22)
	theme.set_stylebox("normal", "LineEdit", sb(Color(0, 0, 0, 0.6), Color(1, 1, 1, 0.2), 1, 4, 12))
	theme.set_font_size("font_size", "LineEdit", 24)
	theme.set_stylebox("fill", "ProgressBar", sb(ACCENT, Color(0, 0, 0, 0), 0, 3, 0))
	theme.set_stylebox("background", "ProgressBar", sb(Color(0, 0, 0, 0.6), Color(1, 1, 1, 0.15), 1, 3, 0))
	theme.set_stylebox("grabber_area", "HSlider", sb(ACCENT, Color(0, 0, 0, 0), 0, 3, 0))
	theme.set_stylebox("grabber_area_highlight", "HSlider", sb(ACCENT, Color(0, 0, 0, 0), 0, 3, 0))
	theme.set_stylebox("slider", "HSlider", sb(Color(0, 0, 0, 0.6), Color(1, 1, 1, 0.2), 1, 3, 0))
	theme.set_constant("separation", "VBoxContainer", 8)
	theme.set_constant("separation", "HBoxContainer", 8)
	theme.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())

func label(text: String, size := 22, col := Color(0.93, 0.92, 0.9), bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_font_override("font", font_b)
	return l

func button(text: String, cb: Callable, size := 24, minw := 0.0, minh := 64.0) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(minw, minh)
	b.pressed.connect(func():
		ui("ui_click")
		cb.call())
	return b

func money_str(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "." + out
	return "R$ " + ("-" if v < 0 else "") + out

func fmt_time(sec: float) -> String:
	var s := int(maxf(sec, 0.0))
	return "%02d:%02d" % [s / 60, s % 60]
