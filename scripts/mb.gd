class_name MB
extends RefCounted
## Construtor de malha: quads/caixas com UV planar em metros (texturas PBR seamless) e coleta de colisão.

var surf := {}
var col := PackedVector3Array()
var aabb := AABB()
var _first := true
var xf := Transform3D.IDENTITY
var use_xf := false

func set_xf(pos: Vector3, yaw := 0.0) -> void:
	xf = Transform3D(Basis(Vector3.UP, yaw), pos)
	use_xf = true

func clear_xf() -> void:
	xf = Transform3D.IDENTITY
	use_xf = false


func _s(key: String) -> Dictionary:
	if not surf.has(key):
		surf[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "t": PackedFloat32Array(), "uv": PackedVector2Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	return surf[key]

func _grow(p: Vector3) -> void:
	if _first:
		aabb = AABB(p, Vector3.ZERO)
		_first = false
	else:
		aabb = aabb.expand(p)

static func tile_of(key: String) -> Vector2:
	var t = G.tiles.get(G.ALIAS.get(key, [key])[0], null)
	if t == null:
		return Vector2(4, 4)
	return Vector2(t[0], t[1])

## a,b,c,d em sentido anti-horário visto de frente.
func quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint := Color.WHITE, collide := false, uvscale := Vector2.ONE) -> void:
	if use_xf:
		a = xf * a
		b = xf * b
		c = xf * c
		d = xf * d
	var n := (b - a).cross(d - a)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	var s := _s(key)
	var tl := tile_of(key)
	tl = Vector2(tl.x / uvscale.x, tl.y / uvscale.y)
	var base: int = s.v.size()
	var an := n.abs()
	var T := Vector3.RIGHT
	var w := 1.0
	var mode := 0
	if an.y >= an.x and an.y >= an.z:
		mode = 0
		w = 1.0 if n.y > 0 else -1.0
	elif an.z >= an.x:
		mode = 1 if n.z > 0 else 2
		T = Vector3.RIGHT if n.z > 0 else Vector3.LEFT
	else:
		mode = 3 if n.x > 0 else 4
		T = Vector3.FORWARD if n.x > 0 else Vector3.BACK
	for p in [a, b, c, d]:
		var uv := Vector2()
		match mode:
			0: uv = Vector2(p.x / tl.x, p.z / tl.y)
			1: uv = Vector2(p.x / tl.x, -p.y / tl.y)
			2: uv = Vector2(-p.x / tl.x, -p.y / tl.y)
			3: uv = Vector2(-p.z / tl.x, -p.y / tl.y)
			4: uv = Vector2(p.z / tl.x, -p.y / tl.y)
		s.v.append(p)
		s.n.append(n)
		s.uv.append(uv)
		s.c.append(tint)
		s.t.append_array([T.x, T.y, T.z, w])
		_grow(p)
	s.i.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
	if collide:
		col.append_array([a, c, b, a, d, c])

func tri(key: String, a: Vector3, b: Vector3, c: Vector3, tint := Color.WHITE, collide := false) -> void:
	if use_xf:
		a = xf * a
		b = xf * b
		c = xf * c
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	var s := _s(key)
	var tl := tile_of(key)
	var base: int = s.v.size()
	var an := n.abs()
	var T := Vector3.RIGHT
	for p in [a, b, c]:
		var uv := Vector2()
		if an.y >= an.x and an.y >= an.z:
			uv = Vector2(p.x / tl.x, p.z / tl.y)
		elif an.z >= an.x:
			uv = Vector2(p.x * signf(n.z) / tl.x, -p.y / tl.y)
			T = Vector3.RIGHT * signf(n.z)
		else:
			uv = Vector2(-p.z * signf(n.x) / tl.x, -p.y / tl.y)
			T = Vector3.BACK * -signf(n.x)
		s.v.append(p)
		s.n.append(n)
		s.uv.append(uv)
		s.c.append(tint)
		s.t.append_array([T.x, T.y, T.z, 1.0])
		_grow(p)
	s.i.append_array([base, base + 2, base + 1])
	if collide:
		col.append_array([a, c, b])

## caixa alinhada aos eixos. keys: side, top, bottom (chaves de material). skip: faces a omitir ("+x","-x","+y","-y","+z","-z").
func box(mn: Vector3, mx: Vector3, side: String, top := "", bottom := "", tint := Color.WHITE, collide := true, skip: Array = []) -> void:
	if mx.x - mn.x < 0.0001 or mx.y - mn.y < 0.0001 or mx.z - mn.z < 0.0001:
		return
	if top == "":
		top = side
	if bottom == "":
		bottom = side
	var x0 := mn.x
	var y0 := mn.y
	var z0 := mn.z
	var x1 := mx.x
	var y1 := mx.y
	var z1 := mx.z
	if not "+z" in skip:
		quad(side, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), tint, collide)
	if not "-z" in skip:
		quad(side, Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), tint, collide)
	if not "+x" in skip:
		quad(side, Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), tint, collide)
	if not "-x" in skip:
		quad(side, Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), tint, collide)
	if not "+y" in skip:
		quad(top, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0), tint, collide)
	if not "-y" in skip:
		quad(bottom, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1), tint, collide)

func boxc(center: Vector3, size: Vector3, side: String, top := "", bottom := "", tint := Color.WHITE, collide := true, skip: Array = []) -> void:
	box(center - size * 0.5, center + size * 0.5, side, top, bottom, tint, collide, skip)

## prisma inclinado (rampa): base retangular x0..x1 / z0..z1, altura em z0 = ya, em z1 = yb (inclinação no eixo Z) ou eixo X
func ramp_x(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, thick: float, top: String, side: String, tint := Color.WHITE) -> void:
	# desce/sobe ao longo de X; espessura 'thick' abaixo
	var a := Vector3(x0, y0, z1)
	var b := Vector3(x1, y1, z1)
	var c := Vector3(x1, y1, z0)
	var d := Vector3(x0, y0, z0)
	quad(top, a, b, c, d, tint, true)
	# lado +z
	quad(side, Vector3(x0, y0 - thick, z1), Vector3(x1, y1 - thick, z1), b, a, tint, true)
	quad(side, Vector3(x1, y1 - thick, z0), Vector3(x0, y0 - thick, z0), d, c, tint, true)
	# baixo
	quad(side, Vector3(x0, y0 - thick, z0), Vector3(x1, y1 - thick, z0), Vector3(x1, y1 - thick, z1), Vector3(x0, y0 - thick, z1), tint, true)
	# testas
	quad(side, Vector3(x0, y0 - thick, z0), Vector3(x0, y0 - thick, z1), a, d, tint, true)
	quad(side, Vector3(x1, y1 - thick, z1), Vector3(x1, y1 - thick, z0), c, b, tint, true)


## quad com UV explícito 0..1 (cartões de vegetação, decals).
func card(key: String, center: Vector3, right: Vector3, up: Vector3, tint := Color.WHITE, flip := false) -> void:
	var a := center - right - up
	var b := center + right - up
	var c := center + right + up
	var d := center - right + up
	if use_xf:
		a = xf * a
		b = xf * b
		c = xf * c
		d = xf * d
	var n := (b - a).cross(d - a)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	var s := _s(key)
	var base: int = s.v.size()
	var u0 := 1.0 if flip else 0.0
	var u1 := 0.0 if flip else 1.0
	var uvs := [Vector2(u0, 1), Vector2(u1, 1), Vector2(u1, 0), Vector2(u0, 0)]
	var i := 0
	for p in [a, b, c, d]:
		s.v.append(p)
		s.n.append(n)
		s.uv.append(uvs[i])
		s.c.append(tint)
		s.t.append_array([1, 0, 0, 1])
		_grow(p)
		i += 1
	s.i.append_array([base, base + 2, base + 1, base, base + 3, base + 2])

## cilindro/prisma vertical (base em 'pos').
func cyl(pos: Vector3, r: float, h: float, sides: int, side: String, top := "", tint := Color.WHITE, collide := false, r2 := -1.0) -> void:
	if top == "":
		top = side
	if r2 < 0.0:
		r2 = r
	var prev := Vector2(r, 0)
	var prev2 := Vector2(r2, 0)
	var ctop := pos + Vector3(0, h, 0)
	for k in range(1, sides + 1):
		var ang := TAU * k / sides
		var cur := Vector2(cos(ang), sin(ang)) * r
		var cur2 := Vector2(cos(ang), sin(ang)) * r2
		# face lateral entre prev e cur (visto de fora, anti-horário)
		var a := pos + Vector3(cur.x, 0, cur.y)
		var b := pos + Vector3(prev.x, 0, prev.y)
		var c := pos + Vector3(prev2.x, h, prev2.y)
		var d := pos + Vector3(cur2.x, h, cur2.y)
		quad(side, a, b, c, d, tint, collide)
		if r2 > 0.001:
			tri(top, ctop, d, c, tint, false)
		prev = cur
		prev2 = cur2

## caixa de colisão apenas (sem visual).
func colbox(mn: Vector3, mx: Vector3) -> void:
	var p := [Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mn.x, mn.y, mx.z),
		Vector3(mn.x, mx.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z)]
	if use_xf:
		for i in 8:
			p[i] = xf * p[i]
	var f := [[0, 1, 2, 3], [4, 7, 6, 5], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]
	for q in f:
		col.append_array([p[q[0]], p[q[1]], p[q[2]], p[q[0]], p[q[2]], p[q[3]]])
	for i in 8:
		_grow(p[i]) if false else null

func matkey(key: String) -> Material:
	if key.begins_with("#"):
		return G.solid(Color(key))
	if key.begins_with("veg:"):
		return G.alpha_mat("res://assets/veg/%s.png" % key.substr(4), Color.WHITE, true, 0.5)
	if key.begins_with("dec:"):
		return G.decal_mat(key.substr(4))
	if key == "road":
		return G.ground_mat(true)
	if key == "calcada":
		return G.ground_mat(false)
	return G.mat(key)

func build(mesh_in: ArrayMesh = null) -> ArrayMesh:
	var m := mesh_in if mesh_in else ArrayMesh.new()
	for key in surf.keys():
		var s: Dictionary = surf[key]
		if s.v.size() == 0:
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = s.v
		arr[Mesh.ARRAY_NORMAL] = s.n
		arr[Mesh.ARRAY_TANGENT] = s.t
		arr[Mesh.ARRAY_COLOR] = s.c
		arr[Mesh.ARRAY_TEX_UV] = s.uv
		arr[Mesh.ARRAY_INDEX] = s.i
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(m.get_surface_count() - 1, matkey(key))
		m.surface_set_name(m.get_surface_count() - 1, key)
	return m

func collision() -> ConcavePolygonShape3D:
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(col)
	return sh

func node(parent: Node, cast_shadow := true, vis_end := 0.0) -> StaticBody3D:
	var mi := MeshInstance3D.new()
	mi.mesh = build()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = 20.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(mi)
	if col.size() >= 3:
		var cs := CollisionShape3D.new()
		cs.shape = collision()
		body.add_child(cs)
	parent.add_child(body)
	return body
