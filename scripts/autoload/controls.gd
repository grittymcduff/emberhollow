extends Node
## Registers the input map at startup: keyboard + mouse and gamepad.

func _ready() -> void:
	_action("move_up", [KEY_W, KEY_UP], [], [[JOY_AXIS_LEFT_Y, -1.0]])
	_action("move_down", [KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]])
	_action("move_left", [KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]])
	_action("move_right", [KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]])
	_action("attack_light", [KEY_J], [JOY_BUTTON_X], [], [MOUSE_BUTTON_LEFT])
	_action("attack_heavy", [KEY_K], [JOY_BUTTON_Y], [], [MOUSE_BUTTON_RIGHT])
	_action("dodge", [KEY_SPACE], [JOY_BUTTON_B])
	_action("parry", [KEY_L, KEY_SHIFT], [JOY_BUTTON_LEFT_SHOULDER])
	_action("art", [KEY_R], [JOY_BUTTON_RIGHT_SHOULDER])
	_action("interact", [KEY_E], [JOY_BUTTON_A])
	_action("consume", [KEY_Q], [JOY_BUTTON_DPAD_LEFT])
	_action("console", [KEY_QUOTELEFT, KEY_F1])
	_action("jump", [KEY_W, KEY_UP], [JOY_BUTTON_DPAD_UP])  # side-scrolling areas only


func _action(action: String, keys: Array, buttons: Array = [], axes: Array = [], mouse: Array = []) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.3)
	for k in keys:
		var ek := InputEventKey.new()
		ek.physical_keycode = k
		InputMap.action_add_event(action, ek)
	for b in buttons:
		var eb := InputEventJoypadButton.new()
		eb.button_index = b
		InputMap.action_add_event(action, eb)
	for a in axes:
		var ea := InputEventJoypadMotion.new()
		ea.axis = a[0]
		ea.axis_value = a[1]
		InputMap.action_add_event(action, ea)
	for m in mouse:
		var em := InputEventMouseButton.new()
		em.button_index = m
		InputMap.action_add_event(action, em)


## On touch screens a tap is also sent as a left click; stop that from attacking.
func remove_mouse_bindings() -> void:
	for action in ["attack_light", "attack_heavy"]:
		for e in InputMap.action_get_events(action):
			if e is InputEventMouseButton:
				InputMap.action_erase_event(action, e)
