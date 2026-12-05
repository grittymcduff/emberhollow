extends Node
## Automated playthrough of the prologue slice, plus WorldState unit checks.
## Run from the project folder:
##   godot --headless -- --smoke-test
## Exits with code 0 when everything passes, 1 otherwise.

var main
var failures: PackedStringArray = []
var passes := 0


func run(m) -> void:
	main = m
	WorldState.delete_save()
	await get_tree().process_frame
	_test_world_state()
	await _test_prologue()
	await _test_touch()
	_finish()


func ok(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("  PASS  ", label)
	else:
		failures.append(label)
		print("  FAIL  ", label)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func until(cond: Callable, timeout := 12.0) -> bool:
	var start := Time.get_ticks_msec()
	while not cond.call():
		await get_tree().process_frame
		if Time.get_ticks_msec() - start > timeout * 1000.0:
			return false
	return true


func press(action: String) -> void:
	Input.action_press(action)
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame


## Steps through a conversation, picking option `pick` at every choice.
func talk(pick := 1, max_steps := 30) -> void:
	await until(func(): return main.dialogue.active, 3.0)
	await frames(15)  # let the open delay pass
	var steps := 0
	while main.dialogue.active and steps < max_steps:
		if main.dialogue.has_options():
			main.dialogue.choose_index(pick)
		else:
			main.dialogue.advance()
		await frames(2)
		steps += 1


# --- WorldState rules -------------------------------------------------------------

func _test_world_state() -> void:
	print("WorldState rules")
	var ws = WorldState
	ws.reset()
	ws.apply("resonance +35")
	ok(ws.tier() == "Lumen", "+35 Resonance reaches Lumen")
	ws.set_resonance(80)
	ws.change_resonance(-20)
	ok(ws.resonance == 70, "Conviction halves pulls against a +75 build (80 - 20 -> 70)")
	ws.apply("flag wisp_form ember")
	ok(ws.check("flag wisp_form == ember"), "flag equality condition")
	ok(ws.check("not flag missing_flag"), "'not' and unset flag")
	ws.apply("memory tilde sheltered_fox 4")
	ok(ws.check("memory tilde sheltered_fox >= 3"), "NPC memory condition")
	ws.reset()
	ws.add_counter("shades_spared")
	ws.queue_echo(1, "note_spared_shades")
	ws.queue_echo(1, "note_consumed_shades")
	ws.queue_echo(3, "letter_tilde_kind")
	var got: Array = ws.advance_day()
	ok(got.size() == 1 and got[0]["id"] == "note_spared_shades", "Echo delivered only when its condition holds")
	ok(int(ws.reputation["wildfolk"]) == 5, "Echo effects applied on delivery")
	ok(ws.echo_queue.size() == 1, "Future echo still waiting")
	ws.set_flag("test_flag", true)
	ok(ws.save_game(), "Save writes")
	ws.reset()
	ok(ws.load_game() and ws.get_flag("test_flag") == true and ws.day == 2, "Load restores the saved state")
	ws.delete_save()
	ws.reset()


# --- Prologue playthrough ---------------------------------------------------------

func _test_prologue() -> void:
	print("Prologue playthrough")
	var p = main.player
	main.start_new_game()
	ok(main.stage == "arrive", "New game starts on the road")
	await frames(5)

	# Elder Rowan
	p.global_position = main.rowan.global_position + Vector3(0, 0, 1.5)
	await frames(3)
	await press("interact")
	ok(main.dialogue.active, "Talking to Rowan opens dialogue")
	await talk(1)
	ok(WorldState.resonance == 2, "Kind answer to Rowan gives +2 Resonance")
	ok(await until(func(): return main.stage == "defend"), "Rowan passes and the shades come")
	ok(get_tree().get_nodes_in_group("enemy").size() == 3, "Wave of 3 shades spawned")
	ok(p.ember_light.light_energy > 0.5, "The Hearth's ember glows in the player")

	# Real combat: let the shades reach the player and strike.
	p.global_position = Vector3(0, 0, -5)
	ok(await until(func(): return p.hp < p.max_hp, 15.0), "Shades chase and land a hit")
	p.heal(999.0)

	var shades: Array = get_tree().get_nodes_in_group("enemy")
	var s1 = shades[0]
	var s2 = shades[1]
	var s3 = shades[2]
	for sh in shades:
		sh.attack_cd = 999.0  # hold their strikes while we test specific moves
		if sh.state == "windup":
			sh._set_state("recover")
	# Perfect parry staggers the attacker.
	s1.global_position = p.global_position + Vector3(0, 0, -1.2)
	s1._face_target()
	s1.state = "windup"
	p.start_parry()
	s1._strike()
	ok(s1.last_result == "parried" and s1.is_staggered(), "Perfect parry staggers the shade")
	var before := WorldState.resonance
	s1.finish("spare", p)
	ok(WorldState.resonance == before + 2 and WorldState.counter("shades_spared") == 1, "Spare: +2 Resonance, counted")

	# Heavy attack breaks poise; consume heals.
	await frames(2)
	s2.global_position = p.global_position + Vector3(0, 0, -1.4)
	s2.state = "recover"
	p.facing = Vector3(0, 0, -1)
	p.state = "idle"
	p.stamina = p.max_stamina
	p.start_attack("heavy")
	var staggered: bool = await until(func(): return s2.is_staggered(), 2.0)
	if not staggered:
		print("    debug: s2 state=", s2.state, " hp=", s2.hp, " poise=", s2.poise, " dist=", p.global_position.distance_to(s2.global_position), " p.state=", p.state, " p.pos=", p.global_position, " s2.pos=", s2.global_position)
	ok(staggered, "Heavy attack breaks a shade's poise")
	p.hp = 50.0
	s2.finish("consume", p)
	ok(p.hp >= 70.0 and WorldState.counter("shades_consumed") == 1, "Consume heals and is counted")
	s3.take_hit(999.0, 0.0, p)
	ok(await until(func(): return main.stage == "fox", 3.0), "Clearing the wave reveals the fox")
	ok(main.fox.mode == "wounded", "The shade-fox lies wounded")

	# The defining choice
	p.global_position = main.fox.global_position + Vector3(0, 0, 1.2)
	await frames(3)
	await press("interact")
	await talk(1)
	ok(WorldState.get_flag("wisp_form") == "ember", "Sheltering the cub sets wisp_form = ember")
	ok(WorldState.tier() == "Lumen", "Defining choice moves you to Lumen (%d)" % WorldState.resonance)
	ok(main.fox.mode == "follow", "Wisp now follows you")
	ok(main.stage == "sleep", "Objective: go home and sleep")

	# Sleep: save, day 2, echo letters
	p.global_position = main.bedroll.global_position + Vector3(1.0, 0, 0)
	await frames(3)
	await press("interact")
	ok(await until(func(): return main.hud.letters_open(), 12.0), "Morning mail arrives after sleeping")
	var ids: Array = WorldState.mailbox.map(func(l): return l["id"])
	ok(ids.has("letter_tilde_kind") and ids.has("note_spared_shades") and ids.has("note_consumed_shades"),
		"Letters reflect the fox choice and both finishers: %s" % str(ids))
	main.hud.close_letters()
	await until(func(): return not main.busy, 3.0)
	ok(WorldState.day == 2 and WorldState.has_save(), "Day 2 and the game is saved")
	ok(main.stage == "act1", "Act 1 begins")

	# Old Tilde remembers
	p.global_position = main.tilde.global_position + Vector3(0, 0, 1.5)
	await frames(3)
	await press("interact")
	await until(func(): return main.dialogue.active, 3.0)
	ok(main.dialogue._text.text.contains("carried a shade-fox"), "Tilde remembers you sheltered the fox")
	await talk(1)
	ok(WorldState.get_flag("met_tilde") == true, "Tilde conversation completes")
	ok(int(WorldState.reputation["village"]) == 8, "Village rep: +3 letter, +5 Lumen answer = 8")

	# Flip to Umbral through the console: Lumen option locks, Umbral opens.
	main.console.run("res -50")
	ok(WorldState.tier() == "Umbral", "Console sets Resonance")
	ok(main.lanterns[0].light_color.b > main.lanterns[0].light_color.r and main.lantern_cores.size() > 0, "Lanterns turn violet on the Dark side")
	await frames(2)
	await press("interact")
	await until(func(): return main.dialogue.active, 3.0)
	await frames(15)
	main.dialogue.advance()
	await frames(2)
	main.dialogue.advance()
	await frames(2)
	var opts: Array = main.dialogue._options.get_children()
	ok(opts.size() == 3 and opts[0].disabled and not opts[1].disabled, "Lumen option greyed out, Umbral option open")
	main.dialogue.choose_index(3)
	await talk(1)
	ok(main.console.run("check memory tilde sheltered_fox >= 3").begins_with("PASS"), "Console 'check' explains conditions")

	# Shadowstep with Ember
	var t = main.spawn_shade(p.global_position + Vector3(0, 0, -5))
	await frames(2)
	p.ember = 100.0
	p.use_art()
	ok(p.ember == 50.0 and p.global_position.distance_to(t.global_position) < 2.0, "Shadowstep teleports behind the target")

	# Continue from save
	ok(WorldState.load_game() and WorldState.get_flag("wisp_form") == "ember", "Continue restores the saved run")


func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	main.touch._input(e)  # headless has no window to deliver touches, so hand them to the controls directly
	# Hold for a few physics ticks, as a real tap (~0.1 s) would.
	for i in 3:
		await get_tree().physics_frame


func _drag(index: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	main.touch._input(e)
	await frames(1)


# --- Touch controls -----------------------------------------------------------------

func _test_touch() -> void:
	print("Touch controls")
	var t = main.touch
	var p = main.player
	t.enabled = false  # the first touch turns touch mode on, as on a real phone
	main.busy = false
	await frames(3)
	# Joystick: thumb down on the left half, drag up = walk into the screen (-Z).
	var size: Vector2 = t._pad.get_viewport_rect().size
	var start_z: float = p.global_position.z
	await _touch(0, Vector2(200, size.y - 200), true)
	await _drag(0, Vector2(200, size.y - 300))
	await get_tree().create_timer(0.5).timeout
	ok(p.global_position.z < start_z - 1.0, "Joystick walks the Keeper (moved %.1f m)" % (start_z - p.global_position.z))
	await _touch(0, Vector2(200, size.y - 300), false)
	await frames(3)
	ok(not Input.is_action_pressed("move_up"), "Lifting the thumb stops walking")
	# Context button: stand by Tilde, the Talk button appears, tapping it opens dialogue.
	p.global_position = main.tilde.global_position + Vector3(0.6, 0, 1.2)
	await frames(4)
	ok(t._context["use"] == "Talk", "Talk button appears next to Tilde")
	var talk_btn: Dictionary = t._buttons.filter(func(b): return b["id"] == "use")[0]
	var c: Vector2 = t._button_center(talk_btn)
	await _touch(1, c, true)
	await _touch(1, c, false)
	ok(await until(func(): return main.dialogue.active, 2.0), "Tapping Talk opens the conversation")
	await talk(3)
	# Attack button presses the same action as the keyboard.
	var atk: Dictionary = t._buttons.filter(func(b): return b["id"] == "attack")[0]
	for e in get_tree().get_nodes_in_group("enemy"):
		e.queue_free()  # the Act 1 training shade could interrupt the swing
	main._training_timer = 999.0
	await frames(15)
	p.state = "idle"
	await _touch(2, t._button_center(atk), true)
	ok(p.state == "attack", "Attack button swings the sword")
	await _touch(2, t._button_center(atk), false)
	ok(t.enabled and not InputMap.action_get_events("attack_light").any(func(e): return e is InputEventMouseButton), "First touch enables touch mode; taps don't double as mouse-click attacks")


func _finish() -> void:
	print("\n%d passed, %d failed" % [passes, failures.size()])
	for f in failures:
		print("  FAILED: ", f)
	WorldState.delete_save()
	get_tree().quit(1 if failures.size() > 0 else 0)
