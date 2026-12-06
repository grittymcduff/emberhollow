extends StaticBody3D
## A thorny bramble that blocks a path until the Keeper cuts it down.

const World := preload("res://scripts/world/emberhollow_world.gd")

var hp := 40.0
var _shape: CollisionShape3D
var _vis: Node3D


func build() -> void:
	add_to_group("breakable")
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 2.6, 3.0)
	_shape.shape = box
	_shape.position.y = 1.3
	add_child(_shape)
	_vis = Node3D.new()
	add_child(_vis)
	var bush := MeshInstance3D.new()
	bush.mesh = World._nature_mesh("Bush_Common", Color(0.6, 0.3, 0.55))
	bush.scale = Vector3(0.55, 0.9, 0.55)
	_vis.add_child(bush)
	var lbl := Label3D.new()
	lbl.text = "(cut through)"
	lbl.font_size = 26
	lbl.pixel_size = 0.005
	lbl.outline_size = 6
	lbl.modulate = Color(1, 0.85, 0.7, 0.85)
	lbl.position.y = 2.2
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_vis.add_child(lbl)


func is_alive() -> bool:
	return hp > 0.0


func take_hit(damage: float, _poise: float, _source: Node3D) -> void:
	if hp <= 0.0:
		return
	hp -= damage
	var tw := create_tween()
	_vis.scale = Vector3(1.15, 0.9, 1.15)
	tw.tween_property(_vis, "scale", Vector3.ONE, 0.15)
	if hp <= 0.0:
		Sfx.play("hit_heavy")
		WorldState.toast.emit("The bramble falls apart.")
		_vis.visible = false
		_shape.set_deferred("disabled", true)


func restore() -> void:
	hp = 40.0
	_vis.visible = true
	_vis.scale = Vector3.ONE
	_shape.set_deferred("disabled", false)
