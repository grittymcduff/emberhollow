extends Node
## Fast single screenshot for look-dev: godot -- --quickshot
func run(main) -> void:
	main.start_new_game()
	main.player.global_position = Vector3(float(OS.get_environment("QX")) if OS.get_environment("QX") != "" else 0.0, 0, float(OS.get_environment("QZ")) if OS.get_environment("QZ") != "" else 9.0)
	if OS.get_environment("QREGION") == "trail":
		main.debug_skip_prologue("ember")
		main.trail.travel_to_trail()
		await get_tree().create_timer(1.6).timeout
		var x := float(OS.get_environment("QX"))
		main.player.global_position = main.trail.at(Vector3(x, main.trail.ground_y(x) + 0.2, 0))
		main.trail._cam_x = main.player.global_position.x
		main.trail._cam_y = main.trail.ground_y(x)
	if OS.get_environment("QREGION") == "mossreach":
		main.debug_skip_prologue("ember")
		main.act1.region = "mossreach"
		main.act1._reset_visit()
		main.set_region_mood("mossreach")
		main.player.global_position = main.act1.Mossreach.ORIGIN + Vector3(float(OS.get_environment("QX")), 0, float(OS.get_environment("QZ")))
		if OS.get_environment("QBOSS") != "":
			main.act1._start_boss()
		main._snap_camera()
	if OS.get_environment("QSPAWN") != "":
		for e in get_tree().get_nodes_in_group("enemy"):
			e.queue_free()
		var c = main.spawn_shade(main.player.global_position + Vector3(3.0, 0, 0), OS.get_environment("QSPAWN"))
		c.attack_cd = 99.0
	await get_tree().create_timer(1.5).timeout
	if OS.get_environment("QTALK") != "":
		main.dialogue.start(OS.get_environment("QTALK"))
		await get_tree().create_timer(2.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://quick.png")
	get_tree().quit()
