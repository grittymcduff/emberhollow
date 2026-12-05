extends RefCounted
## Builds the village of Emberhollow: crimson-dusk sky, rust-red earth,
## crimson-leafed woods, the Hearth plaza, houses, market, smithy and garden.
## Fills in the references main.gd uses (hearth, lanterns, bedroll...).

const VB := preload("res://scripts/world/village_builder.gd")
const G := preload("res://scripts/greybox.gd")

const LEAF_COLORS := [Color(0.62, 0.08, 0.1), Color(0.48, 0.05, 0.08), Color(0.78, 0.22, 0.1), Color(0.86, 0.5, 0.16)]


static func build(main: Node3D) -> void:
	_environment(main)
	_ground(main)
	_hearth(main)
	_houses(main)
	_lanterns_and_banners(main)
	_props(main)
	_trees(main)
	_walls(main)


static func _environment(main: Node3D) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.13, 0.04, 0.09)
	sky_mat.sky_horizon_color = Color(0.86, 0.34, 0.2)
	sky_mat.sky_curve = 0.09
	sky_mat.ground_bottom_color = Color(0.07, 0.03, 0.04)
	sky_mat.ground_horizon_color = Color(0.6, 0.22, 0.14)
	sky_mat.sun_angle_max = 12.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.4, 0.62)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.92
	env.fog_enabled = true
	env.fog_light_color = Color(0.42, 0.2, 0.22)
	env.fog_density = 0.006
	env.fog_sky_affect = 0.2
	var we := WorldEnvironment.new()
	we.environment = env
	main.add_child(we)
	# A low crimson sun, long shadows.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-24, -128, 0)
	sun.light_color = Color(1.0, 0.68, 0.5)
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	main.add_child(sun)
	main.sun = sun


static func _ground(main: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(96, 96)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/ground/ground_albedo.jpg")
	m.albedo_color = Color(0.6, 0.34, 0.29)
	m.normal_enabled = true
	m.normal_texture = load("res://assets/ground/ground_normal.jpg")
	m.roughness_texture = load("res://assets/ground/ground_rough.jpg")
	m.uv1_scale = Vector3(24, 24, 1)
	mi.material_override = m
	main.add_child(mi)
	# Cobbled plaza around the Hearth and a cobbled road to the south.
	for x in range(-3, 3):
		for z in range(-3, 3):
			var c := Vector3(x * 2 + 1, 0.02, z * 2 + 1)
			if c.length() < 6.6:
				VB.village_piece(main, "Floor_UnevenBrick", c)
	for z in range(3, 12):
		for x in [-1, 1]:
			VB.village_piece(main, "Floor_UnevenBrick", Vector3(x, 0.02, z * 2 + 1))


static func _hearth(main: Node3D) -> void:
	# Ring of stones (solid), a glowing core, rising embers and a warm light.
	var base := G.static_cylinder(main, Vector3.ZERO, 1.25, 0.45, G.mat(Color(0.3, 0.26, 0.25)))
	base.get_child(0).visible = false
	var bricks := ["Prop_Brick1", "Prop_Brick2", "Prop_Brick3", "Prop_Brick4"]
	for i in 14:
		var a := TAU * i / 14.0
		VB.village_piece(main, bricks[i % 4], Vector3(cos(a) * 1.05, 0.0, sin(a) * 1.05), -a, 1.3)
		VB.village_piece(main, bricks[(i + 2) % 4], Vector3(cos(a + 0.2) * 1.0, 0.22, sin(a + 0.2) * 1.0), -a + 0.4, 1.2)
	main.hearth_mat = G.mat(Color(1, 0.45, 0.15), Color(1, 0.4, 0.1), 0.8)
	main.hearth_flame = G.sphere(0.28, main.hearth_mat)
	main.hearth_flame.position = Vector3(0, 0.5, 0)
	main.add_child(main.hearth_flame)
	main.hearth_light = OmniLight3D.new()
	main.hearth_light.light_color = Color(1, 0.62, 0.3)
	main.hearth_light.omni_range = 13.0
	main.hearth_light.shadow_enabled = true
	main.hearth_light.position = Vector3(0, 1.8, 0)
	main.add_child(main.hearth_light)
	main.hearth_embers = _embers(Vector3(0, 0.9, 0), 0.6, 60, Color(1.0, 0.7, 0.3))
	main.add_child(main.hearth_embers)
	main.hearth_fire = _fire()
	main.add_child(main.hearth_fire)


static func _embers(pos: Vector3, spread: float, amount: int, color: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = 2.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = spread
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0.15, 1.0, 0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.6
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var mesh := SphereMesh.new()
	mesh.radius = 0.035
	mesh.height = 0.07
	mesh.radial_segments = 6
	mesh.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true
	mesh.material = m
	p.mesh = mesh
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.9, 0.5))
	ramp.set_color(1, Color(0.7, 0.1, 0.05, 0.0))
	p.color_ramp = ramp
	return p


## The Hearth's fire: soft licks of flame that drift up and fade to crimson.
static func _fire() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = Vector3(0, 0.35, 0)
	p.amount = 46
	p.lifetime = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.38
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 1.2, 0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.1
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = curve
	var mesh := SphereMesh.new()
	mesh.radius = 0.16
	mesh.height = 0.36
	mesh.radial_segments = 8
	mesh.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mesh.material = m
	p.mesh = mesh
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.45, 0.9))
	ramp.add_point(0.45, Color(1.0, 0.45, 0.12, 0.75))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.55, 0.06, 0.05, 0.0))
	p.color_ramp = ramp
	return p


static func _face_hearth(pos: Vector3) -> float:
	return atan2(-pos.x, -pos.z)


static func _houses(main: Node3D) -> void:
	var specs := [
		[Vector3(-11, 0, -6), 2, 2, "brick"],
		[Vector3(11.5, 0, -6.5), 3, 1, "plaster"],   # Bram's smithy
		[Vector3(-12.5, 0, 9), 2, 1, "brick"],       # Tilde's cottage
		[Vector3(12.5, 0, 9), 2, 2, "plaster"],
		[Vector3(-17, 0, 1.5), 3, 2, "plaster"],
	]
	for s in specs:
		VB.house(main, s[0], _face_hearth(s[0]), 2, s[1], s[2], s[3])


static func _post(main: Node3D, pos: Vector3, height: float) -> StaticBody3D:
	return G.static_box(main, pos, Vector3(0.22, height, 0.22), G.mat(Color(0.3, 0.2, 0.14)))


static func _lanterns_and_banners(main: Node3D) -> void:
	# Lantern posts along the road and plaza; the lamps change colour with Resonance.
	var spots := [[Vector3(-2.8, 0, 7), PI * 0.5], [Vector3(2.8, 0, 7), -PI * 0.5],
		[Vector3(-2.8, 0, 14), PI * 0.5], [Vector3(2.8, 0, 14), -PI * 0.5],
		[Vector3(-6.4, 0, -1.5), PI * 0.5], [Vector3(6.4, 0, -1.5), -PI * 0.5]]
	for s in spots:
		var post := _post(main, s[0], 2.6)
		var lamp: Node3D = VB.prop(main, "Lantern_Wall", s[0] + Vector3(0, 1.25, 0), s[1])
		var light := OmniLight3D.new()
		light.omni_range = 6.0
		light.light_energy = 1.1
		light.position = Vector3(0, 0.45, 1.0)
		lamp.add_child(light)
		main.lanterns.append(light)
		post.name = "LanternPost"
	# Crimson banners on tall poles at the village gate.
	for side in [-1.0, 1.0]:
		var p := Vector3(4.2 * side, 0, 20.5)
		_post(main, p, 4.2)
		VB.prop(main, "Banner_1" if side < 0 else "Banner_2", p + Vector3(0, 3.9, 0), PI * 0.5 if side > 0 else -PI * 0.5)


static func _props(main: Node3D) -> void:
	# The bed by the Hearth (sleeping here saves the game).
	main.bedroll = VB.prop(main, "Bed_Twin1", Vector3(-3.4, 0, 1.6), 0.35)
	VB.prop(main, "Chest_Wood", Vector3(-3.6, 0, -0.4), 0.3, 1.0, 0.45)
	VB.prop(main, "Bench", Vector3(3.3, 0, 1.8), -1.2, 1.0, 0.0)
	# Market by the road
	VB.prop(main, "Stall_Empty", Vector3(5.4, 0, 11), -PI * 0.5, 1.2, 1.0)
	VB.prop(main, "Barrel_Apples", Vector3(5.2, 0, 13.0), 0.0, 1.0, 0.45)
	VB.prop(main, "Barrel", Vector3(6.1, 0, 13.4), 0.6, 1.0, 0.45)
	VB.prop(main, "Crate_Wooden", Vector3(5.6, 0, 8.8), 0.3, 1.0, 0.5)
	VB.prop(main, "Stall_Cart_Empty", Vector3(-6.8, 0, 16.0), PI * 0.5, 1.0, 1.0)
	VB.village_piece(main, "Prop_Wagon", Vector3(-8.5, 0, 20.0), 0.4)
	# Bram's smithy
	VB.prop(main, "Anvil_Log", Vector3(7.2, 0, -3.0), 0.8, 1.2, 0.5)
	VB.prop(main, "Workbench", Vector3(8.8, 0, -1.8), -0.9, 1.0, 0.8)
	VB.prop(main, "WeaponStand", Vector3(7.0, 0, -5.4), 0.5, 1.0, 0.6)
	VB.prop(main, "Barrel", Vector3(9.6, 0, -2.9), 0.0, 1.0, 0.45)
	# Tilde's garden
	VB.prop(main, "FarmCrate_Carrot", Vector3(-7.6, 0, 6.6), 0.2, 1.0, 0.5)
	VB.prop(main, "FarmCrate_Apple", Vector3(-8.6, 0, 7.4), -0.3, 1.0, 0.5)
	VB.prop(main, "Bucket_Wooden_1", Vector3(-6.0, 0, 6.9), 0.0)
	var soil := G.box(Vector3(3.4, 0.12, 2.2), G.mat(Color(0.26, 0.15, 0.1)))
	soil.position = Vector3(-6.8, 0.06, 4.6)
	main.add_child(soil)
	for i in 8:
		var sprout := G.cylinder(0.0, 0.16, 0.38, G.mat(Color(0.4, 0.62, 0.22)))
		sprout.position = Vector3(-8.0 + (i % 4) * 0.8, 0.3, 4.1 + (i / 4) * 1.0)
		main.add_child(sprout)
	for x in [-9, -7, -5]:
		VB.village_piece(main, "Prop_WoodenFence_Single", Vector3(x, 0, 3.0), 0.0)
	# Training ground to the north, by the woods.
	VB.prop(main, "Dummy", Vector3(-4.5, 0, -10.5), 0.4, 1.0, 0.4)
	VB.prop(main, "Dummy", Vector3(4.0, 0, -11.2), -0.3, 1.0, 0.4)
	# Fences along the road
	for z in [5.0, 9.0, 13.0, 17.0]:
		VB.village_piece(main, "Prop_WoodenFence_Single", Vector3(-3.8, 0, z), PI * 0.5)
		VB.village_piece(main, "Prop_WoodenFence_Single", Vector3(3.8, 0, z), PI * 0.5)


static func _tree(main: Node3D, rng: RandomNumberGenerator, pos: Vector3, s: float) -> void:
	var trunk := G.static_cylinder(main, pos, 0.22 * s, 2.0 * s, G.mat(Color(0.22, 0.14, 0.12)))
	var col: Color = LEAF_COLORS[rng.randi() % LEAF_COLORS.size()]
	for k in 3:
		var r := (1.1 + rng.randf() * 0.5) * s
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * 1.7
		sm.radial_segments = 8
		sm.rings = 5
		var leaf := MeshInstance3D.new()
		leaf.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = col.lerp(Color(0.25, 0.03, 0.05), rng.randf() * 0.35)
		m.roughness = 1.0
		leaf.material_override = m
		leaf.position = Vector3(rng.randf_range(-0.6, 0.6) * s, (2.4 + k * 0.7) * s, rng.randf_range(-0.6, 0.6) * s)
		trunk.add_child(leaf)


static func _trees(main: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1917
	for i in 46:
		var a := TAU * float(i) / 46.0
		var r := rng.randf_range(24.0, 30.0)
		var pos := Vector3(cos(a) * r, 0, sin(a) * r)
		if pos.z > 15.0 and absf(pos.x) < 5.0:
			continue
		_tree(main, rng, pos, rng.randf_range(0.9, 1.4))
	for i in 30:
		var pos := Vector3(rng.randf_range(-21, 21), 0, rng.randf_range(-19.5, -27))
		if absf(pos.x + 3.0) < 3.5 and pos.z > -20.0:
			continue
		_tree(main, rng, pos, rng.randf_range(0.9, 1.5))


static func _walls(main: Node3D) -> void:
	var wall_mat := G.mat(Color(0, 0, 0, 0))
	for spec in [[Vector3(0, 0, -31), Vector3(64, 4, 1)], [Vector3(0, 0, 25), Vector3(64, 4, 1)],
			[Vector3(-31, 0, 0), Vector3(1, 4, 64)], [Vector3(31, 0, 0), Vector3(1, 4, 64)]]:
		var w := G.static_box(main, spec[0], spec[1], wall_mat)
		w.get_child(0).visible = false


## Crimson petals drifting down around the camera.
static func petals() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 110
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(14, 0.5, 11)
	p.direction = Vector3(0.4, -1, 0.1)
	p.spread = 30.0
	p.gravity = Vector3(0.3, -0.35, 0.0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.0
	p.angular_velocity_min = -120.0
	p.angular_velocity_max = 120.0
	p.particle_flag_rotate_y = true
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var q := QuadMesh.new()
	q.size = Vector2(0.13, 0.09)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.78, 0.08, 0.12)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Color(0.4, 0.02, 0.05)
	q.material = m
	p.mesh = q
	p.local_coords = false
	return p
