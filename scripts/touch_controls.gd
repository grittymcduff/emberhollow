extends CanvasLayer
## On-screen touch controls for phones and tablets.
## Left half: a floating joystick (touch anywhere there and drag).
## Right side: Attack, Heavy, Dodge, Parry and Art buttons, plus context
## buttons (Talk/Use, Spare, Consume) that appear when they apply.
## Every button just presses the same input action as the keyboard, so the
## game code doesn't know or care where the input came from.

const STICK_RADIUS := 110.0
const KNOB_RADIUS := 48.0
const DEADZONE := 0.18

var enabled := false
var main: Node

var _pad: Control
var _stick_touch := -1
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _button_touch := {}       # touch index -> button id
var _buttons: Array = []      # {id, action, label, pos(Vector2 from bottom-right), r, context}
var _context := {"use": "", "spare": false}
var _font: Font


var side_mode := false


func _ready() -> void:
	layer = 8
	_pad = Control.new()
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.anchor_right = 1.0
	_pad.anchor_bottom = 1.0
	_pad.draw.connect(_draw_pad)
	add_child(_pad)
	_font = ThemeDB.fallback_font
	# Positions are offsets from the bottom-right corner, in 1280x720 UI units.
	_buttons = [
		{"id": "attack", "action": "attack_light", "label": "Attack", "pos": Vector2(-130, -140), "r": 74.0, "context": ""},
		{"id": "heavy", "action": "attack_heavy", "label": "Heavy", "pos": Vector2(-290, -90), "r": 52.0, "context": ""},
		{"id": "dodge", "action": "dodge", "label": "Dodge", "pos": Vector2(-100, -310), "r": 52.0, "context": ""},
		{"id": "parry", "action": "parry", "label": "Parry", "pos": Vector2(-250, -245), "r": 52.0, "context": ""},
		{"id": "art", "action": "art", "label": "Art", "pos": Vector2(-90, -450), "r": 42.0, "context": ""},
		{"id": "use", "action": "interact", "label": "Talk", "pos": Vector2(-430, -110), "r": 56.0, "context": "use"},
		{"id": "consume", "action": "consume", "label": "Consume", "pos": Vector2(-430, -250), "r": 50.0, "context": "spare"},
		{"id": "jump", "action": "jump", "label": "Jump", "pos": Vector2(-280, -400), "r": 60.0, "context": "side"},
	]
	enabled = DisplayServer.is_touchscreen_available()
	_pad.visible = enabled
	if enabled:
		# On touch screens a tap must not also count as a left click (= attack).
		Controls.remove_mouse_bindings()


func is_mobile() -> bool:
	return OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("android") or OS.has_feature("ios")


## Called by main every frame with the HUD prompt, so context buttons can appear.
func set_context(prompt: String, spare_possible: bool) -> void:
	var use_label := ""
	if not spare_possible and prompt.begins_with("[E] "):
		var p := prompt.substr(4)
		use_label = "Talk" if p.begins_with("Talk") else ("Sleep" if p.contains("sleep") else "Use")
	_context = {"use": use_label, "spare": spare_possible}
	_pad.queue_redraw()


func _visible_now() -> bool:
	return enabled and not (main and main.player and main.player.input_locked)


func _button_center(b: Dictionary) -> Vector2:
	var size := _pad.get_viewport_rect().size
	return size + b["pos"]


func _button_active(b: Dictionary) -> bool:
	match b["context"]:
		"use":
			return _context["use"] != "" or _context["spare"]
		"spare":
			return _context["spare"]
		"side":
			return side_mode
	return true


func _button_label(b: Dictionary) -> String:
	if b["id"] == "use":
		return "Spare" if _context["spare"] else _context["use"]
	return b["label"]


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not enabled:
		enabled = true
		Controls.remove_mouse_bindings()
	if not _visible_now():
		if _stick_touch != -1 or not _button_touch.is_empty():
			_release_all()
		_pad.visible = enabled and false
		return
	_pad.visible = true
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		if event.index == _stick_touch:
			_stick_pos = event.position
			_apply_stick()
			_pad.queue_redraw()


func _on_touch(e: InputEventScreenTouch) -> void:
	if e.pressed:
		for b in _buttons:
			if _button_active(b) and e.position.distance_to(_button_center(b)) <= float(b["r"]) * 1.15:
				_button_touch[e.index] = b["id"]
				Input.action_press(b["action"])
				_pad.queue_redraw()
				get_viewport().set_input_as_handled()
				return
		if _stick_touch == -1 and e.position.x < _pad.get_viewport_rect().size.x * 0.5:
			_stick_touch = e.index
			_stick_origin = e.position
			_stick_pos = e.position
			_apply_stick()
			_pad.queue_redraw()
			get_viewport().set_input_as_handled()
	else:
		if e.index == _stick_touch:
			_stick_touch = -1
			_stick_pos = _stick_origin
			_apply_stick()
		elif _button_touch.has(e.index):
			var id: String = _button_touch[e.index]
			_button_touch.erase(e.index)
			for b in _buttons:
				if b["id"] == id:
					_release_later(b["action"])
		_pad.queue_redraw()


## Hold a tapped button for at least 50 ms so even a very quick tap
## is seen by the game's physics step (which runs 60 times a second).
func _release_later(action: String) -> void:
	await get_tree().create_timer(0.05).timeout
	if not _button_touch.values().any(func(id): return _action_of(id) == action):
		Input.action_release(action)


func _action_of(id: String) -> String:
	for b in _buttons:
		if b["id"] == id:
			return b["action"]
	return ""


func _apply_stick() -> void:
	var v := Vector2.ZERO
	if _stick_touch != -1:
		v = (_stick_pos - _stick_origin) / STICK_RADIUS
		if v.length() > 1.0:
			v = v.normalized()
		if v.length() < DEADZONE:
			v = Vector2.ZERO
	_set_axis("move_left", maxf(0.0, -v.x))
	_set_axis("move_right", maxf(0.0, v.x))
	# Side-scrolling: the stick only walks; the Jump button jumps.
	_set_axis("move_up", 0.0 if side_mode else maxf(0.0, -v.y))
	_set_axis("move_down", 0.0 if side_mode else maxf(0.0, v.y))


func _set_axis(action: String, strength: float) -> void:
	if strength > 0.0:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _release_all() -> void:
	_stick_touch = -1
	_apply_stick()
	for idx in _button_touch:
		for b in _buttons:
			if b["id"] == _button_touch[idx]:
				Input.action_release(b["action"])
	_button_touch.clear()


func _process(_delta: float) -> void:
	var show := _visible_now()
	if _pad.visible != show:
		_pad.visible = show
		if not show:
			_release_all()


func _draw_pad() -> void:
	var size := _pad.get_viewport_rect().size
	# Joystick: drawn where the thumb went down, or resting bottom-left.
	var origin := _stick_origin if _stick_touch != -1 else Vector2(190, size.y - 170)
	var knob := _stick_pos if _stick_touch != -1 else origin
	if knob.distance_to(origin) > STICK_RADIUS:
		knob = origin + (knob - origin).normalized() * STICK_RADIUS
	_pad.draw_circle(origin, STICK_RADIUS, Color(0.1, 0.04, 0.06, 0.35))
	_pad.draw_arc(origin, STICK_RADIUS, 0, TAU, 48, Color(1.0, 0.8, 0.5, 0.55), 3.0)
	_pad.draw_circle(knob, KNOB_RADIUS, Color(1.0, 0.78, 0.45, 0.55))
	for b in _buttons:
		if not _button_active(b):
			continue
		var c := _button_center(b)
		var held := _button_touch.values().has(b["id"])
		var fill := Color(0.85, 0.55, 0.25, 0.75) if held else Color(0.12, 0.05, 0.07, 0.5)
		if b["context"] != "":
			fill = Color(0.95, 0.72, 0.3, 0.8) if held else Color(0.55, 0.32, 0.12, 0.6)
		_pad.draw_circle(c, b["r"], fill)
		_pad.draw_arc(c, b["r"], 0, TAU, 40, Color(1.0, 0.82, 0.5, 0.85), 3.0)
		var text := _button_label(b)
		var fs := 22 if float(b["r"]) >= 60.0 else 17
		var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		_pad.draw_string(_font, c + Vector2(-w * 0.5, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.95, 0.85))
