extends RefCounted

var discovered := PackedStringArray()
var combinations := PackedStringArray()
var history: Array = []
var music_level := 0.80
var effects_level := 0.80
var reduced_motion := false
var low_effects := false
var dash_key := KEY_SPACE

func read(config: ConfigFile) -> void:
	discovered = config.get_value("collection", "rules", PackedStringArray())
	combinations = config.get_value("collection", "combinations", PackedStringArray())
	history = config.get_value("records", "history", [])
	music_level = clampf(config.get_value("settings", "music_level", 0.80), 0, 1)
	effects_level = clampf(config.get_value("settings", "effects_level", 0.80), 0, 1)
	reduced_motion = config.get_value("settings", "reduced_motion", false)
	low_effects = config.get_value("settings", "low_effects", false)
	dash_key = KEY_SHIFT if config.get_value("settings", "dash_key", KEY_SPACE) == KEY_SHIFT else KEY_SPACE

func write(config: ConfigFile) -> void:
	config.set_value("collection", "rules", discovered)
	config.set_value("collection", "combinations", combinations)
	config.set_value("records", "history", history)
	config.set_value("settings", "music_level", music_level)
	config.set_value("settings", "effects_level", effects_level)
	config.set_value("settings", "reduced_motion", reduced_motion)
	config.set_value("settings", "low_effects", low_effects)
	config.set_value("settings", "dash_key", dash_key)

func finish(seconds: float, rules: Dictionary, combos: Array, bosses: int, cause: String) -> void:
	history.push_front({"seconds": seconds, "rules": rules.keys(), "combos": combos.duplicate(), "bosses": bosses, "cause": cause, "date": Time.get_date_string_from_system()})
	if history.size() > 12:
		history.resize(12)

func learn(card: String, combos: Array) -> void:
	if card not in discovered:
		discovered.append(card)
	for combo in combos:
		if combo not in combinations:
			combinations.append(combo)
