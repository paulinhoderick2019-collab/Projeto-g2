class_name Actor
extends Node3D
# Personagem com esqueleto e animações (infectados e sobreviventes).

static var _packs := {}
var model: Node3D
var ap: AnimationPlayer
var skel: Skeleton3D
var cur := ""
var _names: Array = []
var _cache := {}
var hand: BoneAttachment3D
var weapon: Weap
var meshes: Array[MeshInstance3D] = []

func setup(file: String, infected := false, variant := 0) -> Actor:
	var ps: PackedScene = _packs.get(file)
	if ps == null:
		ps = load("res://assets/characters/%s.glb" % file)
		_packs[file] = ps
	model = ps.instantiate()
	add_child(model)
	ap = model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	var st: Array = [model]
	while st.size() > 0:
		var x: Node = st.pop_back()
		for c in x.get_children():
			st.append(c)
		if x is Skeleton3D:
			skel = x
		elif x is MeshInstance3D:
			meshes.append(x)
	if ap:
		for a in ap.get_animation_list():
			var an := ap.get_animation(a)
			var low := String(a).to_lower()
			if low.begins_with("idle") or low.contains("walk") or low.begins_with("run") or low.contains("run") or low.contains("aim idle") or low.contains("low ready") or low.begins_with("look") or low.contains("guard"):
				an.loop_mode = Animation.LOOP_LINEAR
			else:
				an.loop_mode = Animation.LOOP_NONE
			_names.append(String(a))
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	if infected:
		_style_infected(variant)
	return self

func _style_infected(v: int) -> void:
	var sicks: Array[Color] = [Color(0.80, 0.86, 0.74), Color(0.76, 0.82, 0.72), Color(0.86, 0.80, 0.72), Color(0.72, 0.80, 0.76)]
	var sick: Color = sicks[v % 4]
	for mi in meshes:
		var m := mi.mesh
		if m == null:
			continue
		for s in m.get_surface_count():
			var mt := mi.get_active_material(s)
			if mt is StandardMaterial3D:
				var d := (mt as StandardMaterial3D).duplicate() as StandardMaterial3D
				var nm := String(d.resource_name).to_lower()
				if nm.contains("eye") or nm.contains("olho") or nm.contains("teeth") or nm.contains("lash"):
					pass
				elif nm.contains("skin") or nm.contains("body") or nm.contains("face") or nm.contains("head") or nm.contains("pele"):
					d.albedo_color = sick
					d.roughness = 0.75
				else:
					d.albedo_color = Color(0.7, 0.66, 0.62)
					d.roughness = maxf(d.roughness, 0.8)
				mi.set_surface_override_material(s, d)

func find_anim(key: String) -> String:
	if _cache.has(key):
		return _cache[key]
	var k := key.to_lower()
	var best := ""
	for n in _names:
		if n.to_lower() == k:
			best = n
			break
	if best == "":
		for n in _names:
			if n.to_lower().begins_with(k):
				best = n
				break
	if best == "":
		for n in _names:
			if n.to_lower().contains(k):
				best = n
				break
	_cache[key] = best
	return best

func play(key: String, speed := 1.0, blend := 0.2) -> float:
	if ap == null:
		return 0.0
	var n := find_anim(key)
	if n == "":
		return 0.0
	if n != cur:
		cur = n
		ap.play(n, blend)
	ap.speed_scale = speed
	return ap.get_animation(n).length / maxf(speed, 0.01)

func restart(key: String, speed := 1.0, blend := 0.1) -> float:
	cur = ""
	return play(key, speed, blend)

func is_playing_one_shot() -> bool:
	if ap == null or not ap.is_playing():
		return false
	return ap.get_animation(cur).loop_mode == Animation.LOOP_NONE

func set_head_visible(v: bool) -> void:
	for mi in meshes:
		var n := String(mi.name).to_lower()
		if n.contains("hair") or n.contains("cabelo") or n.contains("head") or n.contains("eye") or n.contains("teeth") or n.contains("lash") or n.contains("beard") or n.contains("hat") or n.contains("helmet") or n.contains("cap"):
			mi.visible = v

func hold(wn: String, mscale := 1.0) -> void:
	if skel == null:
		return
	if hand == null:
		hand = BoneAttachment3D.new()
		hand.bone_name = "RightHand"
		skel.add_child(hand)
	if weapon:
		weapon.queue_free()
	weapon = Weap.new().setup(wn, mscale)
	hand.add_child(weapon)
	weapon.rotation_degrees = Vector3(0, -90, 0)
	weapon.position = Vector3(0, 0, 0)

func drop_weapon() -> void:
	if weapon:
		weapon.queue_free()
		weapon = null
