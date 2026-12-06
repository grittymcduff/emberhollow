extends RefCounted
## Builds Emberhollow to match the key art: a narrow cobbled street lined with
## timber cottages, crimson trees between them, lanterns on the walls, leaf
## litter on the stones, the Hearth plaza at the heart, a castle wall and hills
## on the horizon and a painted dusk sky behind it all.
## Fills in the references main.gd uses (hearth, lanterns, bedroll, sun...).

const VB := preload("res://scripts/world/village_builder.gd")
const G := preload("res://scripts/greybox.gd")

const LEAF_COLORS := [Color(0.62, 0.07, 0.1), Color(0.5, 0.04, 0.08), Color(0.74, 0.14, 0.12), Color(0.82, 0.3, 0.14), Color(0.42, 0.04, 0.09)]
const SKY_ART := "res://assets/art/sky_panorama.jpg"
## Front door of the Keeper's cottage (the west plaza house faces +X).
const HOME_DOOR := Vector3(-7.4, 0, -0.5)

static var _leaf_tex: Texture2D


static func build(main: Node3D) -> void:
	_leaf_tex = load("res://assets/art/leaf_atlas.png")
	_environment(main)
	_ground(main)
	_hearth(main)
	_houses(main)
	_props(main)
	_dressing(main)
	_trees(main)
	_leaf_litter(main)
	if not ResourceLoader.exists(SKY_ART):
		_backdrop(main)  # the painted sky has its own castle and hills
	_south_gate(main)
	_boundary_fence(main)
	_walls(main)


# --- Sky, light, atmosphere ---------------------------------------------------------

static func _environment(main: Node3D) -> void:
	var sky := Sky.new()
	if ResourceLoader.exists(SKY_ART):
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = load(SKY_ART)
		pano.energy_multiplier = 1.0
		sky.sky_material = pano
	else:
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.3, 0.17, 0.27)
		sky_mat.sky_horizon_color = Color(0.86, 0.46, 0.4)
		sky_mat.sky_curve = 0.18
		sky_mat.ground_bottom_color = Color(0.12, 0.05, 0.07)
		sky_mat.ground_horizon_color = Color(0.6, 0.32, 0.32)
		sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.33, 0.52)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	# Glow makes lanterns, the Hearth and Wisp bloom like the painting.
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# Mauve haze gives the painting's depth.
	env.fog_enabled = true
	env.fog_light_color = Color(0.4, 0.27, 0.36)
	env.fog_density = 0.007
	env.fog_sky_affect = 0.0
	env.background_energy_multiplier = 1.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.16
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	main.add_child(we)
	# Low dusk sun from the north-west: rim light on the street, long shadows.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-22, 150, 0)
	sun.light_color = Color(1.0, 0.72, 0.5)
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	main.add_child(sun)
	main.sun = sun


# --- Ground ---------------------------------------------------------------------------

static func _ground(main: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(140, 140)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/ground/ground_albedo.jpg")
	m.albedo_color = Color(0.42, 0.27, 0.27)
	m.normal_enabled = true
	m.normal_texture = load("res://assets/ground/ground_normal.jpg")
	m.roughness_texture = load("res://assets/ground/ground_rough.jpg")
	m.uv1_scale = Vector3(34, 34, 1)
	mi.material_override = m
	main.add_child(mi)
	# Cobbles everywhere people walk: the street, the plaza, the lane north.
	var tiles := {}
	for x in range(-3, 3):
		for z in range(-4, 4):
			tiles[Vector2i(x, z)] = true
	for z in range(4, 12):
		for x in range(-2, 2):
			tiles[Vector2i(x, z)] = true
	for z in range(-9, -4):
		for x in range(-1, 1):
			tiles[Vector2i(x, z)] = true
	for k in tiles:
		VB.village_piece(main, "Floor_UnevenBrick", Vector3(k.x * 2 + 1, 0.02, k.y * 2 + 1))


# --- The Hearth -----------------------------------------------------------------------

static func _hearth(main: Node3D) -> void:
	var base := G.static_cylinder(main, Vector3.ZERO, 1.3, 0.6, G.mat(Color(0.3, 0.26, 0.25)))
	base.get_child(0).visible = false
	var bricks := ["Prop_Brick1", "Prop_Brick2", "Prop_Brick3", "Prop_Brick4"]
	for ring in 3:
		for i in 14:
			var a := TAU * (i + ring * 0.5) / 14.0
			VB.village_piece(main, bricks[(i + ring) % 4], Vector3(cos(a) * 1.08, ring * 0.2, sin(a) * 1.08), -a + ring * 0.3, 1.3)
	main.hearth_mat = G.mat(Color(1, 0.45, 0.15), Color(1, 0.45, 0.12), 1.2)
	main.hearth_flame = G.sphere(0.3, main.hearth_mat)
	main.hearth_flame.position = Vector3(0, 0.6, 0)
	main.add_child(main.hearth_flame)
	main.hearth_light = OmniLight3D.new()
	main.hearth_light.light_color = Color(1, 0.6, 0.28)
	main.hearth_light.omni_range = 11.0
	main.hearth_light.shadow_enabled = false  # flickering shadows read as jitter
	main.hearth_light.position = Vector3(0, 1.7, 0)
	main.add_child(main.hearth_light)
	main.hearth_embers = _embers(Vector3(0, 1.0, 0), 0.6, 40)
	main.add_child(main.hearth_embers)
	main.hearth_fire = _fire()
	main.add_child(main.hearth_fire)
	VB.village_piece(main, "Prop_Support", Vector3(1.9, 0, -0.9), 0.5, 0.35)  # a stump-like log by the fire


static func _embers(pos: Vector3, spread: float, amount: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = spread
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0.25, 1.0, 0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.8
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var mesh := SphereMesh.new()
	mesh.radius = 0.018
	mesh.height = 0.036
	mesh.radial_segments = 6
	mesh.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	mesh.material = m
	p.mesh = mesh
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.3, 0.8, 0.35))
	ramp.set_color(1, Color(0.8, 0.1, 0.05, 0.0))
	p.color_ramp = ramp
	return p


static func _fire() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = Vector3(0, 0.45, 0)
	p.amount = 56
	p.lifetime = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.42
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 1.4, 0)
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.3
	p.scale_amount_min = 0.9
	p.scale_amount_max = 1.6
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = curve
	var mesh := SphereMesh.new()
	mesh.radius = 0.17
	mesh.height = 0.4
	mesh.radial_segments = 8
	mesh.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mesh.material = m
	p.mesh = mesh
	p.color_ramp = fire_ramp(false)
	return p


static func fire_ramp(dark: bool) -> Gradient:
	var ramp := Gradient.new()
	if dark:
		ramp.set_color(0, Color(0.85, 0.6, 1.0, 0.8))
		ramp.add_point(0.45, Color(0.6, 0.15, 0.85, 0.65))
		ramp.set_color(ramp.get_point_count() - 1, Color(0.25, 0.02, 0.15, 0.0))
	else:
		ramp.set_color(0, Color(1.0, 0.78, 0.4, 0.8))
		ramp.add_point(0.45, Color(1.0, 0.38, 0.08, 0.65))
		ramp.set_color(ramp.get_point_count() - 1, Color(0.55, 0.06, 0.05, 0.0))
	return ramp


# --- Houses lining the street ---------------------------------------------------------

static func _houses(main: Node3D) -> void:
	# [position, faces (+X / -X / +Z / -Z), depth cells, floors, style, wall lantern]
	var specs := [
		[Vector3(-8.2, 0, 17.0), "+X", 2, 2, "brick", true],
		[Vector3(-8.2, 0, 10.0), "+X", 2, 1, "plaster", true],    # Tilde's cottage
		[Vector3(8.2, 0, 16.0), "-X", 2, 2, "plaster", true],
		[Vector3(8.2, 0, 9.0), "-X", 2, 2, "brick", true],
		[Vector3(-10.5, 0, 0.5), "+X", 3, 2, "plaster", true],
		[Vector3(10.5, 0, -0.5), "-X", 3, 1, "brick", true],      # Bram's smithy
		[Vector3(-7.5, 0, -10.5), "+Z", 2, 2, "brick", true],
		[Vector3(7.5, 0, -11.0), "+Z", 2, 2, "plaster", true],
		[Vector3(-16.5, 0, 9.0), "+X", 2, 2, "plaster", false],
		[Vector3(16.5, 0, 6.0), "-X", 2, 2, "brick", false],
		[Vector3(-14.5, 0, -6.0), "+X", 2, 1, "brick", false],
		[Vector3(15.0, 0, -7.0), "-X", 2, 2, "plaster", false],
	]
	house_rects.clear()
	for s in specs:
		var rot := _facing(s[1])
		VB.house(main, s[0], rot, 2, s[2], s[3], s[4])
		var half := Vector2(float(s[2]), 2.0) if s[1] in ["+X", "-X"] else Vector2(2.0, float(s[2]))
		house_rects.append(Rect2(Vector2(s[0].x, s[0].z) - half - Vector2(0.4, 0.4), half * 2.0 + Vector2(0.8, 0.8)))
		if s[5]:
			_wall_lantern(main, s[0], rot, float(s[2]))


static func _facing(dir: String) -> float:
	match dir:
		"+X":
			return PI * 0.5
		"-X":
			return -PI * 0.5
		"-Z":
			return PI
	return 0.0


## A lantern on the front wall of a house, beside the door.
static func _wall_lantern(main: Node3D, house_pos: Vector3, rot: float, depth: float) -> void:
	var front := Vector3(sin(rot), 0, cos(rot))
	var side := Vector3(cos(rot), 0, -sin(rot))
	var pos := house_pos + front * (depth + 0.05) + side * 1.75 + Vector3(0, 1.45, 0)
	var lamp: Node3D = VB.prop(main, "Lantern_Wall", pos, rot, 0.8)
	var light := OmniLight3D.new()
	light.omni_range = 6.5
	light.light_energy = 1.5
	light.omni_attenuation = 1.4
	light.position = Vector3(0, 0.45, 1.0)
	lamp.add_child(light)
	main.lanterns.append(light)
	# A glowing core inside the lantern glass; with glow on, it blooms.
	var core := G.sphere(0.07, G.mat(Color(1, 0.7, 0.35), Color(1, 0.6, 0.25), 3.5))
	core.position = Vector3(0, 0.45, 1.0)
	lamp.add_child(core)
	main.lantern_cores.append(core)


## The Keeper's home: Rowan's old cottage on the west side of the plaza.
## Its door is the sleep trigger (go inside to rest and save).
static func _home_door(main: Node3D) -> Node3D:
	var door := Node3D.new()
	door.name = "HomeDoor"
	main.add_child(door)
	door.position = HOME_DOOR
	var sign := Label3D.new()
	sign.text = "Keeper's Cottage"
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 36
	sign.pixel_size = 0.006
	sign.outline_size = 8
	sign.modulate = Color(1.0, 0.86, 0.6)
	sign.position = Vector3(0.9, 2.9, 0)
	sign.no_depth_test = true
	door.add_child(sign)
	# Warm light spilling from the doorway.
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.7, 0.4)
	glow.light_energy = 0.9
	glow.omni_range = 3.5
	glow.position = Vector3(0.6, 1.6, 0)
	door.add_child(glow)
	return door


# --- Props: the lived-in clutter of the painting ---------------------------------------

static func _props(main: Node3D) -> void:
	main.bedroll = _home_door(main)
	VB.prop(main, "Chest_Wood", Vector3(-6.6, 0, -2.4), PI * 0.5, 1.0, 0.45)
	VB.prop(main, "Bench", Vector3(3.5, 0, 2.2), -1.2)
	# Barrels and crates along the house fronts
	for spec in [[Vector3(-5.2, 0, 14.2), "Barrel"], [Vector3(-5.4, 0, 15.2), "Barrel_Apples"], [Vector3(5.3, 0, 12.6), "Barrel"],
			[Vector3(5.5, 0, 18.6), "Crate_Wooden"], [Vector3(-5.6, 0, 19.2), "Barrel"], [Vector3(5.2, 0, 6.2), "Barrel_Apples"],
			[Vector3(-6.3, 0, 3.2), "Crate_Wooden"], [Vector3(6.8, 0, 3.6), "Barrel"], [Vector3(-4.6, 0, -7.6), "Barrel"],
			[Vector3(4.4, 0, -8.0), "Crate_Wooden"]]:
		VB.prop(main, spec[1], spec[0], randf() * TAU, 1.0, 0.45)
	# Market stall on the plaza
	VB.prop(main, "Stall_Empty", Vector3(5.2, 0, -4.4), -PI * 0.5, 1.1, 1.0)
	VB.prop(main, "FarmCrate_Apple", Vector3(4.2, 0, -2.6), 0.2, 1.0, 0.4)
	# Bram's smithy, in front of the east plaza house
	VB.prop(main, "Anvil_Log", Vector3(6.7, 0, 1.6), 0.8, 1.15, 0.5)
	VB.prop(main, "WeaponStand", Vector3(6.9, 0, -1.6), -PI * 0.5, 1.0, 0.5)
	# Tilde's garden bed in front of her cottage
	var soil := G.box(Vector3(2.2, 0.14, 3.0), G.mat(Color(0.24, 0.13, 0.1)))
	soil.position = Vector3(-4.6, 0.07, 8.6)
	main.add_child(soil)
	var veg := RandomNumberGenerator.new()
	veg.seed = 5
	for i in 8:
		_veg(main, veg, Vector3(-5.1 + (i % 2) * 1.0, 0.18, 7.5 + (i / 2) * 0.75))
	VB.prop(main, "FarmCrate_Carrot", Vector3(-4.4, 0, 10.9), 0.2, 1.0, 0.4)
	VB.prop(main, "Bucket_Wooden_1", Vector3(-3.4, 0, 10.4), 0.0)
	# Training dummies where the lane meets the woods
	VB.prop(main, "Dummy", Vector3(-3.6, 0, -13.5), 0.4, 1.0, 0.4)
	VB.prop(main, "Dummy", Vector3(3.4, 0, -14.0), -0.3, 1.0, 0.4)
	# Crimson shrubs along house fronts
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for spot in [Vector3(-5.6, 0, 12.4), Vector3(-5.8, 0, 20.4), Vector3(5.7, 0, 14.0), Vector3(5.8, 0, 10.8), Vector3(-7.0, 0, -3.2),
			Vector3(7.2, 0, -3.6), Vector3(-5.4, 0, -8.6), Vector3(5.6, 0, -9.0), Vector3(-6.6, 0, 5.4), Vector3(6.6, 0, 5.0)]:
		_shrub(main, rng, spot)


# --- Set dressing: bunting, flowers, market, grass ----------------------------------
# Dense, small-scale detail is what makes the HD-2D diorama read. Everything
# repeated is batched into a few MultiMeshes so the web build stays light.

const FLOWER_COLORS := [Color(0.95, 0.72, 0.2), Color(0.92, 0.42, 0.16), Color(0.72, 0.18, 0.3),
	Color(0.58, 0.3, 0.62), Color(0.96, 0.9, 0.78), Color(0.98, 0.55, 0.6)]
const BUNTING_COLORS := [Color(0.78, 0.14, 0.16), Color(0.93, 0.7, 0.2), Color(0.45, 0.22, 0.52),
	Color(0.2, 0.5, 0.42), Color(0.95, 0.88, 0.72)]

static var house_rects: Array[Rect2] = []
static var _flowers: Array = []   # [Transform3D, Color]
static var _leaves: Array = []
static var _tufts: Array = []
static var _flags: Array = []


static func _dressing(main: Node3D) -> void:
	_flowers.clear(); _leaves.clear(); _tufts.clear(); _flags.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	# Bunting strung across the street and the plaza.
	for b in [[Vector3(-6.15, 4.0, 15.6), Vector3(6.15, 4.1, 13.4)], [Vector3(-6.15, 2.95, 8.8), Vector3(6.15, 4.0, 10.6)],
			[Vector3(-7.45, 4.4, 2.2), Vector3(6.15, 4.2, 7.6)], [Vector3(-7.45, 4.6, -2.6), Vector3(7.45, 2.95, 2.4)],
			[Vector3(-6.4, 4.3, -8.45), Vector3(6.4, 4.3, -8.95)]]:
		_bunting(main, rng, b[0], b[1])
	# Planter boxes under ground-floor windows.
	for pl in [[Vector3(-5.95, 0, 18.0), PI * 0.5], [Vector3(-5.95, 0, 11.0), PI * 0.5], [Vector3(5.95, 0, 15.0), PI * 0.5],
			[Vector3(5.95, 0, 8.0), PI * 0.5], [Vector3(-7.25, 0, 1.6), PI * 0.5], [Vector3(-8.5, 0, -8.25), 0.0],
			[Vector3(6.5, 0, -8.75), 0.0]]:
		_planter(main, rng, pl[0], pl[1])
	# Flower beds on the plaza corners and along the lane.
	for bed in [Vector3(-4.3, 0, -5.4), Vector3(-3.7, 0, 4.6), Vector3(3.9, 0, 4.9), Vector3(-2.8, 0, -9.6),
			Vector3(2.6, 0, -10.2), Vector3(-4.2, 0, 16.6), Vector3(4.1, 0, 18.2)]:
		_flower_bed(rng, bed, rng.randf_range(0.7, 1.0), 70)
	# A little market: a cart of produce, crates, sacks and a cloth-topped table.
	VB.prop(main, "Stall_Cart_Empty", Vector3(-4.7, 0, -3.2), PI * 0.62, 1.0, 0.9)
	for c in [["FarmCrate_Apple", Vector3(-3.6, 0, -2.3), 0.3], ["FarmCrate_Carrot", Vector3(-3.4, 0, -3.2), -0.2],
			["Barrel_Apples", Vector3(4.0, 0, -5.6), 0.0], ["FarmCrate_Empty", Vector3(4.3, 0, -3.6), 0.6],
			["Bag", Vector3(3.7, 0, -4.5), 1.0], ["Vase_4", Vector3(-5.3, 0, -1.9), 0.0], ["Bag", Vector3(-6.0, 0, -4.1), 2.0],
			["Bucket_Metal", Vector3(5.0, 0, 7.0), 0.0], ["Barrel_Holder", Vector3(-5.6, 0, 6.8), PI * 0.5]]:
		VB.prop(main, c[0], c[1], c[2], 1.0, 0.35)
	var table := VB.prop(main, "Table_Large", Vector3(2.9, 0, -7.4), 0.1, 1.0, 0.8)
	var cloth := G.box(Vector3(2.1, 0.04, 1.15), G.mat(Color(0.93, 0.88, 0.8)))
	cloth.position = Vector3(0, 0.83, 0)
	table.add_child(cloth)
	for k in 3:
		VB.prop(main, "FarmCrate_Apple" if k != 1 else "FarmCrate_Carrot", Vector3(2.2 + k * 0.7, 0.86, -7.35), 0.1 + k * 0.2, 0.6)
	_nature(main, rng)
	# (Hand-made grass tufts replaced by the nature kit's grass.)
	for i in 0:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var p: Vector3
		match i % 3:
			0: p = Vector3(side * rng.randf_range(5.6, 6.1), 0, rng.randf_range(-8.0, 21.0))
			1: p = Vector3(side * rng.randf_range(7.0, 21.5), 0, rng.randf_range(-15.0, 21.5))
			_: p = Vector3(rng.randf_range(-21.5, 21.5), 0, rng.randf_range(-15.5, -12.0))
		_tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.3)), p))
	_flush_dressing(main)


# --- Greenery (Quaternius Stylized Nature MegaKit, CC0) ------------------------------

const LEAF_TINTS := [Color(1, 1, 1), Color(1, 1, 1), Color(2.1, 1.25, 0.35), Color(2.3, 0.8, 0.3), Color(1.6, 1.5, 0.45)]
static var _mesh_cache := {}


## The single mesh inside a nature-kit glTF, with its node transform baked in.
static func _nature_mesh(name: String, tint := Color(1, 1, 1)) -> Mesh:
	var key := name + str(tint)
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var sc: Node3D = load("res://assets/nature/%s.gltf" % name).instantiate()
	var mi: MeshInstance3D = sc.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh: Mesh = mi.mesh
	if tint != Color(1, 1, 1):
		mesh = mesh.duplicate()
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i) as BaseMaterial3D
			if m and m.resource_name.begins_with("Leaves"):
				var t: BaseMaterial3D = m.duplicate()
				t.albedo_color = tint
				mesh.surface_set_material(i, t)
	sc.free()
	_mesh_cache[key] = mesh
	return mesh


## Somewhere greenery may grow: not on the road, the plaza, in houses or doorways.
static func _open_ground(p: Vector3) -> bool:
	if absf(p.x) < 2.8 and p.z > -16.0 and p.z < 23.0:
		return false  # the road
	if Vector2(p.x, p.z).length() < 5.0:
		return false  # the hearth plaza
	if absf(p.x) > 22.0 or p.z > 22.0 or p.z < -30.0:
		return false
	for r in house_rects:
		if r.has_point(Vector2(p.x, p.z)):
			return false
	for door in [Vector2(-7.4, -0.5), Vector2(-6.2, 9.0), Vector2(-6.2, 16.0), Vector2(6.2, 10.0), Vector2(6.2, 17.0),
			Vector2(7.5, 0.5), Vector2(-6.5, -8.5), Vector2(8.5, -9.0), Vector2(-4.6, 8.6), Vector2(3.6, 21.2)]:
		if Vector2(p.x, p.z).distance_to(door) < 1.8:
			return false
	return true


static func _scatter(main: Node3D, rng: RandomNumberGenerator, names: Array, count: int, area: Rect2, smin: float, smax: float, near_wall := false) -> void:
	var per := {}
	for n in names:
		per[n] = []
	var tries := 0
	while tries < count * 8 and _count_items(per) < count:
		tries += 1
		var p := Vector3(rng.randf_range(area.position.x, area.end.x), 0, rng.randf_range(area.position.y, area.end.y))
		if not _open_ground(p):
			continue
		if near_wall and not _near_house(p, 1.6):
			continue
		var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(smin, smax)), p)
		per[names[rng.randi() % names.size()]].append([t, Color.WHITE])
	for n in per:
		_multimesh(main, _nature_mesh(n), per[n], false)


static func _count_items(per: Dictionary) -> int:
	var c := 0
	for k in per:
		c += per[k].size()
	return c


static func _near_house(p: Vector3, dist: float) -> bool:
	for r in house_rects:
		if r.grow(dist).has_point(Vector2(p.x, p.z)):
			return true
	return false


## A nature-kit tree: its own mesh (so it can dissolve when it's in the way) and a trunk collider.
static func _kit_tree(main: Node3D, rng: RandomNumberGenerator, name: String, pos: Vector3, s: float) -> void:
	var root := StaticBody3D.new()
	main.add_child(root)
	root.position = pos
	var mi := MeshInstance3D.new()
	mi.mesh = _nature_mesh(name, LEAF_TINTS[rng.randi() % LEAF_TINTS.size()])
	mi.rotation.y = rng.randf() * TAU
	mi.scale = Vector3.ONE * s
	root.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.35 * s
	shape.height = 3.0
	cs.shape = shape
	cs.position.y = 1.5
	root.add_child(cs)
	if pos.z > 20.0:
		root.add_to_group("cutaway")


static func _nature(main: Node3D, rng: RandomNumberGenerator) -> void:
	var village := Rect2(-21.5, -15.5, 43.0, 37.0)
	# Trees and pines around the edges and in the yards behind the houses.
	for p in [Vector3(-14.0, 0, 15.5), Vector3(14.2, 0, 18.0), Vector3(-19.5, 0, 2.0), Vector3(19.5, 0, -1.0),
			Vector3(-19.0, 0, 16.0), Vector3(19.0, 0, 11.5), Vector3(-8.5, 0, -14.8), Vector3(9.5, 0, -14.6),
			Vector3(-18.5, 0, -12.0), Vector3(18.0, 0, -12.5), Vector3(-13.5, 0, -1.5), Vector3(13.5, 0, 1.5)]:
		var kind: String = ["CommonTree_1", "CommonTree_2", "CommonTree_5", "Pine_1", "Pine_3"][rng.randi() % 5]
		_kit_tree(main, rng, kind, p, rng.randf_range(0.6, 0.8))
	for i in 18:
		var p := Vector3(rng.randf_range(-24, 24), 0, rng.randf_range(-19.0, -29.0))
		if absf(p.x) < 3.5:
			continue
		_kit_tree(main, rng, ["Pine_1", "Pine_2", "Pine_3", "CommonTree_3", "CommonTree_4"][rng.randi() % 5], p, rng.randf_range(0.65, 0.95))
	# Bushes hugging the houses, some in flower.
	_scatter(main, rng, ["Bush_Common", "Bush_Common_Flowers"], 34, village, 0.35, 0.55, true)
	# Grass everywhere it can grow, thickest against walls and fences.
	_scatter(main, rng, ["Grass_Common_Short", "Grass_Wispy_Short"], 1500, village, 0.35, 0.62)
	for side in [-1.0, 1.0]:  # the verges either side of the road
		_scatter(main, rng, ["Grass_Common_Short", "Grass_Wispy_Short", "Clover_1"], 140, Rect2(3.0 if side > 0 else -6.2, -12.0, 3.2, 34.0), 0.35, 0.6)
		_scatter(main, rng, ["Flower_3_Group", "Flower_4_Group"], 22, Rect2(3.0 if side > 0 else -6.2, -12.0, 3.2, 34.0), 0.25, 0.36)
	_scatter(main, rng, ["Grass_Common_Tall", "Grass_Wispy_Tall"], 240, village, 0.3, 0.45, true)
	# Wildflowers, ferns, clover and leafy plants.
	_scatter(main, rng, ["Flower_3_Group", "Flower_4_Group"], 70, village, 0.25, 0.38)
	_scatter(main, rng, ["Fern_1", "Plant_7", "Plant_7_Big", "Clover_1", "Clover_2", "Plant_1"], 110, village, 0.35, 0.6)
	# The woods' edge: mushrooms, rocks and taller ferns.
	_scatter(main, rng, ["Mushroom_Common", "Mushroom_Laetiporus"], 24, Rect2(-21.0, -16.0, 42.0, 5.0), 0.4, 0.7)
	_scatter(main, rng, ["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"], 10, Rect2(-21.0, -16.0, 42.0, 38.0), 0.25, 0.45)
	_scatter(main, rng, ["Pebble_Round_1", "Pebble_Round_2", "Pebble_Round_3"], 60, village, 0.6, 1.0)


static func _bunting(main: Node3D, rng: RandomNumberGenerator, a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	var sag := 0.08 * length
	var n := int(length / 0.55)
	var rope_mat := G.mat(Color(0.3, 0.2, 0.14))
	var prev := a
	for i in n + 1:
		var t := float(i) / n
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		if i > 0:
			var seg := G.box(Vector3(0.025, 0.025, prev.distance_to(p) + 0.02), rope_mat)
			main.add_child(seg)
			seg.look_at_from_position((prev + p) * 0.5, p, Vector3.UP)
			if i < n:
				var dir := (p - prev).normalized()
				_flags.append([Transform3D(Basis.looking_at(Vector3.UP.cross(dir).normalized(), Vector3.UP), p), BUNTING_COLORS[i % BUNTING_COLORS.size()]])
		prev = p


static func _planter(main: Node3D, rng: RandomNumberGenerator, pos: Vector3, rot: float) -> void:
	var box := G.box(Vector3(1.5, 0.42, 0.5), G.mat(Color(0.36, 0.22, 0.13)))
	box.position = pos + Vector3(0, 0.21, 0)
	box.rotation.y = rot
	main.add_child(box)
	var along := Vector3(cos(rot), 0, -sin(rot))
	for k in 28:
		var t := rng.randf_range(-0.65, 0.65)
		var p := pos + along * t + Vector3(0, 0.42 + rng.randf_range(0.0, 0.32), 0) + along.cross(Vector3.UP) * rng.randf_range(-0.16, 0.16)
		_leaves.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.7, 1.2)), p - Vector3(0, 0.08, 0)))
		_flowers.append([Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), p + Vector3(0, 0.06, 0)),
			FLOWER_COLORS[rng.randi() % FLOWER_COLORS.size()]])


static func _flower_bed(rng: RandomNumberGenerator, center: Vector3, radius: float, count: int) -> void:
	var palette := [FLOWER_COLORS[rng.randi() % 6], FLOWER_COLORS[rng.randi() % 6], Color(0.96, 0.9, 0.78)]
	for k in count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius
		var h := (1.0 - r / radius) * 0.35 + rng.randf_range(0.05, 0.2)
		var p := center + Vector3(cos(a) * r, h, sin(a) * r)
		_leaves.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.9, 1.5)), p - Vector3(0, 0.1, 0)))
		if rng.randf() < 0.75:
			_flowers.append([Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.8, 1.4)), p + Vector3(0, 0.05, 0)),
				palette[rng.randi() % palette.size()]])


static func _flush_dressing(main: Node3D) -> void:
	# Flowers: tiny bright blossoms.
	var fm := SphereMesh.new()
	fm.radius = 0.075; fm.height = 0.12; fm.radial_segments = 6; fm.rings = 3
	var fmat := StandardMaterial3D.new()
	fmat.vertex_color_use_as_albedo = true
	fmat.roughness = 0.9
	fm.material = fmat
	_multimesh(main, fm, _flowers, true)
	# Leaves under the flowers.
	var lm := SphereMesh.new()
	lm.radius = 0.13; lm.height = 0.18; lm.radial_segments = 6; lm.rings = 3
	lm.material = G.mat(Color(0.27, 0.36, 0.17))
	var leaf_items := []
	for t in _leaves:
		leaf_items.append([t, Color.WHITE])
	_multimesh(main, lm, leaf_items, false)
	# Grass tufts: three crossed blades.
	var tm := _tuft_mesh()
	var tuft_items := []
	for t in _tufts:
		tuft_items.append([t, Color.WHITE])
	_multimesh(main, tm, tuft_items, false)
	# Bunting flags: small double-sided triangles.
	var flag := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.2, 0, 0), Vector3(0.2, 0, 0), Vector3(0, -0.42, 0)])
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	flag.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var flag_mat := StandardMaterial3D.new()
	flag_mat.vertex_color_use_as_albedo = true
	flag_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flag_mat.roughness = 1.0
	flag.surface_set_material(0, flag_mat)
	_multimesh(main, flag, _flags, true)


static func _tuft_mesh() -> ArrayMesh:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	for k in 3:
		var a := k * PI / 3.0
		var d := Vector3(cos(a), 0, sin(a)) * 0.16
		var top := Vector3(d.x * 0.6, 0.34, d.z * 0.6)
		v.append_array([-d, d, top])
		var base := Color(0.24, 0.32, 0.14)
		c.append_array([base, base, Color(0.55, 0.6, 0.26)])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	m.surface_set_material(0, mat)
	return m


static func _multimesh(main: Node3D, mesh: Mesh, items: Array, colored: bool) -> void:
	if items.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colored
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i][0])
		if colored:
			mm.set_instance_color(i, items[i][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.add_child(mmi)


static func _shrub(main: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var root := Node3D.new()
	main.add_child(root)
	root.position = pos
	for k in 3:
		var r := rng.randf_range(0.35, 0.6)
		_leaf_ball(root, rng, Vector3(rng.randf_range(-0.4, 0.4), r * 0.8, rng.randf_range(-0.4, 0.4)), r, 40)


## A cabbage or leafy crop for Tilde's garden.
static func _veg(main: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.36, 0.52, 0.2).lerp(Color(0.5, 0.6, 0.25), rng.randf())
	m.roughness = 1.0
	for k in 4:
		var leaf := G.sphere(0.16, m)
		leaf.scale = Vector3(1.0, 0.55, 1.0)
		leaf.position = pos + Vector3(cos(k * 1.6) * 0.08, k * 0.03, sin(k * 1.6) * 0.08)
		main.add_child(leaf)


# --- Trees -------------------------------------------------------------------------------

## A ball of crimson leaves: a dark core plus a shell of leaf cards (one MultiMesh).
static func _leaf_ball(parent: Node3D, rng: RandomNumberGenerator, center: Vector3, radius: float, count: int) -> void:
	var col: Color = LEAF_COLORS[rng.randi() % LEAF_COLORS.size()]
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius * 0.8
	sm.height = radius * 1.4
	sm.radial_segments = 10
	sm.rings = 6
	core.mesh = sm
	var cm := StandardMaterial3D.new()
	cm.albedo_color = col.darkened(0.45)
	cm.roughness = 1.0
	core.material_override = cm
	core.position = center
	parent.add_child(core)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 0.5) * clampf(radius, 0.6, 1.4)
	var lm := StandardMaterial3D.new()
	lm.albedo_texture = _leaf_tex
	lm.albedo_color = Color.WHITE
	lm.vertex_color_use_as_albedo = true
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	lm.alpha_scissor_threshold = 0.4
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.roughness = 1.0
	lm.uv1_scale = Vector3(0.5, 0.5, 1)
	quad.material = lm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = count
	for i in count:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1), rng.randf_range(-1, 1)).normalized()
		var b := Basis(Vector3(rng.randf(), rng.randf(), rng.randf()).normalized(), rng.randf() * TAU)
		mm.set_instance_transform(i, Transform3D(b, center + dir * radius * rng.randf_range(0.8, 1.05)))
		mm.set_instance_color(i, col.lerp(Color(0.9, 0.35, 0.15), rng.randf() * 0.25).darkened(rng.randf() * 0.25))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	parent.add_child(mmi)


static func _tree(main: Node3D, rng: RandomNumberGenerator, pos: Vector3, s: float) -> void:
	var trunk := G.static_cylinder(main, pos, 0.2 * s, 2.6 * s, G.mat(Color(0.2, 0.13, 0.11)))
	if pos.z > 20.0:
		trunk.add_to_group("cutaway")  # hidden when the HD-2D camera is south of it
	var branch := G.cylinder(0.08 * s, 0.14 * s, 1.4 * s, G.mat(Color(0.2, 0.13, 0.11)))
	branch.position = Vector3(0.35 * s, 2.6 * s, 0)
	branch.rotation.z = -0.6
	trunk.add_child(branch)
	var blobs := 5 + rng.randi() % 3
	for k in blobs:
		var r := rng.randf_range(0.8, 1.25) * s
		var a := TAU * k / blobs + rng.randf() * 0.6
		var spread := (0.6 if k == 0 else 1.5) * s
		var c := Vector3(cos(a) * spread, (2.6 + rng.randf() * 1.8 + (0.9 if k == 0 else 0.0)) * s, sin(a) * spread)
		_leaf_ball(trunk, rng, c, r, 120)


static func _trees(main: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1917
	# Trees woven between and behind the houses, as in the painting.
	for p in [Vector3(-5.6, 0, 22.5), Vector3(6.0, 0, 21.5), Vector3(-11.5, 0, 13.6), Vector3(11.8, 0, 12.6),
			Vector3(-12.5, 0, 4.8), Vector3(12.6, 0, 3.8), Vector3(-11.8, 0, -4.2), Vector3(11.6, 0, -4.6),
			Vector3(-3.4, 0, -11.2), Vector3(3.6, 0, -11.6), Vector3(-12.0, 0, -12.5), Vector3(12.5, 0, -13.0)]:
		_tree(main, rng, p, rng.randf_range(1.0, 1.35))
	# The woods to the north, with a gap where the lane enters.
	for i in 34:
		var pos := Vector3(rng.randf_range(-24, 24), 0, rng.randf_range(-17.5, -28))
		if absf(pos.x) < 3.2 and pos.z > -22.0:
			continue
		if absf(pos.x + 3.0) < 2.5 and pos.z > -18.0:
			continue
		_tree(main, rng, pos, rng.randf_range(1.0, 1.5))
	# A ring around the rest of the village.
	for i in 30:
		var a := TAU * float(i) / 30.0
		var pos := Vector3(cos(a) * rng.randf_range(23, 28), 0, sin(a) * rng.randf_range(23, 28))
		if pos.z < -16.0 or (pos.z > 18.0 and absf(pos.x) < 6.0):
			continue
		_tree(main, rng, pos, rng.randf_range(1.0, 1.4))


## Fallen crimson leaves scattered over the cobbles and earth.
static func _leaf_litter(main: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var quad := QuadMesh.new()
	quad.size = Vector2(0.26, 0.26)
	quad.orientation = PlaneMesh.FACE_Y
	var lm := StandardMaterial3D.new()
	lm.albedo_texture = _leaf_tex
	lm.vertex_color_use_as_albedo = true
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	lm.alpha_scissor_threshold = 0.4
	lm.roughness = 1.0
	lm.uv1_scale = Vector3(0.5, 0.5, 1)
	quad.material = lm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	var n := 2600
	mm.instance_count = n
	for i in n:
		var p := Vector3(rng.randf_range(-18, 18), 0.035 + rng.randf() * 0.01, rng.randf_range(-18, 24))
		if p.length() < 1.6:
			p += p.normalized() * 1.6
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.3))
		mm.set_instance_transform(i, Transform3D(b, p))
		var col: Color = LEAF_COLORS[rng.randi() % LEAF_COLORS.size()]
		mm.set_instance_color(i, col.darkened(rng.randf() * 0.3))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.add_child(mmi)


# --- The south gate and the village boundary ---------------------------------------

const GATE_Z := 22.5


## The road south ends at a barred town gate with a signpost, and keeps going
## beyond it into the haze, so it reads as a road to somewhere, not a dead end.
static func _south_gate(main: Node3D) -> void:
	var wood := G.mat(Color(0.32, 0.2, 0.13))
	var dark := G.mat(Color(0.22, 0.14, 0.1))
	for side in [-1.0, 1.0]:
		var post := G.static_box(main, Vector3(2.5 * side, 0, GATE_Z), Vector3(0.45, 4.6, 0.45), wood)
		var cap := G.box(Vector3(0.6, 0.18, 0.6), dark)
		cap.position.y = 4.7
		post.add_child(cap)
		cap.add_to_group("cutaway")
		var banner := VB.prop(main, "Banner_2", Vector3(2.5 * side, 3.9, GATE_Z - 0.3), PI)
		_crimson_cloth(banner)
		banner.add_to_group("cutaway")
	var beam := G.box(Vector3(5.6, 0.4, 0.4), wood)
	beam.position = Vector3(0, 4.15, GATE_Z)
	main.add_child(beam)
	var name_board := G.box(Vector3(2.8, 0.55, 0.08), dark)
	name_board.position = Vector3(0, 3.55, GATE_Z - 0.25)
	main.add_child(name_board)
	var title := Label3D.new()
	title.text = "EMBERHOLLOW"
	title.font_size = 64
	title.pixel_size = 0.005
	title.outline_size = 10
	title.modulate = Color(1.0, 0.82, 0.5)
	title.position = Vector3(0, 3.55, GATE_Z - 0.31)
	title.rotation.y = PI
	main.add_child(title)
	for n in [beam, name_board, title]:
		n.add_to_group("cutaway")
	# Two closed gate leaves, each two fence panels high, barred across the middle.
	for side in [-1.0, 1.0]:
		for row in 3:
			VB.village_piece(main, "Prop_WoodenFence_Single", Vector3(1.15 * side, row * 0.78, GATE_Z), 0.0, 1.08)
	var bar := G.box(Vector3(4.6, 0.22, 0.2), dark)
	bar.position = Vector3(0, 1.3, GATE_Z - 0.18)
	main.add_child(bar)
	var block := G.static_box(main, Vector3(0, 0, GATE_Z), Vector3(4.6, 3.0, 0.4), G.mat(Color(0, 0, 0, 0)))
	block.get_child(0).visible = false
	# Signpost beside the gate.
	var sp := Vector3(3.6, 0, GATE_Z - 1.3)
	G.static_box(main, sp, Vector3(0.18, 2.3, 0.18), wood)
	for i in 2:
		var board := G.box(Vector3(1.5, 0.32, 0.06), wood)
		board.position = sp + Vector3(0.55, 1.95 - i * 0.45, 0)
		board.rotation.y = 0.15 - i * 0.3
		main.add_child(board)
	var sign_text := Label3D.new()
	sign_text.text = "SOUTH ROAD\nThistlewick  ·  Mossreach Woods"
	sign_text.font_size = 34
	sign_text.pixel_size = 0.005
	sign_text.outline_size = 8
	sign_text.modulate = Color(1.0, 0.88, 0.65)
	sign_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_text.position = sp + Vector3(0.4, 2.55, 0)
	main.add_child(sign_text)
	main.south_gate = sp
	# The road carries on beyond the gate into the haze, lined with trees.
	for z in range(12, 19):
		for x in [-1, 0]:
			VB.village_piece(main, "Floor_UnevenBrick", Vector3(x * 2 + 1, 0.02, z * 2 + 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for z in [26.0, 30.0, 34.0, 38.0]:
		for side in [-1.0, 1.0]:
			_tree(main, rng, Vector3(side * rng.randf_range(4.2, 6.5), 0, z + rng.randf_range(-1, 1)), rng.randf_range(1.0, 1.3))


## Recolours any bluish cloth on a prop to Emberhollow crimson.
static func _crimson_cloth(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.get_surface_override_material_count():
			var m := mi.get_active_material(i) as StandardMaterial3D
			if m == null:
				continue
			var name_l := m.resource_name.to_lower()
			if name_l.contains("cloth") or name_l.contains("banner") or name_l.contains("fabric"):
				var c: StandardMaterial3D = m.duplicate()
				c.albedo_color = Color(0.85, 0.2, 0.2)
				c.albedo_texture = null
				mi.set_surface_override_material(i, c)


## A low wooden fence marks the village edge, so the player is always
## stopped by something they can see.
static func _boundary_fence(main: Node3D) -> void:
	for z in range(-16, 22, 2):
		for side in [-1.0, 1.0]:
			VB.village_piece(main, "Prop_WoodenFence_Single", Vector3(22.0 * side, 0, z + 1.0), PI * 0.5)
	for x in range(-22, 22, 2):
		if absf(x + 1.0) < 3.5:
			continue  # the gate
		VB.village_piece(main, "Prop_WoodenFence_Single", Vector3(x + 1.0, 0, GATE_Z), 0.0)


# --- Horizon: a castle wall and hills beyond the woods ---------------------------------

static func _backdrop(main: Node3D) -> void:
	var stone := G.mat(Color(0.36, 0.26, 0.3))
	var top := G.mat(Color(0.3, 0.21, 0.26))
	for i in 18:
		var x := -48.0 + i * 5.6
		var wall := G.box(Vector3(5.6, 6.0, 1.6), stone)
		wall.position = Vector3(x, 3.0, -46.0 + absf(x) * 0.12)
		main.add_child(wall)
		for c in 3:
			var merlon := G.box(Vector3(1.0, 0.9, 1.6), top)
			merlon.position = wall.position + Vector3(-1.9 + c * 1.9, 3.45, 0)
			main.add_child(merlon)
		if i % 5 == 2:
			var tower := G.cylinder(2.0, 2.2, 10.0, stone)
			tower.position = wall.position + Vector3(0, 2.0, 0.4)
			main.add_child(tower)
			var cap := G.cylinder(0.0, 2.5, 3.4, G.mat(Color(0.34, 0.14, 0.14)))
			cap.position = tower.position + Vector3(0, 6.6, 0)
			main.add_child(cap)
	var hill_mat := G.mat(Color(0.3, 0.2, 0.27))
	for spec in [[Vector3(-40, -8, -70), 26.0], [Vector3(-8, -12, -80), 30.0], [Vector3(30, -10, -72), 28.0], [Vector3(60, -10, -60), 26.0], [Vector3(-66, -10, -55), 24.0]]:
		var hill := G.sphere(spec[1], hill_mat)
		hill.position = spec[0]
		hill.scale = Vector3(1.6, 0.7, 1.0)
		main.add_child(hill)


static func _walls(main: Node3D) -> void:
	var wall_mat := G.mat(Color(0, 0, 0, 0))
	# Backstops just outside the visible fences and the woods, never in open space.
	for spec in [[Vector3(0, 0, -31), Vector3(64, 4, 1)], [Vector3(0, 0, 23.4), Vector3(64, 4, 1)],
			[Vector3(-22.8, 0, 0), Vector3(1, 4, 64)], [Vector3(22.8, 0, 0), Vector3(1, 4, 64)]]:
		var w := G.static_box(main, spec[0], spec[1], wall_mat)
		w.get_child(0).visible = false


## Crimson petals drifting down around the camera.
static func petals() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 130
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(14, 0.5, 12)
	p.direction = Vector3(0.4, -1, 0.1)
	p.spread = 30.0
	p.gravity = Vector3(0.35, -0.35, 0.0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.0
	p.angular_velocity_min = -120.0
	p.angular_velocity_max = 120.0
	p.particle_flag_rotate_y = true
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/art/leaf_atlas.png")
	m.uv1_scale = Vector3(0.5, 0.5, 1)
	m.albedo_color = Color(0.8, 0.1, 0.14)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	p.mesh = q
	p.local_coords = false
	return p
