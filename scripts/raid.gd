class_name Raid
extends Node3D
# Controlador da incursão: mundo, jogador, infectados, loot, tiros, granadas e extração.
# Solo = servidor local. Em rede, o anfitrião simula tudo (net.gd cuida dos RPCs).

signal progress(f: float, text: String)
signal finished(extracted: bool)

const RAID_TIME := 1500.0
const EXTRACT_TIME := 8.0
const SPAWN_MIN := 42.0
const SPAWN_MAX := 108.0
const DESPAWN := 140.0

var seed_v := 1
var city: City
var env: Env
var player: Player
var hud: Hud
var zombies := {}
var _zid := 1
var time_left := RAID_TIME
var raid_t := 0.0
var zone_name := ""
var interact_target := {}
var extract_progress := 0.0
var search_t := 0.0
var search_total := 1.0
var search_id := -1
var open_cid := -1
var cont_items := {}
var cont_by_id := {}
var dyn := {}
var _dyn_id := 1000000
var spawn_block := {}
var spawn_live := {}
var stats := {"kills": 0, "time": 0.0, "items": 0, "value": 0, "cause": ""}
var started := false
var ended := false
var pvp := true
var net: Node = null            # Net (quando multiplayer)
var mode := "dusk"

var _spawn_t := 0.0
var _int_t := 0.0
var _slow_t := 0.0
var _noise_ext_t := 0.0
var _holes: Array[MeshInstance3D] = []
var _hole_i := 0
var _bursts := {}
var _burst_i := {}
var _tracer_mat: StandardMaterial3D
var _beacons: Array = []
var _amb: Array[AudioStreamPlayer] = []
var _zbudget := 40
var _t_lod := 0.0

# ───────────────────────────── início ─────────────────────────────
func start(opts: Dictionary) -> void:
	seed_v = int(opts.get("seed", randi() % 90000 + 1))
	mode = String(opts.get("mode", "dusk"))
	pvp = bool(opts.get("pvp", true))
	var kit: Array = opts.get("kit", [])
	_zbudget = int(opts.get("zbudget", G.mob_budget()))
	env = Env.new()
	add_child(env)
	env.setup(mode, true)
	G.apply_quality(get_viewport(), env.sun)
	city = City.new()
	add_child(city)
	city.progress.connect(func(f: float, t: String): progress.emit(f * 0.92, t))
	await city.generate(seed_v)
	for c in city.containers:
		cont_by_id[int(c.id)] = c
	progress.emit(0.94, "Preparando o jogador…")
	_make_pools()
	_make_beacons()
	_spawn_player(kit, opts)
	hud = Hud.new()
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	hud.bind(player, self)
	hud.leave_raid.connect(func(ex: bool): finished.emit(ex))
	player.died.connect(_on_player_died)
	progress.emit(0.97, "Os infectados estão acordando…")
	await get_tree().process_frame
	if not _is_client():       # só o anfitrião (ou o solo) cria infectados; clientes recebem do servidor
		for i in int(opts.get("initial", 14)):
			_spawn_tick(true)
	_start_audio()
	if not G.is_mobile and G.test_mode == "":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	started = true
	G.save.raids = int(G.save.raids) + 1
	progress.emit(1.0, "")
	hud.say("Chegue a uma zona de extração antes que o tempo acabe.", Color(0.9, 0.85, 0.7))
	if net:
		net.on_raid_started()
		if net.is_host:
			hud.say("Sala aberta — amigos podem entrar pelo seu IP.", Color(0.7, 0.9, 0.7))

func _spawn_player(kit: Array, opts: Dictionary) -> void:
	player = Player.new()
	player.raid = self
	player.nick = String(G.cfg.name)
	add_child(player)
	var sps: Array = city.player_spawns
	var sp: Vector3 = sps[int(opts.get("spawn_i", randi())) % sps.size()]
	player.global_position = sp
	var to := Vector3.ZERO - sp
	player.rotation.y = atan2(-to.x, -to.z)
	player.cam.current = true
	env.follow = player.cam
	var items: Array = kit.duplicate(true)
	if items.is_empty():
		items = [G.mk("faca"), G.mk("bandagem", 1)]
		call_deferred("_say_late", "Sem equipamento: você entrou só com uma faca.")
	for it in items:
		if not player.give(it):
			drop_item(sp, it)
	_load_mags()
	for i in 3:
		if not (player.weapons[i] as Dictionary).is_empty():
			player.cur = i
			break
	player._refresh_weapon()

func _say_late(t: String) -> void:
	if hud:
		hud.say(t, Color(0.9, 0.7, 0.4))

func _load_mags() -> void:
	for w in player.weapons:
		if (w as Dictionary).is_empty():
			continue
		var def := G.item(w.id)
		if def.has("mag") and int(w.get("mag", 0)) < int(def.mag):
			var need := int(def.mag) - int(w.get("mag", 0))
			var got := G.take_from(player.inv, def.ammo, need)
			w.mag = int(w.get("mag", 0)) + got

func _start_audio() -> void:
	for n in ["amb_rain", "amb_city_wind"]:
		var p := AudioStreamPlayer.new()
		p.bus = "Amb"
		p.stream = G.stream(n)
		p.volume_db = -9.0 if n == "amb_rain" else -14.0
		add_child(p)
		p.play()
		_amb.append(p)
	var m := AudioStreamPlayer.new()
	m.bus = "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master"
	m.stream = G.stream("mus_tension")
	m.volume_db = -16.0
	add_child(m)
	m.play()
	_amb.append(m)

# ───────────────────────────── pools de efeitos ─────────────────────────────
func _make_pools() -> void:
	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_mat.albedo_color = Color(1.0, 0.85, 0.5, 0.55)
	_tracer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tracer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	for i in 56:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.11, 0.11)
		q.mesh = qm
		q.material_override = G.decal_mat("bullet")
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.visible = false
		add_child(q)
		_holes.append(q)
	_bursts["blood"] = _make_burst_set(Color(0.42, 0.02, 0.02), 14, 0.55, 3.6, 0.022, false)
	_bursts["dust"] = _make_burst_set(Color(0.62, 0.6, 0.55), 10, 0.5, 2.4, 0.03, false)
	_bursts["spark"] = _make_burst_set(Color(1.0, 0.75, 0.35), 8, 0.28, 4.5, 0.012, true)
	_burst_i = {"blood": 0, "dust": 0, "spark": 0}

func _make_burst_set(col: Color, amount: int, life: float, vel: float, sz: float, glow: bool) -> Array:
	var out: Array = []
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if glow:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 3.0
	var sm := SphereMesh.new()
	sm.radius = sz
	sm.height = sz * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = m
	for i in 8:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.emitting = false
		p.amount = amount
		p.lifetime = life
		p.explosiveness = 1.0
		p.mesh = sm
		p.direction = Vector3(0, 1, 0)
		p.spread = 55.0
		p.initial_velocity_min = vel * 0.4
		p.initial_velocity_max = vel
		p.gravity = Vector3(0, -9.0, 0)
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.4
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		out.append(p)
	return out

func burst(kind: String, pos: Vector3, normal: Vector3) -> void:
	var bset: Array = _bursts[kind]
	var i: int = _burst_i[kind]
	_burst_i[kind] = (i + 1) % bset.size()
	var p: CPUParticles3D = bset[i]
	p.global_position = pos
	p.direction = normal if normal.length() > 0.1 else Vector3.UP
	p.restart()
	p.emitting = true

func bullet_hole(pos: Vector3, normal: Vector3) -> void:
	var q := _holes[_hole_i]
	_hole_i = (_hole_i + 1) % _holes.size()
	var up := Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT
	q.global_transform = Transform3D(Basis.looking_at(-normal, up).rotated(normal, randf() * TAU), pos + normal * 0.012)
	q.visible = true

func tracer(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var l := d.length()
	if l < 4.0:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.014, 0.014, 1.0)
	mi.mesh = bm
	mi.material_override = _tracer_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var upv := Vector3.UP if absf(d.y / l) < 0.98 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(d.normalized(), upv).scaled(Vector3(1, 1, l * 0.5)), a.lerp(b, 0.5))
	get_tree().create_timer(0.05).timeout.connect(func():
		if is_instance_valid(mi):
			mi.queue_free())

# ───────────────────────────── extração ─────────────────────────────
func _make_beacons() -> void:
	for s in city.extract_sites:
		var root := Node3D.new()
		root.position = s.pos
		add_child(root)
		var bm := CylinderMesh.new()
		bm.top_radius = 0.18
		bm.bottom_radius = 0.34
		bm.height = 70.0
		bm.radial_segments = 10
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.25, 1.0, 0.4, 0.16)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = m
		mi.position.y = 35.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		var rm := CylinderMesh.new()
		rm.top_radius = float(s.radius)
		rm.bottom_radius = float(s.radius)
		rm.height = 0.04
		rm.radial_segments = 40
		var m2 := m.duplicate() as StandardMaterial3D
		m2.albedo_color = Color(0.25, 1.0, 0.4, 0.09)
		var ring := MeshInstance3D.new()
		ring.mesh = rm
		ring.material_override = m2
		ring.position.y = 0.06
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
		var l := OmniLight3D.new()
		l.light_color = Color(0.4, 1.0, 0.5)
		l.light_energy = 2.2
		l.omni_range = 14.0
		l.position.y = 2.0
		l.shadow_enabled = false
		root.add_child(l)
		var lb := Label3D.new()
		lb.text = "EXTRAÇÃO\n" + String(s.name)
		lb.font = G.font_b
		lb.font_size = 48
		lb.pixel_size = 0.00055
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.fixed_size = true
		lb.no_depth_test = false
		lb.modulate = Color(0.5, 1.0, 0.6, 0.9)
		lb.position.y = 4.0
		root.add_child(lb)
		_beacons.append(root)

func nearest_extract(p: Vector3) -> Dictionary:
	var best := {}
	var bd := 1e9
	for s in city.extract_sites:
		var d: float = (s.pos as Vector3).distance_to(p)
		if d < bd:
			bd = d
			best = s
	return best

func _extract_logic(dt: float) -> void:
	var inside := false
	for s in city.extract_sites:
		var d := Vector2(player.global_position.x - s.pos.x, player.global_position.z - s.pos.z).length()
		if d < float(s.radius) and absf(player.global_position.y - float(s.pos.y)) < 4.0:
			inside = true
			break
	if inside and not player.dead:
		if extract_progress <= 0.0:
			hud.say("Extração iniciada. Fique na zona!", Color(0.5, 1, 0.55))
			G.play("flare_ignite", -4.0)
		extract_progress += dt / EXTRACT_TIME
		_noise_ext_t -= dt
		if _noise_ext_t <= 0.0:
			_noise_ext_t = 2.0
			make_noise(player.global_position, 65.0, player)
		if extract_progress >= 1.0:
			_finish(true)
	else:
		extract_progress = maxf(0.0, extract_progress - dt * 0.8)

# ───────────────────────────── fim da incursão ─────────────────────────────
func _stash_add(it: Dictionary) -> void:
	var def := G.item(it.id)
	if int(def.stack) > 1:
		G.add_to(G.save.stash, it.id, int(it.get("n", 1)))
	else:
		G.save.stash.append(it.duplicate(true))

func _on_player_died(cause: String) -> void:
	if ended:
		return
	stats.cause = cause
	var items := player.all_items().duplicate(true)
	player.weapons = [{}, {}, {}]
	player.armor = {}
	player.packit = {}
	player.inv = []
	player._refresh_weapon()
	if not items.is_empty():
		var cp: Vector3 = player.global_position + Vector3(0, 0.3, 0)
		var ct := "Corpo — %s" % player.nick
		if net and not net.is_host:
			net.req_corpse(cp, items, ct)
		else:
			make_dyn("corpo", cp, items, ct)
	if net:
		net.on_local_died(cause)
	hud.close_panel()
	get_tree().create_timer(2.6).timeout.connect(func(): _finish(false, cause))

# Conexão com o anfitrião perdida: o equipamento volta ao esconderijo (a falha não é do jogador).
func abort_disconnected() -> void:
	if ended or not started:
		return
	_finish(false, "Conexão com o anfitrião perdida", true)

func _finish(extracted: bool, cause := "", refund := false) -> void:
	if ended:
		return
	ended = true
	player.want_fire = false
	player.mv = Vector2.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var items := player.all_items()
	var value := 0
	var count := 0
	for it in items:
		value += int(G.item(it.id).price) * int(it.get("n", 1))
		count += int(it.get("n", 1))
	stats.time = raid_t
	stats.kills = player.kills
	stats.items = count
	stats.value = value
	if cause != "":
		stats.cause = cause
	if refund:
		for it in items:
			_stash_add(it)
		stats.refund = true
	elif extracted:
		for it in items:
			_stash_add(it)
		G.save.extracts = int(G.save.extracts) + 1
		G.save.best = maxi(int(G.save.best), value)
		G.play("extract_success", -2.0)
	else:
		G.save.deaths = int(G.save.deaths) + 1
	G.save.kills = int(G.save.kills) + player.kills
	G.save.kit = []
	G.save_game()
	for p in _amb:
		p.stop()
	if net and not refund:
		net.on_local_finished(extracted)
	hud.close_panel()
	hud.show_result(extracted, stats)

# ───────────────────────────── UI ─────────────────────────────
func on_panel_opened() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if player:
		player.want_fire = false
		player.mv = Vector2.ZERO
	if net == null and hud and hud.panel_kind == "pause":
		get_tree().paused = true

func on_panel_closed() -> void:
	open_cid = -1
	get_tree().paused = false
	if not G.is_mobile and G.test_mode == "" and not ended:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func toggle_inventory() -> void:
	if hud:
		hud.toggle_inventory()

# ───────────────────────────── loop ─────────────────────────────
func _process(dt: float) -> void:
	if not started:
		return
	if ended:
		# anfitrião que já saiu da incursão mantém a cidade viva para os amigos
		if net and net.is_host and net.has_peers():
			_host_idle(dt)
		return
	raid_t += dt
	time_left = maxf(0.0, RAID_TIME - raid_t)
	if time_left <= 0.0 and not player.dead:
		player.take_damage(9999.0, player.global_position, "tempo esgotado", true)
	_extract_logic(dt)
	_int_t -= dt
	if _int_t <= 0.0:
		_int_t = 0.12
		_update_interact()
	_update_search(dt)
	_slow_t -= dt
	if _slow_t <= 0.0:
		_slow_t = 0.6
		zone_name = city.zone_at(player.global_position)
		_update_indoor()
		_manage_zombies()
	_spawn_t -= dt
	if _spawn_t <= 0.0 and (net == null or net.is_host):
		_spawn_t = 0.7
		_spawn_tick(false)
	_t_lod -= dt
	if _t_lod <= 0.0:
		_t_lod = 0.5
		_zombie_lod()

func _host_idle(dt: float) -> void:
	raid_t += dt
	_slow_t -= dt
	if _slow_t <= 0.0:
		_slow_t = 0.6
		_manage_zombies()
	_spawn_t -= dt
	if _spawn_t <= 0.0:
		_spawn_t = 0.7
		_spawn_tick(false)
	_t_lod -= dt
	if _t_lod <= 0.0:
		_t_lod = 0.5
		_zombie_lod()

func _update_indoor() -> void:
	var p := player.global_position
	var inside := false
	if p.y < 5.0:
		var v := Vector2(p.x, p.z)
		for b in city.buildings:
			if (b.rect as Rect2).has_point(v):
				inside = true
				break
	G.set_indoor(inside)

# ───────────────────────────── containers ─────────────────────────────
func _update_interact() -> void:
	interact_target = {}
	if player.dead or hud.panel != null or search_id >= 0:
		return
	var eye := player.cam.global_position
	var fw := -player.cam.global_transform.basis.z
	var best := {}
	var bs := 1e9
	for c in city.containers:
		var d2 := eye.distance_squared_to(c.pos)
		if d2 > 7.0:
			continue
		var to: Vector3 = ((c.pos as Vector3) - eye)
		var dt := to.length()
		var dot := fw.dot(to / maxf(dt, 0.01))
		if dot < 0.3 and dt > 1.1:
			continue
		var sc := dt * (2.0 - dot)
		if sc < bs:
			bs = sc
			best = {"id": int(c.id), "pos": c.pos, "name": String(c.name)}
	for id in dyn:
		var dd: Dictionary = dyn[id]
		var d3 := eye.distance_squared_to(dd.pos)
		if d3 > 7.0:
			continue
		var to2: Vector3 = ((dd.pos as Vector3) - eye)
		var dt2 := to2.length()
		var dot2 := fw.dot(to2 / maxf(dt2, 0.01))
		if dot2 < 0.1 and dt2 > 1.2:
			continue
		var sc2 := dt2 * (2.0 - dot2) - 0.3
		if sc2 < bs:
			bs = sc2
			best = {"id": int(id), "pos": dd.pos, "name": String(dd.name)}
	if best.is_empty():
		return
	var q := PhysicsRayQueryParameters3D.create(eye, best.pos, 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty() and (r.position as Vector3).distance_to(best.pos) > 0.75:
		return
	if cont_items.has(best.id) and (cont_items[best.id] as Array).is_empty():
		best.name = String(best.name) + " (vazio)"
	interact_target = best

func try_interact(p: Player) -> void:
	if p.dead or interact_target.is_empty() or search_id >= 0:
		return
	var id: int = interact_target.id
	var searched := cont_items.has(id)
	search_id = id
	var tier := 1
	if cont_by_id.has(id):
		tier = int(cont_by_id[id].tier)
	search_total = 0.25 if searched else 0.8 + 0.3 * float(tier)
	if dyn.has(id):
		search_total = 0.3
	search_t = search_total
	G.play("pickup_item", -14.0, 1.4)

func _update_search(dt: float) -> void:
	if search_id < 0:
		return
	var tp: Vector3 = Vector3.ZERO
	if cont_by_id.has(search_id):
		tp = cont_by_id[search_id].pos
	elif dyn.has(search_id):
		tp = dyn[search_id].pos
	else:
		search_id = -1
		search_t = 0.0
		return
	if player.dead or player.global_position.distance_to(tp) > 3.4 or player.want_fire:
		search_id = -1
		search_t = 0.0
		return
	search_t -= dt
	if search_t <= 0.0:
		var id := search_id
		search_id = -1
		search_t = 0.0
		_open_container(id)

func _is_client() -> bool:
	return net != null and not net.is_host

func _title_of(id: int) -> String:
	if cont_by_id.has(id):
		return String(cont_by_id[id].name)
	if dyn.has(id):
		return String(dyn[id].name)
	return "Container"

func _open_container(id: int) -> void:
	if _is_client():
		net.req_open(id)      # o servidor responde com open_from_server
		return
	var items := _items_of(id)
	hud.open_loot(_title_of(id), items, func(idx: int): _take(id, idx), func(): _take_all(id))
	open_cid = id
	G.play("ui_open", -6.0)

# Cliente: o servidor respondeu com o conteúdo do container.
func open_from_server(cid: int, items: Array) -> void:
	if ended or player.dead:
		return
	cont_items[cid] = items
	hud.open_loot(_title_of(cid), items, func(idx: int): _take(cid, idx), func(): _take_all(cid))
	open_cid = cid
	G.play("ui_open", -6.0)

# Cliente: o servidor aprovou a retirada de um item.
func client_got_item(it: Dictionary) -> void:
	var def := G.item(it.id)
	if _try_give(it.duplicate(true)):
		G.play("pickup_ammo" if def.cat == "ammo" else ("pickup_weapon" if def.cat == "weapon" else "pickup_item"), -4.0)
	else:
		drop_item(player.global_position + Vector3(0, 0.5, 0), it)
		hud.say("Mochila cheia — item largado no chão", Color("c9422f"))
		G.ui("ui_error")

func _items_of(id: int) -> Array:
	if not cont_items.has(id):
		var c: Dictionary = cont_by_id.get(id, {})
		cont_items[id] = city.loot_for(c, seed_v) if not c.is_empty() else []
	return cont_items[id]

func _try_give(it: Dictionary) -> bool:
	var def := G.item(it.id)
	if int(def.stack) > 1 and not player.can_add(it.id, int(it.get("n", 1))):
		return false
	return player.give(it)

func _take(id: int, idx: int) -> void:
	if _is_client():
		var cached: Array = cont_items.get(id, [])
		if idx >= 0 and idx < cached.size():
			net.req_take(id, idx, String((cached[idx] as Dictionary).id))
		return
	var items := _items_of(id)
	if idx < 0 or idx >= items.size():
		return
	var it: Dictionary = items[idx]
	if _try_give(it.duplicate(true)):
		items.remove_at(idx)
		var def := G.item(it.id)
		G.play("pickup_ammo" if def.cat == "ammo" else ("pickup_weapon" if def.cat == "weapon" else "pickup_item"), -4.0)
		_after_take(id, items)
	else:
		hud.say("Mochila cheia", Color("c9422f"))
		G.ui("ui_error")

func _take_all(id: int) -> void:
	if _is_client():
		var cached: Array = cont_items.get(id, [])
		var k := cached.size() - 1
		while k >= 0:        # do fim para o começo: os índices seguem válidos no servidor
			net.req_take(id, k, String((cached[k] as Dictionary).id))
			k -= 1
		return
	var items := _items_of(id)
	var i := 0
	var full := false
	while i < items.size():
		if _try_give((items[i] as Dictionary).duplicate(true)):
			items.remove_at(i)
		else:
			full = true
			i += 1
	G.play("pickup_item", -4.0)
	if full:
		hud.say("Mochila cheia", Color("c9422f"))
	_after_take(id, items)

func _after_take(id: int, items: Array) -> void:
	if items.is_empty() and dyn.has(id) and dyn[id].type != "corpo_z":
		hud.close_panel()
		remove_dyn(id)
		return
	hud.update_loot(items)

# containers dinâmicos (itens largados, corpos)
func make_dyn(type: String, pos: Vector3, items: Array, title: String, zid := -1, id_force := -1) -> int:
	var id := id_force if id_force >= 0 else _dyn_id
	if id_force < 0:
		_dyn_id += 1
	if not _is_client():
		cont_items[id] = items       # clientes só guardam o que o servidor lhes mostrou
	var d := {"id": id, "type": type, "pos": pos, "name": title, "zid": zid, "node": null}
	dyn[id] = d
	_dyn_visual(d)
	if net:
		net.on_dyn_added(d)
	return id

func _dyn_visual(d: Dictionary) -> void:
	if d.type == "corpo_z":
		return
	var root := Node3D.new()
	root.position = (d.pos as Vector3) - Vector3(0, 0.3 if d.type == "corpo" else 0.5, 0)
	add_child(root)
	var mi := MeshInstance3D.new()
	mi.mesh = G.kit_mesh("bags_b" if d.type == "corpo" else "bags_a")
	mi.scale = Vector3.ONE * 0.5
	mi.rotation.y = randf() * TAU
	root.add_child(mi)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.5
	cm.height = 0.02
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.7, 0.25, 0.18) if d.type != "corpo" else Color(0.9, 0.2, 0.15, 0.18)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var disc := MeshInstance3D.new()
	disc.mesh = cm
	disc.material_override = m
	disc.position.y = 0.04
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	d.node = root

func remove_dyn(id: int) -> void:
	if not dyn.has(id):
		return
	var d: Dictionary = dyn[id]
	if d.node and is_instance_valid(d.node):
		(d.node as Node).queue_free()
	dyn.erase(id)
	cont_items.erase(id)
	if open_cid == id and hud:
		hud.close_panel()
	if net:
		net.on_dyn_removed(id)

func drop_item(pos: Vector3, it: Dictionary) -> void:
	if _is_client():
		net.req_drop(pos, it)
	else:
		_drop_item_local(pos, it)

func _drop_item_local(pos: Vector3, it: Dictionary) -> void:
	var gp := pos
	if city:
		var q := PhysicsRayQueryParameters3D.create(pos, pos + Vector3(0, -3.0, 0), 1)
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		if not r.is_empty():
			gp = (r.position as Vector3) + Vector3(0, 0.5, 0)
	for id in dyn:
		var d: Dictionary = dyn[id]
		if d.type == "drop" and (d.pos as Vector3).distance_to(gp) < 1.6:
			(cont_items[id] as Array).append(it)
			return
	make_dyn("drop", gp, [it], "Itens largados")

# ───────────────────────────── infectados ─────────────────────────────
func targets() -> Array:
	var out: Array = []
	if player and not player.dead:
		out.append(player)
	if net:
		out.append_array(net.alive_proxies())
	return out

func vision_mult(p: Node3D) -> float:
	if p is Player:
		var pl := p as Player
		var m := 1.0
		if pl.crouched:
			m = 0.55
		elif pl.sprinting:
			m = 1.3
		if pl.flash_t > 0.0:
			m *= 1.6
		return m
	return 1.0

func make_noise(pos: Vector3, radius: float, src: Node3D) -> void:
	if net and not net.is_host:
		if radius >= 20.0:
			net.send_noise(pos, radius)
		return
	for z in zombies.values():
		(z as Zombie).hear(pos, radius, src)

func _player_positions() -> Array:
	var out: Array = []
	if player and not player.dead:
		out.append(player.global_position)
	if net:
		for p in net.alive_proxies():
			out.append((p as Node3D).global_position)
	return out

func _alive_count() -> int:
	var n := 0
	for z in zombies.values():
		if (z as Zombie).st != Zombie.S.DEAD:
			n += 1
	return n

func _pick_kind(sp: Dictionary, pos: Vector3) -> String:
	var tier := city.tier_at(pos)
	var r := randf()
	var brute_p := 0.0 if tier < 2 else (0.05 if tier == 2 else 0.1)
	var run_p := 0.1 + 0.05 * float(tier)
	if sp.kind == "inside":
		run_p *= 0.5
	elif sp.kind == "street":
		run_p *= 1.4
	if r < brute_p:
		return "brute"
	if r < brute_p + run_p:
		return "runner"
	return "walker"

func _spawn_tick(initial: bool) -> void:
	if _alive_count() >= _zbudget:
		return
	var ps := _player_positions()
	if ps.is_empty():
		return
	var dmin_ring := SPAWN_MIN + (6.0 if initial else 0.0)
	for tr in 30:
		var i := randi() % city.mob_spawns.size()
		if float(spawn_block.get(i, -1.0)) > raid_t or int(spawn_live.get(i, 0)) > 0:
			continue
		var sp: Dictionary = city.mob_spawns[i]
		var pos: Vector3 = sp.pos
		var dmin := 1e9
		for p in ps:
			dmin = minf(dmin, Vector2((p as Vector3).x - pos.x, (p as Vector3).z - pos.z).length())
		if dmin < dmin_ring or dmin > SPAWN_MAX:
			continue
		var n := int(sp.count)
		for k in n:
			var off := Vector3(randf_range(-2.2, 2.2), 0, randf_range(-2.2, 2.2)) if k > 0 else Vector3.ZERO
			spawn_zombie(_pick_kind(sp, pos), pos + off, i)
		spawn_live[i] = n
		return

func spawn_zombie(kind: String, pos: Vector3, sp_i := -1, zid := -1, file := "", variant := -1) -> Zombie:
	var z := Zombie.new()
	z.raid = self
	if zid >= 0:
		z.id = zid
		_zid = maxi(_zid, zid + 1)
	else:
		z.id = _zid
		_zid += 1
	z.set_meta("sp", sp_i)
	add_child(z)
	var f: String = file if file != "" else Zombie.MODELS[randi() % Zombie.MODELS.size()]
	var v: int = variant if variant >= 0 else randi() % 4
	z.set_meta("file", f)
	z.set_meta("var", v)
	var puppet: bool = net != null and not net.is_host
	z.setup(kind, f, v, pos, puppet)
	zombies[z.id] = z
	if net and not puppet:
		net.on_zombie_spawned(z)
	return z

func zombie_died(z: Zombie) -> void:
	var sp: int = z.get_meta("sp", -1)
	if sp >= 0:
		spawn_block[sp] = raid_t + 600.0
		spawn_live[sp] = maxi(0, int(spawn_live.get(sp, 1)) - 1)
	if net and net.is_host:
		net.on_zombie_died(z)
	if net == null or net.is_host:
		if randf() < 0.4:
			var items := city.loot_for({"id": 900000 + z.id, "type": "corpo", "tier": city.tier_at(z.global_position)}, seed_v + z.id)
			if not items.is_empty():
				z.set_meta("corpse", make_dyn("corpo_z", z.global_position + Vector3(0, 0.3, 0), items, "Corpo infectado", z.id))

func _manage_zombies() -> void:
	var ps := _player_positions()
	var gone: Array = []
	for z in zombies.values():
		var zz := z as Zombie
		if zz.st == Zombie.S.DEAD:
			if zz.dead_t > (90.0 if zz.has_meta("corpse") else 25.0):
				gone.append(zz.id)
			continue
		if zz.puppet:
			continue
		var dmin := 1e9
		for p in ps:
			dmin = minf(dmin, zz.global_position.distance_to(p))
		if dmin > DESPAWN and (zz.st == Zombie.S.IDLE or zz.st == Zombie.S.WANDER):
			gone.append(zz.id)
	for id in gone:
		remove_zombie(id)

func remove_zombie(id: int) -> void:
	if not zombies.has(id):
		return
	var z: Zombie = zombies[id]
	zombies.erase(id)
	if z.has_meta("corpse"):
		remove_dyn(int(z.get_meta("corpse")))
	else:
		var sp: int = z.get_meta("sp", -1)
		if sp >= 0 and z.st != Zombie.S.DEAD:
			spawn_live[sp] = maxi(0, int(spawn_live.get(sp, 1)) - 1)
	if net and net.is_host:
		net.on_zombie_removed(id)
	z.queue_free()

func _zombie_lod() -> void:
	var ps := _player_positions()
	if ps.is_empty() and player:
		ps = [player.global_position]
	for z in zombies.values():
		var zz := z as Zombie
		if zz.actor == null or zz.actor.ap == null:
			continue
		var dmin := 1e9
		for p in ps:
			dmin = minf(dmin, zz.global_position.distance_to(p))
		var near := dmin < 75.0 or zz.st == Zombie.S.DEAD and dmin < 40.0
		if zz.actor.ap.active != near:
			zz.actor.ap.active = near
		zz.actor.model.visible = dmin < 130.0

func zombie_hit_target(z: Zombie, target: Node3D, dmg: float) -> void:
	var p_inf := 0.30 if z.kind == "brute" else 0.16
	if target is Player:
		var pl := target as Player
		pl.take_damage(dmg, z.global_position, "infectado")
		if not pl.infected and randf() < p_inf:
			pl.infected = true
			pl.notify.emit("Você foi infectado! Use antibiótico.", Color(0.55, 0.9, 0.3))
	elif net:
		net.hit_proxy(target, dmg, z.global_position, "infectado", randf() < p_inf)

# ───────────────────────────── tiros ─────────────────────────────
func player_shot(shooter: Player, org: Vector3, dir: Vector3, def: Dictionary) -> void:
	var muzzle := org
	if shooter.weap and shooter.weap.muzzle and shooter.weap.visible:
		muzzle = shooter.weap.muzzle.global_position
	var to := org + dir * 320.0
	var q := PhysicsRayQueryParameters3D.create(org, to, 1 | 2 | 4, [shooter.get_rid()])
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var end := to
	var hit_info := {}
	if not r.is_empty():
		end = r.position
		var col: Object = r.collider
		var nrm: Vector3 = r.normal
		var dist := org.distance_to(end)
		var dmg := float(def.dmg)
		if def.get("type", "") == "pistol":
			dmg *= clampf(1.0 - maxf(dist - 30.0, 0.0) / 100.0, 0.5, 1.0)
		if col is Zombie:
			var z := col as Zombie
			var yrel: float = end.y - z.global_position.y
			var head := yrel > 1.42 * z.scale_f
			if net and not net.is_host:
				burst("blood", end, nrm)
				G.play3(G.pick("hit_flesh", 3), end, -2.0, randf_range(0.9, 1.1))
				shooter.hit_marker.emit(false, head)
				hit_info = {"z": z.id, "head": head}
			else:
				burst("blood", end, nrm)
				G.play3(G.pick("hit_flesh", 3), end, -2.0, randf_range(0.9, 1.1))
				var killed := z.hurt(dmg, head, org, shooter)
				if killed:
					shooter.kills += 1
				shooter.hit_marker.emit(killed, head)
		elif col is Player or (col is Node and (col as Node).has_meta("peer")):
			burst("blood", end, nrm)
			G.play3(G.pick("hit_flesh", 3), end, -2.0)
			if net:
				var yrel2: float = end.y - (col as Node3D).global_position.y
				net.shot_player(col as Node3D, dmg, yrel2 > 1.45, org, shooter)
			shooter.hit_marker.emit(false, false)
		else:
			bullet_hole(end, nrm)
			var metal := col is Node and String((col as Node).name).to_lower().contains("car")
			burst("spark" if metal or randf() < 0.3 else "dust", end + nrm * 0.02, nrm)
			G.play3("hit_metal_1" if metal else G.pick("hit_concrete", 2), end, -3.0, randf_range(0.9, 1.1))
	tracer(muzzle, end)
	if net:
		net.on_shot(muzzle, end, def, hit_info)

func player_melee(shooter: Player, org: Vector3, fw: Vector3, rng: float, dmg: float) -> void:
	var hits := 0
	var maxh := 2
	if net:
		var mw: Dictionary = shooter.weapons[shooter.cur]
		net.on_melee(org, fw, rng, "" if mw.is_empty() else String(mw.id))
	for z in zombies.values():
		var zz := z as Zombie
		if zz.st == Zombie.S.DEAD:
			continue
		var to := (zz.global_position + Vector3(0, 1.0, 0)) - org
		var d := to.length()
		if d > rng + 0.5 or to.normalized().dot(fw) < 0.5:
			continue
		var q := PhysicsRayQueryParameters3D.create(org, zz.global_position + Vector3(0, 1.1, 0), 1)
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		hits += 1
		burst("blood", zz.global_position + Vector3(0, 1.2, 0), -fw)
		G.play3(G.pick("hit_flesh", 3), zz.global_position + Vector3(0, 1.2, 0), 0.0)
		G.play3("melee_hit", zz.global_position + Vector3(0, 1.2, 0), -2.0)
		if net and not net.is_host:
			shooter.hit_marker.emit(false, false)
		else:
			var killed := zz.hurt(dmg, false, org, shooter)
			if killed:
				shooter.kills += 1
			shooter.hit_marker.emit(killed, false)
		if hits >= maxh:
			break
	if net:
		net.melee_players(shooter, org, fw, rng, dmg)
	if hits == 0:
		var q2 := PhysicsRayQueryParameters3D.create(org, org + fw * rng, 1)
		var r := get_world_3d().direct_space_state.intersect_ray(q2)
		if not r.is_empty():
			G.play3(G.pick("hit_concrete", 2), r.position, -6.0, 1.3)
			burst("dust", r.position, r.normal)

# ───────────────────────────── granadas ─────────────────────────────
func spawn_grenade(pos: Vector3, vel: Vector3, thrower: Node3D, remote := false) -> void:
	var rb := RigidBody3D.new()
	rb.collision_layer = 8
	rb.collision_mask = 1
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.35
	pm.friction = 0.8
	rb.physics_material_override = pm
	rb.linear_damp = 0.15
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.07
	cs.shape = sh
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.05
	cm.height = 0.13
	cm.material = G.solid(Color(0.16, 0.2, 0.14), 0.5, 0.4)
	mi.mesh = cm
	rb.add_child(mi)
	add_child(rb)
	rb.global_position = pos
	rb.linear_velocity = vel
	rb.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	get_tree().create_timer(2.6).timeout.connect(func():
		if is_instance_valid(rb):
			var p := rb.global_position
			rb.queue_free()
			explode(p, thrower, not remote))
	if net and not remote:
		net.on_grenade(pos, vel)

func explode(pos: Vector3, thrower: Node3D, authority: bool) -> void:
	_explosion_fx(pos)
	if not authority:
		return
	if _is_client():
		net.send_explosion(pos)    # o servidor aplica o dano e avisa os outros jogadores
		return
	explosion_damage(pos, thrower)

# Lado do servidor: dano da granada em infectados, no anfitrião e nos outros jogadores.
func explosion_damage(pos: Vector3, thrower: Node3D) -> void:
	var gd := G.item("granada")
	var radius := float(gd.radius)
	var dmax := float(gd.dmg)
	make_noise(pos, 130.0, thrower)
	for z in zombies.values():
		var zz := z as Zombie
		if zz.st == Zombie.S.DEAD:
			continue
		var c := zz.global_position + Vector3(0, 1.0, 0)
		var d := c.distance_to(pos + Vector3(0, 0.3, 0))
		if d > radius:
			continue
		var f: float = pow(1.0 - d / radius, 0.8)
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.4, 0), c, 1)
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			f *= 0.3
		var killed := zz.hurt(dmax * f, false, pos, thrower)
		if killed and thrower is Player:
			(thrower as Player).kills += 1
	if player and not player.dead and (thrower == player or pvp):
		var dp := (player.global_position + Vector3(0, 1.0, 0)).distance_to(pos)
		if dp < radius:
			var q2 := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.4, 0), player.global_position + Vector3(0, 1.0, 0), 1)
			var f2: float = pow(1.0 - dp / radius, 0.8)
			if not get_world_3d().direct_space_state.intersect_ray(q2).is_empty():
				f2 *= 0.3
			player.take_damage(dmax * f2 * 0.8, pos, "granada")
	if net:
		net.explosion_players(pos, radius, dmax, thrower)

func _explosion_fx(pos: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.65, 0.3)
	l.light_energy = 9.0
	l.omni_range = 18.0
	l.shadow_enabled = false
	add_child(l)
	l.global_position = pos + Vector3(0, 0.8, 0)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.35)
	tw.tween_callback(l.queue_free)
	var smoke_tex := G.tex("res://assets/decals/smoke.png")
	for k in 2:
		var p := CPUParticles3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1, 1)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = smoke_tex
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.particles_anim_h_frames = 1
		if k == 0:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.albedo_color = Color(1.0, 0.55, 0.2, 0.9)
		else:
			m.albedo_color = Color(0.18, 0.17, 0.16, 0.8)
		qm.material = m
		p.mesh = qm
		p.one_shot = true
		p.explosiveness = 0.95
		p.amount = 26 if k == 0 else 22
		p.lifetime = 0.7 if k == 0 else 3.2
		p.direction = Vector3(0, 1, 0)
		p.spread = 70.0
		p.initial_velocity_min = 2.0
		p.initial_velocity_max = 7.0 if k == 0 else 3.5
		p.gravity = Vector3(0, 0.6 if k == 1 else -1.0, 0)
		p.scale_amount_min = 1.2
		p.scale_amount_max = 3.4 if k == 0 else 5.0
		p.damping_min = 1.5
		p.damping_max = 3.0
		var cr := Curve.new()
		cr.add_point(Vector2(0, 0.4))
		cr.add_point(Vector2(0.3, 1.0))
		cr.add_point(Vector2(1, 0.8))
		p.scale_amount_curve = cr
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
		p.color_ramp = gr
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		p.global_position = pos + Vector3(0, 0.5, 0)
		p.emitting = true
		get_tree().create_timer(4.5).timeout.connect(p.queue_free)
	burst("dust", pos, Vector3.UP)
	burst("spark", pos + Vector3(0, 0.4, 0), Vector3.UP)
	G.play3("gun_distant_1", pos, 8.0, 0.5, 240.0, 12.0)
	G.play3("hit_concrete_1", pos, 6.0, 0.5, 120.0, 8.0)
	if player:
		var d := player.global_position.distance_to(pos)
		if d < 30.0:
			var k2 := (1.0 - d / 30.0)
			player._rec += Vector2(randf_range(-1, 1), randf_range(0.5, 1.2)) * 4.0 * k2
