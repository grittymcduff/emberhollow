extends CanvasLayer
## Debug console (` or F1). Essential for testing 80 hours of branches:
## set Resonance, flip flags, test conditions, skip ahead, advance days.

const UI := preload("res://scripts/ui_style.gd")
const HELP := """Commands:
  state                      print the whole WorldState
  res <n>                    set Resonance to n (-100..100)
  shift <n>                  change Resonance by n (conviction rules apply)
  flag <name> [value]        set a flag
  rep <faction> <n>          change reputation
  check <condition>          test a condition, e.g. check memory tilde sheltered_fox >= 3
  do <effect>                apply an effect, e.g. do echo 1 note_spared_shades
  day                        sleep: advance a day and deliver echoes
  skip [ember|shadow]        skip the prologue with that Wisp form
  spawn [n]                  spawn n shades near you
  heal                       full health, stamina and Ember
  difficulty <story|adventurer|keeper>   parry window 14 / 10 / 7 frames
  save | load | wipe         save, load, or delete the save file
  clear                      clear this log"""

var main: Node
var open := false

var _panel: PanelContainer
var _log: RichTextLabel
var _line: LineEdit


func _ready() -> void:
	layer = 20
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UI.panel_style(0.94))
	add_child(_panel)
	UI.place(_panel, 0.02, 0.02, 0.7, 0.5)
	var v := VBoxContainer.new()
	_panel.add_child(v)
	_log = RichTextLabel.new()
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.scroll_following = true
	_log.add_theme_font_size_override("normal_font_size", 15)
	v.add_child(_log)
	_line = LineEdit.new()
	_line.placeholder_text = "type a command (help)"
	_line.text_submitted.connect(run)
	v.add_child(_line)
	_panel.visible = false
	_print("Emberhollow debug console. Type 'help'.")


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("console"):
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	open = not open
	_panel.visible = open
	if open:
		_line.clear()
		_line.call_deferred("grab_focus")
	else:
		_line.release_focus()


func _print(text: String) -> void:
	_log.add_text(text + "\n")


func run(text: String) -> String:
	_line.clear()
	var line := text.strip_edges()
	if line == "":
		return ""
	_print("> " + line)
	var out := _exec(line)
	if out != "":
		_print(out)
	return out


func _exec(line: String) -> String:
	var p := line.split(" ", false)
	var rest := " ".join(p.slice(1))
	match p[0]:
		"help":
			return HELP
		"state":
			return JSON.stringify(WorldState.to_dict(), "  ")
		"res":
			WorldState.set_resonance(p[1].to_int())
			return "Resonance = %d (%s)" % [WorldState.resonance, WorldState.tier()]
		"shift":
			WorldState.change_resonance(p[1].to_int())
			return "Resonance = %d (%s)" % [WorldState.resonance, WorldState.tier()]
		"flag":
			WorldState.apply("flag " + rest)
			return "%s = %s" % [p[1], str(WorldState.get_flag(p[1]))]
		"rep":
			WorldState.change_rep(p[1], p[2].to_int())
			return "%s rep = %d" % [p[1], int(WorldState.reputation.get(p[1], 0))]
		"check":
			return ("PASS  " if WorldState.check(rest) else "FAIL  ") + rest
		"do":
			WorldState.apply(rest)
			return "applied: " + rest
		"day":
			if main:
				main.sleep()
			return "Sleeping..."
		"skip":
			if main:
				main.debug_skip_prologue(p[1] if p.size() > 1 else "ember")
			return "Skipped to Act 1."
		"spawn":
			if main:
				main.debug_spawn(p[1].to_int() if p.size() > 1 else 1)
			return "Spawned."
		"heal":
			if main and main.player:
				main.player.heal(999.0)
				main.player.stamina = main.player.max_stamina
				main.player.ember = 100.0
			return "Healed."
		"difficulty":
			if main and main.player and p.size() > 1:
				main.player.set_difficulty(p[1])
				return "Parry window: %.0f frames" % (main.player.parry_window * 60.0)
			return "Usage: difficulty story|adventurer|keeper"
		"save":
			return "Saved." if WorldState.save_game() else "Save failed."
		"load":
			return "Loaded (reopen the game to rebuild the scene)." if WorldState.load_game() else "No save."
		"wipe":
			WorldState.delete_save()
			return "Save deleted."
		"clear":
			_log.clear()
			return ""
	return "Unknown command. Type 'help'."
