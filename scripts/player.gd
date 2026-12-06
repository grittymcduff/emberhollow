extends CharacterBody3D
## The Keeper: movement and the five combat verbs from the design doc:
## light attack, heavy attack, dodge, parry, and one Ember Art.

signal died
signal hit_landed(count: int)

const G := preload("res://scripts/greybox.gd")
const Looks := preload("res://scripts/world/looks.gd")
const LIGHT_ROLES := ["light1", "light2", "light3"]

const SPEED := 4.8  # an easy jog; dodge covers bursts
const DODGE_SPEED := 14.0
const ACCEL := 38.0  # m/s² — full speed in ~0.15 s, so starts and stops ease rather than snap
const DECEL := 48.0
const DODGE_TIME := 0.28
const DODGE_COST := 20.0
const STAMINA_REGEN := 32.0
const ART_COST := 50.0
const ATTACKS := {
	"light": {"windup": 0.08, "active": 0.12, "recover": 0.2, "damage": 10.0, "poise": 10.0,
		"range": 2.0, "arc": 80.0, "stamina": 0.0, "lunge": 2.5},
	"heavy": {"windup": 0.34, "active": 0.14, "recover": 0.36, "damage": 26.0, "poise": 35.0,
		"range": 2.4, "arc": 110.0, "stamina": 25.0, "lunge": 4.0},
}
## Parry window in frames at 60 fps, per difficulty (design doc: Combat basics).
const PARRY_FRAMES := {"story": 14.0, "adventurer": 10.0, "keeper": 7.0}

var max_hp := 100.0
var hp := 100.0
var max_stamina := 100.0
var stamina := 100.0
var ember := 0.0
var ward_charges := 0
var parry_window: float = PARRY_FRAMES["adventurer"] / 60.0
var input_locked := false

var state := "idle"
var state_time := 0.0
var facing := Vector3(0, 0, -1)
var attack_kind := "light"
var attack_hit_done := false
var combo := 0
var queued_light := false
var stamina_delay := 0.0
var dodge_dir := Vector3.ZERO
var knock := Vector3.ZERO

var ember_light: OmniLight3D
## Side-scrolling areas: gravity and jumping, locked to one depth lane.
var side_mode := false
var lane_z := 0.0
var _vy := 0.0
var _coyote := 0.0
var _jump_buf := 0.0
const GRAVITY := 26.0
const JUMP_SPEED := 9.6
var model: Node3D
var _anim_lock := 0.0
var _step_timer := 0.0
var _visual: Node3D
var _swing: MeshInstance3D
var _ward_mesh: MeshInstance3D
var _parry_mesh: MeshInstance3D


func _ready() -> void:
	add_to_group("player")
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.6
	cs.shape = cap
	cs.position.y = 0.8
	add_child(cs)
	_build_visual()


func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	model = Looks.keeper()
	_visual.add_child(model)
	model.rotation.y = PI  # the rig faces +Z; gameplay forward is -Z
	model.play("idle")
	_swing = MeshInstance3D.new()  # kept for the hit window; the animation shows the swing
	_visual.add_child(_swing)
	_swing.visible = false
	_parry_mesh = G.sphere(0.35, G.mat(Color(1, 0.85, 0.5, 0.45), Color(1, 0.8, 0.4), 3.0))
	_parry_mesh.position = Vector3(0, 1.1, -0.6)
	_parry_mesh.scale = Vector3(1.4, 1.4, 0.2)
	_parry_mesh.visible = false
	_visual.add_child(_parry_mesh)
	_ward_mesh = G.sphere(1.0, G.mat(Color(1, 0.85, 0.45, 0.14), Color(1, 0.8, 0.4), 0.6))
	_ward_mesh.position.y = 0.9
	_ward_mesh.visible = false
	add_child(_ward_mesh)
	# Warm fill so the Keeper reads against the street, as if lit by the Hearth.
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.72, 0.5)
	fill.light_energy = 0.7
	fill.omni_range = 3.2
	fill.position = Vector3(0, 1.8, 1.6)
	add_child(fill)
	ember_light = OmniLight3D.new()
	ember_light.light_color = Color(1, 0.7, 0.35)
	ember_light.light_energy = 0.0
	ember_light.omni_range = 4.0
	ember_light.position.y = 1.2
	add_child(ember_light)


## Plays a one-off animation and holds off idle/walk until it's done.
func play_anim(role: String, duration: float, from_end := false) -> void:
	model.play(role, duration, 0.08, from_end)
	_anim_lock = duration


func _locomotion(delta: float) -> void:
	_anim_lock -= delta
	if _anim_lock > 0.0:
		return
	if airborne():
		model.play("air")
		return
	var spd := Vector2(velocity.x, velocity.z).length()
	var moving := spd > 0.4
	if not moving:
		model.play("idle")
		return
	# Gentle stick/joystick tilt walks; full tilt runs. Stride rate follows
	# the actual ground speed so the feet don't skate or scramble.
	var role := "walk" if spd < 2.7 else "run"
	model.play(role)
	var base: float = model.clips[role][1]
	# Approximate ground speed of each clip at 1x: walk ~2.1 m/s, jog ~3.4 m/s.
	var ref := 2.1 if role == "walk" else 3.4
	model.anim.speed_scale = base * clampf(spd / ref, 0.7, 1.45)
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = clampf(0.34 * SPEED / spd, 0.3, 0.6)
		Sfx.play("step")


func _physics_process(delta: float) -> void:
	state_time += delta
	_regen(delta)
	var move := Vector3.ZERO
	if not input_locked and state != "dead":
		var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		move = Vector3(v.x, 0, v.y)
		if side_mode:
			move = Vector3(Input.get_axis("move_left", "move_right"), 0, 0)
			if Input.is_action_just_pressed("jump"):
				_jump_buf = 0.14
	match state:
		"idle":
			var target := move * SPEED
			var rate := ACCEL if target.length() > velocity.length() else DECEL
			velocity = velocity.move_toward(target, rate * delta)
			if move.length() > 0.1:
				facing = move.normalized()
			if not input_locked:
				_read_actions(move)
		"attack":
			_tick_attack(move)
		"dodge":
			velocity = dodge_dir * DODGE_SPEED
			if state_time >= DODGE_TIME:
				_set_state("idle")
		"parry":
			velocity = Vector3.ZERO
			_parry_mesh.visible = state_time <= parry_window
			if state_time >= parry_window + 0.3:
				_set_state("idle")
		"stagger":
			velocity = knock
			knock = knock.lerp(Vector3.ZERO, minf(1.0, 8.0 * delta))
			if state_time >= 0.35:
				_set_state("idle")
		"dead":
			velocity = Vector3.ZERO
	if side_mode:
		_side_physics(delta)
	else:
		velocity.y = 0.0
		move_and_slide()
		position.y = 0.0
	if state == "idle":
		_locomotion(delta)
	else:
		_anim_lock -= delta
	_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-facing.x, -facing.z), minf(1.0, 13.0 * delta))
	_ward_mesh.visible = ward_charges > 0


func _side_physics(delta: float) -> void:
	velocity.z = 0.0
	_jump_buf -= delta
	_coyote = 0.1 if is_on_floor() else _coyote - delta
	if _jump_buf > 0.0 and _coyote > 0.0 and state in ["idle", "attack"] and not input_locked:
		_vy = JUMP_SPEED
		_jump_buf = 0.0
		_coyote = 0.0
		Sfx.play("dodge")
	_vy -= GRAVITY * delta
	# Let go of jump early for a shorter hop.
	if _vy > 0.0 and not Input.is_action_pressed("jump"):
		_vy -= GRAVITY * 0.9 * delta
	velocity.y = _vy
	move_and_slide()
	if is_on_floor() and _vy < 0.0:
		_vy = -0.5
	if is_on_ceiling() and _vy > 0.0:
		_vy = 0.0
	position.z = lane_z


func set_side_mode(on: bool, lane := 0.0) -> void:
	side_mode = on
	lane_z = lane
	_vy = 0.0
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED if on else CharacterBody3D.MOTION_MODE_FLOATING
	floor_snap_length = 0.3
	if on:
		facing = Vector3(1, 0, 0)


func airborne() -> bool:
	return side_mode and not is_on_floor() and absf(_vy) > 1.0


func _read_actions(move: Vector3) -> void:
	if Input.is_action_just_pressed("attack_light"):
		combo = 0
		start_attack("light")
	elif Input.is_action_just_pressed("attack_heavy"):
		start_attack("heavy")
	elif Input.is_action_just_pressed("dodge"):
		start_dodge(move)
	elif Input.is_action_just_pressed("parry"):
		start_parry()
	elif Input.is_action_just_pressed("art"):
		use_art()


func start_attack(kind: String) -> void:
	var a: Dictionary = ATTACKS[kind]
	if stamina < float(a["stamina"]):
		WorldState.toast.emit("Too tired for a heavy swing.")
		return
	_spend(float(a["stamina"]))
	attack_kind = kind
	attack_hit_done = false
	queued_light = false
	_set_state("attack")
	var total: float = float(a["windup"]) + float(a["active"]) + float(a["recover"])
	if kind == "light":
		play_anim(LIGHT_ROLES[clampi(combo, 0, 2)], total * 1.1)
		Sfx.play("swing")
	else:
		play_anim("heavy", total * 1.15)
		Sfx.play("heavy")


func start_dodge(move: Vector3) -> void:
	if stamina < DODGE_COST:
		return
	_spend(DODGE_COST)
	dodge_dir = move.normalized() if move.length() > 0.1 else -facing
	if move.length() > 0.1:
		facing = dodge_dir
	_set_state("dodge")
	play_anim("dodge", 0.45)
	Sfx.play("dodge")


func start_parry() -> void:
	_set_state("parry")
	play_anim("parry", 0.5)


func _tick_attack(move: Vector3) -> void:
	var a: Dictionary = ATTACKS[attack_kind]
	var w: float = a["windup"]
	var act: float = a["active"]
	var rec: float = a["recover"]
	var t := state_time
	if t < w:
		velocity = facing * 0.5
	elif t < w + act:
		velocity = facing * float(a["lunge"])
		_swing.visible = true
		if not attack_hit_done:
			attack_hit_done = true
			_do_hit(a)
	else:
		velocity = Vector3.ZERO
		_swing.visible = false
		if input_locked:
			return
		if Input.is_action_just_pressed("dodge"):
			start_dodge(move)
			return
		if attack_kind == "light" and combo < 2 and Input.is_action_just_pressed("attack_light"):
			queued_light = true
		if t >= w + act + rec * (0.5 if queued_light else 1.0):
			if queued_light:
				combo += 1
				if move.length() > 0.1:
					facing = move.normalized()
				start_attack("light")
			else:
				combo = 0
				_set_state("idle")


func _do_hit(a: Dictionary) -> int:
	var hits := 0
	for e in get_tree().get_nodes_in_group("enemy"):
		if not e.is_alive():
			continue
		var to: Vector3 = e.global_position - global_position
		to.y = 0.0
		var dist := to.length()
		if dist > float(a["range"]) + 0.45:
			continue
		if dist > 0.6 and rad_to_deg(facing.angle_to(to.normalized())) > float(a["arc"]) * 0.5:
			continue
		if side_mode and absf(e.global_position.y - global_position.y) > 1.7:
			continue
		e.take_hit(float(a["damage"]) * damage_mult(), float(a["poise"]), self)
		hits += 1
	for b in get_tree().get_nodes_in_group("breakable"):
		if b.is_alive() and global_position.distance_to(b.global_position + Vector3(0, 1.0, 0)) < float(a["range"]) + 1.4:
			var to_b: Vector3 = b.global_position - global_position
			to_b.y = 0.0
			if to_b.length() < 0.6 or facing.dot(to_b.normalized()) > 0.3:
				b.take_hit(float(a["damage"]) * damage_mult(), 0.0, self)
	if hits > 0:
		ember = minf(100.0, ember + 6.0 * hits)
		if attack_kind == "heavy" and WorldState.is_dark():
			heal(4.0 * hits)  # Bloodthirst (Umbral): heavy hits heal.
		hit_landed.emit(hits)
		Sfx.play("hit_heavy" if attack_kind == "heavy" else "hit")
	return hits


## Called by enemies when their strike connects. Returns what happened.
func receive_hit(enemy: Node3D, damage: float) -> String:
	if state == "dead":
		return "none"
	if state == "dodge":
		return "dodged"
	if state == "parry" and state_time <= parry_window + 0.02:
		if enemy and enemy.has_method("stagger"):
			enemy.stagger()
		ember = minf(100.0, ember + 15.0)
		if WorldState.is_light():
			heal(6.0)  # Mending Parry (Lumen): perfect parries heal.
		WorldState.toast.emit("Perfect parry!")
		Sfx.play("parry")
		return "parried"
	if ward_charges > 0:
		ward_charges -= 1
		Sfx.play("block")
		return "warded"
	hp -= damage
	if enemy:
		var away := global_position - enemy.global_position
		away.y = 0.0
		knock = away.normalized() * 6.0
	_set_state("stagger")
	play_anim("hit", 0.4)
	Sfx.play("hurt")
	if hp <= 0.0:
		hp = 0.0
		_set_state("dead")
		play_anim("lie", 1.0, true)
		died.emit()
	return "hit"


## Ember Art: which one fires depends on your Resonance tier.
func use_art() -> void:
	if ember < ART_COST:
		WorldState.toast.emit("Not enough Ember. Land hits and parries to fill it.")
		return
	if WorldState.is_light():
		ward_charges = 3
		ember -= ART_COST
		WorldState.toast.emit("Ward: the next 3 hits are absorbed.")
	elif WorldState.is_dark() or WorldState.has_unlock("shadowstep"):
		var target := nearest_enemy(9.0)
		if target == null:
			WorldState.toast.emit("Shadowstep needs a target.")
			return
		var dir: Vector3 = target.global_position - global_position
		dir.y = 0.0
		global_position = target.global_position + dir.normalized() * 1.3
		reset_physics_interpolation()
		facing = -dir.normalized()
		ember -= ART_COST
		WorldState.toast.emit("Shadowstep!")
	else:
		ember -= ART_COST
		heal(15.0)
		ward_charges = maxi(ward_charges, 1)
		WorldState.toast.emit("Dusklight: a little healing, a little shield.")


func nearest_enemy(radius: float) -> Node3D:
	var best: Node3D = null
	var best_d := radius
	for e in get_tree().get_nodes_in_group("enemy"):
		if not e.is_alive():
			continue
		var d := global_position.distance_to(e.global_position)
		if d <= best_d:
			best = e
			best_d = d
	return best


func set_difficulty(mode: String) -> void:
	parry_window = float(PARRY_FRAMES.get(mode, 10.0)) / 60.0


## Reforged sword (+30% per level) and the Stag's Hollow Fang (+25%).
func damage_mult() -> float:
	var m := 1.0 + 0.3 * WorldState.counter("sword_level")
	if WorldState.has_unlock("hollow_fang"):
		m *= 1.25
	return m


## The blade glows once reforged: ember-gold, or violet with the Hollow Fang.
func sword_glow(level: int, fang: bool) -> void:
	var sword: Node = model.get_meta("sword", null)
	if sword == null:
		return
	for mi in sword.find_children("*", "MeshInstance3D", true, false):
		var m := mi.material_override as StandardMaterial3D
		if m == null:
			continue
		m.emission_enabled = level > 0 or fang
		m.emission = Color(0.7, 0.35, 1.0) if fang else Color(1.0, 0.55, 0.2)
		m.emission_energy_multiplier = 0.5 + 0.6 * level


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)


func respawn(pos: Vector3) -> void:
	global_position = pos
	_vy = 0.0
	reset_physics_interpolation()
	hp = max_hp
	stamina = max_stamina
	knock = Vector3.ZERO
	_set_state("idle")
	play_anim("lie", 1.1)


func _spend(amount: float) -> void:
	if amount <= 0.0:
		return
	stamina -= amount
	stamina_delay = 0.6


func _regen(delta: float) -> void:
	if stamina_delay > 0.0:
		stamina_delay -= delta
	elif state != "dodge":
		stamina = minf(max_stamina, stamina + STAMINA_REGEN * delta)


func _set_state(s: String) -> void:
	state = s
	state_time = 0.0
	if s != "attack":
		_swing.visible = false
	if s != "parry":
		_parry_mesh.visible = false
