extends Node3D
## An animated character assembled from the Quaternius kits: a base body,
## outfit pieces and hair, all skinned to one 65-bone skeleton, driven by the
## Universal Animation Library 2. Every part shares the same rig, so pieces are
## simply moved under the base Skeleton3D.
##
## Use:  var m = CharacterModel.new(); m.setup({...}); add_child(m); m.play("idle")

const ANIM_LIB_PATH := "res://assets/anim/UAL2_Standard.glb"
## Walk/jog/sprint/idle etc. from Universal Animation Library 1, converted from
## its Unreal FBX (same 65-bone rig) — see tools note in assets/CREDITS.md.
const LOCOMOTION_LIB_PATH := "res://assets/anim/UAL1_Locomotion.res"
const ARM_WORDS := ["clavicle", "upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb"]

## Role clips -> library clips, with a playback speed. Characters override any of these.
const DEFAULT_CLIPS := {
	"idle": ["Idle_Shield", 1.0],
	"walk": ["UAL_Walk", 1.0],
	"run": ["UAL_Jog", 1.0],
	"air": ["UAL_JumpLoop", 1.0],
}

static var _library: AnimationLibrary
## HD-2D "sprite look": outline, flat shading and stepped animation. Set by
## main.set_style(); models created later (shades) pick it up in _ready().
static var sprite_mode := false
const STEP_FPS := 12.0
const OUTLINE_GROW := 0.022  # about one world pixel at the HD-2D camera distance
static var _outline_mat: StandardMaterial3D
var _sprite_on := false
var _sprite_slots: Array = []  # [MeshInstance3D, surface, original override, sprite material]
var _step_acc := 0.0

var skeleton: Skeleton3D
var anim: AnimationPlayer
var clips: Dictionary = DEFAULT_CLIPS.duplicate()
var current := ""
var _meshes: Array[MeshInstance3D] = []


static func shared_library() -> AnimationLibrary:
	if _library == null:
		var src: Node = load(ANIM_LIB_PATH).instantiate()
		var ap: AnimationPlayer = src.find_child("AnimationPlayer", true, false)
		_library = ap.get_animation_library("").duplicate(true)
		_library.add_animation("Walk", _make_walk(_library))
		var loco: AnimationLibrary = load(LOCOMOTION_LIB_PATH)
		for n in loco.get_animation_list():
			_library.add_animation(n, loco.get_animation(n))
		src.free()
	return _library


## The library's only plain walk carries a box. Keep its legs and torso,
## and give it relaxed arms taken from the "Yes" pose.
static func _make_walk(lib: AnimationLibrary) -> Animation:
	var src: Animation = lib.get_animation("Walk_Carry")
	var arms_from: Animation = lib.get_animation("Yes")
	var out: Animation = src.duplicate(true)
	out.loop_mode = Animation.LOOP_LINEAR
	for i in range(out.get_track_count() - 1, -1, -1):
		var path := str(out.track_get_path(i))
		var bone := path.get_slice(":", 1)
		var is_arm := false
		for w in ARM_WORDS:
			if bone.contains(w):
				is_arm = true
				break
		if not is_arm or out.track_get_type(i) != Animation.TYPE_ROTATION_3D:
			continue
		var donor := arms_from.find_track(NodePath(path), Animation.TYPE_ROTATION_3D)
		if donor == -1:
			continue
		var q: Quaternion = arms_from.rotation_track_interpolate(donor, 0.2)
		for k in range(out.track_get_key_count(i) - 1, -1, -1):
			out.track_remove_key(i, k)
		out.rotation_track_insert_key(i, 0.0, q)
	return out


## spec keys: body ("male"/"female"), outfit (file name in assets/outfits),
## hair (array of file names in assets/hair), hide (mesh names to hide),
## materials ({mesh_name_contains: Material}), tint ({mesh_name_contains: Color}),
## override (Material applied to every mesh), clips ({role: [clip, speed]}), scale.
func setup(spec: Dictionary) -> void:
	var body := "Superhero_Female_FullBody" if spec.get("body", "male") == "female" else "Superhero_Male_FullBody"
	var base: Node3D = load("res://assets/characters/%s.gltf" % body).instantiate()
	base.name = "Rig"
	add_child(base)
	skeleton = base.find_child("Skeleton3D", true, false)
	var parts: Array = []
	if spec.has("outfit"):
		parts.append("res://assets/outfits/%s.gltf" % spec["outfit"])
	for h in spec.get("hair", []):
		parts.append("res://assets/hair/%s.gltf" % h)
	for p in parts:
		var inst: Node = load(p).instantiate()
		var src_skel: Skeleton3D = inst.find_child("Skeleton3D", true, false)
		for child in src_skel.get_children():
			if child is MeshInstance3D:
				src_skel.remove_child(child)
				skeleton.add_child(child)
				child.skeleton = NodePath("..")
		inst.free()
	for m in skeleton.get_children():
		if m is MeshInstance3D:
			_meshes.append(m)
	var hide: Array = spec.get("hide", [])
	for m in _meshes:
		for h in hide:
			if m.name.contains(h):
				m.visible = false
	var tints: Dictionary = spec.get("tint", {})
	var mats: Dictionary = spec.get("materials", {})
	for m in _meshes:
		for key in tints:
			if m.name.contains(key):
				_tint_mesh(m, tints[key])
		for key in mats:
			if m.name.contains(key):
				m.material_override = mats[key]
	if spec.get("head_only", spec.has("outfit")):
		for m in _meshes:
			if m.name.to_lower().begins_with("superhero"):
				_make_head_only(m, spec.get("skin", Color.WHITE))
	if spec.has("override"):
		for m in _meshes:
			m.material_override = spec["override"]
	scale = Vector3.ONE * float(spec.get("scale", 1.0))
	anim = AnimationPlayer.new()
	anim.name = "Anim"
	add_child(anim)
	anim.root_node = NodePath("../Rig")
	anim.add_animation_library("", shared_library())
	anim.playback_default_blend_time = 0.15
	var extra: Dictionary = spec.get("clips", {})
	for k in extra:
		clips[k] = extra[k]


func _make_head_only(m: MeshInstance3D, skin: Color) -> void:
	var src := m.get_active_material(0) as StandardMaterial3D
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://assets/shaders/head_only.gdshader")
	if src:
		sm.set_shader_parameter("albedo_tex", src.albedo_texture)
		sm.set_shader_parameter("normal_tex", src.normal_texture)
	sm.set_shader_parameter("tint", skin)
	m.material_override = sm


func _tint_mesh(m: MeshInstance3D, color: Color) -> void:
	for s in m.get_surface_override_material_count():
		var mat := m.get_active_material(s)
		if mat is StandardMaterial3D:
			var copy: StandardMaterial3D = mat.duplicate()
			copy.albedo_color = color
			m.set_surface_override_material(s, copy)


func _ready() -> void:
	add_to_group("character_model")
	if sprite_mode:
		set_sprite_look(true)


func _process(delta: float) -> void:
	if not _sprite_on or anim == null:
		return
	_step_acc += delta
	if _step_acc >= 1.0 / STEP_FPS:
		anim.advance(_step_acc)
		_step_acc = 0.0


static func _outline() -> StandardMaterial3D:
	if _outline_mat == null:
		_outline_mat = StandardMaterial3D.new()
		_outline_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_outline_mat.cull_mode = BaseMaterial3D.CULL_FRONT
		_outline_mat.grow = true
		_outline_mat.grow_amount = OUTLINE_GROW
		_outline_mat.albedo_color = Color(0.09, 0.05, 0.06)
	return _outline_mat


## Sprite look: toon-shaded copies of each material with a dark inverted-hull
## outline pass, and the AnimationPlayer advanced in 12 fps steps.
func set_sprite_look(on: bool) -> void:
	if anim == null or on == _sprite_on:
		return
	_sprite_on = on
	if _sprite_slots.is_empty():
		for m in _meshes:
			if m.material_override != null or m.mesh == null:
				continue  # shader-driven meshes (shades, head-only bodies) keep their look
			for i in m.mesh.get_surface_count():
				var src := m.get_active_material(i) as BaseMaterial3D
				if src == null:
					continue
				var t: BaseMaterial3D = src.duplicate()
				t.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
				t.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				t.next_pass = _outline()
				_sprite_slots.append([m, i, m.get_surface_override_material(i), t])
	for slot in _sprite_slots:
		(slot[0] as MeshInstance3D).set_surface_override_material(slot[1], slot[3] if on else slot[2])
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if on \
		else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	_step_acc = 0.0


func meshes() -> Array[MeshInstance3D]:
	return _meshes


## Plays a role ("idle", "light1", ...) or a raw clip name. `duration`
## stretches or squeezes the clip to fit gameplay timing.
func play(role: String, duration := -1.0, blend := -1.0, from_end := false) -> void:
	var entry: Array = clips.get(role, [role, 1.0])
	var clip: String = entry[0]
	if not anim.has_animation(clip):
		return
	var speed: float = entry[1]
	if duration > 0.0:
		speed = anim.get_animation(clip).length / duration
	if current == role and anim.is_playing() and not from_end and duration < 0.0:
		anim.speed_scale = speed
		return
	current = role
	anim.speed_scale = speed
	if from_end:
		anim.play_backwards(clip, blend)
	else:
		anim.play(clip, blend)
		if duration > 0.0 or anim.get_animation(clip).loop_mode == Animation.LOOP_NONE:
			anim.seek(0.0, true)


func clip_length(role: String) -> float:
	var entry: Array = clips.get(role, [role, 1.0])
	return anim.get_animation(entry[0]).length if anim.has_animation(entry[0]) else 0.0
