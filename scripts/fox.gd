extends Node3D
## The shade-fox cub. After the prologue choice it becomes Wisp:
## an ember-fox (sheltered: glowing amber) or a shadow-fox (drained: smoke and crimson).
## Built from simple shapes with the spirit shader, so it reads as a creature of light or smoke.

const FORMS := {
	"wounded": {"body": Color(0.16, 0.15, 0.2), "rim": Color(0.55, 0.55, 0.75), "glow": Color(0.3, 0.3, 0.45), "energy": 0.2, "light": Color(0.6, 0.6, 0.8), "light_energy": 0.25},
	"ember": {"body": Color(0.55, 0.2, 0.04), "rim": Color(1.0, 0.7, 0.25), "glow": Color(1.0, 0.45, 0.1), "energy": 0.9, "light": Color(1.0, 0.65, 0.3), "light_energy": 1.4},
	"shadow": {"body": Color(0.05, 0.02, 0.04), "rim": Color(0.8, 0.12, 0.3), "glow": Color(0.35, 0.05, 0.25), "energy": 0.5, "light": Color(0.7, 0.25, 0.6), "light_energy": 0.9},
}

var mode := "hidden"  # hidden, wounded, follow
var form := ""
var target: Node3D

var _visual: Node3D
var _mat: ShaderMaterial
var _light: OmniLight3D
var _trail: CPUParticles3D
var _tail: Node3D
var _t := 0.0


func _ready() -> void:
	visible = false
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://assets/shaders/shade.gdshader")
	_visual = Node3D.new()
	add_child(_visual)
	_part(CapsuleMesh.new(), Vector3(0, 0.42, 0), Vector3(90, 0, 0), Vector3(0.62, 0.62, 0.9), 0.2, 0.85)
	_part(SphereMesh.new(), Vector3(0, 0.66, -0.48), Vector3.ZERO, Vector3(0.6, 0.55, 0.62), 0.22, 0.44)
	var snout := CylinderMesh.new()
	snout.top_radius = 0.0
	snout.bottom_radius = 0.1
	snout.height = 0.26
	_part(snout, Vector3(0, 0.62, -0.72), Vector3(-90, 0, 0), Vector3.ONE, 0.0, 0.0)
	for x in [-0.11, 0.11]:
		var ear := PrismMesh.new()
		ear.size = Vector3(0.14, 0.24, 0.06)
		_part(ear, Vector3(x, 0.9, -0.44), Vector3(0, 0, -18.0 * signf(x)), Vector3.ONE, 0.0, 0.0)
	for leg in [Vector3(-0.13, 0.15, -0.25), Vector3(0.13, 0.15, -0.25), Vector3(-0.13, 0.15, 0.25), Vector3(0.13, 0.15, 0.25)]:
		var c := CylinderMesh.new()
		c.top_radius = 0.045
		c.bottom_radius = 0.035
		c.height = 0.32
		_part(c, leg, Vector3.ZERO, Vector3.ONE, 0.0, 0.0)
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.5, 0.42)
	_visual.add_child(_tail)
	var tail_mesh := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.13
	cap.height = 0.7
	tail_mesh.mesh = cap
	tail_mesh.material_override = _mat
	tail_mesh.position = Vector3(0, 0.12, 0.3)
	tail_mesh.rotation_degrees = Vector3(55, 0, 0)
	_tail.add_child(tail_mesh)
	_light = OmniLight3D.new()
	_light.omni_range = 4.0
	_light.position.y = 0.8
	add_child(_light)
	_trail = CPUParticles3D.new()
	_trail.amount = 24
	_trail.lifetime = 1.2
	_trail.gravity = Vector3(0, 0.6, 0)
	_trail.initial_velocity_max = 0.2
	_trail.local_coords = false
	_trail.position = Vector3(0, 0.75, 0.85)
	var dot := SphereMesh.new()
	dot.radius = 0.03
	dot.height = 0.06
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.vertex_color_use_as_albedo = true
	dot.material = dm
	_trail.mesh = dot
	_trail.emitting = false
	_visual.add_child(_trail)
	_apply("wounded")


func _part(mesh: PrimitiveMesh, pos: Vector3, rot: Vector3, s: Vector3, radius: float, height: float) -> void:
	if mesh is CapsuleMesh:
		mesh.radius = radius
		mesh.height = height
	elif mesh is SphereMesh:
		mesh.radius = radius
		mesh.height = height
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = s
	_visual.add_child(mi)


func _apply(name_: String) -> void:
	var f: Dictionary = FORMS[name_]
	_mat.set_shader_parameter("body_color", f["body"])
	_mat.set_shader_parameter("rim_color", f["rim"])
	_mat.set_shader_parameter("glow_color", f["glow"])
	_mat.set_shader_parameter("glow_energy", f["energy"])
	_light.light_color = f["light"]
	_light.light_energy = f["light_energy"]
	var ramp := Gradient.new()
	ramp.set_color(0, Color(f["rim"]).lightened(0.3))
	ramp.set_color(1, Color(f["glow"]) * Color(1, 1, 1, 0))
	_trail.color_ramp = ramp


func show_wounded(pos: Vector3) -> void:
	global_position = pos
	visible = true
	mode = "wounded"
	_visual.rotation.z = 1.35  # lying on its side
	_apply("wounded")


func become_wisp(new_form: String, follow: Node3D) -> void:
	form = new_form
	target = follow
	mode = "follow"
	visible = true
	_visual.rotation.z = 0.0
	_apply("ember" if form == "ember" else "shadow")
	_trail.emitting = true


func _physics_process(delta: float) -> void:
	_t += delta
	if mode == "wounded":
		_visual.position.y = 0.03 * sin(_t * 20.0)  # shivering
	elif mode == "follow" and is_instance_valid(target):
		var goal := target.global_position + Vector3(1.1, 0, 1.0)
		goal.y = 0.0
		var before := global_position
		global_position = global_position.lerp(goal, minf(1.0, 3.0 * delta))
		var moved := global_position - before
		if moved.length() > 0.002:
			_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-moved.x, -moved.z), minf(1.0, 10.0 * delta))
			_visual.position.y = 0.12 * absf(sin(_t * 10.0))
		else:
			_visual.position.y = lerpf(_visual.position.y, 0.05 * sin(_t * 2.0), minf(1.0, 8.0 * delta))
	if _tail:
		_tail.rotation.y = 0.35 * sin(_t * (6.0 if mode == "follow" else 1.5))
