extends Node
## Fast single screenshot for look-dev: godot -- --quickshot
func run(main) -> void:
	main.start_new_game()
	main.player.global_position = Vector3(float(OS.get_environment("QX")) if OS.get_environment("QX") != "" else 0.0, 0, float(OS.get_environment("QZ")) if OS.get_environment("QZ") != "" else 9.0)
	await get_tree().create_timer(1.5).timeout
	if OS.get_environment("QTALK") != "":
		main.dialogue.start(OS.get_environment("QTALK"))
		await get_tree().create_timer(2.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://quick.png")
	get_tree().quit()
