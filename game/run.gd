extends Node2D

const Runner = preload("res://game/runner.gd")
const Hazards = preload("res://game/hazards.gd")
const Rules = preload("res://game/rules.gd")
const Cards = preload("res://game/cards.gd")
const Patterns = preload("res://game/patterns.gd")
const Encounters = preload("res://game/encounters.gd")
const King = preload("res://game/king.gd")
const Audio = preload("res://game/audio.gd")
const Art = preload("res://game/stage.gd")
const TitleMenu = preload("res://game/title_menu.tscn")
const Profile = preload("res://game/profile.gd")
const Interface = preload("res://game/interface.gd")
const ARENA = Hazards.ARENA
var save_path := "user://records_v1.cfg"

var player = Runner.new()
var hazards = Hazards.new()
var rules = Rules.new()
var king = King.new()
var encounters = Encounters.new()
var near_misses := 0
var next_graze := 0.0
var audio = Audio.new()
var art = Art.new()
var ui = Interface.new()
var title = TitleMenu.instantiate()
var profile = Profile.new()
var draft_rng := RandomNumberGenerator.new()
var seed_value := 0
var mode := "menu"
var resume_available := false
var seconds := 0.0
var next_draft := 20.0
var offers: Array = []
var reroll := true
var mastery_draft := false
var best := 0.0
var was_best := false
var cause := ""
var banner := ""
var banner_left := 0.0
var dash_buffer := 0.0
var last_dash := false
var selected := ""
var sound := true

func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(save_path) == OK:
		best = float(config.get_value("records", "best", 0.0))
		sound = bool(config.get_value("settings", "sound", true))
		profile.read(config)
	add_child(audio)
	apply_audio_settings()
	art.run = self
	add_child(art)
	ui.run = self
	add_child(ui)
	title.run = self
	add_child(title)
	audio.set_layer(false, false, false, true)
	ui.rebuild()

func start(explicit_seed: int = 0) -> void:
	resume_available = false
	seed_value = explicit_seed if explicit_seed != 0 else randi()
	player = Runner.new()
	hazards = Hazards.new()
	king = King.new()
	encounters = Encounters.new()
	near_misses = 0
	next_graze = 0
	rules = Rules.new()
	rules.activation.connect(_rule_effect)
	hazards.rng.seed = seed_value
	draft_rng.seed = seed_value ^ 91324
	seconds = 0.0
	next_draft = 20.0
	offers.clear()
	selected = ""
	reroll = true
	mastery_draft = false
	was_best = false
	cause = ""
	banner_left = 0
	dash_buffer = 0.0
	last_dash = false
	art.reset()
	set_mode("play")

func set_mode(value: String) -> void:
	if value == "menu":
		resume_available = mode == "pause" or (mode == "menu" and resume_available)
	elif value == "play" or value == "over":
		resume_available = false
	mode = value
	dash_buffer = 0.0
	if mode == "play":
		player.grace = maxf(player.grace, 0.48)
	audio.set_layer(mode in ["play", "pause", "draft", "selected"], king.active, encounters.mini_phase >= 0, mode == "menu")
	if mode == "menu":
		title.open()
	else:
		title.hide()
	ui.rebuild()

func save_record() -> void:
	var config := ConfigFile.new()
	config.load(save_path)
	profile.write(config)
	config.set_value("records", "best", best)
	config.set_value("settings", "sound", sound)
	if config.save(save_path + ".tmp") == OK:
		DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path + ".tmp"), ProjectSettings.globalize_path(save_path))

func toggle_sound() -> void:
	set_sound_enabled(not sound)
	ui.rebuild()

func set_sound_enabled(value: bool) -> void:
	sound = value
	apply_audio_settings()
	save_record()

func apply_audio_settings() -> void:
	audio.muted = not sound
	audio.music_level = profile.music_level
	audio.effects_level = profile.effects_level

func dash_key_label() -> String:
	return "SHIFT" if profile.dash_key == KEY_SHIFT else "SPACE"

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == "play":
		set_mode("pause")

func _input(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_ESCAPE:
		if mode == "play":
			set_mode("pause")
		elif mode == "pause":
			set_mode("play")
		elif mode == "menu":
			title.finish_entry()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == profile.dash_key and mode == "play":
		dash_buffer = 0.105
		get_viewport().set_input_as_handled()
	elif mode == "draft" and event.physical_keycode in [KEY_1, KEY_2, KEY_3]:
		var slot: int = event.physical_keycode - KEY_1
		if slot < offers.size():
			choose(offers[slot])

func _physics_process(dt: float) -> void:
	if mode != "play":
		return
	var axis := Vector2(
		int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		int(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	)
	var can_dash: bool = player.charges > 0 and player.dash_left <= 0
	var dash := dash_buffer > 0 and can_dash
	dash_buffer = 0.0 if dash else maxf(0.0, dash_buffer - dt)
	simulate(dt, axis.normalized(), dash)

func simulate(dt: float, direction: Vector2, dash: bool) -> void:
	if mode != "play":
		return
	seconds += dt
	banner_left = maxf(0, banner_left - dt)
	if player.step(dt, direction, dash, ARENA, rules.owned.has("momentum")):
		rules.trail_start = player.pos - player.velocity * dt
		audio.play("dash")
		art.burst(rules.trail_start, Rules.CYAN, 38, 9)
	var dashing: bool = player.dash_active
	if not dashing:
		var pull := Vector2.ZERO
		for h in hazards.live:
			pull += Patterns.pull(h, player.pos)
		player.pos = (player.pos + pull.limit_length(115.0) * dt).clamp(ARENA.position + Vector2.ONE * Runner.RADIUS, ARENA.end - Vector2.ONE * Runner.RADIUS)
	if last_dash and not dashing:
		rules.dash_finished(player, hazards.live)
	last_dash = dashing
	rules.tick(dt, seconds, player)
	match king.step(dt, seconds, player.pos, player.velocity, hazards):
		"enter":
			announce("THE CLOCKWORK KING", 3.3)
			audio.set_layer(true, true)
			audio.play("king")
			art.impact_light(ARENA.get_center(), Rules.GOLD, 295)
		"clear":
			announce("THE KING HAS FALLEN", 3.0)
			audio.set_layer(true, false)
			audio.play("clear")
			player.grace = maxf(player.grace, 1.2)
			art.burst(ARENA.get_center(), Rules.GOLD, 238, 42)
			art.impact_light(ARENA.get_center(), Rules.CYAN, 325)
		"phase":
			announce(king.NAMES[king.phase()], 1.9)
			art.burst(ARENA.get_center(), Rules.GOLD, 148, 24)
			audio.play("boss_shift")
			art.impact_light(ARENA.get_center(), Rules.GOLD, 265)
		"beat":
			audio.play("warn")
	if not king.active:
		step_encounters()
		if encounters.mini_phase < 0 and hazards.direct(dt, seconds, player.pos):
			audio.play("warn")
	rules.target_vortex(player, hazards.live)
	for h in hazards.live:
		var hazard_dt: float = dt * rules.scale(h)
		rules.attract(h, hazard_dt, player, hazards.live)
		hazards.step(h, hazard_dt, player.pos, rules.owned.has("repel"))
		rules.intercept(h, player, hazards.live)
		if Hazards.hits(h, player.pos, Runner.RADIUS):
			h.grazed = true
			if not player.protected():
				damage(h.kind)
				if mode == "over":
					break
		elif seconds >= next_graze and not player.protected() and player.velocity.length() > 65 and h.kind not in ["collapse", "refuge", "gravity"] and not h.get("grazed", false) and Hazards.hits(h, player.pos, Runner.RADIUS + 11):
			graze(h)
	if hazards.split_expired():
		audio.play("split")
	hazards.live = hazards.live.filter(func(h): return h.age < h.life)
	art.step(dt)
	if mode == "play" and seconds + 0.0001 >= next_draft:
		mastery_draft = is_equal_approx(next_draft, 160.0)
		next_draft += 20.0
		offers = Cards.MASTERY.duplicate() if mastery_draft else Cards.offer(rules.owned, draft_rng, seconds)
		if not offers.is_empty():
			audio.play("draft")
			set_mode("draft")

func step_encounters() -> void:
	match encounters.step(seconds, player.pos, hazards):
		"event":
			announce(encounters.event_name, 2.2)
			audio.play("event")
			art.impact_light(ARENA.get_center(), Rules.VIOLET, 286)
		"mini_enter":
			announce("THE RIFT WARDEN", 2.5)
			audio.set_layer(true, false, true)
			audio.play("king")
		"mini_phase":
			announce("WARDEN  /  FRACTURE", 2.0)
			audio.play("boss_shift")
			art.impact_light(ARENA.get_center(), Rules.CYAN, 222)
		"mini_clear":
			announce("WARDEN DISMANTLED", 2.1)
			audio.set_layer(true, false)
			audio.play("clear")
			player.grace = maxf(player.grace, 1.1)
			art.burst(ARENA.get_center(), Rules.CYAN, 210, 38)
		"beat":
			audio.play("warn")

func graze(hazard: Dictionary) -> void:
	hazard.grazed = true
	near_misses += 1
	next_graze = seconds + 0.7
	art.burst(player.pos, Rules.GOLD, 29, 5)
	audio.play("graze")
	rules.graze(player)

func damage(kind: String) -> void:
	if rules.absorb(player):
		player.grace = 0.8
		return
	player.hearts -= 1
	player.grace = 1.25
	cause = Hazards.NAMES.get(kind, Patterns.NAMES.get(kind, "a hazard"))
	art.burst(player.pos, Color("#ff9b77"), 105, 27)
	audio.play("hit")
	if player.hearts <= 0:
		was_best = seconds > best
		if was_best:
			best = seconds
			audio.play("clear")
		profile.finish(seconds, rules.owned, rules.combos, king.survived + encounters.mini_clears, cause)
		save_record()
		set_mode("over")

func choose(id: String) -> void:
	if mode != "draft" or id not in offers:
		return
	selected = id
	var discoveries := rules.take(id, player)
	profile.learn(id, discoveries)
	save_record()
	for link in Cards.LINKS:
		if link[0] in discoveries:
			var title: String = link[1]
			announce(title.to_upper(), 3.4)
			art.burst(player.pos, Rules.GOLD, 185, 32)
	art.burst(player.pos, Rules.CYAN, 82, 18)
	if not discoveries.is_empty():
		art.impact_light(player.pos, Rules.GOLD, 205)
	audio.play("combo" if not discoveries.is_empty() else "pick")
	set_mode("selected")

func redraw_draft() -> void:
	if not reroll or mode != "draft" or mastery_draft:
		return
	var new_offer := Cards.offer(rules.owned, draft_rng, seconds, offers)
	if new_offer.size() < 3:
		var current := Cards.offer(rules.owned, draft_rng, seconds)
		for id in current:
			if not new_offer.has(id):
				new_offer.append(id)
			if new_offer.size() == 3:
				break
	offers = new_offer
	reroll = false
	audio.play("draft")
	ui.rebuild()

func announce(title: String, duration: float) -> void:
	banner = title
	banner_left = duration

func _rule_effect(title: String, at: Vector2, color: Color, radius: float) -> void:
	art.burst(at, color, radius, 13)
	if not title.is_empty():
		art.tag(title, at, color)
		if title in ["MIRROR CASCADE", "PARADOX FOUNDRY"]:
			art.impact_light(at, color, radius)
			audio.play("combo")
		elif title in ["REFLECTOR", "GUARDIAN", "PRISM AEGIS", "BUBBLE WRAP"]:
			audio.play("intercept")
		elif title in ["FROZEN TIME", "CLOCKBREAKER", "STILL CORRIDOR", "STOLEN TEMPO"]:
			audio.play("time_shift")
		else:
			audio.play("rule")

static func clock(value: float) -> String:
	var time := floori(value + 0.0001)
	return "%02d:%02d" % [time / 60, time % 60]
