extends CanvasLayer
## Data-driven dialogue runner. Conversations live in data/dialogue/*.json.
## Each node can have: speaker, text, variants [{if, text}], effects, next,
## and options [{text, tag, weight, show_if, requires, locked_hint, effects, next}].

signal finished(conversation_id: String)

const UI := preload("res://scripts/ui_style.gd")
const DATA_PATH := "res://data/dialogue/prologue.json"

var conversations: Dictionary = {}
var active := false
var current_node_id := ""
var current_conversation := ""

var _conv_id := ""
var _conv: Dictionary = {}
var _node: Dictionary = {}
var _input_delay := 0.0
var _panel: PanelContainer
var _speaker: Label
var _text: RichTextLabel
var _options: VBoxContainer
var _continue: Button
var _portrait: TextureRect
var _portrait_frame: PanelContainer

## Speaker name -> portrait file in assets/art. A node can override with "portrait".
const PORTRAITS := {
	"Elder Rowan": "portrait_rowan",
	"Old Tilde": "portrait_tilde",
	"Wren": "portrait_wren",
	"Pip": "portrait_pip",
	"Bram": "portrait_bram",
	"Keeper": "portrait_keeper",
}


func _ready() -> void:
	layer = 10
	conversations = WorldState.load_json(DATA_PATH)
	conversations.merge(WorldState.load_json("res://data/dialogue/act1.json"))
	_build()
	_panel.visible = false


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UI.panel_style())
	add_child(_panel)
	UI.place(_panel, 0.1, 0.6, 0.9, 0.97)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_panel.add_child(row)
	_portrait_frame = PanelContainer.new()
	var frame := UI.panel_style(1.0)
	frame.set_content_margin_all(3)
	frame.set_corner_radius_all(8)
	_portrait_frame.add_theme_stylebox_override("panel", frame)
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_portrait_frame)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(190, 190)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait_frame.add_child(_portrait)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	_speaker = UI.label("", 22, UI.GOLD)
	v.add_child(_speaker)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2(0, 56)
	_text.add_theme_font_size_override("normal_font_size", 20)
	_text.add_theme_color_override("default_color", UI.CREAM)
	v.add_child(_text)
	_options = VBoxContainer.new()
	v.add_child(_options)
	_continue = Button.new()
	_continue.text = "Continue  [E]"
	_continue.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_continue.flat = true
	_continue.pressed.connect(advance)
	v.add_child(_continue)


func start(conv_id: String) -> void:
	if not conversations.has(conv_id):
		push_error("No conversation: " + conv_id)
		finished.emit(conv_id)
		return
	_conv_id = conv_id
	current_conversation = conv_id
	_conv = conversations[conv_id]
	active = true
	_panel.visible = true
	_input_delay = 0.2
	_go(str(_conv.get("start", "start")))


func _go(node_id: String) -> void:
	var nodes: Dictionary = _conv.get("nodes", {})
	if node_id == "end" or not nodes.has(node_id):
		_close()
		return
	current_node_id = node_id
	_node = nodes[node_id]
	WorldState.apply_all(_node.get("effects", []))
	_speaker.text = str(_node.get("speaker", ""))
	_speaker.visible = _speaker.text != ""
	_set_portrait(str(_node.get("portrait", PORTRAITS.get(_speaker.text, ""))))
	_text.text = _pick_text(_node)
	for c in _options.get_children():
		_options.remove_child(c)
		c.queue_free()
	var opts: Array = _node.get("options", [])
	_continue.visible = opts.is_empty()
	if opts.is_empty():
		_continue.grab_focus()
		return
	var first: Button = null
	var n := 0
	for o in opts:
		if not WorldState.check_all(o.get("show_if", [])):
			continue
		n += 1
		var ok := WorldState.check_all(o.get("requires", []))
		var b := Button.new()
		b.text = "%d.  %s" % [n, _option_label(o, ok)]
		b.disabled = not ok
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_color_override("font_color", _tag_color(o))
		b.add_theme_color_override("font_focus_color", _tag_color(o).lightened(0.3))
		b.add_theme_color_override("font_hover_color", _tag_color(o).lightened(0.3))
		b.pressed.connect(_choose.bind(o))
		_options.add_child(b)
		if ok and first == null:
			first = b
	if first:
		first.grab_focus()


func _set_portrait(art: String) -> void:
	if art == "":
		_portrait_frame.visible = false
		return
	_portrait.texture = load("res://assets/art/%s.jpg" % art)
	_portrait_frame.visible = true


func _pick_text(node: Dictionary) -> String:
	for v in node.get("variants", []):
		if WorldState.check_all(v.get("if", [])):
			return str(v.get("text", ""))
	return str(node.get("text", ""))


func _option_label(o: Dictionary, ok: bool) -> String:
	var s := ""
	var weight := str(o.get("weight", ""))
	if weight == "defining":
		s += ">> "
	elif weight == "major":
		s += "> "
	var tag := str(o.get("tag", ""))
	if tag != "":
		s += "[%s] " % tag
	s += str(o.get("text", ""))
	if weight == "defining":
		s += "   (Defining choice)"
	elif weight == "major":
		s += "   (Major choice)"
	if not ok:
		s += "   - requires %s" % str(o.get("locked_hint", "a different path"))
	return s


func _tag_color(o: Dictionary) -> Color:
	match str(o.get("tag", "")):
		"Lumen":
			return UI.GOLD
		"Umbral":
			return UI.VIOLET
	return UI.CREAM


func _choose(o: Dictionary) -> void:
	if not active:
		return
	WorldState.apply_all(o.get("effects", []))
	_go(str(o.get("next", "end")))


func advance() -> void:
	if active and _continue.visible:
		_go(str(_node.get("next", "end")))


## Picks the nth visible, enabled option (1-based). Used by number keys and tests.
func choose_index(i: int) -> bool:
	var buttons := _options.get_children()
	if i < 1 or i > buttons.size():
		return false
	var b: Button = buttons[i - 1]
	if b.disabled:
		return false
	b.pressed.emit()
	return true


func has_options() -> bool:
	return _options.get_child_count() > 0


func _close() -> void:
	active = false
	_panel.visible = false
	finished.emit(_conv_id)


func _process(delta: float) -> void:
	if not active:
		return
	_input_delay -= delta
	if _input_delay > 0.0:
		return
	if _continue.visible and Input.is_action_just_pressed("interact"):
		advance()


func _unhandled_input(event: InputEvent) -> void:
	if not active or _input_delay > 0.0:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k >= KEY_1 and k <= KEY_4:
			if choose_index(k - KEY_1 + 1):
				get_viewport().set_input_as_handled()
