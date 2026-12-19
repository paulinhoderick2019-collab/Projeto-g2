extends Node3D
func _ready() -> void:
	var env := Env.new()
	add_child(env)
	env.setup("dusk", false)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	g.mesh = pm
	g.material_override = G.solid(Color(0.25, 0.25, 0.24), 0.9)
	add_child(g)
	var a := Actor.new()
	add_child(a)
	a.setup("surv_soldado")
	a.hold("fuzil")
	a.play("Rifle aim idle")
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(2.6, 1.5, 2.6)
	cam.look_at(Vector3(0, 1.25, 0))
	cam.fov = 45
	cam.current = true
	env.follow = cam
	var rots := [Vector3(0, 0, 0), Vector3(90, 0, 0), Vector3(-90, 0, 0), Vector3(0, 90, 0), Vector3(0, -90, 0), Vector3(0, 0, 90), Vector3(0, 0, -90), Vector3(0, 180, 0)]
	for i in rots.size():
		a.weapon.rotation_degrees = rots[i]
		for k in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/rot_%d.png" % i)
	get_tree().quit()
