extends Node3D
func _ready() -> void:
	var env := Env.new()
	add_child(env)
	env.setup("dusk", false)
	var names := ["fuzil", "rifle_caca", "katana", "facao", "pistola"]
	for i in names.size():
		var m: Node3D = (load("res://assets/weapons_user/%s.glb" % names[i]) as PackedScene).instantiate()
		m.rotation_degrees = Vector3(0, 90, 0)
		m.position = Vector3(0, 0.62 - i * 0.31, 0.25)   # centraliza ~ (x de -0.3..0.7 => z de 0.3..-0.7)
		add_child(m)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(3.0, 0.0, -0.1)
	cam.rotation_degrees = Vector3(0, 90, 0)
	cam.fov = 38
	cam.current = true
	env.follow = cam
	for k in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/weap.png")
	get_tree().quit()
