extends RefCounted
## Helpers for greybox geometry. Swap these for real art later; gameplay code
## only touches the nodes these return.


static func mat(color: Color, emission := Color(0, 0, 0), energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func _instance(mesh: Mesh, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	return mi


static func box(size: Vector3, material: Material) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _instance(m, material)


static func capsule(radius: float, height: float, material: Material) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	return _instance(m, material)


static func sphere(radius: float, material: Material) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	return _instance(m, material)


static func cylinder(top: float, bottom: float, height: float, material: Material) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	return _instance(m, material)


static func prism(size: Vector3, material: Material) -> MeshInstance3D:
	var m := PrismMesh.new()
	m.size = size
	return _instance(m, material)


## A solid box the player can't walk through. `pos` is the centre of its base.
static func static_box(parent: Node, pos: Vector3, size: Vector3, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	parent.add_child(body)
	body.position = pos
	var mi := box(size, material)
	mi.position.y = size.y * 0.5
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position.y = size.y * 0.5
	body.add_child(cs)
	return body


## A solid cylinder. `pos` is the centre of its base.
static func static_cylinder(parent: Node, pos: Vector3, radius: float, height: float, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	parent.add_child(body)
	body.position = pos
	var mi := cylinder(radius, radius, height, material)
	mi.position.y = height * 0.5
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	cs.position.y = height * 0.5
	body.add_child(cs)
	return body
