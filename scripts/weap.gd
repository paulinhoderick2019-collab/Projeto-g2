class_name Weap
extends Node3D
# Arma pronta para empunhar. Origem do nó = ponto de pegada da mão; boca aponta para -Z; topo = +Y.
# Os modelos GLB nascem com a boca em +X, topo em +Y e lateral em Z (metros reais).

const META := {
	"fuzil": {"grip": Vector3(0.035, -0.03, 0.0), "muzzle": Vector3(0.73, 0.098, 0.0), "ads": Vector3(0.0, 0.176, 0.0), "bolt": "Alavanca", "mag": "Carregador", "trig": "Gatilho", "kick": 0.012},
	"rifle_caca": {"grip": Vector3(0.02, -0.04, 0.0), "muzzle": Vector3(0.708, 0.03, 0.0), "ads": Vector3(-0.07, 0.099, 0.0), "bolt": "Ferrolho", "mag": "Carregador", "trig": "Gatilho", "kick": 0.03, "scope": true},
	"pistola": {"grip": Vector3(-0.008, -0.02, 0.0), "muzzle": Vector3(0.176, 0.08, 0.0), "ads": Vector3(-0.03, 0.108, 0.0), "bolt": "Ferrolho", "mag": "Carregador", "trig": "Gatilho", "kick": 0.035},
	"facao": {"grip": Vector3(-0.02, 0.0, 0.0), "muzzle": Vector3(0.48, 0.0, 0.0)},
	"katana": {"grip": Vector3(-0.07, 0.0, 0.0), "muzzle": Vector3(0.8, 0.0, 0.0)},
}

var wname := ""
var meta: Dictionary = {}
var model: Node3D
var muzzle: Marker3D
var parts := {}
var _rest := {}
var _tw: Tween
var ads_root := Vector3.ZERO     # ponto da mira, no espaço desta arma

static func _rot(p: Vector3) -> Vector3:
	# Ry(+90°): (x,y,z) -> (z,y,-x)
	return Vector3(p.z, p.y, -p.x)

func setup(n: String, mscale := 1.0) -> Weap:
	wname = n
	meta = META.get(n, META["pistola"])
	var ps: PackedScene = load("res://assets/weapons/%s.glb" % n)
	model = ps.instantiate()
	model.rotation_degrees = Vector3(0, 90, 0)
	model.scale = Vector3.ONE * mscale
	var grip: Vector3 = meta.grip
	model.position = -_rot(grip) * mscale
	add_child(model)
	muzzle = Marker3D.new()
	muzzle.position = (_rot(meta.muzzle) - _rot(grip)) * mscale
	add_child(muzzle)
	ads_root = (_rot(meta.get("ads", meta.muzzle)) - _rot(grip)) * mscale
	for k in ["bolt", "mag", "trig"]:
		if meta.has(k):
			var nd := model.find_child(meta[k], true, false) as Node3D
			if nd:
				parts[k] = nd
				_rest[k] = nd.position
	return self

func is_gun() -> bool:
	return meta.has("bolt")

func has_scope() -> bool:
	return meta.get("scope", false)

func fire_kick() -> void:
	if parts.has("bolt"):
		var b: Node3D = parts["bolt"]
		var rp: Vector3 = _rest["bolt"]
		var d: float = meta.get("kick", 0.02)
		b.position = rp - Vector3(d, 0, 0)
		var tw := create_tween()
		tw.tween_property(b, "position", rp, 0.07)
	if parts.has("trig"):
		var t: Node3D = parts["trig"]
		var tp: Vector3 = _rest["trig"]
		t.position = tp - Vector3(0.006, 0, 0)
		var tw2 := create_tween()
		tw2.tween_property(t, "position", tp, 0.09)

func reload_anim(dur: float) -> void:
	if not parts.has("mag"):
		return
	var m: Node3D = parts["mag"]
	var rp: Vector3 = _rest["mag"]
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_interval(dur * 0.12)
	_tw.tween_property(m, "position", rp + Vector3(0.015, -0.18, 0), dur * 0.2).set_ease(Tween.EASE_IN)
	_tw.tween_interval(dur * 0.3)
	_tw.tween_property(m, "position", rp, dur * 0.2).set_ease(Tween.EASE_OUT)
	if parts.has("bolt"):
		var b: Node3D = parts["bolt"]
		var bp: Vector3 = _rest["bolt"]
		_tw.tween_property(b, "position", bp - Vector3(meta.get("kick", 0.02) * 1.4, 0, 0), dur * 0.07)
		_tw.tween_property(b, "position", bp, dur * 0.07)

func reset_parts() -> void:
	for k in parts.keys():
		(parts[k] as Node3D).position = _rest[k]
