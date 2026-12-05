extends Node
## WorldState: the single source of truth for every choice in the game.
## Dialogue, quests, shops, enemies and the village read conditions from here
## and write effects back. See the design doc, "Choice & consequence logic".
##
## Conditions (strings):  "resonance >= 30", "tier Lumen", "flag wisp_form == ember",
##   "flag rowan_passed", "rep village >= 10", "memory tilde sheltered_fox >= 3",
##   "counter shades_spared >= 2", "bond maren >= 20", "unlock shadowstep",
##   "day >= 2", "not <any condition>"
## Effects (strings):  "resonance +35", "flag wisp_form ember", "rep village +5",
##   "bond wisp +20", "memory tilde sheltered_fox 4", "counter shades_spared 1",
##   "unlock shadowstep", "echo 1 letter_tilde_kind", "event fox_chosen", "toast <text>"

signal resonance_changed(value: int, tier_name: String)
signal state_changed(key: String)
signal toast(text: String)
signal world_event(id: String)

const SAVE_PATH := "user://emberhollow_save.json"
const SAVE_VERSION := 1
const ECHO_PATH := "res://data/echoes.json"

var resonance: int = 0
var reputation: Dictionary = {}
var bonds: Dictionary = {}
var flags: Dictionary = {}
var counters: Dictionary = {}
var memories: Dictionary = {}
var unlocks: Array = []
var echo_queue: Array = []
var mailbox: Array = []
var day: int = 1
var stage: String = "arrive"

var echo_defs: Dictionary = {}


func _ready() -> void:
	echo_defs = load_json(ECHO_PATH)
	reset()


func reset() -> void:
	resonance = 0
	reputation = {"village": 0, "dawnlantern": 0, "duskhold": 0, "wildfolk": 0, "thistlewick": 0}
	bonds = {}
	flags = {}
	counters = {}
	memories = {}
	unlocks = []
	echo_queue = []
	mailbox = []
	day = 1
	stage = "arrive"
	resonance_changed.emit(resonance, tier())


static func load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Missing data file: " + path)
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Could not parse " + path)
		return {}
	return parsed


# --- Resonance (Light vs Dark) ------------------------------------------------

func tier() -> String:
	if resonance >= 75:
		return "Radiant"
	if resonance >= 30:
		return "Lumen"
	if resonance > -30:
		return "Twilight"
	if resonance > -75:
		return "Umbral"
	return "Abyssal"


func is_light() -> bool:
	return resonance >= 30


func is_dark() -> bool:
	return resonance <= -30


func change_resonance(delta: int) -> void:
	var d := float(delta)
	# Conviction: past +/-75, choices that pull the other way count for half.
	if absi(resonance) >= 75 and signf(d) != signf(float(resonance)):
		d *= 0.5
	set_resonance(resonance + int(round(d)))


func set_resonance(value: int) -> void:
	var old_tier := tier()
	resonance = clampi(value, -100, 100)
	resonance_changed.emit(resonance, tier())
	state_changed.emit("resonance")
	if tier() != old_tier:
		toast.emit("Your Resonance shifts to %s." % tier())


# --- Flags, counters, reputation, bonds, memories -------------------------------

func set_flag(key: String, value: Variant = true) -> void:
	flags[key] = value
	state_changed.emit("flag:" + key)


func get_flag(key: String, default: Variant = null) -> Variant:
	return flags.get(key, default)


func add_counter(key: String, amount: int = 1) -> void:
	counters[key] = int(counters.get(key, 0)) + amount
	state_changed.emit("counter:" + key)


func counter(key: String) -> int:
	return int(counters.get(key, 0))


func change_rep(faction: String, amount: int) -> void:
	reputation[faction] = clampi(int(reputation.get(faction, 0)) + amount, -100, 100)
	state_changed.emit("rep:" + faction)


func change_bond(who: String, amount: int) -> void:
	var b: Dictionary = bonds.get(who, {"affinity": 0, "trust": 0})
	b["affinity"] = clampi(int(b["affinity"]) + amount, -100, 100)
	bonds[who] = b
	state_changed.emit("bond:" + who)


func bond(who: String) -> int:
	return int(bonds.get(who, {}).get("affinity", 0))


func remember(npc: String, tag: String, salience: int) -> void:
	var m: Dictionary = memories.get(npc, {})
	m[tag] = maxi(int(m.get(tag, 0)), salience)
	memories[npc] = m
	state_changed.emit("memory:" + npc)


func memory(npc: String, tag: String) -> int:
	return int(memories.get(npc, {}).get(tag, 0))


func unlock(id: String) -> void:
	if not unlocks.has(id):
		unlocks.append(id)
		toast.emit("Unlocked: " + id.capitalize())
		state_changed.emit("unlock:" + id)


func has_unlock(id: String) -> bool:
	return unlocks.has(id)


# --- Echoes (delayed consequences) ---------------------------------------------

func queue_echo(in_days: int, event_id: String) -> void:
	echo_queue.append({"day": day + in_days, "event": event_id})


## Moves to the next day and delivers any echoes that are due.
## Returns the delivered echo definitions (letters for the mailbox).
func advance_day() -> Array:
	day += 1
	var delivered: Array = []
	var remaining: Array = []
	for e in echo_queue:
		if int(e["day"]) > day:
			remaining.append(e)
			continue
		var def: Dictionary = echo_defs.get(str(e["event"]), {})
		if def.is_empty():
			push_warning("Unknown echo: " + str(e["event"]))
			continue
		if not check_all(def.get("conditions", [])):
			continue
		apply_all(def.get("effects", []))
		var letter := def.duplicate()
		letter["id"] = e["event"]
		letter["day"] = day
		delivered.append(letter)
	echo_queue = remaining
	mailbox.append_array(delivered)
	return delivered


# --- Conditions -----------------------------------------------------------------

func check_all(conditions: Array) -> bool:
	for c in conditions:
		if not check(str(c)):
			return false
	return true


func check(condition: String) -> bool:
	var p := condition.strip_edges().split(" ", false)
	if p.is_empty():
		return true
	match p[0]:
		"not":
			return not check(" ".join(p.slice(1)))
		"resonance":
			return _compare(resonance, p[1], float(p[2]))
		"tier":
			return tier() == p[1]
		"flag":
			if p.size() == 2:
				return _truthy(get_flag(p[1]))
			return _compare_str(str(get_flag(p[1], "")), p[2], p[3])
		"rep":
			return _compare(int(reputation.get(p[1], 0)), p[2], float(p[3]))
		"memory":
			return _compare(memory(p[1], p[2]), p[3], float(p[4]))
		"counter":
			return _compare(counter(p[1]), p[2], float(p[3]))
		"bond":
			return _compare(bond(p[1]), p[2], float(p[3]))
		"unlock":
			return has_unlock(p[1])
		"day":
			return _compare(day, p[1], float(p[2]))
	push_warning("Unknown condition: " + condition)
	return false


## Debug helper: shows which conditions pass and which fail.
func explain(conditions: Array) -> String:
	var lines: PackedStringArray = []
	for c in conditions:
		lines.append(("PASS  " if check(str(c)) else "FAIL  ") + str(c))
	return "\n".join(lines)


func _compare(a: float, op: String, b: float) -> bool:
	match op:
		">=":
			return a >= b
		"<=":
			return a <= b
		">":
			return a > b
		"<":
			return a < b
		"==":
			return is_equal_approx(a, b)
		"!=":
			return not is_equal_approx(a, b)
	push_warning("Unknown operator: " + op)
	return false


func _compare_str(a: String, op: String, b: String) -> bool:
	if op == "!=":
		return a != b
	return a == b


func _truthy(v: Variant) -> bool:
	if v == null:
		return false
	if typeof(v) == TYPE_BOOL:
		return v
	return str(v) != "" and str(v) != "0"


# --- Effects --------------------------------------------------------------------

func apply_all(effects: Array) -> void:
	for e in effects:
		apply(str(e))


func apply(effect: String) -> void:
	var p := effect.strip_edges().split(" ", false)
	if p.is_empty():
		return
	match p[0]:
		"resonance":
			change_resonance(p[1].to_int())
		"flag":
			set_flag(p[1], _parse_value(p[2]) if p.size() > 2 else true)
		"rep":
			change_rep(p[1], p[2].to_int())
		"bond":
			change_bond(p[1], p[2].to_int())
		"memory":
			remember(p[1], p[2], p[3].to_int())
		"counter":
			add_counter(p[1], p[2].to_int() if p.size() > 2 else 1)
		"unlock":
			unlock(p[1])
		"echo":
			queue_echo(p[1].to_int(), p[2])
		"event":
			world_event.emit(p[1])
		"toast":
			toast.emit(" ".join(p.slice(1)))
		_:
			push_warning("Unknown effect: " + effect)


func _parse_value(s: String) -> Variant:
	if s == "true":
		return true
	if s == "false":
		return false
	if s.is_valid_int():
		return s.to_int()
	return s


# --- Save / load ----------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"resonance": resonance,
		"reputation": reputation,
		"bonds": bonds,
		"flags": flags,
		"counters": counters,
		"memories": memories,
		"unlocks": unlocks,
		"echo_queue": echo_queue,
		"mailbox": mailbox,
		"day": day,
		"stage": stage,
	}


func from_dict(d: Dictionary) -> void:
	d = _migrate(d)
	reputation = d.get("reputation", {})
	bonds = d.get("bonds", {})
	flags = d.get("flags", {})
	counters = d.get("counters", {})
	memories = d.get("memories", {})
	unlocks = d.get("unlocks", [])
	echo_queue = d.get("echo_queue", [])
	mailbox = d.get("mailbox", [])
	day = int(d.get("day", 1))
	stage = str(d.get("stage", "act1"))
	resonance = clampi(int(d.get("resonance", 0)), -100, 100)
	resonance_changed.emit(resonance, tier())


## One step per save version, so long saves survive patches.
func _migrate(d: Dictionary) -> Dictionary:
	var _version := int(d.get("version", 1))
	# Example for later: if _version < 2: d["reputation"]["newfaction"] = 0
	return d


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "\t"))
	return true


func load_game() -> bool:
	if not has_save():
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	from_dict(parsed)
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
