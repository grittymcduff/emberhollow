extends CanvasLayer
## HUD: health / stamina / Ember bars, the Resonance meter, objective, prompts,
## toasts, title screen, title cards, the mailbox and screen fades.

signal new_game_pressed
signal continue_pressed
signal style_pressed
signal trail_pressed

const UI := preload("res://scripts/ui_style.gd")

var _hp: ProgressBar
var _stamina: ProgressBar
var _ember: ProgressBar
var _ward: Label
var _meter: ResonanceMeter
var _day: Label
var _objective: Label
var _hint: Label
var _prompt: Label
var _toasts: VBoxContainer
var _title: Control
var _continue_btn: Button
var _style_btn: Button
var _new_btn: Button
var _card: Control
var _card_title: Label
var _card_sub: Label
var _letters: PanelContainer
var _letters_text: RichTextLabel
var _letters_close: Button
var _fade: ColorRect
var _controls_label: Label
var _rotate: ColorRect
var _touch_mode := false


class ResonanceMeter extends Control:
	var value := 0
	var tier_name := "Twilight"

	func _draw() -> void:
		var w := size.x
		var y0 := 26.0
		var h := 12.0
		draw_rect(Rect2(0, y0, w * 0.5, h), Color(0.45, 0.3, 0.75, 0.9))
		draw_rect(Rect2(w * 0.5, y0, w * 0.5, h), Color(0.95, 0.75, 0.35, 0.9))
		for v in [-75, -30, 30, 75]:
			var x := (float(v) + 100.0) / 200.0 * w
			draw_line(Vector2(x, y0 - 3), Vector2(x, y0 + h + 3), Color(1, 1, 1, 0.7), 1.0)
		var mx := (float(value) + 100.0) / 200.0 * w
		draw_rect(Rect2(mx - 3, y0 - 6, 6, h + 12), Color.WHITE)
		var font := get_theme_default_font()
		draw_string(font, Vector2(0, 18), "Resonance: %s (%d)" % [tier_name, value],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.98, 0.94, 0.86))
		draw_string(font, Vector2(0, y0 + h + 18), "Dark", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.75, 0.6, 1.0))
		draw_string(font, Vector2(w - 34, y0 + h + 18), "Light", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.82, 0.45))


func _ready() -> void:
	layer = 5
	_build_stats()
	_build_meter()
	_objective = UI.label("", 20, UI.CREAM)
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_objective)
	UI.place(_objective, 0.24, 0.02, 0.7, 0.14)
	_hint = UI.label("", 15, Color(0.9, 0.88, 0.8))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	add_child(_hint)
	UI.place(_hint, 0.015, 0.62, 0.3, 0.98)
	_prompt = UI.label("", 20, UI.GOLD)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_prompt)
	UI.place(_prompt, 0.25, 0.52, 0.75, 0.58)
	_toasts = VBoxContainer.new()
	_toasts.alignment = BoxContainer.ALIGNMENT_END
	add_child(_toasts)
	UI.place(_toasts, 0.68, 0.3, 0.985, 0.7)
	_build_letters()
	_build_card()
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	UI.place(_fade, 0, 0, 1, 1)
	_build_title()
	_rotate = ColorRect.new()
	_rotate.color = Color(0.06, 0.02, 0.04, 0.96)
	add_child(_rotate)
	UI.place(_rotate, 0, 0, 1, 1)
	var rl := UI.label("Turn your phone sideways to play Emberhollow.", 30, UI.GOLD)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rotate.add_child(rl)
	UI.place(rl, 0.1, 0.3, 0.9, 0.7)
	_rotate.visible = false


func _bar(color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(240, 16)
	b.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(4)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(4)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", bg)
	return b


func _build_stats() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	add_child(v)
	v.position = Vector2(20, 18)
	v.add_child(UI.label("Health", 14))
	_hp = _bar(Color(0.85, 0.3, 0.3))
	v.add_child(_hp)
	v.add_child(UI.label("Stamina", 14))
	_stamina = _bar(Color(0.45, 0.8, 0.45))
	v.add_child(_stamina)
	v.add_child(UI.label("Ember", 14))
	_ember = _bar(Color(1.0, 0.65, 0.25))
	v.add_child(_ember)
	_ward = UI.label("", 14, UI.GOLD)
	v.add_child(_ward)


func _build_meter() -> void:
	var holder := VBoxContainer.new()
	add_child(holder)
	UI.place(holder, 0.72, 0.02, 0.985, 0.2)
	_meter = ResonanceMeter.new()
	_meter.custom_minimum_size = Vector2(320, 62)
	holder.add_child(_meter)
	_day = UI.label("Day 1", 15)
	holder.add_child(_day)


func _build_letters() -> void:
	_letters = PanelContainer.new()
	_letters.add_theme_stylebox_override("panel", UI.panel_style(0.95))
	add_child(_letters)
	UI.place(_letters, 0.25, 0.14, 0.75, 0.86)
	var v := VBoxContainer.new()
	_letters.add_child(v)
	_letters_text = RichTextLabel.new()
	_letters_text.bbcode_enabled = true
	_letters_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_letters_text.add_theme_font_size_override("normal_font_size", 18)
	_letters_text.add_theme_font_size_override("bold_font_size", 20)
	_letters_text.add_theme_color_override("default_color", UI.CREAM)
	v.add_child(_letters_text)
	_letters_close = Button.new()
	_letters_close.text = "Close  [E]"
	v.add_child(_letters_close)
	_letters.visible = false


func _build_card() -> void:
	_card = VBoxContainer.new()
	_card.alignment = BoxContainer.ALIGNMENT_CENTER
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	UI.place(_card, 0, 0.3, 1, 0.6)
	_card_title = UI.label("", 64, UI.GOLD)
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.add_child(_card_title)
	_card_sub = UI.label("", 26, UI.CREAM)
	_card_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.add_child(_card_sub)
	_card.visible = false


func _build_title() -> void:
	_title = ColorRect.new()
	(_title as ColorRect).color = Color(0.04, 0.01, 0.03, 1.0)
	add_child(_title)
	UI.place(_title, 0, 0, 1, 1)
	# Key art (generated with Gemini) fills the screen behind the menu.
	var art := TextureRect.new()
	art.texture = load("res://assets/art/key_art.jpg")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(art)
	UI.place(art, 0, 0, 1, 1)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.01, 0.03, 0.45)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(shade)
	UI.place(shade, 0.0, 0.0, 0.42, 1.0)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	_title.add_child(v)
	UI.place(v, 0.03, 0.1, 0.4, 0.92)
	var t := UI.label("EMBERHOLLOW", 64, UI.GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var s := UI.label("Prologue prototype  -  The Last Ember", 20)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s)
	_new_btn = Button.new()
	_new_btn.text = "New Game"
	_new_btn.custom_minimum_size = Vector2(0, 44)
	_new_btn.pressed.connect(func(): new_game_pressed.emit())
	v.add_child(_new_btn)
	_continue_btn = Button.new()
	_continue_btn.text = "Continue"
	_continue_btn.custom_minimum_size = Vector2(0, 44)
	_continue_btn.pressed.connect(func(): continue_pressed.emit())
	v.add_child(_continue_btn)
	_style_btn = Button.new()
	_style_btn.text = "Style: HD-2D pixel"
	_style_btn.custom_minimum_size = Vector2(0, 40)
	_style_btn.pressed.connect(func(): style_pressed.emit())
	v.add_child(_style_btn)
	var trail_btn := Button.new()
	trail_btn.text = "Try the side-scroller test level"
	trail_btn.custom_minimum_size = Vector2(0, 40)
	trail_btn.pressed.connect(func(): trail_pressed.emit())
	v.add_child(trail_btn)
	_controls_label = UI.label(
		"WASD / left stick: move     E: talk, spare     Q: consume\n" +
		"J or left click: light attack     K or right click: heavy\n" +
		"Space: dodge     L or Shift: parry (when a shade glows orange)\n" +
		"R: Ember Art     F2: visual style     ` or F1: debug console", 15, Color(0.85, 0.83, 0.78))
	_controls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controls_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_controls_label)


# --- Public API -------------------------------------------------------------------

func _set_game_ui(on: bool) -> void:
	for c in [_hp.get_parent(), _meter.get_parent(), _objective, _hint, _prompt, _toasts]:
		c.visible = on


func set_style_name(n: String) -> void:
	_style_btn.text = "Style: " + n


func show_title(has_save: bool) -> void:
	_title.visible = true
	_set_game_ui(false)
	_continue_btn.disabled = not has_save
	if has_save:
		_continue_btn.grab_focus()
	else:
		_new_btn.grab_focus()


func hide_title() -> void:
	_title.visible = false
	_set_game_ui(true)


func is_title_visible() -> bool:
	return _title.visible


func update_stats(p: Node) -> void:
	_hp.max_value = p.max_hp
	_hp.value = p.hp
	_stamina.max_value = p.max_stamina
	_stamina.value = p.stamina
	_ember.value = p.ember
	_ward.text = ("Ward: %d" % p.ward_charges) if p.ward_charges > 0 else ""


func set_resonance(value: int, tier_name: String) -> void:
	_meter.value = value
	_meter.tier_name = tier_name
	_meter.queue_redraw()


func set_day(day: int) -> void:
	_day.text = "Day %d" % day


func set_objective(text: String) -> void:
	_objective.text = text


func set_hint(text: String) -> void:
	_hint.text = text


func set_prompt(text: String) -> void:
	_prompt.text = text


func toast(text: String) -> void:
	var l := UI.label(text, 17, UI.CREAM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_toasts.add_child(l)
	while _toasts.get_child_count() > 5:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var tw := l.create_tween()
	tw.tween_interval(2.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)


func show_title_card(title: String, sub: String) -> void:
	_card_title.text = title
	_card_sub.text = sub
	_card.modulate.a = 0.0
	_card.visible = true
	var tw := create_tween()
	tw.tween_property(_card, "modulate:a", 1.0, 0.6)
	tw.tween_interval(2.2)
	tw.tween_property(_card, "modulate:a", 0.0, 0.8)
	await tw.finished
	_card.visible = false


## Shows the morning mailbox. Waits until the player closes it.
func show_letters(letters: Array, day: int) -> void:
	if letters.is_empty():
		return
	var parts: PackedStringArray = ["[center][b]Morning mail  -  Day %d[/b][/center]\n" % day]
	for l in letters:
		parts.append("[b]%s[/b]\n[i]From: %s[/i]\n%s\n" % [str(l.get("subject", "")), str(l.get("from", "")), str(l.get("body", ""))])
	_letters_text.text = "\n".join(parts)
	_letters.visible = true
	_letters_close.grab_focus()
	await _letters_close.pressed
	_letters.visible = false


func letters_open() -> bool:
	return _letters.visible


func close_letters() -> void:
	if _letters.visible:
		_letters_close.pressed.emit()


func fade_out(time := 0.6) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, time)
	await tw.finished


func fade_in(time := 0.6) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, time)
	await tw.finished


## Touch screens: swap the keyboard help for touch help.
func set_touch_mode(on: bool) -> void:
	_touch_mode = on
	if on:
		_controls_label.text = "Left thumb: drag anywhere on the left to walk\nRight thumb: Attack, Heavy, Dodge, Parry, Art\nTalk, Spare and Consume buttons appear when you can use them\nTap a choice to pick it in conversations"


func _process(_delta: float) -> void:
	var size := get_viewport().get_visible_rect().size
	_rotate.visible = _touch_mode and size.y > size.x
	if _letters.visible and Input.is_action_just_pressed("interact"):
		close_letters()
