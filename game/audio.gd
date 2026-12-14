extends Node

var clips: Dictionary = {}
var score: AudioStreamPlayer
var king_score: AudioStreamPlayer
var muted := false

func _ready() -> void:
	for key in ["dash", "warn", "hit", "draft", "pick", "rule", "king", "clear"]:
		clips[key] = load("res://art/audio/" + key + ".wav")
	score = music("orbit")
	king_score = music("escapement")

func music(name: String) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	add_child(voice)
	voice.stream = load("res://art/audio/" + name + ".wav")
	voice.stream = voice.stream.duplicate()
	voice.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	voice.stream.loop_end = voice.stream.data.size() / 2
	voice.volume_db = -14.0
	return voice

func set_layer(playing: bool, is_boss: bool) -> void:
	if not playing:
		score.stop()
		king_score.stop()
		return
	var desired := king_score if is_boss else score
	var other := score if is_boss else king_score
	other.stop()
	if not desired.playing:
		desired.volume_db = -80.0 if muted else -14.0
		desired.play()

func _process(dt: float) -> void:
	var target := -80.0 if muted else -14.0
	score.volume_db = move_toward(score.volume_db, target, dt * 90)
	king_score.volume_db = move_toward(king_score.volume_db, target, dt * 90)

func play(key: String) -> void:
	if muted:
		return
	var voice := AudioStreamPlayer.new()
	add_child(voice)
	voice.stream = clips[key]
	voice.volume_db = -9.0
	voice.finished.connect(voice.queue_free)
	voice.play()
