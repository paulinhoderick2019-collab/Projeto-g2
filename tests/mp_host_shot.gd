extends Node
# Anfitrião com renderização: tira prints do jogador remoto (cliente headless).
var main: Node
var t := 0.0
var step := 0
const OUT := "/tmp/claude-0/-home-claude/17bd77c7-942b-5744-8802-3b5f40ca70ea/scratchpad/"
func _ready() -> void:
	main = get_parent()
	main._begin({"net": "host", "port": 24591, "kit": [G.mk("rifle_556"), G.mk("ammo_556", 60)], "seed": 7, "mode": "dusk", "initial": 2, "zbudget": 4})
func _shot(n: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT + n)
	print("[HOSTSHOT] salvo ", n)
func _process(dt: float) -> void:
	var raid: Raid = main.raid
	if raid == null or not raid.started:
		return
	t += dt
	var nt := raid.net as Net
	if step == 0:
		if nt.alive_proxies().size() > 0:
			var pr: Node3D = nt.alive_proxies()[0]
			var pp := pr.global_position
			raid.player.global_position = pp + Vector3(0.6, 0.3, -6.0)
			raid.player.velocity = Vector3.ZERO
			raid.player.rotation.y = PI
			raid.player.pitch = 0.0
			raid.hud.visible = true
			print("[HOSTSHOT] jogador remoto em ", pp)
			step = 1
			t = 0.0
	elif step == 1 and t > 9.0:
		_shot("mp1.png")
		step = 2
		t = 0.0
	elif step == 2 and t > 10.0:
		_shot("mp2.png")
		step = 3
		t = 0.0
	elif step == 3 and t > 6.0:
		get_tree().quit()
	if t > 400.0:
		get_tree().quit()
