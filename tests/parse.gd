extends Node
func _ready() -> void:
	for f in ["weap", "actor", "player", "zombie", "hud", "remote", "net", "raid", "menu", "main"]:
		var s := load("res://scripts/%s.gd" % f) as GDScript
		print("[parse] ", f, " -> ", "OK" if s and s.can_instantiate() else "ERRO")
	get_tree().quit()
