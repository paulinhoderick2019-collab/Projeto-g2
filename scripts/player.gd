class_name Player
extends CharacterBody3D
# Jogador em primeira pessoa: movimento, armas, estados vitais e inventário da incursão.

signal died(cause: String)
signal hit_marker(kill: bool, head: bool)
signal damaged(dir: Vector3, amount: float)
signal notify(text: String, col: Color)
signal inv_changed

const EYE_STAND := 1.62
const EYE_CROUCH := 1.1
const GRAVITY := 17.0

var raid: Node
var is_local := true
var peer_id := 1
var nick := "Sobrevivente"

# comandos (HUD / teclado)
var mv := Vector2.ZERO
var look_in := Vector2.ZERO        # radianos acumulados neste frame
var want_fire := false
var want_ads := false
var want_sprint := false
var want_crouch := false
var _jump_req := false
var _reload_req := false

# vitais
var hp := 100.0
var hp_max := 100.0
var stamina := 100.0
var bleeding := false
var infected := false
var _inf_t := 0.0
var hot_left := 0.0
var boost_t := 0.0
var dead := false
var armor: Dictionary = {}
var packit: Dictionary = {}
var inv: Array = []
var weapons: Array = [{}, {}, {}]    # 0 primária, 1 secundária, 2 corpo a corpo
var cur := 0
var kills := 0
var loot_value := 0

# estado de ação
var cooldown := 0.0
var reloading := 0.0
var reload_total := 0.0
var switching := 0.0
var action_t := 0.0
var action_total := 0.0
var action_item := -1
var crouched := false
var sprinting := false
var ads_t := 0.0
var pitch := 0.0
var yaw_v := 0.0
var _rec := Vector2.ZERO
var _bob := 0.0
var _step_d := 0.0
var _melee_t := 0.0
var _melee_hit := false
var _sway := Vector2.ZERO
var _kick := 0.0
var _fall_v := 0.0
var _last_pos := Vector3.ZERO
var _noise_t := 0.0
var in_extract := false

var head: Node3D
var cam: Camera3D
var vm: Node3D
var weap: Weap
var shape: CollisionShape3D
var flash: OmniLight3D
var flash_t := 0.0
var _flash_mesh: MeshInstance3D
var _vm_pos := Vector3.ZERO
var _vm_rot := Vector3.ZERO
var model_name := "fuzil"

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50)
	var cs := CapsuleShape3D.new()
	cs.radius = 0.34
	cs.height = 1.75
	shape = CollisionShape3D.new()
	shape.shape = cs
	shape.position.y = 0.875
	add_child(shape)
	head = Node3D.new()
	head.position.y = EYE_STAND
	add_child(head)
	cam = Camera3D.new()
	cam.near = 0.03
	cam.far = 520.0
	cam.fov = float(G.cfg.fov)
	head.add_child(cam)
	vm = Node3D.new()
	cam.add_child(vm)
	flash = OmniLight3D.new()
	flash.light_color = Color(1.0, 0.75, 0.4)
	flash.light_energy = 0.0
	flash.omni_range = 9.0
	flash.shadow_enabled = false
	cam.add_child(flash)
	_make_flash()
	_last_pos = global_position

func _make_flash() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2(0.22, 0.22)
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	gr.colors = PackedColorArray([Color(1, 1, 0.9, 1), Color(1, 0.8, 0.35, 0.9), Color(1, 0.45, 0.1, 0.35), Color(0, 0, 0, 0)])
	gt.gradient = gr
	gt.width = 128
	gt.height = 128
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = gt
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	_flash_mesh = MeshInstance3D.new()
	_flash_mesh.mesh = qm
	_flash_mesh.material_override = m
	_flash_mesh.visible = false
	_flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flash_mesh)

# ───────────────────────────── inventário ─────────────────────────────
func capacity() -> int:
	return 10 + int(packit.get("slots", 0))

func free_slots() -> int:
	return capacity() - inv.size()

func can_add(id: String, n := 1) -> bool:
	var def := G.item(id)
	var st: int = def.stack
	var room := 0
	if st > 1:
		for it in inv:
			if it.id == id:
				room += st - it.n
	return room >= n or free_slots() > 0 or (free_slots() * st + room) >= n

func give(d: Dictionary) -> bool:
	# adiciona um item completo (mantém mag/dur). Retorna false se não couber
	var def := G.item(d.id)
	if def.cat == "armor" and armor.is_empty():
		armor = d.duplicate()
		notify.emit("Equipou %s" % def.name, G.ACCENT)
		inv_changed.emit()
		return true
	if def.cat == "pack" and packit.is_empty():
		packit = d.duplicate()
		packit["slots"] = int(def.get("slots", 8))
		inv_changed.emit()
		return true
	if def.cat == "weapon":
		var si := _weapon_slot(def)
		if weapons[si].is_empty():
			weapons[si] = d.duplicate()
			notify.emit("Equipou %s" % def.name, G.ACCENT)
			inv_changed.emit()
			_refresh_weapon()
			return true
	var st: int = def.stack
	if st > 1:
		var left: int = d.n
		for it in inv:
			if it.id == d.id and it.n < st and left > 0:
				var t: int = mini(st - it.n, left)
				it.n += t
				left -= t
		while left > 0:
			if inv.size() >= capacity():
				inv_changed.emit()
				return false
			var t2: int = mini(st, left)
			var c := d.duplicate()
			c["n"] = t2
			inv.append(c)
			left -= t2
		inv_changed.emit()
		return true
	if inv.size() >= capacity():
		return false
	inv.append(d.duplicate())
	inv_changed.emit()
	return true

func _weapon_slot(def: Dictionary) -> int:
	match def.get("type", ""):
		"rifle": return 0
		"pistol": return 1
	return 2

func ammo_of(wd: Dictionary) -> int:
	var def := G.item(wd.id)
	return G.count_of(inv, def.get("ammo", ""))

func all_items() -> Array:
	var out: Array = []
	for w in weapons:
		if not w.is_empty():
			out.append(w)
	if not armor.is_empty():
		out.append(armor)
	if not packit.is_empty():
		out.append(packit)
	out.append_array(inv)
	return out

func cur_def() -> Dictionary:
	var w: Dictionary = weapons[cur]
	if w.is_empty():
		return {}
	return G.item(w.id)

# ───────────────────────────── armas ─────────────────────────────
func _refresh_weapon() -> void:
	if weap:
		weap.queue_free()
		weap = null
	var w: Dictionary = weapons[cur]
	if w.is_empty():
		return
	var def := G.item(w.id)
	weap = Weap.new().setup(def.model, float(def.get("mscale", 1.0)))
	vm.add_child(weap)
	for mi in _meshes(weap):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	switching = 0.5
	_vm_rot = Vector3(-35, 0, 0)
	_vm_pos = _hip_pos(def) + Vector3(0, -0.25, 0.05)
	if weap:
		weap.position = _vm_pos
		weap.rotation_degrees = _vm_rot

func _meshes(n: Node) -> Array:
	var out: Array = []
	var st: Array = [n]
	while st.size() > 0:
		var x: Node = st.pop_back()
		for c in x.get_children():
			st.append(c)
		if x is MeshInstance3D:
			out.append(x)
	return out

func _hip_pos(def: Dictionary) -> Vector3:
	match def.get("type", ""):
		"pistol": return Vector3(0.14, -0.15, -0.34)
		"rifle": return Vector3(0.17, -0.18, -0.40)
		_: return Vector3(0.20, -0.20, -0.42)

func switch_to(i: int) -> void:
	if i == cur or i < 0 or i > 2 or weapons[i].is_empty() or reloading > 0.0 or dead:
		return
	cur = i
	_melee_t = 0.0
	_refresh_weapon()
	G.play("pickup_item", -14.0, 1.2)

func cycle_weapon() -> void:
	for k in range(1, 4):
		var i := (cur + k) % 3
		if not weapons[i].is_empty():
			switch_to(i)
			return

func start_reload() -> void:
	var w: Dictionary = weapons[cur]
	if w.is_empty() or reloading > 0.0 or dead:
		return
	var def := G.item(w.id)
	if not def.has("mag"):
		return
	if w.mag >= def.mag:
		return
	if ammo_of(w) <= 0:
		notify.emit("Sem munição", Color("c9422f"))
		return
	reload_total = float(def.reload)
	reloading = reload_total
	want_ads = false
	G.play("reload_pistol" if def.type == "pistol" else "reload_rifle", -4.0, 1.0)
	if weap:
		weap.reload_anim(reload_total)

func _finish_reload() -> void:
	var w: Dictionary = weapons[cur]
	var def := G.item(w.id)
	var need: int = int(def.mag) - int(w.mag)
	var have := ammo_of(w)
	var t := mini(need, have)
	G.take_from(inv, def.ammo, t)
	w.mag = int(w.mag) + t
	inv_changed.emit()

func fire_pressed() -> void:
	pass

func _try_fire() -> void:
	var w: Dictionary = weapons[cur]
	if w.is_empty() or dead:
		return
	var def := G.item(w.id)
	if def.get("type", "") == "melee":
		_start_melee(def)
		return
	if cooldown > 0.0 or reloading > 0.0 or switching > 0.0 or action_t > 0.0 or (sprinting and mv.length() > 0.5):
		return
	if int(w.mag) <= 0:
		cooldown = 0.25
		G.play("gun_dry", -4.0)
		if ammo_of(w) > 0:
			start_reload()
		return
	w.mag = int(w.mag) - 1
	cooldown = float(def.rof)
	var spread: float = float(def.spread) * (0.4 if ads_t > 0.7 else 1.0)
	if velocity.length() > 1.0:
		spread *= 1.5
	if crouched:
		spread *= 0.8
	spread += _rec.length() * 0.25
	var org := cam.global_position
	var fw := -cam.global_transform.basis.z
	var up := cam.global_transform.basis.y
	var rt := cam.global_transform.basis.x
	var a := randf() * TAU
	var r := sqrt(randf()) * deg_to_rad(spread)
	var dir := (fw + rt * cos(a) * r + up * sin(a) * r).normalized()
	if raid:
		raid.player_shot(self, org, dir, def)
	G.play(def.snd, -3.0, float(def.pitch) * randf_range(0.97, 1.03))
	var rc: float = float(def.recoil)
	_rec += Vector2(randf_range(-0.35, 0.35), 1.0) * rc * (0.55 if ads_t > 0.7 else 1.0)
	_kick = minf(_kick + 0.6 + rc * 0.2, 1.6)
	if weap:
		weap.fire_kick()
	flash_t = 0.05
	_flash_mesh.visible = true
	flash.light_energy = 7.0
	_place_flash()
	_noise(float(def.noise))
	inv_changed.emit()

func _place_flash() -> void:
	if weap and weap.muzzle:
		_flash_mesh.global_position = weap.muzzle.global_position
		flash.global_position = weap.muzzle.global_position
		_flash_mesh.scale = Vector3.ONE * randf_range(0.7, 1.3)

func _start_melee(def: Dictionary) -> void:
	if _melee_t > 0.0 or cooldown > 0.0 or action_t > 0.0 or switching > 0.0:
		return
	_melee_t = float(def.rof)
	cooldown = float(def.rof) + 0.08
	_melee_hit = false
	G.play("melee_swing", -4.0, randf_range(0.9, 1.1))
	stamina = maxf(0.0, stamina - 6.0)

func _do_melee(def: Dictionary) -> void:
	_melee_hit = true
	var org := cam.global_position
	var fw := -cam.global_transform.basis.z
	if raid:
		raid.player_melee(self, org, fw, float(def.range), float(def.dmg))
	_noise(18.0)

func _noise(radius: float) -> void:
	if raid:
		raid.make_noise(global_position, radius, self)

# ───────────────────────────── usar itens ─────────────────────────────
func use_inv(idx: int) -> void:
	if idx < 0 or idx >= inv.size() or action_t > 0.0 or dead:
		return
	var it: Dictionary = inv[idx]
	var def := G.item(it.id)
	match def.cat:
		"med", "food":
			action_item = idx
			action_total = float(def.get("time", 1.5))
			action_t = action_total
			G.play(def.get("snd", "pills"), -4.0)
			reloading = 0.0
		"armor":
			if armor.is_empty():
				armor = it.duplicate()
				inv.remove_at(idx)
				notify.emit("Equipou %s" % def.name, G.ACCENT)
			else:
				var old := armor
				armor = it.duplicate()
				inv[idx] = old
			inv_changed.emit()
		"pack":
			if packit.is_empty():
				packit = it.duplicate()
				packit["slots"] = int(def.get("slots", 8))
				inv.remove_at(idx)
				inv_changed.emit()
		"weapon":
			equip_weapon_from_inv(idx)
		"throw":
			pass
		_:
			pass

func equip_weapon_from_inv(idx: int) -> void:
	var it: Dictionary = inv[idx]
	var def := G.item(it.id)
	var si := _weapon_slot(def)
	var old: Dictionary = weapons[si]
	weapons[si] = it.duplicate()
	if old.is_empty():
		inv.remove_at(idx)
	else:
		inv[idx] = old
	if si == cur or weap == null:
		cur = si
		_refresh_weapon()
	inv_changed.emit()

func drop_inv(idx: int) -> void:
	if idx < 0 or idx >= inv.size():
		return
	var it: Dictionary = inv[idx]
	inv.remove_at(idx)
	if raid:
		raid.drop_item(global_position + Vector3(0, 0.5, 0), it)
	inv_changed.emit()

func _finish_action() -> void:
	if action_item < 0 or action_item >= inv.size():
		action_item = -1
		return
	var it: Dictionary = inv[action_item]
	var def := G.item(it.id)
	if def.has("heal"):
		hp = minf(hp_max, hp + float(def.heal))
	if def.get("bleed", false):
		bleeding = false
	if def.get("cure", false):
		infected = false
		_inf_t = 0.0
	if def.has("hot"):
		hot_left += float(def.hot)
	if def.has("stam"):
		stamina = minf(100.0, stamina + float(def.stam))
	if def.has("boost"):
		boost_t = float(def.boost)
	it.n -= 1
	if it.n <= 0:
		inv.remove_at(action_item)
	action_item = -1
	inv_changed.emit()

func throw_grenade() -> void:
	if dead or action_t > 0.0 or cooldown > 0.0:
		return
	if G.count_of(inv, "granada") <= 0:
		notify.emit("Sem granadas", Color("c9422f"))
		return
	G.take_from(inv, "granada", 1)
	cooldown = 0.8
	inv_changed.emit()
	G.play("melee_swing", -6.0, 0.7)
	if raid:
		var fw := -cam.global_transform.basis.z
		raid.spawn_grenade(cam.global_position + fw * 0.5, fw * 13.0 + Vector3(0, 3.5, 0) + velocity * 0.5, self)

# ───────────────────────────── dano ─────────────────────────────
func take_damage(amount: float, from_pos: Vector3, source := "zumbi", bypass_armor := false) -> void:
	if dead:
		return
	var dmg := amount
	if not armor.is_empty() and not bypass_armor:
		var a: float = float(G.item(armor.id).armor)
		dmg *= (1.0 - a)
		armor["dur"] = float(armor.get("dur", 50)) - amount * 0.35
		if float(armor.dur) <= 0.0:
			armor = {}
			notify.emit("Colete destruído", Color("c9422f"))
	hp -= dmg
	var d := from_pos - global_position
	d.y = 0.0
	damaged.emit(d.normalized() if d.length() > 0.01 else Vector3.ZERO, dmg)
	G.play(G.pick("player_hurt", 3), -2.0)
	if dmg > 8.0 and randf() < 0.25 + dmg * 0.01:
		bleeding = true
	_rec += Vector2(randf_range(-1.0, 1.0), -0.5) * minf(dmg * 0.12, 3.0)
	if hp <= 0.0:
		hp = 0.0
		_die(source)

func _die(cause: String) -> void:
	dead = true
	G.play("player_die", 0.0)
	set_physics_process(true)
	died.emit(cause)

# ───────────────────────────── ciclo ─────────────────────────────
func _unhandled_input(ev: InputEvent) -> void:
	if not is_local or dead:
		return
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look_in += (ev as InputEventMouseMotion).relative * 0.0022 * float(G.cfg.sens)
	elif ev is InputEventKey and (ev as InputEventKey).pressed and not (ev as InputEventKey).echo:
		match (ev as InputEventKey).keycode:
			KEY_SPACE: _jump_req = true
			KEY_R: start_reload()
			KEY_E: if raid: raid.try_interact(self)
			KEY_1: switch_to(0)
			KEY_2: switch_to(1)
			KEY_3: switch_to(2)
			KEY_G: throw_grenade()
			KEY_Q: quick_heal()
			KEY_TAB: if raid: raid.toggle_inventory()
	elif ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			want_fire = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			want_ads = mb.pressed

func quick_heal() -> void:
	# usa o melhor item de cura disponível para a necessidade atual
	if action_t > 0.0:
		return
	var best := -1
	var score := -1.0
	for i in inv.size():
		var def := G.item(inv[i].id)
		if def.cat != "med" and def.cat != "food":
			continue
		var s := 0.0
		if bleeding and def.get("bleed", false):
			s += 50.0
		if infected and def.get("cure", false):
			s += 40.0
		if hp < hp_max - 10.0:
			s += float(def.get("heal", 0)) + float(def.get("hot", 0)) * 0.7
		if def.cat == "food":
			s *= 0.4
		if s > score:
			score = s
			best = i
	if best >= 0 and score > 0.0:
		use_inv(best)

func jump() -> void:
	_jump_req = true

func _physics_process(dt: float) -> void:
	if not is_local:
		return
	if dead:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y -= GRAVITY * dt
		move_and_slide()
		head.position.y = lerpf(head.position.y, 0.35, dt * 4.0)
		head.rotation.z = lerpf(head.rotation.z, 0.5, dt * 2.0)
		return
	_vitals(dt)
	_look(dt)
	_move(dt)
	_weapon_logic(dt)
	_viewmodel(dt)

func _vitals(dt: float) -> void:
	if bleeding:
		hp -= 1.4 * dt
	if infected:
		_inf_t += dt
		if _inf_t > 45.0:
			hp -= 0.9 * dt
			if randf() < dt * 0.15:
				G.play("cough", -8.0)
	if hot_left > 0.0:
		var h := minf(hot_left, 2.0 * dt)
		hp = minf(hp_max, hp + h)
		hot_left -= h
	if boost_t > 0.0:
		boost_t -= dt
	if hp <= 0.0 and not dead:
		hp = 0.0
		_die("hemorragia" if bleeding else "infecção")
		return
	if action_t > 0.0:
		action_t -= dt
		if action_t <= 0.0:
			_finish_action()

func _look(dt: float) -> void:
	var li := look_in
	look_in = Vector2.ZERO
	var zoom_k := 1.0 - 0.55 * ads_t
	rotation.y -= li.x * zoom_k
	pitch = clampf(pitch - li.y * zoom_k, deg_to_rad(-85), deg_to_rad(85))
	_sway = _sway.lerp(Vector2(li.x, li.y) * 12.0, dt * 8.0)
	_rec = _rec.lerp(Vector2.ZERO, dt * 5.0)
	head.rotation.x = pitch + deg_to_rad(_rec.y)
	head.rotation.y = -deg_to_rad(_rec.x) * 0.6
	head.rotation.z = lerpf(head.rotation.z, 0.0, dt * 6.0)
	var eye := EYE_CROUCH if crouched else EYE_STAND
	head.position.y = lerpf(head.position.y, eye + sin(_bob) * 0.025 * (velocity.length() / 5.0), dt * 12.0)
	var base_fov := float(G.cfg.fov)
	var def := cur_def()
	var zf := 1.0 / float(def.get("zoom", 1.35)) if ads_t > 0.0 else 1.0
	var tf := lerpf(base_fov, base_fov * zf * (1.0 if def.has("zoom") else 0.82), ads_t) + (4.0 if sprinting else 0.0)
	cam.fov = lerpf(cam.fov, tf, dt * 10.0)

func _move(dt: float) -> void:
	var in2 := mv
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		in2 += Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
		want_sprint = Input.is_key_pressed(KEY_SHIFT)
		want_crouch = Input.is_key_pressed(KEY_C) or Input.is_key_pressed(KEY_CTRL)
	if in2.length() > 1.0:
		in2 = in2.normalized()
	crouched = want_crouch
	if crouched:
		(shape.shape as CapsuleShape3D).height = 1.25
		shape.position.y = 0.625
	else:
		(shape.shape as CapsuleShape3D).height = 1.75
		shape.position.y = 0.875
	var want_spr := want_sprint and in2.y < -0.3 and not crouched and stamina > 3.0 and ads_t < 0.3 and action_t <= 0.0
	sprinting = want_spr
	var speed := 3.7
	if crouched:
		speed = 1.9
	elif sprinting:
		speed = 6.4
	elif ads_t > 0.5:
		speed = 2.3
	if boost_t > 0.0:
		speed *= 1.25
	if action_t > 0.0:
		speed *= 0.55
	if hp < 30.0:
		speed *= 0.85
	var wish := (transform.basis * Vector3(in2.x, 0, in2.y)) * speed
	var acc := 16.0 if is_on_floor() else 3.5
	velocity.x = move_toward(velocity.x, wish.x, acc * dt * 2.5)
	velocity.z = move_toward(velocity.z, wish.z, acc * dt * 2.5)
	if is_on_floor():
		_fall_v = 0.0
		if _jump_req and stamina > 12.0 and not crouched:
			velocity.y = 4.6
			stamina -= 12.0
			_noise(10.0)
	else:
		_fall_v = velocity.y
		velocity.y -= GRAVITY * dt
	_jump_req = false
	var was_floor := is_on_floor()
	var pre_v := velocity.y
	move_and_slide()
	_step_up(wish, dt)
	if is_on_floor() and not was_floor and pre_v < -9.0:
		var dmg := (-pre_v - 9.0) * 9.0
		take_damage(dmg, global_position, "queda", true)
		G.play("jump_land", 0.0)
	elif is_on_floor() and not was_floor and pre_v < -3.0:
		G.play("jump_land", -8.0)
	if sprinting and in2.length() > 0.1:
		stamina = maxf(0.0, stamina - 14.0 * dt)
	else:
		stamina = minf(100.0, stamina + (22.0 if in2.length() < 0.1 else 12.0) * dt)
	var hv := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hv > 0.5:
		_bob += hv * dt * 2.1
		_step_d += hv * dt
		var stride := 2.2 if sprinting else (1.4 if crouched else 1.8)
		if _step_d > stride:
			_step_d = 0.0
			_footstep(hv)

func _step_up(wish: Vector3, dt: float) -> void:
	if not is_on_floor() or wish.length() < 0.1:
		return
	if not is_on_wall():
		return
	var mvv := Vector3(wish.x, 0, wish.z).normalized() * 0.2
	for h in [0.2, 0.32, 0.45]:
		var up := Transform3D(global_transform.basis, global_position + Vector3(0, h, 0))
		if not test_move(up, mvv):
			global_position.y += h
			global_position += mvv * 0.6
			velocity.y = 0.0
			return

func _footstep(hv: float) -> void:
	var base := "step_concrete"
	if raid and raid.city:
		var z: String = raid.city.zone_at(global_position)
		if z == "Praça Central":
			base = "step_dirt"
		elif global_position.y > 4.0:
			base = "step_metal"
	var vol := -6.0 if crouched else (0.0 if sprinting else -3.0)
	G.play(G.pick(base, 3 if base != "step_concrete" else 4), vol, randf_range(0.92, 1.08))
	if raid:
		raid.make_noise(global_position, (26.0 if sprinting else (4.0 if crouched else 11.0)), self)

func _weapon_logic(dt: float) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	switching = maxf(0.0, switching - dt)
	if flash_t > 0.0:
		flash_t -= dt
		_place_flash()
		if flash_t <= 0.0:
			_flash_mesh.visible = false
			flash.light_energy = 0.0
	if reloading > 0.0:
		reloading -= dt
		if reloading <= 0.0:
			reloading = 0.0
			_finish_reload()
	var def := cur_def()
	var is_gun: bool = not def.is_empty() and def.get("type", "") != "melee"
	var ads_goal := 1.0 if (want_ads and is_gun and reloading <= 0.0 and not sprinting) else 0.0
	ads_t = move_toward(ads_t, ads_goal, dt * 6.0)
	if want_fire and not def.is_empty():
		if not is_gun:
			_try_fire()
		elif bool(def.get("auto", false)) or not _semi_block:
			_try_fire()
			_semi_block = true
	elif not want_fire:
		_semi_block = false
	if _melee_t > 0.0:
		_melee_t -= dt
		var full := float(def.get("rof", 0.5))
		if not _melee_hit and _melee_t < full * 0.55:
			_do_melee(def)
	if _reload_req:
		_reload_req = false
		start_reload()

var _semi_block := false

func _viewmodel(dt: float) -> void:
	if weap == null:
		return
	var def := cur_def()
	var gun: bool = def.get("type", "") != "melee"
	var hip := _hip_pos(def)
	var pos := hip
	var rot := Vector3.ZERO
	if gun:
		var tgt := Vector3(0, 0, -0.13) if not weap.has_scope() else Vector3(0, 0, -0.1)
		var adsp := tgt - weap.ads_root
		pos = hip.lerp(adsp, ads_t)
		if sprinting:
			pos += Vector3(0.05, -0.1, 0.02)
			rot = Vector3(-14, 22, 8)
		if reloading > 0.0:
			var k := sin((1.0 - reloading / reload_total) * PI)
			pos += Vector3(-0.04, -0.08, 0.04) * k
			rot += Vector3(-22, 18, 14) * k
	else:
		if _melee_t > 0.0:
			var full := float(def.get("rof", 0.5))
			var k2 := 1.0 - _melee_t / full
			var sw := sin(k2 * PI)
			pos += Vector3(-0.28 * sw, -0.02 * sw, -0.12 * sw)
			rot = Vector3(-35 * sw, 70 * sw * (1.0 if k2 < 0.5 else 1.0), -30 * sw)
		elif sprinting:
			pos += Vector3(0.0, -0.08, 0.0)
			rot = Vector3(-18, 0, 10)
		else:
			rot = Vector3(-10, 12, 10)
	# balanço pelo movimento e suavização do tiro
	var hv := Vector2(velocity.x, velocity.z).length()
	var bobk := (1.0 - ads_t * 0.85) * clampf(hv / 5.0, 0.0, 1.2)
	pos += Vector3(cos(_bob * 0.5) * 0.012, sin(_bob) * 0.01, 0.0) * bobk
	pos += Vector3(-_sway.x * 0.002, _sway.y * 0.002, 0.0) * (1.0 - ads_t * 0.7)
	_kick = lerpf(_kick, 0.0, dt * 12.0)
	pos += Vector3(0, 0.004 * _kick, 0.03 * _kick) * (1.0 - ads_t * 0.4)
	rot += Vector3(4.5 * _kick, 0, 0)
	if switching > 0.0:
		var sk := switching / 0.5
		pos += Vector3(0, -0.2 * sk, 0.06 * sk)
		rot += Vector3(-30 * sk, 0, 0)
	_vm_pos = _vm_pos.lerp(pos, clampf(dt * 14.0, 0.0, 1.0))
	_vm_rot = _vm_rot.lerp(rot, clampf(dt * 14.0, 0.0, 1.0))
	weap.position = _vm_pos
	weap.rotation_degrees = _vm_rot
	# luneta: esconde a arma quando a mira está fechada
	weap.visible = not (weap.has_scope() and ads_t > 0.92)

