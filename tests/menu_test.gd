extends Node
const OUT := "/tmp/claude-0/-home-claude/17bd77c7-942b-5744-8802-3b5f40ca70ea/scratchpad/"
func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + n + ".png")
func _ready() -> void:
	var m := Menu.new()
	add_child(m)
	for i in 5:
		await get_tree().process_frame
	await _shot("m_hub")
	m._go("stash")
	for i in 4:
		await get_tree().process_frame
	await _shot("m_stash")
	m._go("shop")
	for i in 4:
		await get_tree().process_frame
	await _shot("m_shop")
	m._go("mp")
	for i in 4:
		await get_tree().process_frame
	await _shot("m_mp")
	m._go("settings")
	for i in 4:
		await get_tree().process_frame
	await _shot("m_set")
	get_tree().quit()
