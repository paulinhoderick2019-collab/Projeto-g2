class_name Menu
extends Control
# Menu principal, esconderijo (baú / kit / loja), multiplayer e configurações.

signal play(opts: Dictionary)

const KIT_MAX := 14
const QUALITY_NAMES := ["Baixa", "Média", "Alta"]

var screen := "hub"
var content: Control
var _music: AudioStreamPlayer
var _tab := "buy"
var _status: Label
var _ip := ""
var _port := "24567"
var notice := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = G.theme
	var bg := TextureRect.new()
	var hero := "res://assets/ui/hero.jpg"
	if ResourceLoader.exists(hero):
		bg.texture = load(hero)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.025, 0.03, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	content = Control.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(content)
	_music = AudioStreamPlayer.new()
	_music.stream = G.stream("mus_menu")
	_music.volume_db = -10.0
	_music.bus = "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master"
	add_child(_music)
	_music.play()
	_go("hub")

func _exit_tree() -> void:
	G.save_game()

func _go(s: String) -> void:
	screen = s
	for c in content.get_children():
		c.queue_free()
	match s:
		"hub": _hub()
		"stash": _stash()
		"shop": _shop()
		"mp": _mp()
		"settings": _settings()

func _frame(title: String, sub := "") -> VBoxContainer:
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right"]:
		m.add_theme_constant_override("margin_" + k, 48)
	m.add_theme_constant_override("margin_top", 28)
	m.add_theme_constant_override("margin_bottom", 24)
	content.add_child(m)
	var v := VBoxContainer.new()
	m.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	head.add_child(G.label(title, 40, G.ACCENT, true))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(G.label(G.money_str(int(G.save.money)), 32, Color(0.92, 0.82, 0.45), true))
	if sub != "":
		v.add_child(G.label(sub, 20, Color(0.75, 0.75, 0.72)))
	return v

# ───────────────────────────── hub ─────────────────────────────
func _hub() -> void:
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 64)
	m.add_theme_constant_override("margin_top", 40)
	m.add_theme_constant_override("margin_bottom", 36)
	m.add_theme_constant_override("margin_right", 64)
	content.add_child(m)
	var h := HBoxContainer.new()
	m.add_child(h)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(left)
	left.add_child(G.label("SAMPA ZERO", 84, Color(0.95, 0.9, 0.82), true))
	left.add_child(G.label("São Paulo caiu. Entre, pegue o que puder e saia vivo.", 24, Color(0.85, 0.82, 0.76)))
	if notice != "":
		left.add_child(G.label(notice, 22, Color(0.95, 0.6, 0.35)))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(sp)
	var s: Dictionary = G.save
	left.add_child(G.label("Incursões %d   ·   Extrações %d   ·   Mortes %d   ·   Abates %d" % [int(s.raids), int(s.extracts), int(s.deaths), int(s.kills)], 20, Color(0.8, 0.8, 0.75)))
	left.add_child(G.label("Melhor saque: %s" % G.money_str(int(s.best)), 20, Color(0.92, 0.82, 0.45)))
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(430, 0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(right)
	right.add_child(G.label("Dinheiro  " + G.money_str(int(s.money)), 28, Color(0.92, 0.82, 0.45), true))
	right.add_child(G.button("INCURSÃO SOLO", func(): _launch({}), 30, 0, 78))
	right.add_child(G.button("ESCONDERIJO · BAÚ E LOJA", func(): _go("stash"), 26, 0, 68))
	right.add_child(G.button("MULTIPLAYER", func(): _go("mp"), 26, 0, 68))
	right.add_child(G.button("CONFIGURAÇÕES", func(): _go("settings"), 26, 0, 68))
	if not G.is_mobile and OS.get_name() != "Web":
		right.add_child(G.button("SAIR", func(): get_tree().quit(), 22, 0, 54))
	var kit_n := (G.save.kit as Array).size()
	right.add_child(G.label("Kit selecionado: %d item(ns)" % kit_n if kit_n > 0 else "Sem kit: você entra só com uma faca.", 18, Color(0.75, 0.75, 0.7)))

func _launch(extra: Dictionary) -> void:
	var opts := {"kit": (G.save.kit as Array).duplicate(true), "mode": "dusk"}
	opts.merge(extra, true)
	G.save.kit = []
	G.save_game()
	_music.stop()
	play.emit(opts)

# ───────────────────────────── itens ─────────────────────────────
func _item_row(it: Dictionary, cb: Callable, extra := "") -> Button:
	var def := G.item(it.id)
	var b := Button.new()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var t := String(def.name)
	if int(it.get("n", 1)) > 1:
		t += "  ×%d" % int(it.n)
	if def.has("mag") and it.has("mag"):
		t += "  [%d/%d]" % [int(it.mag), int(def.mag)]
	if def.cat == "armor":
		t += "  [%d%%]" % int(100.0 * float(it.get("dur", def.dur)) / float(def.dur))
	if extra != "":
		t += "   " + extra
	b.text = t
	b.custom_minimum_size = Vector2(0, 56)
	b.add_theme_font_size_override("font_size", 21)
	var col := G.cat_color(def.cat)
	var st := G.sb(Color(0.13, 0.14, 0.15, 0.95), Color(1, 1, 1, 0.1), 1, 5, 14)
	st.border_width_left = 7
	st.border_color = col
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", G.sb(col.darkened(0.4), col, 2, 5, 14))
	b.pressed.connect(func():
		G.ui("ui_click")
		cb.call())
	return b

func _scroll(vb: VBoxContainer) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(vb)
	return sc

func _panel(inner: Control) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pc.add_child(inner)
	return pc

func _stash_add(list: Array, it: Dictionary) -> void:
	var def := G.item(it.id)
	if int(def.stack) > 1:
		G.add_to(list, it.id, int(it.get("n", 1)))
	else:
		list.append(it.duplicate(true))

# ───────────────────────────── baú / kit ─────────────────────────────
func _stash() -> void:
	var v := _frame("ESCONDERIJO", "Toque num item para movê-lo entre o baú e o kit da próxima incursão.")
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)
	var lv := VBoxContainer.new()
	lv.add_child(G.label("BAÚ  (%d)" % (G.save.stash as Array).size(), 24, Color(0.85, 0.85, 0.8), true))
	var rows := VBoxContainer.new()
	var stash: Array = G.save.stash
	var kit: Array = G.save.kit
	for i in stash.size():
		var idx := i
		rows.add_child(_item_row(stash[i], func():
			if kit.size() >= KIT_MAX:
				G.ui("ui_error")
				return
			var it: Dictionary = stash[idx]
			stash.remove_at(idx)
			_stash_add(kit, it)
			G.save_game()
			_go("stash"), "→ kit"))
	lv.add_child(_scroll(rows))
	cols.add_child(_panel(lv))
	var rv := VBoxContainer.new()
	rv.add_child(G.label("KIT DA INCURSÃO  (%d/%d)" % [kit.size(), KIT_MAX], 24, G.ACCENT, true))
	var rrows := VBoxContainer.new()
	if kit.is_empty():
		rrows.add_child(G.label("Vazio. Sem kit você entra só com uma faca.", 20, Color(0.7, 0.7, 0.68)))
	for i in kit.size():
		var idx2 := i
		rrows.add_child(_item_row(kit[i], func():
			var it2: Dictionary = kit[idx2]
			kit.remove_at(idx2)
			_stash_add(stash, it2)
			G.save_game()
			_go("stash"), "← baú"))
	rv.add_child(_scroll(rrows))
	cols.add_child(_panel(rv))
	var bar := HBoxContainer.new()
	v.add_child(bar)
	bar.add_child(G.button("VOLTAR", func(): _go("hub"), 24, 180, 62))
	bar.add_child(G.button("LOJA DO COMERCIANTE", func(): _go("shop"), 24, 320, 62))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	bar.add_child(G.button("INICIAR INCURSÃO", func(): _launch({}), 26, 360, 62))

# ───────────────────────────── loja ─────────────────────────────
func _shop() -> void:
	var v := _frame("COMERCIANTE", "Compre equipamento, venda o que saqueou (55% do valor).")
	var tabs := HBoxContainer.new()
	v.add_child(tabs)
	tabs.add_child(G.button("COMPRAR", func():
		_tab = "buy"
		_go("shop"), 22, 200, 54))
	tabs.add_child(G.button("VENDER", func():
		_tab = "sell"
		_go("shop"), 22, 200, 54))
	var rows := VBoxContainer.new()
	var stash: Array = G.save.stash
	if _tab == "buy":
		var order := ["weapon", "ammo", "med", "food", "armor", "pack", "throw", "tool"]
		var ids: Array = []
		for cat in order:
			var arr: Array = []
			for k in G.I:
				var d: Dictionary = G.I[k]
				if d.cat == cat and int(d.price) > 0:
					arr.append(d)
			arr.sort_custom(func(a, b): return int(a.price) < int(b.price))
			ids.append_array(arr)
		for d in ids:
			var def: Dictionary = d
			var qty := 10 if def.cat == "ammo" else 1
			var price := int(def.price) * qty
			var it := G.mk(def.id, qty)
			var extra := G.money_str(price)
			rows.add_child(_item_row(it, func():
				if int(G.save.money) < price:
					G.ui("ui_error")
					return
				G.save.money = int(G.save.money) - price
				_stash_add(stash, G.mk(def.id, qty))
				G.play("pickup_item", -6.0)
				G.save_game()
				_go("shop"), extra))
	else:
		for i in stash.size():
			var idx := i
			var it2: Dictionary = stash[i]
			var def2 := G.item(it2.id)
			var val := int(float(def2.price) * 0.55 * float(it2.get("n", 1)))
			rows.add_child(_item_row(it2, func():
				G.save.money = int(G.save.money) + val
				stash.remove_at(idx)
				G.play("pickup_item", -6.0)
				G.save_game()
				_go("shop"), "vender por " + G.money_str(val)))
		if stash.is_empty():
			rows.add_child(G.label("O baú está vazio.", 22))
	v.add_child(_panel(_scroll(rows)))
	var bar := HBoxContainer.new()
	v.add_child(bar)
	bar.add_child(G.button("VOLTAR", func(): _go("stash"), 24, 200, 62))

# ───────────────────────────── multiplayer ─────────────────────────────
func _mp() -> void:
	var v := _frame("MULTIPLAYER", "Um jogador cria a sala; os outros entram pelo IP. Todos jogam na mesma cidade, contra os infectados e uns contra os outros.")
	var form := VBoxContainer.new()
	form.add_child(G.label("Seu nome", 20))
	var ne := LineEdit.new()
	ne.text = String(G.cfg.name)
	ne.max_length = 16
	ne.custom_minimum_size = Vector2(0, 56)
	ne.text_changed.connect(func(t: String): G.cfg.name = t if t.strip_edges() != "" else "Sobrevivente")
	form.add_child(ne)
	form.add_child(G.label("Seu IP na rede local: " + _local_ips(), 18, Color(0.8, 0.85, 0.75)))
	var hb := HBoxContainer.new()
	var host := G.button("CRIAR SALA", func(): _launch({"net": "host", "port": int(_port)}), 28, 0, 76)
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(host)
	form.add_child(hb)
	form.add_child(HSeparator.new())
	form.add_child(G.label("Entrar numa sala", 24, G.ACCENT, true))
	var ie := LineEdit.new()
	ie.placeholder_text = "IP do anfitrião (ex.: 192.168.0.10)"
	ie.text = _ip
	ie.custom_minimum_size = Vector2(0, 56)
	ie.text_changed.connect(func(t: String): _ip = t.strip_edges())
	form.add_child(ie)
	var pe := LineEdit.new()
	pe.text = _port
	pe.placeholder_text = "Porta"
	pe.custom_minimum_size = Vector2(0, 56)
	pe.text_changed.connect(func(t: String): _port = t.strip_edges())
	form.add_child(pe)
	form.add_child(G.button("ENTRAR", func():
		if _ip == "":
			G.ui("ui_error")
			return
		_launch({"net": "join", "ip": _ip, "port": int(_port)}), 28, 0, 76))
	form.add_child(G.label("Para jogar pela internet, o anfitrião precisa liberar a porta UDP %s no roteador (ou usar uma VPN tipo Radmin/ZeroTier)." % _port, 16, Color(0.7, 0.7, 0.66)))
	v.add_child(_panel(_scroll(form)))
	var bar := HBoxContainer.new()
	v.add_child(bar)
	bar.add_child(G.button("VOLTAR", func(): _go("hub"), 24, 200, 62))

func _local_ips() -> String:
	var out: Array = []
	for a in IP.get_local_addresses():
		var s := String(a)
		if s.count(".") == 3 and not s.begins_with("127.") and not s.begins_with("169.254"):
			out.append(s)
	return ", ".join(out) if out.size() > 0 else "indisponível"

# ───────────────────────────── configurações ─────────────────────────────
func _slider(v: VBoxContainer, label: String, mn: float, mx: float, step: float, key: String, fmt := "%.2f") -> void:
	var l := G.label("%s: %s" % [label, fmt % float(G.cfg[key])], 20)
	v.add_child(l)
	var sl := HSlider.new()
	sl.min_value = mn
	sl.max_value = mx
	sl.step = step
	sl.value = float(G.cfg[key])
	sl.custom_minimum_size = Vector2(0, 40)
	sl.value_changed.connect(func(x: float):
		G.cfg[key] = x
		l.text = "%s: %s" % [label, fmt % x]
		if key == "volume":
			G.apply_audio())
	v.add_child(sl)

func _settings() -> void:
	var v := _frame("CONFIGURAÇÕES")
	var col := VBoxContainer.new()
	_slider(col, "Sensibilidade", 0.3, 3.0, 0.05, "sens")
	_slider(col, "Volume", 0.0, 1.5, 0.05, "volume")
	_slider(col, "Campo de visão", 60.0, 100.0, 1.0, "fov", "%d")
	_slider(col, "Tamanho dos botões", 0.7, 1.4, 0.05, "hud")
	var qb := G.button("Qualidade gráfica: %s" % QUALITY_NAMES[clampi(int(G.cfg.quality), 0, 2)], func(): pass, 22, 0, 58)
	qb.pressed.connect(func():
		G.cfg.quality = (int(G.cfg.quality) + 1) % 3
		qb.text = "Qualidade gráfica: %s" % QUALITY_NAMES[int(G.cfg.quality)])
	col.add_child(qb)
	var lb := G.button("Botões de tiro à esquerda: %s" % ("SIM" if G.cfg.left else "NÃO"), func(): pass, 22, 0, 58)
	lb.pressed.connect(func():
		G.cfg.left = not G.cfg.left
		lb.text = "Botões de tiro à esquerda: %s" % ("SIM" if G.cfg.left else "NÃO"))
	col.add_child(lb)
	col.add_child(G.label("Qualidade Alta usa mais bateria e esquenta o aparelho. Em celular modesto prefira Baixa ou Média.", 16, Color(0.7, 0.7, 0.66)))
	v.add_child(_panel(_scroll(col)))
	var bar := HBoxContainer.new()
	v.add_child(bar)
	bar.add_child(G.button("VOLTAR", func():
		G.save_game()
		_go("hub"), 24, 200, 62))
