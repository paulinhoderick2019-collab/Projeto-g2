extends Node
var main: Node
var t := 0.0
var step := 0
var last_hp := 100.0
var gt := 0.0
func _ready() -> void:
	main = get_parent()
	main._begin({"net": "join", "ip": "127.0.0.1", "port": 24592, "kit": [G.mk("rifle_556"), G.mk("ammo_556", 60), G.mk("granada", 2)]})
func _process(dt: float) -> void:
	var raid: Raid = main.raid
	if raid == null or not raid.started:
		return
	t += dt
	var pl := raid.player
	if absf(pl.hp - last_hp) > 1.0:
		print("[CLI] hp %.1f -> %.1f infectado=%s" % [last_hp, pl.hp, str(pl.infected)])
		last_hp = pl.hp
	if step == 0 and t > 1.0:
		# trava o jogador para o zumbi alcançá-lo
		step = 1
		t = 0.0
	elif step == 1 and t > 9.0:
		pl.hp = 100.0
		pl.infected = false
		pl.bleeding = false
		last_hp = 100.0
		print("[CLI] fase 2: aguardando para jogar granada")
		step = 2
		t = 0.0
	elif step == 2 and t > 1.5:
		# procura zumbis de teste à frente (+z) e joga a granada
		var n := 0
		for z in raid.zombies.values():
			if (z as Zombie).st != Zombie.S.DEAD: n += 1
		print("[CLI] zumbis vivos visiveis=", n)
		pl.rotation.y = PI
		pl.pitch = 0.2
		raid.spawn_grenade(pl.cam.global_position + Vector3(0, 0, 0.5), Vector3(0, 6.0, 6.5), pl)
		print("[CLI] granada lancada")
		step = 3
		t = 0.0
	elif step == 3 and t > 14.0:
		print("[CLI] hp apos granada=%.1f" % pl.hp)
		step = 4
		t = 0.0
	elif step == 4 and t > 10.0:
		print("[CLI] FIM hp=%.1f dead=%s" % [pl.hp, str(pl.dead)])
		get_tree().quit()
	if t > 200.0:
		print("[CLI] TIMEOUT step=", step)
		get_tree().quit()
