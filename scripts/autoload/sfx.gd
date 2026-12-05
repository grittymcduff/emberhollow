extends Node
## Tiny sound-effect player. Sfx.play("hit") picks a random variant of a cue.

const CUES := {
	"swing": ["knifeSlice.ogg", "knifeSlice2.ogg", "cloth1.ogg"],
	"heavy": ["drawKnife1.ogg", "drawKnife2.ogg"],
	"hit": ["impactPunch_medium_000.ogg", "impactPunch_medium_001.ogg"],
	"hit_heavy": ["impactPunch_heavy_000.ogg", "impactPunch_heavy_001.ogg"],
	"hurt": ["impactSoft_heavy_000.ogg"],
	"parry": ["impactMetal_heavy_000.ogg", "impactBell_heavy_000.ogg"],
	"block": ["impactMetal_medium_001.ogg"],
	"dodge": ["cloth2.ogg"],
	"consume": ["impactSoft_medium_000.ogg"],
	"spare": ["bookFlip1.ogg"],
	"step": ["footstep_grass_000.ogg", "footstep_grass_001.ogg", "footstep_grass_002.ogg", "footstep_grass_003.ogg", "footstep_grass_004.ogg"],
	"letter": ["bookOpen.ogg"],
	"ui": ["metalClick.ogg"],
	"door": ["creak1.ogg"],
}
const VOLUME := {"step": -14.0, "swing": -6.0, "ui": -8.0}

var _streams := {}
var _players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play(cue: String, volume_db := 0.0) -> void:
	var files: Array = CUES.get(cue, [])
	if files.is_empty():
		return
	var file: String = files[randi() % files.size()]
	if not _streams.has(file):
		_streams[file] = load("res://assets/audio/" + file)
	for p in _players:
		if not p.playing:
			p.stream = _streams[file]
			p.volume_db = volume_db + float(VOLUME.get(cue, 0.0))
			p.pitch_scale = randf_range(0.92, 1.08)
			p.play()
			return
