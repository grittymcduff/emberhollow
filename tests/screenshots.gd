extends Node
## Captures screenshots of key prologue moments into user://screenshots/.
## Run (needs a display / GPU):  godot -- --screenshots

var main
var dir := "user://screenshots"


func run(m) -> void:
	main = m
	WorldState.delete_save()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	await _wait(1.0)
	await _shot("01_title")
	var p = main.player
	main.start_new_game()
	p.global_position = Vector3(0, 0, 9)
	await _wait(1.2)
	await _shot("02_village_arrival")
	p.global_position = main.rowan.global_position + Vector3(0, 0, 1.6)
	await _wait(0.4)
	main.dialogue.start("rowan_intro")
	await _wait(0.3)
	main.dialogue.advance()
	await _wait(0.1)
	main.dialogue.advance()
	await _wait(0.4)
	await _shot("03_rowan_choice")
	main.dialogue.choose_index(1)
	while main.dialogue.active:
		main.dialogue.advance()
		await _wait(0.1)
	await _until(func(): return main.stage == "defend")
	p.global_position = Vector3(0, 0, -6)
	await _until(func(): return get_tree().get_nodes_in_group("enemy").any(func(e): return e.state == "windup"), 12.0)
	await _wait(0.3)
	await _shot("04_combat_telegraph")
	for e in get_tree().get_nodes_in_group("enemy"):
		e.stagger()
	await _wait(0.3)
	await _shot("05_spare_or_consume")
	var es: Array = get_tree().get_nodes_in_group("enemy")
	es[0].finish("spare", p)
	es[1].finish("spare", p)
	es[2].finish("consume", p)
	await _until(func(): return main.stage == "fox")
	p.global_position = main.fox.global_position + Vector3(0.5, 0, 1.6)
	await _wait(0.8)
	main.dialogue.start("fox_choice")
	await _wait(0.3)
	main.dialogue.advance()
	await _wait(0.4)
	await _shot("06_fox_defining_choice")
	main.dialogue.choose_index(1)
	await _wait(0.2)
	main.dialogue.advance()
	p.global_position = main.bedroll.global_position + Vector3(1.2, 0, 0)
	await _wait(0.2)
	main.sleep()
	await _until(func(): return main.hud.letters_open(), 12.0)
	await _wait(0.3)
	await _shot("07_morning_mail")
	main.hud.close_letters()
	await _until(func(): return not main.busy)
	p.global_position = main.tilde.global_position + Vector3(0.5, 0, 2.2)
	await _wait(1.0)
	await _shot("08_day2_with_wisp_light_path")
	main.console.run("res -60")
	main.fox.become_wisp("shadow", p)
	await _wait(0.6)
	await _shot("09_same_village_dark_path")
	WorldState.delete_save()
	print("Screenshots saved to ", ProjectSettings.globalize_path(dir))
	get_tree().quit(0)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _until(cond: Callable, timeout := 10.0) -> void:
	var start := Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - start < timeout * 1000.0:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [dir, shot_name])
	print("saved ", shot_name)
