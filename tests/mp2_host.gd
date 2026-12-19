extends Node
# Teste 2 (anfitrião): zumbi ataca cliente; granada do cliente; PvP; desconexão.
var main: Node
var t := 0.0
var step := 0
var zid := -1
var zid2 := -1
func _ready() -> void:
	main = get_parent()
	main._begin({"net": "host", "port": 24592, "kit": [G.mk("rifle_556"), G.mk("ammo_556", 60), G.mk("bandagem", 2)], "seed": 7, "mode": "dusk", "initial": 0, "zbudget": 0})
func _process(dt: float) -> void:
	var raid: Raid = main.raid
	if raid == null or not raid.started:
		return
	t += dt
	var nt := raid.net as Net
	var pl := raid.player
	if step == 0 and nt.alive_proxies().size() > 0:
		var pr: Remote = nt.alive_proxies()[0]
		# zumbi perto do cliente para atacá-lo
		var z := raid.spawn_zombie("walker", pr.global_position + Vector3(0, 0.3, 1.6))
		zid = z.id
		print("[HOST] zumbi ataca cliente id=", zid)
		step = 1
		t = 0.0
	elif step == 1 and t > 7.0:
		print("[HOST] fim fase 1; zumbi vivo=", raid.zombies.has(zid) and (raid.zombies[zid] as Zombie).st != Zombie.S.DEAD)
		raid.remove_zombie(zid)
		step = 2
		t = 0.0
	elif step == 2:
		# fase 2: grupo de zumbis longe do cliente, cliente joga granada
		var pr2: Remote = nt.alive_proxies()[0] if nt.alive_proxies().size() > 0 else null
		if pr2:
			var base := pr2.global_position + Vector3(0, 0.3, 12.0)
			for k in 3:
				var zz := raid.spawn_zombie("walker", base + Vector3(k * 0.8, 0, 0))
				zz.set_meta("test_g", true)
				(zz as Zombie).hp = 40.0
			print("[HOST] 3 zumbis para a granada")
			step = 3
			t = 0.0
	elif step == 3 and t > 12.0:
		var alive := 0
		for z in raid.zombies.values():
			if (z as Zombie).has_meta("test_g") and (z as Zombie).st != Zombie.S.DEAD: alive += 1
		print("[HOST] pos-granada: zumbis de teste vivos=", alive, " (esperado 0 se a granada funcionou)")
		print("[HOST] hp host=%.1f" % pl.hp)
		step = 4
		t = 0.0
	elif step == 4 and t > 1.0:
		# PvP: host atira no cliente
		var pr3: Remote = nt.alive_proxies()[0] if nt.alive_proxies().size() > 0 else null
		if pr3:
			pl.global_position = pr3.global_position + Vector3(0, 0.1, -5.0)
			pl.rotation.y = PI
			step = 5
			t = 0.0
	elif step == 5 and t > 1.0:
		var pr4: Remote = nt.alive_proxies()[0]
		var org := pl.cam.global_position
		var tgt := pr4.global_position + Vector3(0, 1.1, 0)
		for k in 3:
			raid.player_shot(pl, org, (tgt - org).normalized(), G.item("rifle_556"))
		print("[HOST] 3 tiros PvP disparados")
		step = 6
		t = 0.0
	elif step == 6 and t > 8.0:
		print("[HOST] FIM")
		get_tree().quit()
	if t > 200.0:
		print("[HOST] TIMEOUT step=", step)
		get_tree().quit()
