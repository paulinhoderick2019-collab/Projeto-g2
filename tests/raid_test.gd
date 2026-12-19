extends Node
const OUT := "/tmp/claude-0/-home-claude/17bd77c7-942b-5744-8802-3b5f40ca70ea/scratchpad/"

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + name + ".png")
	print("[test] shot ", name)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	var raid := Raid.new()
	add_child(raid)
	var kit := [G.mk("rifle_556"), G.mk("pistola_9"), G.mk("katana"), G.mk("ammo_556", 90), G.mk("ammo_9", 30), G.mk("bandagem", 2), G.mk("granada", 2)]
	await raid.start({"seed": 1, "kit": kit, "zbudget": 0, "initial": 0, "spawn_i": 0})
	print("[test] raid pronta em ", Time.get_ticks_msec() - t0, " ms")
	var pl := raid.player
	print("[test] player pos ", pl.global_position, " hp ", pl.hp, " weapons ", pl.weapons.map(func(w): return w.get("id", "-")))
	await _frames(20)
	# aponta para a rua à frente e põe 2 infectados
	var fw := -pl.global_transform.basis.z
	var z1 := raid.spawn_zombie("walker", pl.global_position + fw * 9.0 + Vector3(1.2, 0, 0), -1, -1, "inf_chef", 0)
	var z2 := raid.spawn_zombie("runner", pl.global_position + fw * 14.0 + Vector3(-1.5, 0, 0), -1, -1, "inf_motoboy", 1)
	await _frames(30)
	await _shot("g1_idle")
	pl.want_ads = true
	await _frames(40)
	await _shot("g2_ads")
	pl.want_fire = true
	await _frames(3)
	await _shot("g3_fire")
	await _frames(40)
	pl.want_fire = false
	print("[test] z1 hp ", z1.hp, " st ", z1.st, " z2 hp ", z2.hp, " st ", z2.st, " mag ", pl.weapons[0].mag, " kills ", pl.kills)
	await _shot("g4_after")
	print("[test] total ", Time.get_ticks_msec() - t0)
	get_tree().quit()
