extends Node
## SIDE-SCROLLER TEST LEVEL: "Mossreach Trail".
##
## The same Mossreach adventure laid out as a 2.5D side-scroller about four
## times longer than the top-down version: the Keeper runs and jumps along
## one depth lane (z = LANE) while the woods are layered in front and behind.
##
##   x   0  woods' edge  ->  40 first rise (ambush)  ->  74 the fork: low path
##   (thornslime) or the high branches (chest)  ->  122 old ruins: three
##   braziers spread out, thorn gate  ->  180 wisps; a bramble hides a ledge
##   chest  ->  215 the cliff: Pip stranded on a high ledge  ->  286 wayshrine
##   (checkpoint)  ->  300 the Stag's arena  ->  340 ember arch home.
##
## Progress here is per visit (it's a test level); choices still count
## (Resonance, flags) because the conversations are the real ones.

const World := preload("res://scripts/world/emberhollow_world.gd")
const VB := preload("res://scripts/world/village_builder.gd")
const G := preload("res://scripts/greybox.gd")
const Looks := preload("res://scripts/world/looks.gd")
const ShadeScript := preload("res://scripts/shade.gd")
const Breakable := preload("res://scripts/breakable.gd")

const ORIGIN := Vector3(1200, 0, 0)
const LANE := 0.0
const START := Vector3(2, 0.2, LANE)
const ARENA_X := 300.0
const END_X := 346.0

## Ground profile: [x0, x1, top height].
const TERRAIN := [
	[-8.0, 40.0, 0.0], [40.0, 48.0, 1.0], [48.0, 74.0, 2.0], [74.0, 122.0, 0.0], [122.0, 215.0, 1.0],
	[215.0, 222.0, 2.0], [222.0, 250.0, 3.0], [250.0, 300.0, 3.0], [300.0, END_X + 4.0, 3.0],
]
## Ledges: [x0, x1, top height, kind].
const LEDGES := [
	[76.0, 81.0, 3.4, "wood"], [85.0, 90.0, 4.8, "wood"], [94.0, 108.0, 5.8, "stone"], [111.0, 116.0, 4.2, "wood"],
	[199.0, 204.0, 3.6, "wood"], [207.0, 213.0, 5.0, "stone"],
	[252.0, 256.0, 4.8, "wood"], [258.5, 262.0, 6.4, "wood"], [263.0, 270.0, 7.6, "stone"],
]

var main
var root: Node3D
var active := false
var checkpoint := START
var boss_active := false
var _spawned := {}
var _brazier_next := 0
var braziers: Array = []
var gate: StaticBody3D
var arena_wall: StaticBody3D
var exit_arch: Node3D
var tablet: Node3D
var shrine: Node3D
var chests := {}
var pip: Node3D
var stag
var _cam_x := 0.0
var _cam_y := 0.0


func setup(m) -> void:
	main = m
	root = Node3D.new()
	root.name = "Trail"
	main.add_child(root)
	root.position = ORIGIN
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	_backdrop(rng)
	_terrain(rng)
	_ledges()
	_props(rng)
	pip = main._npc(Looks.pip(), at(Vector3(266.5, 7.6, LANE)), "Pip", PI * 0.5)


static func at(local: Vector3) -> Vector3:
	return ORIGIN + local


func ground_y(x: float) -> float:
	for t in TERRAIN:
		if x >= t[0] and x < t[1]:
			return t[2]
	return 0.0


# --- Building the level -------------------------------------------------------------

func _terrain(rng: RandomNumberGenerator) -> void:
	var earth := StandardMaterial3D.new()
	earth.albedo_texture = load("res://assets/ground/ground_albedo.jpg")
	earth.albedo_color = Color(0.5, 0.4, 0.3)
	earth.uv1_triplanar = true
	earth.uv1_scale = Vector3(0.25, 0.25, 0.25)
	var turf := G.mat(Color(0.3, 0.42, 0.2))
	for t in TERRAIN:
		var w: float = t[1] - t[0]
		var h: float = t[2] + 6.0
		# The ground runs from the far trees right up to the camera, so the bottom of
		# the frame is grass rather than a cliff face. Steps show as earth banks.
		var b := G.static_box(root, Vector3((t[0] + t[1]) * 0.5, -6.0, 5.0), Vector3(w, h, 24.0), earth)
		b.get_child(0).set_meta("no_fade", true)
		var top := G.box(Vector3(w, 0.12, 24.0), turf)
		top.position = Vector3(0, h + 0.02, 0)
		top.set_meta("no_fade", true)
		b.add_child(top)
	# Grass and flowers along every top edge, behind and in front of the lane.
	var grass := {"Grass_Common_Short": [], "Grass_Wispy_Short": [], "Clover_1": [], "Fern_1": [], "Flower_3_Group": [], "Plant_7": []}
	var names := grass.keys()
	for t in TERRAIN:
		var x: float = t[0]
		while x < t[1]:
			for zband in [[-6.0, -1.6], [1.6, 4.0], [4.0, 9.0]]:
				var p := Vector3(x + rng.randf_range(-0.4, 0.4), t[2], rng.randf_range(zband[0], zband[1]))
				var n: String = names[rng.randi() % names.size()]
				grass[n].append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.35, 0.6)), p), Color.WHITE])
			x += rng.randf_range(0.6, 1.3)
	for n in grass:
		World._multimesh(root, World._nature_mesh(n), grass[n], false)


func _ledges() -> void:
	var wood := G.mat(Color(0.62, 0.42, 0.26))
	var stone := G.mat(Color(0.6, 0.58, 0.52))
	var turf := G.mat(Color(0.36, 0.5, 0.24))
	for l in LEDGES:
		var w: float = l[1] - l[0]
		var thick := 0.4 if l[3] == "wood" else 0.9
		var b := G.static_box(root, Vector3((l[0] + l[1]) * 0.5, l[2] - thick, 0), Vector3(w, thick, 2.6), wood if l[3] == "wood" else stone)
		var top := G.box(Vector3(w, 0.1, 2.6), turf if l[3] == "stone" else wood)
		top.position.y = thick + 0.02
		b.add_child(top)
		if l[3] == "wood":
			# Posts down to the ground make the platforms read as built, not floating.
			for px in [l[0] + 0.3, l[1] - 0.3]:
				var gy := ground_y(px)
				var post := G.box(Vector3(0.18, l[2] - thick - gy, 0.18), wood)
				post.position = Vector3(px - (l[0] + l[1]) * 0.5, -(l[2] - thick - gy) * 0.5, 0.9)
				b.add_child(post)


func _backdrop(rng: RandomNumberGenerator) -> void:
	# A wide forest floor behind and in front of the lane, layered trees for depth.
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(420, 80)
	floor.mesh = pm
	floor.material_override = G.mat(Color(0.18, 0.24, 0.14))
	floor.position = Vector3(170, -0.6, -30)
	root.add_child(floor)
	var trees := ["Pine_1", "Pine_2", "Pine_3", "CommonTree_1", "CommonTree_2", "CommonTree_3", "CommonTree_4", "TwistedTree_2"]
	var tints := [Color(1, 1, 1), Color(0.8, 0.92, 0.75), Color(2.0, 1.2, 0.4), Color(1.6, 1.4, 0.5)]
	for row in [[-7.0, 6.0, 0.85], [-14.0, 5.0, 1.0], [-24.0, 4.0, 1.2], [-38.0, 3.5, 1.4]]:
		var x := -10.0
		while x < END_X + 10.0:
			var kind: String = trees[rng.randi() % trees.size()]
			var mi := MeshInstance3D.new()
			mi.mesh = World._nature_mesh(kind, tints[rng.randi() % tints.size()])
			var s: float = row[2] * rng.randf_range(0.7, 1.0) * (0.45 if kind.begins_with("Twisted") else 1.0)
			mi.scale = Vector3.ONE * s
			mi.rotation.y = rng.randf() * TAU
			mi.position = Vector3(x, ground_y(x) - 0.2 if row[0] > -10.0 else -0.6, row[0] + rng.randf_range(-2.0, 2.0))
			root.add_child(mi)
			x += row[1] * rng.randf_range(0.7, 1.3)
	# A few big trees and bushes right in front of the camera (they dissolve when close).
	for i in 22:
		var x := rng.randf_range(0.0, END_X)
		var mi := MeshInstance3D.new()
		mi.mesh = World._nature_mesh(["Bush_Common", "Fern_1", "Plant_1_Big", "CommonTree_2"][i % 4], tints[i % 3])
		mi.scale = Vector3.ONE * (0.7 if i % 4 == 3 else 0.9)
		mi.position = Vector3(x, ground_y(x), rng.randf_range(4.5, 7.0))
		root.add_child(mi)
	# Fireflies and a teal glow from mushrooms here and there.
	var ff := CPUParticles3D.new()
	ff.amount = 160
	ff.lifetime = 6.0
	ff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ff.emission_box_extents = Vector3(180, 3, 4)
	ff.position = Vector3(170, 3.5, -1)
	ff.gravity = Vector3.ZERO
	ff.initial_velocity_min = 0.1
	ff.initial_velocity_max = 0.4
	ff.spread = 180.0
	var sm := SphereMesh.new()
	sm.radius = 0.035
	sm.height = 0.07
	sm.material = G.mat(Color(1, 0.95, 0.6), Color(1, 0.9, 0.5), 4.0)
	ff.mesh = sm
	root.add_child(ff)
	for x in [20.0, 62.0, 100.0, 150.0, 200.0, 266.0, 320.0]:
		var l := OmniLight3D.new()
		l.light_color = Color(0.4, 0.95, 0.8)
		l.light_energy = 0.9
		l.omni_range = 10.0
		l.position = Vector3(x, ground_y(x) + 3.0, -2.0)
		root.add_child(l)


func _props(rng: RandomNumberGenerator) -> void:
	# Signpost at the start.
	var wood := G.mat(Color(0.32, 0.2, 0.13))
	G.static_box(root, Vector3(4.5, 0, -1.4), Vector3(0.18, 2.2, 0.18), wood)
	var label := Label3D.new()
	label.text = "MOSSREACH TRAIL\n(side-scroller test)"
	label.font_size = 34
	label.pixel_size = 0.006
	label.outline_size = 8
	label.modulate = Color(1.0, 0.88, 0.65)
	label.position = Vector3(4.5, 2.6, -1.4)
	root.add_child(label)
	chests["low"] = _chest(Vector3(104.0, 5.8, -0.6), 1)
	chests["ledge"] = _chest(Vector3(211.0, 5.0, -0.6), 2)
	# The old ruins: broken columns, a tablet, three braziers, the thorn gate.
	var stone := G.mat(Color(0.48, 0.47, 0.42))
	for x in [126.0, 140.0, 155.0, 170.0]:
		var c := G.static_cylinder(root, Vector3(x, 1.0, -2.6), 0.45, rng.randf_range(1.5, 4.0), stone)
		c.rotation.z = rng.randf_range(-0.08, 0.08)
	tablet = G.static_box(root, Vector3(125.0, 1.0, -1.3), Vector3(1.1, 1.4, 0.25), G.mat(Color(0.38, 0.42, 0.34)))
	for spec in [[133.0, 0.6], [147.0, 1.5], [161.0, 1.0]]:
		var b := G.static_cylinder(root, Vector3(spec[0], 1.0, -1.2), 0.32, spec[1], stone)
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
		braziers.append(b)
	gate = _thorn_wall(Vector3(178.0, 1.0, 0))
	# The bramble hiding the ledge path to the second chest: cut it down.
	var br := Breakable.new()
	root.add_child(br)
	br.position = Vector3(200.0, 3.6, 0)
	br.build()
	# Wayshrine: rest here to heal and set your checkpoint.
	shrine = G.static_box(root, Vector3(286.0, 3.0, -1.2), Vector3(0.6, 1.6, 0.6), stone)
	var flame := G.sphere(0.2, G.mat(Color(1, 0.7, 0.35), Color(1, 0.6, 0.25), 4.0))
	flame.position.y = 1.9
	shrine.add_child(flame)
	var sl := OmniLight3D.new()
	sl.light_color = Color(1, 0.65, 0.35)
	sl.light_energy = 1.4
	sl.omni_range = 7.0
	sl.position.y = 2.0
	shrine.add_child(sl)
	# The Stag's ring: standing stones, a wall that closes behind you, the arch home.
	for x in [304.0, 316.0, 328.0, 340.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = World._nature_mesh(["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"][int(x) % 3])
		mi.scale = Vector3(0.45, 1.0, 0.45)
		mi.position = Vector3(x, 3.0, -3.0)
		root.add_child(mi)
	arena_wall = _thorn_wall(Vector3(ARENA_X, 3.0, 0))
	_set_wall(arena_wall, false)
	var end_wall := G.static_box(root, Vector3(END_X + 1.0, 3.0, 0), Vector3(1.0, 8.0, 7.0), G.mat(Color(0.2, 0.18, 0.16)))
	end_wall.get_child(0).visible = false
	var start_wall := G.static_box(root, Vector3(-3.0, 0, 0), Vector3(1.0, 8.0, 7.0), G.mat(Color(0, 0, 0)))
	start_wall.get_child(0).visible = false
	exit_arch = Node3D.new()
	root.add_child(exit_arch)
	exit_arch.position = Vector3(342.0, 3.0, -0.8)
	var torus := TorusMesh.new()
	torus.inner_radius = 1.35
	torus.outer_radius = 1.6
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.rotation.x = PI * 0.5
	ring.position.y = 1.4
	ring.material_override = G.mat(Color(1, 0.6, 0.3), Color(1, 0.5, 0.2), 3.0)
	exit_arch.add_child(ring)
	exit_arch.visible = false


func _chest(pos: Vector3, iron: int) -> Node3D:
	var c: Node3D = VB.prop(root, "Chest_Wood", pos, 0.0, 1.0, 0.0)
	c.set_meta("iron", iron)
	return c


func _thorn_wall(pos: Vector3) -> StaticBody3D:
	var n := StaticBody3D.new()
	root.add_child(n)
	n.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.2, 6.0, 7.0)
	cs.shape = shape
	cs.position.y = 3.0
	n.add_child(cs)
	var thorn := StandardMaterial3D.new()
	thorn.albedo_color = Color(0.22, 0.1, 0.2)
	thorn.emission_enabled = true
	thorn.emission = Color(0.5, 0.15, 0.55)
	thorn.emission_energy_multiplier = 0.4
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.14
	cone.height = 1.6
	cone.radial_segments = 5
	cone.material = thorn
	var items := []
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x)
	for i in 80:
		var b := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.3, 1.3))
		items.append([Transform3D(b.scaled(Vector3.ONE * rng.randf_range(0.7, 1.5)), Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.2, 3.2), rng.randf_range(-2.5, 2.5))), Color.WHITE])
	var vis := Node3D.new()
	vis.name = "Thorns"
	n.add_child(vis)
	World._multimesh(vis, cone, items, false)
	return n


func _set_wall(w: StaticBody3D, closed: bool) -> void:
	w.visible = closed
	for c in w.get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", not closed)


# --- Interactables -------------------------------------------------------------------------

func interactables() -> Array:
	var list := [
		{"node": tablet, "radius": 2.4, "prompt": "Read the mossy tablet",
			"when": func(): return active, "do": func(): main.dialogue.start("mossreach_tablet")},
		{"node": pip, "radius": 2.6, "prompt": "Talk to the stranded young man",
			"when": func(): return active and pip.visible and not pip.has_meta("talked"),
			"do": func(): pip.set_meta("talked", true); main.dialogue.start("pip_found")},
		{"node": shrine, "radius": 2.4, "prompt": "Rest at the wayshrine (heal, checkpoint)",
			"when": func(): return active and not boss_active, "do": func(): _rest()},
		{"node": exit_arch, "radius": 2.6, "prompt": "Step through the ember arch (go home)",
			"when": func(): return active and exit_arch.visible, "do": func(): travel_home()},
	]
	for k in chests:
		var c: Node3D = chests[k]
		list.append({"node": c, "radius": 2.0, "prompt": "Open the chest",
			"when": func(): return active and not c.has_meta("opened"), "do": func(): _open(c)})
	for b in braziers:
		list.append({"node": b, "radius": 2.2, "prompt": "Kindle the brazier",
			"when": func(): return active and gate.visible and not b.get_meta("lit", false), "do": func(): _kindle(b)})
	return list


func _open(c: Node3D) -> void:
	c.set_meta("opened", true)
	WorldState.add_counter("iron", int(c.get_meta("iron")))
	Sfx.play("letter")
	main.hud.toast("Found Mossreach iron (x%d). You carry %d." % [int(c.get_meta("iron")), WorldState.counter("iron")])


func _rest() -> void:
	checkpoint = Vector3(284.0, 3.2, LANE)
	main.player.heal(999.0)
	main.player.stamina = main.player.max_stamina
	Sfx.play("ui")
	main.hud.toast("You rest by the wayshrine's flame. (Healed; checkpoint set.)")


# --- Travel ---------------------------------------------------------------------------------

func travel_to_trail() -> void:
	if main.busy:
		return
	main.busy = true
	await main.hud.fade_out()
	_reset_visit()
	main.act1.region = "trail"
	active = true
	main.player.set_side_mode(true, ORIGIN.z + LANE)
	main.touch.side_mode = true
	main.player.respawn(at(START))
	_cam_x = main.player.global_position.x
	_cam_y = main.player.global_position.y
	_bring_fox()
	main.set_region_mood("mossreach")
	await main.hud.fade_in()
	main.busy = false
	main.hud.toast("Mossreach Trail - side-scroller test. W / Up / Jump button to jump.")
	update_objective()


func travel_home() -> void:
	if main.busy:
		return
	main.busy = true
	await main.hud.fade_out()
	_clear_enemies()
	active = false
	boss_active = false
	main.act1._boss_ui.visible = false
	main.act1.region = "village"
	main.player.set_side_mode(false)
	main.touch.side_mode = false
	main.player.respawn(main.act1.HOME_FROM_ROAD)
	_bring_fox()
	main.set_region_mood("village")
	main._snap_camera()
	await main.hud.fade_in()
	main.busy = false
	main.act1.update_objective()


func _bring_fox() -> void:
	if main.fox.mode == "follow":
		main.fox.global_position = main.player.global_position + Vector3(-1.2, 0, 0.6)
		main.fox.reset_physics_interpolation()


func _reset_visit() -> void:
	_clear_enemies()
	_spawned.clear()
	boss_active = false
	checkpoint = START
	_brazier_next = 0
	for b in braziers:
		_light(b, false)
	_set_wall(gate, true)
	_set_wall(arena_wall, false)
	exit_arch.visible = false
	for c in chests.values():
		if c.has_meta("opened"):
			c.remove_meta("opened")
	pip.visible = true
	if pip.has_meta("talked"):
		pip.remove_meta("talked")
	for b in get_tree().get_nodes_in_group("breakable"):
		b.restore()


func _clear_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		e.queue_free()
	if is_instance_valid(stag):
		stag.queue_free()
	stag = null


# --- Encounters -----------------------------------------------------------------------------

const ENCOUNTERS := {
	"rise": {"at": 44.0, "foes": [[58.0, "mossnub"], [62.0, "mossnub"], [66.0, "shade"]]},
	"low": {"at": 80.0, "foes": [[92.0, "thornslime"], [100.0, "mossnub"], [104.0, "mossnub"]]},
	"wisps": {"at": 183.0, "foes": [[192.0, "wisp"], [196.0, "wisp"], [205.0, "mossnub_elder"]]},
	"cliff": {"at": 226.0, "foes": [[236.0, "mossnub"], [240.0, "shade"], [244.0, "mossnub"], [247.0, "wisp"]]},
}


func spawn(x: float, variant: String):
	var s = ShadeScript.new()
	s.variant = variant
	s.side_mode = true
	s.lane_z = ORIGIN.z + LANE
	main.add_child(s)
	s.global_position = at(Vector3(x, ground_y(x) + 0.3, LANE))
	s.target = main.player
	return s


func _process(_delta: float) -> void:
	if not active or main.busy:
		return
	var px: float = main.player.global_position.x - ORIGIN.x
	for k in ENCOUNTERS:
		if not _spawned.has(k) and px > ENCOUNTERS[k]["at"]:
			_spawned[k] = true
			for f in ENCOUNTERS[k]["foes"]:
				spawn(f[0], f[1])
	if px > 60.0 and checkpoint.x < 50.0:
		checkpoint = Vector3(50.0, 2.2, LANE)
	if px > 124.0 and checkpoint.x < 124.0:
		checkpoint = Vector3(124.0, 1.2, LANE)
	if px > 220.0 and checkpoint.x < 220.0:
		checkpoint = Vector3(220.0, 2.2, LANE)
	if not boss_active and not exit_arch.visible and px > ARENA_X + 6.0:
		_start_boss()
	if boss_active and is_instance_valid(stag):
		main.act1._boss_bar.value = stag.hp / stag.max_hp * 100.0
	# Fell somehow? Back to the last checkpoint.
	if main.player.global_position.y < -10.0:
		main.player.respawn(at(checkpoint))


# --- Brazier puzzle ---------------------------------------------------------------------------

func _kindle(b: Node3D) -> void:
	var order := braziers.duplicate()
	order.sort_custom(func(x, y): return float(x.get_meta("height")) < float(y.get_meta("height")))
	if order[_brazier_next] == b:
		_light(b, true)
		Sfx.play("ui")
		_brazier_next += 1
		if _brazier_next >= order.size():
			_set_wall(gate, false)
			main.hud.toast("The three flames roar together. The thorn gate burns away.")
			update_objective()
	else:
		for x in braziers:
			_light(x, false)
		_brazier_next = 0
		Sfx.play("hurt")
		main.hud.toast("The flames gutter out... and something stirs.")
		spawn(b.global_position.x - ORIGIN.x + 4.0, "thornslime")


func _light(b: Node3D, on: bool) -> void:
	b.set_meta("lit", on)
	(b.get_meta("fire") as CPUParticles3D).emitting = on
	(b.get_meta("light") as OmniLight3D).light_energy = 1.6 if on else 0.0


# --- The Hollow Stag ----------------------------------------------------------------------------

func _start_boss() -> void:
	boss_active = true
	checkpoint = Vector3(284.0, 3.2, LANE)
	_set_wall(arena_wall, true)
	stag = ShadeScript.new()
	stag.variant = "stag"
	stag.side_mode = true
	stag.lane_z = ORIGIN.z + LANE
	main.add_child(stag)
	stag.global_position = at(Vector3(334.0, 3.3, LANE))
	stag.target = main.player
	stag.summon.connect(func(_p): spawn(312.0, "mossnub_elder"); spawn(330.0, "wisp"); main.hud.toast("The Stag bellows, and the woods answer."))
	stag.defeated.connect(_on_stag_decided)
	main.act1._boss_ui.visible = true
	main.hud.toast("The Hollow Stag rises from the stones.")
	update_objective()


func _on_stag_decided(_s, how: String) -> void:
	boss_active = false
	main.act1._boss_ui.visible = false
	for e in get_tree().get_nodes_in_group("enemy"):
		if e != stag and e.is_alive():
			e._die("killed")
	await get_tree().create_timer(0.9).timeout
	main.dialogue.start("stag_spared" if how in ["spare", "spared"] else "stag_consumed")
	await main.dialogue.finished
	_set_wall(arena_wall, false)
	exit_arch.visible = true
	update_objective()


func on_player_died() -> void:
	main.busy = true
	main.hud.toast("Your ember gutters... and catches again.")
	await main.hud.fade_out(0.8)
	if boss_active:
		_clear_enemies()
		boss_active = false
		main.act1._boss_ui.visible = false
		_set_wall(arena_wall, false)
	main.player.respawn(at(checkpoint))
	_bring_fox()
	await main.hud.fade_in(0.8)
	main.busy = false
	update_objective()


func update_objective() -> void:
	var t := "Mossreach Trail (side-scroller test): follow the trail east."
	if boss_active:
		t = "Face the Hollow Stag. Break it, and decide its fate."
	elif exit_arch.visible:
		t = "The ring is quiet. Step through the ember arch to go home."
	elif gate.visible and _spawned.has("low"):
		t = "Kindle the three braziers in the right order. The tablet holds a clue."
	main.hud.set_objective(t)


# --- Side camera ------------------------------------------------------------------------------

## Called by main's camera update while on the trail: a side-on view that leads
## the way the Keeper faces and eases vertically, so jumps don't jolt the frame.
func update_camera(camera: Camera3D, delta: float, hd: bool) -> void:
	var p: Vector3 = main.player.global_position
	var lead: float = 2.2 * signf(main.player.facing.x)
	_cam_x = lerpf(_cam_x, p.x + lead, minf(1.0, 3.0 * delta))
	var gy := ground_y(p.x - ORIGIN.x) + ORIGIN.y
	var target_y := maxf(gy, p.y - 2.0)
	_cam_y = lerpf(_cam_y, target_y, minf(1.0, 2.5 * delta))
	var dist := 19.0 if hd else 13.0
	camera.fov = lerpf(camera.fov, 27.0 if hd else 45.0, minf(1.0, 4.0 * delta))
	camera.global_position = Vector3(_cam_x, _cam_y + 5.4, ORIGIN.z + LANE + dist)
	camera.look_at(Vector3(_cam_x, _cam_y + 2.6, ORIGIN.z + LANE), Vector3.UP)
