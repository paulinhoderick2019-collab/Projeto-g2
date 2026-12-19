extends Node
func _ready() -> void:
	var a := Actor.new()
	add_child(a)
	a.setup("surv_soldado")
	print("[anims] ", a.ap.get_animation_list())
	get_tree().quit()
