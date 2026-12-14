extends Node

var clips: Dictionary = {}
var score: AudioStreamPlayer
var king_score: AudioStreamPlayer
var warden_score: AudioStreamPlayer
var muted := false

func _ready() -> void:
	for key in ["dash", "warn", "hit", "draft", "pick", "rule", "king", "clear", "graze", "split", "event"]:
		clips[key] = load("res://art/audio/" + key + ".wav")
	score = music("orbit")
	king_score = music("escapement")
	warden_score = music("fracture")

func music(name: String) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	add_child(voice)
	voice.stream = load("res://art/audio/" + name + ".wav")
	voice.stream = voice.stream.duplicate()
	voice.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	voice.stream.loop_end = voice.stream.data.size() / 2
	voice.volume_db = -14.0
	return voice

func set_layer(playing: bool, is_boss: bool, is_mini := false) -> void:
	var desired := king_score if is_boss else (warden_score if is_mini else score)
	for voice in [score, warden_score, king_score]:
		if voice == desired and playing:
			if not voice.playing:
				voice.volume_db = -80.0 if muted else -14.0
				voice.play()
		else:
			voice.stop()

func _process(dt: float) -> void:
	var target := -80.0 if muted else -14.0
	for voice in [score, warden_score, king_score]:
		voice.volume_db = move_toward(voice.volume_db, target, dt * 90)

func play(key: String) -> void:
	if muted:
		return
	var voice := AudioStreamPlayer.new()
	add_child(voice)
	voice.stream = clips[key]
	voice.volume_db = -9.0
	voice.finished.connect(voice.queue_free)
	voice.play()
