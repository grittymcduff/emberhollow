extends Node3D
## The shade-fox cub. After the prologue choice it becomes Wisp:
## an ember-fox (sheltered, glows amber) or a shadow-fox (drained, glows violet).

const G := preload("res://scripts/greybox.gd")

var mode := "hidden"  # hidden, wounded, follow
var form := ""
var target: Node3D

var _visual: Node3D
var _mat: StandardMaterial3D
var _light: OmniLight3D
var _t := 0.0


func _ready() -> void:
	visible = false
	_visual = Node3D.new()
	add_child(_visual)
	_mat = G.mat(Color(0.45, 0.42, 0.45))
	var body := G.box(Vector3(0.45, 0.35, 0.8), _mat)
	body.position = Vector3(0, 0.35, 0)
	_visual.add_child(body)
	var head := G.box(Vector3(0.38, 0.34, 0.38), _mat)
	head.position = Vector3(0, 0.6, -0.5)
	_visual.add_child(head)
	for x in [-0.12, 0.12]:
		var ear := G.prism(Vector3(0.12, 0.2, 0.1), _mat)
		ear.position = Vector3(x, 0.86, -0.5)
		_visual.add_child(ear)
	var tail := G.box(Vector3(0.16, 0.16, 0.6), _mat)
	tail.position = Vector3(0, 0.5, 0.6)
	tail.rotation.x = 0.6
	_visual.add_child(tail)
	_light = OmniLight3D.new()
	_light.omni_range = 3.5
	_light.light_energy = 0.0
	_light.position.y = 0.8
	add_child(_light)


func show_wounded(pos: Vector3) -> void:
	global_position = pos
	visible = true
	mode = "wounded"
	_visual.rotation.z = 1.35  # lying on its side
	_light.light_color = Color(0.6, 0.6, 0.8)
	_light.light_energy = 0.3


func become_wisp(new_form: String, follow: Node3D) -> void:
	form = new_form
	target = follow
	mode = "follow"
	visible = true
	_visual.rotation.z = 0.0
	if form == "ember":
		_mat.albedo_color = Color(1.0, 0.55, 0.2)
		_mat.emission_enabled = true
		_mat.emission = Color(1.0, 0.45, 0.1)
		_mat.emission_energy_multiplier = 1.2
		_light.light_color = Color(1.0, 0.65, 0.3)
		_light.light_energy = 1.2
	else:
		_mat.albedo_color = Color(0.2, 0.14, 0.32)
		_mat.emission_enabled = true
		_mat.emission = Color(0.5, 0.3, 0.9)
		_mat.emission_energy_multiplier = 0.8
		_light.light_color = Color(0.6, 0.4, 1.0)
		_light.light_energy = 0.9


func _process(delta: float) -> void:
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
			_visual.position.y = lerpf(_visual.position.y, 0.0, minf(1.0, 8.0 * delta))
