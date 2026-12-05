extends Node3D
## Prologue slice: builds the greybox village and runs the prologue beats from
## the design doc: arrive -> Elder Rowan -> defend the Hearth -> the shade-fox
## choice -> sleep (save) -> Day 2 with echo letters and Old Tilde.

const G := preload("res://scripts/greybox.gd")
const PlayerScript := preload("res://scripts/player.gd")
const ShadeScript := preload("res://scripts/shade.gd")
const FoxScript := preload("res://scripts/fox.gd")
const HudScript := preload("res://scripts/hud.gd")
const DialogueScript := preload("res://scripts/dialogue_ui.gd")
const ConsoleScript := preload("res://scripts/debug_console.gd")

const SPAWN_ROAD := Vector3(0, 0, 18)
const RESPAWN_POS := Vector3(0, 0, 3.2)
const FOX_POS := Vector3(-3, 0, -15)
const WOODS_EDGE := Vector3(0, 0, -16)
const COMBAT_HINT := "J / left click: light attack (chain 3)\nK / right click: heavy (breaks poise)\nSpace: dodge     R: Ember Art\nL / Shift: parry right as a shade glows orange\nBreak a shade's poise (it glows blue), then\nE: Spare (+Light)   or   Q: Consume (+Dark, heals)"

var player
var camera: Camera3D
var fox
var hud
var dialogue
var console
var rowan: Node3D
var tilde: Node3D
var bedroll: Node3D
var hearth_light: OmniLight3D
var hearth_flame: MeshInstance3D
var hearth_mat: StandardMaterial3D
var hearth_base := 1.0
var lanterns: Array = []
var lantern_mats: Array = []
var interactables: Array = []
var wave_remaining := 0
var stage := "title"
var busy := false

var _time := 0.0
var _training_timer := 3.0


func _ready() -> void:
	randomize()
	_build_environment()
	_build_village()
	player = PlayerScript.new()
	player.name = "Player"
	add_child(player)
	player.global_position = SPAWN_ROAD
	player.died.connect(_on_player_died)
	camera = Camera3D.new()
	camera.fov = 50.0
	add_child(camera)
	camera.current = true
	fox = FoxScript.new()
	add_child(fox)
	hud = HudScript.new()
	add_child(hud)
	dialogue = DialogueScript.new()
	add_child(dialogue)
	console = ConsoleScript.new()
	console.main = self
	add_child(console)
	WorldState.toast.connect(hud.toast)
	WorldState.world_event.connect(_on_world_event)
	WorldState.resonance_changed.connect(_on_resonance_changed)
	hud.new_game_pressed.connect(start_new_game)
	hud.continue_pressed.connect(continue_game)
	_register_interactables()
	_on_resonance_changed(WorldState.resonance, WorldState.tier())
	hud.show_title(WorldState.has_save())
	_snap_camera()
	var args := OS.get_cmdline_user_args()
	for spec in [["--smoke-test", "res://tests/smoke_test.gd"], ["--screenshots", "res://tests/screenshots.gd"]]:
		if spec[0] in args:
			var test = load(spec[1]).new()
			add_child(test)
			test.run(self)


# --- World building ---------------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.05, 0.1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.4, 0.6)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-55, -35, 0)
	moon.light_color = Color(0.65, 0.72, 1.0)
	moon.light_energy = 0.45
	moon.shadow_enabled = true
	add_child(moon)
	var ground := G.box(Vector3(90, 0.2, 90), G.mat(Color(0.2, 0.3, 0.2)))
	ground.position.y = -0.1
	add_child(ground)
	var road := G.box(Vector3(3, 0.04, 22), G.mat(Color(0.42, 0.33, 0.24)))
	road.position = Vector3(0, 0.02, 13)
	add_child(road)
	# A ring of trees around the clearing, and thicker woods to the north.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1917
	for i in 40:
		var a := TAU * float(i) / 40.0
		var r := rng.randf_range(24.0, 30.0)
		var pos := Vector3(cos(a) * r, 0, sin(a) * r)
		if pos.z > 15.0 and absf(pos.x) < 3.5:
			continue  # keep the road open
		_tree(pos, rng.randf_range(0.8, 1.3))
	for i in 26:
		var pos := Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-19.5, -26))
		if absf(pos.x - FOX_POS.x) < 3.0 and pos.z > -19.0:
			continue
		_tree(pos, rng.randf_range(0.8, 1.4))
	# Invisible walls keep the player inside the clearing.
	var wall_mat := G.mat(Color(0, 0, 0, 0))
	for spec in [[Vector3(0, 0, -31), Vector3(64, 4, 1)], [Vector3(0, 0, 25), Vector3(64, 4, 1)],
			[Vector3(-31, 0, 0), Vector3(1, 4, 64)], [Vector3(31, 0, 0), Vector3(1, 4, 64)]]:
		var w := G.static_box(self, spec[0], spec[1], wall_mat)
		w.get_child(0).visible = false


func _tree(pos: Vector3, s: float) -> void:
	var trunk := G.static_cylinder(self, pos, 0.25 * s, 1.4 * s, G.mat(Color(0.33, 0.24, 0.17)))
	var crown := G.cylinder(0.0, 1.4 * s, 3.0 * s, G.mat(Color(0.13, 0.28, 0.2)))
	crown.position.y = 2.6 * s
	trunk.add_child(crown)


func _build_village() -> void:
	G.static_cylinder(self, Vector3.ZERO, 1.3, 0.5, G.mat(Color(0.45, 0.43, 0.42)))
	hearth_mat = G.mat(Color(1, 0.6, 0.25), Color(1, 0.5, 0.15), 1.1)
	hearth_flame = G.sphere(0.55, hearth_mat)
	hearth_flame.position = Vector3(0, 0.95, 0)
	add_child(hearth_flame)
	hearth_light = OmniLight3D.new()
	hearth_light.light_color = Color(1, 0.65, 0.3)
	hearth_light.omni_range = 12.0
	hearth_light.shadow_enabled = true
	hearth_light.position = Vector3(0, 1.7, 0)
	add_child(hearth_light)
	for spec in [[Vector3(-9, 0, -4), 0.3], [Vector3(9, 0, -5), -0.4], [Vector3(-10, 0, 7), 0.2],
			[Vector3(10, 0, 8), -0.2], [Vector3(-14, 0, 1), 0.5]]:
		_house(spec[0], spec[1])
	for p in [Vector3(-2.6, 0, 6), Vector3(2.6, 0, 6), Vector3(-2.6, 0, 12), Vector3(2.6, 0, 12),
			Vector3(-5.5, 0, -1), Vector3(5.5, 0, -1)]:
		_lantern(p)
	rowan = _npc(Vector3(1.8, 0, 1.6), Color(0.55, 0.5, 0.62), "Elder Rowan")
	tilde = _npc(Vector3(-6.5, 0, 3.0), Color(0.45, 0.58, 0.36), "Old Tilde")
	tilde.visible = false
	var garden := G.box(Vector3(3.0, 0.1, 2.0), G.mat(Color(0.3, 0.22, 0.15)))
	garden.position = Vector3(-6.5, 0.05, 5.4)
	add_child(garden)
	for i in 6:
		var sprout := G.box(Vector3(0.25, 0.3, 0.25), G.mat(Color(0.35, 0.65, 0.3)))
		sprout.position = Vector3(-7.6 + (i % 3) * 1.1, 0.25, 4.9 + (i / 3) * 1.0)
		add_child(sprout)
	bedroll = G.box(Vector3(1.0, 0.15, 2.0), G.mat(Color(0.62, 0.3, 0.25)))
	bedroll.position = Vector3(-2.8, 0.08, 1.4)
	add_child(bedroll)


func _house(pos: Vector3, rot: float) -> void:
	var body := G.static_box(self, pos, Vector3(4, 2.4, 3.5), G.mat(Color(0.62, 0.52, 0.4)))
	body.rotation.y = rot
	var roof := G.prism(Vector3(4.6, 1.6, 4.0), G.mat(Color(0.45, 0.22, 0.18)))
	roof.position.y = 3.2
	roof.rotation.y = PI / 2.0
	body.add_child(roof)
	var window := G.box(Vector3(0.8, 0.7, 0.05), G.mat(Color(1, 0.8, 0.45), Color(1, 0.7, 0.35), 2.0))
	window.position = Vector3(0.8, 1.4, 1.78)
	body.add_child(window)
	var door := G.box(Vector3(0.8, 1.5, 0.05), G.mat(Color(0.35, 0.22, 0.14)))
	door.position = Vector3(-0.8, 0.75, 1.78)
	body.add_child(door)


func _lantern(pos: Vector3) -> void:
	var post := G.static_box(self, pos, Vector3(0.15, 1.8, 0.15), G.mat(Color(0.25, 0.2, 0.16)))
	var m := G.mat(Color(1, 0.75, 0.4), Color(1, 0.75, 0.4), 0.9)
	var bulb := G.sphere(0.18, m)
	bulb.position.y = 1.95
	post.add_child(bulb)
	var light := OmniLight3D.new()
	light.omni_range = 5.0
	light.light_energy = 0.8
	light.position.y = 1.95
	post.add_child(light)
	lanterns.append(light)
	lantern_mats.append(m)


func _npc(pos: Vector3, color: Color, npc_name: String) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.position = pos
	var body := G.capsule(0.4, 1.5, G.mat(color))
	body.position.y = 0.75
	n.add_child(body)
	var head := G.sphere(0.25, G.mat(Color(0.92, 0.82, 0.7)))
	head.position.y = 1.65
	n.add_child(head)
	var label := Label3D.new()
	label.text = npc_name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 40
	label.pixel_size = 0.006
	label.outline_size = 8
	label.position.y = 2.25
	n.add_child(label)
	return n


func _register_interactables() -> void:
	interactables = [
		{"node": rowan, "radius": 2.8, "prompt": "Talk to Elder Rowan",
			"when": func(): return stage == "arrive", "do": func(): dialogue.start("rowan_intro")},
		{"node": fox, "radius": 2.4, "prompt": "Approach the shade-fox",
			"when": func(): return stage == "fox", "do": func(): dialogue.start("fox_choice")},
		{"node": bedroll, "radius": 2.2, "prompt": "Sleep by the Hearth (saves the game)",
			"when": func(): return stage in ["sleep", "act1"], "do": func(): sleep()},
		{"node": tilde, "radius": 2.8, "prompt": "Talk to Old Tilde",
			"when": func(): return stage == "act1", "do": func(): dialogue.start("tilde_day2")},
	]


# --- Game flow ----------------------------------------------------------------------

func start_new_game() -> void:
	WorldState.reset()
	hud.hide_title()
	hud.set_day(WorldState.day)
	player.global_position = SPAWN_ROAD
	_set_stage("arrive")
	hud.toast("Welcome to Emberhollow.")


func continue_game() -> void:
	if not WorldState.load_game():
		start_new_game()
		return
	hud.hide_title()
	_restore_act1()


func _restore_act1() -> void:
	rowan.visible = false
	player.ember_light.light_energy = 0.8
	player.global_position = RESPAWN_POS
	var form = WorldState.get_flag("wisp_form")
	if form != null:
		fox.become_wisp(str(form), player)
		fox.global_position = RESPAWN_POS + Vector3(1.5, 0, 1.0)
	tilde.visible = true
	hud.set_day(WorldState.day)
	_set_stage("act1")


func _set_stage(s: String) -> void:
	stage = s
	WorldState.stage = s
	hud.set_hint("")
	match s:
		"arrive":
			hud.set_objective("Walk up the road to the Hearth and speak with Elder Rowan.")
			hud.set_hint("WASD / left stick to move.  E to talk.")
		"defend":
			hud.set_objective("Defend the Hearth: %d shades remain." % wave_remaining)
			hud.set_hint(COMBAT_HINT)
		"fox":
			hud.set_objective("Something whimpers at the edge of the woods, to the north.")
		"sleep":
			hud.set_objective("Rest by the Hearth. Sleeping saves your game.")
		"act1":
			hud.set_objective("Day %d. Talk to Old Tilde by the garden, spar with the shade at the woods, or sleep to pass the day." % WorldState.day)
			hud.set_hint("End of the prologue slice.\nTry the debug console (` or F1) to flip your Resonance and talk to Tilde again.")


func _on_world_event(id: String) -> void:
	match id:
		"rowan_passes":
			_rowan_passes()
		"fox_chosen":
			fox.become_wisp(str(WorldState.get_flag("wisp_form", "ember")), player)
			_set_stage("sleep")


func _rowan_passes() -> void:
	if dialogue.active:
		await dialogue.finished
	busy = true
	var tw := create_tween()
	tw.tween_property(rowan, "scale", Vector3(1, 0.05, 1), 1.4)
	tw.parallel().tween_property(self, "hearth_base", 0.25, 1.4)
	await tw.finished
	rowan.visible = false
	WorldState.set_flag("rowan_passed")
	hud.toast("Rowan is gone. The Hearth's flame leaps into your chest.")
	var tw2 := create_tween()
	tw2.tween_property(self, "hearth_base", 2.4, 0.35)
	tw2.tween_property(self, "hearth_base", 1.0, 0.9)
	tw2.parallel().tween_property(player.ember_light, "light_energy", 0.8, 0.9)
	await tw2.finished
	busy = false
	_spawn_wave(3)


func _spawn_wave(n: int) -> void:
	wave_remaining = n
	for i in n:
		var offset := Vector3((float(i) - float(n - 1) / 2.0) * 3.0, 0, randf_range(-1.0, 1.0))
		var s = spawn_shade(WOODS_EDGE + offset)
		s.defeated.connect(_on_wave_shade_defeated)
	_set_stage("defend")


func spawn_shade(pos: Vector3):
	var s = ShadeScript.new()
	add_child(s)
	s.global_position = pos
	s.target = player
	return s


func _on_wave_shade_defeated(_shade: Node, _how: String) -> void:
	wave_remaining -= 1
	if stage != "defend":
		return
	if wave_remaining > 0:
		hud.set_objective("Defend the Hearth: %d shades remain." % wave_remaining)
		return
	# Echoes: whether these letters arrive depends on what you did in the fight.
	WorldState.queue_echo(1, "note_spared_shades")
	WorldState.queue_echo(1, "note_consumed_shades")
	hud.toast("The shades are gone... for tonight.")
	fox.show_wounded(FOX_POS)
	_set_stage("fox")


func sleep() -> void:
	if busy:
		return
	busy = true
	var first_night := stage == "sleep"
	await hud.fade_out()
	var letters: Array = WorldState.advance_day()
	player.respawn(RESPAWN_POS + Vector3(-1.5, 0, 0))
	if fox.mode == "follow":
		fox.global_position = player.global_position + Vector3(1.1, 0, 1.0)
	tilde.visible = true
	hud.set_day(WorldState.day)
	_set_stage("act1")
	var saved: bool = WorldState.save_game()
	await hud.fade_in()
	if first_night:
		await hud.show_title_card("EMBERHOLLOW", "Act 1  -  Kindling")
	hud.toast("Game saved." if saved else "Could not save the game.")
	await hud.show_letters(letters, WorldState.day)
	busy = false


func _on_player_died() -> void:
	busy = true
	hud.toast("The Hearth pulls you back...")
	await hud.fade_out(0.8)
	player.respawn(RESPAWN_POS)
	for e in get_tree().get_nodes_in_group("enemy"):
		e.global_position = WOODS_EDGE + Vector3(randf_range(-4, 4), 0, 0)
	await hud.fade_in(0.8)
	busy = false


func _on_resonance_changed(value: int, tier_name: String) -> void:
	hud.set_resonance(value, tier_name)
	# The village shows who you're becoming: amber lanterns for Light, violet for Dark.
	var c := Color(0.95, 0.85, 0.65)
	if value >= 30:
		c = Color(1.0, 0.72, 0.35)
	elif value <= -30:
		c = Color(0.6, 0.4, 1.0)
	for l in lanterns:
		l.light_color = c
	for m in lantern_mats:
		m.albedo_color = c
		m.emission = c
	var flame := Color(1, 0.5, 0.15) if value > -30 else Color(0.7, 0.35, 1.0)
	hearth_mat.emission = flame
	hearth_light.light_color = flame.lightened(0.2)


# --- Per-frame --------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_update_camera(delta)
	hearth_light.light_energy = hearth_base * (0.88 + 0.08 * sin(_time * 7.3) + 0.04 * sin(_time * 13.1))
	hearth_flame.scale = Vector3.ONE * (0.9 + 0.1 * hearth_base + 0.05 * sin(_time * 9.0))
	hud.update_stats(player)
	var locked: bool = hud.is_title_visible() or dialogue.active or console.open or busy or hud.letters_open()
	player.input_locked = locked
	if locked:
		hud.set_prompt("")
		return
	_handle_prompts()
	if stage == "act1":
		_tick_training(delta)


func _handle_prompts() -> void:
	var shade = _nearest_staggered(2.8)
	if shade:
		hud.set_prompt("[E] Spare  (+Light)        [Q] Consume  (+Dark, heals)")
		if Input.is_action_just_pressed("interact"):
			shade.finish("spare", player)
		elif Input.is_action_just_pressed("consume"):
			shade.finish("consume", player)
		return
	var best = null
	var best_d := INF
	for it in interactables:
		var n: Node3D = it["node"]
		if n == null or not n.visible or not it["when"].call():
			continue
		var d: float = player.global_position.distance_to(n.global_position)
		if d <= float(it["radius"]) and d < best_d:
			best = it
			best_d = d
	if best:
		hud.set_prompt("[E] " + str(best["prompt"]))
		if Input.is_action_just_pressed("interact"):
			best["do"].call()
	else:
		hud.set_prompt("")


func _nearest_staggered(radius: float):
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.is_staggered() and player.global_position.distance_to(e.global_position) <= radius:
			return e
	return null


func _tick_training(delta: float) -> void:
	if not get_tree().get_nodes_in_group("enemy").is_empty():
		return
	_training_timer -= delta
	if _training_timer <= 0.0:
		_training_timer = 4.0
		spawn_shade(Vector3(0, 0, -13))


func _update_camera(delta: float) -> void:
	var goal: Vector3 = player.global_position + Vector3(0, 13, 10)
	camera.global_position = camera.global_position.lerp(goal, minf(1.0, 6.0 * delta))
	camera.look_at(camera.global_position + Vector3(0, -13, -10), Vector3.UP)


func _snap_camera() -> void:
	camera.global_position = player.global_position + Vector3(0, 13, 10)
	camera.look_at(player.global_position, Vector3.UP)


# --- Debug hooks (used by the console and the smoke test) ---------------------------

func debug_skip_prologue(form: String) -> void:
	if dialogue.active:
		return
	for e in get_tree().get_nodes_in_group("enemy"):
		e.queue_free()
	hud.hide_title()
	rowan.visible = false
	WorldState.set_flag("rowan_passed")
	WorldState.apply_all(["resonance +35", "flag wisp_form ember", "memory tilde sheltered_fox 4"] if form == "ember"
		else ["resonance -35", "flag wisp_form shadow", "unlock shadowstep", "memory tilde drained_fox 4"])
	_restore_act1()


func debug_spawn(n: int) -> void:
	for i in maxi(1, n):
		spawn_shade(player.global_position + Vector3(randf_range(-3, 3), 0, -4))
