extends Node3D
const Looks := preload("res://scripts/world/looks.gd")
## Renders a strip of frames of the Keeper's walk and jog, side-on.
func _ready() -> void:
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.35, 0.3, 0.3)
	env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.8
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); add_child(sun)
	var cam := Camera3D.new(); cam.position = Vector3(4.2, 1.1, 0); cam.rotation_degrees = Vector3(0, 90, 0); cam.fov = 40; add_child(cam)
	var roles := ["walk", "run", "idle"]
	var models := []
	for i in roles.size():
		var m: Node3D = Looks.keeper()
		m.position = Vector3(0, 0, (i - 1) * 1.6)
		m.rotation.y = PI * 0.5 if i != 2 else 0.0
		add_child(m); models.append(m)
	await get_tree().process_frame
	for i in roles.size():
		models[i].play(roles[i])
	var img_all: Image
	for f in 4:
		await get_tree().create_timer(0.17).timeout
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.resize(480, 270)
		if img_all == null:
			img_all = Image.create(960, 540, false, img.get_format())
		img_all.blit_rect(img, Rect2i(0, 0, 480, 270), Vector2i((f % 2) * 480, (f / 2) * 270))
	img_all.save_png("user://anim.png")
	get_tree().quit()
