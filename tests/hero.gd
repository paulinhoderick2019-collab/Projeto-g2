extends Node
const OUT := "/tmp/claude-0/-home-claude/17bd77c7-942b-5744-8802-3b5f40ca70ea/scratchpad/"
func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
func _ready() -> void:
	var raid := Raid.new()
	add_child(raid)
	await raid.start({"seed": 1, "kit": [G.mk("faca")], "zbudget": 0, "initial": 0, "spawn_i": 0})
	raid.hud.visible = false
	var pl := raid.player
	pl.vm.visible = false
	var p0 := Vector3(-124.8, 0.13, -200.0)
	var cam := Camera3D.new()
	cam.fov = 58.0
	cam.far = 520.0
	add_child(cam)
	cam.global_position = p0 + Vector3(2.2, 1.25, 0)
	cam.rotation_degrees = Vector3(-1.0, 180.0 + 5.0, 0)
	cam.current = true
	raid.env.follow = cam
	var specs := [["walker", Vector3(-1.0, 0, 11.0), "inf_idoso", 0], ["runner", Vector3(-3.4, 0, 17.0), "inf_motoboy", 1], ["walker", Vector3(1.8, 0, 23.0), "inf_executiva", 2], ["brute", Vector3(-0.5, 0, 31.0), "inf_obreiro", 3]]
	for sp in specs:
		var z := raid.spawn_zombie(sp[0], p0 + sp[1], -1, -1, sp[2], sp[3])
		z.rotation.y = PI + randf_range(-0.5, 0.5)
		z.set_physics_process(false)
		z.actor.play("Idle" if sp[3] % 2 == 0 else "Look around", 1.0, 0.0)
	await _frames(60)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT + "hero.png")
	img.save_jpg("/home/claude/sampa-zero/assets/ui/hero.jpg", 0.88)
	print("[hero] ok ", img.get_size())
	get_tree().quit()
