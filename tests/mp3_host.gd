extends Node
var main: Node
var t := 0.0
func _ready() -> void:
	main = get_parent()
	main._begin({"net": "host", "port": 24593, "kit": [G.mk("rifle_556")], "seed": 7, "mode": "dusk", "initial": 0, "zbudget": 0})
func _process(dt: float) -> void:
	var raid: Raid = main.raid
	if raid == null or not raid.started:
		return
	t += dt
	if t > 8.0:
		print("[HOST] saindo da partida")
		main._end_raid(false)
		await get_tree().create_timer(3.0).timeout
		get_tree().quit()
		set_process(false)
