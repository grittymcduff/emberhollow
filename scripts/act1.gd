extends Node
## Act 1, part 1: the South Road to Thistlewick and Mossreach Woods.
##
## Flow: from Day 2 the south gate lets the Keeper set out once a day. In
## Thistlewick, Wren asks for help; in the woods, a clearing of shades opens
## the first thorns, a fire puzzle (smallest flame to tallest) opens the
## second and finds Pip, and the Hollow Stag waits in the ring of stones.
## Beat it and it kneels: Spare or Consume, each with lasting effects. An
## arch of embers takes the Keeper home at dusk. Mossreach iron (from chests
## and Pip) lets Bram reforge the sword in Emberhollow.
##
## Progress lives in WorldState flags/counters, so it saves with the game.

const Mossreach := preload("res://scripts/world/mossreach.gd")
const Looks := preload("res://scripts/world/looks.gd")
const ShadeScript := preload("res://scripts/shade.gd")
const HOME_FROM_ROAD := Vector3(0, 0, 19.5)

var main
var region := "village"
var a: Dictionary = {}
var wren: Node3D
var pip: Node3D
var bram: Node3D
var stag
var checkpoint := Mossreach.ARRIVAL
var c1_active := false
var boss_active := false
var _brazier_next := 0
var _boss_ui: CanvasLayer
var _boss_bar: ProgressBar


func setup(m) -> void:
	main = m
	a = Mossreach.build(main)
	wren = main._npc(Looks.wren(), Mossreach.at(a["wren_pos"]), "Wren", -PI * 0.5)
	pip = main._npc(Looks.pip(), Mossreach.at(a["pip_pos"]), "Pip", PI * 0.5)
	bram = main._npc(Looks.bram(), Vector3(5.6, 0, 0.4), "Bram, the smith", -PI * 0.5)
	_build_boss_ui()


# --- Interactables (merged into main's list) -----------------------------------------

func interactables() -> Array:
	var list := [
		{"node": bram, "radius": 2.6, "prompt": "Talk to Bram, the smith",
			"when": func(): return main.stage == "act1" and region == "village", "do": func(): main.dialogue.start("bram_forge")},
		{"node": wren, "radius": 2.6, "prompt": "Talk to Wren",
			"when": func(): return region == "mossreach",
			"do": func(): main.dialogue.start("wren_waiting" if WorldState.get_flag("wren_met") else "wren_intro")},
		{"node": pip, "radius": 2.4, "prompt": "Talk to the frightened young man",
			"when": func(): return region == "mossreach" and pip.visible, "do": func(): main.dialogue.start("pip_found")},
		{"node": a["tablet"], "radius": 2.2, "prompt": "Read the mossy tablet",
			"when": func(): return region == "mossreach", "do": func(): main.dialogue.start("mossreach_tablet")},
		{"node": a["chest1"], "radius": 2.0, "prompt": "Open the chest",
			"when": func(): return region == "mossreach" and not WorldState.get_flag("mr_chest1"), "do": func(): _open_chest("mr_chest1", 1)},
		{"node": a["chest2"], "radius": 2.0, "prompt": "Open the chest",
			"when": func(): return region == "mossreach" and WorldState.get_flag("mr_puzzle") and not WorldState.get_flag("mr_chest2"),
			"do": func(): _open_chest("mr_chest2", 2)},
		{"node": a["exit"], "radius": 2.6, "prompt": "Step through the ember arch (go home)",
			"when": func(): return region == "mossreach" and a["exit"].visible, "do": func(): travel_home()},
		{"node": _marker(a["gate_home"]), "radius": 3.0, "prompt": "Head back up the South Road (go home)",
			"when": func(): return region == "mossreach" and not boss_active, "do": func(): travel_home()},
	]
	for b in a["braziers"]:
		list.append({"node": b, "radius": 2.0, "prompt": "Kindle the brazier",
			"when": func(): return region == "mossreach" and not WorldState.get_flag("mr_puzzle") and not b.get_meta("lit", false),
			"do": func(): _kindle(b)})
	return list


func _marker(local: Vector3) -> Node3D:
	var n := Node3D.new()
	main.add_child(n)
	n.global_position = Mossreach.at(local)
	return n


# --- Travel ---------------------------------------------------------------------------

func travel_to_mossreach() -> void:
	if main.busy:
		return
	main.busy = true
	WorldState.set_flag("outed_today", true)
	Sfx.play("door")
	await main.hud.fade_out()
	region = "mossreach"
	_reset_visit()
	checkpoint = Mossreach.ARRIVAL
	main.player.respawn(Mossreach.at(Mossreach.ARRIVAL))
	_bring_fox()
	main.set_region_mood("mossreach")
	main._snap_camera()
	await main.hud.fade_in()
	main.busy = false
	main.hud.toast("Thistlewick, at the edge of Mossreach.")
	update_objective()


func travel_home() -> void:
	if main.busy:
		return
	main.busy = true
	await main.hud.fade_out()
	_clear_enemies()
	region = "village"
	boss_active = false
	_boss_ui.visible = false
	main.player.respawn(HOME_FROM_ROAD)
	_bring_fox()
	main.set_region_mood("village")
	main._snap_camera()
	await main.hud.fade_in()
	main.busy = false
	main.hud.toast("Home by dusk. The Hearth is glad of you.")
	update_objective()


func _bring_fox() -> void:
	if main.fox.mode == "follow":
		main.fox.global_position = main.player.global_position + Vector3(1.1, 0, 1.0)
		main.fox.reset_physics_interpolation()


## Sets the region up for a fresh visit from saved progress.
func _reset_visit() -> void:
	_clear_enemies()
	c1_active = false
	boss_active = false
	_set_bramble(a["b1"], not WorldState.get_flag("mr_c1"))
	_set_bramble(a["b2"], not WorldState.get_flag("mr_puzzle"))
	_set_bramble(a["b3"], false)
	_brazier_next = 0
	var solved: bool = WorldState.get_flag("mr_puzzle") == true
	for b in a["braziers"]:
		_light(b, solved)
	pip.visible = not (WorldState.get_flag("pip_sent_home") or WorldState.get_flag("pip_left"))
	a["exit"].visible = WorldState.get_flag("stag_fate") != null
	a["chest1"].visible = true


func _clear_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		e.queue_free()
	if is_instance_valid(stag):
		stag.queue_free()
	stag = null


# --- Per-frame triggers ----------------------------------------------------------------

func _process(_delta: float) -> void:
	if region != "mossreach" or main.busy:
		return
	var p: Vector3 = main.player.global_position - Mossreach.ORIGIN
	# Clearing 1: shades boil out of the thorns.
	if not c1_active and not WorldState.get_flag("mr_c1") and p.z < 11.0:
		c1_active = true
		checkpoint = Vector3(0, 0, 14)
		for spec in [[Vector3(-3, 0, -6), "mossnub"], [Vector3(3, 0, -6), "mossnub"], [Vector3(0, 0, -7.5), "shade"], [Vector3(1.5, 0, -8.5), "wisp"]]:
			var s = main.spawn_shade(Mossreach.at(Mossreach.C1 + spec[0]), spec[1])
			s.defeated.connect(_on_c1_shade)
		main.hud.toast("Shade-touched creatures! Drive them off to open the thorns.")
		update_objective()
	if WorldState.get_flag("mr_c1") and p.z < -4.0:
		checkpoint = Vector3(0, 0, -5)
	# Clearing 3: the Hollow Stag.
	if not boss_active and WorldState.get_flag("stag_fate") == null and p.z < -32.0:
		_start_boss()
	if boss_active and is_instance_valid(stag):
		_boss_bar.value = stag.hp / stag.max_hp * 100.0


func _on_c1_shade(_s, _how) -> void:
	await get_tree().process_frame
	var left := get_tree().get_nodes_in_group("enemy").size()
	if left == 0 and region == "mossreach":
		WorldState.set_flag("mr_c1")
		c1_active = false
		_set_bramble(a["b1"], false)
		main.hud.toast("The thorns shrink back from your ember.")
		update_objective()


# --- The brazier puzzle ----------------------------------------------------------------

func _brazier_order() -> Array:
	var list: Array = a["braziers"].duplicate()
	list.sort_custom(func(x, y): return float(x.get_meta("height")) < float(y.get_meta("height")))
	return list


func _kindle(b: Node3D) -> void:
	var order := _brazier_order()
	if order[_brazier_next] == b:
		_light(b, true)
		Sfx.play("ui")
		_brazier_next += 1
		if _brazier_next >= order.size():
			WorldState.set_flag("mr_puzzle")
			_set_bramble(a["b2"], false)
			main.hud.toast("The three flames roar together. The thorns burn away.")
			checkpoint = Vector3(0, 0, -24)
			update_objective()
	else:
		for x in a["braziers"]:
			_light(x, false)
		_brazier_next = 0
		Sfx.play("hurt")
		main.hud.toast("The flames gutter out... and something stirs in the dark.")
		main.spawn_shade(b.global_position + Vector3(0, 0, -2.5), "thornslime")


func _light(b: Node3D, on: bool) -> void:
	b.set_meta("lit", on)
	(b.get_meta("fire") as CPUParticles3D).emitting = on
	(b.get_meta("light") as OmniLight3D).light_energy = 1.6 if on else 0.0


# --- Chests ----------------------------------------------------------------------------

func _open_chest(flag: String, iron: int) -> void:
	WorldState.set_flag(flag)
	WorldState.add_counter("iron", iron)
	Sfx.play("letter")
	main.hud.toast("Found Mossreach iron (x%d). You carry %d." % [iron, WorldState.counter("iron")])


# --- Thorns ----------------------------------------------------------------------------

func _set_bramble(b: Node3D, closed: bool) -> void:
	b.visible = closed
	for c in b.get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", not closed)


# --- The Hollow Stag ---------------------------------------------------------------------

func _start_boss() -> void:
	boss_active = true
	checkpoint = Vector3(0, 0, -27)
	_set_bramble(a["b3"], true)
	stag = ShadeScript.new()
	stag.variant = "stag"
	main.add_child(stag)
	stag.global_position = Mossreach.at(a["boss_pos"])
	stag.target = main.player
	stag.summon.connect(_on_stag_summon)
	stag.defeated.connect(_on_stag_decided)
	_boss_ui.visible = true
	main.hud.toast("The Hollow Stag rises from the stones.")
	update_objective()


func _on_stag_summon(at: Vector3) -> void:
	main.hud.toast("The Stag bellows, and shades answer.")
	main.spawn_shade(at + Vector3(-3, 0, 1.5), "mossnub_elder")
	main.spawn_shade(at + Vector3(3, 0, 1.5), "wisp")


func _on_stag_decided(_s, how: String) -> void:
	boss_active = false
	_boss_ui.visible = false
	for e in get_tree().get_nodes_in_group("enemy"):
		if e != stag and e.is_alive():
			e._die("killed")
	await get_tree().create_timer(0.9).timeout
	main.dialogue.start("stag_spared" if how in ["spare", "spared"] else "stag_consumed")


## Called by dialogue effects ("event stag_done") and the forge.
func on_event(id: String) -> void:
	match id:
		"travel_mossreach":
			if main.dialogue.active:
				await main.dialogue.finished
			travel_to_mossreach()
		"stag_done":
			_set_bramble(a["b3"], false)
			a["exit"].visible = true
			_apply_unlocks()
			update_objective()
		"sword_upgraded":
			apply_gear()
			Sfx.play("parry")
			main.hud.toast("Your sword is reforged. Strikes hit harder.")
			update_objective()


## Gear effects that come from progress: the reforged sword, the Stag's gift.
func apply_gear() -> void:
	_apply_unlocks()
	var lvl := WorldState.counter("sword_level")
	main.player.sword_glow(lvl, WorldState.has_unlock("hollow_fang"))


func _apply_unlocks() -> void:
	var p = main.player
	p.max_hp = 125.0 if WorldState.has_unlock("antler_charm") else 100.0
	p.hp = minf(p.hp, p.max_hp)
	p.sword_glow(WorldState.counter("sword_level"), WorldState.has_unlock("hollow_fang"))


func on_player_died() -> void:
	main.busy = true
	main.hud.toast("Your ember gutters... and catches again.")
	await main.hud.fade_out(0.8)
	if boss_active:
		_clear_enemies()
		boss_active = false
		_boss_ui.visible = false
		_set_bramble(a["b3"], false)
	elif c1_active:
		for e in get_tree().get_nodes_in_group("enemy"):
			e.global_position = Mossreach.at(Mossreach.C1 + Vector3(randf_range(-3, 3), 0, -6))
	main.player.respawn(Mossreach.at(checkpoint))
	_bring_fox()
	main._snap_camera()
	await main.hud.fade_in(0.8)
	main.busy = false
	update_objective()


# --- Objectives --------------------------------------------------------------------------

func update_objective() -> void:
	main.hud.set_objective(objective_text())


func objective_text() -> String:
	var day := WorldState.day
	if region == "village":
		if WorldState.get_flag("stag_fate") != null:
			if WorldState.counter("sword_level") < 1 and WorldState.counter("iron") >= 3:
				return "Day %d. Bring your Mossreach iron to Bram at the smithy, east of the Hearth." % day
			if WorldState.get_flag("outed_today"):
				return "Day %d. Mossreach is quiet. Go home and sleep; letters may come in the morning." % day
			return "Day %d. Act 1, part 1 complete. Visit Thistlewick, see Bram, or rest. More roads open soon." % day
		if WorldState.get_flag("outed_today"):
			if WorldState.counter("iron") >= 3 and WorldState.counter("sword_level") < 1:
				return "Day %d. Bram can reforge your sword with that iron. Then go home and sleep." % day
			return "Day %d. You've been out today. Talk to folk, or go home and sleep." % day
		return "Day %d. The South Road is open: set out through the south gate for Thistlewick." % day
	if boss_active:
		return "Face the Hollow Stag. Break it, and decide its fate."
	if WorldState.get_flag("stag_fate") != null:
		return "The ring is quiet. Step through the ember arch to go home."
	if not WorldState.get_flag("wren_met"):
		return "Find someone in Thistlewick who can tell you what's wrong."
	if not WorldState.get_flag("mr_c1"):
		return "Follow the stones into Mossreach Woods." if not c1_active else "Drive off the shades to open the thorns."
	if not WorldState.get_flag("mr_puzzle"):
		return "Kindle the three braziers in the right order. The tablet holds a clue."
	return "Past the thorns, the ring of stones. The Hollow Stag waits."


# --- Boss bar ------------------------------------------------------------------------------

func _build_boss_ui() -> void:
	_boss_ui = CanvasLayer.new()
	_boss_ui.layer = 6
	add_child(_boss_ui)
	var box := VBoxContainer.new()
	box.anchor_left = 0.3
	box.anchor_right = 0.7
	box.anchor_top = 0.11
	box.anchor_bottom = 0.11
	box.offset_bottom = 48
	_boss_ui.add_child(box)
	var l := Label.new()
	l.text = "The Hollow Stag"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", Color(0.95, 0.78, 1.0))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 6)
	box.add_child(l)
	_boss_bar = ProgressBar.new()
	_boss_bar.show_percentage = false
	_boss_bar.custom_minimum_size = Vector2(0, 14)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.62, 0.3, 0.85)
	_boss_bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.05, 0.1, 0.8)
	_boss_bar.add_theme_stylebox_override("background", bg)
	box.add_child(_boss_bar)
	_boss_ui.visible = false
