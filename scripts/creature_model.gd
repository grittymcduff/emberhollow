extends Node3D
## A shade-touched creature from Quaternius' Ultimate Monsters pack (CC0).
## Offers the same small API the shade code uses on CharacterModel:
##   play(role, duration, blend, from_end), set_sprite_look(on), and a
##   "shade_material" meta whose glow_color / glow_energy / fade parameters
##   drive a violet rim glow (orange when winding up, blue when staggered).

const STEP_FPS := 12.0

## Creature kinds: model file, scale, hover height, role -> clip.
const KINDS := {
	"mossnub": {"file": "Mushnub", "scale": 0.28,
		"clips": {"idle": "Idle", "walk": "Walk", "scratch": "Bite_Front", "hit": "HitRecieve", "stagger": "No", "lie": "Death"}},
	"mossnub_elder": {"file": "Mushnub_Evolved", "scale": 0.36,
		"clips": {"idle": "Idle", "walk": "Walk", "scratch": "Bite_Front", "hit": "HitRecieve", "stagger": "No", "lie": "Death"}},
	"thornslime": {"file": "GreenSpikyBlob", "scale": 0.32,
		"clips": {"idle": "Idle", "walk": "Walk", "scratch": "Bite_Front", "hit": "HitRecieve", "stagger": "No", "lie": "Death"}},
	"wisp": {"file": "Ghost", "scale": 0.42, "hover": 0.55,
		"clips": {"idle": "Flying_Idle", "walk": "Fast_Flying", "scratch": "Headbutt", "hit": "HitReact", "stagger": "No", "lie": "Death"}},
}

var kind := ""
var anim: AnimationPlayer
var clips: Dictionary = {}
var current := ""
var _glow: ShaderMaterial
var _meshes: Array[MeshInstance3D] = []
var _sprite_on := false
var _sprite_slots: Array = []
var _step_acc := 0.0
var _base_scale := 1.0
var _hover := 0.0
var _t := 0.0


func setup(k: String) -> void:
	kind = k
	var spec: Dictionary = KINDS[k]
	var scene: Node3D = load("res://assets/monsters/%s.gltf" % spec["file"]).instantiate()
	scene.name = "Creature"
	add_child(scene)
	_base_scale = float(spec["scale"])
	scale = Vector3.ONE * _base_scale
	_hover = float(spec.get("hover", 0.0))
	clips = spec["clips"]
	anim = scene.find_child("AnimationPlayer", true, false)
	_glow = ShaderMaterial.new()
	_glow.shader = preload("res://assets/shaders/creature_glow.gdshader")
	for m in scene.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(m)
		m.material_overlay = _glow
	set_meta("shade_material", _glow)


func _ready() -> void:
	add_to_group("character_model")
	if preload("res://scripts/character_model.gd").sprite_mode:
		set_sprite_look(true)


func _process(delta: float) -> void:
	_t += delta
	# Fade (death / spared) shrinks the creature away; flyers bob.
	var fade: float = _glow.get_shader_parameter("fade") if _glow.get_shader_parameter("fade") != null else 1.0
	scale = Vector3.ONE * _base_scale * lerpf(0.05, 1.0, fade)
	position.y = _hover + (sin(_t * 2.4) * 0.12 if _hover > 0.0 else 0.0)
	if _sprite_on and anim:
		_step_acc += delta
		if _step_acc >= 1.0 / STEP_FPS:
			anim.advance(_step_acc)
			_step_acc = 0.0


func play(role: String, duration := -1.0, blend := -1.0, from_end := false) -> void:
	if anim == null:
		return
	var clip: String = clips.get(role, role)
	if not anim.has_animation(clip):
		return
	var a := anim.get_animation(clip)
	if role in ["idle", "walk"]:
		a.loop_mode = Animation.LOOP_LINEAR
	var speed := 1.0
	if duration > 0.0:
		speed = a.length / duration
	if current == role and anim.is_playing() and duration < 0.0:
		return
	current = role
	anim.speed_scale = speed
	# Death clips play forwards: "lie" with from_end is the shades' way of collapsing.
	anim.play(clip, maxf(blend, 0.1))
	if duration > 0.0 or a.loop_mode == Animation.LOOP_NONE:
		anim.seek(0.0, true)


func meshes() -> Array[MeshInstance3D]:
	return _meshes


## HD-2D sprite look: toon shading, a dark outline and 12 fps stepped animation.
func set_sprite_look(on: bool) -> void:
	if anim == null or on == _sprite_on:
		return
	_sprite_on = on
	if _sprite_slots.is_empty():
		var outline: StandardMaterial3D = preload("res://scripts/character_model.gd")._outline().duplicate()
		outline.grow_amount = 0.022 / _base_scale  # grow is in model space
		for m in _meshes:
			for i in m.mesh.get_surface_count():
				var src := m.get_active_material(i) as BaseMaterial3D
				if src == null:
					continue
				var t: BaseMaterial3D = src.duplicate()
				t.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
				t.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				t.next_pass = outline
				_sprite_slots.append([m, i, m.get_surface_override_material(i), t])
	for slot in _sprite_slots:
		(slot[0] as MeshInstance3D).set_surface_override_material(slot[1], slot[3] if on else slot[2])
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if on \
		else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
