extends Node
# Teste de rede (anfitrião). Roda junto com mp_client.gd em outro processo.
var main: Node
var t := 0.0
var step := 0
var zid := -1
func _ready() -> void:
	main = get_parent()
	var kit := [G.mk("rifle_556"), G.mk("ammo_556", 60), G.mk("bandagem", 2)]
	main._begin({"net": "host", "port": 24590, "kit": kit, "seed": 7, "mode": "dusk", "initial": 4})
func _process(dt: float) -> void:
	var raid: Raid = main.raid
	if raid == null or not raid.started:
		return
	t += dt
	if int(t * 2.0) != int((t - dt) * 2.0) and int(t) % 2 == 0 and fmod(t, 1.0) < 0.5:
		var np: int = (raid.net as Net).proxies.size()
		var vis: int = (raid.net as Net).alive_proxies().size()
		var alive := 0
		for z in raid.zombies.values():
			if (z as Zombie).st != Zombie.S.DEAD: alive += 1
		print("[HOST t=%d] proxies=%d visiveis=%d zumbis=%d vivos=%d dyn=%d" % [int(t), np, vis, raid.zombies.size(), alive, raid.dyn.size()])
	if step == 0 and (raid.net as Net).alive_proxies().size() > 0:
		var pr: Node3D = (raid.net as Net).alive_proxies()[0]
		print("[HOST] proxy visivel em ", pr.global_position, " apelido=", (pr as Remote).nick)
		var sp: Vector3 = pr.global_position + Vector3(0, 0.3, 0) + Vector3(0, 0, 12)
		var z := raid.spawn_zombie("walker", sp)
		zid = z.id
		print("[HOST] zumbi de teste id=", zid, " em ", sp)
		step = 1
		t = 0.0
	elif step == 1:
		var z: Zombie = raid.zombies.get(zid)
		if z and z.st == Zombie.S.DEAD:
			print("[HOST] OK zumbi morto pelo cliente (hp=%.1f)" % z.hp)
			step = 2
			t = 0.0
		elif z and fmod(t, 1.0) < dt:
			print("[HOST] zumbi hp=%.1f estado=%d" % [z.hp, z.st])
	elif step == 2 and t > 6.0:
		print("[HOST] FIM dyn=", raid.dyn.size(), " proxies=", (raid.net as Net).proxies.size())
		get_tree().quit()
	if t > 150.0 and step < 2:
		print("[HOST] TIMEOUT step=", step)
		get_tree().quit()
