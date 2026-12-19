class_name Hud
extends CanvasLayer
# Interface da incursão: HUD desenhado + controles touch multitoque + painéis de inventário/saque/pausa/resultado.

signal leave_raid(extracted: bool)

class Overlay extends Control:
	var hud: Hud
	func _draw() -> void:
		hud.draw_overlay(self)
	func _input(ev: InputEvent) -> void:
		hud.route_input(ev)

var player: Player
var raid: Node
var ov: Overlay
var touch_on := true
var W := 1280.0
var H := 720.0
var btns: Array = []
var _touch_map := {}          # índice do toque -> dict(widget)
var stick_id := -1
var stick_c := Vector2.ZERO
var stick_p := Vector2.ZERO
var look_id := -1
var look_last := Vector2.ZERO
var msgs: Array = []
var hm_t := 0.0
var hm_kill := false
var dmg_marks: Array = []
var vignette := 0.0
var panel: Control
var panel_kind := ""
var loot_title := ""
var loot_items: Array = []
var loot_take: Callable
var loot_take_all: Callable
var sel_idx := -1
var paused := false
var result_shown := false
var fps_txt := false
var _flash_hurt := 0.0

func _ready() -> void:
	layer = 10
	ov = Overlay.new()
	ov.hud = self
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ov)
	touch_on = G.is_mobile or OS.get_environment("TOUCH") == "1" or G.test_mode != "" or DisplayServer.is_touchscreen_available()

func bind(p: Player, r: Node) -> void:
	player = p
	raid = r
	p.hit_marker.connect(func(kill: bool, head: bool):
		hm_t = 0.18
		hm_kill = kill)
	p.damaged.connect(func(dir: Vector3, amt: float):
		_flash_hurt = clampf(amt / 30.0, 0.25, 1.0)
		if dir.length() > 0.01:
			dmg_marks.append({"dir": dir, "t": 1.4}))
	p.notify.connect(func(t: String, c: Color): say(t, c))
	p.inv_changed.connect(func():
		if panel and panel_kind == "inv":
			_rebuild_inv())

func say(t: String, c := Color.WHITE) -> void:
	msgs.append({"t": t, "c": c, "life": 4.5})
	if msgs.size() > 5:
		msgs.pop_front()

# ───────────────────────── layout dos botões ─────────────────────────
func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	W = vs.x
	H = vs.y
	var s := float(G.cfg.hud)
	var left := bool(G.cfg.left)
	var rx := (func(x: float) -> float: return x if not left else W - x)
	btns = [
		{"id": "fire", "p": Vector2(rx.call(W - 170 * s), H - 160 * s), "r": 82 * s, "t": "FOGO", "hold": true},
		{"id": "ads", "p": Vector2(rx.call(W - 330 * s), H - 90 * s), "r": 52 * s, "t": "MIRA"},
		{"id": "reload", "p": Vector2(rx.call(W - 90 * s), H - 330 * s), "r": 46 * s, "t": "RECARR."},
		{"id": "jump", "p": Vector2(rx.call(W - 320 * s), H - 235 * s), "r": 46 * s, "t": "PULAR"},
		{"id": "crouch", "p": Vector2(rx.call(W - 440 * s), H - 140 * s), "r": 40 * s, "t": "AGACH."},
		{"id": "sprint", "p": Vector2(rx.call(60 * s) if left else 70 * s, H - 330 * s), "r": 40 * s, "t": "CORRER"},
		{"id": "w0", "p": Vector2(W * 0.5 - 90 * s, H - 52 * s), "r": 34 * s, "t": "1"},
		{"id": "w1", "p": Vector2(W * 0.5 - 18 * s, H - 52 * s), "r": 34 * s, "t": "2"},
		{"id": "w2", "p": Vector2(W * 0.5 + 54 * s, H - 52 * s), "r": 34 * s, "t": "3"},
		{"id": "gren", "p": Vector2(W * 0.5 + 140 * s, H - 52 * s), "r": 34 * s, "t": "GRAN."},
		{"id": "heal", "p": Vector2(W * 0.5 - 176 * s, H - 52 * s), "r": 34 * s, "t": "CURAR"},
		{"id": "inv", "p": Vector2(W - 150 * s, 52 * s), "r": 32 * s, "t": "MOCH."},
		{"id": "pause", "p": Vector2(W - 62 * s, 52 * s), "r": 32 * s, "t": "II"},
	]
	if raid and raid.interact_target.size() > 0:
		btns.append({"id": "use", "p": Vector2(W * 0.5 + 200 * s, H * 0.56), "r": 58 * s, "t": "USAR"})

func _btn_at(pos: Vector2) -> Dictionary:
	for b in btns:
		if (b.p as Vector2).distance_to(pos) <= float(b.r) * 1.15:
			return b
	return {}

# ───────────────────────── entrada ─────────────────────────
func route_input(ev: InputEvent) -> void:
	if player == null or panel != null or paused or result_shown:
		return
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		if t.pressed:
			_touch_down(t.index, t.position)
		else:
			_touch_up(t.index)
	elif ev is InputEventScreenDrag:
		var d := ev as InputEventScreenDrag
		_touch_drag(d.index, d.position, d.relative)

func _touch_down(idx: int, pos: Vector2) -> void:
	if not touch_on:
		return
	var b := _btn_at(pos)
	if not b.is_empty():
		_touch_map[idx] = {"k": "btn", "id": b.id}
		_press(b.id, true)
		return
	if pos.x < W * 0.45 and pos.y > H * 0.28 and stick_id == -1:
		stick_id = idx
		stick_c = pos
		stick_p = pos
		_touch_map[idx] = {"k": "stick"}
		return
	if look_id == -1:
		look_id = idx
		look_last = pos
		_touch_map[idx] = {"k": "look"}

func _touch_up(idx: int) -> void:
	var m: Dictionary = _touch_map.get(idx, {})
	_touch_map.erase(idx)
	if m.is_empty():
		return
	match m.k:
		"btn": _press(m.id, false)
		"stick":
			stick_id = -1
			player.mv = Vector2.ZERO
			player.want_sprint = false if not _sprint_lock else player.want_sprint
		"look":
			look_id = -1

func _touch_drag(idx: int, pos: Vector2, rel: Vector2) -> void:
	var m: Dictionary = _touch_map.get(idx, {})
	if m.is_empty():
		return
	match m.k:
		"stick":
			stick_p = pos
			var d := pos - stick_c
			var R := 90.0 * float(G.cfg.hud)
			if d.length() > R * 1.6:
				stick_c += d.normalized() * (d.length() - R * 1.6)
				d = pos - stick_c
			var v := d / R
			if v.length() > 1.0:
				v = v.normalized()
			if v.length() < 0.12:
				v = Vector2.ZERO
			player.mv = v
			if not _sprint_lock:
				player.want_sprint = v.y < -0.92 and v.length() > 0.95
		"look":
			player.look_in += rel * 0.0042 * float(G.cfg.sens) * (1.0 if G.test_mode == "" else 1.0)

var _sprint_lock := false

func _press(id: String, down: bool) -> void:
	match id:
		"fire":
			player.want_fire = down
		"ads":
			if down:
				player.want_ads = not player.want_ads
		"reload":
			if down: player.start_reload()
		"jump":
			if down: player.jump()
		"crouch":
			if down: player.want_crouch = not player.want_crouch
		"sprint":
			if down:
				_sprint_lock = not _sprint_lock
				player.want_sprint = _sprint_lock
		"w0", "w1", "w2":
			if down: player.switch_to(int(id.substr(1)))
		"gren":
			if down: player.throw_grenade()
		"heal":
			if down: player.quick_heal()
		"inv":
			if down: toggle_inventory()
		"pause":
			if down: toggle_pause()
		"use":
			if down: raid.try_interact(player)

func _unhandled_key_input(ev: InputEvent) -> void:
	if ev is InputEventKey and (ev as InputEventKey).pressed and not (ev as InputEventKey).echo:
		if (ev as InputEventKey).keycode == KEY_ESCAPE:
			if panel:
				close_panel()
			else:
				toggle_pause()

func _process(dt: float) -> void:
	if player == null:
		return
	_layout()
	for m in msgs:
		m.life -= dt
	msgs = msgs.filter(func(m): return m.life > 0.0)
	hm_t = maxf(0.0, hm_t - dt)
	_flash_hurt = maxf(0.0, _flash_hurt - dt * 1.4)
	for d in dmg_marks:
		d.t -= dt
	dmg_marks = dmg_marks.filter(func(d): return d.t > 0.0)
	var low := clampf(1.0 - player.hp / 45.0, 0.0, 1.0)
	vignette = lerpf(vignette, low, dt * 3.0)
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and panel == null and not paused:
		pass
	ov.queue_redraw()

# ───────────────────────── desenho ─────────────────────────
func _circ(c: Control, p: Vector2, r: float, fill: Color, line: Color, w := 3.0) -> void:
	c.draw_circle(p, r, fill)
	c.draw_arc(p, r, 0, TAU, 40, line, w, true)

func _txt(c: Control, p: Vector2, t: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, _w := -1.0, bold := true) -> void:
	var f: Font = G.font_b if bold else G.font_r
	var x := p.x
	if align != HORIZONTAL_ALIGNMENT_LEFT:
		var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		x -= tw * (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 1.0)
	var q := Vector2(x, p.y)
	c.draw_string(f, q + Vector2(2, 2), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.7))
	c.draw_string(f, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _bar(c: Control, rc: Rect2, f: float, col: Color) -> void:
	c.draw_rect(rc, Color(0, 0, 0, 0.55))
	c.draw_rect(Rect2(rc.position + Vector2(2, 2), Vector2((rc.size.x - 4) * clampf(f, 0.0, 1.0), rc.size.y - 4)), col)
	c.draw_rect(rc, Color(1, 1, 1, 0.25), false, 1.0)

func draw_overlay(c: Control) -> void:
	if player == null:
		return
	var s := float(G.cfg.hud)
	var sz := Vector2(W, H)
	# vinheta de dano / vida baixa
	if vignette > 0.01 or _flash_hurt > 0.01:
		var a := maxf(vignette * 0.5 * (0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.008)), _flash_hurt * 0.55)
		for i in 6:
			var k := float(i) / 6.0
			var th := 34.0 * (1.0 - k)
			var col := Color(0.55, 0.0, 0.0, a * (1.0 - k) * 0.7)
			c.draw_rect(Rect2(0, 0, W, th), col)
			c.draw_rect(Rect2(0, H - th, W, th), col)
			c.draw_rect(Rect2(0, 0, th, H), col)
			c.draw_rect(Rect2(W - th, 0, th, H), col)
	# luneta
	var def := player.cur_def()
	if player.weap and player.weap.has_scope() and player.ads_t > 0.88:
		var cc := sz * 0.5
		var R := H * 0.46
		c.draw_rect(Rect2(0, 0, W, cc.y - R), Color.BLACK)
		c.draw_rect(Rect2(0, cc.y + R, W, H), Color.BLACK)
		c.draw_rect(Rect2(0, 0, cc.x - R, H), Color.BLACK)
		c.draw_rect(Rect2(cc.x + R, 0, W, H), Color.BLACK)
		for i in 24:
			c.draw_arc(cc, R + float(i) * 6.0, 0, TAU, 96, Color.BLACK, 8.0)
		c.draw_line(Vector2(cc.x - R, cc.y), Vector2(cc.x + R, cc.y), Color(0, 0, 0, 0.9), 2.0)
		c.draw_line(Vector2(cc.x, cc.y - R), Vector2(cc.x, cc.y + R), Color(0, 0, 0, 0.9), 2.0)
		c.draw_circle(cc, 2.0, Color(0.9, 0.1, 0.05))
	else:
		_crosshair(c, def)
	# indicadores de direção do dano
	for d in dmg_marks:
		var fw := -player.global_transform.basis.z
		fw.y = 0.0
		var ang := fw.signed_angle_to(d.dir, Vector3.UP)
		var dirv := Vector2(sin(-ang), -cos(-ang))
		var cc2 := sz * 0.5 + dirv * 150.0
		var a2 := clampf(float(d.t), 0.0, 1.0)
		c.draw_arc(sz * 0.5, 150.0, -ang - PI / 2 - 0.35, -ang - PI / 2 + 0.35, 14, Color(0.9, 0.1, 0.05, a2), 12.0, true)
	# marcador de acerto
	if hm_t > 0.0:
		var cc3 := sz * 0.5
		var col3 := Color(1, 0.15, 0.1, hm_t / 0.18) if hm_kill else Color(1, 1, 1, hm_t / 0.18)
		for sg in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			c.draw_line(cc3 + sg * 8.0, cc3 + sg * 18.0, col3, 3.0)
	# vitais (canto superior esquerdo)
	var bx := 24.0 * s
	var by := 22.0 * s
	var bw := 300.0 * s
	_bar(c, Rect2(bx, by, bw, 20 * s), player.hp / player.hp_max, Color(0.78, 0.15, 0.12) if player.hp > 30.0 else Color(0.95, 0.1, 0.05))
	_txt(c, Vector2(bx + 8, by + 17 * s), "VIDA %d" % int(player.hp), int(15 * s), Color.WHITE)
	_bar(c, Rect2(bx, by + 26 * s, bw * 0.78, 12 * s), player.stamina / 100.0, Color(0.85, 0.7, 0.2))
	if not player.armor.is_empty():
		var ad := G.item(player.armor.id)
		_bar(c, Rect2(bx, by + 44 * s, bw * 0.78, 12 * s), float(player.armor.dur) / float(ad.dur), Color(0.3, 0.55, 0.85))
	var yy := by + 74 * s
	if player.bleeding:
		_txt(c, Vector2(bx, yy), "SANGRANDO", int(18 * s), Color(1, 0.25, 0.2))
		yy += 24 * s
	if player.infected:
		_txt(c, Vector2(bx, yy), "INFECTADO", int(18 * s), Color(0.55, 0.9, 0.3))
		yy += 24 * s
	if player.boost_t > 0.0:
		_txt(c, Vector2(bx, yy), "ADRENALINA %d" % int(player.boost_t), int(18 * s), Color(0.95, 0.8, 0.3))
	# topo central: zona, relógio, extração
	if raid:
		_txt(c, Vector2(W * 0.5, 34 * s), String(raid.zone_name), int(22 * s), Color(0.95, 0.9, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 0)
		var tl: float = raid.time_left
		_txt(c, Vector2(W * 0.5, 62 * s), G.fmt_time(tl), int(26 * s), Color(1, 0.4, 0.3) if tl < 120.0 else Color(0.9, 0.9, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 0)
		var ex: Dictionary = raid.nearest_extract(player.global_position)
		if not ex.is_empty():
			var to: Vector3 = ex.pos - player.global_position
			var fw2 := -player.global_transform.basis.z
			var ang2 := Vector3(fw2.x, 0, fw2.z).signed_angle_to(Vector3(to.x, 0, to.z), Vector3.UP)
			var cx := W * 0.5
			var cy := 108.0 * s
			c.draw_circle(Vector2(cx, cy), 26 * s, Color(0, 0, 0, 0.45))
			var tip := Vector2(cx - sin(ang2) * 20 * s, cy - cos(ang2) * 20 * s)
			var l := Vector2(cx - sin(ang2 + 2.5) * 12 * s, cy - cos(ang2 + 2.5) * 12 * s)
			var r2 := Vector2(cx - sin(ang2 - 2.5) * 12 * s, cy - cos(ang2 - 2.5) * 12 * s)
			c.draw_colored_polygon(PackedVector2Array([tip, l, Vector2(cx, cy), r2]), Color(0.3, 0.9, 0.4))
			_txt(c, Vector2(cx, cy + 46 * s), "EXTRAÇÃO %dm" % int(to.length()), int(15 * s), Color(0.5, 1, 0.55), HORIZONTAL_ALIGNMENT_CENTER, 0)
		if raid.extract_progress > 0.0:
			var rc := Rect2(W * 0.5 - 160 * s, H * 0.62, 320 * s, 18 * s)
			_bar(c, rc, raid.extract_progress, Color(0.3, 0.85, 0.4))
			_txt(c, Vector2(W * 0.5, H * 0.62 - 8), "EXTRAINDO...", int(20 * s), Color(0.5, 1, 0.55), HORIZONTAL_ALIGNMENT_CENTER, 0)
	# progresso de ação
	if player.action_t > 0.0:
		var rc2 := Rect2(W * 0.5 - 130 * s, H * 0.66, 260 * s, 14 * s)
		_bar(c, rc2, 1.0 - player.action_t / maxf(player.action_total, 0.01), Color(0.9, 0.9, 0.9))
	elif raid and raid.search_t > 0.0:
		var rc4 := Rect2(W * 0.5 - 130 * s, H * 0.66, 260 * s, 14 * s)
		_bar(c, rc4, 1.0 - raid.search_t / maxf(raid.search_total, 0.01), Color(0.95, 0.8, 0.4))
		_txt(c, Vector2(W * 0.5, H * 0.66 - 8), "REVISTANDO...", int(18 * s), Color(0.95, 0.85, 0.6), HORIZONTAL_ALIGNMENT_CENTER, 0)
	if player.reloading > 0.0:
		var rc3 := Rect2(W * 0.5 - 90 * s, H * 0.7, 180 * s, 10 * s)
		_bar(c, rc3, 1.0 - player.reloading / maxf(player.reload_total, 0.01), Color(0.9, 0.75, 0.3))
	# munição / arma
	if not def.is_empty():
		var wd: Dictionary = player.weapons[player.cur]
		var ax := W - 24.0 * s
		var ay := H - 14.0 * s
		if def.has("mag"):
			_txt(c, Vector2(ax, H - 395 * s if false else 120 * s), "%d / %d" % [int(wd.mag), player.ammo_of(wd)], int(34 * s), Color(1, 0.92, 0.75), HORIZONTAL_ALIGNMENT_RIGHT, -1.0 if false else 0)
		_txt(c, Vector2(W - 24 * s, 150 * s), String(def.name), int(18 * s), Color(0.85, 0.85, 0.85), HORIZONTAL_ALIGNMENT_RIGHT, 0)
	# mensagens
	var my := 190.0 * s
	for m in msgs:
		var al := clampf(float(m.life), 0.0, 1.0)
		var cc4: Color = m.c
		cc4.a = al
		_txt(c, Vector2(24 * s, my + 160 * s), String(m.t), int(20 * s), cc4)
		my += 26 * s
	# prompt de interação
	if raid and raid.interact_target.size() > 0:
		_txt(c, Vector2(W * 0.5 + 200 * s, H * 0.56 - 74 * s), String(raid.interact_target.name), int(20 * s), Color(1, 0.95, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 0)
	# controles touch
	if touch_on and panel == null and not paused:
		if stick_id != -1:
			_circ(c, stick_c, 90 * s, Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.3), 3.0)
			var tp := stick_c + (stick_p - stick_c).limit_length(90 * s)
			_circ(c, tp, 38 * s, Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.55), 3.0)
		else:
			_circ(c, Vector2(190 * s, H - 150 * s), 80 * s, Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.16), 2.0)
		for b in btns:
			var on := false
			match b.id:
				"fire": on = player.want_fire
				"ads": on = player.want_ads
				"crouch": on = player.want_crouch
				"sprint": on = _sprint_lock
				"w0", "w1", "w2":
					on = player.cur == int(String(b.id).substr(1))
					if player.weapons[int(String(b.id).substr(1))].is_empty():
						continue
			var col := Color(0.12, 0.12, 0.12, 0.45)
			var lc := Color(1, 1, 1, 0.45)
			if on:
				col = Color(G.ACCENT.r, G.ACCENT.g, G.ACCENT.b, 0.55)
				lc = G.ACCENT
			if b.id == "fire":
				col = Color(0.7, 0.12, 0.08, 0.38 if not on else 0.65)
				lc = Color(1, 0.4, 0.3, 0.7)
			if b.id == "use":
				col = Color(0.15, 0.55, 0.25, 0.6)
				lc = Color(0.5, 1, 0.55, 0.9)
			_circ(c, b.p, float(b.r), col, lc, 3.0)
			_txt(c, (b.p as Vector2) + Vector2(0, float(b.r) * 0.18), String(b.t), int(float(b.r) * 0.38), Color(1, 1, 1, 0.92), HORIZONTAL_ALIGNMENT_CENTER, 0)
		# quantidade de curas / granadas
		var gcount := G.count_of(player.inv, "granada")
		if gcount > 0:
			_txt(c, Vector2(W * 0.5 + 158 * s, H - 80 * s), "x%d" % gcount, int(16 * s), Color(1, 0.8, 0.5))

func _crosshair(c: Control, def: Dictionary) -> void:
	var cc := Vector2(W, H) * 0.5
	var spread: float = float(def.get("spread", 0.0)) * 6.0 if not def.is_empty() else 4.0
	if player.velocity.length() > 1.0:
		spread *= 1.5
	spread = lerpf(spread, spread * 0.4, player.ads_t)
	var gap := 6.0 + spread + player._rec.length() * 2.0
	var col := Color(1, 1, 1, 0.8 * (1.0 - player.ads_t * 0.6))
	c.draw_circle(cc, 1.6, col)
	if not def.is_empty() and def.get("type", "") != "melee":
		c.draw_line(cc + Vector2(gap, 0), cc + Vector2(gap + 9, 0), col, 2.0)
		c.draw_line(cc - Vector2(gap, 0), cc - Vector2(gap + 9, 0), col, 2.0)
		c.draw_line(cc + Vector2(0, gap), cc + Vector2(0, gap + 9), col, 2.0)
		c.draw_line(cc - Vector2(0, gap), cc - Vector2(0, gap + 9), col, 2.0)

# ───────────────────────── painéis ─────────────────────────
func close_panel() -> void:
	if panel:
		panel.queue_free()
		panel = null
	panel_kind = ""
	if raid:
		raid.on_panel_closed()

func _new_panel(kind: String) -> PanelContainer:
	if panel:
		panel.queue_free()
	var pc := PanelContainer.new()
	pc.theme = G.theme
	pc.set_anchors_preset(Control.PRESET_FULL_RECT)
	pc.offset_left = W * 0.04
	pc.offset_right = -W * 0.04
	pc.offset_top = H * 0.06
	pc.offset_bottom = -H * 0.06
	add_child(pc)
	panel = pc
	panel_kind = kind
	return pc

func toggle_inventory() -> void:
	if result_shown:
		return
	if panel and panel_kind == "inv":
		close_panel()
		return
	open_inventory()

func open_inventory() -> void:
	paused = false
	_new_panel("inv")
	loot_items = []
	loot_title = ""
	_rebuild_inv()
	player.want_fire = false
	player.mv = Vector2.ZERO
	if raid:
		raid.on_panel_opened()

func open_loot(title: String, items: Array, take: Callable, take_all: Callable) -> void:
	paused = false
	_new_panel("inv")
	loot_title = title
	loot_items = items
	loot_take = take
	loot_take_all = take_all
	_rebuild_inv()
	player.want_fire = false
	player.mv = Vector2.ZERO
	if raid:
		raid.on_panel_opened()

func update_loot(items: Array) -> void:
	loot_items = items
	if panel and panel_kind == "inv":
		_rebuild_inv()

func _item_row(it: Dictionary, on_press: Callable, selected := false, extra := "") -> Button:
	var def := G.item(it.id)
	var b := Button.new()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var t := String(def.name)
	if it.get("n", 1) > 1:
		t += "  ×%d" % int(it.n)
	if def.has("mag"):
		t += "   [%d/%d]" % [int(it.get("mag", 0)), int(def.mag)]
	if def.cat == "armor":
		t += "   [%d%%]" % int(100.0 * float(it.get("dur", 0)) / float(def.dur))
	if extra != "":
		t += "  " + extra
	b.text = t
	b.custom_minimum_size = Vector2(0, 58)
	b.add_theme_font_size_override("font_size", 21)
	var col := G.cat_color(def.cat)
	var sbn := G.sb(Color(0.13, 0.14, 0.15, 0.95) if not selected else Color(0.24, 0.2, 0.14, 0.98), col if selected else Color(1, 1, 1, 0.1), 2 if selected else 1, 5, 14)
	sbn.border_width_left = 7
	sbn.border_color = col
	b.add_theme_stylebox_override("normal", sbn)
	b.add_theme_stylebox_override("hover", sbn)
	b.add_theme_stylebox_override("pressed", G.sb(col.darkened(0.4), col, 2, 5, 14))
	b.pressed.connect(func():
		G.ui("ui_click")
		on_press.call())
	return b

func _scroll_of(vb: VBoxContainer) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(vb)
	return sc

func _rebuild_inv() -> void:
	if panel == null:
		return
	for ch in panel.get_children():
		ch.queue_free()
	var root := VBoxContainer.new()
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(root)
	var top := HBoxContainer.new()
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(top)
	# coluna do jogador
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.add_child(left)
	left.add_child(G.label("MOCHILA   %d/%d" % [player.inv.size(), player.capacity()], 24, G.ACCENT, true))
	var lv := VBoxContainer.new()
	var slot_names := ["Primária", "Secundária", "Corpo a corpo"]
	for i in 3:
		var w: Dictionary = player.weapons[i]
		if not w.is_empty():
			var si := i
			lv.add_child(_item_row(w, func():
				_unequip_weapon(si), false, "· " + slot_names[i]))
	if not player.armor.is_empty():
		lv.add_child(_item_row(player.armor, func():
			_unequip_armor(), false, "· Colete"))
	if not player.packit.is_empty():
		lv.add_child(_item_row(player.packit, func(): pass, false, "· Mochila"))
	for i in player.inv.size():
		var idx := i
		lv.add_child(_item_row(player.inv[i], func():
			sel_idx = idx
			_rebuild_inv(), i == sel_idx))
	left.add_child(_scroll_of(lv))
	# coluna do container
	if loot_title != "":
		var right := VBoxContainer.new()
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.size_flags_vertical = Control.SIZE_EXPAND_FILL
		top.add_child(VSeparator.new())
		top.add_child(right)
		right.add_child(G.label(loot_title.to_upper(), 24, Color(0.5, 0.9, 0.5), true))
		var rv := VBoxContainer.new()
		if loot_items.is_empty():
			rv.add_child(G.label("Vazio.", 22, Color(0.6, 0.6, 0.6)))
		for i in loot_items.size():
			var j := i
			rv.add_child(_item_row(loot_items[i], func():
				loot_take.call(j), false, "→ pegar"))
		right.add_child(_scroll_of(rv))
		if not loot_items.is_empty():
			right.add_child(G.button("PEGAR TUDO", func(): loot_take_all.call(), 22, 0, 54))
	# barra inferior: ações do item selecionado
	var bar := HBoxContainer.new()
	root.add_child(bar)
	if sel_idx >= 0 and sel_idx < player.inv.size():
		var it: Dictionary = player.inv[sel_idx]
		var def := G.item(it.id)
		var lbl := G.label("%s — %s" % [def.name, def.get("desc", "")], 18, Color(0.8, 0.8, 0.8))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bar.add_child(lbl)
		var verb := "USAR"
		if def.cat == "weapon" or def.cat == "armor" or def.cat == "pack":
			verb = "EQUIPAR"
		if def.cat in ["ammo", "loot", "tool", "throw"]:
			verb = ""
		if verb != "":
			bar.add_child(G.button(verb, func():
				player.use_inv(sel_idx)
				sel_idx = -1
				_rebuild_inv(), 22, 190, 56))
		bar.add_child(G.button("LARGAR", func():
			player.drop_inv(sel_idx)
			sel_idx = -1
			_rebuild_inv(), 22, 170, 56))
	else:
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(sp)
	bar.add_child(G.button("FECHAR", func(): close_panel(), 22, 170, 56))

func _unequip_weapon(i: int) -> void:
	var w: Dictionary = player.weapons[i]
	if w.is_empty() or player.inv.size() >= player.capacity():
		say("Mochila cheia", Color("c9422f"))
		return
	player.weapons[i] = {}
	player.inv.append(w)
	if player.cur == i:
		player._refresh_weapon()
	_rebuild_inv()

func _unequip_armor() -> void:
	if player.armor.is_empty() or player.inv.size() >= player.capacity():
		say("Mochila cheia", Color("c9422f"))
		return
	player.inv.append(player.armor)
	player.armor = {}
	_rebuild_inv()

# ───────────────────────── pausa / resultado ─────────────────────────
func toggle_pause() -> void:
	if result_shown:
		return
	if paused:
		_resume()
		return
	paused = true
	var pc := _new_panel("pause")
	pc.offset_left = W * 0.28
	pc.offset_right = -W * 0.28
	pc.offset_top = H * 0.1
	pc.offset_bottom = -H * 0.1
	var v := VBoxContainer.new()
	pc.add_child(v)
	v.add_child(G.label("PAUSADO", 34, G.ACCENT, true))
	v.add_child(G.label("Sensibilidade", 20))
	var sl := HSlider.new()
	sl.min_value = 0.3
	sl.max_value = 3.0
	sl.step = 0.05
	sl.value = float(G.cfg.sens)
	sl.custom_minimum_size = Vector2(0, 40)
	sl.value_changed.connect(func(x: float): G.cfg.sens = x)
	v.add_child(sl)
	v.add_child(G.label("Volume", 20))
	var sv := HSlider.new()
	sv.min_value = 0.0
	sv.max_value = 1.5
	sv.step = 0.05
	sv.value = float(G.cfg.volume)
	sv.custom_minimum_size = Vector2(0, 40)
	sv.value_changed.connect(func(x: float):
		G.cfg.volume = x
		G.apply_audio())
	v.add_child(sv)
	v.add_child(G.button("CONTINUAR", func(): _resume(), 26, 0, 64))
	v.add_child(G.button("ABANDONAR INCURSÃO", func():
		_resume()
		player.take_damage(9999.0, player.global_position, "abandono", true), 22, 0, 60))
	if raid:
		raid.on_panel_opened()

func _resume() -> void:
	paused = false
	if panel:
		panel.queue_free()
		panel = null
	panel_kind = ""
	G.save_game()
	if raid:
		raid.on_panel_closed()

func show_result(extracted: bool, stats: Dictionary) -> void:
	result_shown = true
	paused = false
	var pc := _new_panel("result")
	pc.offset_left = W * 0.22
	pc.offset_right = -W * 0.22
	pc.offset_top = H * 0.12
	pc.offset_bottom = -H * 0.12
	var v := VBoxContainer.new()
	pc.add_child(v)
	var refund: bool = bool(stats.get("refund", false))
	if refund:
		v.add_child(G.label("CONEXÃO PERDIDA", 44, Color(0.95, 0.75, 0.3), true))
		v.add_child(G.label(String(stats.get("cause", "")), 24, Color(0.85, 0.8, 0.75)))
		v.add_child(G.label("Seu equipamento foi devolvido ao esconderijo.", 20, Color(0.7, 0.9, 0.7)))
	else:
		v.add_child(G.label("EXTRAÍDO" if extracted else "VOCÊ MORREU", 44, Color(0.5, 1, 0.55) if extracted else Color(0.95, 0.25, 0.2), true))
	if refund:
		pass
	elif not extracted:
		v.add_child(G.label("Causa: %s" % stats.get("cause", "?"), 24, Color(0.85, 0.8, 0.75)))
		v.add_child(G.label("Tudo que você carregava foi perdido.", 20, Color(0.7, 0.7, 0.7)))
	else:
		v.add_child(G.label("Itens levados ao esconderijo: %d" % int(stats.get("items", 0)), 24))
		v.add_child(G.label("Valor do saque: %s" % G.money_str(int(stats.get("value", 0))), 24, Color(0.9, 0.8, 0.4)))
	v.add_child(G.label("Infectados abatidos: %d" % int(stats.get("kills", 0)), 22))
	v.add_child(G.label("Tempo de incursão: %s" % G.fmt_time(float(stats.get("time", 0))), 22))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	v.add_child(G.button("VOLTAR AO ESCONDERIJO", func(): leave_raid.emit(extracted), 26, 0, 70))
