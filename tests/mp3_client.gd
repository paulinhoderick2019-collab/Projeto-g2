extends Node
var main: Node
var t := 0.0
var done := false
func _ready() -> void:
	main = get_parent()
	G.save.stash = []
	main._begin({"net": "join", "ip": "127.0.0.1", "port": 24593, "kit": [G.mk("rifle_556"), G.mk("ammo_556", 30)]})
func _process(dt: float) -> void:
	var raid: Raid = main.raid
	if raid == null or not raid.started:
		return
	t += dt
	if raid.ended and not done:
		done = true
		print("[CLI] raid encerrada; refund=", raid.stats.get("refund", false), " causa=", raid.stats.cause, " stash=", (G.save.stash as Array).size(), " mortes=", G.save.deaths)
		await get_tree().create_timer(2.0).timeout
		get_tree().quit()
	if t > 60.0 and not done:
		print("[CLI] TIMEOUT sem detectar queda do anfitriao")
		get_tree().quit()
