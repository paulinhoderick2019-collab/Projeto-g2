class_name Net
extends Node
# Multiplayer: anfitrião autoritativo (ENet). O servidor simula infectados, containers e dano;
# cada jogador envia seu estado e seus tiros. Nó precisa estar em Raid/Net em todos os pares.

const SEND_DT := 1.0 / 15.0
const ZSNAP_DT := 0.1
const ZVIEW := 140.0

signal welcomed(seed_v: int, mode: String, raid_t: float, spawn_i: int, pvp: bool)
signal failed(reason: String)

var raid: Raid
var is_host := false
var proxies := {}
var nicks := {}
var ready_peers := {}
var pending_welcome: Array = []
var spawn_counter := 0
var connected := false
var _acc := 0.0
var _zacc := 0.0
var _tacc := 0.0
var _shot_t := {}
var _zseen := {}
var _welcome_done := false

# ───────────────────────────── conexão ─────────────────────────────
func host_game(port: int) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, 7)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	is_host = true
	nicks[1] = String(G.cfg.name)
	_hook()
	return OK

func join_game(ip: String, port: int) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	is_host = false
	_hook()
	return OK

func _hook() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(func(): connected = true)
	multiplayer.connection_failed.connect(func(): failed.emit("Não foi possível conectar ao anfitrião."))
	multiplayer.server_disconnected.connect(_on_server_lost)

func close() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null

func _exit_tree() -> void:
	close()

func me() -> int:
	return multiplayer.get_unique_id()

func has_peers() -> bool:
	return multiplayer.multiplayer_peer != null and not multiplayer.get_peers().is_empty()

func _on_peer_connected(id: int) -> void:
	if not is_host:
		return
	if raid.started:
		_welcome(id)
	else:
		pending_welcome.append(id)

func _welcome(id: int) -> void:
	spawn_counter += 1
	cl_welcome.rpc_id(id, raid.seed_v, raid.mode, raid.raid_t, spawn_counter, raid.pvp)

func _on_peer_disconnected(id: int) -> void:
	if not is_host:
		return
	ready_peers.erase(id)
	if proxies.has(id):
		var p: Remote = proxies[id]
		if is_instance_valid(p):
			if raid.hud:
				raid.hud.say("%s saiu da partida." % p.nick, Color(0.8, 0.8, 0.7))
			p.queue_free()
		proxies.erase(id)

func _on_server_lost() -> void:
	if raid and raid.started and not raid.ended:
		raid.abort_disconnected()
	else:
		failed.emit("O anfitrião encerrou a partida.")

func on_raid_started() -> void:
	if is_host:
		for id in pending_welcome:
			_welcome(id)
		pending_welcome.clear()
	else:
		srv_ready.rpc_id(1, String(G.cfg.name))

func _proxy(id: int) -> Remote:
	if proxies.has(id) and is_instance_valid(proxies[id]):
		return proxies[id]
	var r := Remote.new()
	raid.add_child(r)
	r.setup(id, String(nicks.get(id, "Sobrevivente")))
	r.visible = false
	proxies[id] = r
	return r

func alive_proxies() -> Array:
	var out: Array = []
	for p in proxies.values():
		if is_instance_valid(p) and not (p as Remote).dead and (p as Remote).visible:
			out.append(p)
	return out

# ───────────────────────────── loop ─────────────────────────────
func _process(dt: float) -> void:
	if raid == null or not raid.started or multiplayer.multiplayer_peer == null:
		return
	if not has_peers():
		return
	_acc += dt
	if _acc >= SEND_DT:
		_acc = 0.0
		_send_state()
	if is_host:
		_zacc += dt
		if _zacc >= ZSNAP_DT:
			_zacc = 0.0
			_send_zsnap()
		_tacc += dt
		if _tacc >= 5.0:
			_tacc = 0.0
			cl_time.rpc(raid.raid_t)
	else:
		_prune_puppets()

func _send_state() -> void:
	var p := raid.player
	if p == null:
		return
	var fl := 0
	if p.crouched: fl |= 1
	if p.sprinting: fl |= 2
	if p.ads_t > 0.5: fl |= 4
	if p.dead: fl |= 16
	var w := ""
	var wd: Dictionary = p.weapons[p.cur]
	if not wd.is_empty():
		w = String(wd.id)
	net_pstate.rpc(p.global_position, p.global_rotation.y, p.pitch, fl, w)

func _send_zsnap() -> void:
	for id in ready_peers:
		if not proxies.has(id):
			continue
		var pp: Vector3 = (proxies[id] as Remote).global_position
		var arr := PackedFloat32Array()
		for z in raid.zombies.values():
			var zz := z as Zombie
			if zz.st == Zombie.S.DEAD:
				continue
			var gp := zz.global_position
			if Vector2(gp.x - pp.x, gp.z - pp.z).length() > ZVIEW:
				continue
			arr.append(float(zz.id))
			arr.append(gp.x)
			arr.append(gp.y)
			arr.append(gp.z)
			arr.append(zz.rotation.y)
			arr.append(float(zz.state_code()))
		cl_zsnap.rpc_id(id, arr)

func _prune_puppets() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var gone: Array = []
	for id in raid.zombies:
		var z: Zombie = raid.zombies[id]
		if z.st == Zombie.S.DEAD:
			continue
		if not _zseen.has(id):
			_zseen[id] = now        # nunca visto no snapshot: começa a contar agora
		if now - float(_zseen[id]) > 4.0:
			gone.append(id)
	for id in gone:
		raid.remove_zombie(id)
		_zseen.erase(id)

# ───────────────────────────── RPCs: servidor → clientes ─────────────────────────────
@rpc("authority", "call_remote", "reliable")
func cl_welcome(seed_v: int, mode: String, raid_t: float, spawn_i: int, pvp: bool) -> void:
	if _welcome_done:
		return
	_welcome_done = true
	welcomed.emit(seed_v, mode, raid_t, spawn_i, pvp)

@rpc("authority", "call_remote", "reliable")
func cl_peers(d: Dictionary) -> void:
	for id in d:
		nicks[int(id)] = String(d[id])
		if int(id) != me():
			_proxy(int(id))

@rpc("authority", "call_remote", "reliable")
func cl_peer_join(id: int, nick: String) -> void:
	nicks[id] = nick
	if id != me():
		_proxy(id)
		if raid.hud:
			raid.hud.say("%s entrou na cidade." % nick, Color(0.7, 0.9, 0.7))

@rpc("authority", "call_remote", "reliable")
func cl_time(t: float) -> void:
	raid.raid_t = t

@rpc("authority", "call_remote", "reliable")
func cl_zspawn(id: int, kind: String, file: String, variant: int, pos: Vector3) -> void:
	if raid.zombies.has(id) or not raid.started:
		return
	raid.spawn_zombie(kind, pos, -1, id, file, variant)
	_zseen[id] = Time.get_ticks_msec() / 1000.0

@rpc("authority", "call_remote", "reliable")
func cl_zbatch(list: Array) -> void:
	for e in list:
		if not raid.zombies.has(int(e[0])):
			raid.spawn_zombie(String(e[1]), e[4], -1, int(e[0]), String(e[2]), int(e[3]))
			_zseen[int(e[0])] = Time.get_ticks_msec() / 1000.0

@rpc("authority", "call_remote", "unreliable_ordered")
func cl_zsnap(arr: PackedFloat32Array) -> void:
	if not raid.started:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var i := 0
	while i + 5 < arr.size():
		var id := int(arr[i])
		var z: Zombie = raid.zombies.get(id)
		if z:
			z.net_pos = Vector3(arr[i + 1], arr[i + 2], arr[i + 3])
			z.net_yaw = arr[i + 4]
			z.net_state = int(arr[i + 5])
			_zseen[id] = now
		i += 6

@rpc("authority", "call_remote", "reliable")
func cl_zdie(id: int) -> void:
	var z: Zombie = raid.zombies.get(id)
	if z and z.st != Zombie.S.DEAD:
		z.net_state = 5
		G.play3(G.pick("zombie_die", 2), z.global_position + Vector3(0, 1.0, 0), 0.0)

@rpc("authority", "call_remote", "reliable")
func cl_zdel(id: int) -> void:
	raid.remove_zombie(id)

@rpc("authority", "call_remote", "reliable")
func cl_dyn_add(id: int, type: String, pos: Vector3, title: String, zid: int) -> void:
	if raid.dyn.has(id):
		return
	raid.make_dyn(type, pos, [], title, zid, id)
	if zid >= 0 and raid.zombies.has(zid):
		(raid.zombies[zid] as Zombie).set_meta("corpse", id)

@rpc("authority", "call_remote", "reliable")
func cl_dynbatch(list: Array) -> void:
	for e in list:
		cl_dyn_add(int(e[0]), String(e[1]), e[2], String(e[3]), int(e[4]))

@rpc("authority", "call_remote", "reliable")
func cl_dyn_del(id: int) -> void:
	raid.remove_dyn(id)

@rpc("authority", "call_remote", "reliable")
func cl_open(cid: int, items: Array) -> void:
	raid.open_from_server(cid, items)

@rpc("authority", "call_remote", "reliable")
func cl_items(cid: int, items: Array) -> void:
	raid.cont_items[cid] = items
	if raid.hud:
		raid.hud.update_loot(items)

@rpc("authority", "call_remote", "reliable")
func cl_take_ok(cid: int, it: Dictionary, items: Array) -> void:
	raid.client_got_item(it)
	raid.cont_items[cid] = items
	if raid.hud:
		raid.hud.update_loot(items)

@rpc("authority", "call_remote", "reliable")
func cl_damage(amount: float, from: Vector3, src: String, infect: bool, bypass: bool) -> void:
	var p := raid.player
	if p == null or p.dead:
		return
	p.take_damage(amount, from, src, bypass)
	if infect and not p.infected:
		p.infected = true
		p.notify.emit("Você foi infectado! Use antibiótico.", Color(0.55, 0.9, 0.3))

# ───────────────────────────── RPCs: cliente → servidor ─────────────────────────────
@rpc("any_peer", "call_remote", "reliable")
func srv_ready(nick: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	nicks[id] = nick
	ready_peers[id] = true
	_proxy(id)
	cl_peers.rpc_id(id, nicks)
	for other in ready_peers:
		if other != id:
			cl_peer_join.rpc_id(other, id, nick)
	var zl: Array = []
	for z in raid.zombies.values():
		var zz := z as Zombie
		if zz.st != Zombie.S.DEAD:
			zl.append([zz.id, zz.kind, String(zz.get_meta("file", "inf_chef")), int(zz.get_meta("var", 0)), zz.global_position])
	cl_zbatch.rpc_id(id, zl)
	var dl: Array = []
	for did in raid.dyn:
		var d: Dictionary = raid.dyn[did]
		dl.append([d.id, d.type, d.pos, d.name, d.zid])
	cl_dynbatch.rpc_id(id, dl)
	cl_time.rpc_id(id, raid.raid_t)

@rpc("any_peer", "call_remote", "reliable")
func srv_open(cid: int) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if not _near_container(id, cid):
		return
	cl_open.rpc_id(id, cid, raid._items_of(cid))

@rpc("any_peer", "call_remote", "reliable")
func srv_take(cid: int, idx: int, item_id: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if not _near_container(id, cid):
		return
	var items := raid._items_of(cid)
	if idx < 0 or idx >= items.size() or String(items[idx].id) != item_id:
		cl_items.rpc_id(id, cid, items)
		return
	var it: Dictionary = items[idx]
	items.remove_at(idx)
	cl_take_ok.rpc_id(id, cid, it, items)
	if items.is_empty() and raid.dyn.has(cid) and raid.dyn[cid].type != "corpo_z":
		raid.remove_dyn(cid)

@rpc("any_peer", "call_remote", "reliable")
func srv_drop(pos: Vector3, it: Dictionary) -> void:
	if is_host:
		raid._drop_item_local(pos, it)

@rpc("any_peer", "call_remote", "reliable")
func srv_corpse(pos: Vector3, items: Array, title: String) -> void:
	if is_host:
		raid.make_dyn("corpo", pos, items, title)

@rpc("any_peer", "call_remote", "unreliable")
func srv_noise(pos: Vector3, radius: float) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	raid.make_noise(pos, clampf(radius, 0.0, 140.0), proxies.get(id))

@rpc("any_peer", "call_remote", "reliable")
func srv_hit_zombie(zid: int, wid: String, head: bool, org: Vector3) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if not _shot_ok(id, 0.7):
		return
	var pr: Remote = proxies.get(id)
	var z: Zombie = raid.zombies.get(zid)
	var d := G.item(wid)
	if pr == null or z == null or z.st == Zombie.S.DEAD or d.is_empty() or d.cat != "weapon":
		return
	if pr.global_position.distance_to(z.global_position) > 340.0:
		return
	var dmg := float(d.dmg)
	if d.get("type", "") == "pistol":
		dmg *= clampf(1.0 - maxf(pr.global_position.distance_to(z.global_position) - 30.0, 0.0) / 100.0, 0.5, 1.0)
	z.hurt(dmg, head, org, pr)

@rpc("any_peer", "call_remote", "reliable")
func srv_hit_player(victim: int, wid: String, head: bool, org: Vector3) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	_apply_pvp(id, victim, wid, head, org)

@rpc("any_peer", "call_remote", "reliable")
func srv_melee(org: Vector3, fw: Vector3, rng: float, wid: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	var pr: Remote = proxies.get(id)
	var d := G.item(wid)
	if pr == null or d.is_empty():
		return
	var dmg := float(d.dmg)
	var hits := 0
	for z in raid.zombies.values():
		var zz := z as Zombie
		if zz.st == Zombie.S.DEAD:
			continue
		var to := (zz.global_position + Vector3(0, 1.0, 0)) - org
		if to.length() > rng + 1.0 or to.normalized().dot(fw) < 0.45:
			continue
		zz.hurt(dmg, false, org, pr)
		hits += 1
		if hits >= 2:
			break

@rpc("any_peer", "call_remote", "reliable")
func srv_explode(pos: Vector3) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	raid.explosion_damage(pos, proxies.get(id))

# ───────────────────────────── RPCs: todos ─────────────────────────────
@rpc("any_peer", "call_remote", "unreliable_ordered")
func net_pstate(p: Vector3, yaw: float, pt: float, fl: int, w: String) -> void:
	if raid == null or not raid.started:
		return
	var id := multiplayer.get_remote_sender_id()
	if id == me():
		return
	var pr := _proxy(id)
	pr.visible = true
	pr.apply_state(p, yaw, pt, fl, w)

@rpc("any_peer", "call_remote", "unreliable")
func net_fx_shot(a: Vector3, b: Vector3, wid: String) -> void:
	if raid == null or not raid.started:
		return
	var id := multiplayer.get_remote_sender_id()
	raid.tracer(a, b)
	var d := G.item(wid)
	if not d.is_empty() and d.has("snd"):
		G.play3(String(d.snd), a, 0.0, float(d.get("pitch", 1.0)) * randf_range(0.97, 1.03), 260.0, 14.0)
	if proxies.has(id):
		(proxies[id] as Remote).fire()

@rpc("any_peer", "call_remote", "unreliable")
func net_fx_melee() -> void:
	var id := multiplayer.get_remote_sender_id()
	if proxies.has(id):
		(proxies[id] as Remote).fire()
		G.play3("melee_swing", (proxies[id] as Remote).global_position + Vector3(0, 1.3, 0), -4.0)

@rpc("any_peer", "call_remote", "reliable")
func net_grenade(pos: Vector3, vel: Vector3) -> void:
	if raid == null or not raid.started:
		return
	raid.spawn_grenade(pos, vel, null, true)

@rpc("any_peer", "call_remote", "reliable")
func net_died(cause: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if proxies.has(id):
		var r: Remote = proxies[id]
		r.die()
		if raid.hud:
			raid.hud.say("%s morreu (%s)." % [r.nick, cause], Color(0.9, 0.5, 0.4))

@rpc("any_peer", "call_remote", "reliable")
func net_left(extracted: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if proxies.has(id):
		var r: Remote = proxies[id]
		if raid.hud and extracted:
			raid.hud.say("%s extraiu com sucesso." % r.nick, Color(0.5, 1, 0.55))
		if extracted or not r.dead:
			r.queue_free()
			proxies.erase(id)

# ───────────────────────────── ganchos chamados pelo Raid ─────────────────────────────
func _near_container(id: int, cid: int) -> bool:
	var pr: Remote = proxies.get(id)
	if pr == null:
		return false
	var tp := Vector3.ZERO
	if raid.cont_by_id.has(cid):
		tp = raid.cont_by_id[cid].pos
	elif raid.dyn.has(cid):
		tp = raid.dyn[cid].pos
	else:
		return false
	return pr.global_position.distance_to(tp) < 8.0

func _shot_ok(id: int, min_dt: float) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	var last: float = _shot_t.get(id, -10.0)
	if now - last < 0.04:
		return false
	_shot_t[id] = now
	return true

func on_zombie_spawned(z: Zombie) -> void:
	for id in ready_peers:
		cl_zspawn.rpc_id(id, z.id, z.kind, String(z.get_meta("file", "inf_chef")), int(z.get_meta("var", 0)), z.global_position)

func on_zombie_died(z: Zombie) -> void:
	for id in ready_peers:
		cl_zdie.rpc_id(id, z.id)

func on_zombie_removed(zid: int) -> void:
	for id in ready_peers:
		cl_zdel.rpc_id(id, zid)

func on_dyn_added(d: Dictionary) -> void:
	if not is_host:
		return
	for id in ready_peers:
		cl_dyn_add.rpc_id(id, d.id, d.type, d.pos, d.name, d.zid)

func on_dyn_removed(did: int) -> void:
	if not is_host:
		return
	for id in ready_peers:
		cl_dyn_del.rpc_id(id, did)

func req_open(cid: int) -> void:
	srv_open.rpc_id(1, cid)

func req_take(cid: int, idx: int, item_id: String) -> void:
	srv_take.rpc_id(1, cid, idx, item_id)

func req_drop(pos: Vector3, it: Dictionary) -> void:
	srv_drop.rpc_id(1, pos, it)

func req_corpse(pos: Vector3, items: Array, title: String) -> void:
	srv_corpse.rpc_id(1, pos, items, title)

func send_noise(pos: Vector3, radius: float) -> void:
	srv_noise.rpc_id(1, pos, radius)

func send_explosion(pos: Vector3) -> void:
	srv_explode.rpc_id(1, pos)

func on_local_finished(extracted: bool) -> void:
	if has_peers():
		net_left.rpc(extracted)

func on_local_died(cause: String) -> void:
	if has_peers():
		net_died.rpc(cause)

func on_shot(muzzle: Vector3, end: Vector3, def: Dictionary, hit_info: Dictionary) -> void:
	if not has_peers():
		return
	net_fx_shot.rpc(muzzle, end, String(def.id))
	if not is_host and hit_info.has("z"):
		srv_hit_zombie.rpc_id(1, int(hit_info.z), String(def.id), bool(hit_info.head), muzzle)

func on_melee(org: Vector3, fw: Vector3, rng: float, wid: String) -> void:
	if not has_peers():
		return
	net_fx_melee.rpc()
	if not is_host:
		srv_melee.rpc_id(1, org, fw, rng, wid)

func on_grenade(pos: Vector3, vel: Vector3) -> void:
	if has_peers():
		net_grenade.rpc(pos, vel)

func hit_proxy(target: Node3D, dmg: float, from: Vector3, src: String, infect: bool) -> void:
	if target is Remote:
		cl_damage.rpc_id((target as Remote).peer_id, dmg, from, src, infect, false)

func _weapon_id(p: Player) -> String:
	var w: Dictionary = p.weapons[p.cur]
	return "" if w.is_empty() else String(w.id)

func shot_player(col: Node3D, _dmg: float, head: bool, org: Vector3, shooter: Player) -> void:
	if not raid.pvp or not (col is Remote):
		return
	var victim := (col as Remote).peer_id
	var w := _weapon_id(shooter)
	if is_host:
		_apply_pvp(1, victim, w, head, org)
	else:
		srv_hit_player.rpc_id(1, victim, w, head, org)

func melee_players(shooter: Player, org: Vector3, fw: Vector3, rng: float, _dmg: float) -> void:
	if not raid.pvp:
		return
	var w := _weapon_id(shooter)
	for p in alive_proxies():
		var r := p as Remote
		var to := (r.global_position + Vector3(0, 1.0, 0)) - org
		if to.length() > rng + 0.5 or to.normalized().dot(fw) < 0.5:
			continue
		if is_host:
			_apply_pvp(1, r.peer_id, w, false, org)
		else:
			srv_hit_player.rpc_id(1, r.peer_id, w, false, org)
		break

func _apply_pvp(attacker: int, victim: int, wid: String, head: bool, org: Vector3) -> void:
	if not raid.pvp:
		return
	var d := G.item(wid)
	if d.is_empty() or d.cat != "weapon" or attacker == victim:
		return
	if not _shot_ok(attacker, 0.0):
		return
	var dmg := float(d.dmg)
	if d.get("type", "") != "melee" and head:
		dmg *= 2.2
	var src := String(nicks.get(attacker, "outro jogador"))
	if victim == 1:
		if raid.player and not raid.player.dead:
			raid.player.take_damage(dmg, org, src)
			if raid.hud:
				pass
	elif proxies.has(victim):
		cl_damage.rpc_id(victim, dmg, org, src, false, false)

func explosion_players(pos: Vector3, radius: float, dmax: float, thrower: Node3D) -> void:
	# o efeito visual/sonoro é local em cada par (cada um tem a própria cópia da granada)
	for p in alive_proxies():
		var r := p as Remote
		if not raid.pvp and r != thrower:
			continue
		var d := (r.global_position + Vector3(0, 1.0, 0)).distance_to(pos)
		if d < radius:
			var f := pow(1.0 - d / radius, 0.8)
			cl_damage.rpc_id(r.peer_id, dmax * f * 0.8, pos, "granada", false, false)
