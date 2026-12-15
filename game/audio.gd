extends Node

var clips: Dictionary = {}
var score: AudioStreamPlayer
var king_score: AudioStreamPlayer
var warden_score: AudioStreamPlayer
var muted := false
var music_level := 0.8
var effects_level := 0.8
var menu_score: AudioStreamPlayer
var current_score: AudioStreamPlayer

func _ready() -> void:
	for key in ["dash", "warn", "hit", "draft", "pick", "rule", "king", "clear", "graze", "split", "event", "menu_hover", "menu_open", "menu_enter", "boss_shift", "combo", "intercept", "time_shift"]:
		clips[key] = load("res://art/audio/" + key + ".wav")
	score = music("orbit")
	king_score = music("escapement")
	warden_score = music("fracture")
	menu_score = music("observatory")

func music(name: String) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	add_child(voice)
	voice.stream = load("res://art/audio/" + name + ".wav")
	voice.stream = voice.stream.duplicate()
	voice.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	voice.stream.loop_end = voice.stream.data.size() / 2
	voice.volume_db = -14.0
	return voice

func set_layer(playing: bool, is_boss: bool, is_mini := false, is_menu := false) -> void:
	current_score = null
	if is_menu:
		current_score = menu_score
	elif playing:
		current_score = king_score if is_boss else (warden_score if is_mini else score)
	if current_score != null and not current_score.playing:
		current_score.volume_db = -75.0
		current_score.play()

func _process(dt: float) -> void:
	var target := -80.0 if muted or music_level <= 0 else -12.0 + linear_to_db(music_level)
	for voice in [score, warden_score, king_score, menu_score]:
		if not voice.playing:
			continue
		var desired := target if voice == current_score else -80.0
		voice.volume_db = move_toward(voice.volume_db, desired, dt * 145)
		if voice != current_score and voice.volume_db <= -79.0:
			voice.stop()

func play(key: String) -> void:
	if muted or effects_level <= 0:
		return
	var voice := AudioStreamPlayer.new()
	add_child(voice)
	voice.stream = clips[key]
	voice.volume_db = (-21.0 if key == "menu_hover" else -7.0) + linear_to_db(effects_level)
	voice.finished.connect(voice.queue_free)
	voice.play()
