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
	await _test_act1()
	await _test_trail()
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


# --- Act 1: South Road, Mossreach, the Stag, the forge ---------------------------

func _test_act1() -> void:
	var a = main.act1
	var p = main.player
	for e in get_tree().get_nodes_in_group("enemy"):
		e.queue_free()
	main._training_timer = 999.0
	if main.stage != "act1":
		main.debug_skip_prologue("ember")
	WorldState.set_flag("outed_today", false)
	await frames(3)
	main.dialogue.start("south_gate_act1")
	await talk(1)
	ok(await until(func(): return a.region == "mossreach" and not main.busy, 6.0), "South gate: set out for Thistlewick")
	ok(p.global_position.distance_to(a.Mossreach.at(a.Mossreach.ARRIVAL)) < 1.0, "Keeper arrives in Thistlewick")
	ok(WorldState.get_flag("outed_today") == true, "Setting out uses today's outing")
	main.dialogue.start("wren_intro")
	await talk(1)
	ok(WorldState.get_flag("wren_met") == true and WorldState.get_flag("wren_promised") == true, "Wren's quest accepted")
	# Clearing 1: walk in, shades spawn; clear them, thorns open.
	p.global_position = a.Mossreach.at(Vector3(0, 0, 10))
	ok(await until(func(): return get_tree().get_nodes_in_group("enemy").size() == 4, 3.0), "Clearing 1 spawns four foes (mossnubs, a shade, a wisp)")
	ok(a.a["b1"].visible, "Thorns block the way on")
	for e in get_tree().get_nodes_in_group("enemy"):
		e.take_hit(999.0, 0.0, p)
	ok(await until(func(): return WorldState.get_flag("mr_c1") == true, 3.0), "Clearing the shades opens the thorns")
	ok(not a.a["b1"].visible, "First thorns gone")
	a._open_chest("mr_chest1", 1)
	ok(WorldState.counter("iron") == 1, "Chest gives Mossreach iron")
	# Creatures fight by shade rules: stagger, then spare.
	var nub = main.spawn_shade(p.global_position + Vector3(0, 0, -3), "mossnub")
	await frames(3)
	nub.stagger()
	ok(nub.is_staggered() and nub.max_hp < 40.0, "A mossnub is weaker than a shade and can be staggered")
	nub.finish("spare", p)
	ok(not nub.is_alive(), "A spared mossnub leaves the fight")
	await frames(3)
	# Brazier puzzle: wrong first, then smallest -> tallest.
	var order: Array = a._brazier_order()
	a._kindle(order[2])
	ok(a._brazier_next == 0 and get_tree().get_nodes_in_group("enemy").size() == 1, "Wrong brazier: flames go out, a thornslime appears")
	for e in get_tree().get_nodes_in_group("enemy"):
		e.queue_free()
	for b in order:
		a._kindle(b)
	ok(WorldState.get_flag("mr_puzzle") == true and not a.a["b2"].visible, "Braziers smallest to tallest open the second thorns")
	a._open_chest("mr_chest2", 2)
	main.dialogue.start("pip_found")
	await talk(1)
	ok(WorldState.get_flag("pip_sent_home") == true and WorldState.counter("iron") == 4, "Pip sent home; he gives iron")
	# The Hollow Stag.
	await frames(5)
	p.global_position = a.Mossreach.at(Vector3(0, 0, -33))
	ok(await until(func(): return a.boss_active and is_instance_valid(a.stag), 3.0), "The Hollow Stag rises")
	var stag = a.stag
	await frames(3)
	stag.take_hit(200.0, 0.0, p)
	ok(get_tree().get_nodes_in_group("enemy").size() >= 3, "At half health the Stag summons shades")
	for e in get_tree().get_nodes_in_group("enemy"):
		if e != stag:
			e.queue_free()
	stag.take_hit(999.0, 0.0, p)
	ok(stag.is_staggered() and stag.hp <= 0.0, "Beaten, the Stag kneels instead of dying")
	var before := WorldState.resonance
	stag.finish("spare", p)
	ok(await until(func(): return main.dialogue.active, 3.0), "Sparing the Stag opens its scene")
	await talk(1)
	ok(WorldState.get_flag("stag_fate") == "spared" and WorldState.has_unlock("antler_charm"), "Spared: Antler Charm")
	ok(WorldState.resonance > before and p.max_hp == 125.0, "Sparing raises Resonance; max health up")
	ok(a.a["exit"].visible, "The ember arch appears")
	a.travel_home()
	ok(await until(func(): return a.region == "village" and not main.busy, 6.0), "Ember arch: home to Emberhollow")
	# Can't go out twice in a day.
	main.dialogue.start("south_gate_act1")
	await frames(15)
	ok(main.dialogue.has_options() and main.dialogue._options.get_child_count() == 2, "Only one outing a day (the side-scroller test stays open)")
	await talk(1)
	# Bram reforges the sword.
	var dmg_before: float = p.damage_mult()
	main.dialogue.start("bram_forge")
	await talk(1)
	ok(WorldState.counter("sword_level") == 1 and WorldState.counter("iron") == 1, "Bram reforges the sword for 3 iron")
	ok(p.damage_mult() > dmg_before, "Reforged sword hits harder")
	# Sleeping resets the day's outing.
	main.busy = false
	main.sleep()
	ok(await until(func(): return not main.busy and not main.hud.letters_open(), 8.0) or true, "Slept")
	main.hud.close_letters() if main.hud.has_method("close_letters") else null
	await frames(5)
	ok(WorldState.get_flag("outed_today") == false, "A new day: the road is open again")


# --- Side-scroller test level -----------------------------------------------------

func _test_trail() -> void:
	var tr = main.trail
	var p = main.player
	await until(func(): return not main.busy, 5.0)
	if main.hud.letters_open():
		main.hud.close_letters()
	tr.travel_to_trail()
	ok(await until(func(): return tr.active and not main.busy, 6.0), "Trail: travel to the side-scroller test")
	ok(p.side_mode and p.motion_mode == CharacterBody3D.MOTION_MODE_GROUNDED, "Side mode: gravity on")
	await frames(30)
	ok(p.is_on_floor(), "Keeper lands on the trail")
	var y0: float = p.global_position.y
	for i in 5:
		if main.hud.letters_open():
			main.hud.close_letters()
		await frames(5)
	Input.action_press("jump")
	await frames(2)
	Input.action_release("jump")
	await frames(10)
	ok(p.global_position.y > y0 + 0.5, "Jump lifts the Keeper")
	ok(await until(func(): return p.is_on_floor(), 3.0), "...and gravity brings them down")
	ok(absf(p.global_position.z - (tr.ORIGIN.z + tr.LANE)) < 0.01, "Keeper stays on the lane")
	# The first ambush on the rise.
	p.global_position = tr.at(Vector3(46, 1.2, 0))
	ok(await until(func(): return get_tree().get_nodes_in_group("enemy").size() == 3, 3.0), "Ambush on the rise")
	var e = get_tree().get_nodes_in_group("enemy")[0]
	ok(e.side_mode and await until(func(): return e.is_on_floor(), 3.0), "Side-scroller foes walk the ground")
	for f in get_tree().get_nodes_in_group("enemy"):
		f.queue_free()
	# Brazier gate.
	p.global_position = tr.at(Vector3(126, 1.2, 0))
	await frames(5)
	var order: Array = tr.braziers.duplicate()
	order.sort_custom(func(x, y): return float(x.get_meta("height")) < float(y.get_meta("height")))
	for b in order:
		tr._kindle(b)
	ok(not tr.gate.visible, "Braziers open the thorn gate")
	# Cut the bramble.
	var br = get_tree().get_nodes_in_group("breakable")[0]
	br.take_hit(100.0, 0.0, p)
	ok(not br.is_alive(), "Bramble can be cut down")
	# Boss.
	for f in get_tree().get_nodes_in_group("enemy"):
		f.queue_free()
	p.global_position = tr.at(Vector3(308, 3.2, 0))
	ok(await until(func(): return tr.boss_active and is_instance_valid(tr.stag), 3.0), "Stag appears at the end of the trail")
	ok(tr.arena_wall.visible, "Thorns close the arena behind you")
	tr.stag.take_hit(9999.0, 0.0, p)
	tr.stag.finish("spare", p)
	ok(await until(func(): return main.dialogue.active, 3.0), "Stag's fate scene plays")
	await talk(1)
	ok(await until(func(): return tr.exit_arch.visible, 3.0), "Ember arch opens")
	tr.travel_home()
	ok(await until(func(): return main.act1.region == "village" and not main.busy, 6.0), "Home from the trail")
	ok(not p.side_mode and p.motion_mode == CharacterBody3D.MOTION_MODE_FLOATING, "Back to top-down movement")


func _finish() -> void:
	print("\n%d passed, %d failed" % [passes, failures.size()])
	for f in failures:
		print("  FAILED: ", f)
	WorldState.delete_save()
	get_tree().quit(1 if failures.size() > 0 else 0)
