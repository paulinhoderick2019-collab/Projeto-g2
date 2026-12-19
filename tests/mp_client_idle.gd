extends Node
var main: Node
var t := 0.0
func _ready() -> void:
	main = get_parent()
	main._begin({"net": "join", "ip": "127.0.0.1", "port": 24591, "kit": [G.mk("rifle_556"), G.mk("ammo_556", 60)]})
func _process(dt: float) -> void:
	var raid: Raid = main.raid
	if raid == null or not raid.started:
		return
	t += dt
	var pl := raid.player
	if fmod(t, 6.0) < dt:
		var org := pl.cam.global_position
		raid.player_shot(pl, org, Vector3(0, 0.05, 1).normalized(), G.item("rifle_556"))
	if t > 380.0:
		get_tree().quit()
