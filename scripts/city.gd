class_name City
extends Node3D
## Gera São Paulo pós-apocalíptica (distrito 435x435 m) de forma procedural e determinística a partir de uma semente.

signal progress(f: float, text: String)

const BLOCK := 64.0
const STREET := 19.2
const NB := 5
const PITCH := 83.2
const HALF := 217.6
const FH := 3.2
const YG := 0.1
const WT := 0.3
const DECK_Y := 6.4
const MINH_K := 2

const ZONES := [
	["fav", "res", "res", "ind", "ind"],
	["fav", "res", "res", "ind", "res"],
	["mid", "tow", "par", "tow", "mid"],
	["apt", "apt", "shop", "apt", "apt"],
	["apt", "shop", "apt", "apt", "fav"],
]
const ZONE_NAMES := {"fav": "Comunidade", "res": "Vila Residencial", "ind": "Zona Industrial", "mid": "Centro Velho", "tow": "Av. Paulista", "par": "Praça Central", "apt": "Conjuntos", "shop": "Comércio"}
const ZONE_TIER := {"fav": 1, "res": 1, "ind": 2, "mid": 2, "tow": 3, "par": 1, "apt": 2, "shop": 2}
const STREET_X := ["R. Augusta", "Av. Rebouças", "Elevado Minhocão", "R. da Consolação", "R. Oscar Freire", "Av. Brigadeiro"]
const STREET_Z := ["R. Frei Caneca", "R. Haddock Lobo", "Av. Angélica", "R. Bela Cintra", "Alameda Santos", "R. Pamplona"]

const LOOT := {
	"geladeira": [["agua", 10], ["enlatado", 10], ["barra", 8], ["analgesico", 2], ["pinga", 1.2], ["cobre", 1]],
	"armario": [["bandagem", 8], ["analgesico", 6], ["antibiotico", 3], ["adrenalina", 1.5], ["kit_medico", 1], ["relogio", 1], ["celular", 2], ["barra", 4]],
	"estante": [["celular", 3], ["radio", 2], ["bateria", 3], ["cobre", 5], ["notebook", 1.5], ["placa", 1], ["sinalizador", 2], ["relogio", 1.5], ["pendrive", 0.7], ["pinga", 1.5], ["enlatado", 3]],
	"caixa_mun": [["ammo_9", 8], ["ammo_45", 5], ["ammo_556", 6], ["ammo_762", 3], ["granada", 1.5]],
	"arsenal": [["pistola_9", 3], ["pistola_45", 2], ["rifle_556", 1.2], ["rifle_762", 0.6], ["rifle_caca", 0.45], ["katana", 0.3], ["colete_leve", 2], ["colete_pesado", 0.6], ["ammo_556", 3], ["ammo_762", 2], ["ammo_9", 3], ["facao", 1.5], ["granada", 1], ["mochila", 0.8]],
	"cofre": [["joia", 4], ["ouro", 1.2], ["maco", 5], ["pendrive", 2], ["relogio", 3], ["notebook", 1]],
	"gaveteiro": [["maco", 2], ["celular", 3], ["relogio", 1.5], ["joia", 1], ["bandagem", 3], ["pendrive", 0.6], ["barra", 3], ["faca", 1]],
	"caixote": [["cobre", 4], ["bateria", 2], ["enlatado", 3], ["sinalizador", 1], ["radio", 1], ["faca", 1], ["ammo_9", 2]],
	"mochila": [["bandagem", 4], ["ammo_9", 3], ["ammo_556", 2], ["ammo_45", 2], ["enlatado", 3], ["agua", 3], ["celular", 2], ["analgesico", 2], ["pistola_9", 1], ["colete_leve", 0.6], ["sinalizador", 1.5], ["radio", 1]],
	"cacamba": [["cobre", 4], ["barra", 2], ["agua", 2], ["bandagem", 1], ["celular", 1], ["bateria", 1]],
	"corpo": [["bandagem", 4], ["ammo_9", 3], ["ammo_556", 3], ["ammo_762", 1.5], ["pistola_9", 1.2], ["pistola_45", 1], ["rifle_556", 0.5], ["adrenalina", 1.2], ["kit_medico", 0.7], ["relogio", 1.2], ["celular", 2], ["colete_leve", 1], ["granada", 1], ["maco", 2]],
	"carro": [["bateria", 3], ["cobre", 3], ["radio", 2], ["enlatado", 2], ["agua", 2], ["mochila", 0.4], ["celular", 1], ["ammo_9", 1.5]],
}
const CONT_NAMES := {"geladeira": "Geladeira", "armario": "Armário", "estante": "Estante", "caixa_mun": "Caixa de Munição", "arsenal": "Armário de Armas", "cofre": "Cofre", "gaveteiro": "Gaveteiro", "caixote": "Caixote", "mochila": "Mochila Abandonada", "cacamba": "Caçamba", "corpo": "Corpo", "carro": "Porta-malas"}
const CONT_COUNT := {"geladeira": [1, 3], "armario": [1, 3], "estante": [2, 4], "caixa_mun": [1, 2], "arsenal": [2, 3], "cofre": [1, 2], "gaveteiro": [1, 3], "caixote": [1, 3], "mochila": [2, 4], "cacamba": [1, 3], "corpo": [2, 4], "carro": [1, 2]}

var world_seed := 1
var r := RandomNumberGenerator.new()
var containers: Array = []
var mob_spawns: Array = []
var player_spawns: Array = []
var extract_sites: Array = []
var interior_lights: Array = []
var blocks: Array = []
var buildings: Array = []
var cars: Array = []
var trees: Array = []
var nav: AStarGrid2D
var blocked: Array = []
var _cid := 0
var _lamp_pts: Array = []
var _built := false
var _decor_mb: MB

func sc(k: int) -> float:
	return -HALF + k * PITCH + STREET * 0.5

func block_origin(i: int, j: int) -> Vector2:
	return Vector2(-HALF + STREET + i * PITCH, -HALF + STREET + j * PITCH)

func _rf(a: float, b: float) -> float:
	return r.randf_range(a, b)

func _ri(a: int, b: int) -> int:
	return r.randi_range(a, b)

func _chance(p: float) -> bool:
	return r.randf() < p

func _tint(lo := 0.82, hi := 1.08) -> Color:
	var v := _rf(lo, hi)
	return Color(v * _rf(0.96, 1.04), v * _rf(0.96, 1.04), v * _rf(0.94, 1.04))

func _snap(v: float, step := FH) -> float:
	return roundf(v / step) * step

# ───────────────────────────────────────── geração ─────────────────────────────────────────
func generate(sd: int) -> void:
	world_seed = sd
	r.seed = sd * 7919 + 13
	_decor_mb = MB.new()
	_ground()
	for j in NB:
		for i in NB:
			progress.emit(float(j * NB + i) / (NB * NB) * 0.8, "Construindo %s…" % ZONE_NAMES[ZONES[j][i]])
			_block(i, j, ZONES[j][i])
			await get_tree().process_frame
	progress.emit(0.82, "Erguendo o Elevado…")
	_minhocao()
	_perimeter()
	await get_tree().process_frame
	progress.emit(0.88, "Fiação e postes…")
	_street_furniture()
	_street_decay()
	_vflush()
	_decor_mb.node(self, true, 260.0)
	await get_tree().process_frame
	progress.emit(0.92, "Abandonando carros…")
	_cars()
	await get_tree().process_frame
	progress.emit(0.96, "Mapeando ruas…")
	_build_nav()
	_make_spawns()
	_make_extracts()
	progress.emit(1.0, "Pronto")
	_built = true

func _ground() -> void:
	var g := MB.new()
	var H := HALF
	g.quad("road", Vector3(-H, 0, H), Vector3(H, 0, H), Vector3(H, 0, -H), Vector3(-H, 0, -H), Color(1, 1, 1), true, Vector2(1, 1))
	# marcações de rua: agora feitas no shader do asfalto (desgastadas)
	var yel := "#c9ad4a"
	var wht := "#bdbdb5"
	for k in 0:
		var c := sc(k)
		for axis in 2:
			var skipk := (axis == 0 and k == MINH_K)
			# faixas centrais tracejadas
			var t := -H + 1.0
			while t < H - 4.0:
				var near_int := false
				for kk in NB + 1:
					if absf(t + 1.5 - sc(kk)) < STREET * 0.5 + 1.5:
						near_int = true
				if not near_int:
					var a := 0.55 + 0.4 * r.randf()
					var col := Color(a, a, a)
					if axis == 0:
						g.quad(yel, Vector3(t, 0.02, c + 0.09), Vector3(t + 3.0, 0.02, c + 0.09), Vector3(t + 3.0, 0.02, c - 0.09), Vector3(t, 0.02, c - 0.09), col)
					else:
						g.quad(yel, Vector3(c - 0.09, 0.02, t + 3.0), Vector3(c + 0.09, 0.02, t + 3.0), Vector3(c + 0.09, 0.02, t), Vector3(c - 0.09, 0.02, t), col)
				t += 7.0
			# linhas de borda
			for sgn in [-1.0, 1.0]:
				var off: float = sgn * (STREET * 0.5 - 0.9)
				var s0 := -H
				while s0 < H:
					var near_i := false
					for kk in NB + 1:
						if absf(s0 + 2.5 - sc(kk)) < STREET * 0.5 + 2.5:
							near_i = true
					if not near_i:
						var a2 := 0.45 + 0.4 * r.randf()
						var c2 := Color(a2, a2, a2)
						if axis == 0:
							g.quad(wht, Vector3(s0, 0.02, c + off + 0.07), Vector3(s0 + 5.0, 0.02, c + off + 0.07), Vector3(s0 + 5.0, 0.02, c + off - 0.07), Vector3(s0, 0.02, c + off - 0.07), c2)
						else:
							g.quad(wht, Vector3(c + off - 0.07, 0.02, s0 + 5.0), Vector3(c + off + 0.07, 0.02, s0 + 5.0), Vector3(c + off + 0.07, 0.02, s0), Vector3(c + off - 0.07, 0.02, s0), c2)
					s0 += 5.0
	# faixas de pedestre em cada interseção
	for ki in 0:
		for kj in 0:
			var cx := sc(ki)
			var cz := sc(kj)
			var h := STREET * 0.5 + 1.2
			for s in 4:
				for q in 8:
					var u := -STREET * 0.5 + 1.2 + q * 2.1
					var a3 := 0.5 + 0.4 * r.randf()
					var c3 := Color(a3, a3, a3)
					if s < 2:
						var zz := cz + (h if s == 0 else -h) + (0.0)
						g.quad(wht, Vector3(cx + u, 0.021, zz + 1.5), Vector3(cx + u + 0.9, 0.021, zz + 1.5), Vector3(cx + u + 0.9, 0.021, zz - 1.5), Vector3(cx + u, 0.021, zz - 1.5), c3)
					else:
						var xx := cx + (h if s == 2 else -h)
						g.quad(wht, Vector3(xx - 1.5, 0.021, cz + u + 0.9), Vector3(xx + 1.5, 0.021, cz + u + 0.9), Vector3(xx + 1.5, 0.021, cz + u), Vector3(xx - 1.5, 0.021, cz + u), c3)
	# manchas e sangue no asfalto
	for n in 90:
		var p := Vector3(_rf(-H + 10, H - 10), 0.024, _rf(-H + 10, H - 10))
		var sz := _rf(1.2, 3.4)
		var nm := "dec:blood_%d" % _ri(0, 3)
		var ang := _rf(0, TAU)
		g.set_xf(p, ang)
		g.quad(nm, Vector3(-sz, 0, sz), Vector3(sz, 0, sz), Vector3(sz, 0, -sz), Vector3(-sz, 0, -sz), Color(1, 1, 1, _rf(0.35, 0.8)))
		g.clear_xf()
	# terreno externo
	var o := MB.new()
	o.quad("mato", Vector3(-900, -0.08, 900), Vector3(900, -0.08, 900), Vector3(900, -0.08, -900), Vector3(-900, -0.08, -900), Color(0.55, 0.55, 0.5), false, Vector2(1, 1))
	var body := g.node(self, false, 0.0)
	body.name = "Ground"
	var mi := MeshInstance3D.new()
	mi.mesh = o.build()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ───────────────────────────────────────── paredes ─────────────────────────────────────────
func _P(axis: int, a: float, p: float, y: float) -> Vector3:
	return Vector3(a, y, p) if axis == 0 else Vector3(p, y, a)

func _wq(mb: MB, axis: int, key: String, pts: Array, tint: Color) -> void:
	var v: Array = []
	for q in pts:
		v.append(_P(axis, q[0], q[1], q[2]))
	if axis == 1:
		v = [v[0], v[3], v[2], v[1]]
	mb.quad(key, v[0], v[1], v[2], v[3], tint)

func _wall(mb: MB, axis: int, a0: float, a1: float, po: float, pi: float, y0: float, y1: float, k_out: String, k_in: String, tint: Color, j0: bool, j1: bool, cap_top := false, cap_bot := false, collide := true, itint := Color.WHITE, nav_block := true) -> void:
	if a1 - a0 < 0.01 or y1 - y0 < 0.01:
		return
	var s := signf(po - pi)
	var pmax := maxf(po, pi)
	var pmin := minf(po, pi)
	if s > 0:
		_wq(mb, axis, k_out, [[a0, po, y0], [a1, po, y0], [a1, po, y1], [a0, po, y1]], tint)
		_wq(mb, axis, k_in, [[a1, pi, y0], [a0, pi, y0], [a0, pi, y1], [a1, pi, y1]], itint)
	else:
		_wq(mb, axis, k_out, [[a1, po, y0], [a0, po, y0], [a0, po, y1], [a1, po, y1]], tint)
		_wq(mb, axis, k_in, [[a0, pi, y0], [a1, pi, y0], [a1, pi, y1], [a0, pi, y1]], itint)
	if j1:
		_wq(mb, axis, k_in, [[a1, pmax, y0], [a1, pmin, y0], [a1, pmin, y1], [a1, pmax, y1]], itint)
	if j0:
		_wq(mb, axis, k_in, [[a0, pmin, y0], [a0, pmax, y0], [a0, pmax, y1], [a0, pmin, y1]], itint)
	if cap_top:
		_wq(mb, axis, k_in, [[a0, pmax, y1], [a1, pmax, y1], [a1, pmin, y1], [a0, pmin, y1]], itint)
	if cap_bot:
		_wq(mb, axis, k_in, [[a0, pmin, y0], [a1, pmin, y0], [a1, pmax, y0], [a0, pmax, y0]], itint)
	if collide:
		var mn := _P(axis, a0, pmin, y0)
		var mx := _P(axis, a1, pmax, y1)
		mb.colbox(mn, mx)
		if nav_block:
			var rc := Rect2(mn.x, mn.z, mx.x - mn.x, mx.z - mn.z)
			blocked.append(rc.grow(0.35))

## parede com aberturas [{c, w, h}] ordenadas
func _wall_open(mb: MB, axis: int, a0: float, a1: float, po: float, pi: float, y0: float, y1: float, k_out: String, k_in: String, tint: Color, ops: Array, itint := Color.WHITE, topcap := false) -> void:
	ops.sort_custom(func(a, b): return a.c < b.c)
	var cur := a0
	var first := true
	for o in ops:
		var o0: float = o.c - o.w * 0.5
		var o1: float = o.c + o.w * 0.5
		_wall(mb, axis, cur, o0, po, pi, y0, y1, k_out, k_in, tint, not first, true, topcap, false, true, itint)
		_wall(mb, axis, o0, o1, po, pi, y0 + o.h, y1, k_out, k_in, tint, false, false, topcap, true, true, itint, false)
		# colisão do verga (para bloquear pulo por cima): a abertura tem altura h
		cur = o1
		first = false
	_wall(mb, axis, cur, a1, po, pi, y0, y1, k_out, k_in, tint, not first, false, topcap, false, true, itint)

# ───────────────────────────────────────── blocos ─────────────────────────────────────────
func _block(i: int, j: int, zone: String) -> void:
	var o := block_origin(i, j)
	var mb := MB.new()
	var bx := o.x
	var bz := o.y
	var tint := Color(0.9, 0.9, 0.88)
	mb.box(Vector3(bx, 0, bz), Vector3(bx + BLOCK, YG, bz + BLOCK), "concreto", "calcada", "concreto", tint, true, ["-y"])
	# piso interno do quarteirão
	var gk := "terra"
	match zone:
		"par", "res": gk = "mato"
		"ind": gk = "concreto"
		"shop": gk = "asfalto"
		"tow": gk = "pedra"
	var inner := 3.2
	var gtint := Color(0.75, 0.75, 0.7)
	mb.quad(gk, Vector3(bx + inner, YG + 0.012, bz + BLOCK - inner), Vector3(bx + BLOCK - inner, YG + 0.012, bz + BLOCK - inner), Vector3(bx + BLOCK - inner, YG + 0.012, bz + inner), Vector3(bx + inner, YG + 0.012, bz + inner), gtint)
	# manchas de mato/terra sobre calçada
	for n in 14:
		var p := Vector3(bx + _rf(0, BLOCK), YG + 0.016, bz + _rf(0, BLOCK))
		var sz := _rf(0.8, 2.6)
		mb.set_xf(p, _rf(0, TAU))
		mb.quad("mato", Vector3(-sz, 0, sz), Vector3(sz, 0, sz), Vector3(sz, 0, -sz), Vector3(-sz, 0, -sz), Color(0.6, 0.62, 0.5))
		mb.clear_xf()
	var zr := Rect2(bx, bz, BLOCK, BLOCK)
	match zone:
		"res": _blk_res(mb, bx, bz, zone)
		"apt": _blk_apt(mb, bx, bz, zone)
		"tow": _blk_tow(mb, bx, bz, zone)
		"mid": _blk_mid(mb, bx, bz, zone)
		"shop": _blk_shop(mb, bx, bz, zone)
		"fav": _blk_fav(mb, bx, bz, zone)
		"ind": _blk_ind(mb, bx, bz, zone)
		"par": _blk_par(mb, bx, bz, zone)
	# vegetação rasteira ao longo das calçadas
	for n in 60:
		var side := _ri(0, 3)
		var t := _rf(0, BLOCK)
		var p2 := Vector3()
		match side:
			0: p2 = Vector3(bx + t, YG, bz + 0.2)
			1: p2 = Vector3(bx + t, YG, bz + BLOCK - 0.2)
			2: p2 = Vector3(bx + 0.2, YG, bz + t)
			_: p2 = Vector3(bx + BLOCK - 0.2, YG, bz + t)
		_tuft(mb, p2, _rf(0.7, 1.5))
	_vflush()
	var body := mb.node(self, true, 330.0)
	body.name = "Blk_%d_%d" % [i, j]
	blocks.append({"i": i, "j": j, "zone": zone, "rect": zr, "body": body})

const WIN_FAC := ["par_ocre", "par_verde", "par_salmao", "par_azul", "par_branco", "par_cinza", "tijolo"]

func _win_weights(st: Dictionary) -> Array:
	# a, b(quebrada), c(grade), d(tábuas), e(persiana), f(vazia)
	match String(st.zone):
		"fav": return [0.22, 0.2, 0.2, 0.18, 0.1, 0.10]
		"ind": return [0.35, 0.3, 0.1, 0.1, 0.1, 0.05]
		"tow": return [0.4, 0.3, 0.05, 0.1, 0.05, 0.10]
		_: return [0.36, 0.22, 0.14, 0.12, 0.1, 0.06]

func _pick_win(w: Array) -> String:
	var x := _rf(0, 1)
	var acc := 0.0
	var names := ["win_a", "win_b", "win_c", "win_d", "win_e", "win_f"]
	for i in w.size():
		acc += w[i]
		if x < acc:
			return names[i]
	return "win_a"

var _vinst := {}
var _vcol := {}
const VIS_END := {"grass_1": 85.0, "grass_2": 85.0, "grass_3": 85.0, "grass_tall": 95.0, "bush_1": 120.0, "bush_2": 120.0, "tree_a": 210.0, "tree_b": 210.0, "tree_dead": 190.0, "palm_a": 210.0, "palm_b": 200.0, "weed_rosette": 70.0, "weed_tall": 75.0, "weed_dry": 75.0, "rubble_a": 130.0, "rubble_b": 150.0, "rubble_c": 110.0, "slab_a": 120.0, "slab_b": 120.0, "slab_c": 130.0, "bags_a": 90.0, "bags_b": 90.0, "tire_a": 80.0, "tires_b": 90.0, "barrel_a": 90.0, "barrel_b": 90.0, "pallet_a": 80.0, "boxes_a": 80.0, "dump_a": 150.0, "dump_b": 150.0, "jersey_a": 140.0, "cone_a": 70.0, "win_a": 75.0, "win_b": 75.0, "win_c": 75.0, "win_d": 75.0, "win_e": 75.0, "win_f": 75.0, "ac_a": 75.0, "ac_b": 75.0, "ivy_1": 110.0, "ivy_2": 110.0, "ivy_3": 110.0, "vine_1": 100.0}
const VSHADOW := ["rubble_a", "rubble_b", "dump_a", "dump_b", "jersey_a", "tree_a", "tree_b", "tree_dead", "palm_a", "palm_b", "bush_2"]

func _vadd(kit: String, tr: Transform3D, col := Color.WHITE) -> void:
	if not _vinst.has(kit):
		_vinst[kit] = []
		_vcol[kit] = []
	_vinst[kit].append(tr)
	_vcol[kit].append(col)

func _vflush() -> void:
	for kit in _vinst.keys():
		var arr: Array = _vinst[kit]
		if arr.is_empty():
			continue
		var cols: Array = _vcol[kit]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.instance_count = arr.size()
		mm.mesh = G.kit_mesh(kit)
		for k in arr.size():
			mm.set_instance_transform(k, arr[k])
			mm.set_instance_color(k, cols[k])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.name = "V_" + kit
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kit in VSHADOW else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = VIS_END.get(kit, 100.0)
		mi.visibility_range_end_margin = 12.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		add_child(mi)
	_vinst.clear()
	_vcol.clear()

func _tuft(mb: MB, p: Vector3, sz: float) -> void:
	var kit: String = ["grass_1", "grass_2", "grass_3", "grass_tall"][_ri(0, 3)]
	var yaw := _rf(0, TAU)
	if sz > 1.25 and _chance(0.4):
		kit = ["bush_1", "bush_2"][_ri(0, 1)]
		sz *= 0.8
	var k := _rf(0.8, 1.15)
	var tint := Color(k * _rf(0.9, 1.1), k, k * _rf(0.85, 1.0))
	if kit.begins_with("grass"):
		sz *= 1.1
	_vadd(kit, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sz, sz * _rf(0.8, 1.2), sz)), p), tint)

func _tree(mb: MB, p: Vector3, h: float) -> void:
	var rr := _rf(0, 1)
	var kit := "tree_a"
	var sc := h / 8.5
	if rr < 0.40:
		kit = "tree_a"
	elif rr < 0.72:
		kit = "tree_b"
		sc = h / 9.5
	elif rr < 0.82:
		kit = "tree_dead"
		sc = h / 7.5
	elif rr < 0.92:
		kit = "palm_a"
		sc = h / 9.5
	else:
		kit = "palm_b"
		sc = h / 7.0
	var k := _rf(0.8, 1.12)
	_vadd(kit, Transform3D(Basis(Vector3.UP, _rf(0, TAU)).scaled(Vector3(sc, sc * _rf(0.9, 1.1), sc)), p), Color(k, k * _rf(0.92, 1.05), k * _rf(0.85, 1.0)))
	mb.colbox(p - Vector3(0.25, 0, 0.25), p + Vector3(0.25, h * 0.6, 0.25))
	blocked.append(Rect2(p.x - 0.4, p.z - 0.4, 0.8, 0.8))
	trees.append(p)

func _front_side(x0: float, z0: float, w: float, d: float, bx: float, bz: float) -> String:
	var dn := z0 - bz
	var ds := (bz + BLOCK) - (z0 + d)
	var dw := x0 - bx
	var de := (bx + BLOCK) - (x0 + w)
	var m := minf(minf(dn, ds), minf(dw, de))
	if m == dn: return "n"
	if m == ds: return "s"
	if m == dw: return "w"
	return "e"

const FAC_APT := ["par_ocre", "par_verde", "par_salmao", "par_azul", "par_branco", "par_cinza"]
const FAC_HOUSE := ["par_ocre", "par_verde", "tijolo", "par_salmao", "par_branco", "par_azul"]

# estilo base
func _style(zone: String) -> Dictionary:
	return {"zone": zone, "fac": "par_ocre", "tint": _tint(), "floors": 2, "gfh": FH, "roof": "flat", "doors": 1, "bal": false, "ac": 0.1, "tank": false, "vines": 0.35, "pixo": 0.15, "ncont": [1, 2], "shop": false, "enter": true, "front": "s", "spawn": 0.4, "awning": false}

# ───────────────────────────────────────── edifício ─────────────────────────────────────────
func _bldg(mb: MB, x0: float, z0: float, w: float, d: float, st: Dictionary, bx: float, bz: float) -> Dictionary:
	var x1 := x0 + w
	var z1 := z0 + d
	var floors: int = st.floors
	var gfh: float = st.gfh
	var yb := YG
	var ytop := yb + gfh + (floors - 1) * FH
	var fac: String = st.fac
	var tint: Color = st.tint
	var front: String = st.front if st.has("front") and st.front != "" else _front_side(x0, z0, w, d, bx, bz)
	var t := WT
	var iw := "int_wall"
	var itint := Color(1, 1, 1)
	# portas
	var door_w := 1.7
	var door_h := 2.5
	var doors := {}
	var sides := ["n", "s", "w", "e"]
	var want: Array = [front]
	if st.doors > 1:
		var opp := {"n": "s", "s": "n", "w": "e", "e": "w"}
		want.append(opp[front])
	if st.get("shop", false) and w >= 9.0:
		pass
	for sd in want:
		var L := w if (sd == "n" or sd == "s") else d
		var a0 := x0 if (sd == "n" or sd == "s") else z0
		var wide := door_w
		var hh := door_h
		if st.get("big_door", false) and sd == front:
			wide = 4.2
			hh = 3.6
		var c := a0 + _rf(wide * 0.5 + 1.2, maxf(L - wide * 0.5 - 1.2, wide * 0.5 + 1.3))
		if st.get("shop", false) and sd == front:
			c = a0 + _snap(L * 0.5, 0.8)
		doors[sd] = {"c": c, "w": wide, "h": hh}
	# paredes do térreo
	var gy1 := yb + gfh
	var tintg := tint
	# N (z0, fora = -z)
	for sd in sides:
		var ops: Array = []
		if doors.has(sd):
			ops.append(doors[sd])
		# janelas reais (buracos) em algumas casas: não — janelas são pintadas na fachada
		match sd:
			"n": _wall_open(mb, 0, x0, x1, z0, z0 + t, yb, gy1, fac, iw, tintg, ops, itint)
			"s": _wall_open(mb, 0, x0, x1, z1, z1 - t, yb, gy1, fac, iw, tintg, ops, itint)
			"w": _wall_open(mb, 1, z0 + t, z1 - t, x0, x0 + t, yb, gy1, fac, iw, tintg, ops, itint)
			"e": _wall_open(mb, 1, z0 + t, z1 - t, x1, x1 - t, yb, gy1, fac, iw, tintg, ops, itint)
	# cantos: pequenas bordas verticais nas paredes W/E sem jambas problemáticas
	# piso e teto do térreo
	mb.quad("int_floor", Vector3(x0 + t, yb + 0.01, z1 - t), Vector3(x1 - t, yb + 0.01, z1 - t), Vector3(x1 - t, yb + 0.01, z0 + t), Vector3(x0 + t, yb + 0.01, z0 + t), Color(1, 1, 1))
	mb.quad("int_ceil", Vector3(x0 + t, gy1, z0 + t), Vector3(x1 - t, gy1, z0 + t), Vector3(x1 - t, gy1, z1 - t), Vector3(x0 + t, gy1, z1 - t), Color(1, 1, 1))
	# andares superiores (maciço)
	var roofk := "roof"
	var gable: bool = st.roof == "gable"
	if floors * FH + (gfh - FH) > FH + 0.01 or true:
		var top_y := ytop
		if gable:
			top_y = ytop
		if not gable and floors >= 4 and w >= 9.0 and d >= 9.0 and String(st.zone) in ["apt", "tow", "mid", "ind"] and _chance(0.34):
			st["ruin"] = _ruin_boxes(mb, x0, z0, x1, z1, gy1, floors, fac, roofk, tint)
		else:
			mb.box(Vector3(x0, gy1, z0), Vector3(x1, top_y, z1), fac, roofk, fac, tint, true, ["-y"] + ([] if not gable else ["+y"]))
	if gable:
		_gable(mb, Vector3((x0 + x1) * 0.5, top_y_of(ytop), (z0 + z1) * 0.5), w, d, fac, tint, st)
	elif not st.has("ruin"):
		_roof_stuff(mb, x0, z0, x1, z1, ytop, st, tint)
	# detalhes de fachada
	_facade_details(mb, x0, z0, x1, z1, yb, ytop, floors, st, front, doors, tint)
	# interior
	var rooms := _interior(mb, x0, z0, x1, z1, yb, gfh, st, doors, front)
	var rec := {"rect": Rect2(x0, z0, w, d), "floors": floors, "front": front, "doors": doors, "zone": st.zone, "rooms": rooms, "h": ytop, "ruin": st.has("ruin")}
	buildings.append(rec)
	return rec


## prédio parcialmente desabado: andares superiores perdem um canto em degraus; entulho e mato nos degraus
func _ruin_boxes(mb: MB, x0: float, z0: float, x1: float, z1: float, gy1: float, floors: int, fac: String, roofk: String, tint: Color) -> Array:
	var w := x1 - x0
	var d := z1 - z0
	var fb := _ri(2, floors - 2)
	var cxs := 1.0 if _chance(0.5) else -1.0
	var czs := 1.0 if _chance(0.5) else -1.0
	var fxm := _rf(0.38, 0.62)
	var fzm := _rf(0.38, 0.62)
	var rects: Array = []
	var ystart := gy1 + (fb - 1) * FH
	# corpo inteiro até o andar de quebra
	mb.box(Vector3(x0, gy1, z0), Vector3(x1, ystart, z1), fac, roofk, fac, tint, true, ["-y", "+y"])
	var n := floors - fb
	for f in range(fb, floors):
		var k := float(f - fb + 1) / float(n)
		var rw := w * fxm * k
		var rd := d * fzm * k
		var rx0 := x1 - rw if cxs > 0 else x0
		var rx1 := x1 if cxs > 0 else x0 + rw
		var rz0 := z1 - rd if czs > 0 else z0
		var rz1 := z1 if czs > 0 else z0 + rd
		var ya := gy1 + (f - 1) * FH
		var yb2 := ya + FH
		# L: faixa sem o canto em z + faixa em x sem o canto
		var zA0 := z0 if czs > 0 else rz1
		var zA1 := rz0 if czs > 0 else z1
		var xB0 := x0 if cxs > 0 else rx1
		var xB1 := rx0 if cxs > 0 else x1
		mb.box(Vector3(x0, ya, zA0), Vector3(x1, yb2, zA1), fac, roofk, fac, tint * Color(0.92, 0.92, 0.92), true, ["-y"])
		mb.box(Vector3(xB0, ya, rz0), Vector3(xB1, yb2, rz1), fac, roofk, fac, tint * Color(0.92, 0.92, 0.92), true, ["-y"])
		rects.append({"f": f, "r": Rect2(rx0, rz0, rx1 - rx0, rz1 - rz0)})
		# laje exposta com ferragens no degrau
		mb.box(Vector3(rx0, ya - 0.18, rz0), Vector3(rx1, ya, rz1), "concreto", "concreto", "concreto", Color(0.62, 0.6, 0.58), false)
	# entulho e mato sobre o degrau principal e no chão ao lado
	var ex0: float = rects[0].r.position.x
	var ez0: float = rects[0].r.position.y
	var ew: float = rects[0].r.size.x
	var ed: float = rects[0].r.size.y
	for q in _ri(3, 6):
		_vadd(["rubble_a", "rubble_b", "rubble_c"][_ri(0, 2)], Transform3D(Basis(Vector3.UP, _rf(0, TAU)).scaled(Vector3.ONE * _rf(1.0, 1.7)), Vector3(ex0 + _rf(0.8, maxf(0.9, ew - 0.8)), ystart, ez0 + _rf(0.8, maxf(0.9, ed - 0.8)))), Color(_rf(0.85, 1.0), _rf(0.85, 1.0), _rf(0.85, 1.0)))
	for q in _ri(10, 18):
		_tuft(mb, Vector3(ex0 + _rf(0.5, maxf(0.6, ew - 0.5)), ystart, ez0 + _rf(0.5, maxf(0.6, ed - 0.5))), _rf(1.0, 2.0))
	if _chance(0.7):
		_vadd("tree_b", Transform3D(Basis(Vector3.UP, _rf(0, TAU)).scaled(Vector3.ONE * _rf(0.45, 0.75)), Vector3(ex0 + ew * _rf(0.3, 0.7), ystart, ez0 + ed * _rf(0.3, 0.7))), Color(0.9, 0.95, 0.85))
	# pilha de escombros no chão, fora do canto desabado
	var gx := (x1 + 2.4) if cxs > 0 else (x0 - 2.4)
	var gz := (z1 + 2.4) if czs > 0 else (z0 - 2.4)
	_vadd("rubble_b", Transform3D(Basis(Vector3.UP, _rf(0, TAU)).scaled(Vector3.ONE * _rf(1.5, 2.2)), Vector3(gx, YG, gz)), Color(0.9, 0.9, 0.9))
	_vadd("rubble_b", Transform3D(Basis(Vector3.UP, _rf(0, TAU)).scaled(Vector3.ONE * _rf(1.2, 1.8)), Vector3(gx - cxs * 3.0, YG, gz - czs * 1.0)), Color(0.9, 0.9, 0.9))
	for q in 6:
		_tuft(mb, Vector3(gx + _rf(-3, 3), YG, gz + _rf(-3, 3)), _rf(1.2, 2.2))
	return rects

func _in_ruin(st: Dictionary, f: int, p: Vector3) -> bool:
	if not st.has("ruin"):
		return false
	for e in st.ruin:
		if f >= int(e.f) and Rect2(e.r).grow(0.9).has_point(Vector2(p.x, p.z)):
			return true
	return false

func top_y_of(v: float) -> float:
	return v

func _gable(mb: MB, center: Vector3, w: float, d: float, fac: String, tint: Color, st: Dictionary) -> void:
	var ridge_x := w >= d
	var hw := (w if ridge_x else d) * 0.5     # meio comprimento (ao longo da cumeeira)
	var hd := (d if ridge_x else w) * 0.5     # meia largura (perpendicular)
	var ov := 0.5
	var rise := (hd + ov) * tan(deg_to_rad(23.0))
	var yt := center.y
	var yb2 := yt - 0.35
	var yr := yt + rise
	var rk := "telha" if st.zone != "fav" else "zinco"
	var rt := Color(_rf(0.8, 1.1), _rf(0.7, 1.0), _rf(0.7, 0.95))
	mb.set_xf(Vector3(center.x, 0, center.z), 0.0 if ridge_x else PI * 0.5)
	# face norte (-z) e sul (+z) em coordenadas locais
	mb.quad(rk, Vector3(hw + ov, yb2, -hd - ov), Vector3(-hw - ov, yb2, -hd - ov), Vector3(-hw - ov, yr, 0), Vector3(hw + ov, yr, 0), rt, true)
	mb.quad(rk, Vector3(-hw - ov, yb2, hd + ov), Vector3(hw + ov, yb2, hd + ov), Vector3(hw + ov, yr, 0), Vector3(-hw - ov, yr, 0), rt, true)
	# oitões
	mb.tri(fac, Vector3(hw, yt, hd), Vector3(hw, yt, -hd), Vector3(hw, yr, 0), tint, true)
	mb.tri(fac, Vector3(-hw, yt, -hd), Vector3(-hw, yt, hd), Vector3(-hw, yr, 0), tint, true)
	mb.clear_xf()

func _roof_stuff(mb: MB, x0: float, z0: float, x1: float, z1: float, y: float, st: Dictionary, tint: Color) -> void:
	var pk := 0.45
	var th := 0.28
	var ck := "concreto"
	var pt := tint * 0.9
	pt.a = 1.0
	# platibanda
	mb.box(Vector3(x0, y, z0), Vector3(x1, y + pk, z0 + th), ck, "concreto", ck, pt, false)
	mb.box(Vector3(x0, y, z1 - th), Vector3(x1, y + pk, z1), ck, "concreto", ck, pt, false)
	mb.box(Vector3(x0, y, z0 + th), Vector3(x0 + th, y + pk, z1 - th), ck, "concreto", ck, pt, false)
	mb.box(Vector3(x1 - th, y, z0 + th), Vector3(x1, y + pk, z1 - th), ck, "concreto", ck, pt, false)
	var w := x1 - x0
	var d := z1 - z0
	# caixa d'água
	if st.get("tank", false) or _chance(0.35):
		var tx := _rf(x0 + 2.0, maxf(x0 + 2.1, x1 - 2.0))
		var tz := _rf(z0 + 2.0, maxf(z0 + 2.1, z1 - 2.0))
		mb.box(Vector3(tx - 1.0, y, tz - 1.0), Vector3(tx - 0.8, y + 1.2, tz - 0.8), "#3a3a3a", "", "", Color.WHITE, false)
		mb.box(Vector3(tx + 0.8, y, tz + 0.8), Vector3(tx + 1.0, y + 1.2, tz + 1.0), "#3a3a3a", "", "", Color.WHITE, false)
		mb.box(Vector3(tx - 1.0, y, tz + 0.8), Vector3(tx - 0.8, y + 1.2, tz + 1.0), "#3a3a3a", "", "", Color.WHITE, false)
		mb.box(Vector3(tx + 0.8, y, tz - 1.0), Vector3(tx + 1.0, y + 1.2, tz - 0.8), "#3a3a3a", "", "", Color.WHITE, false)
		mb.cyl(Vector3(tx, y + 1.2, tz), 1.15, 1.35, 12, "#2f6d9e", "#2a5f8a", Color(_rf(0.85, 1.1), _rf(0.85, 1.1), _rf(0.85, 1.1)))
		mb.cyl(Vector3(tx, y + 2.55, tz), 0.9, 0.12, 12, "#2a5f8a")
	# casa de máquinas / escada
	if w > 8.0 and _chance(0.6):
		var sx := _rf(x0 + 1.0, maxf(x0 + 1.1, x1 - 4.2))
		var sz := _rf(z0 + 1.0, maxf(z0 + 1.1, z1 - 4.2))
		mb.box(Vector3(sx, y, sz), Vector3(sx + 3.0, y + 2.6, sz + 3.0), "concreto", "concreto", "concreto", pt, true)
	# antena / parabólica
	if _chance(0.5):
		var ax := _rf(x0 + 1.0, x1 - 1.0)
		var az := _rf(z0 + 1.0, z1 - 1.0)
		mb.box(Vector3(ax - 0.03, y, az - 0.03), Vector3(ax + 0.03, y + _rf(2.5, 5.5), az + 0.03), "#2b2b2b", "", "", Color.WHITE, false)
	# lajes com ferragens (favela / casas inacabadas)
	if st.zone == "fav" or (st.zone == "res" and _chance(0.2)):
		for n in 7:
			var fx := x0 + _rf(0.3, maxf(0.4, w - 0.3))
			var fz := z0 + _rf(0.3, maxf(0.4, d - 0.3))
			mb.box(Vector3(fx, y, fz), Vector3(fx + 0.025, y + _rf(0.8, 1.7), fz + 0.025), "#6b3a23", "", "", Color.WHITE, false)

func _facade_details(mb: MB, x0: float, z0: float, x1: float, z1: float, yb: float, ytop: float, floors: int, st: Dictionary, front: String, doors: Dictionary, tint: Color) -> void:
	var w := x1 - x0
	var d := z1 - z0
	var wall_sides := ["n", "s", "w", "e"]
	# ar-condicionado, trepadeiras, pixação, cartazes, sacadas
	for sd in wall_sides:
		var L := w if (sd == "n" or sd == "s") else d
		var axis := 0 if (sd == "n" or sd == "s") else 1
		var out := Vector3()
		var base := Vector3()
		match sd:
			"n": out = Vector3(0, 0, -1); base = Vector3(x0, 0, z0)
			"s": out = Vector3(0, 0, 1); base = Vector3(x0, 0, z1)
			"w": out = Vector3(-1, 0, 0); base = Vector3(x0, 0, z0)
			"e": out = Vector3(1, 0, 0); base = Vector3(x1, 0, z0)
		var along := Vector3(1, 0, 0) if axis == 0 else Vector3(0, 0, 1)
		var nfl := floors
		# sacadas nas fachadas de frente
		if st.get("bal", false) and sd == front and nfl >= 3 and not st.has("ruin"):
			var cols := int(L / FH)
			for f in range(1, nfl):
				if f % 2 == 0:
					continue
				for cidx in range(0, cols):
					if _chance(0.5):
						var cp := base + along * (cidx * FH + FH * 0.5) + out * 0.02 + Vector3(0, yb + (f * FH) + 0.05, 0)
						_balcony(mb, cp, out, axis)
		# janelas 3D (modelagem Blender) + ar-condicionado
		if String(st.fac) in WIN_FAC:
			var a0w := base.x if axis == 0 else base.z
			var ncol := int((L - 1.0) / FH)
			var ob := Basis(Vector3.UP.cross(out).normalized(), Vector3.UP, out)
			var gy1w: float = yb + float(st.gfh)
			var vk := _win_weights(st)
			for ci in ncol:
				var ac_ := a0w + L * 0.5 + (ci - (ncol - 1) * 0.5) * FH
				for f in nfl:
					var yw: float = (yb if f == 0 else gy1w + (f - 1) * FH) + 0.9
					if yw + 1.8 > ytop:
						continue
					if f == 0:
						if st.get("shop", false):
							continue
						if doors.has(sd) and absf(ac_ - float(doors[sd].c)) < float(doors[sd].w) * 0.5 + 1.0:
							continue
					var pw := base + along * (ac_ - a0w) + Vector3(0, yw, 0)
					if _in_ruin(st, f, pw):
						continue
					var kk := _rf(0.8, 1.1)
					_vadd(_pick_win(vk), Transform3D(ob, pw), Color(kk, kk, kk))
					if _chance(float(st.ac) * 0.7):
						var sgn := 1.0 if _chance(0.5) else -1.0
						var pa := pw + along * sgn * 1.38 + out * 0.0 + Vector3(0, 0.62, 0)
						_vadd("ac_a" if _chance(0.6) else "ac_b", Transform3D(ob, pa), Color(_rf(0.8, 1.0), _rf(0.8, 1.0), _rf(0.8, 1.0)))
		# trepadeira (módulos de hera empilhados)
		if _chance(minf(1.0, float(st.vines) * 1.6)):
			for pv in _ri(1, 3):
				var vh := _rf(3.0, minf(ytop - yb, 15.0))
				var ivk: String = ["ivy_1", "ivy_2", "ivy_3"][_ri(0, 2)]
				var ivh: Vector2 = {"ivy_1": Vector2(2.4, 3.6), "ivy_2": Vector2(1.6, 4.5), "ivy_3": Vector2(3.0, 2.2)}[ivk]
				var su := _rf(0.9, 1.35)
				var vcx := base + along * _rf(ivh.x * su * 0.5, maxf(L - ivh.x * su * 0.5, ivh.x * su * 0.5 + 0.1)) + out * 0.05
				var ixb := Vector3.UP.cross(out).normalized()
				var yy := 0.0
				while yy < vh:
					var pos := vcx + Vector3(0, yb + yy, 0)
					if not _in_ruin(st, 1 + int(yy / FH), pos):
						var ik := _rf(0.7, 1.05)
						_vadd(ivk, Transform3D(Basis(ixb * su, Vector3.UP * su, out), pos), Color(ik, ik, ik * 0.9))
					yy += ivh.y * su * 0.92
		# pixação nas paredes de empena
		if _chance(st.pixo) and sd != front:
			var pw := _rf(1.0, 1.6)
			var ph := pw * 4.0
			var pc := base + along * _rf(pw, maxf(L - pw, pw + 0.1)) + out * 0.04 + Vector3(0, yb + 0.6 + ph * 0.5, 0)
			if ph + 0.6 < ytop - yb + 0.5:
				_dec_wall(mb, "dec:pixo_%d" % _ri(0, 5), pc, along * pw * 0.5, Vector3(0, ph * 0.5, 0), out)
		if _chance(0.18):
			var cw := _rf(0.8, 1.6)
			var cc := base + along * _rf(cw, maxf(L - cw, cw + 0.1)) + out * 0.04 + Vector3(0, yb + _rf(1.2, 2.2), 0)
			mb.card("veg:cartaz", cc, along * cw * 0.5, Vector3(0, cw * 0.5, 0), Color(0.8, 0.8, 0.75))
		# toldo de loja
		if st.get("awning", false) and sd == front and doors.has(sd):
			var dc: float = doors[sd].c
			var aw := 5.0
			var ap2 := base + along * (dc - base.x if axis == 0 else dc - base.z) + Vector3(0, yb + 3.0, 0)
			mb.set_xf(ap2, atan2(out.x, out.z))
			mb.quad("zinco", Vector3(-aw * 0.5, 0.0, 0.0), Vector3(aw * 0.5, 0.0, 0.0), Vector3(aw * 0.5, 0.55, 1.6), Vector3(-aw * 0.5, 0.55, 1.6), Color(0.9, 0.5, 0.35))
			mb.quad("zinco", Vector3(aw * 0.5, 0.0, 0.0), Vector3(-aw * 0.5, 0.0, 0.0), Vector3(-aw * 0.5, 0.55, 1.6), Vector3(aw * 0.5, 0.55, 1.6), Color(0.5, 0.3, 0.25))
			mb.clear_xf()

func _dec_wall(mb: MB, key: String, c: Vector3, right: Vector3, up: Vector3, out: Vector3) -> void:
	var a := c - right - up
	var b := c + right - up
	var cc := c + right + up
	var dd := c - right + up
	var n := (b - a).cross(dd - a)
	if n.dot(out) < 0.0:
		right = -right
	mb.card(key, c, right, up, Color(1, 1, 1, _rf(0.7, 1.0)))

func _balcony(mb: MB, p: Vector3, out: Vector3, axis: int) -> void:
	var yaw := atan2(out.x, out.z)
	mb.set_xf(p, yaw)
	mb.box(Vector3(-1.1, -0.06, 0.0), Vector3(1.1, 0.1, 1.05), "concreto", "concreto", "concreto", Color(0.85, 0.85, 0.82), false)
	mb.box(Vector3(-1.1, 0.1, 0.95), Vector3(1.1, 1.0, 1.0), "#2f2a26", "", "", Color.WHITE, false)
	mb.box(Vector3(-1.1, 0.1, 0.0), Vector3(-1.05, 1.0, 1.0), "#2f2a26", "", "", Color.WHITE, false)
	mb.box(Vector3(1.05, 0.1, 0.0), Vector3(1.1, 1.0, 1.0), "#2f2a26", "", "", Color.WHITE, false)
	if _chance(0.5):
		mb.box(Vector3(-0.6, 0.1, 0.5), Vector3(0.0, 0.6, 0.9), "#6b5a43", "", "", Color.WHITE, false)
	mb.clear_xf()

# ───────────────────────────────────────── interiores ─────────────────────────────────────────
func _interior(mb: MB, x0: float, z0: float, x1: float, z1: float, yb: float, gfh: float, st: Dictionary, doors: Dictionary, front: String) -> Array:
	var t := WT
	var ix0 := x0 + t
	var ix1 := x1 - t
	var iz0 := z0 + t
	var iz1 := z1 - t
	var iw := ix1 - ix0
	var id := iz1 - iz0
	var rooms: Array = []
	var part_axis := -1
	var pc := 0.0
	var gy1 := yb + gfh
	if iw >= 8.0 or id >= 8.0:
		if _chance(0.75):
			part_axis = 0 if iw >= id else 1
	if part_axis == 0:
		# parede perpendicular a X (divide em salas esquerda/direita) – parede ao longo de Z em x=pc
		pc = _snap(ix0 + iw * _rf(0.4, 0.6), 0.8)
		var dc := _rf(iz0 + 1.6, iz1 - 1.6)
		_wall_open(mb, 1, iz0, iz1, pc + 0.1, pc - 0.1, yb, gy1, "int_wall", "int_wall", Color.WHITE, [{"c": dc, "w": 1.9, "h": 2.3}])
		rooms.append(Rect2(ix0, iz0, pc - ix0 - 0.1, id))
		rooms.append(Rect2(pc + 0.1, iz0, ix1 - pc - 0.1, id))
	elif part_axis == 1:
		pc = _snap(iz0 + id * _rf(0.4, 0.6), 0.8)
		var dc2 := _rf(ix0 + 1.6, ix1 - 1.6)
		_wall_open(mb, 0, ix0, ix1, pc + 0.1, pc - 0.1, yb, gy1, "int_wall", "int_wall", Color.WHITE, [{"c": dc2, "w": 1.9, "h": 2.3}])
		rooms.append(Rect2(ix0, iz0, iw, pc - iz0 - 0.1))
		rooms.append(Rect2(ix0, pc + 0.1, iw, iz1 - pc - 0.1))
	else:
		rooms.append(Rect2(ix0, iz0, iw, id))
	# luz fraca de ambiente (desligada por distância)
	for rm in rooms:
		var rc: Rect2 = rm
		if _chance(0.9):
			var lt := OmniLight3D.new()
			lt.position = Vector3(rc.position.x + rc.size.x * 0.5, gy1 - 0.45, rc.position.y + rc.size.y * 0.5)
			lt.omni_range = maxf(rc.size.x, rc.size.y) * 0.9 + 2.0
			lt.light_energy = _rf(0.7, 1.15)
			lt.light_color = Color(1.0, _rf(0.82, 0.95), _rf(0.62, 0.8))
			lt.shadow_enabled = false
			lt.omni_attenuation = 1.3
			lt.visible = false
			add_child(lt)
			interior_lights.append(lt)
	if not st.get("enter", true):
		return rooms
	# móveis e containers de loot
	var ncont: Array = st.ncont
	var avoid: Array = []
	for sd in doors:
		var dd: Dictionary = doors[sd]
		match sd:
			"n": avoid.append(Rect2(dd.c - 1.6, z0, 3.2, 2.2))
			"s": avoid.append(Rect2(dd.c - 1.6, z1 - 2.2, 3.2, 2.2))
			"w": avoid.append(Rect2(x0, dd.c - 1.6, 2.2, 3.2))
			"e": avoid.append(Rect2(x1 - 2.2, dd.c - 1.6, 2.2, 3.2))
	if part_axis == 0:
		avoid.append(Rect2(pc - 1.6, iz0, 3.2, id))
	elif part_axis == 1:
		avoid.append(Rect2(ix0, pc - 1.6, iw, 3.2))
	var zone: String = st.zone
	var types := _types_for(zone, st)
	for rm in rooms:
		var rc2: Rect2 = rm
		if rc2.size.x < 2.4 or rc2.size.y < 2.4:
			continue
		var n := _ri(ncont[0], ncont[1])
		var tries := 0
		while n > 0 and tries < 14:
			tries += 1
			var ty: String = types[_ri(0, types.size() - 1)]
			var sz := _cont_size(ty)
			# escolhe parede
			var wall := _ri(0, 3)
			var p := Vector2()
			var yaw := 0.0
			match wall:
				0:
					p = Vector2(_rf(rc2.position.x + sz.x * 0.5 + 0.3, rc2.end.x - sz.x * 0.5 - 0.3), rc2.position.y + sz.z * 0.5 + 0.08); yaw = 0.0
				1:
					p = Vector2(_rf(rc2.position.x + sz.x * 0.5 + 0.3, rc2.end.x - sz.x * 0.5 - 0.3), rc2.end.y - sz.z * 0.5 - 0.08); yaw = PI
				2:
					p = Vector2(rc2.position.x + sz.z * 0.5 + 0.08, _rf(rc2.position.y + sz.x * 0.5 + 0.3, rc2.end.y - sz.x * 0.5 - 0.3)); yaw = PI * 0.5
				_:
					p = Vector2(rc2.end.x - sz.z * 0.5 - 0.08, _rf(rc2.position.y + sz.x * 0.5 + 0.3, rc2.end.y - sz.x * 0.5 - 0.3)); yaw = -PI * 0.5
			var foot := Rect2(p.x - maxf(sz.x, sz.z) * 0.5, p.y - maxf(sz.x, sz.z) * 0.5, maxf(sz.x, sz.z), maxf(sz.x, sz.z))
			var bad := false
			for av in avoid:
				if foot.intersects(av):
					bad = true
					break
			if bad:
				continue
			avoid.append(foot.grow(0.35))
			_place_cont(mb, ty, Vector3(p.x, yb + 0.01, p.y), yaw, ZONE_TIER[zone])
			n -= 1
		# mobília sem loot
		for k in _ri(0, 2):
			_furniture(mb, rc2, yb, avoid)
	return rooms

func _types_for(zone: String, st: Dictionary) -> Array:
	match zone:
		"res", "fav": return ["geladeira", "armario", "armario", "gaveteiro", "estante", "caixote", "geladeira", "cofre"]
		"apt": return ["geladeira", "armario", "armario", "gaveteiro", "estante", "cofre", "caixote"]
		"shop": return ["estante", "estante", "estante", "caixote", "geladeira", "gaveteiro", "caixa_mun", "cofre"]
		"tow", "mid": return ["gaveteiro", "gaveteiro", "estante", "cofre", "armario", "arsenal", "estante"]
		"ind": return ["caixote", "caixote", "estante", "arsenal", "caixa_mun", "caixa_mun", "armario", "cofre"]
	return ["caixote", "armario"]

func _cont_size(ty: String) -> Vector3:
	match ty:
		"geladeira": return Vector3(0.72, 1.75, 0.7)
		"armario": return Vector3(1.0, 1.9, 0.48)
		"estante": return Vector3(1.6, 1.95, 0.42)
		"caixa_mun": return Vector3(0.85, 0.5, 0.5)
		"arsenal": return Vector3(0.95, 1.95, 0.5)
		"cofre": return Vector3(0.6, 0.62, 0.55)
		"gaveteiro": return Vector3(1.2, 0.82, 0.6)
		"caixote": return Vector3(0.75, 0.6, 0.75)
		"mochila": return Vector3(0.5, 0.45, 0.32)
		"cacamba": return Vector3(1.9, 1.2, 1.05)
	return Vector3(0.8, 0.8, 0.8)

func _place_cont(mb: MB, ty: String, pos: Vector3, yaw: float, tier: int) -> void:
	var sz := _cont_size(ty)
	mb.set_xf(pos, yaw)
	var W := Color.WHITE
	var hx := sz.x * 0.5
	var hz := sz.z * 0.5
	match ty:
		"geladeira":
			var cc := Color(_rf(0.8, 1.0), _rf(0.8, 1.0), _rf(0.78, 0.98))
			mb.box(Vector3(-hx, 0.0, -hz), Vector3(hx, sz.y, hz), "#b8bdbf", "#c4c8c9", "#888", cc, true)
			mb.box(Vector3(hx - 0.1, 0.9, hz), Vector3(hx - 0.06, 1.5, hz + 0.04), "#444", "", "", W, false)
			mb.box(Vector3(-hx, 1.22, hz), Vector3(hx, 1.235, hz + 0.01), "#555", "", "", W, false)
		"armario":
			mb.box(Vector3(-hx, 0.0, -hz), Vector3(hx, sz.y, hz), "#5b4129", "#6a4c31", "#3f2c1c", Color(_rf(0.8, 1.1), _rf(0.8, 1.1), _rf(0.8, 1.1)), true)
			mb.box(Vector3(-0.01, 0.05, hz), Vector3(0.01, sz.y - 0.05, hz + 0.012), "#2a1c10", "", "", W, false)
			mb.box(Vector3(-0.12, 0.9, hz), Vector3(-0.09, 1.1, hz + 0.03), "#9a9a90", "", "", W, false)
			mb.box(Vector3(0.09, 0.9, hz), Vector3(0.12, 1.1, hz + 0.03), "#9a9a90", "", "", W, false)
		"estante":
			for px in [-hx, hx - 0.05]:
				mb.box(Vector3(px, 0.0, -hz), Vector3(px + 0.05, sz.y, hz), "#44484b", "", "", W, false)
			for yy in [0.05, 0.55, 1.05, 1.55, 1.92]:
				mb.box(Vector3(-hx, yy, -hz), Vector3(hx, yy + 0.035, hz), "#6b5a43", "", "", W, false)
			mb.box(Vector3(-hx, 0.0, -hz), Vector3(hx, sz.y, -hz + 0.01), "#2e3032", "", "", W, false)
			for k in 5:
				var bx2 := _rf(-hx + 0.1, hx - 0.4)
				var yy2: float = [0.085, 0.585, 1.085, 1.585][_ri(0, 3)]
				var col2 := Color(_rf(0.2, 0.7), _rf(0.2, 0.6), _rf(0.2, 0.55))
				mb.box(Vector3(bx2, yy2, -hz + 0.03), Vector3(bx2 + _rf(0.2, 0.4), yy2 + _rf(0.15, 0.4), hz - 0.06), "#6b5a43", "", "", col2, false)
			mb.colbox(Vector3(-hx, 0, -hz), Vector3(hx, sz.y, hz))
		"caixa_mun":
			mb.box(Vector3(-hx, 0.0, -hz), Vector3(hx, sz.y, hz), "#4b5a35", "#55663c", "#3b4a2a", Color(_rf(0.85, 1.1), _rf(0.85, 1.1), _rf(0.85, 1.1)), true)
			mb.box(Vector3(-hx + 0.15, 0.2, hz), Vector3(hx - 0.15, 0.32, hz + 0.012), "#c9b25c", "", "", Color(0.9, 0.9, 0.8), false)
			mb.box(Vector3(-0.04, sz.y, -hz + 0.05), Vector3(0.04, sz.y + 0.04, hz - 0.05), "#2a2a2a", "", "", W, false)
		"arsenal":
			mb.box(Vector3(-hx, 0.0, -hz), Vector3(hx, sz.y, hz), "#3a4639", "#445142", "#2b352b", Color(_rf(0.8, 1.05), _rf(0.8, 1.05), _rf(0.8, 1.05)), true)
			mb.box(Vector3(-0.01, 0.05, hz), Vector3(0.01, sz.y - 0.05, hz + 0.012), "#1d241c", "", "", W, false)
			mb.box(Vector3(-0.2, 1.0, hz), Vector3(-0.15, 1.2, hz + 0.03), "#9aa0a0", "", "", W, false)
		"cofre":
			mb.box(Vector3(-hx, 0.0, -hz), Vector3(hx, sz.y, hz), "#26282b", "#2e3033", "#1b1c1e", W, true)
			mb.cyl(Vector3(0.0, sz.y * 0.5, hz), 0.09, 0.03, 10, "#a8a8a8", "#c0c0c0", W, false)
			mb.quad("#a8a8a8", Vector3(-0.09, sz.y * 0.5 - 0.09, hz + 0.03), Vector3(0.09, sz.y * 0.5 - 0.09, hz + 0.03), Vector3(0.09, sz.y * 0.5 + 0.09, hz + 0.03), Vector3(-0.09, sz.y * 0.5 + 0.09, hz + 0.03))
		"gaveteiro":
			mb.box(Vector3(-hx, 0.0, -hz), Vector3(hx, 0.78, hz), "#6a5238", "#7a6446", "#4a3a28", Color(_rf(0.8, 1.05), _rf(0.8, 1.05), _rf(0.8, 1.05)), true)
			mb.box(Vector3(-hx - 0.02, 0.78, -hz - 0.02), Vector3(hx + 0.02, 0.82, hz + 0.02), "#7a6446", "", "", W, false)
			mb.box(Vector3(0.1, 0.3, hz), Vector3(hx - 0.1, 0.34, hz + 0.01), "#2a1c10", "", "", W, false)
			mb.box(Vector3(0.1, 0.55, hz), Vector3(hx - 0.1, 0.59, hz + 0.01), "#2a1c10", "", "", W, false)
		"caixote":
			mb.box(Vector3(-hx, 0.0, -hz), Vector3(hx, sz.y, hz), "#7b6240", "#8a7048", "#5a4630", Color(_rf(0.8, 1.1), _rf(0.8, 1.1), _rf(0.8, 1.1)), true)
			mb.box(Vector3(-hx - 0.01, 0.05, -hz - 0.01), Vector3(hx + 0.01, 0.1, hz + 0.01), "#5a4630", "", "", W, false)
			mb.box(Vector3(-hx - 0.01, sz.y - 0.1, -hz - 0.01), Vector3(hx + 0.01, sz.y - 0.05, hz + 0.01), "#5a4630", "", "", W, false)
		"mochila":
			mb.box(Vector3(-hx, 0.0, -hz), Vector3(hx, sz.y, hz), "#4a5240", "#525a46", "#3a4232", Color(_rf(0.8, 1.1), _rf(0.8, 1.1), _rf(0.8, 1.1)), false)
			mb.box(Vector3(-hx * 0.8, 0.1, hz), Vector3(hx * 0.8, 0.28, hz + 0.1), "#3a4232", "", "", W, false)
			mb.colbox(Vector3(-hx, 0, -hz), Vector3(hx, sz.y * 0.5, hz))
		"cacamba":
			mb.box(Vector3(-hx, 0.18, -hz), Vector3(hx, sz.y, hz), "#2b4636", "#22382b", "#1b2b22", Color(_rf(0.7, 1.0), _rf(0.7, 1.0), _rf(0.7, 1.0)), true)
			mb.box(Vector3(-hx - 0.03, sz.y, -hz - 0.03), Vector3(hx + 0.03, sz.y + 0.07, hz + 0.03), "#1f3226", "", "", W, false)
			for xx in [-hx + 0.2, hx - 0.2]:
				mb.box(Vector3(xx - 0.07, 0.0, hz - 0.2), Vector3(xx + 0.07, 0.18, hz - 0.05), "#111", "", "", W, false)
	mb.clear_xf()
	var cpos := pos + Vector3(0, sz.y * 0.5, 0)
	var foot := Vector2(maxf(sz.x, sz.z) + 0.1, maxf(sz.x, sz.z) + 0.1)
	blocked.append(Rect2(pos.x - foot.x * 0.5, pos.z - foot.y * 0.5, foot.x, foot.y))
	containers.append({"id": _cid, "type": ty, "pos": cpos, "tier": tier, "yaw": yaw, "name": CONT_NAMES.get(ty, "Container")})
	_cid += 1

func _furniture(mb: MB, rc: Rect2, yb: float, avoid: Array) -> void:
	for tr in 6:
		var p := Vector2(_rf(rc.position.x + 0.8, rc.end.x - 0.8), _rf(rc.position.y + 0.8, rc.end.y - 0.8))
		var sz := Vector2(_rf(0.7, 1.4), _rf(0.6, 1.0))
		var foot := Rect2(p.x - sz.x * 0.5, p.y - sz.y * 0.5, sz.x, sz.y)
		var bad := false
		for av in avoid:
			if foot.grow(0.2).intersects(av):
				bad = true
				break
		if bad:
			continue
		avoid.append(foot.grow(0.3))
		var h := _rf(0.45, 0.78)
		mb.set_xf(Vector3(p.x, yb + 0.01, p.y), _rf(-0.3, 0.3))
		var kind := _ri(0, 3)
		if kind == 0:
			# mesa
			mb.box(Vector3(-sz.x * 0.5, h - 0.05, -sz.y * 0.5), Vector3(sz.x * 0.5, h, sz.y * 0.5), "#6b5238", "#7a6044", "#4a3a28", Color.WHITE, false)
			for sx in [-1, 1]:
				for sz2 in [-1, 1]:
					mb.box(Vector3(sx * (sz.x * 0.5 - 0.06) - 0.025, 0, sz2 * (sz.y * 0.5 - 0.06) - 0.025), Vector3(sx * (sz.x * 0.5 - 0.06) + 0.025, h - 0.05, sz2 * (sz.y * 0.5 - 0.06) + 0.025), "#4a3a28", "", "", Color.WHITE, false)
			mb.colbox(Vector3(-sz.x * 0.5, 0, -sz.y * 0.5), Vector3(sz.x * 0.5, h, sz.y * 0.5))
		elif kind == 1:
			# colchão sujo
			mb.box(Vector3(-0.5, 0, -0.9), Vector3(0.5, 0.25, 0.9), "#6a5f58", "#7a6f66", "#4a4540", Color(_rf(0.7, 1.0), _rf(0.7, 1.0), _rf(0.7, 1.0)), true)
		elif kind == 2:
			# pilha de entulho
			for n in 5:
				mb.box(Vector3(_rf(-0.4, 0.2), 0, _rf(-0.4, 0.2)), Vector3(_rf(0.0, 0.5), _rf(0.1, 0.45), _rf(0.0, 0.5)), "concreto", "", "", Color(_rf(0.6, 0.9), _rf(0.6, 0.9), _rf(0.6, 0.9)), false)
			mb.colbox(Vector3(-0.4, 0, -0.4), Vector3(0.5, 0.4, 0.5))
		else:
			mb.box(Vector3(-0.25, 0, -0.25), Vector3(0.25, 0.9, 0.25), "#3a3a3a", "", "", Color.WHITE, false)
		mb.clear_xf()
		blocked.append(foot.grow(0.1))
		return

# ───────────────────────────────────────── quarteirões ─────────────────────────────────────────
func _fence(mb: MB, x0: float, z0: float, x1: float, z1: float, gate_side: String, gate_c: float, h := 2.1) -> void:
	var th := 0.22
	var ck := "reboco"
	var ft := Color(_rf(0.8, 1.05), _rf(0.8, 1.0), _rf(0.7, 0.95))
	var sides := {"n": [0, x0, x1, z0], "s": [0, x0, x1, z1], "w": [1, z0, z1, x0], "e": [1, z0, z1, x1]}
	for sd in sides:
		var s: Array = sides[sd]
		var a0: float = s[1]
		var a1: float = s[2]
		var p: float = s[3]
		var ops: Array = []
		if sd == gate_side:
			ops.append({"c": gate_c, "w": 3.2, "h": h + 0.1})
		var po := p
		var pi := p + th * (1.0 if (sd == "n" or sd == "w") else -1.0)
		_wall_open(mb, s[0], a0, a1, po, pi, YG, YG + h, ck, ck, ft, ops, ft, true)
		# topo
		if ops.size() == 0:
			var pmin := minf(po, pi)
			var pmax := maxf(po, pi)

func _lot_house(mb: MB, lx: float, lz: float, lw: float, ld: float, bx: float, bz: float, zone: String, fence := true) -> void:
	var st := _style(zone)
	var fw := _snap(_rf(9.6, minf(lw - 3.2, 16.0)))
	var fd := _snap(_rf(9.6, minf(ld - 3.2, 12.8)))
	fw = maxf(fw, 9.6)
	fd = maxf(fd, 9.6)
	var hx := lx + _snap(_rf(1.6, maxf(lw - fw - 1.6, 1.7)))
	var hz := lz + _snap(_rf(1.6, maxf(ld - fd - 1.6, 1.7)))
	hx = minf(hx, lx + lw - fw - 0.01)
	hz = minf(hz, lz + ld - fd - 0.01)
	hx = _snap(hx)
	hz = _snap(hz)
	st.fac = FAC_HOUSE[_ri(0, 3)]
	st.floors = _ri(1, 2)
	st.roof = "gable" if _chance(0.6) else "flat"
	st.tint = _tint(0.8, 1.1)
	st.front = _front_side(hx, hz, fw, fd, bx, bz)
	st.ncont = [1, 3]
	st.vines = 0.5
	st.tank = true
	st.ac = 0.2
	var rec := _bldg(mb, hx, hz, fw, fd, st, bx, bz)
	# quintal
	if fence:
		var gate_side: String = st.front
		var gc: float = hx + fw * 0.5 if (gate_side == "n" or gate_side == "s") else hz + fd * 0.5
		var fx0 := lx
		var fz0 := lz
		var fx1 := lx + lw
		var fz1 := lz + ld
		_fence(mb, fx0, fz0, fx1, fz1, gate_side, gc)
	# árvore e entulho
	if _chance(0.7):
		var tp := Vector3(_rf(lx + 1.5, lx + lw - 1.5), YG, _rf(lz + 1.5, lz + ld - 1.5))
		if not Rect2(hx - 1, hz - 1, fw + 2, fd + 2).has_point(Vector2(tp.x, tp.z)):
			_tree(mb, tp, _rf(5.5, 9.0))
	for n in 14:
		var tp2 := Vector3(_rf(lx + 0.8, lx + lw - 0.8), YG, _rf(lz + 0.8, lz + ld - 0.8))
		if not Rect2(hx - 0.3, hz - 0.3, fw + 0.6, fd + 0.6).has_point(Vector2(tp2.x, tp2.z)):
			_tuft(mb, tp2, _rf(0.6, 1.5))
	if _chance(0.4):
		var cp := Vector3(_rf(lx + 2.0, lx + lw - 2.0), YG, _rf(lz + 2.0, lz + ld - 2.0))
		if not Rect2(hx - 2, hz - 2, fw + 4, fd + 4).has_point(Vector2(cp.x, cp.z)):
			_place_cont(mb, "mochila" if _chance(0.4) else "caixote", cp, _rf(0, TAU), 1)

func _blk_res(mb: MB, bx: float, bz: float, zone: String) -> void:
	var u := 3.2
	var s := 9.0 * u
	for a in 2:
		for b in 2:
			_lot_house(mb, bx + u + a * s, bz + u + b * s, s, s, bx, bz, zone)

func _lot_apt(mb: MB, lx: float, lz: float, lw: float, ld: float, bx: float, bz: float, zone: String, floors: int, fac := "") -> void:
	var st := _style(zone)
	st.fac = fac if fac != "" else FAC_APT[_ri(0, 3)]
	st.floors = floors
	st.bal = true
	st.ac = 0.18
	st.tank = true
	st.ncont = [1, 2]
	st.vines = 0.4
	st.pixo = 0.3
	var w := _snap(_rf(minf(lw - 6.4, 19.2), minf(lw - 3.2, 25.6)))
	var d := _snap(_rf(minf(ld - 6.4, 9.6), minf(ld - 3.2, 12.8)))
	w = clampf(w, 9.6, lw - 3.2)
	d = clampf(d, 9.6, ld - 3.2)
	var x0 := _snap(lx + (lw - w) * 0.5)
	var z0 := _snap(lz + (ld - d) * 0.5)
	st.front = _front_side(x0, z0, w, d, bx, bz)
	st.doors = 2
	_bldg(mb, x0, z0, w, d, st, bx, bz)
	for n in 16:
		var tp := Vector3(_rf(lx, lx + lw), YG, _rf(lz, lz + ld))
		if not Rect2(x0 - 0.3, z0 - 0.3, w + 0.6, d + 0.6).has_point(Vector2(tp.x, tp.z)):
			_tuft(mb, tp, _rf(0.7, 1.7))
	if _chance(0.6):
		var tp2 := Vector3(_rf(lx + 1.5, lx + lw - 1.5), YG, _rf(lz + 1.5, lz + ld - 1.5))
		if not Rect2(x0 - 1.5, z0 - 1.5, w + 3, d + 3).has_point(Vector2(tp2.x, tp2.z)):
			_tree(mb, tp2, _rf(6, 10))
	if _chance(0.5):
		var cp := Vector3(_rf(lx + 1.5, lx + lw - 1.5), YG, _rf(lz + 1.5, lz + ld - 1.5))
		if not Rect2(x0 - 2, z0 - 2, w + 4, d + 4).has_point(Vector2(cp.x, cp.z)):
			_place_cont(mb, "cacamba", cp, _rf(0, TAU), 1)

func _blk_apt(mb: MB, bx: float, bz: float, zone: String) -> void:
	var u := 3.2
	var area := 18.0 * u
	var rows := 3
	var lh := area / rows
	var horizontal := _chance(0.5)
	for k in rows:
		var floors := _ri(5, 9)
		if horizontal:
			_lot_apt(mb, bx + u, bz + u + k * lh, area, lh, bx, bz, zone, floors)
		else:
			_lot_apt(mb, bx + u + k * lh, bz + u, lh, area, bx, bz, zone, floors)

func _blk_tow(mb: MB, bx: float, bz: float, zone: String) -> void:
	var u := 3.2
	# duas torres
	var positions := [Vector2(bx + u + 1 * u, bz + u + 1 * u), Vector2(bx + u + 9.5 * u, bz + u + 9.5 * u)]
	positions = [Vector2(bx + 2 * u, bz + 2 * u), Vector2(bx + 11 * u, bz + 11 * u)]
	var k := 0
	for p in positions:
		var st := _style(zone)
		st.fac = "fac_torre" if k == 0 else "fac_vidro"
		st.floors = _ri(14, 24)
		st.roof = "flat"
		st.bal = false
		st.ac = 0.0
		st.vines = 0.25
		st.pixo = 0.0
		st.doors = 2
		st.ncont = [2, 3]
		st.tank = true
		var w := 8.0 * u if k == 0 else 7.0 * u
		var d := 7.0 * u
		st.front = _front_side(p.x, p.y, w, d, bx, bz)
		st.tint = _tint(0.9, 1.05)
		_bldg(mb, p.x, p.y, w, d, st, bx, bz)
		# praça de acesso: bancos e árvores
		for n in 5:
			var tp := Vector3(_rf(bx + 4, bx + BLOCK - 4), YG, _rf(bz + 4, bz + BLOCK - 4))
			if not Rect2(p.x - 2, p.y - 2, w + 4, d + 4).has_point(Vector2(tp.x, tp.z)):
				_tree(mb, tp, _rf(6.5, 11.0))
		k += 1
	# podium baixo (lojas) entre as torres
	var st2 := _style("shop")
	st2.fac = "tijolo"
	st2.floors = 2
	st2.shop = true
	st2.awning = true
	st2.ncont = [2, 3]
	var ppos := [Vector2(bx + 11 * u, bz + 2 * u), Vector2(bx + 2 * u, bz + 12 * u)]
	for p in ppos:
		st2.front = _front_side(p.x, p.y, 6 * u, 4 * u, bx, bz)
		st2.tint = _tint()
		st2.zone = "shop"
		_bldg(mb, p.x, p.y, 6 * u, 4 * u, st2.duplicate(), bx, bz)
	for n in 20:
		var tp := Vector3(_rf(bx + 3.2, bx + BLOCK - 3.2), YG, _rf(bz + 3.2, bz + BLOCK - 3.2))
		_tuft(mb, tp, _rf(0.7, 1.6))

func _blk_mid(mb: MB, bx: float, bz: float, zone: String) -> void:
	var u := 3.2
	var area := 18.0 * u
	var lh := area / 2.0
	for k in 2:
		var floors := _ri(7, 11)
		var st := _style(zone)
		st.fac = FAC_APT[_ri(0, 3)]
		st.floors = floors
		st.bal = true
		st.ac = 0.25
		st.tank = true
		st.pixo = 0.35
		st.doors = 2
		st.ncont = [1, 2]
		var w := 8.0 * u
		var d := 6.0 * u
		var x0 := bx + u + 1 * u
		var z0 := _snap(bz + u + k * lh + 1.5 * u)
		st.front = _front_side(x0, z0, w, d, bx, bz)
		_bldg(mb, x0, z0, w, d, st, bx, bz)
		var x02 := bx + u + 10 * u
		st.front = _front_side(x02, z0, 7 * u, d, bx, bz)
		_bldg(mb, x02, z0, 7 * u, d, st.duplicate(), bx, bz)
	for n in 30:
		_tuft(mb, Vector3(_rf(bx + 3.2, bx + BLOCK - 3.2), YG, _rf(bz + 3.2, bz + BLOCK - 3.2)), _rf(0.7, 1.7))

func _blk_shop(mb: MB, bx: float, bz: float, zone: String) -> void:
	var u := 3.2
	# faixas de lojas nas 4 bordas e pátio central
	var strips := [
		[0, 0, 18, 4], [0, 14, 18, 4], [0, 4, 4, 10], [14, 4, 4, 10]
	]
	for sp in strips:
		var sx: float = bx + u + sp[0] * u
		var sz: float = bz + u + sp[1] * u
		var sw: float = sp[2] * u
		var sd: float = sp[3] * u
		var long_x: bool = sw >= sd
		var n := maxi(1, int(round((sw if long_x else sd) / 9.6)))
		var step := (sw if long_x else sd) / n
		for q in n:
			var st := _style("shop")
			st.fac = ["tijolo", "fac_loja_a", "par_branco", "par_ocre"][_ri(0, 3)]
			st.floors = _ri(1, 3)
			st.shop = true
			st.awning = true
			st.ncont = [2, 3]
			st.tint = _tint()
			st.vines = 0.5
			st.pixo = 0.3
			var x0: float = sx + (q * step if long_x else 0.0)
			var z0: float = sz + (0.0 if long_x else q * step)
			var ww: float = step if long_x else sw
			var dd: float = sd if long_x else step
			st.front = _front_side(x0, z0, ww, dd, bx, bz)
			_bldg(mb, x0, z0, ww, dd, st, bx, bz)
	# pátio central com carros, caçambas e mato
	for n in 5:
		var p := Vector3(bx + _rf(20, 44), YG, bz + _rf(20, 44))
		_place_cont(mb, ["cacamba", "caixote", "mochila"][_ri(0, 2)], p, _rf(0, TAU), 2)
	for n in 5:
		_tree(mb, Vector3(bx + _rf(18, 46), YG, bz + _rf(18, 46)), _rf(6, 10))
	for n in 60:
		_tuft(mb, Vector3(bx + _rf(14, 50), YG, bz + _rf(14, 50)), _rf(0.7, 1.8))

func _blk_fav(mb: MB, bx: float, bz: float, zone: String) -> void:
	var u := 3.2
	var pitch := 3.0 * u
	var ncell := 6
	var ox := bx + u
	var oz := bz + u
	for a in ncell:
		for b in ncell:
			if _chance(0.28):
				continue
			var st := _style(zone)
			st.fac = ["tijolo", "par_ocre", "par_verde", "tijolo"][_ri(0, 3)]
			st.floors = _ri(1, 3)
			st.roof = "flat"
			st.tint = _tint(0.7, 1.05)
			st.doors = 1
			st.ncont = [0, 1]
			st.vines = 0.4
			st.pixo = 0.45
			st.ac = 0.3
			st.tank = true
			st.bal = false
			st.spawn = 0.55
			var w: float = 2.0 * u
			var d: float = 2.0 * u
			var x0: float = ox + a * pitch
			var z0: float = oz + b * pitch
			st.front = _front_side(x0, z0, w, d, bx, bz)
			# vira para o beco mais próximo
			var cand := ["n", "s", "w", "e"]
			st.front = cand[_ri(0, 3)]
			_bldg(mb, x0, z0, w, d, st, bx, bz)
			# fiação, tonéis
			if _chance(0.3):
				var bp := Vector3(x0 - 0.9, YG, z0 + _rf(0.5, d - 0.5))
				mb.cyl(bp, 0.32, 0.9, 8, "#2d4a8a", "#2a3f70", Color.WHITE, true)
				blocked.append(Rect2(bp.x - 0.4, bp.z - 0.4, 0.8, 0.8))
	for n in 40:
		_tuft(mb, Vector3(_rf(bx + 3.2, bx + BLOCK - 3.2), YG, _rf(bz + 3.2, bz + BLOCK - 3.2)), _rf(0.6, 1.4))

func _blk_ind(mb: MB, bx: float, bz: float, zone: String) -> void:
	var u := 3.2
	# galpão grande
	var st := _style(zone)
	st.fac = "tijolo" if _chance(0.3) else "zinco"
	st.floors = 2
	st.gfh = 6.4
	st.roof = "flat"
	st.doors = 2
	st.big_door = true
	st.ncont = [3, 5]
	st.vines = 0.3
	st.pixo = 0.4
	st.ac = 0.0
	st.tank = false
	st.spawn = 0.7
	var w := 11.0 * u
	var d := 7.0 * u
	var x0 := bx + 2 * u
	var z0 := bz + 2 * u
	st.front = "s"
	if st.fac == "zinco":
		st.tint = Color(0.8, 0.82, 0.8)
	_bldg(mb, x0, z0, w, d, st, bx, bz)
	# segundo galpão
	var st2 := st.duplicate()
	st2.front = "n"
	_bldg(mb, bx + 3 * u, bz + 11 * u, 9 * u, 6 * u, st2, bx, bz)
	# contêineres
	var ck := ["#8a3a2a", "#2d5a7a", "#3f6b3a", "#a8842a", "#5a4a3a"]
	for n in 9:
		var cp := Vector3(bx + _rf(49, 54), YG, bz + _rf(8, 56))
		var yaw := PI * 0.5 * _ri(0, 1)
		var lvl := _ri(0, 1)
		mb.set_xf(cp, yaw)
		var col: String = ck[_ri(0, 4)]
		mb.box(Vector3(-6.0, 0, -1.25), Vector3(6.0, 2.6, 1.25), col, "ferrugem", "", Color(_rf(0.8, 1.05), _rf(0.8, 1.05), _rf(0.8, 1.05)), true)
		for q in 14:
			var xx := -5.8 + q * 0.9
			mb.box(Vector3(xx, 0.05, 1.25), Vector3(xx + 0.08, 2.55, 1.27), "#1a1a1a", "", "", Color(1, 1, 1, 0.5), false)
		mb.clear_xf()
		blocked.append(Rect2(cp.x - (6.0 if yaw == 0.0 else 1.25), cp.z - (1.25 if yaw == 0.0 else 6.0), 12.0 if yaw == 0.0 else 2.5, 2.5 if yaw == 0.0 else 12.0).grow(0.2))
	# tambores e paletes
	for n in 24:
		var tp := Vector3(bx + _rf(10, 44), YG, bz + _rf(30, 34))
		mb.cyl(tp, 0.3, 0.9, 8, ["#8a2a22", "#2a4a7a", "#3a3a3a"][_ri(0, 2)], "ferrugem", Color(_rf(0.8, 1.1), _rf(0.8, 1.1), _rf(0.8, 1.1)), true)
		blocked.append(Rect2(tp.x - 0.35, tp.z - 0.35, 0.7, 0.7))
	for n in 5:
		_place_cont(mb, ["caixa_mun", "caixote", "cacamba"][_ri(0, 2)], Vector3(bx + _rf(10, 44), YG, bz + _rf(30, 34)), _rf(0, TAU), 2)
	for n in 30:
		_tuft(mb, Vector3(_rf(bx + 3.2, bx + BLOCK - 3.2), YG, _rf(bz + 3.2, bz + BLOCK - 3.2)), _rf(0.7, 1.6))

func _blk_par(mb: MB, bx: float, bz: float, zone: String) -> void:
	var u := 3.2
	var cx := bx + BLOCK * 0.5
	var cz := bz + BLOCK * 0.5
	# caminhos
	var pk := "calcada"
	mb.quad(pk, Vector3(bx + 3.2, YG + 0.02, cz + 2.0), Vector3(bx + BLOCK - 3.2, YG + 0.02, cz + 2.0), Vector3(bx + BLOCK - 3.2, YG + 0.02, cz - 2.0), Vector3(bx + 3.2, YG + 0.02, cz - 2.0), Color(0.8, 0.8, 0.78))
	mb.quad(pk, Vector3(cx - 2.0, YG + 0.02, bz + BLOCK - 3.2), Vector3(cx + 2.0, YG + 0.02, bz + BLOCK - 3.2), Vector3(cx + 2.0, YG + 0.02, bz + 3.2), Vector3(cx - 2.0, YG + 0.02, bz + 3.2), Color(0.8, 0.8, 0.78))
	# praça central circular (octógono)
	mb.cyl(Vector3(cx, YG, cz), 9.0, 0.18, 16, "calcada", "calcada", Color(0.85, 0.85, 0.82), false)
	# monumento (obelisco)
	mb.box(Vector3(cx - 2.0, YG + 0.18, cz - 2.0), Vector3(cx + 2.0, YG + 0.9, cz + 2.0), "concreto2", "concreto2", "concreto2", Color(0.85, 0.85, 0.85), true)
	mb.box(Vector3(cx - 0.9, YG + 0.9, cz - 0.9), Vector3(cx + 0.9, YG + 5.5, cz + 0.9), "concreto2", "concreto2", "concreto2", Color(0.78, 0.78, 0.78), true)
	mb.cyl(Vector3(cx, YG + 5.5, cz), 0.9, 1.6, 4, "concreto2", "concreto2", Color(0.78, 0.78, 0.78), false, 0.05)
	blocked.append(Rect2(cx - 2.2, cz - 2.2, 4.4, 4.4))
	# bancos
	for a in 8:
		var ang := TAU * a / 8.0
		var bp := Vector3(cx + cos(ang) * 7.2, YG + 0.18, cz + sin(ang) * 7.2)
		mb.set_xf(bp, -ang + PI * 0.5)
		mb.box(Vector3(-0.9, 0.38, -0.2), Vector3(0.9, 0.46, 0.2), "#6b5238", "", "", Color.WHITE, false)
		mb.box(Vector3(-0.9, 0.46, 0.16), Vector3(0.9, 0.85, 0.2), "#6b5238", "", "", Color.WHITE, false)
		mb.box(Vector3(-0.85, 0, -0.15), Vector3(-0.78, 0.38, 0.15), "#2a2a2a", "", "", Color.WHITE, false)
		mb.box(Vector3(0.78, 0, -0.15), Vector3(0.85, 0.38, 0.15), "#2a2a2a", "", "", Color.WHITE, false)
		mb.clear_xf()
	# árvores
	for n in 22:
		var tp := Vector3(bx + _rf(5, 59), YG, bz + _rf(5, 59))
		if Vector2(tp.x - cx, tp.z - cz).length() > 12.0 and absf(tp.z - cz) > 3.0 and absf(tp.x - cx) > 3.0:
			_tree(mb, tp, _rf(7, 13))
	# mato alto
	for n in 220:
		var tp2 := Vector3(bx + _rf(3.5, 60.5), YG, bz + _rf(3.5, 60.5))
		if Vector2(tp2.x - cx, tp2.z - cz).length() > 9.5:
			_tuft(mb, tp2, _rf(0.8, 2.2))
	# barracas e barricadas
	for n in 6:
		var bp2 := Vector3(bx + _rf(8, 56), YG, bz + _rf(8, 56))
		if Vector2(bp2.x - cx, bp2.z - cz).length() > 11.0:
			_place_cont(mb, ["mochila", "caixote"][_ri(0, 1)], bp2, _rf(0, TAU), 1)

# ───────────────────────────────────────── elevado ─────────────────────────────────────────
func _minhocao() -> void:
	var mb := MB.new()
	var zc := sc(MINH_K)
	var hw := 7.2
	var z0 := zc - hw
	var z1 := zc + hw
	var ramp := 54.0
	var th := 0.9
	var k_top := "asfalto"
	var tint := Color(0.9, 0.9, 0.9)
	# tabuleiro plano
	var xa := -HALF + ramp
	var xb := HALF - ramp
	mb.box(Vector3(xa, DECK_Y - th, z0), Vector3(xb, DECK_Y, z1), "concreto2", k_top, "concreto2", tint, true)
	# rampas
	mb.ramp_x(-HALF + 2.0, xa, z0, z1, 0.0, DECK_Y, th, k_top, "concreto2", tint)
	mb.ramp_x(xb, HALF - 2.0, z0, z1, DECK_Y, 0.0, th, k_top, "concreto2", tint)
	# parapeitos
	mb.box(Vector3(xa, DECK_Y, z0), Vector3(xb, DECK_Y + 1.05, z0 + 0.35), "concreto", "concreto", "concreto", tint, true)
	mb.box(Vector3(xa, DECK_Y, z1 - 0.35), Vector3(xb, DECK_Y + 1.05, z1), "concreto", "concreto", "concreto", tint, true)
	for zz in [z0, z1 - 0.35]:
		mb.ramp_x(-HALF + 2.0, xa, zz, zz + 0.35, 1.05, DECK_Y + 1.05, 1.05, "concreto", "concreto", tint)
		mb.ramp_x(xb, HALF - 2.0, zz, zz + 0.35, DECK_Y + 1.05, 1.05, 1.05, "concreto", "concreto", tint)
	# pilares
	var x := xa + 6.0
	while x < xb:
		mb.box(Vector3(x - 0.9, 0, zc - 0.9), Vector3(x + 0.9, DECK_Y - th, zc + 0.9), "concreto2", "concreto2", "concreto2", Color(0.8, 0.8, 0.78), true)
		blocked.append(Rect2(x - 1.0, zc - 1.0, 2.0, 2.0))
		x += 12.8
	# faixas no tabuleiro
	var t := xa + 1.0
	while t < xb - 2.0:
		mb.quad("#c9ad4a", Vector3(t, DECK_Y + 0.02, zc + 0.09), Vector3(t + 3.0, DECK_Y + 0.02, zc + 0.09), Vector3(t + 3.0, DECK_Y + 0.02, zc - 0.09), Vector3(t, DECK_Y + 0.02, zc - 0.09), Color(0.7, 0.7, 0.7))
		t += 7.0
	# vegetação e entulho sobre o tabuleiro
	for n in 90:
		_tuft(mb, Vector3(_rf(xa, xb), DECK_Y, _rf(z0 + 0.5, z1 - 0.5)), _rf(0.6, 1.4))
	for n in 8:
		_place_cont(mb, ["caixote", "mochila", "caixa_mun"][_ri(0, 2)], Vector3(_rf(xa + 6, xb - 6), DECK_Y, _rf(z0 + 1.5, z1 - 1.5)), _rf(0, TAU), 3)
	# lâmpadas
	var lx := xa + 8.0
	while lx < xb:
		_lamp(mb, Vector3(lx, DECK_Y, z0 + 0.6), 0.0)
		lx += 25.6
	var body := mb.node(self, true, 400.0)
	body.name = "Minhocao"
	# o tabuleiro fica sobre a rua: bloqueia o minimapa sem bloquear a navegação (zumbis ficam embaixo)

func _lamp(mb: MB, p: Vector3, yaw: float) -> void:
	mb.set_xf(p, yaw)
	mb.box(Vector3(-0.06, 0, -0.06), Vector3(0.06, 5.2, 0.06), "#3b3d3f", "", "", Color.WHITE, false)
	mb.box(Vector3(-0.05, 5.1, -0.05), Vector3(0.05, 5.2, 1.5), "#3b3d3f", "", "", Color.WHITE, false)
	mb.box(Vector3(-0.2, 5.0, 1.2), Vector3(0.2, 5.1, 1.7), "#9a9a90", "", "", Color.WHITE, false)
	mb.clear_xf()

# ───────────────────────────────────────── perímetro ─────────────────────────────────────────
func _perimeter() -> void:
	var mb := MB.new()
	var H := HALF
	var h := 9.0
	var t := 3.0
	mb.box(Vector3(-H - t, -0.1, -H - t), Vector3(H + t, h, -H), "concreto2", "concreto", "concreto2", Color(0.75, 0.75, 0.72), true)
	mb.box(Vector3(-H - t, -0.1, H), Vector3(H + t, h, H + t), "concreto2", "concreto", "concreto2", Color(0.75, 0.75, 0.72), true)
	mb.box(Vector3(-H - t, -0.1, -H), Vector3(-H, h, H), "concreto2", "concreto", "concreto2", Color(0.75, 0.75, 0.72), true)
	mb.box(Vector3(H, -0.1, -H), Vector3(H + t, h, H), "concreto2", "concreto", "concreto2", Color(0.75, 0.75, 0.72), true)
	# pichação de aviso e luzes
	for side in 4:
		for n in 6:
			var tt := _rf(-H + 20, H - 20)
			var p := Vector3()
			var out := Vector3()
			match side:
				0: p = Vector3(tt, 3.5, -H + 0.04); out = Vector3(0, 0, 1)
				1: p = Vector3(tt, 3.5, H - 0.04); out = Vector3(0, 0, -1)
				2: p = Vector3(-H + 0.04, 3.5, tt); out = Vector3(1, 0, 0)
				_: p = Vector3(H - 0.04, 3.5, tt); out = Vector3(-1, 0, 0)
			var along := Vector3(out.z, 0, -out.x)
			_dec_wall(mb, "dec:pixo_%d" % _ri(0, 5), p, along * 1.2, Vector3(0, 4.0, 0), out)
	mb.node(self, false, 0.0)

# ───────────────────────────────────────── mobiliário urbano ─────────────────────────────────────────

# ───────────────────────────────────────── decadência das ruas ─────────────────────────────────────────
var _macro: Image
var _mw := 512

func _mc(p: Vector2, scale: float, off := Vector2.ZERO) -> Color:
	var u := fposmod(p.x / scale + off.x, 1.0) * _mw
	var v := fposmod(p.y / scale + off.y, 1.0) * _mw
	return _macro.get_pixel(int(u) % _mw, int(v) % _mw)

func _damage(p: Vector2) -> float:
	var a := _mc(p, 120.0)
	var b := _mc(p, 29.0, Vector2(0.3, 0.7))
	return smoothstep(0.28, 0.78, 0.55 * a.r + 0.45 * b.g)

func _spt(axis: int, s: float, lat: float, c: float) -> Vector3:
	var y := 0.0 if absf(lat) < STREET * 0.5 else YG
	return Vector3(s, y, c + lat) if axis == 0 else Vector3(c + lat, y, s)

func _street_decay() -> void:
	_macro = G.tex("res://assets/textures/macro.png").get_image()
	if _macro.is_compressed():
		_macro.decompress()
	_mw = _macro.get_width()
	var mb := _decor_mb
	var weeds := ["grass_1", "grass_2", "grass_3", "weed_tall", "weed_dry", "weed_rosette", "weed_rosette", "grass_tall"]
	var seg := -1
	for axis in 2:
		for k in NB + 1:
			var c := sc(k)
			var t := -HALF + 3.0
			var next_tree := -HALF + _rf(6.0, 20.0)
			while t < HALF - 3.0:
				var sg := int((t + HALF) / 41.6)
				if sg != seg:
					_vflush()
					seg = sg
				var s := t + _rf(0.0, 2.6)
				var cross_lat := fposmod(s - sc(0) + PITCH * 0.5, PITCH) - PITCH * 0.5
				var near_int := absf(cross_lat) < STREET * 0.5 + 3.0
				for sgn in [-1.0, 1.0]:
					# ervas e capim colados ao meio-fio (lado da pista)
					var lat: float = sgn * (STREET * 0.5 - _rf(0.05, 0.9))
					var P := _spt(axis, s, lat, c)
					var pp := Vector2(P.x, P.z)
					var D := _damage(pp)
					var cl := _mc(pp, 29.0, Vector2(0.3, 0.7)).b
					if _chance(0.35 + 0.8 * cl * cl + 0.5 * D):
						var kit: String = weeds[_ri(0, weeds.size() - 1)]
						var sz := _rf(0.7, 1.5)
						if kit.begins_with("grass"):
							sz *= 0.9
						var kk := _rf(0.8, 1.15)
						_vadd(kit, Transform3D(Basis(Vector3.UP, _rf(0, TAU)).scaled(Vector3(sz, sz * _rf(0.8, 1.3), sz)), P), Color(kk, kk * _rf(0.92, 1.05), kk * _rf(0.8, 1.0)))
					# calçada: capim nas juntas e junto ao muro
					if _chance(0.35 + 0.3 * D):
						var lat2: float = sgn * (STREET * 0.5 + _rf(0.1, 3.1))
						var P2 := _spt(axis, s + _rf(-1, 1), lat2, c)
						var kit2: String = weeds[_ri(0, weeds.size() - 1)]
						var sz2 := _rf(0.8, 1.7)
						_vadd(kit2, Transform3D(Basis(Vector3.UP, _rf(0, TAU)).scaled(Vector3(sz2, sz2, sz2)), P2), Color(_rf(0.85, 1.1), _rf(0.85, 1.1), _rf(0.8, 1.0)))
					# plantas nas rachaduras do miolo da pista
					if _chance(0.45 * D) and not near_int:
						var lat3 := _rf(-STREET * 0.5 + 1.2, STREET * 0.5 - 1.2)
						var P3 := _spt(axis, s + _rf(-2, 2), lat3, c)
						for q in _ri(1, 3):
							var kit3: String = weeds[_ri(0, weeds.size() - 1)]
							var sz3 := _rf(0.55, 1.2)
							_vadd(kit3, Transform3D(Basis(Vector3.UP, _rf(0, TAU)).scaled(Vector3(sz3, sz3, sz3)), P3 + Vector3(_rf(-0.5, 0.5), 0, _rf(-0.5, 0.5))), Color(_rf(0.8, 1.1), _rf(0.8, 1.1), _rf(0.8, 1.0)))
					# lajes de asfalto levantadas
					if _chance(0.05 + 0.10 * D) and not near_int:
						var lat4 := _rf(-STREET * 0.5 + 2.0, STREET * 0.5 - 2.0)
						var P4 := _spt(axis, s, lat4, c)
						var sk: String = ["slab_a", "slab_b", "slab_c"][_ri(0, 2)]
						_vadd(sk, Transform3D(Basis(Vector3.UP, _rf(0, TAU)).scaled(Vector3.ONE * _rf(0.8, 1.5)), P4), Color(_rf(0.8, 1.0), _rf(0.8, 1.0), _rf(0.8, 1.0)))
					# entulho e lixo junto aos meios-fios
					if _chance(0.045) and not near_int:
						var lat5: float = sgn * (STREET * 0.5 - _rf(0.9, 2.4))
						var P5 := _spt(axis, s, lat5, c)
						var rr := _rf(0, 1)
						var yaw := _rf(0, TAU)
						if rr < 0.22:
							var rk: String = ["rubble_a", "rubble_b", "rubble_c"][_ri(0, 2)]
							var scl := _rf(0.8, 1.3)
							_vadd(rk, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scl), P5), Color(_rf(0.85, 1.0), _rf(0.85, 1.0), _rf(0.85, 1.0)))
							var rad := (1.2 if rk != "rubble_b" else 1.7) * scl * 0.65
							mb.colbox(P5 - Vector3(rad, 0, rad), P5 + Vector3(rad, 0.7, rad))
							blocked.append(Rect2(P5.x - rad, P5.z - rad, rad * 2, rad * 2))
						elif rr < 0.40:
							_vadd(["bags_a", "bags_b"][_ri(0, 1)], Transform3D(Basis(Vector3.UP, yaw), P5), Color(1, 1, 1))
						elif rr < 0.52:
							_vadd(["tire_a", "tires_b"][_ri(0, 1)], Transform3D(Basis(Vector3.UP, yaw), P5), Color(1, 1, 1))
						elif rr < 0.64:
							_vadd(["barrel_a", "barrel_b"][_ri(0, 1)], Transform3D(Basis(Vector3.UP, yaw), P5), Color(_rf(0.8, 1.0), _rf(0.8, 1.0), _rf(0.8, 1.0)))
							mb.colbox(P5 - Vector3(0.3, 0, 0.3), P5 + Vector3(0.3, 0.88, 0.3))
						elif rr < 0.74:
							_vadd("pallet_a", Transform3D(Basis(Vector3.UP, yaw), P5), Color(1, 1, 1))
						elif rr < 0.84:
							_vadd("boxes_a", Transform3D(Basis(Vector3.UP, yaw), P5), Color(1, 1, 1))
						elif rr < 0.92:
							_vadd("cone_a", Transform3D(Basis(Vector3.UP, yaw).rotated(Vector3.RIGHT, _rf(-1.4, 0.0) if _chance(0.4) else 0.0), P5), Color(1, 1, 1))
						else:
							var along_yaw := 0.0 if axis == 0 else PI * 0.5
							var P6 := _spt(axis, s, sgn * (STREET * 0.5 - 1.3), c)
							if _chance(0.5):
								_vadd(["dump_a", "dump_b"][_ri(0, 1)], Transform3D(Basis(Vector3.UP, along_yaw), P6), Color(1, 1, 1))
								var ex := Vector3(1.55, 0, 0.9) if axis == 0 else Vector3(0.9, 0, 1.55)
								mb.colbox(P6 - ex, P6 + ex + Vector3(0, 1.05, 0))
								blocked.append(Rect2(P6.x - ex.x, P6.z - ex.z, ex.x * 2, ex.z * 2))
							else:
								_vadd("jersey_a", Transform3D(Basis(Vector3.UP, along_yaw), P6), Color(1, 1, 1))
								var ex2 := Vector3(1.5, 0, 0.32) if axis == 0 else Vector3(0.32, 0, 1.5)
								mb.colbox(P6 - ex2, P6 + ex2 + Vector3(0, 0.8, 0))
								blocked.append(Rect2(P6.x - ex2.x, P6.z - ex2.z, ex2.x * 2, ex2.z * 2))
				# árvores nas calçadas e, raramente, rompendo o asfalto
				if s >= next_tree and not near_int:
					next_tree = s + _rf(9.0, 22.0)
					var tsg: float = 1.0 if _chance(0.5) else -1.0
					if _chance(0.62):
						var PT := _spt(axis, s, tsg * (STREET * 0.5 + 1.6), c)
						_tree(mb, PT, _rf(6.5, 11.0))
					elif _chance(0.1):
						var PT2 := _spt(axis, s, _rf(-STREET * 0.5 + 2.5, STREET * 0.5 - 2.5), c)
						_tree(mb, PT2, _rf(6.0, 10.0))
						_vadd("slab_c", Transform3D(Basis(Vector3.UP, _rf(0, TAU)).scaled(Vector3.ONE * 1.4), PT2), Color(1, 1, 1))
				t += 2.6
	_vflush()

func _street_furniture() -> void:
	var mb := _decor_mb
	# postes de luz e de energia ao longo das ruas, fios entre os postes
	for k in NB + 1:
		var c := sc(k)
		for axis in 2:
			var pts: Array = []
			var t := -HALF + 12.0
			while t < HALF - 8.0:
				var near_i := false
				for kk in NB + 1:
					if absf(t - sc(kk)) < STREET * 0.5 + 1.0:
						near_i = true
				if not near_i:
					var off := (STREET * 0.5 + 1.0) * (1.0 if int(t / 24.0) % 2 == 0 else -1.0)
					var p := Vector3(t, 0, c + off) if axis == 0 else Vector3(c + off, 0, t)
					pts.append(p)
					if _chance(0.15):
						pass
				t += 24.0 + _rf(-2.0, 2.0)
			var prev := Vector3.INF
			for p in pts:
				var tilt := _rf(-0.04, 0.04) if _chance(0.2) else 0.0
				mb.set_xf(Vector3(p.x, YG, p.z), 0.0)
				mb.cyl(Vector3.ZERO, 0.11, 8.2, 6, "concreto", "concreto", Color(0.75, 0.74, 0.72), true, 0.08)
				mb.box(Vector3(-1.1, 7.4, -0.05), Vector3(1.1, 7.5, 0.05), "#3a2c20", "", "", Color.WHITE, false)
				mb.box(Vector3(-1.1, 7.2, -0.04), Vector3(-0.95, 7.4, 0.04), "#c9c9c0", "", "", Color.WHITE, false)
				mb.box(Vector3(0.95, 7.2, -0.04), Vector3(1.1, 7.4, 0.04), "#c9c9c0", "", "", Color.WHITE, false)
				mb.clear_xf()
				blocked.append(Rect2(p.x - 0.2, p.z - 0.2, 0.4, 0.4))
				if prev != Vector3.INF:
					for wire in 3:
						var wy := 7.45 + (wire - 1) * 0.0
						var wo := (wire - 1) * 0.8
						var perp := Vector3(0, 0, 1) if axis == 0 else Vector3(1, 0, 0)
						_wire(mb, Vector3(prev.x, YG + 7.45, prev.z) + perp * wo, Vector3(p.x, YG + 7.45, p.z) + perp * wo, _rf(0.5, 1.4))
				prev = p
	# lixo e entulho nas calçadas
	for n in 160:
		var side := _ri(0, 1)
		var k2 := _ri(0, NB)
		var c2 := sc(k2)
		var t2 := _rf(-HALF + 6, HALF - 6)
		var off2 := _rf(-STREET * 0.5 - 2.4, STREET * 0.5 + 2.4)
		var p2 := Vector3(t2, 0, c2 + off2) if side == 0 else Vector3(c2 + off2, 0, t2)
		_debris(mb, p2)
	# barricadas improvisadas em alguns cruzamentos
	for n in 12:
		var ki := _ri(0, NB)
		var kj := _ri(0, NB)
		var p3 := Vector3(sc(ki) + _rf(-5, 5), 0, sc(kj) + _rf(-5, 5))
		_barricade(mb, p3, _rf(0, PI))

func _wire(mb: MB, a: Vector3, b: Vector3, sag: float) -> void:
	var segs := 6
	var prev := a
	for i in range(1, segs + 1):
		var t := float(i) / segs
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		var d := p - prev
		var dir := d.normalized()
		var side := dir.cross(Vector3.UP).normalized() * 0.015
		mb.quad("#151515", prev - side, prev + side, p + side, p - side)
		mb.quad("#151515", prev + side * 0.0 + Vector3(0, 0.015, 0), prev - Vector3(0, 0.015, 0), p - Vector3(0, 0.015, 0), p + Vector3(0, 0.015, 0))
		prev = p

func _debris(mb: MB, p: Vector3) -> void:
	var kind := _ri(0, 4)
	var y := 0.0 if absf(p.x) < 1000 else 0.0
	# decide nível: se em cima de calçada, YG
	p.y = _ground_y(p)
	mb.set_xf(p, _rf(0, TAU))
	match kind:
		0: # saco de lixo
			for n in _ri(2, 4):
				mb.box(Vector3(_rf(-0.5, 0.3), 0, _rf(-0.5, 0.3)), Vector3(_rf(0.0, 0.7), _rf(0.3, 0.55), _rf(0.0, 0.7)), "#1b1b1b", "", "", Color(_rf(0.8, 1.2), _rf(0.8, 1.2), _rf(0.8, 1.2)), false)
		1: # pneu
			mb.cyl(Vector3(0, 0, 0), 0.38, 0.22, 8, "#151515", "#101010", Color.WHITE, false, 0.22)
		2: # entulho de concreto
			for n in _ri(3, 6):
				mb.box(Vector3(_rf(-0.6, 0.4), 0, _rf(-0.6, 0.4)), Vector3(_rf(0.0, 0.8), _rf(0.12, 0.5), _rf(0.0, 0.8)), "concreto", "", "", Color(_rf(0.5, 0.9), _rf(0.5, 0.9), _rf(0.5, 0.9)), false)
		3: # caixas de papelão
			for n in _ri(1, 3):
				mb.box(Vector3(_rf(-0.6, 0.3), 0, _rf(-0.6, 0.3)), Vector3(_rf(0.1, 0.7), _rf(0.25, 0.6), _rf(0.1, 0.7)), "#8a7048", "", "", Color(_rf(0.7, 1.0), _rf(0.7, 1.0), _rf(0.7, 1.0)), false)
		_:
			_tuft(mb, Vector3.ZERO, _rf(0.8, 1.6))
	mb.clear_xf()

func _ground_y(p: Vector3) -> float:
	# dentro de uma rua? (asfalto = 0) senão calçada = YG
	for k in NB + 1:
		var c := sc(k)
		if absf(p.x - c) < STREET * 0.5 or absf(p.z - c) < STREET * 0.5:
			return 0.0
	return YG

func _barricade(mb: MB, p: Vector3, yaw: float) -> void:
	mb.set_xf(p, yaw)
	for n in 6:
		var x := -3.0 + n * 1.0
		mb.box(Vector3(x, 0, -0.5), Vector3(x + 0.9, 0.8, 0.5), "concreto", "concreto", "", Color(_rf(0.7, 1.0), _rf(0.7, 1.0), _rf(0.7, 1.0)), true)
		mb.box(Vector3(x + 0.1, 0.8, -0.2), Vector3(x + 0.8, 1.0, 0.2), "concreto", "", "", Color(0.8, 0.8, 0.8), false)
	for n in 4:
		mb.box(Vector3(_rf(-2.5, 1.5), _rf(0.3, 1.1), -0.55 - _rf(0, 0.2)), Vector3(_rf(-1.0, 2.5), _rf(0.4, 1.2), -0.35), "#6b5238", "", "", Color.WHITE, false)
	mb.clear_xf()
	blocked.append(Rect2(p.x - 3.2, p.z - 3.2, 6.4, 6.4).grow(-0.8))

# ───────────────────────────────────────── carros ─────────────────────────────────────────
const CAR_FILES := ["car_hatch", "car_sedan", "car_suv", "car_pickup", "moto_parada"]
const PAINTS := [Color("8d9094"), Color("d9d9d4"), Color("6e2424"), Color("24324f"), Color("c8b78a"), Color("1c1d1f"), Color("3d5a3d")]

func _cars() -> void:
	var col_mb := MB.new()
	var nstreets := NB + 1
	var count := 0
	for k in nstreets:
		for axis in 2:
			var c := sc(k)
			var t := -HALF + 20.0
			while t < HALF - 20.0:
				t += _rf(18.0, 48.0)
				if t > HALF - 20:
					break
				var near_i := false
				for kk in nstreets:
					if absf(t - sc(kk)) < STREET * 0.5 + 4.0:
						near_i = true
				if near_i:
					continue
				var lane := _rf(2.3, 5.2) * (1.0 if _chance(0.5) else -1.0)
				if axis == 0 and k == MINH_K and false:
					pass
				var pos := Vector3(t, 0, c + lane) if axis == 0 else Vector3(c + lane, 0, t)
				var yaw := (PI * 0.5 if axis == 0 else 0.0) + (PI if lane > 0 else 0.0) + _rf(-0.12, 0.12)
				if _chance(0.15):
					yaw += _rf(-0.8, 0.8)
				_add_car(pos, yaw, col_mb)
				count += 1
	# carros no pátio de comércio e no Elevado
	for b in blocks:
		if b.zone == "shop" or b.zone == "ind":
			var o: Rect2 = b.rect
			for n in 4:
				var p := Vector3(o.position.x + _rf(18, 46), YG, o.position.y + _rf(18, 46))
				_add_car(p, _rf(0, TAU), col_mb)
	var zc := sc(MINH_K)
	for n in 12:
		var p2 := Vector3(_rf(-HALF + 70, HALF - 70), DECK_Y, zc + _rf(-4.5, 4.5))
		_add_car(p2, (PI * 0.5 if _chance(0.5) else -PI * 0.5) + _rf(-0.2, 0.2), col_mb)
	col_mb.node(self, false, 0.0)
	_instance_cars()

func _add_car(pos: Vector3, yaw: float, col_mb: MB) -> void:
	if pos.y == 0.0:
		pos.y = _ground_y(pos)
	var ty := _ri(0, 3) if _chance(0.9) else 4
	var sizes := [Vector3(2.0, 1.55, 3.5), Vector3(2.3, 1.6, 4.7), Vector3(2.3, 2.05, 5.1), Vector3(2.3, 2.1, 5.5), Vector3(0.8, 1.0, 2.2)]
	var sz: Vector3 = sizes[ty]
	var rc := Rect2(pos.x - 3.0, pos.z - 3.0, 6.0, 6.0)
	# evita sobrepor prédios
	for b in buildings:
		if (b.rect as Rect2).grow(1.0).intersects(Rect2(pos.x - 1.2, pos.z - 1.2, 2.4, 2.4)):
			return
	for c in cars:
		if (Vector2(c.pos.x, c.pos.z)).distance_to(Vector2(pos.x, pos.z)) < 5.0 and absf(c.pos.y - pos.y) < 1.0:
			return
	var paint: Color = PAINTS[_ri(0, PAINTS.size() - 1)]
	var burnt := _chance(0.2)
	if burnt:
		paint = Color(0.12, 0.1, 0.09)
	cars.append({"pos": pos, "yaw": yaw, "type": ty, "paint": paint, "burnt": burnt, "size": sz})
	col_mb.set_xf(pos, yaw)
	col_mb.colbox(Vector3(-sz.x * 0.5, 0, -sz.z * 0.5), Vector3(sz.x * 0.5, sz.y, sz.z * 0.5))
	col_mb.clear_xf()
	if pos.y < 1.0:
		var ca := cos(yaw)
		var sa := sin(yaw)
		var ext := Vector2(absf(ca) * sz.x * 0.5 + absf(sa) * sz.z * 0.5, absf(sa) * sz.x * 0.5 + absf(ca) * sz.z * 0.5)
		blocked.append(Rect2(pos.x - ext.x, pos.z - ext.y, ext.x * 2, ext.y * 2))
	# porta-malas com loot
	if ty != 4 and _chance(0.35):
		var tp := pos + Vector3(sin(yaw), 0, cos(yaw)) * (-sz.z * 0.5)
		containers.append({"id": _cid, "type": "carro", "pos": pos + Vector3(0, 0.8, 0) + Vector3(sin(yaw), 0, cos(yaw)) * (-sz.z * 0.5 - 0.1), "tier": 1, "yaw": yaw, "name": "Porta-malas"})
		_cid += 1

var _car_meshes := {}

func _instance_cars() -> void:
	# MultiMesh por tipo de carro (mesma malha; cor via cor de instância na tinta)
	for ty in CAR_FILES.size():
		var path := "res://assets/props/%s.glb" % CAR_FILES[ty]
		var ps = load(path)
		if ps == null:
			continue
		var inst: Node = ps.instantiate()
		var mi := _find_mesh(inst)
		if mi == null:
			inst.queue_free()
			continue
		var mesh: Mesh = mi.mesh
		var list: Array = []
		for c in cars:
			if c.type == ty:
				list.append(c)
		if list.is_empty():
			inst.queue_free()
			continue
		# material de pintura com cor por instância
		for s in mesh.get_surface_count():
			var m = mesh.surface_get_material(s)
			if m is StandardMaterial3D and (m as StandardMaterial3D).resource_name.to_lower().contains("paint"):
				var pm := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				pm.vertex_color_use_as_albedo = true
				pm.albedo_color = Color(1, 1, 1)
				pm.albedo_texture = null
				pm.roughness = 0.35
				pm.metallic = 0.55
				pm.clearcoat_enabled = true
				pm.clearcoat = 0.5
				pm.clearcoat_roughness = 0.25
				mesh.surface_set_material(s, pm)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = list.size()
		for q in list.size():
			var c = list[q]
			mm.set_instance_transform(q, Transform3D(Basis(Vector3.UP, c.yaw), c.pos))
			var pc: Color = c.paint
			mm.set_instance_color(q, pc)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = 180.0
		mmi.visibility_range_end_margin = 20.0
		add_child(mmi)
		inst.queue_free()

func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var f := _find_mesh(c)
		if f:
			return f
	return null

# ───────────────────────────────────────── navegação ─────────────────────────────────────────
func _build_nav() -> void:
	var n := int(ceil(HALF * 2.0)) + 2
	nav = AStarGrid2D.new()
	nav.region = Rect2i(0, 0, n, n)
	nav.cell_size = Vector2(1, 1)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.update()
	for rc in blocked:
		var rr: Rect2 = rc
		if rr.size.x < 0.05:
			continue
		var gx0 := int(ceil(rr.position.x + HALF - 0.5))
		var gz0 := int(ceil(rr.position.y + HALF - 0.5))
		var gx1 := int(floor(rr.end.x + HALF - 0.5))
		var gz1 := int(floor(rr.end.y + HALF - 0.5))
		gx0 = clampi(gx0, 0, n - 1)
		gz0 = clampi(gz0, 0, n - 1)
		gx1 = clampi(gx1, 0, n - 1)
		gz1 = clampi(gz1, 0, n - 1)
		if gx1 < gx0 or gz1 < gz0:
			continue
		nav.fill_solid_region(Rect2i(gx0, gz0, gx1 - gx0 + 1, gz1 - gz0 + 1), true)
	# muralha externa
	nav.fill_solid_region(Rect2i(0, 0, n, 1), true)
	nav.fill_solid_region(Rect2i(0, n - 1, n, 1), true)
	nav.fill_solid_region(Rect2i(0, 0, 1, n), true)
	nav.fill_solid_region(Rect2i(n - 1, 0, 1, n), true)

func to_cell(p: Vector3) -> Vector2i:
	var n := nav.region.size.x
	return Vector2i(clampi(int(floor(p.x + HALF)), 0, n - 1), clampi(int(floor(p.z + HALF)), 0, n - 1))

func cell_center(c: Vector2i, y: float) -> Vector3:
	return Vector3(c.x - HALF + 0.5, y, c.y - HALF + 0.5)

func _free_cell(c: Vector2i) -> Vector2i:
	if not nav.is_point_solid(c):
		return c
	for rad in range(1, 5):
		for dx in range(-rad, rad + 1):
			for dy in range(-rad, rad + 1):
				if absi(dx) != rad and absi(dy) != rad:
					continue
				var cc := Vector2i(c.x + dx, c.y + dy)
				if nav.is_in_boundsv(cc) and not nav.is_point_solid(cc):
					return cc
	return c

func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	if nav == null:
		return out
	var a := _free_cell(to_cell(from))
	var b := _free_cell(to_cell(to))
	var ids := nav.get_id_path(a, b)
	for i in range(1, ids.size()):
		out.append(cell_center(ids[i], from.y))
	return out

func zone_at(p: Vector3) -> String:
	for k in NB + 1:
		var c := sc(k)
		if absf(p.z - c) < STREET * 0.5 and k == MINH_K and p.y > 4.0:
			return "Elevado Minhocão"
	for b in blocks:
		if (b.rect as Rect2).has_point(Vector2(p.x, p.z)):
			return ZONE_NAMES[b.zone]
	# rua
	for k in NB + 1:
		if absf(p.z - sc(k)) < STREET * 0.5:
			return STREET_X[k]
	for k in NB + 1:
		if absf(p.x - sc(k)) < STREET * 0.5:
			return STREET_Z[k]
	return "Zona Isolada"

func tier_at(p: Vector3) -> int:
	for b in blocks:
		if (b.rect as Rect2).has_point(Vector2(p.x, p.z)):
			return ZONE_TIER[b.zone]
	return 1

# ───────────────────────────────────────── spawns / extração ─────────────────────────────────────────
func _make_spawns() -> void:
	# jogadores: nas bordas
	for k in [0, NB]:
		for t in [-150.0, -50.0, 50.0, 150.0]:
			player_spawns.append(Vector3(sc(k), 0.3, t))
			player_spawns.append(Vector3(t, 0.3, sc(k)))
	# infectados dentro dos prédios
	for b in buildings:
		var st_spawn := 0.5
		if _chance(0.45 if b.zone != "fav" else 0.6):
			var rooms: Array = b.rooms
			if rooms.is_empty():
				continue
			var rc: Rect2 = rooms[_ri(0, rooms.size() - 1)]
			var p := Vector3(rc.position.x + rc.size.x * _rf(0.3, 0.7), YG + 0.05, rc.position.y + rc.size.y * _rf(0.3, 0.7))
			mob_spawns.append({"pos": p, "kind": "inside", "count": 1})
	# hordas nas ruas
	for n in 26:
		var k := _ri(0, NB)
		var t := _rf(-HALF + 30, HALF - 30)
		var ax := _ri(0, 1)
		var p2 := Vector3(t, 0.05, sc(k) + _rf(-5, 5)) if ax == 0 else Vector3(sc(k) + _rf(-5, 5), 0.05, t)
		mob_spawns.append({"pos": p2, "kind": "street", "count": _ri(1, 3)})
	# praça central
	var o := block_origin(2, 2)
	for n in 8:
		mob_spawns.append({"pos": Vector3(o.x + _rf(8, 56), YG + 0.05, o.y + _rf(8, 56)), "kind": "park", "count": 1})

func _make_extracts() -> void:
	var o := block_origin(2, 2)
	var all := [
		{"name": "Praça Central", "pos": Vector3(o.x + 32.0, YG, o.y + 32.0 - 18.0), "radius": 7.0},
		{"name": "Elevado — Cabeceira Oeste", "pos": Vector3(-HALF + 70.0, DECK_Y, sc(MINH_K)), "radius": 6.0},
		{"name": "Pátio da Fábrica", "pos": Vector3(block_origin(4, 1).x + 20.0, YG, block_origin(4, 1).y + 52.0), "radius": 7.0},
		{"name": "Terminal Sul", "pos": Vector3(sc(3) + 0.0, 0.0, HALF - 24.0), "radius": 7.0},
	]
	var rr := RandomNumberGenerator.new()
	rr.seed = world_seed + 99
	var idx := [0, 1, 2, 3]
	for i in range(3, 0, -1):
		var j := rr.randi_range(0, i)
		var tmp = idx[i]
		idx[i] = idx[j]
		idx[j] = tmp
	for q in 2:
		extract_sites.append(all[idx[q]])

# ───────────────────────────────────────── loot determinístico ─────────────────────────────────────────
func loot_for(c: Dictionary, sd: int) -> Array:
	var lr := RandomNumberGenerator.new()
	lr.seed = sd * 100003 + int(c.id) * 7919 + 17
	var out: Array = []
	if lr.randf() < 0.1:
		return out
	var tbl: Array = LOOT.get(c.type, LOOT["caixote"])
	var tier: int = c.tier
	var rar := 1.0 + (tier - 1) * 0.7
	var cnt: Array = CONT_COUNT.get(c.type, [1, 2])
	var n := lr.randi_range(cnt[0], cnt[1])
	var weights: Array = []
	var tot := 0.0
	for e in tbl:
		var wgt: float = e[1]
		if wgt < 3.0:
			wgt *= rar
		weights.append(wgt)
		tot += wgt
	for i in n:
		var x := lr.randf() * tot
		var pick := 0
		for q in weights.size():
			x -= weights[q]
			if x <= 0.0:
				pick = q
				break
		var id: String = tbl[pick][0]
		var def := G.item(id)
		var qty := 1
		match def.cat:
			"ammo": qty = lr.randi_range(8, 30)
			"med", "food": qty = 1 if lr.randf() < 0.75 else 2
			"throw": qty = 1
			_: qty = 1
		if id == "cobre":
			qty = lr.randi_range(1, 3)
		var d := G.mk(id, qty)
		if d.has("mag"):
			d["mag"] = lr.randi_range(0, int(def.mag))
		out.append(d)
	return out
