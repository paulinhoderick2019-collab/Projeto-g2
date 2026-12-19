class_name Zombie
extends CharacterBody3D
# Infectado: percepção por visão/audição, perseguição por A*, ataque corpo a corpo. Em clientes de rede é só visual.

enum S { IDLE, WANDER, INVESTIGATE, CHASE, ATTACK, STAGGER, DEAD }

const MODELS := ["inf_chef", "inf_enfermeira", "inf_executiva", "inf_idoso", "inf_motoboy", "inf_obreiro", "inf_seguranca"]
const GRAVITY := 18.0

var raid: Node
var id := 0
var kind := "walker"
var model_file := ""
var variant := 0
var hp := 70.0
var hp_max := 70.0
var st: int = S.IDLE
var actor: Actor
var walk_speed := 0.9
var chase_speed := 2.2
var chase_anim := "Walk"
var chase_anim_speed := 1.5
var dmg := 14.0
var reach := 1.5
var scale_f := 1.0
var head_y := 1.5
var puppet := false
var target: Node3D
var last_known := Vector3.ZERO
var path := PackedVector3Array()
var path_i := 0
var repath_t := 0.0
var atk_cd := 0.0
var atk_t := 0.0
var _atk_hit := false
var stagger_t := 0.0
var home := Vector3.ZERO
var wander_t := 2.0
var alert := 0.0
var perc_t := 0.0
var lost_t := 0.0
var groan_t := 6.0
var _stuck_t := 0.0
var _last_p := Vector3.ZERO
var net_pos := Vector3.ZERO
var net_yaw := 0.0
var net_state := 0
var dead_t := 0.0
var lod_far := false
var _shape: CollisionShape3D

func setup(k: String, file: String, var_i: int, pos: Vector3, is_puppet := false) -> void:
	kind = k
	model_file = file
	variant = var_i
	puppet = is_puppet
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	floor_snap_length = 0.4
	match k:
		"runner":
			hp_max = 55.0
			walk_speed = 1.1
			chase_speed = 5.2
			chase_anim = "Run"
			chase_anim_speed = 1.15
			dmg = 11.0
		"brute":
			hp_max = 320.0
			walk_speed = 0.9
			chase_speed = 3.2
			chase_anim = "Walk"
			chase_anim_speed = 1.9
			dmg = 38.0
			scale_f = 1.16
			reach = 1.8
		_:
			hp_max = 70.0 + randf() * 25.0
			walk_speed = 0.8 + randf() * 0.3
			chase_speed = 2.0 + randf() * 0.7
			chase_anim = "Walk"
			chase_anim_speed = 1.6
			dmg = 13.0
	hp = hp_max
	head_y = 1.55 * scale_f
	var cs := CapsuleShape3D.new()
	cs.radius = 0.32 * scale_f
	cs.height = 1.72 * scale_f
	_shape = CollisionShape3D.new()
	_shape.shape = cs
	_shape.position.y = 0.86 * scale_f
	add_child(_shape)
	actor = Actor.new()
	add_child(actor)
	actor.setup(file, true, var_i)
	actor.rotation.y = PI
	actor.scale = Vector3.ONE * scale_f
	global_position = pos
	home = pos
	rotation.y = randf() * TAU
	net_pos = pos
	groan_t = randf_range(3.0, 14.0)
	wander_t = randf_range(1.0, 5.0)
	if puppet:
		collision_mask = 1
	actor.play("Idle", randf_range(0.85, 1.1), 0.0)
	if actor.ap:
		actor.ap.seek(randf() * 3.0, true)

func state_code() -> int:
	match st:
		S.IDLE: return 0
		S.WANDER, S.INVESTIGATE: return 1
		S.CHASE: return 2
		S.ATTACK: return 3
		S.STAGGER: return 4
		S.DEAD: return 5
	return 0

# ─────────────────────────── dano ───────────────────────────
func hurt(amount: float, head: bool, from: Vector3, attacker: Node3D = null) -> bool:
	if st == S.DEAD:
		return false
	var d := amount * (2.4 if head else 1.0)
	hp -= d
	if raid:
		G.play3(G.pick("zombie_hurt", 2), global_position + Vector3(0, 1.4, 0), -2.0, randf_range(0.85, 1.1))
	if hp <= 0.0:
		die(from)
		return true
	if attacker:
		target = attacker
		last_known = attacker.global_position
		if st != S.ATTACK and st != S.CHASE:
			_alert_chase()
	if d > hp_max * 0.28 or (head and randf() < 0.6) or randf() < 0.12:
		if kind != "brute" or d > hp_max * 0.15:
			_stagger(from)
	return false

func _stagger(from: Vector3) -> void:
	st = S.STAGGER
	stagger_t = 0.8
	var local := to_local(from)
	actor.restart("Hit from back" if local.z > 0.0 else "Hit from front", 1.0, 0.05)
	velocity.x = 0.0
	velocity.z = 0.0

func die(from: Vector3) -> void:
	st = S.DEAD
	collision_layer = 0
	collision_mask = 1
	var local := to_local(from)
	actor.restart("Death (fall backward)" if local.z < 0.0 else "Death (fall forward)", 1.0, 0.05)
	G.play3(G.pick("zombie_die", 2), global_position + Vector3(0, 1.0, 0), 0.0)
	dead_t = 0.0
	if raid:
		raid.zombie_died(self)

func hear(pos: Vector3, radius: float, src: Node3D) -> void:
	if puppet or st == S.DEAD or st == S.STAGGER:
		return
	var d := global_position.distance_to(pos)
	if d > radius:
		return
	if st == S.CHASE or st == S.ATTACK:
		return
	if d < radius * 0.45 and src:
		target = src
		last_known = pos
		_alert_chase()
	else:
		last_known = pos
		st = S.INVESTIGATE
		path = PackedVector3Array()
		repath_t = 0.0

func _alert_chase() -> void:
	if st == S.CHASE or st == S.ATTACK:
		return
	st = S.CHASE
	lost_t = 0.0
	repath_t = 0.0
	G.play3(G.pick("zombie_alert", 2), global_position + Vector3(0, 1.6, 0), 2.0, randf_range(0.85, 1.1), 90.0)
	groan_t = randf_range(5.0, 9.0)

# ─────────────────────────── ciclo ───────────────────────────
func _physics_process(dt: float) -> void:
	if puppet:
		_puppet(dt)
		return
	if st == S.DEAD:
		dead_t += dt
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y -= GRAVITY * dt
		move_and_slide()
		return
	atk_cd = maxf(0.0, atk_cd - dt)
	perc_t -= dt
	groan_t -= dt
	if perc_t <= 0.0:
		perc_t = 0.28 + randf() * 0.1
		_perceive()
	if groan_t <= 0.0:
		groan_t = randf_range(6.0, 14.0)
		G.play3(G.pick("zombie_idle", 4), global_position + Vector3(0, 1.6, 0), -3.0, randf_range(0.8, 1.1), 60.0)
	match st:
		S.IDLE, S.WANDER:
			_wander(dt)
		S.INVESTIGATE:
			_investigate(dt)
		S.CHASE:
			_chase(dt)
		S.ATTACK:
			_attack(dt)
		S.STAGGER:
			stagger_t -= dt
			velocity.x = move_toward(velocity.x, 0.0, 12.0 * dt)
			velocity.z = move_toward(velocity.z, 0.0, 12.0 * dt)
			if stagger_t <= 0.0:
				st = S.CHASE if target else S.IDLE
	velocity.y = (velocity.y - GRAVITY * dt) if not is_on_floor() else -0.5
	move_and_slide()
	_step_up()

func _puppet(dt: float) -> void:
	global_position = global_position.lerp(net_pos, clampf(dt * 10.0, 0.0, 1.0))
	rotation.y = lerp_angle(rotation.y, net_yaw, clampf(dt * 10.0, 0.0, 1.0))
	if net_state == 5 and st != S.DEAD:
		st = S.DEAD
		collision_layer = 0
		actor.restart("Death (fall backward)", 1.0, 0.05)
		return
	if st == S.DEAD:
		return
	match net_state:
		0: actor.play("Idle", 1.0, 0.25)
		1: actor.play("Slouch walk", 1.0, 0.25)
		2: actor.play(chase_anim, chase_anim_speed, 0.2)
		3: actor.play("Punch", 1.0, 0.1)
		4: actor.play("Hit from front", 1.0, 0.05)

func _step_up() -> void:
	if not is_on_wall() or not is_on_floor():
		return
	var mvv := Vector3(velocity.x, 0, velocity.z)
	if mvv.length() < 0.2:
		return
	mvv = mvv.normalized() * 0.2
	for h in [0.2, 0.35]:
		var up := Transform3D(global_transform.basis, global_position + Vector3(0, h, 0))
		if not test_move(up, mvv):
			global_position.y += h
			global_position += mvv * 0.5
			return

func _face(dir: Vector3, dt: float, rate := 6.0) -> void:
	if dir.length() < 0.01:
		return
	var ty := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, ty, clampf(dt * rate, 0.0, 1.0))

func _perceive() -> void:
	if raid == null:
		return
	var best: Node3D = null
	var best_d := 1e9
	var head := global_position + Vector3(0, head_y, 0)
	for p in raid.targets():
		var pp: Vector3 = p.global_position
		var d := head.distance_to(pp + Vector3(0, 1.4, 0))
		if d > 46.0:
			continue
		var vis_r := 22.0 * float(raid.vision_mult(p))
		var seen := false
		if d < 2.6:
			seen = _los(head, p)
		elif d < vis_r:
			var to := (pp - global_position)
			to.y = 0.0
			var fw := -global_transform.basis.z
			if to.normalized().dot(fw) > cos(deg_to_rad(75.0)) or st == S.CHASE:
				seen = _los(head, p)
		if seen and d < best_d:
			best_d = d
			best = p
	if best:
		target = best
		last_known = best.global_position
		lost_t = 0.0
		if st == S.IDLE or st == S.WANDER or st == S.INVESTIGATE:
			alert += 0.55 if best_d > 6.0 else 1.1
			if alert >= 1.0:
				alert = 0.0
				_alert_chase()
	else:
		alert = maxf(0.0, alert - 0.15)
		if st == S.CHASE:
			lost_t += 0.3
			if lost_t > 7.0:
				st = S.INVESTIGATE
				path = PackedVector3Array()
				target = null

func _los(from: Vector3, p: Node3D) -> bool:
	var to: Vector3 = p.global_position + Vector3(0, 1.3, 0)
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.is_empty()

func _follow(dest: Vector3, speed: float, dt: float, anim: String, anim_speed: float) -> bool:
	# segue caminho A*; retorna true ao chegar
	repath_t -= dt
	var here := global_position
	if repath_t <= 0.0 or path.size() == 0:
		repath_t = 0.8 + randf() * 0.3
		var direct := false
		if here.distance_to(dest) < 9.0:
			var q := PhysicsRayQueryParameters3D.create(here + Vector3(0, 0.9, 0), dest + Vector3(0, 0.9, 0), 1)
			direct = get_world_3d().direct_space_state.intersect_ray(q).is_empty()
		if direct:
			path = PackedVector3Array([dest])
		else:
			path = raid.city.path(here, dest)
		path_i = 0
	var wp := dest
	if path.size() > 0 and path_i < path.size():
		wp = path[path_i]
		wp.y = here.y
		if Vector2(here.x - wp.x, here.z - wp.z).length() < 0.9:
			path_i += 1
			if path_i >= path.size():
				wp = dest
			else:
				wp = path[path_i]
	var dir := wp - here
	dir.y = 0.0
	var dist_final := Vector2(here.x - dest.x, here.z - dest.z).length()
	if dist_final < 1.0:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * dt)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * dt)
		return true
	dir = dir.normalized()
	velocity.x = move_toward(velocity.x, dir.x * speed, 18.0 * dt)
	velocity.z = move_toward(velocity.z, dir.z * speed, 18.0 * dt)
	_face(dir, dt)
	actor.play(anim, anim_speed, 0.25)
	# travado?
	if here.distance_to(_last_p) < 0.03 * dt * 60.0:
		_stuck_t += dt
		if _stuck_t > 1.2:
			_stuck_t = 0.0
			path = PackedVector3Array()
			velocity += Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
	else:
		_stuck_t = 0.0
	_last_p = here
	return false

func _wander(dt: float) -> void:
	wander_t -= dt
	if st == S.WANDER:
		var arrived := _follow(last_known, walk_speed, dt, "Slouch walk", 1.0 if kind != "brute" else 0.9)
		if arrived or wander_t < -12.0:
			st = S.IDLE
			wander_t = randf_range(3.0, 9.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * dt)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * dt)
		actor.play("Idle" if randf() > 0.0 else "Look around", 1.0, 0.3)
		if wander_t <= 0.0 and randf() < 0.5:
			var o := Vector3(randf_range(-14, 14), 0, randf_range(-14, 14))
			last_known = home + o
			st = S.WANDER
			wander_t = 0.0
			path = PackedVector3Array()
		elif wander_t <= 0.0:
			wander_t = randf_range(3.0, 8.0)

func _investigate(dt: float) -> void:
	var arrived := _follow(last_known, walk_speed * 1.7, dt, "Walk", 1.15)
	if arrived:
		wander_t = randf_range(2.0, 5.0)
		home = global_position
		st = S.IDLE

func _chase(dt: float) -> void:
	if target == null or not is_instance_valid(target) or ("dead" in target and target.dead):
		target = null
		st = S.INVESTIGATE
		return
	var tp: Vector3 = target.global_position
	var d := Vector2(global_position.x - tp.x, global_position.z - tp.z).length()
	var dy := absf(global_position.y - tp.y)
	if d < reach * 0.95 and dy < 2.2 and atk_cd <= 0.0:
		st = S.ATTACK
		atk_t = 0.9 if kind != "brute" else 1.6
		_atk_hit = false
		actor.restart("Punch" if kind != "brute" else "Punch combo", 1.0, 0.08)
		G.play3(G.pick("zombie_attack", 3), global_position + Vector3(0, 1.5, 0), 0.0, randf_range(0.9, 1.1), 50.0)
		velocity.x = 0.0
		velocity.z = 0.0
		_face(tp - global_position, 1.0, 100.0)
		return
	if d < reach * 0.9:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * dt)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * dt)
		_face(tp - global_position, dt, 10.0)
		actor.play("Idle", 1.0, 0.2)
		return
	_follow(tp, chase_speed, dt, chase_anim, chase_anim_speed)

func _attack(dt: float) -> void:
	atk_t -= dt
	velocity.x = 0.0
	velocity.z = 0.0
	if target and is_instance_valid(target):
		_face(target.global_position - global_position, dt, 6.0)
	var dur := 0.9 if kind != "brute" else 1.6
	if not _atk_hit and (dur - atk_t) > (0.45 if kind != "brute" else 0.75):
		_atk_hit = true
		if target and is_instance_valid(target):
			var tp: Vector3 = target.global_position
			var d := Vector2(global_position.x - tp.x, global_position.z - tp.z).length()
			if d < reach + 0.7 and absf(global_position.y - tp.y) < 2.2:
				var fw := -global_transform.basis.z
				var to := (tp - global_position)
				to.y = 0.0
				if to.normalized().dot(fw) > 0.3:
					raid.zombie_hit_target(self, target, dmg)
	if atk_t <= 0.0:
		atk_cd = 0.7 if kind != "brute" else 1.2
		st = S.CHASE
		repath_t = 0.0
