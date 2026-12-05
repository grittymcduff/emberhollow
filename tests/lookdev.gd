extends Node3D
## Look-development scene: builds a house, the characters and props, and
## saves screenshots from a few angles. Run: godot res://tests/lookdev.tscn

const VB := preload("res://scripts/world/village_builder.gd")
const CharacterModel := preload("res://scripts/character_model.gd")
const Looks := preload("res://scripts/world/looks.gd")
var shade_attack

var cam: Camera3D


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.3, 0.3, 0.35)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	add_child(ground)
	VB.house(self, Vector3(-6, 0, -4), 0.0, 2, 2, 2, "brick")
	VB.house(self, Vector3(6, 0, -5), 0.0, 2, 3, 1, "plaster")
	var roster := [Looks.keeper(), Looks.rowan(), Looks.tilde(), Looks.shade()]
	var xs := [0.0, 1.6, -1.6, 3.2]
	for i in roster.size():
		add_child(roster[i])
		roster[i].position = Vector3(xs[i], 0, 3)
		roster[i].play("idle")
	shade_attack = roster[3]
	var x := -6.0
	for p in ["Barrel", "Crate_Wooden", "Stall_Empty", "Torch_Metal", "Lantern_Wall", "Banner_1", "Anvil", "Bed_Twin1", "Dummy", "Sword_Bronze", "Workbench", "Bench"]:
		VB.prop(self, p, Vector3(x, 0, 8), 0.0)
		x += 1.6
	cam = Camera3D.new()
	add_child(cam)
	await _shots()


func _shots() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://lookdev"))
	var views := {
		"front": [Vector3(0, 7, 18), Vector3(0, 2, 0)],
		"chars": [Vector3(0.8, 1.6, 6.2), Vector3(0.8, 1.0, 3)],
		"keeper_close": [Vector3(0.4, 1.5, 4.6), Vector3(0, 1.1, 3)],
		"back": [Vector3(4, 9, -18), Vector3(0, 2, -4)],
		"props": [Vector3(2, 4, 14), Vector3(2, 0.5, 8)],
		"topdown": [Vector3(0, 13, 13), Vector3(0, 0, 3)],
	}
	await get_tree().create_timer(0.8).timeout
	for k in views:
		cam.global_position = views[k][0]
		cam.look_at(views[k][1])
		await get_tree().create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://lookdev/%s.png" % k)
		print("shot ", k)
	get_tree().quit()
