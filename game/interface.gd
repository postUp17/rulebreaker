extends Control

const Cards = preload("res://game/cards.gd")
const IVORY = Color("#f4eddb")
const GOLD = Color("#e9b87b")
const CYAN = Color("#83e4d9")
const DIM = Color("#9baeb6")
const LINE = Color("#516467")
const DARK = Color("#101c26")
const SHADOW = Color("#071018")

var run: Node
var serif := SystemFont.new()
var sans := SystemFont.new()
var mono := SystemFont.new()
var buttons: Array[Button] = []
var hovered := ""
var entered := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	serif.font_names = ["Palatino", "Georgia", "Times New Roman"]
	sans.font_names = ["Avenir Next", "Trebuchet MS", "Arial"]
	sans.font_weight = 600
	mono.font_names = ["Menlo", "Consolas", "monospace"]

func _process(dt: float) -> void:
	entered += dt
	queue_redraw()

func rebuild() -> void:
	for old in buttons:
		remove_child(old)
		old.queue_free()
	buttons.clear()
	hovered = ""
	entered = 0
	match run.mode:
		"menu":
			action("Begin survival", Vector2(99, 441), Vector2(252, 58), run.start, true)
			action("Sound  " + ("on" if run.sound else "off"), Vector2(362, 441), Vector2(132, 58), run.toggle_sound)
		"play":
			action("II", Vector2(1179, 22), Vector2(46, 43), func(): run.set_mode("pause"))
		"draft":
			for i in run.offers.size():
				var id: String = run.offers[i]
				var hit := action("", card_rect(i).position, card_rect(i).size, func(): run.choose(id), false, true)
				hit.mouse_entered.connect(func(): hovered = id)
				hit.mouse_exited.connect(func(): hovered = "")
				hit.focus_entered.connect(func(): hovered = id)
				hit.focus_exited.connect(func(): hovered = "")
			if run.reroll and not run.mastery_draft:
				action("Reroll · 1 left", Vector2(542, 627), Vector2(196, 44), run.redraw_draft)
		"selected":
			action("Resume survival", Vector2(512, 527), Vector2(256, 58), func(): run.set_mode("play"), true)
		"pause":
			action("Resume", Vector2(288, 553), Vector2(158, 53), func(): run.set_mode("play"), true)
			action("Restart", Vector2(457, 553), Vector2(150, 53), run.start)
			action("Sound  " + ("on" if run.sound else "off"), Vector2(618, 553), Vector2(183, 53), run.toggle_sound)
			action("Menu", Vector2(812, 553), Vector2(180, 53), func(): run.set_mode("menu"))
		"over":
			action("Run again", Vector2(291, 553), Vector2(265, 54), run.start, true)
			action("Main menu", Vector2(569, 553), Vector2(420, 54), func(): run.set_mode("menu"))

func action(caption: String, at: Vector2, extent: Vector2, callback: Callable, primary := false, invisible := false) -> Button:
	var button := Button.new()
	button.text = caption
	button.position = at
	button.size = extent
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", sans)
	button.add_theme_font_size_override("font_size", 18)
	for state in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = GOLD if primary else DARK
		box.border_color = GOLD if primary else LINE
		box.set_border_width_all(1)
		if state == "hover":
			box.bg_color = IVORY if primary else Color("#23434b")
			box.border_color = CYAN if not primary else IVORY
		elif state == "pressed":
			box.bg_color = CYAN if primary else Color("#34535a")
		elif state == "focus":
			box.bg_color = Color.TRANSPARENT
			box.border_color = CYAN
			box.set_border_width_all(2)
		if invisible:
			box.bg_color = Color.TRANSPARENT
			box.border_color = Color.TRANSPARENT
		button.add_theme_stylebox_override(state, box)
	for color in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(color, SHADOW if primary else IVORY)
	button.pressed.connect(callback)
	add_child(button)
	buttons.append(button)
	return button

func card_rect(i: int) -> Rect2:
	var count: int = run.offers.size()
	var row_width := count * 288.0 + (count - 1) * 22
	return Rect2((1280 - row_width) / 2 + i * 310, 210, 288, 386)

func _draw() -> void:
	if run.mode == "menu":
		menu()
		return
	hud()
	match run.mode:
		"pause":
			summary(true)
		"over":
			summary(false)
		"draft":
			draft()
		"selected":
			selection()

func label(value: String, at: Vector2, font_size: int, tint: Color = IVORY, face: Font = null, center := false) -> void:
	if face == null:
		face = sans
	if center:
		at.x -= face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2
	draw_string(face, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)

func wrap_text(value: String, at: Vector2, width: float, font_size: int, tint: Color = IVORY) -> float:
	var line := ""
	for word in value.split(" "):
		var test := word if line.is_empty() else line + " " + word
		if sans.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width and not line.is_empty():
			label(line, at, font_size, tint)
			at.y += font_size + 6
			line = word
		else:
			line = test
	if not line.is_empty():
		label(line, at, font_size, tint)
	return at.y

func panel(rect: Rect2, fill: Color = DARK, edge: Color = LINE) -> void:
	draw_rect(rect, fill)
	draw_rect(rect, edge, false, 1)
	draw_line(rect.position, rect.position + Vector2(19, 0), GOLD, 2, true)
	draw_line(rect.position, rect.position + Vector2(0, 19), GOLD, 2, true)
	draw_line(rect.end, rect.end - Vector2(19, 0), GOLD, 2, true)
	draw_line(rect.end, rect.end - Vector2(0, 19), GOLD, 2, true)

func menu() -> void:
	for i in 62:
		draw_rect(Rect2(i * 13, 0, 14, 720), Color(0.026, 0.06, 0.09, 0.98 * pow(1.0 - i / 62.0, 1.45)))
	label("T H E   B R A S S   O B S E R V A T O R Y", Vector2(101, 235), 13, GOLD, mono)
	draw_line(Vector2(101, 250), Vector2(625, 250), Color("#a5835b"), 1, true)
	label("RULEBREAKER", Vector2(92, 349), 88, IVORY, serif)
	label("Break the rules. Survive the chaos.", Vector2(101, 388), 23, CYAN)
	label("WASD / arrows   Move      SPACE   Dash      ESC   Pause", Vector2(101, 548), 15, DIM, mono)
	if run.best > 0.0:
		label("PERSONAL BEST   " + run.clock(run.best), Vector2(101, 590), 15, GOLD, mono)

func heart(at: Vector2, full: bool) -> void:
	var points := PackedVector2Array()
	for i in 42:
		var angle := TAU * i / 42
		points.append(at + Vector2(16 * pow(sin(angle), 3), -(13 * cos(angle) - 5 * cos(angle * 2) - 2 * cos(angle * 3) - cos(angle * 4))) * 0.66)
	draw_colored_polygon(points, Color("#f38a76") if full else Color("#25343c"))
	points.append(points[0])
	draw_polyline(points, Color("#ffcfac") if full else LINE, 1.2, true)

func meter(at: Vector2, width: float, fraction: float, tint: Color) -> void:
	draw_rect(Rect2(at, Vector2(width, 4)), Color("#25363d"))
	draw_rect(Rect2(at, Vector2(width * clampf(fraction, 0, 1), 4)), tint)

func hud() -> void:
	draw_rect(Rect2(0, 0, 1280, 86), Color("#090f19f5"))
	draw_line(Vector2(54, 85), Vector2(1226, 85), Color("#997850"), 1, true)
	label("INTEGRITY", Vector2(55, 23), 12, DIM, mono)
	for i in 3:
		heart(Vector2(65 + 32 * i, 48), i < run.player.hearts)
	label("DASH", Vector2(188, 23), 12, DIM, mono)
	var player = run.player
	for i in player.max_charges:
		var bar: float = 78.0 / player.max_charges
		var progress := 1.0 if i < player.charges else 0.0
		if i == player.charges:
			progress = 1.0 - player.recharge / 2.0
		meter(Vector2(188 + i * (bar + 4), 48), bar, progress, CYAN)
	label("SURVIVAL", Vector2(640, 22), 11, GOLD, mono, true)
	label(run.clock(run.seconds), Vector2(640, 58), 30, IVORY, mono, true)
	label("BEST   " + run.clock(run.best), Vector2(800, 48), 14, DIM, mono)
	if run.rules.owned.size() == Cards.DATA.size() - Cards.MASTERY.size() + 1:
		label("BUILD COMPLETE", Vector2(981, 47), 14, GOLD, mono)
	else:
		label("NEXT RULE  %02ds" % maxi(0, ceili(run.next_draft - run.seconds)), Vector2(981, 33), 14, IVORY, mono)
		meter(Vector2(982, 47), 154, 1.0 - (run.next_draft - run.seconds) / 20, GOLD)
	if run.king.active:
		var phase: int = run.king.phase()
		var box := Rect2(480, 98, 320, 52)
		panel(box, Color("#151a21f0"), Color("#94674f"))
		label("THE CLOCKWORK KING   /   " + str(phase + 1), Vector2(640, 118), 12, GOLD, mono, true)
		label(run.king.NAMES[phase], Vector2(640, 136), 11, DIM, mono, true)
		meter(Vector2(493, 145), 294, 1.0 - run.king.elapsed / run.king.DURATION, Color("#f19268"))
	elif run.encounters.mini_phase >= 0:
		panel(Rect2(488, 98, 304, 52), Color("#0c252ff0"), CYAN)
		label("THE RIFT WARDEN  /  " + str(run.encounters.mini_phase + 1), Vector2(640, 122), 13, CYAN, mono, true)
		meter(Vector2(501, 140), 278, 1.0 - (run.seconds - run.encounters.mini_start) / run.encounters.MINI_LENGTH, CYAN)
	elif not run.encounters.event_name.is_empty():
		label(run.encounters.event_name, Vector2(640, 105), 12, Color("#cab0ff"), mono, true)
	if run.banner_left > 0 and run.mode == "play":
		label(run.banner, Vector2(640, 209), 32, GOLD, serif, true)
		draw_line(Vector2(566, 224), Vector2(714, 224), GOLD, 1, true)
	draw_rect(Rect2(0, 675, 1280, 45), Color("#090f19f5"))
	draw_line(Vector2(54, 675), Vector2(1226, 675), Color("#997850"), 1, true)
	if run.rules.owned.is_empty():
		var guide := "WASD / ARROWS  Move       SPACE  Dash through danger"
		if run.seconds > 1.4:
			guide = "Dashed lines warn. Space dashes through active hazards."
		label(guide, Vector2(57, 702), 14, DIM, mono)
	else:
		var x := 57.0
		for id in run.rules.owned:
			icon(id, Vector2(x + 12, 697), 9, card_color(id), false)
			if not run.rules.ready(id) and run.rules.cooldown.get(id, 0.0) > 0:
				meter(Vector2(x, 712), 24, 0.25, DIM)
			x += 37
		label("ESC  Inspect build", Vector2(1047, 702), 13, DIM, mono)

func card_color(id: String) -> Color:
	match Cards.DATA[id][1]:
		"RARE":
			return CYAN
		"EPIC":
			return Color("#d0b6ff")
		"MASTERY":
			return Color("#f3b2d7")
	return GOLD

func icon(id: String, at: Vector2, radius: float, tint: Color, ornate := true) -> void:
	draw_set_transform(at, 0, Vector2.ONE * radius / 48.0)
	var ink := Color(tint, 0.22)
	if ornate:
		draw_circle(Vector2.ZERO, 65, Color(tint, 0.055), true, -1, true)
		draw_circle(Vector2.ZERO, 60, ink, false, 2, true)
		draw_circle(Vector2.ZERO, 52, ink, false, 1, true)
		for i in 36:
			var point := Vector2.from_angle(i * TAU / 36)
			draw_line(point * (48 if i % 3 == 0 else 55), point * 59, ink, 1.5, true)
		for i in 4:
			var point := Vector2.from_angle(i * TAU / 4) * 68
			draw_colored_polygon(PackedVector2Array([point + Vector2.UP * 4, point + Vector2.RIGHT * 4, point + Vector2.DOWN * 4, point + Vector2.LEFT * 4]), tint)
	match id:
		"double", "momentum", "trail", "rift":
			var count := 2 if id == "double" else 3
			for i in count:
				var x := (i - (count - 1) / 2.0) * 18
				var a := Vector2(x - 14, -26 + i * 2)
				var b := Vector2(x + 8, 0)
				var c := Vector2(x - 14, 26 - i * 2)
				draw_polyline(PackedVector2Array([a, b, c]), Color(tint, 0.29 + 0.69 * (i + 1) / count), 7, true)
		"reflect", "bubble", "guardian", "aegis":
			if id == "bubble":
				draw_circle(Vector2.ZERO, 31, tint, false, 4, true)
				draw_arc(Vector2.ZERO, 22, 3.4, 4.9, 20, tint, 4, true)
			else:
				var badge := PackedVector2Array([Vector2(0,-34), Vector2(27,-20), Vector2(23,13), Vector2(0,34), Vector2(-23,13), Vector2(-27,-20), Vector2(0,-34)])
				draw_colored_polygon(badge, ink)
				draw_polyline(badge, tint, 4, true)
				if id == "guardian":
					draw_line(Vector2(-36,14), Vector2(36,-14), tint, 4, true)
					draw_circle(Vector2(33,-14), 9, tint, true, -1, true)
		"clock", "frozen", "overclock", "tempo":
			draw_arc(Vector2.ZERO, 31, -2.7, 2.85, 60, tint, 4, true)
			for i in 8:
				var d := Vector2.from_angle(i * TAU / 8)
				draw_line(d * 23, d * 29, tint, 2, true)
			draw_polyline(PackedVector2Array([Vector2(0,-18), Vector2.ZERO, Vector2(15,8)]), tint, 5, true)
			if id == "frozen":
				draw_line(Vector2(-28, 30), Vector2(29, -31), tint, 3, true)
			if id == "overclock":
				draw_circle(Vector2(28, -27), 8, tint, true, -1, true)
		_:
			for i in (5 if id == "domino" else 4):
				var p := Vector2.from_angle(i * TAU / (5.0 if id == "domino" else 4.0) - PI / 2) * 24
				draw_line(p * 0.34, p * 0.83, tint, 3, true)
				var glyph := PackedVector2Array([p + Vector2.UP * 9, p + Vector2.RIGHT * 8, p + Vector2.DOWN * 9, p + Vector2.LEFT * 8, p + Vector2.UP * 9])
				draw_polyline(glyph, tint, 3, true)
			draw_circle(Vector2.ZERO, 5, tint, true, -1, true)
	draw_set_transform(Vector2.ZERO)

func veil() -> void:
	var amount := smoothstep(0.0, 0.24, entered) if run.mode in ["over", "draft"] else 1.0
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.024, 0.047, 0.086, lerpf(0.59, 0.85, amount)))

func draft() -> void:
	veil()
	label("THE ARENA IS PAUSED", Vector2(640, 101), 13, GOLD, mono, true)
	label("Choose a mastery" if run.mastery_draft else "Rewrite a rule", Vector2(640, 159), 57, IVORY, serif, true)
	label("One specialization for the rest of this run." if run.mastery_draft else "Choose one rule for the rest of this run.", Vector2(640, 187), 16, DIM, sans, true)
	for i in run.offers.size():
		var id: String = run.offers[i]
		var rect := card_rect(i)
		var tint := card_color(id)
		var active := id == hovered
		panel(rect, Color("#1c2b36") if active else DARK, tint if active else Color(tint, 0.53))
		draw_rect(Rect2(rect.position + Vector2(10, 10), Vector2(rect.size.x - 20, 150)), Color(tint, 0.055))
		icon(id, rect.position + Vector2(144, 85), 46, tint)
		var x := rect.position.x + 21
		var y := rect.position.y
		var meta: String = Cards.DATA[id][1] + "  /  " + Cards.DATA[id][3].to_upper()
		label(meta, Vector2(x, y + 184), 11, tint, mono)
		label(Cards.DATA[id][0], Vector2(x, y + 219), 28, IVORY, serif)
		wrap_text(Cards.DATA[id][2], Vector2(x, y + 251), rect.size.x - 42, 16)
		var hint := Cards.hint(id, run.rules.owned)
		if not hint.is_empty():
			wrap_text(hint, Vector2(x, y + 329), rect.size.x - 54, 13, CYAN)
		label(str(i + 1), rect.position + Vector2(257, 369), 12, DIM, mono)
	if not run.reroll and not run.mastery_draft:
		label("Reroll used", Vector2(640, 655), 14, DIM, sans, true)

func selection() -> void:
	veil()
	var id: String = run.selected
	var tint := card_color(id)
	panel(Rect2(360, 128, 560, 477), DARK, tint)
	var glow := minf(1, entered * 3.6)
	icon(id, Vector2(640, 281), 66 + 6 * (1.0 - glow), Color(tint, 0.55 + 0.45 * glow))
	label("RULE REWRITTEN", Vector2(640, 175), 13, tint, mono, true)
	label(Cards.DATA[id][0], Vector2(640, 416), 52, IVORY, serif, true)
	var desc: String = Cards.DATA[id][2]
	var text_width := sans.get_string_size(desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	wrap_text(desc, Vector2(maxf(402, 640 - text_width / 2), 454), 476, 16, DIM)
	if run.banner_left > 0 and Cards.LINKS.any(func(link): return link[1].to_upper() == run.banner):
		label(run.banner, Vector2(640, 505), 15, GOLD, mono, true)

func summary(pause: bool) -> void:
	veil()
	panel(Rect2(263, 112, 754, 521))
	var title: String = "Paused" if pause else run.clock(run.seconds)
	var eyebrow := "CURRENT RUN" if pause else ("NEW PERSONAL BEST" if run.was_best else "RUN COMPLETE")
	label(eyebrow, Vector2(640, 159), 13, GOLD, mono, true)
	label(title, Vector2(640, 231), 68, IVORY, serif, true)
	var detail: String = "Survival  " + run.clock(run.seconds) if pause else "Final hit from " + run.cause
	label(detail, Vector2(640, 264), 16, DIM, sans, true)
	draw_line(Vector2(291, 288), Vector2(989, 288), LINE, 1, true)
	label("ACTIVE RULES", Vector2(291, 322), 13, GOLD, mono)
	if run.rules.owned.is_empty():
		label("First draft at 00:20", Vector2(291, 355), 17, DIM)
	var i := 0
	var inspected := ""
	for id in run.rules.owned:
		var at := Vector2(303 + (i % 3) * 231, 349 + floori(i / 3.0) * 32)
		icon(id, at, 12, card_color(id), false)
		var hit := Rect2(at - Vector2(13, 14), Vector2(215, 29))
		if hit.has_point(get_local_mouse_position()):
			inspected = id
			draw_rect(hit, Color(card_color(id), 0.11))
		label(Cards.DATA[id][0], at + Vector2(23, 6), 16)
		i += 1
	if not inspected.is_empty():
		wrap_text(Cards.DATA[inspected][2], Vector2(291, 503), 692, 16, card_color(inspected))
		return
	var status := "%d bosses   /   %d dashes   /   %d near misses" % [run.king.survived + run.encounters.mini_clears, run.player.dashes, run.near_misses]
	label(status, Vector2(291, 499), 14, DIM, mono)
	if not run.rules.combos.is_empty():
		var discoveries := PackedStringArray()
		for link in Cards.LINKS:
			if link[0] in run.rules.combos:
				discoveries.append(link[1])
		var latest := discoveries.slice(maxi(0, discoveries.size() - 3))
		label("DISCOVERED  " + "  /  ".join(latest), Vector2(291, 529), 13, GOLD, mono)
