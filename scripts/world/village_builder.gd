extends RefCounted
## Builds Emberhollow from the Medieval Village + Fantasy Props kits.
## Walls are 2 m modules (3.12 m tall); a house is a grid of cells.

const WALL := 2.0
const STOREY := 3.12
## The kit's wall pieces face -Z; we flip them so the finished side faces out.
const FACE_FLIP := PI

static var _cache := {}


static func scene(kind: String, piece: String) -> PackedScene:
	var path := "res://assets/%s/%s.gltf" % [kind, piece]
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


static func place(parent: Node3D, kind: String, piece: String, pos: Vector3, rot_y := 0.0, s := 1.0) -> Node3D:
	var n: Node3D = scene(kind, piece).instantiate()
	parent.add_child(n)
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * s
	return n


static func prop(parent: Node3D, piece: String, pos: Vector3, rot_y := 0.0, s := 1.0, solid_radius := 0.0) -> Node3D:
	var n := place(parent, "props", piece, pos, rot_y, s)
	if solid_radius > 0.0:
		_solid_cylinder(n, solid_radius / s, 1.5 / s)
	return n


static func village_piece(parent: Node3D, piece: String, pos: Vector3, rot_y := 0.0, s := 1.0) -> Node3D:
	return place(parent, "village", piece, pos, rot_y, s)


static func _solid_cylinder(n: Node3D, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	cs.position.y = height * 0.5
	body.add_child(cs)
	n.add_child(body)


## A house: 2 x d cells of 2 m (w must be 2 to fit the kit's roofs), `floors` storeys. style: "brick" or "plaster".
## The front (+Z local side) gets the door. Returns the house root.
static func house(parent: Node3D, origin: Vector3, rot_y: float, w: int, d: int, floors := 2, style := "brick", door_cell := -1) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = origin
	root.rotation.y = rot_y
	var hw := w * WALL * 0.5
	var hd := d * WALL * 0.5
	if door_cell < 0:
		door_cell = w / 2
	for f in floors:
		var y := f * STOREY
		var ground := f == 0
		var wall := "Wall_UnevenBrick" if (ground and style == "brick") else "Wall_Plaster"
		# Front (+Z) and back (-Z)
		for i in w:
			var x := -hw + WALL * (i + 0.5)
			var front_piece := wall + "_Straight"
			if ground and i == door_cell:
				front_piece = wall + "_Door_Round"
			elif (i + f) % 2 == 1 or not ground:
				front_piece = wall + "_Window_Wide_Round"
			_wall(root, front_piece, Vector3(x, y, hd), 0.0)
			_wall(root, wall + ("_Straight" if (i + f) % 2 == 0 else "_Window_Wide_Round"), Vector3(x, y, -hd), PI)
			if ground and i == door_cell:
				village_piece(root, "Door_1_Round", Vector3(x + 0.52, y, hd - 0.1), FACE_FLIP)
		# Sides
		for j in d:
			var z := -hd + WALL * (j + 0.5)
			var side_piece := wall + ("_Window_Wide_Round" if (j + f) % 2 == 1 else "_Straight")
			_wall(root, side_piece, Vector3(hw, y, z), PI * 0.5)
			_wall(root, wall + "_Straight" if (j + f) % 2 == 1 else side_piece, Vector3(-hw, y, z), -PI * 0.5)
		# Corners
		var corner := "Corner_Exterior_Brick" if (ground and style == "brick") else "Corner_Exterior_Wood"
		for c in [Vector3(hw, y, hd), Vector3(-hw, y, hd), Vector3(-hw, y, -hd), Vector3(hw, y, -hd)]:
			village_piece(root, corner, c, atan2(c.x, c.z) - PI * 0.75 + FACE_FLIP)
	# Roof (the kit's roofs fit a 4 m wide house, 4 or 6 m deep) and gable ends.
	var top := floors * STOREY
	village_piece(root, "Roof_RoundTiles_4x4" if d <= 2 else "Roof_RoundTiles_4x6", Vector3(0, top, 0), 0.0)
	village_piece(root, "Roof_Front_Brick4", Vector3(0, top, hd), FACE_FLIP)
	village_piece(root, "Roof_Front_Brick4", Vector3(0, top, -hd), 0.0)
	village_piece(root, "Prop_Chimney", Vector3(hw * 0.5, floors * STOREY + 0.6, -hd * 0.4), 0.0)
	# One solid box for the whole footprint keeps collisions cheap.
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w * WALL + 0.4, 3.0, d * WALL + 0.4)
	cs.shape = shape
	cs.position.y = 1.5
	body.add_child(cs)
	root.add_child(body)
	return root


static func _wall(root: Node3D, piece: String, pos: Vector3, rot_y: float) -> void:
	village_piece(root, piece, pos, rot_y + FACE_FLIP)
	if piece.contains("Window_Wide"):
		village_piece(root, "Window_Wide_Round1", pos, rot_y + FACE_FLIP)
