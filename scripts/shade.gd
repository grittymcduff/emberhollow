extends CharacterBody3D
## A shade: chases, glows orange before it strikes (the telegraph), then strikes.
## Break its poise and it staggers (glows blue): then you can Spare or Consume it.

signal defeated(shade: Node, how: String)
signal summon(at: Vector3)  # the Hollow Stag calls shades to it at half health

const G := preload("res://scripts/greybox.gd")
const Looks := preload("res://scripts/world/looks.gd")
const SPEED := 3.0
const WINDUP := 0.65
const STRIKE_RANGE := 2.0
const STRIKE_ARC := 140.0
const DAMAGE := 12.0
const STAGGER_TIME := 3.5
const CreatureModel := preload("res://scripts/creature_model.gd")
## Shade-touched woodland creatures (Quaternius Ultimate Monsters). Same fight rules as shades.
const CREATURES := {
	"mossnub": {"name": "mossnub", "hp": 26.0, "poise": 16.0, "speed": 3.9, "damage": 8.0, "windup": 0.5, "range": 1.6, "radius": 0.35},
	"mossnub_elder": {"name": "mossnub elder", "hp": 75.0, "poise": 45.0, "speed": 2.6, "damage": 15.0, "windup": 0.75, "range": 2.0, "radius": 0.5},
	"thornslime": {"name": "thornslime", "hp": 55.0, "poise": 60.0, "speed": 2.0, "damage": 14.0, "windup": 0.8, "range": 1.8, "radius": 0.5},
	"wisp": {"name": "hollow wisp", "hp": 30.0, "poise": 18.0, "speed": 4.4, "damage": 10.0, "windup": 0.55, "range": 2.4, "radius": 0.4},
}

## "shade" or "stag" (the Hollow Stag, Act 1's boss). Set before adding to the tree.
var variant := "shade"
var speed := SPEED
var damage := DAMAGE
var windup := WINDUP
var strike_range := STRIKE_RANGE
var stagger_time := STAGGER_TIME
var charge_cd := 3.0
var _summoned := false
var _charge_hit := false
## Side-scrolling areas: walk the lane under gravity, chase along X only.
var side_mode := false
var lane_z := 0.0
var _vy := 0.0
var max_hp := 40.0
var hp := 40.0
var max_poise := 30.0
var poise := 30.0
var state := "chase"
var t := 0.0
var attack_cd := 1.0
var target: Node3D
var knock := Vector3.ZERO
var last_result := ""

var _visual: Node3D
var _model: Node3D
var _mat: ShaderMaterial
var _shape: CollisionShape3D
var _flash := 0.0
var _stuck_time := 0.0
var _steer_side := 1.0


func _ready() -> void:
	add_to_group("enemy")
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED if side_mode else CharacterBody3D.MOTION_MODE_FLOATING
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.4
	_shape.shape = cap
	_shape.position.y = 0.7
	add_child(_shape)
	_visual = Node3D.new()
	add_child(_visual)
	if variant == "stag":
		max_hp = 320.0
		hp = max_hp
		max_poise = 110.0
		poise = max_poise
		speed = 3.4
		damage = 20.0
		windup = 0.8
		strike_range = 3.0
		stagger_time = 2.6
		cap.radius = 0.8
		cap.height = 2.4
		_shape.position.y = 1.2
		add_to_group("boss")
	if CREATURES.has(variant):
		var c: Dictionary = CREATURES[variant]
		max_hp = c["hp"]
		hp = max_hp
		max_poise = c["poise"]
		poise = max_poise
		speed = c["speed"]
		damage = c["damage"]
		windup = c["windup"]
		strike_range = c["range"]
		cap.radius = c["radius"]
		cap.height = maxf(c["radius"] * 2.0, 0.9)
		_shape.position.y = cap.height * 0.5
		_model = CreatureModel.new()
		_model.setup(variant)
	else:
		_model = Looks.stag() if variant == "stag" else Looks.shade()
	_visual.add_child(_model)
	_model.rotation.y = PI
	_mat = _model.get_meta("shade_material")
	_model.play("idle")
	attack_cd = randf_range(0.8, 1.8)
	_steer_side = 1.0 if randf() < 0.5 else -1.0
	if target == null:
		target = get_tree().get_first_node_in_group("player")


func _physics_process(delta: float) -> void:
	t += delta
	attack_cd -= delta
	charge_cd -= delta
	_flash = maxf(0.0, _flash - delta * 4.0)
	if state in ["chase", "windup", "recover", "hurt", "charge_windup"]:
		poise = minf(max_poise, poise + 4.0 * delta)
	match state:
		"chase":
			_chase()
		"windup":
			velocity = Vector3.ZERO
			_face_target()
			if t >= windup:
				_strike()
		"charge_windup":
			velocity = Vector3.ZERO
			_face_target()
			if t >= 0.95:
				_set_state("charging")
		"charging":
			var fwd := Vector3(-sin(_visual.rotation.y), 0, -cos(_visual.rotation.y))
			velocity = fwd * 12.0
			if not _charge_hit and _target_ok() and global_position.distance_to(target.global_position) < 2.0:
				_charge_hit = true
				last_result = target.receive_hit(self, damage * 1.3)
			if t >= 0.6:
				charge_cd = randf_range(5.0, 7.0)
				_set_state("recover")
		"recover":
			velocity = Vector3.ZERO
			if t >= (1.1 if variant == "stag" else 0.55):
				_set_state("chase")
		"hurt":
			velocity = knock
			knock = knock.lerp(Vector3.ZERO, minf(1.0, 10.0 * delta))
			if t >= 0.25:
				_set_state("chase")
		"staggered":
			velocity = Vector3.ZERO
			_visual.rotation.z = sin(t * 9.0) * 0.15
			if hp > 0.0 and t >= stagger_time:
				poise = max_poise
				_visual.rotation.z = 0.0
				_set_state("chase")
		"spared":
			if variant == "stag":
				velocity = Vector3.ZERO
				if t >= 2.5:
					queue_free()
				_update_look()
				return
			if is_instance_valid(target):
				var away := global_position - target.global_position
				away.y = 0.0
				velocity = away.normalized() * 2.5
			if t >= 1.5:
				queue_free()
		"dying":
			velocity = Vector3.ZERO
			if t >= 0.75:
				queue_free()
	var wanted := velocity.length()
	if side_mode:
		velocity.z = 0.0
		_vy = -0.5 if is_on_floor() else _vy - 26.0 * delta
		velocity.y = _vy
		move_and_slide()
		position.z = lane_z
		if global_position.y < -20.0:
			_die("killed")
	else:
		velocity.y = 0.0
		move_and_slide()
		position.y = 0.0
	if state == "chase" and wanted > 0.5 and get_real_velocity().length() < wanted * 0.4:
		_stuck_time += delta
	else:
		_stuck_time = maxf(0.0, _stuck_time - delta * 0.5)
	if _stuck_time > 2.0:
		_steer_side = -_steer_side
		_stuck_time = 0.3
	_update_look()


func _chase() -> void:
	if not _target_ok():
		velocity = Vector3.ZERO
		return
	var to := target.global_position - global_position
	if side_mode:
		to.z = 0.0
		if absf(to.y) > 2.2 or absf(to.x) > 16.0:
			# Can't reach the Keeper up there (or too far): wait and watch.
			velocity = Vector3.ZERO
			_model.play("idle")
			return
	to.y = 0.0
	var dist := to.length()
	_face_target()
	_model.play("walk" if dist > 1.6 else "idle")
	if dist > 1.6:
		var dir := to.normalized()
		# Simple steering: if we're pressed against something, slide around it.
		if _stuck_time > 0.25:
			dir = (dir + dir.cross(Vector3.UP) * _steer_side * 1.5).normalized()
		velocity = dir * speed
	else:
		velocity = Vector3.ZERO
	if variant == "stag" and charge_cd <= 0.0 and dist > 4.0 and dist < 14.0:
		_charge_hit = false
		_set_state("charge_windup")
		return
	if attack_cd <= 0.0 and dist <= strike_range + 0.2:
		_set_state("windup")


func _strike() -> void:
	if _target_ok():
		var to := target.global_position - global_position
		to.y = 0.0
		var fwd := Vector3(-sin(_visual.rotation.y), 0, -cos(_visual.rotation.y))
		var level := not side_mode or absf(target.global_position.y - global_position.y) < 1.6
		to.y = 0.0
		if level and to.length() <= strike_range and rad_to_deg(fwd.angle_to(to.normalized())) <= STRIKE_ARC * 0.5:
			last_result = target.receive_hit(self, damage)
		else:
			last_result = "missed"
	attack_cd = randf_range(1.2, 2.0)
	# A parry may already have staggered us during receive_hit().
	if state == "windup":
		_set_state("recover")


func _face_target() -> void:
	if not _target_ok():
		return
	var to := target.global_position - global_position
	if to.length() > 0.01:
		_visual.rotation.y = atan2(-to.x, -to.z)


func _target_ok() -> bool:
	return is_instance_valid(target) and target.get("state") != "dead"


func _update_look() -> void:
	var glow := Color(0.45, 0.12, 0.4)
	var energy := 0.35
	if state in ["windup", "charge_windup"]:
		var r := clampf(t / (windup if state == "windup" else 0.95), 0.0, 1.0)
		glow = Color(1.0, 0.45, 0.12)
		energy = 0.4 + 2.6 * r
	elif state == "staggered":
		glow = Color(0.45, 0.8, 1.0)
		energy = 1.3 + 0.7 * sin(t * 8.0)
	if _flash > 0.0:
		glow = glow.lerp(Color(1.0, 0.95, 0.8), _flash)
		energy += 2.0 * _flash
	_mat.set_shader_parameter("glow_color", glow)
	_mat.set_shader_parameter("glow_energy", energy)
	var fade := 1.0
	if state == "spared":
		fade = clampf(1.0 - t / (2.5 if variant == "stag" else 1.5), 0.0, 1.0)
	elif state == "dying":
		fade = clampf(1.0 - t / 0.7, 0.0, 1.0)
	_mat.set_shader_parameter("fade", fade)


func _sparks() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 18
	p.lifetime = 0.45
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.5
	p.gravity = Vector3(0, -6, 0)
	var mesh := SphereMesh.new()
	mesh.radius = 0.03
	mesh.height = 0.06
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.75, 0.3)
	mesh.material = m
	p.mesh = mesh
	p.position = Vector3(0, 1.1, 0)
	add_child(p)
	get_tree().create_timer(0.8).timeout.connect(p.queue_free)


func take_hit(damage: float, poise_damage: float, source: Node3D) -> void:
	if not is_alive():
		return
	hp -= damage
	_flash = 1.0
	_sparks()
	if variant == "stag":
		if not _summoned and hp <= max_hp * 0.5:
			_summoned = true
			summon.emit(global_position)
		if hp <= 0.0:
			# The Stag doesn't die to the blade: it kneels, and the Keeper decides.
			hp = 0.0
			stagger()
			return
		if state in ["charging", "charge_windup"] and poise_damage < 25.0:
			return
	if hp <= 0.0:
		_die("killed")
		return
	if state == "staggered":
		return
	poise -= poise_damage
	if poise <= 0.0:
		stagger()
		return
	# Light hits don't interrupt a wind-up: dodge or parry it instead.
	if state != "windup" or poise_damage >= 25.0:
		if source:
			var away := global_position - source.global_position
			away.y = 0.0
			knock = away.normalized() * 4.0
		_set_state("hurt")


func stagger() -> void:
	if not is_alive():
		return
	poise = 0.0
	_set_state("staggered")


func is_alive() -> bool:
	return state not in ["dying", "spared"]


func is_staggered() -> bool:
	return state == "staggered"


## The poise-break finisher: Spare (+Light) or Consume (+Dark, heals you).
func finish(how: String, player: Node) -> void:
	if not is_staggered():
		return
	if variant == "stag":
		_finish_stag(how, player)
		return
	if how == "spare":
		WorldState.change_resonance(2)
		WorldState.add_counter("shades_spared")
		WorldState.toast.emit("Spared. The %s shakes off the shade and slips into the woods." % CREATURES[variant]["name"] if CREATURES.has(variant) else "Spared. The shade slips back into the woods.")
		Sfx.play("spare")
		if player and player.has_method("play_anim"):
			player.play_anim("spare", 0.8)
		_set_state("spared")
		remove_from_group("enemy")
		_shape.set_deferred("disabled", true)
		defeated.emit(self, "spared")
	else:
		WorldState.change_resonance(-2)
		WorldState.add_counter("shades_consumed")
		if player:
			player.heal(20.0)
			player.ember = minf(100.0, player.ember + 10.0)
		WorldState.toast.emit("Consumed. Its cold light becomes yours.")
		Sfx.play("consume")
		if player and player.has_method("play_anim"):
			player.play_anim("consume", 0.9)
		_die("consumed")


func _finish_stag(how: String, player: Node) -> void:
	if hp > 0.0:
		# Only a kneeling Stag can be decided; before that, a stagger is just an opening.
		return
	if how == "spare":
		Sfx.play("spare")
		if player and player.has_method("play_anim"):
			player.play_anim("spare", 0.8)
		_set_state("spared")
		remove_from_group("enemy")
		_shape.set_deferred("disabled", true)
	else:
		Sfx.play("consume")
		if player:
			player.heal(100.0)
			player.ember = 100.0
			if player.has_method("play_anim"):
				player.play_anim("consume", 0.9)
		_die("consumed")
		return
	defeated.emit(self, how)


func _die(how: String) -> void:
	_set_state("dying")
	remove_from_group("enemy")
	_shape.set_deferred("disabled", true)
	defeated.emit(self, how)


func _set_state(s: String) -> void:
	state = s
	t = 0.0
	match s:
		"windup":
			_model.play("scratch", windup + 0.6)
		"charge_windup":
			_model.play("stagger", 0.95)
		"charging":
			_model.play("walk", 0.4)
		"hurt":
			_model.play("hit", 0.3)
		"staggered":
			_model.play("stagger", 1.1)
		"spared":
			_model.play("walk")
		"dying":
			_model.play("lie", 0.7, 0.05, true)
