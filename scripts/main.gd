extends Node
## Ponto de entrada: menu, ou modos de teste (--test=...).

func _ready() -> void:
	match G.test_mode:
		"script":
			var sc: Node = (load(_arg("script")) as GDScript).new()
			add_child(sc)
		_:
			_show_menu()

var menu: Menu
var raid: Raid
var _load_layer: CanvasLayer
var _load_bar: ProgressBar
var _load_txt: Label

func _show_menu(notice := "") -> void:
	menu = Menu.new()
	menu.notice = notice
	add_child(menu)
	menu.play.connect(_begin)

const TIPS := [
	"Barulho atrai infectados. Correr e atirar chama a rua inteira.",
	"Agachado você é bem mais difícil de ser visto.",
	"Armários de armas e cofres ficam em prédios mais ricos — e mais perigosos.",
	"Granada no meio de uma horda resolve, mas todo mundo ouve.",
	"Se não extrair a tempo, você não volta. O que está na mochila é perdido.",
	"Antibiótico corta a infecção; bandagem estanca o sangramento.",
]

func _make_loading() -> void:
	_load_layer = CanvasLayer.new()
	_load_layer.layer = 50
	add_child(_load_layer)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.022, 0.026)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_layer.add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.custom_minimum_size = Vector2(760, 0)
	v.position = Vector2(260, 250)
	_load_layer.add_child(v)
	v.add_child(G.label("SAMPA ZERO", 64, Color(0.95, 0.9, 0.82), true))
	_load_txt = G.label("Preparando…", 22, Color(0.8, 0.8, 0.76))
	v.add_child(_load_txt)
	_load_bar = ProgressBar.new()
	_load_bar.custom_minimum_size = Vector2(0, 22)
	_load_bar.max_value = 1.0
	_load_bar.show_percentage = false
	_load_bar.theme = G.theme
	v.add_child(_load_bar)
	v.add_child(G.label(TIPS[randi() % TIPS.size()], 20, Color(0.7, 0.7, 0.66)))

func _on_progress(f: float, t: String) -> void:
	if _load_bar:
		_load_bar.value = f
	if _load_txt and t != "":
		_load_txt.text = t

var _cancel_join := false

func _begin(opts: Dictionary) -> void:
	if menu:
		menu.queue_free()
		menu = null
	_cancel_join = false
	_make_loading()
	await get_tree().process_frame
	raid = Raid.new()
	raid.name = "Raid"          # o caminho Main/Raid/Net precisa ser igual em todos os pares
	add_child(raid)
	raid.progress.connect(_on_progress)
	raid.finished.connect(_end_raid)
	var mode := String(opts.get("net", ""))
	if mode != "":
		var net := Net.new()
		net.name = "Net"
		raid.add_child(net)
		net.raid = raid
		raid.net = net
		var port := int(opts.get("port", 24567))
		if mode == "host":
			var err := net.host_game(port)
			if err != OK:
				_abort_start(opts, "Não foi possível abrir a sala (porta %d em uso?)." % port)
				return
		else:
			_on_progress(0.02, "Conectando a %s…" % String(opts.get("ip", "")))
			var err2 := net.join_game(String(opts.get("ip", "")), port)
			if err2 != OK:
				_abort_start(opts, "Endereço inválido.")
				return
			var res := {"done": false, "ok": false, "reason": ""}
			net.welcomed.connect(func(sv: int, m: String, _rt: float, si: int, pv: bool):
				res.done = true
				res.ok = true
				opts["seed"] = sv
				opts["mode"] = m
				opts["spawn_i"] = si
				opts["pvp"] = pv
				raid.raid_t = _rt)
			net.failed.connect(func(r: String):
				res.done = true
				res.reason = r)
			_make_cancel()
			var waited := 0.0
			while not res.done and waited < 120.0 and not _cancel_join:
				await get_tree().create_timer(0.25).timeout
				waited += 0.25
				if waited > 8.0 and not net.connected:
					res.done = true
					res.reason = "Sem resposta do anfitrião. Confira o IP, a porta e a rede."
				elif net.connected:
					_on_progress(0.05, "Conectado. Aguardando o anfitrião preparar a cidade…")
			if not res.ok:
				var why := String(res.reason)
				if why == "" and _cancel_join:
					why = "Conexão cancelada."
				elif why == "":
					why = "O anfitrião não respondeu a tempo."
				_abort_start(opts, why)
				return
	await raid.start(opts)
	if _load_layer:
		_load_layer.queue_free()
		_load_layer = null

func _make_cancel() -> void:
	if _load_layer == null:
		return
	var b := G.button("CANCELAR", func(): _cancel_join = true, 24, 280, 64)
	b.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	b.position = Vector2(60, 620)
	_load_layer.add_child(b)

func _abort_start(opts: Dictionary, why: String) -> void:
	# devolve o kit (foi retirado ao clicar) e volta ao menu com o aviso
	G.save.kit = (opts.get("kit", []) as Array).duplicate(true)
	G.save_game()
	if raid:
		raid.queue_free()
		raid = null
	if _load_layer:
		_load_layer.queue_free()
		_load_layer = null
	_show_menu(why)

func _end_raid(_ex: bool) -> void:
	if raid:
		if raid.net:
			(raid.net as Net).close()
		raid.queue_free()
		raid = null
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	G.set_indoor(false)
	_show_menu()

func _arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.substr(name.length() + 3)
	return def
