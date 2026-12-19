class_name Remote
extends CharacterBody3D
# Jogador remoto (outro sobrevivente na mesma incursão). Só visual + colisão para tiros/infectados.

const MODELS := ["surv_soldado", "surv_nomade", "surv_batedora"]

var peer_id := 0
var nick := "Sobrevivente"
var dead := false
var actor: Actor
var tpos := Vector3.ZERO
var tyaw := 0.0
var pitch := 0.0
var flags := 0
var wid := ""
var speed := 0.0
var _last := Vector3.ZERO
var _fire_t := 0.0
var _have_pos := false
var _label: Label3D
var _equipped := ""

func setup(id: int, nm: String) -> void:
	peer_id = id
	nick = nm
	set_meta("peer", id)
	collision_layer = 2
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.33
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.88
	add_child(cs)
	actor = Actor.new()
	add_child(actor)
	actor.setup(MODELS[id % MODELS.size()])
	actor.rotation.y = PI
	actor.play("Idle", 1.0, 0.0)
	_label = Label3D.new()
	_label.text = nm
	_label.font = G.font_b
	_label.font_size = 40
	_label.pixel_size = 0.0045
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = 2.15
	_label.modulate = Color(0.85, 0.95, 0.8, 0.9)
	_label.no_depth_test = false
	_label.fixed_size = false
	add_child(_label)

func apply_state(p: Vector3, yaw: float, pt: float, fl: int, w: String) -> void:
	tpos = p
	tyaw = yaw
	pitch = pt
	flags = fl
	if w != wid:
		wid = w
	if not _have_pos:
		_have_pos = true
		global_position = p
		_last = p
	if (fl & 16) != 0 and not dead:
		die()

func _weapon_kind() -> String:
	if wid == "":
		return "none"
	var d := G.item(wid)
	if d.is_empty():
		return "none"
	if d.cat != "weapon":
		return "none"
	return String(d.get("type", "none"))

func _equip_visual() -> void:
	if wid == _equipped:
		return
	_equipped = wid
	if wid == "":
		actor.drop_weapon()
		return
	var d := G.item(wid)
	if d.is_empty() or not d.has("model"):
		actor.drop_weapon()
		return
	actor.hold(String(d.model), float(d.get("mscale", 1.0)))

func _process(dt: float) -> void:
	if not _have_pos:
		return
	var old := global_position
	global_position = global_position.lerp(tpos, clampf(dt * 12.0, 0.0, 1.0))
	rotation.y = lerp_angle(rotation.y, tyaw, clampf(dt * 12.0, 0.0, 1.0))
	var v := (global_position - old) / maxf(dt, 0.0001)
	v.y = 0.0
	speed = lerpf(speed, v.length(), clampf(dt * 8.0, 0.0, 1.0))
	_equip_visual()
	if dead:
		return
	_fire_t = maxf(0.0, _fire_t - dt)
	if _fire_t > 0.0:
		return
	var wk := _weapon_kind()
	var crouch := (flags & 1) != 0
	var sprint := (flags & 2) != 0
	var moving := speed > 0.4
	var key := "Idle"
	if crouch:
		key = "Crouch walk (aiming)" if moving else "Crouch aim idle"
	elif moving:
		match wk:
			"rifle": key = "Rifle run" if (sprint or speed > 4.0) else "Rifle walk (aiming)"
			"pistol": key = "Pistol run" if (sprint or speed > 4.0) else "Pistol walk"
			_: key = "Run" if (sprint or speed > 4.0) else "Walk"
	else:
		match wk:
			"rifle": key = "Rifle aim idle" if (flags & 4) != 0 else "Rifle idle (low ready)"
			"pistol": key = "Pistol aim" if (flags & 4) != 0 else "Pistol idle (low ready)"
			"melee": key = "Sword idle (guard)"
			_: key = "Idle"
	actor.play(key, 1.0, 0.2)

func fire() -> void:
	if dead:
		return
	var wk := _weapon_kind()
	var t := 0.0
	if wk == "rifle":
		t = actor.restart("Rifle fire (single)", 1.0, 0.05)
	elif wk == "pistol":
		t = actor.restart("Pistol fire", 1.0, 0.05)
	elif wk == "melee":
		t = actor.restart("Sword slash", 1.2, 0.05)
	_fire_t = minf(t, 0.35)
	if actor.weapon:
		actor.weapon.fire_kick()

func die() -> void:
	if dead:
		return
	dead = true
	collision_layer = 0
	actor.restart("Rifle death (fall backward)", 1.0, 0.05)
	if _label:
		_label.visible = false
