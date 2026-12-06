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
const TouchScript := preload("res://scripts/touch_controls.gd")
const Act1Script := preload("res://scripts/act1.gd")
const TrailScript := preload("res://scripts/trail.gd")
const World := preload("res://scripts/world/emberhollow_world.gd")
const Looks := preload("res://scripts/world/looks.gd")

const SPAWN_ROAD := Vector3(0, 0, 18)
const RESPAWN_POS := Vector3(0, 0, 3.2)
const FOX_POS := Vector3(-1.5, 0, -17)
const WOODS_EDGE := Vector3(0, 0, -16)
const CAMERA_OFFSET := Vector3(0, 3.3, 7.2)
const CAMERA_LOOK := Vector3(0, 2.3, -6.0)
## HD-2D: high, far and narrow, like a diorama - more of the street on screen.
const HD2D_CAMERA_OFFSET := Vector3(0, 7.6, 17.5)
const HD2D_CAMERA_LOOK := Vector3(0, 1.0, -4.5)
const HD2D_FOV := 27.0
const HD2D_HEIGHT := 360  # world render height in pixels
const STYLES := ["hd2d", "painterly", "plain"]
const STYLE_NAMES := {"hd2d": "HD-2D pixel", "painterly": "Painterly", "plain": "Plain"}
const SETTINGS_PATH := "user://settings.cfg"
const GATE_CAMERA_OFFSET := Vector3(0, 4.6, 4.6)
const GATE_CAMERA_LOOK := Vector3(0, 0.9, -1.8)
const COMBAT_HINT := "J / left click: light attack (chain 3)\nK / right click: heavy (breaks poise)\nSpace: dodge     R: Ember Art\nL / Shift: parry right as a shade glows orange\nBreak a shade's poise (it glows blue), then\nE: Spare (+Light)   or   Q: Consume (+Dark, heals)"

var player
var camera: Camera3D
var fox
var hud
var dialogue
var console
var touch
var act1
var trail
var rowan: Node3D
var tilde: Node3D
var bedroll: Node3D
var hearth_light: OmniLight3D
var hearth_flame: MeshInstance3D
var hearth_mat: StandardMaterial3D
var hearth_embers: CPUParticles3D
var hearth_fire: CPUParticles3D
var sun: DirectionalLight3D
var petals: CPUParticles3D
var hearth_base := 1.0
var lanterns: Array = []
var lantern_mats: Array = []
var lantern_cores: Array = []
var south_gate := Vector3.ZERO
var interactables: Array = []
var wave_remaining := 0
var stage := "title"
var busy := false

var _time := 0.0
var _training_timer := 3.0


func _ready() -> void:
	randomize()
	World.build(self)
	rowan = _npc(Looks.rowan(), Vector3(1.9, 0, 1.7), "Elder Rowan", -2.4)
	rowan.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	tilde = _npc(Looks.tilde(), Vector3(-3.2, 0, 9.4), "Old Tilde", PI * 0.5)
	tilde.visible = false
	player = PlayerScript.new()
	player.name = "Player"
	add_child(player)
	player.global_position = SPAWN_ROAD
	player.died.connect(_on_player_died)
	camera = Camera3D.new()
	camera.fov = 55.0
	add_child(camera)
	camera.current = true
	petals = World.petals()
	add_child(petals)
	_build_post()
	_build_hd2d()
	fox = FoxScript.new()
	add_child(fox)
	hud = HudScript.new()
	add_child(hud)
	dialogue = DialogueScript.new()
	add_child(dialogue)
	console = ConsoleScript.new()
	console.main = self
	add_child(console)
	touch = TouchScript.new()
	touch.main = self
	add_child(touch)
	act1 = Act1Script.new()
	add_child(act1)
	act1.setup(self)
	trail = TrailScript.new()
	add_child(trail)
	trail.setup(self)
	hud.set_touch_mode(touch.enabled)
	hud.style_pressed.connect(cycle_style)
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	set_style(cfg.get_value("display", "style", "hd2d"), false)
	WorldState.toast.connect(hud.toast)
	WorldState.world_event.connect(_on_world_event)
	WorldState.resonance_changed.connect(_on_resonance_changed)
	hud.new_game_pressed.connect(start_new_game)
	hud.continue_pressed.connect(continue_game)
	hud.trail_pressed.connect(start_trail_test)
	_register_interactables()
	_on_resonance_changed(WorldState.resonance, WorldState.tier())
	hud.show_title(WorldState.has_save())
	_snap_camera()
	var args := OS.get_cmdline_user_args()
	for spec in [["--smoke-test", "res://tests/smoke_test.gd"], ["--screenshots", "res://tests/screenshots.gd"], ["--quickshot", "res://tests/quickshot.gd"]]:
		if spec[0] in args:
			var test = load(spec[1]).new()
			add_child(test)
			test.run(self)


# --- World building ---------------------------------------------------------------

## Painterly post-process between the 3D world and the HUD. F2 toggles it.
var post: ColorRect


func _build_post() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	post = ColorRect.new()
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post.anchor_right = 1.0
	post.anchor_bottom = 1.0
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://assets/shaders/painterly.gdshader")
	post.material = sm
	layer.add_child(post)


## HD-2D presentation: the 3D world renders into a small SubViewport that
## shares this scene's World3D, and is shown full-screen as crisp pixels by
## hd2d.gdshader (tilt-shift, bloom, grade). The main viewport stops drawing
## 3D itself, so the expensive full-resolution pass disappears.
var style := "hd2d"
var pix_vp: SubViewport
var pix_cam: Camera3D
var pix_layer: CanvasLayer


func _build_hd2d() -> void:
	pix_vp = SubViewport.new()
	pix_vp.world_3d = get_viewport().find_world_3d()
	pix_vp.msaa_3d = Viewport.MSAA_DISABLED
	pix_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(pix_vp)
	pix_cam = Camera3D.new()
	pix_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	pix_vp.add_child(pix_cam)
	pix_cam.current = true
	pix_layer = CanvasLayer.new()
	pix_layer.layer = -10
	add_child(pix_layer)
	var rect := TextureRect.new()
	rect.texture = pix_vp.get_texture()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.anchor_right = 1.0
	rect.anchor_bottom = 1.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://assets/shaders/hd2d.gdshader")
	rect.material = sm
	pix_layer.add_child(rect)
	get_viewport().size_changed.connect(_resize_hd2d)
	_resize_hd2d()


func _resize_hd2d() -> void:
	var vs := get_viewport().get_visible_rect().size
	var aspect := vs.x / maxf(vs.y, 1.0)
	pix_vp.size = Vector2i(int(round(HD2D_HEIGHT * aspect)), HD2D_HEIGHT)


func set_style(s: String, announce := true) -> void:
	if not s in STYLES:
		s = "hd2d"
	style = s
	var pixel := s == "hd2d"
	get_viewport().disable_3d = pixel
	pix_layer.visible = pixel
	pix_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if pixel else SubViewport.UPDATE_DISABLED
	post.visible = s == "painterly" and not touch.is_mobile()
	_apply_fade(pixel)
	preload("res://scripts/character_model.gd").sprite_mode = pixel
	for cm in get_tree().get_nodes_in_group("character_model"):
		cm.set_sprite_look(pixel)
	get_viewport().scaling_3d_scale = 0.8 if touch.is_mobile() and not pixel else 1.0
	if not hud.is_title_visible():
		camera.fov = HD2D_FOV if pixel else 55.0
	hud.set_style_name(STYLE_NAMES[s])
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("display", "style", s)
	cfg.save(SETTINGS_PATH)
	if announce:
		hud.toast("Visual style: " + STYLE_NAMES[s])


## Like a diorama: scenery between the high camera and the Keeper (the gate's
## arch, the trees along the South Road) is hidden while the camera is past it.
var _cutaway_hidden := false


func _update_cutaway() -> void:
	var hide: bool = style == "hd2d" and not hud.is_title_visible() and act1.region == "village" and camera.global_position.z > south_gate.z + 1.6 \
		and player.global_position.z < camera.global_position.z - 2.0 \
		and not (dialogue.active and dialogue.current_conversation == "south_gate")
	if hide == _cutaway_hidden:
		return
	_cutaway_hidden = hide
	for n in get_tree().get_nodes_in_group("cutaway"):
		n.visible = not hide


## HD-2D see-through: scenery close to the high camera (so between it and the
## Keeper) dissolves into a pixel dither instead of blocking the view.
## Built once, from duplicated materials; swapped in only for HD-2D.
const FADE_NEAR := 11.5  # fully dissolved closer than this to the camera (m)
const FADE_FAR := 14.5   # fully solid beyond this
var _fade_slots: Array = []   # [GeometryInstance3D, surface (-1 = override), original, faded, occluder-faded]
var _fade_built := false
var _fade_owner_slots := {}   # top-level world node -> slot indices
var _occluders := {}          # top-level node -> seconds left to stay dissolved
var _occl_mats: Array[BaseMaterial3D] = []


## Top-level child of main that contains `n` (a house, a prop, a tree).
func _owner_of(n: Node) -> Node:
	while n != null and n.get_parent() != self:
		n = n.get_parent()
	return n


func _build_fade() -> void:
	_fade_built = true
	var skip: Array = [player, rowan, tilde, fox]
	var cache := {}
	var ocache := {}
	for n in find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if gi is Label3D or gi is CPUParticles3D or gi is GPUParticles3D:
			continue
		var excluded := false
		for root in skip:
			if root != null and (root == gi or root.is_ancestor_of(gi)):
				excluded = true
				break
		if excluded or not gi.visible or gi.get_meta("no_fade", false):
			continue
		var aabb := gi.get_aabb()
		var size: Vector3 = (gi.global_transform.basis * aabb.size).abs()
		if gi is MultiMeshInstance3D:
			size = aabb.size
		if size.y < 0.3 and maxf(size.x, size.z) > 1.2:
			continue  # ground, road tiles, leaf litter: never fade the floor
		if gi.material_override != null or gi is MultiMeshInstance3D:
			var src: Material = gi.material_override
			if src == null and gi is MultiMeshInstance3D:
				var mm: MultiMesh = (gi as MultiMeshInstance3D).multimesh
				if mm and mm.mesh and mm.mesh.get_surface_count() == 1:
					src = mm.mesh.surface_get_material(0)
			var f := _faded(src, cache)
			if f:
				_add_slot([gi, -1, gi.material_override, f, _faded(src, ocache, true)])
			continue
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
			var mi := gi as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				var src := mi.get_active_material(i)
				var f := _faded(src, cache)
				if f:
					_add_slot([mi, i, mi.get_surface_override_material(i), f, _faded(src, ocache, true)])


func _add_slot(slot: Array) -> void:
	var owner_node := _owner_of(slot[0])
	if not _fade_owner_slots.has(owner_node):
		_fade_owner_slots[owner_node] = []
	_fade_owner_slots[owner_node].append(_fade_slots.size())
	_fade_slots.append(slot)


## `occluder` materials dissolve everything nearer the camera than the Keeper;
## their distances are updated every frame.
func _faded(src: Material, cache: Dictionary, occluder := false) -> Material:
	if not src is BaseMaterial3D:
		return null
	if cache.has(src):
		return cache[src]
	var f: BaseMaterial3D = src.duplicate()
	f.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	f.distance_fade_min_distance = FADE_NEAR
	f.distance_fade_max_distance = FADE_FAR
	cache[src] = f
	if occluder:
		_occl_mats.append(f)
	return f


func _set_slot(i: int, which: int) -> void:
	var slot: Array = _fade_slots[i]
	var gi: GeometryInstance3D = slot[0]
	if not is_instance_valid(gi):
		return
	var m: Material = slot[which]
	if slot[1] < 0:
		gi.material_override = m
	else:
		(gi as MeshInstance3D).set_surface_override_material(slot[1], m)


## Rays from the camera to the Keeper: whatever they hit dissolves while it's in the way.
func _update_occluders(delta: float) -> void:
	if style != "hd2d" or not _fade_built or hud.is_title_visible():
		return
	var d := pix_cam.global_position.distance_to(player.global_position + Vector3(0, 1.0, 0))
	for m in _occl_mats:
		m.distance_fade_min_distance = d - 1.3
		m.distance_fade_max_distance = d - 0.5
	var space := get_world_3d().direct_space_state
	var from := pix_cam.global_position
	var right := pix_cam.global_transform.basis.x
	var hit_now := {}
	for off in [Vector3(0, 0.3, 0), Vector3(0, 1.1, 0), Vector3(0, 1.8, 0), right * 0.6 + Vector3(0, 1.0, 0), right * -0.6 + Vector3(0, 1.0, 0)]:
		var q := PhysicsRayQueryParameters3D.create(from, player.global_position + off)
		q.exclude = [player.get_rid()]
		for _k in 4:  # see through several layers (a house and the crate behind it)
			var r := space.intersect_ray(q)
			if r.is_empty():
				break
			var o := _owner_of(r.collider)
			if o and _fade_owner_slots.has(o):
				hit_now[o] = true
			q.exclude = q.exclude + [r.rid]
	for o in hit_now:
		if not _occluders.has(o):
			for i in _fade_owner_slots[o]:
				_set_slot(i, 4)
		_occluders[o] = 0.35
	for o in _occluders.keys():
		if hit_now.has(o):
			continue
		_occluders[o] -= delta
		if _occluders[o] <= 0.0:
			_occluders.erase(o)
			for i in _fade_owner_slots[o]:
				_set_slot(i, 3)


func _apply_fade(on: bool) -> void:
	if on and not _fade_built:
		_build_fade()
	_occluders.clear()
	for i in _fade_slots.size():
		_set_slot(i, 3 if on else 2)


## Mood per region: Mossreach is dim and green under the canopy.
var _mood_default := {}


func set_region_mood(r: String) -> void:
	var we: WorldEnvironment = find_children("*", "WorldEnvironment", true, false)[0]
	var env := we.environment
	if _mood_default.is_empty():
		_mood_default = {"fog": env.fog_light_color, "density": env.fog_density, "ambient": env.ambient_light_color,
			"ambient_e": env.ambient_light_energy, "sun": sun.light_energy, "sun_c": sun.light_color}
	if r == "mossreach":
		env.fog_light_color = Color(0.2, 0.3, 0.26)
		env.fog_density = 0.016
		env.ambient_light_color = Color(0.32, 0.42, 0.4)
		env.ambient_light_energy = 0.55
		sun.light_energy = 0.6
		sun.light_color = Color(0.95, 0.8, 0.6)
	else:
		env.fog_light_color = _mood_default["fog"]
		env.fog_density = _mood_default["density"]
		env.ambient_light_color = _mood_default["ambient"]
		env.ambient_light_energy = _mood_default["ambient_e"]
		sun.light_energy = _mood_default["sun"]
		sun.light_color = _mood_default["sun_c"]


func cycle_style() -> void:
	set_style(STYLES[(STYLES.find(style) + 1) % STYLES.size()])


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F2:
		cycle_style()


func _npc(model: Node3D, pos: Vector3, npc_name: String, facing: float) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.position = pos
	n.rotation.y = facing
	n.add_child(model)
	model.play("idle")
	var label := Label3D.new()
	label.text = npc_name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 40
	label.pixel_size = 0.006
	label.outline_size = 8
	label.modulate = Color(1.0, 0.86, 0.6)
	label.position.y = 2.3
	n.add_child(label)
	n.set_meta("model", model)
	return n


func _gate_marker() -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.global_position = Vector3(0, 0, south_gate.z + 0.2)
	return n


func _register_interactables() -> void:
	interactables = [
		{"node": rowan, "radius": 2.8, "prompt": "Talk to Elder Rowan",
			"when": func(): return stage == "arrive", "do": func(): dialogue.start("rowan_intro")},
		{"node": fox, "radius": 2.4, "prompt": "Approach the shade-fox",
			"when": func(): return stage == "fox", "do": func(): dialogue.start("fox_choice")},
		{"node": bedroll, "radius": 2.2, "prompt": "Go home and sleep (saves the game)",
			"when": func(): return stage in ["sleep", "act1"], "do": func(): sleep()},
		{"node": _gate_marker(), "radius": 3.2, "prompt": "Look at the South Road",
			"when": func(): return act1.region == "village",
			"do": func(): dialogue.start("south_gate_act1" if stage == "act1" else "south_gate")},
		{"node": tilde, "radius": 2.8, "prompt": "Talk to Old Tilde",
			"when": func(): return stage == "act1", "do": func(): dialogue.start("tilde_day2")},
	]
	interactables.append_array(act1.interactables())
	interactables.append_array(trail.interactables())


# --- Game flow ----------------------------------------------------------------------

func _go_fullscreen_on_touch() -> void:
	# Phones: use the whole screen once the player taps to start.
	if touch.enabled and OS.has_feature("web"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func start_new_game() -> void:
	_go_fullscreen_on_touch()
	WorldState.reset()
	hud.hide_title()
	hud.set_day(WorldState.day)
	player.global_position = SPAWN_ROAD
	_set_stage("arrive")
	hud.toast("Welcome to Emberhollow.")


## Title-screen shortcut to the side-scroller test level.
func start_trail_test() -> void:
	_go_fullscreen_on_touch()
	if not WorldState.load_game():
		WorldState.reset()
		WorldState.set_flag("rowan_passed")
		WorldState.apply_all(["flag wisp_form ember", "memory tilde sheltered_fox 2"])
		WorldState.day = 2
	hud.hide_title()
	_restore_act1()
	trail.travel_to_trail()


func continue_game() -> void:
	_go_fullscreen_on_touch()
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
	act1.apply_gear()
	_set_stage("act1")


func _set_stage(s: String) -> void:
	_set_stage_text(s)
	_touch_hint()


func _set_stage_text(s: String) -> void:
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
			hud.set_objective("Go home to the Keeper's Cottage, west of the Hearth, and sleep. Sleeping saves your game.")
		"act1":
			hud.set_objective(act1.objective_text())


const TOUCH_HINTS := {
	"arrive": "Drag anywhere on the left to walk. Tap Talk next to Elder Rowan.",
	"defend": "Attack to strike (tap again to chain). Heavy breaks a shade's guard.\nParry the moment a shade glows orange. Dodge to dash.\nA staggered shade glows blue: tap Spare or Consume.",
	"fox": "Follow the whimpering north, past the training dummies.",
	"sleep": "Walk to the Keeper's Cottage door, west of the Hearth, and tap Sleep.",
	"act1": "Walk to the south gate and tap Talk to set out. Your sword gets stronger at Bram's smithy.",
}


func _touch_hint() -> void:
	if touch and touch.enabled:
		hud.set_hint(TOUCH_HINTS.get(stage, ""))


func _on_world_event(id: String) -> void:
	match id:
		"rowan_passes":
			_rowan_passes()
		"fox_chosen":
			fox.become_wisp(str(WorldState.get_flag("wisp_form", "ember")), player)
			_set_stage("sleep")
		"travel_trail":
			if dialogue.active:
				await dialogue.finished
			trail.travel_to_trail()
		_:
			act1.on_event(id)


func _rowan_passes() -> void:
	if dialogue.active:
		await dialogue.finished
	busy = true
	# Rowan lies down by the Hearth; his ember goes out.
	var model = rowan.get_meta("model")
	model.play("lie", 1.6, 0.3, true)
	var ember: Node3D = model.get_meta("ember")
	var tw := create_tween()
	tw.tween_property(self, "hearth_base", 0.25, 1.6)
	tw.parallel().tween_property(ember, "scale", Vector3.ONE * 0.01, 1.6)
	await tw.finished
	await get_tree().create_timer(0.8).timeout
	var fade := create_tween()
	fade.tween_property(rowan, "scale", Vector3.ONE * 0.01, 0.6)
	await fade.finished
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


func spawn_shade(pos: Vector3, variant := "shade"):
	var s = ShadeScript.new()
	s.variant = variant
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
	Sfx.play("door")
	await hud.fade_out()
	var letters: Array = WorldState.advance_day()
	WorldState.set_flag("outed_today", false)
	player.respawn(bedroll.global_position + Vector3(1.4, 0, 0))  # step back out of the front door
	if fox.mode == "follow":
		fox.global_position = player.global_position + Vector3(1.1, 0, 1.0)
	tilde.visible = true
	hud.set_day(WorldState.day)
	_set_stage("act1")
	act1.apply_gear()
	var saved: bool = WorldState.save_game()
	await hud.fade_in()
	if first_night:
		await hud.show_title_card("EMBERHOLLOW", "Act 1  -  Kindling")
	hud.toast("Game saved." if saved else "Could not save the game.")
	await hud.show_letters(letters, WorldState.day)
	busy = false


func _on_player_died() -> void:
	if act1.region == "trail":
		trail.on_player_died()
		return
	if act1.region != "village":
		act1.on_player_died()
		return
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
	var c := Color(1.0, 0.82, 0.6)
	if value >= 30:
		c = Color(1.0, 0.68, 0.32)
	elif value <= -30:
		c = Color(0.62, 0.38, 1.0)
	for l in lanterns:
		l.light_color = c
	for core in lantern_cores:
		var m: StandardMaterial3D = core.material_override
		m.albedo_color = c
		m.emission = c
	var dark := value <= -30
	var flame := Color(0.7, 0.35, 1.0) if dark else Color(1, 0.45, 0.12)
	hearth_mat.emission = flame
	hearth_light.light_color = flame.lightened(0.2)
	if hearth_fire:
		hearth_fire.color_ramp = World.fire_ramp(dark)


# --- Per-frame --------------------------------------------------------------------

## The camera follows in step with physics (with physics interpolation on),
## so it never stutters against the Keeper's movement.
func _physics_process(delta: float) -> void:
	_update_camera(delta)


func _process(delta: float) -> void:
	_time += delta
	if style == "hd2d":
		pix_cam.global_transform = camera.get_global_transform_interpolated()
		pix_cam.fov = camera.fov
	_update_cutaway()
	_update_occluders(delta)
	# A slow, gentle flicker: fast flicker made shadows and the painterly filter shimmer.
	hearth_light.light_energy = hearth_base * (0.95 + 0.035 * sin(_time * 2.3) + 0.015 * sin(_time * 5.1))
	hearth_flame.scale = Vector3.ONE * (0.9 + 0.1 * hearth_base + 0.02 * sin(_time * 3.0))
	hud.update_stats(player)
	var locked: bool = hud.is_title_visible() or dialogue.active or console.open or busy or hud.letters_open()
	player.input_locked = locked
	if locked:
		hud.set_prompt("")
		touch.set_context("", false)
		return
	_handle_prompts()
	if stage == "act1" and act1.region == "village":
		_tick_training(delta)


func _handle_prompts() -> void:
	var shade = _nearest_staggered(2.8)
	if shade:
		hud.set_prompt("[E] Spare  (+Light)        [Q] Consume  (+Dark, heals)")
		touch.set_context("", true)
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
		touch.set_context("[E] " + str(best["prompt"]), false)
		if Input.is_action_just_pressed("interact"):
			best["do"].call()
	else:
		hud.set_prompt("")
		touch.set_context("", false)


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
	if hud.is_title_visible():
		# Title screen: a slow orbit around the Hearth at dusk.
		var a := _time * 0.06
		camera.global_position = Vector3(sin(a) * 17.0, 7.5, cos(a) * 17.0)
		camera.look_at(Vector3(0, 1.5, 0), Vector3.UP)
		petals.global_position = Vector3(0, 6, 0)
		return
	# "Look at the South Road": a cinematic view through the gate and down the road.
	if dialogue.active and dialogue.current_conversation == "south_gate":
		var view_pos := Vector3(1.4, 3.6, south_gate.z - 7.5)
		camera.global_position = camera.global_position.lerp(view_pos, minf(1.0, 3.0 * delta))
		var look_to := camera.global_transform.looking_at(Vector3(0, 1.2, south_gate.z + 12.0), Vector3.UP)
		camera.global_transform = camera.global_transform.interpolate_with(look_to, minf(1.0, 3.0 * delta))
		return
	if act1 and act1.region == "trail":
		trail.update_camera(camera, delta, style == "hd2d")
		return
	# Near the south gate the camera rises and never passes the gate, so the
	# gate can't come between it and the Keeper.
	var in_village: bool = act1 == null or act1.region == "village"
	var g := smoothstep(13.5, 19.5, player.global_position.z) if in_village else 0.0
	var hd := style == "hd2d"
	camera.fov = lerpf(camera.fov, HD2D_FOV if hd else 55.0, minf(1.0, 4.0 * delta))
	var base_off: Vector3 = HD2D_CAMERA_OFFSET if hd else CAMERA_OFFSET
	var base_look: Vector3 = HD2D_CAMERA_LOOK if hd else CAMERA_LOOK
	# HD-2D rises over the gate instead (it has no collision to fight).
	var offset: Vector3 = base_off.lerp(Vector3(0, 10.5, 13.0) if hd else GATE_CAMERA_OFFSET, g)
	var look: Vector3 = base_look.lerp(Vector3(0, 0.8, -3.0) if hd else GATE_CAMERA_LOOK, g)
	var head: Vector3 = player.global_position + Vector3(0, 1.6, 0)
	var want: Vector3 = player.global_position + offset
	if not hd and in_village:
		want.z = minf(want.z, south_gate.z - 0.9)
	# The high HD-2D camera looks over the rooftops, so it doesn't dodge walls.
	var goal: Vector3 = want if hd else _camera_clear(head, want)
	if goal.distance_to(head) < camera.global_position.distance_to(head) - 0.05:
		camera.global_position = goal  # pull in at once when something is in the way
	else:
		camera.global_position = camera.global_position.lerp(goal, minf(1.0, 6.0 * delta))
	var face := camera.global_transform.looking_at(player.global_position + look, Vector3.UP)
	camera.global_transform = camera.global_transform.interpolate_with(face, minf(1.0, 10.0 * delta))
	petals.global_position = player.global_position + Vector3(0, 5.5, -3)


## Camera collision: if a wall, gate or tree is between the Keeper and the
## camera, put the camera just in front of it instead of inside it.
func _camera_clear(from: Vector3, to: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	for e in get_tree().get_nodes_in_group("enemy"):
		q.exclude.append(e.get_rid())
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return to
	return hit["position"] + (from - to).normalized() * 0.35


func _snap_camera() -> void:
	var hd := style == "hd2d"
	camera.fov = HD2D_FOV if hd else 55.0
	camera.global_position = player.global_position + (HD2D_CAMERA_OFFSET if hd else CAMERA_OFFSET)
	camera.look_at(player.global_position + (HD2D_CAMERA_LOOK if hd else CAMERA_LOOK), Vector3.UP)
	petals.global_position = player.global_position + Vector3(0, 5.5, -3)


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
