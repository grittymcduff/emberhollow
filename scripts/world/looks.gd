extends RefCounted
## Character recipes for Emberhollow's look: crimson dusk, gilded gold,
## oxblood shadows. Each returns a CharacterModel ready to add to the scene.

const CharacterModel := preload("res://scripts/character_model.gd")
const GOLD := Color(1.0, 0.78, 0.36)

static var _crimson_tex: Texture2D


static func gold_material(detail: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = GOLD
	m.albedo_texture = detail
	m.metallic = 0.85
	m.roughness = 0.32
	m.metallic_specular = 0.7
	return m


## The Keeper: crimson ranger's garb, gilded pauldron and bracers, sword in hand.
static func keeper() -> Node3D:
	var m := CharacterModel.new()
	m.setup({
		"outfit": "Male_Ranger",
		"hair": ["Hair_SimpleParted", "Eyebrows_Regular"],
		"hide": ["Hood"],
		"tint": {"Hair": Color(1.3, 1.0, 0.55), "Eyebrows": Color(1.1, 0.85, 0.45)},
		"clips": {
			"idle": ["Idle_Shield", 1.0],
			"light1": ["Sword_Regular_A", 1.0],
			"light2": ["Sword_Regular_B", 1.0],
			"light3": ["Melee_Hook", 1.0],
			"heavy": ["Sword_Regular_C", 1.0],
			"dodge": ["Slide_Start", 1.0],
			"parry": ["Sword_Block", 1.0],
			"hit": ["Hit_Knockback", 1.0],
			"consume": ["Consume", 1.0],
			"spare": ["Yes", 1.0],
			"lie": ["LayToIdle", 1.0],
		},
	})
	if _crimson_tex == null:
		_crimson_tex = load("res://assets/outfits/textures/T_Ranger_BaseColor_Crimson.png")
	for mesh in m.meshes():
		if mesh.name.contains("Pauldron") or mesh.name.contains("Bracer"):
			var src := mesh.get_active_material(0) as StandardMaterial3D
			mesh.material_override = gold_material(src.albedo_texture if src else null)
			continue
		for s in mesh.get_surface_override_material_count():
			var mat := mesh.get_active_material(s) as StandardMaterial3D
			if mat and mat.resource_name == "MI_Ranger":
				var copy: StandardMaterial3D = mat.duplicate()
				copy.albedo_texture = _crimson_tex
				mesh.set_surface_override_material(s, copy)
	var sword := attach(m, "hand_r", "Sword_Bronze", Vector3(0, 0.02, 0.0), Vector3(90, 0, 0), 0.9)
	for mi in sword.find_children("*", "MeshInstance3D", true, false):
		var bronze := gold_material()
		bronze.albedo_color = Color(0.95, 0.72, 0.42)
		bronze.roughness = 0.22
		mi.material_override = bronze
	m.set_meta("sword", sword)
	return m


static func rowan() -> Node3D:
	var m := CharacterModel.new()
	m.setup({
		"outfit": "Male_Peasant",
		"hair": ["Hair_Beard", "Hair_Buzzed", "Eyebrows_Regular"],
		"tint": {"Peasant_Body": Color(0.62, 0.42, 0.42)},
		"clips": {"idle": ["Idle_Lantern", 0.8], "lie": ["LayToIdle", 1.0]},
	})
	# The old Keeper carries a small piece of the Hearth's flame.
	var ba := BoneAttachment3D.new()
	ba.bone_name = "hand_l"
	m.skeleton.add_child(ba)
	var ember := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.09
	sphere.height = 0.18
	ember.mesh = sphere
	var em := StandardMaterial3D.new()
	em.albedo_color = Color(1.0, 0.6, 0.25)
	em.emission_enabled = true
	em.emission = Color(1.0, 0.5, 0.15)
	em.emission_energy_multiplier = 2.0
	ember.material_override = em
	ember.position = Vector3(0, 0.12, 0.05)
	ba.add_child(ember)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.6, 0.3)
	glow.light_energy = 0.8
	glow.omni_range = 3.0
	ember.add_child(glow)
	m.set_meta("ember", ember)
	return m


static func tilde() -> Node3D:
	var m := CharacterModel.new()
	m.setup({
		"body": "female",
		"outfit": "Female_Peasant",
		"hair": ["Hair_Buns", "Eyebrows_Female"],
		"tint": {"Hair": Color(0.95, 0.93, 0.9)},
		"clips": {"idle": ["Idle_FoldArms", 0.9]},
	})
	return m


## A shade: the bare base body rendered as smoke and embers.
static func shade() -> Node3D:
	var m := CharacterModel.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://assets/shaders/shade.gdshader")
	m.setup({
		"head_only": false,
		"override": sm,
		"scale": 1.04,
		"clips": {
			"idle": ["Zombie_Idle", 1.0],
			"walk": ["Zombie_Walk_Fwd", 1.6],
			"scratch": ["Zombie_Scratch", 1.0],
			"hit": ["Hit_Knockback", 1.0],
			"stagger": ["Idle_Shield_Break", 1.0],
			"lie": ["LayToIdle", 1.0],
		},
	})
	m.set_meta("shade_material", sm)
	return m


## The Hollow Stag: a towering shade crowned with ember-lit antlers.
static func stag() -> Node3D:
	var m := shade()
	m.scale = Vector3.ONE * 1.85
	var ba := BoneAttachment3D.new()
	ba.bone_name = "Head"
	m.skeleton.add_child(ba)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.08, 0.1)
	mat.emission_enabled = true
	mat.emission = Color(0.85, 0.35, 0.9)
	mat.emission_energy_multiplier = 0.6
	for side in [-1.0, 1.0]:
		var beam := _antler_piece(mat, 0.035, 0.42)
		beam.position = Vector3(0.08 * side, 0.2, 0.0)
		beam.rotation = Vector3(0.2, 0, -0.55 * side)
		ba.add_child(beam)
		for k in 3:
			var tine := _antler_piece(mat, 0.022, 0.2 - k * 0.03)
			tine.position = Vector3(0, 0.12 + k * 0.1, 0)
			tine.rotation = Vector3(-0.5, 0, 0.7 * side * (1.0 if k % 2 == 0 else -0.6))
			beam.add_child(tine)
	m.set_meta("antlers", ba)
	return m


static func _antler_piece(mat: Material, r: float, h: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r * 0.5
	mesh.bottom_radius = r
	mesh.height = h
	mesh.radial_segments = 5
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	# Cylinder grows from its middle: shift it so it sprouts from its base.
	var holder := MeshInstance3D.new()
	holder.add_child(mi)
	mi.position.y = h * 0.5
	return holder


## Wren, Thistlewick's herbalist.
static func wren() -> Node3D:
	var m := CharacterModel.new()
	m.setup({
		"body": "female",
		"outfit": "Female_Ranger",
		"hair": ["Hair_Long", "Eyebrows_Female"],
		"tint": {"Hair": Color(0.55, 0.3, 0.18), "Ranger": Color(0.7, 0.85, 0.6)},
		"clips": {"idle": ["Idle_FoldArms", 1.0]},
	})
	return m


## Pip, Wren's younger brother, lost in Mossreach.
static func pip() -> Node3D:
	var m := CharacterModel.new()
	m.setup({
		"outfit": "Male_Peasant",
		"hair": ["Hair_SimpleParted", "Eyebrows_Regular"],
		"tint": {"Hair": Color(0.55, 0.3, 0.18), "Peasant_Body": Color(0.5, 0.6, 0.45)},
		"clips": {"idle": ["Idle_Shield", 0.7]},
	})
	return m


## Bram, Emberhollow's smith.
static func bram() -> Node3D:
	var m := CharacterModel.new()
	m.setup({
		"outfit": "Male_Peasant",
		"hair": ["Hair_Beard", "Hair_Buzzed", "Eyebrows_Regular"],
		"tint": {"Hair": Color(0.3, 0.2, 0.15), "Peasant_Body": Color(0.45, 0.35, 0.3)},
		"clips": {"idle": ["Idle_FoldArms", 0.8]},
	})
	return m


## Attaches a prop to a bone (e.g. a sword in the right hand).
static func attach(m: Node3D, bone: String, piece: String, offset: Vector3, rot_deg: Vector3, s := 1.0) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	m.skeleton.add_child(ba)
	var p: Node3D = load("res://assets/props/%s.gltf" % piece).instantiate()
	ba.add_child(p)
	p.position = offset
	p.rotation_degrees = rot_deg
	p.scale = Vector3.ONE * s
	return p
