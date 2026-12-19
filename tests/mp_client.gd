extends Node
var main: Node
var t := 0.0
var step := 0
var open_done := false
func _ready() -> void:
	main = get_parent()
	var kit := [G.mk("rifle_556"), G.mk("ammo_556", 60), G.mk("bandagem", 2)]
	main._begin({"net": "join", "ip": "127.0.0.1", "port": 24590, "kit": kit})
func _process(dt: float) -> void:
	var raid: Raid = main.raid
	if raid == null or not raid.started:
		return
	t += dt
	var pl := raid.player
	if fmod(t, 2.0) < dt:
		var alive := 0
		for z in raid.zombies.values():
			if (z as Zombie).st != Zombie.S.DEAD: alive += 1
		print("[CLI t=%d] proxies=%d visiveis=%d zumbis=%d seed=%d raid_t=%.1f spawn=%s" % [int(t), (raid.net as Net).proxies.size(), (raid.net as Net).alive_proxies().size(), alive, raid.seed_v, raid.raid_t, str(pl.global_position)])
	if step == 0 and t > 4.0:
		# procura o zumbi de teste (mais próximo)
		var best: Zombie = null
		var bd := 1e9
		for z in raid.zombies.values():
			var zz := z as Zombie
			if zz.st == Zombie.S.DEAD: continue
			var d := zz.global_position.distance_to(pl.global_position)
			if d < bd and d < 25.0:
				bd = d
				best = zz
		if best:
			print("[CLI] zumbi visto id=%d dist=%.1f puppet=%s" % [best.id, bd, str(best.puppet)])
			step = 1
			t = 0.0
			set_meta("tz", best.id)
	elif step == 1 and t > 0.5:
		var z: Zombie = raid.zombies.get(int(get_meta("tz")))
		if z == null or z.st == Zombie.S.DEAD:
			print("[CLI] OK zumbi morreu (visto no cliente)")
			step = 2
			t = 0.0
			return
		var org := pl.cam.global_position
		var tgt := z.global_position + Vector3(0, 1.0, 0)
		var def := G.item("rifle_556")
		raid.player_shot(pl, org, (tgt - org).normalized(), def)
		t = 0.3
	elif step == 2 and t > 1.0:
		# container: vai até o mais próximo e abre
		var best: Dictionary = {}
		var bd2 := 1e9
		for c in raid.city.containers:
			var d2: float = (c.pos as Vector3).distance_to(pl.global_position)
			if d2 < bd2:
				bd2 = d2
				best = c
		print("[CLI] container %d (%s) a %.1f m" % [best.id, best.name, bd2])
		pl.global_position = (best.pos as Vector3) + Vector3(0, 1.0, 1.2)
		pl.velocity = Vector3.ZERO
		raid.hud.close_panel()
		set_meta("cid", int(best.id))
		step = 25
		t = 0.0
	elif step == 25 and t > 1.0:
		raid._open_container(int(get_meta("cid")))
		step = 3
		t = 0.0
	elif step == 3 and t > 1.5:
		var n := raid.hud.loot_items.size() if raid.hud.panel else -1
		print("[CLI] painel aberto itens=", n)
		var before := pl.all_items().size()
		raid._take_all(int(get_meta("cid")))
		set_meta("before", before)
		step = 4
		t = 0.0
	elif step == 4 and t > 1.5:
		print("[CLI] itens antes=%d depois=%d" % [int(get_meta("before")), pl.all_items().size()])
		pl.take_damage(9999.0, pl.global_position, "teste", true)
		step = 5
		t = 0.0
	elif step == 5 and t > 6.0:
		print("[CLI] FIM dyn=", raid.dyn.size(), " ended=", raid.ended)
		get_tree().quit()
	if t > 150.0 and step < 5:
		print("[CLI] TIMEOUT step=", step)
		get_tree().quit()
