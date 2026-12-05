extends Node
## Fast single screenshot for look-dev: godot -- --quickshot
func run(main) -> void:
	main.start_new_game()
	main.player.global_position = Vector3(0, 0, 9)
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://quick.png")
	get_tree().quit()
