extends Control

const Cards = preload("res://game/cards.gd")
const Illustration = preload("res://game/illustration.gd")
const Interface = preload("res://game/interface.gd")
const BACKDROP = preload("res://art/title_observatory.png")
const WORDMARK = preload("res://art/title_wordmark.png")
const SHIMMER = preload("res://game/menu_shimmer.gdshader")
const ZERO = preload("res://art/zero.png")
const GOLD := Color("#e6be82")
const IVORY := Color("#f8f0da")
const DIM := Color("#a6bdc2")
const TEAL := Color("#8cded3")
const NAV = ["Play", "Characters", "Rule Collection", "Records", "Settings"]
const PREVIEW = ["frozen", "reflect", "blackhole", "double", "domino"]
const PORTAL := Vector2(1178, 334)

var run: Node
var page := "Play"
var content: Control
var navigation: HBoxContainer
var start_button: Button
var logo: TextureRect
var logo_effect: ShaderMaterial
var emblems: Array[AtlasTexture]
var serif := SystemFont.new()
var sans := SystemFont.new()
var body_font := SystemFont.new()
var nav_art: Array[StyleBoxFlat] = []
var preview: TextureRect
var preview_origin := Vector2.ZERO
var start_style: StyleBoxFlat
var reveal := 0.0
var atmosphere_glow := GradientTexture2D.new()
var time := 0.0
var entry := 0.0
var entering := false
var parallax := Vector2.ZERO
var latest_hover := -1000
var card_id := "frozen"
var record_index := 0
var record_scroll: ScrollContainer
var record_offset := 0
var entry_tween: Tween
var artwork_shade := GradientTexture2D.new()
var settings_timer := Timer.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	serif.font_names = ["Palatino", "Georgia", "Times New Roman"]
	sans.font_names = ["Avenir Next", "Trebuchet MS", "Arial"]
	sans.font_weight = 600
	body_font.font_names = sans.font_names
	body_font.font_weight = 400
	emblems = Illustration.regions(Interface.EMBLEMS, 4, 4)
	var shade := Gradient.new()
	shade.offsets = PackedFloat32Array([0, 0.54, 1])
	shade.colors = PackedColorArray([Color("#07131bee"), Color("#08141bb3"), Color("#08141b00")])
	artwork_shade.gradient = shade
	artwork_shade.width = 256
	artwork_shade.height = 4
	var softness := Gradient.new()
	softness.offsets = PackedFloat32Array([0, 0.35, 0.73, 1])
	softness.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.63), Color(1, 1, 1, 0.11), Color(1, 1, 1, 0)])
	atmosphere_glow.gradient = softness
	atmosphere_glow.fill = GradientTexture2D.FILL_RADIAL
	atmosphere_glow.fill_from = Vector2(0.5, 0.5)
	atmosphere_glow.fill_to = Vector2(1, 0.5)
	atmosphere_glow.width = 128
	atmosphere_glow.height = 128
	reveal = 1.0 if run.profile.reduced_motion else 0.0
	settings_timer.one_shot = true
	settings_timer.wait_time = 0.25
	settings_timer.timeout.connect(run.save_record)
	add_child(settings_timer)
	build()

func open() -> void:
	show()
	if entering:
		entering = false
		entry = 0
		if entry_tween and entry_tween.is_valid():
			entry_tween.kill()
	build()

func _process(dt: float) -> void:
	if not visible:
		return
	var motion: bool = not run.profile.reduced_motion
	reveal = move_toward(reveal, 1.0, dt / 0.82) if motion else 1.0
	if motion:
		time += dt
		var pointer := get_local_mouse_position().clamp(Vector2.ZERO, size)
		parallax = parallax.lerp((pointer - size * 0.5) * 0.012, 1.0 - exp(-dt * 3))
	else:
		parallax = Vector2.ZERO
	if is_instance_valid(logo):
		logo_effect.set_shader_parameter("clock", time)
		logo_effect.set_shader_parameter("shimmer", 1.0 if motion else 0.0)
	if entering and is_instance_valid(content):
		content.modulate.a = 1.0 - smoothstep(0.16, 0.79, entry)
	if is_instance_valid(navigation):
		navigation.get_parent().modulate.a = smoothstep(0.02, 0.68, reveal) * (1.0 - smoothstep(0.35, 0.92, entry))
		animate_navigation(dt if motion else 1.0)
	if is_instance_valid(logo):
		logo.modulate.a = smoothstep(0.10, 0.82, reveal)
	if is_instance_valid(preview):
		preview.position = preview_origin + Vector2(0, sin(time * 2.65) * 2.8)
		preview.rotation = sin(time * 1.2) * 0.025
	if is_instance_valid(start_button):
		animate_start(dt if motion else 1.0, motion)
	queue_redraw()

func animate_navigation(dt: float) -> void:
	var weight := 1.0 - exp(-dt * 16)
	for i in nav_art.size():
		var item: Button = navigation.get_child(i)
		var box := nav_art[i]
		var active: bool = NAV[i] == page
		var hovered := item.is_hovered() and not item.disabled
		var fill := Color("#49382a8f") if active else Color("#293b43aa") if hovered else Color("#111c2700")
		var stroke := Color("#e6be82b8") if active else Color("#d6b77b65") if hovered else Color("#9eaaad18")
		box.bg_color = box.bg_color.lerp(fill, weight)
		box.border_color = box.border_color.lerp(stroke, weight)

func animate_start(dt: float, motion: bool) -> void:
	var hovered := start_button.is_hovered() and not entering
	var beat := sin(time * 1.7) * 0.5 + 0.5
	var size_factor := (1.035 if hovered else 1.0) if motion else 1.0
	if entering and motion:
		size_factor = lerpf(0.948, 1.0, smoothstep(0.0, 0.24, entry))
	start_button.scale = start_button.scale.lerp(Vector2.ONE * size_factor, 1.0 - exp(-dt * 18))
	start_style.bg_color = GOLD.lerp(Color("#ffe2a3"), 0.18 + beat * 0.12 + (0.38 if hovered else 0.0))
	start_style.shadow_color = Color(0.94, 0.63, 0.25, 0.23 + beat * 0.09 + (0.16 if hovered else 0.0))
	start_button.modulate.a = smoothstep(0.38, 1.0, reveal)

func panel_style(fill: Color, edge: Color, width := 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(5)
	box.content_margin_left = 17
	box.content_margin_right = 17
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	return box

func make_button(caption: String, callback: Callable, primary := false, active := false) -> Button:
	var control := Button.new()
	control.text = caption
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	control.add_theme_font_override("font", sans)
	control.add_theme_font_size_override("font_size", 19 if primary else 15)
	var normal := Color("#141e29") if active else Color("#111c27")
	control.add_theme_stylebox_override("normal", panel_style(GOLD if primary else normal, GOLD if active or primary else Color("#466164")))
	control.add_theme_stylebox_override("hover", panel_style(Color("#ffe2ae") if primary else Color("#23424b"), IVORY if primary else TEAL))
	control.add_theme_stylebox_override("pressed", panel_style(Color("#85ddd4") if primary else Color("#315459"), TEAL))
	control.add_theme_stylebox_override("focus", panel_style(Color.TRANSPARENT, TEAL, 2))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		control.add_theme_color_override(state, Color("#121b22") if primary else IVORY)
	control.pressed.connect(callback)
	control.mouse_entered.connect(hover_sound)
	return control

func hover_sound() -> void:
	var now := Time.get_ticks_msec()
	if now - latest_hover > 105:
		latest_hover = now
		run.audio.play("menu_hover")

func add_text(parent: Control, rect: Rect2, value: String, font_size: int, tint := IVORY, display := false, wrap := false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", serif if display else sans)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(label, parent, rect)
	return label

func place(control: Control, parent: Control, rect: Rect2) -> void:
	parent.add_child(control)
	control.position = rect.position
	control.size = rect.size

func panel(parent: Control, rect: Rect2, alpha := 0.91) -> Panel:
	var item := Panel.new()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_theme_stylebox_override("panel", panel_style(Color(0.052, 0.095, 0.13, alpha), Color("#8c745551")))
	place(item, parent, rect)
	return item

func texture(parent: Control, rect: Rect2, picture: Texture2D) -> TextureRect:
	var item := TextureRect.new()
	item.texture = picture
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(item, parent, rect)
	return item

func build() -> void:
	for child in get_children():
		if child != settings_timer:
			remove_child(child)
			child.queue_free()
	logo = null
	preview = null
	start_button = null
	nav_art.clear()
	var bar := panel(self, Rect2(0, 0, 1280, 64), 0.95)
	add_text(bar, Rect2(52, 12, 190, 35), "RULEBREAKER", 24, GOLD, true)
	navigation = HBoxContainer.new()
	navigation.add_theme_constant_override("separation", 12)
	place(navigation, bar, Rect2(279, 12, 718, 37))
	for name in NAV:
		var active: bool = name == page
		var button := make_button(name, navigate.bind(name), false, active)
		var box := panel_style(Color("#49382a8f") if active else Color.TRANSPARENT, Color("#e6be82b8") if active else Color("#9eaaad18"))
		box.content_margin_top = 4
		box.content_margin_bottom = 4
		for state in ["normal", "hover", "pressed", "disabled"]:
			button.add_theme_stylebox_override(state, box)
		nav_art.append(box)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		navigation.add_child(button)
	content = Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(content, self, Rect2(0, 74, 1280, 646))
	match page:
		"Play":
			play_page()
		"Characters":
			characters_page()
		"Rule Collection":
			collection_page()
		"Records":
			records_page()
		"Settings":
			settings_page()
	if not run.profile.reduced_motion:
		content.modulate.a = 0.0
		create_tween().bind_node(content).tween_property(content, "modulate:a", 1.0, 0.19)
	queue_redraw()

func navigate(name: String) -> void:
	if entering or name == page:
		return
	page = name
	run.audio.play("menu_open")
	build()

func play_page() -> void:
	var lettering := AtlasTexture.new()
	lettering.atlas = WORDMARK
	lettering.region = Rect2(0, 152, 2172, 400)
	lettering.filter_clip = true
	logo = texture(content, Rect2(57, 96, 753, 139), lettering)
	logo_effect = ShaderMaterial.new()
	logo_effect.shader = SHIMMER
	logo.material = logo_effect
	add_text(content, Rect2(64, 239, 590, 38), "BREAK THE RULES. SURVIVE THE CHAOS.", 17, GOLD)
	var description := add_text(content, Rect2(64, 276, 447, 78), "Rewrite reality. Discover legendary combinations. Survive the impossible.", 23, IVORY, false, true)
	description.add_theme_font_override("font", body_font)
	start_button = make_button("     START SURVIVAL", begin, true)
	start_style = panel_style(GOLD, Color("#ffe2a4"), 1)
	start_style.set_corner_radius_all(7)
	start_style.shadow_size = 12
	start_style.shadow_offset = Vector2(0, 3)
	for state in ["normal", "hover", "pressed", "disabled"]:
		start_button.add_theme_stylebox_override(state, start_style)
	start_button.add_theme_color_override("font_disabled_color", Color("#121b22"))
	place(start_button, content, Rect2(64, 379, 314, 61))
	start_button.pivot_offset = start_button.size * 0.5
	var play_icon := Polygon2D.new()
	play_icon.position = Vector2(57, 30)
	play_icon.polygon = PackedVector2Array([Vector2(-8, -10), Vector2(11, 0), Vector2(-8, 10), Vector2(-4, 0)])
	play_icon.color = Color("#24322e")
	start_button.add_child(play_icon)
	if run.resume_available:
		var resume_button := make_button("Resume current run", resume)
		place(resume_button, content, Rect2(400, 380, 188, 59))
	var setup := panel(content, Rect2(64, 525, 1152, 86), 0.96)
	preview = texture(setup, Rect2(22, 2, 70, 83), ZERO)
	preview_origin = preview.position
	preview.pivot_offset = preview.size * Vector2(0.5, 0.8)
	add_text(setup, Rect2(108, 11, 220, 23), "PLAYABLE CHARACTER", 13, DIM)
	var character := make_button("Zero   ›", navigate.bind("Characters"))
	place(character, setup, Rect2(108, 36, 173, 37))
	add_text(setup, Rect2(333, 11, 225, 23), "MODE", 13, DIM)
	add_text(setup, Rect2(333, 34, 242, 38), "Endless Survival", 27, IVORY, true)
	add_text(setup, Rect2(642, 11, 240, 23), "PERSONAL BEST", 13, DIM)
	add_text(setup, Rect2(642, 34, 245, 38), "—" if run.best <= 0 else run.clock(run.best), 28, GOLD, true)
	var cards := make_button("Browse rules   ›", navigate.bind("Rule Collection"))
	place(cards, setup, Rect2(899, 23, 220, 43))

func resume() -> void:
	if not entering and run.resume_available:
		run.audio.play("menu_open")
		run.set_mode("play")

func header(title: String, description: String) -> void:
	add_text(content, Rect2(64, 31, 1095, 62), title, 45, IVORY, true)
	if not description.is_empty():
		add_text(content, Rect2(66, 99, 1060, 32), description, 16, DIM)

func characters_page() -> void:
	header("Characters", "")
	var card := panel(content, Rect2(64, 121, 1152, 474), 0.93)
	texture(card, Rect2(66, 25, 370, 420), ZERO)
	add_text(card, Rect2(514, 84, 433, 80), "Zero", 66, IVORY, true)
	add_text(card, Rect2(519, 176, 460, 63), "A lone explorer in the Brass Observatory.", 22, DIM, false, true)
	add_text(card, Rect2(519, 257, 460, 70), "Starts with three hearts and one dash charge. Choose new abilities during the run.", 18, TEAL, false, true)
	place(make_button("Play as Zero   ›", return_to_play, true), card, Rect2(519, 353, 255, 52))

func return_to_play() -> void:
	navigate("Play")

func collection_page() -> void:
	header("Rule Collection", "%d of %d rules discovered   ·   %d combinations found" % [run.profile.discovered.size(), Cards.DATA.size(), run.profile.combinations.size()])
	var shelf := panel(content, Rect2(64, 149, 609, 455), 0.94)
	for i in Interface.EMBLEM_ORDER.size():
		var id: String = Interface.EMBLEM_ORDER[i]
		var unlocked: bool = id in run.profile.discovered or id in PREVIEW
		var caption: String = Cards.DATA[id][0] if unlocked else "Undiscovered"
		var at := Vector2(22 + (i % 4) * 144, 22 + (i / 4) * 104)
		var choice := make_button("", select_card.bind(id), false, id == card_id)
		choice.tooltip_text = caption
		place(choice, shelf, Rect2(at, Vector2(132, 94)))
		texture(choice, Rect2(36, 4, 60, 59), emblems[i]).modulate.a = 1.0 if unlocked else 0.19
		var title := add_text(choice, Rect2(2, 65, 128, 24), caption, 12, IVORY if unlocked else DIM)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var detail := panel(content, Rect2(693, 149, 523, 455), 0.95)
	var known: bool = card_id in run.profile.discovered or card_id in PREVIEW
	if known:
		texture(detail, Rect2(388, 23, 94, 95), emblem(card_id))
	var data: Array = Cards.DATA[card_id]
	add_text(detail, Rect2(29, 26, 346, 51), data[0] if known else "Undiscovered rule", 35, IVORY, true)
	var state := "DISCOVERED" if card_id in run.profile.discovered else "PREVIEW"
	add_text(detail, Rect2(31, 83, 335, 23), data[1] + "   /   " + state if known else "DISCOVER DURING A RUN", 13, GOLD)
	add_text(detail, Rect2(31, 146, 460, 104), data[2] if known else "Choose this rule during a run to reveal its effect.", 20, IVORY, false, true)
	add_text(detail, Rect2(31, 254, 450, 31), "Known combinations", 24, GOLD, true)
	var combo_text := PackedStringArray()
	for link in Cards.LINKS:
		if card_id in link[2] and link[0] in run.profile.combinations:
			combo_text.append(link[1] + "  ·  " + link[3])
	var info := "Discover combinations by drafting complementary rules." if combo_text.is_empty() else "\n".join(combo_text)
	add_text(detail, Rect2(31, 294, 452, 135), info, 16, DIM, false, true)

func select_card(id: String) -> void:
	card_id = id
	run.audio.play("menu_open")
	build()

func emblem(id: String) -> AtlasTexture:
	return emblems[Interface.EMBLEM_ORDER.find(id)]

func records_page() -> void:
	header("Records", "")
	var best := panel(content, Rect2(64, 111, 1152, 82))
	add_text(best, Rect2(22, 11, 390, 26), "ENDLESS SURVIVAL  /  PERSONAL BEST", 14, GOLD)
	add_text(best, Rect2(22, 38, 480, 40), "—" if run.best <= 0 else run.clock(run.best), 29, IVORY, true)
	add_text(best, Rect2(733, 29, 389, 32), "%d combinations discovered" % run.profile.combinations.size(), 17, TEAL)
	var list := panel(content, Rect2(64, 208, 457, 391))
	var details := panel(content, Rect2(542, 208, 674, 391))
	add_text(list, Rect2(22, 12, 386, 37), "Recent runs", 26, IVORY, true)
	if run.profile.history.is_empty():
		add_text(list, Rect2(22, 67, 414, 75), "Finish a run to record its build and boss clears.", 17, DIM, false, true)
		return
	var scroll := ScrollContainer.new()
	record_scroll = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	place(scroll, list, Rect2(22, 64, 407, 302))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	for i in run.profile.history.size():
		var item: Dictionary = run.profile.history[i]
		var row := make_button(run.clock(item.seconds) + "     ·     " + item.date, select_record.bind(i), false, i == record_index)
		row.custom_minimum_size.y = 43
		rows.add_child(row)
	scroll.set_deferred("scroll_vertical", record_offset)
	var entry_record: Dictionary = run.profile.history[mini(record_index, run.profile.history.size() - 1)]
	add_text(details, Rect2(25, 19, 600, 54), run.clock(entry_record.seconds), 39, GOLD, true)
	add_text(details, Rect2(28, 83, 620, 35), "%d bosses survived    ·    Final hit from %s" % [entry_record.bosses, entry_record.cause], 17, TEAL)
	add_text(details, Rect2(28, 129, 600, 33), "Build", 23, IVORY, true)
	var names := PackedStringArray()
	for id in entry_record.rules:
		if Cards.DATA.has(id):
			names.append(Cards.DATA[id][0])
	add_text(details, Rect2(28, 171, 617, 87), "No rules drafted." if names.is_empty() else "  ·  ".join(names), 16, DIM, false, true)
	var combos := PackedStringArray()
	for link in Cards.LINKS:
		if link[0] in entry_record.combos:
			combos.append(link[1])
	add_text(details, Rect2(28, 262, 610, 33), "Combinations", 23, IVORY, true)
	add_text(details, Rect2(28, 305, 617, 65), "None found this run." if combos.is_empty() else "  ·  ".join(combos), 16, DIM, false, true)

func select_record(index: int) -> void:
	record_offset = record_scroll.scroll_vertical
	record_index = index
	build()

func settings_page() -> void:
	header("Settings", "")
	var sound_panel := panel(content, Rect2(64, 116, 548, 461))
	var controls := panel(content, Rect2(632, 116, 584, 461))
	add_text(sound_panel, Rect2(25, 20, 480, 42), "Audio", 30, IVORY, true)
	volume_slider(sound_panel, 85, "Music", run.profile.music_level, "music_level")
	volume_slider(sound_panel, 170, "Sound effects", run.profile.effects_level, "effects_level")
	var mute := CheckButton.new()
	mute.text = "Mute all audio"
	mute.button_pressed = not run.sound
	mute.toggled.connect(func(value): run.set_sound_enabled(not value))
	place(mute, sound_panel, Rect2(28, 265, 397, 44))
	add_text(controls, Rect2(28, 20, 514, 42), "Display & controls", 29, IVORY, true)
	setting_toggle(controls, 87, "Reduced menu motion", "reduced_motion")
	setting_toggle(controls, 143, "Fewer arena particles", "low_effects")
	add_text(controls, Rect2(30, 222, 393, 27), "Move    WASD or arrow keys", 17, IVORY)
	add_text(controls, Rect2(30, 263, 393, 27), "Pause   Escape", 17, IVORY)
	add_text(controls, Rect2(30, 315, 225, 34), "Dash key", 17, IVORY)
	var keys := OptionButton.new()
	keys.add_item("Space")
	keys.add_item("Shift")
	keys.select(1 if run.profile.dash_key == KEY_SHIFT else 0)
	keys.item_selected.connect(func(index): set_preference("dash_key", KEY_SHIFT if index == 1 else KEY_SPACE))
	place(keys, controls, Rect2(239, 308, 232, 39))

func setting_toggle(parent: Control, y: int, caption: String, property: String) -> void:
	var control := CheckButton.new()
	control.text = caption
	control.button_pressed = run.profile.get(property)
	control.toggled.connect(func(value): set_preference(property, value))
	place(control, parent, Rect2(28, y, 452, 41))

func volume_slider(parent: Control, y: int, caption: String, value: float, property: String) -> void:
	add_text(parent, Rect2(28, y, 352, 27), caption, 17, IVORY)
	var number := add_text(parent, Rect2(416, y, 87, 27), "%d%%" % roundi(value * 100), 16, TEAL)
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.value_changed.connect(func(level):
		run.profile.set(property, level)
		run.apply_audio_settings()
		number.text = "%d%%" % roundi(level * 100)
		settings_timer.start()
	)
	slider.drag_ended.connect(func(changed):
		if changed:
			run.audio.play("menu_open")
	)
	place(slider, parent, Rect2(28, y + 36, 472, 26))

func set_preference(property: String, value: Variant) -> void:
	run.profile.set(property, value)
	run.save_record()
	run.audio.play("menu_open")

func begin() -> void:
	if entering:
		return
	entering = true
	run.audio.play("menu_enter")
	if run.profile.reduced_motion:
		finish_entry()
		return
	for tab in navigation.get_children():
		tab.disabled = true
	start_button.disabled = true
	place(make_button("Skip intro   ›", finish_entry), self, Rect2(1039, 516, 178, 43))
	entry_tween = create_tween()
	entry_tween.tween_property(self, "entry", 1.0, 0.83).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	entry_tween.tween_callback(finish_entry)

func finish_entry() -> void:
	if not entering:
		return
	entering = false
	if entry_tween and entry_tween.is_running():
		entry_tween.kill()
	run.start()
	entry = 0.0

func _draw() -> void:
	var canvas := Vector2(1280, 720)
	var brightness := Color.WHITE if page == "Play" else Color("#758e98")
	var bleed := canvas * 0.012
	draw_texture_rect(BACKDROP, Rect2(-bleed + parallax, canvas + bleed * 2), false, brightness)
	draw_texture_rect(artwork_shade, Rect2(0, 74, 825, 646), false)
	if page != "Play":
		draw_rect(Rect2(0, 74, 1280, 646), Color("#08142173"))
		return
	var portal := PORTAL + parallax * 1.2
	draw_title_lighting(portal)
	draw_portal(portal)
	draw_orrery(portal)
	draw_atmosphere()
	for i in [0, 1, 2] if not entering else range(PREVIEW.size()):
		draw_card(i, portal)
	if not run.profile.reduced_motion:
		for i in 37:
			var x := 510.0 + fposmod(i * 111.37 + time * (3 + i % 7), 720.0)
			var y := 92.0 + fposmod(i * 73.19 - time * (4 + i % 5), 535.0)
			var point := Vector2(x, y)
			point = point.lerp(portal, pow(entry, 1.7))
			var alpha := (0.16 + sin(i * 15 + time * 1.8) * 0.12) * (1 + entry * 2)
			draw_circle(point, 1.0 + (i % 3) * 0.33, Color(GOLD, alpha), true, -1, true)
	if entering:
		for i in 3:
			var radius := 36.0 + entry * (180.0 + i * 62) + i * 24
			var angle := time * 0.4 + entry * (2.1 + i * 0.43)
			draw_arc(portal, radius, angle, angle + TAU * 0.72, 90, Color(GOLD, entry * (0.29 - i * 0.056)), 1.8 + entry * 4, true)
		draw_rect(Rect2(Vector2.ZERO, canvas), Color(0.04, 0.14, 0.16, smoothstep(0.69, 1.0, entry)))
	if reveal < 1:
		draw_rect(Rect2(Vector2.ZERO, canvas), Color(0.03, 0.068, 0.083, 1.0 - smoothstep(0.0, 0.85, reveal)))

func draw_card(index: int, portal: Vector2) -> void:
	const LOCATIONS = [Vector2(755, 404), Vector2(1108, 464), Vector2(1171, 533), Vector2(821, 500), Vector2(1220, 407)]
	var at: Vector2 = LOCATIONS[index] + parallax * 2.2
	at.y += sin(time * 0.82 + index * 2.13) * 8.0
	at = at.lerp(portal, pow(entry, 1.5))
	var extent := 1.0 - entry * 0.66
	var angle := [-0.28, 0.38, -0.22, 0.2, 0.4][index] as float
	var turn := angle + 0.11 * sin(index * 4.1 + time * 0.48)
	var scale_value := 0.70 + index * 0.055
	draw_set_transform(at, turn, Vector2(0.73 + 0.17 * sin(time * 0.57 + index), 1.0) * extent * scale_value)
	var card := PackedVector2Array([Vector2(-23, -34), Vector2(20, -34), Vector2(24, -30), Vector2(24, 29), Vector2(20, 33), Vector2(-24, 33), Vector2(-24, -30)])
	draw_colored_polygon(card, Color("#0d1c24"))
	var clipped := card.duplicate()
	clipped.append(card[0])
	draw_polyline(clipped, Color("#b29f7899"), 1.45, true)
	draw_line(Vector2(-19, -29), Vector2(16, -29), Color("#b5d9bc8a"), 1.5, true)
	var item := emblem(PREVIEW[index])
	var bounce: float = 0.64 + 0.18 * sin(time * 0.70 + index) + entry * 0.13
	draw_texture_rect(item, Illustration.fit(item, Vector2(0, -1), Vector2(33, 47)), false, Color(0.85, 0.90, 0.82, bounce))
	draw_set_transform(Vector2.ZERO)

func draw_orrery(portal: Vector2) -> void:
	for i in 3:
		var radius := 74.0 + i * 24
		var rotation := (time * (0.086 + i * 0.024) + entry * 1.4) * (-1 if i == 1 else 1)
		var tint := Color(GOLD if i != 1 else TEAL, 0.12 + entry * 0.26)
		for mark in 24:
			var a := rotation + mark * TAU / 24
			var d := Vector2.from_angle(a)
			draw_line(portal + d * (radius - 4), portal + d * radius, tint, 1.3, true)
		for mark in 4:
			var start := rotation + mark * TAU / 4
			draw_arc(portal, radius, start, start + 0.78, 29, tint, 1.5, true)


func draw_title_lighting(portal: Vector2) -> void:
	var masonry := Vector2(926, 229) + parallax
	draw_soft_light(masonry, Vector2(674, 472), Color(0.06, 0.09, 0.11, 0.47))
	draw_soft_light(Vector2(960, 477) + parallax, Vector2(378, 267), Color(0.30, 0.56, 0.51, 0.16))
	draw_soft_light(portal, Vector2(294, 243), Color(0.035, 0.31, 0.32, 0.13))

func draw_portal(center: Vector2) -> void:
	var glow := 0.12 + sin(time * 1.2) * 0.035 + entry * 0.37
	draw_soft_light(center, Vector2(176, 166) * (1 + entry), Color(0.09, 0.89, 0.82, glow))
	for i in 4:
		var points := PackedVector2Array()
		for j in 28:
			var progress := j / 27.0
			var angle := i * TAU / 4 + time * 0.48 + progress * 1.55 + entry * 2.0
			var orbit := lerpf(13, 81, progress) * (1.0 + entry * 0.44)
			points.append(center + Vector2.from_angle(angle) * orbit * Vector2(0.83, 1.0))
		draw_polyline(points, Color(0.32, 0.94, 0.88, 0.17 + entry * 0.30), 2.1 + entry * 2, true)

func draw_atmosphere() -> void:
	for i in 4:
		var drift := sin(time * (0.13 + i * 0.02) + i * 2.8)
		var at := Vector2(666 + i * 159 + drift * 41, 503 + (i % 2) * 35) + parallax * (1.2 + i * 0.18)
		draw_soft_light(at, Vector2(316, 65), Color(0.37, 0.68, 0.69, 0.06 + drift * 0.015))
	for i in 3:
		var pulse := pow(maxf(0.0, sin(time * 0.66 + i * 2.2)), 8) * 0.12
		var highlight := Vector2(664 + i * 100, 129 + (i % 2) * 190) + parallax
		draw_soft_light(highlight, Vector2(141, 88), Color(0.99, 0.72, 0.34, pulse))

func draw_soft_light(at: Vector2, extent: Vector2, tint: Color) -> void:
	draw_texture_rect(atmosphere_glow, Rect2(at - extent * 0.5, extent), false, tint)
