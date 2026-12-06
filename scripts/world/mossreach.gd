extends RefCounted
## Act 1's first destination, built far from the village in the same world:
## the hamlet of Thistlewick, then Mossreach Woods - three clearings joined by
## a path, gated by brambles: a fight, a fire puzzle with a lost villager, and
## the Hollow Stag's ring of standing stones.
##
## All positions are local to ORIGIN; build() returns the anchors act1.gd uses.

const VB := preload("res://scripts/world/village_builder.gd")
const G := preload("res://scripts/greybox.gd")
const World := preload("res://scripts/world/emberhollow_world.gd")

const ORIGIN := Vector3(600, 0, 0)
const ARRIVAL := Vector3(0, 0, 33)
const C1 := Vector3(0, 0, 6)       # first clearing: the fight
const C2 := Vector3(0, 0, -14)     # second clearing: braziers, Pip
const C3 := Vector3(0, 0, -40)     # the Stag's ring
const B1_Z := -2.5
const B2_Z := -25.5
const B3_Z := -29.0
const EXIT := Vector3(0, 0, -49.5)


static func build(main: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "Mossreach"
	main.add_child(root)
	root.position = ORIGIN
	var rng := RandomNumberGenerator.new()
	rng.seed = 2207
	var a := {"root": root}
	_ground(root)
	_bounds(root)
	_thistlewick(main, root, a)
	_woods(root, rng)
	a["b1"] = _bramble(root, B1_Z, rng)
	a["b2"] = _bramble(root, B2_Z, rng)
	a["b3"] = _bramble(root, B3_Z, rng)
	a["chest1"] = VB.prop(root, "Chest_Wood", Vector3(-5.2, 0, 7.5), PI * 0.5, 1.0, 0.45)
	a["chest2"] = VB.prop(root, "Chest_Wood", Vector3(-6.2, 0, -18.5), PI * 0.4, 1.0, 0.45)
	_braziers(root, a)
	_ring(root, rng, a)
	_glow(root, rng)
	return a


static func at(local: Vector3) -> Vector3:
	return ORIGIN + local


# --- Ground and bounds --------------------------------------------------------

static func _ground(root: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(90, 120)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/ground/ground_albedo.jpg")
	m.albedo_color = Color(0.3, 0.34, 0.22)
	m.normal_enabled = true
	m.normal_texture = load("res://assets/ground/ground_normal.jpg")
	m.uv1_scale = Vector3(28, 36, 1)
	mi.material_override = m
	mi.position = Vector3(0, 0, -8)
	root.add_child(mi)
	# Thistlewick's little square, then a stepping-stone path into the woods.
	for z in range(9, 17):
		for x in range(-2, 2):
			VB.village_piece(root, "Floor_UnevenBrick", Vector3(x * 2 + 1, 0.02, z * 2 + 1))
	var stones := []
	for i in 40:
		var z := 17.0 - i * 1.7
		if z < -48.0:
			break
		stones.append([Transform3D(Basis(Vector3.UP, i * 1.3).scaled(Vector3.ONE * 0.8), Vector3(sin(i * 0.7) * 0.5, 0.01, z)), Color.WHITE])
	World._multimesh(root, World._nature_mesh("RockPath_Round_Wide"), stones, false)


static func _bounds(root: Node3D) -> void:
	var inv := G.mat(Color(0, 0, 0, 0))
	for spec in [[Vector3(-11.5, 0, -8), Vector3(1, 4, 92)], [Vector3(11.5, 0, -8), Vector3(1, 4, 92)],
			[Vector3(0, 0, 37.5), Vector3(24, 4, 1)], [Vector3(0, 0, -51.5), Vector3(24, 4, 1)]]:
		var b := G.static_box(root, spec[0], spec[1], inv)
		b.get_child(0).visible = false


# --- Thistlewick ----------------------------------------------------------------

static func _thistlewick(main: Node3D, root: Node3D, a: Dictionary) -> void:
	var houses := [[Vector3(-7.2, 0, 27.0), PI * 0.5, 2, 1, "plaster"], [Vector3(7.2, 0, 25.0), -PI * 0.5, 2, 2, "brick"],
		[Vector3(-7.2, 0, 19.5), PI * 0.5, 2, 2, "brick"], [Vector3(7.2, 0, 18.0), -PI * 0.5, 2, 1, "plaster"]]
	for h in houses:
		VB.house(root, h[0], h[1], 2, h[2], h[3], h[4])
		World._wall_lantern(main, ORIGIN + h[0], h[1], float(h[2]))
	VB.prop(root, "Stall_Cart_Empty", Vector3(4.2, 0, 29.5), -PI * 0.4, 1.0, 0.9)
	VB.prop(root, "Barrel_Apples", Vector3(-4.6, 0, 22.8), 0.0, 1.0, 0.4)
	VB.prop(root, "Bucket_Wooden_1", Vector3(-4.2, 0, 24.0), 0.0)
	VB.prop(root, "Crate_Wooden", Vector3(4.6, 0, 21.0), 0.4, 1.0, 0.4)
	# Signpost where the square meets the woods.
	var wood := G.mat(Color(0.32, 0.2, 0.13))
	var sp := Vector3(-2.8, 0, 16.4)
	G.static_box(root, sp, Vector3(0.18, 2.2, 0.18), wood)
	var board := G.box(Vector3(1.6, 0.34, 0.06), wood)
	board.position = sp + Vector3(0.5, 1.9, 0)
	root.add_child(board)
	var t := Label3D.new()
	t.text = "MOSSREACH WOODS"
	t.font_size = 34
	t.pixel_size = 0.005
	t.outline_size = 8
	t.modulate = Color(1.0, 0.88, 0.65)
	t.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	t.position = sp + Vector3(0.4, 2.5, 0)
	root.add_child(t)
	a["wren_pos"] = Vector3(2.6, 0, 23.5)
	a["gate_home"] = Vector3(0, 0, 35.0)


# --- The woods ------------------------------------------------------------------

static func _woods(root: Node3D, rng: RandomNumberGenerator) -> void:
	# Dense tree walls either side, thinning into the clearings.
	var trees := ["Pine_1", "Pine_2", "Pine_3", "CommonTree_3", "CommonTree_4", "TwistedTree_1"]
	for i in 70:
		var z := rng.randf_range(-50.0, 15.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := side * rng.randf_range(_clearing_half_width(z) + 1.0, 16.0)
		var kind: String = trees[rng.randi() % trees.size()]
		_tree(root, rng, kind, Vector3(x, 0, z), rng.randf_range(0.6, 0.9) * (0.45 if kind.begins_with("Twisted") else 1.0))
	for i in 26:
		var x := rng.randf_range(-24.0, 24.0)
		_tree(root, rng, trees[rng.randi() % 5], Vector3(x, 0, rng.randf_range(-58.0, -52.0)), rng.randf_range(0.7, 1.0))
	for z in [32.0, 26.0, 20.0, 14.0]:
		for side in [-1.0, 1.0]:
			_tree(root, rng, "CommonTree_" + str(1 + rng.randi() % 2), Vector3(side * rng.randf_range(11.0, 15.0), 0, z), 0.75)
	# Undergrowth.
	var under := {"Fern_1": [], "Plant_7_Big": [], "Grass_Wispy_Tall": [], "Grass_Common_Short": [], "Clover_2": [],
		"Mushroom_Common": [], "Plant_1_Big": [], "Bush_Common": [], "Flower_3_Group": []}
	var names := under.keys()
	for i in 900:
		var p := Vector3(rng.randf_range(-11.0, 11.0), 0, rng.randf_range(-50.0, 36.0))
		if absf(p.x) < 1.6:
			continue  # keep the path clear
		if p.z > 15.0 and absf(p.x) < 4.5:
			continue  # Thistlewick's square
		var n: String = names[rng.randi() % names.size()]
		var s := rng.randf_range(0.35, 0.7)
		if n == "Bush_Common" or n == "Plant_1_Big":
			s *= 0.7
		under[n].append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), p), Color.WHITE])
	for n in under:
		World._multimesh(root, World._nature_mesh(n), under[n], false)


## How far from the path the trees stand back at depth z (wider in the clearings).
static func _clearing_half_width(z: float) -> float:
	for c in [C1, C2, C3]:
		var r: float = 9.0 if c == C3 else 7.0
		if absf(z - c.z) < r:
			return r
	return 3.5 if z < 15.0 else 8.0


static func _tree(root: Node3D, rng: RandomNumberGenerator, kind: String, pos: Vector3, s: float) -> void:
	var body := StaticBody3D.new()
	root.add_child(body)
	body.position = pos
	var mi := MeshInstance3D.new()
	mi.mesh = World._nature_mesh(kind, [Color(1, 1, 1), Color(0.75, 0.9, 0.7), Color(2.0, 1.2, 0.4)][rng.randi() % 3])
	mi.rotation.y = rng.randf() * TAU
	mi.scale = Vector3.ONE * s
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.4
	shape.height = 3.0
	cs.shape = shape
	cs.position.y = 1.5
	body.add_child(cs)


## A wall of thorns across the path. open(b) / close(b) in act1.gd.
static func _bramble(root: Node3D, z: float, rng: RandomNumberGenerator) -> Node3D:
	var n := StaticBody3D.new()
	root.add_child(n)
	n.position = Vector3(0, 0, z)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(23, 3, 1.2)
	cs.shape = shape
	cs.position.y = 1.5
	n.add_child(cs)
	var thorn := StandardMaterial3D.new()
	thorn.albedo_color = Color(0.22, 0.1, 0.2)
	thorn.emission_enabled = true
	thorn.emission = Color(0.5, 0.15, 0.55)
	thorn.emission_energy_multiplier = 0.35
	thorn.roughness = 0.9
	var vis := Node3D.new()
	vis.name = "Thorns"
	n.add_child(vis)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.14
	cone.height = 1.6
	cone.radial_segments = 5
	cone.material = thorn
	var items := []
	for i in 140:
		var x := rng.randf_range(-6.0, 6.0)
		var b := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.4, 1.2))
		items.append([Transform3D(b.scaled(Vector3.ONE * rng.randf_range(0.6, 1.4)), Vector3(x, rng.randf_range(0.3, 1.2), rng.randf_range(-0.5, 0.5))), Color.WHITE])
	World._multimesh(vis, cone, items, false)
	var bush := World._nature_mesh("Bush_Common", Color(0.55, 0.3, 0.55))
	var bushes := []
	for i in 9:
		bushes.append([Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.5, 0.75)), Vector3(-5.6 + i * 1.4, 0, rng.randf_range(-0.3, 0.3))), Color.WHITE])
	World._multimesh(vis, bush, bushes, false)
	return n


# --- Clearing 2: the braziers ---------------------------------------------------------

static func _braziers(root: Node3D, a: Dictionary) -> void:
	var stone := G.mat(Color(0.45, 0.45, 0.42))
	var list := []
	# [position, pillar height]; the puzzle is smallest flame -> tallest.
	for spec in [[Vector3(4.6, 0, -11.2), 0.55], [Vector3(-4.8, 0, -12.6), 1.45], [Vector3(0.4, 0, -19.4), 1.0]]:
		var b := G.static_cylinder(root, spec[0], 0.32, spec[1], stone)
		var bowl := G.cylinder(0.42, 0.25, 0.22, G.mat(Color(0.3, 0.22, 0.18)))
		bowl.position.y = spec[1] + 0.1
		b.add_child(bowl)
		var fire := World._fire()
		fire.position.y = spec[1] + 0.2
		fire.scale = Vector3.ONE * 0.5
		fire.emitting = false
		b.add_child(fire)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.6, 0.3)
		light.light_energy = 0.0
		light.omni_range = 6.0
		light.position.y = spec[1] + 0.6
		b.add_child(light)
		b.set_meta("fire", fire)
		b.set_meta("light", light)
		b.set_meta("height", spec[1])
		list.append(b)
	a["braziers"] = list
	# A moss-covered tablet with the hint.
	var tablet := G.static_box(root, Vector3(-1.9, 0, -8.6), Vector3(1.1, 1.3, 0.25), G.mat(Color(0.38, 0.42, 0.34)))
	a["tablet"] = tablet
	a["pip_pos"] = Vector3(7.0, 0, -17.0)


# --- Clearing 3: the Stag's ring -------------------------------------------------------

static func _ring(root: Node3D, rng: RandomNumberGenerator, a: Dictionary) -> void:
	var rocks := ["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"]
	for i in 14:
		var ang := PI * 0.5 + TAU * (i + 0.5) / 16.0
		if i >= 13:
			continue
		var p := C3 + Vector3(cos(ang) * 9.0, 0, sin(ang) * -9.0)
		var mi := MeshInstance3D.new()
		mi.mesh = World._nature_mesh(rocks[i % 3])
		mi.position = p
		mi.rotation.y = rng.randf() * TAU
		mi.scale = Vector3(0.45, 0.9, 0.45)
		root.add_child(mi)
	a["boss_pos"] = C3 + Vector3(0, 0, -4.0)
	# The way home: an arch of embers that kindles once the Stag is decided.
	var arch := Node3D.new()
	root.add_child(arch)
	arch.position = EXIT
	var torus := TorusMesh.new()
	torus.inner_radius = 1.35
	torus.outer_radius = 1.6
	var mi := MeshInstance3D.new()
	mi.mesh = torus
	mi.rotation.x = PI * 0.5
	mi.position.y = 1.4
	mi.material_override = G.mat(Color(1, 0.6, 0.3), Color(1, 0.5, 0.2), 3.0)
	arch.add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.6, 0.3)
	l.light_energy = 1.5
	l.omni_range = 6.0
	l.position.y = 1.4
	arch.add_child(l)
	arch.visible = false
	a["exit"] = arch


# --- Atmosphere ------------------------------------------------------------------------

static func _glow(root: Node3D, rng: RandomNumberGenerator) -> void:
	# Glowing mushrooms light the clearings a soft teal.
	var mush := World._nature_mesh("Mushroom_Laetiporus")
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(0.5, 0.9, 0.8)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.3, 0.9, 0.75)
	glow_mat.emission_energy_multiplier = 1.6
	for c in [C1, C2, C3]:
		var items := []
		for i in 10:
			var ang := rng.randf() * TAU
			var r := rng.randf_range(5.0, 8.0)
			items.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.4, 0.7)), c + Vector3(cos(ang) * r, 0, sin(ang) * r)), Color.WHITE])
		var mm := MultiMeshInstance3D.new()
		World._multimesh(root, mush, items, false)
		var last: MultiMeshInstance3D = root.get_child(root.get_child_count() - 1)
		last.material_override = glow_mat
		var light := OmniLight3D.new()
		light.light_color = Color(0.4, 0.95, 0.8)
		light.light_energy = 0.8
		light.omni_range = 11.0
		light.position = c + Vector3(0, 3.0, 0)
		root.add_child(light)
		mm.queue_free()
	# Fireflies drifting over the path.
	var ff := CPUParticles3D.new()
	ff.amount = 90
	ff.lifetime = 6.0
	ff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ff.emission_box_extents = Vector3(9, 1.5, 44)
	ff.position = Vector3(0, 1.6, -8)
	ff.gravity = Vector3.ZERO
	ff.initial_velocity_min = 0.1
	ff.initial_velocity_max = 0.4
	ff.direction = Vector3.UP
	ff.spread = 180.0
	var s := SphereMesh.new()
	s.radius = 0.035
	s.height = 0.07
	s.material = G.mat(Color(1, 0.95, 0.6), Color(1, 0.9, 0.5), 4.0)
	ff.mesh = s
	root.add_child(ff)
