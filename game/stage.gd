extends Node2D

const Hazards = preload("res://game/hazards.gd")
const ARENA = Hazards.ARENA
const BACK = preload("res://art/observatory.png")
const KING = preload("res://art/king.png")
const INK = Color("#111926")
const IVORY = Color("#f8f0df")
const COPPER = Color("#ffae68")
const HOT = Color("#f46e53")
const CYAN = Color("#77f4df")

var run: Node
var sparks: Array[Dictionary] = []
var ripples: Array[Dictionary] = []
var tags: Array[Dictionary] = []
var ghosts: Array[Dictionary] = []
var visual_rng := RandomNumberGenerator.new()
var visual_time := 0.0
var ghost_wait := 0.0

func reset() -> void:
	sparks.clear()
	ripples.clear()
	tags.clear()
	ghosts.clear()
	ghost_wait = 0.0

func _process(dt: float) -> void:
	if run.mode in ["menu", "over"]:
		visual_time += dt
	if run.mode == "over":
		advance_effects(dt)
	queue_redraw()

func step(dt: float) -> void:
	visual_time += dt
	advance_effects(dt)
	var player = run.player
	ghost_wait -= dt
	if player.velocity.length() > 30.0 and ghost_wait <= 0:
		var dash: bool = player.dash_active
		ghost_wait = 0.022 if dash else 0.046
		ghosts.append({"at": player.pos, "facing": player.facing, "life": 0.23 if dash else 0.18, "dash": dash})

func advance_effects(dt: float) -> void:
	for effect_list in [sparks, ripples, tags, ghosts]:
		for item in effect_list:
			item.life -= dt
	# Purge effects in-place so all lists remain bounded during endless play.
	sparks = sparks.filter(func(item): return item.life > 0)
	ripples = ripples.filter(func(item): return item.life > 0)
	tags = tags.filter(func(item): return item.life > 0)
	ghosts = ghosts.filter(func(item): return item.life > 0)
	for spark in sparks:
		spark.at += spark.vel * dt
		spark.vel *= pow(0.11, dt)

func burst(at: Vector2, color: Color, radius: float, count: int) -> void:
	ripples.append({"at": at, "color": color, "radius": radius, "life": 0.46})
	for index in mini(count, 46):
		var direction := Vector2.from_angle(TAU * index / count + visual_rng.randf_range(-0.14, 0.14))
		sparks.append({"at": at, "vel": direction * visual_rng.randf_range(45, 288), "color": color, "life": visual_rng.randf_range(0.22, 0.58)})

func tag(title: String, at: Vector2, color: Color) -> void:
	tags.append({"title": title, "at": at, "color": color, "life": 1.05})

func _draw() -> void:
	draw_texture_rect(BACK, Rect2(0, 0, 1280, 720), false)
	if run.mode == "menu":
		draw_rect(Rect2(0, 0, 1280, 720), Color("#07101a55"))
		orrery(Vector2(967, 370), 153, visual_time * 0.19, COPPER)
		draw_texture_rect(KING, Rect2(781, 192 + sin(visual_time * 1.3) * 7, 372, 350), false)
		return
	draw_rect(ARENA, Color("#ccb48870"), false, 1)
	draw_rect(ARENA.grow(3), Color("#0a141e70"), false, 2)
	for corner in [ARENA.position, Vector2(ARENA.end.x, ARENA.position.y), Vector2(ARENA.position.x, ARENA.end.y), ARENA.end]:
		var inward: Vector2 = corner.direction_to(ARENA.get_center()).sign()
		draw_line(corner, corner + Vector2(inward.x * 20, 0), COPPER, 2, true)
		draw_line(corner, corner + Vector2(0, inward.y * 20), COPPER, 2, true)
	if run.king.active:
		draw_king()
	for h in run.hazards.live:
		hazard(h)
	draw_rules()
	for ghost in ghosts:
		var tint := Color(CYAN, ghost.life * 2.25)
		var at: Vector2 = ghost.at
		if ghost.dash:
			draw_line(at - ghost.facing * 24, at + ghost.facing * 4, tint, 5, true)
			draw_line(at - ghost.facing * 27 + Vector2(0, 7), at - ghost.facing * 5 + Vector2(0, 7), Color(tint, tint.a * 0.5), 1.5, true)
		else:
			draw_circle(at + Vector2(0, 6), 2.4, tint, true, -1, true)
	if run.player.hearts > 0:
		character(run.player.pos)
	for pulse in ripples:
		var left: float = pulse.life / 0.46
		draw_arc(pulse.at, lerpf(pulse.radius, 8, left), 0, TAU, 48, Color(pulse.color, left * 0.78), 1 + left * 3, true)
	for spark in sparks:
		draw_line(spark.at, spark.at - spark.vel.normalized() * (3 + spark.life * 11), Color(spark.color, minf(1, spark.life * 2)), 1.8, true)
	for popup in tags:
		var font := ThemeDB.fallback_font
		var at: Vector2 = popup.at - Vector2(font.get_string_size(popup.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x / 2, 29 + (1.05 - popup.life) * 36)
		at = at.clamp(Vector2(66, 136), Vector2(1120, 643))
		draw_string_outline(font, at, popup.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, INK)
		draw_string(font, at, popup.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(popup.color, minf(1, popup.life * 2.5)))

func draw_king() -> void:
	var at := Vector2(640, 380)
	var entry: float = smoothstep(0.0, 2.3, run.king.elapsed)
	var phase_mix := smoothstep(0.0, 1.0, fmod(run.king.elapsed, 13.0))
	var phase_color := [COPPER, Color("#f99255"), Color("#f9bf79")][run.king.phase()] as Color
	var wing := lerpf(58, 172, entry)
	for side in [-1, 1]:
		var angle: float = run.king.elapsed * (0.28 if side == 1 else -0.46)
		var offset := Vector2(side * wing, 0)
		var gear_at := at + offset.rotated(sin(run.king.elapsed * 0.7) * 0.19)
		orrery(gear_at, 39 + run.king.phase() * 8 * phase_mix, angle, Color(phase_color, 0.44))
		draw_line(at + offset.normalized() * 78, gear_at, Color(phase_color, 0.24), 4, true)
	for hand in [Vector2(0, -124).rotated(run.king.elapsed * 0.57), Vector2(0, -95).rotated(run.king.elapsed * -0.26)]:
		draw_line(at, at + hand, Color(phase_color, 0.38), 3, true)
		draw_circle(at + hand, 4, Color(phase_color, 0.60), true, -1, true)
	var alpha := lerpf(0.8, 0.38, entry)
	orrery(at, 110 + run.king.phase() * 9, run.king.elapsed * 0.36, Color(COPPER, 0.56))
	var size := lerpf(294, 219, entry)
	draw_texture_rect(KING, Rect2(at - Vector2.ONE * size / 2 + Vector2(0, 4 * sin(visual_time * 1.7)), Vector2.ONE * size), false, Color(1, 1, 1, alpha))

func orrery(at: Vector2, radius: float, turn: float, tint: Color) -> void:
	draw_arc(at, radius, 0, TAU, 94, Color(tint, tint.a * 0.46), 1.0, true)
	draw_arc(at, radius * 0.9, 0, TAU, 94, Color(tint, tint.a * 0.37), 1.0, true)
	for i in 48:
		var d := Vector2.from_angle(turn + i * TAU / 48)
		draw_line(at + d * (radius - (13 if i % 4 == 0 else 5)), at + d * (radius + 2), Color(tint, tint.a * 0.62), 1.0, true)
	for i in 4:
		var t := turn + i * TAU / 4
		draw_arc(at, radius + 8, t, t + 0.53, 14, tint, 2.5, true)

func hazard(h: Dictionary) -> void:
	var warning: bool = h.age < h.warn
	var tint := COPPER if warning else HOT
	var phase := clampf(h.age / h.warn, 0.0, 1.0)
	var at: Vector2 = h.at
	match h.kind:
		"cog":
			var radius: float = h.radius
			if warning:
				dashes(at, radius + 8, 0, TAU, tint, 9)
				draw_arc(at, radius + 4, -PI / 2, -PI / 2 + TAU * phase, 28, IVORY, 2, true)
				draw_line(at, at + h.vel.normalized() * 46, tint, 2, true)
			else:
				if h.safe > 0:
					tint = CYAN
				for i in 3:
					var tail: Vector2 = at - h.vel.normalized() * float(i + 1) * 9
					draw_circle(tail, radius * (0.87 - 0.20 * i), Color(tint, 0.18 - i * 0.045), true, -1, true)
				cog(at, radius, h.age * 5.2, tint)
		"impact":
			var radius: float = h.radius
			draw_circle(at, radius, Color(tint, 0.12 if warning else 0.29), true, -1, true)
			if warning:
				dashes(at, radius, 0, TAU, tint, 14)
				draw_arc(at, radius * 0.63, -PI / 2, -PI / 2 + TAU * phase, 35, tint, 2, true)
				draw_line(at - Vector2(8, 8), at + Vector2(8, 8), tint, 2, true)
				draw_line(at + Vector2(-8, 8), at + Vector2(8, -8), tint, 2, true)
			else:
				draw_arc(at, radius, 0, TAU, 52, tint, 5, true)
				for i in 9:
					var d := Vector2.from_angle(i * TAU / 9.0 + 0.45)
					draw_line(at + d * radius * 0.09, at + d * radius * 0.96, Color(IVORY, 0.70), 1.7, true)
				draw_circle(at, 7, IVORY, true, -1, true)
		"ring":
			var a: float = h.gap + 0.53
			var b: float = h.gap + TAU - 0.53
			if warning:
				dashes(at, 31 + phase * 30, a, b, tint, 19)
				for s in [-1, 1]:
					var d := Vector2.from_angle(h.gap + s * 0.53)
					draw_line(at + d * 22, at + d * 139, Color(CYAN, 0.74), 2, true)
				draw_arc(at, 17, -PI / 2, -PI / 2 + phase * TAU, 32, IVORY, 2, true)
			else:
				var radius: float = maxf(2, (h.age - h.warn) * h.speed)
				draw_arc(at, radius, a, b, 125, Color(tint, 0.25), 19, true)
				draw_arc(at, radius, a, b, 125, tint, 8, true)
				draw_arc(at, radius + 3, a, b, 125, IVORY, 1.4, true)
		"gate":
			var axis := Hazards.gate_axis(h)
			var gap: float = h.gap
			var low := ARENA.position.y if h.vertical else ARENA.position.x
			var high := ARENA.end.y if h.vertical else ARENA.end.x
			gate_segment(axis, low, gap - 74, h.vertical, tint, warning)
			gate_segment(axis, gap + 74, high, h.vertical, tint, warning)
			if warning:
				var start := Vector2(axis, gap) if h.vertical else Vector2(gap, axis)
				var direction := Vector2.RIGHT if h.vertical else Vector2.DOWN
				if h.reverse:
					direction *= -1
				var length := ARENA.size.x if h.vertical else ARENA.size.y
				var perpendicular := direction.orthogonal() * 71
				for boundary in [start + perpendicular, start - perpendicular]:
					for marker in floori(length / 33.0):
						var at_marker: Vector2 = boundary + direction * (8 + marker * 33)
						draw_line(at_marker, at_marker + direction * 12, Color(CYAN, 0.12 + phase * 0.24), 1.3, true)
				draw_line(start, start + direction * 55, CYAN, 2, true)
				var point := start + direction * (29 + 41 * phase)
				draw_line(point - direction * 12 + direction.orthogonal() * 7, point, CYAN, 2, true)
				draw_line(point - direction * 12 - direction.orthogonal() * 7, point, CYAN, 2, true)

func gate_segment(axis: float, low: float, high: float, vertical: bool, tint: Color, warning: bool) -> void:
	var start := Vector2(axis, low) if vertical else Vector2(low, axis)
	var end := Vector2(axis, high) if vertical else Vector2(high, axis)
	var direction := start.direction_to(end)
	draw_line(start, end, Color(tint, 0.28), 25, true)
	if not warning:
		draw_line(start, end, tint, 15, true)
		draw_line(start, end, INK, 4, true)
	for i in floori((high - low) / 20):
		var p := start + direction * (10 + 20 * i)
		draw_line(p + direction.orthogonal() * 7 - direction * 4, p - direction.orthogonal() * 7 + direction * 4, tint if warning else IVORY, 2, true)
	draw_circle(end, 5, tint, true, -1, true)
	draw_circle(start, 5, tint, true, -1, true)

func dashes(at: Vector2, radius: float, start: float, finish: float, tint: Color, count: int) -> void:
	var angle := (finish - start) / count
	for i in count:
		draw_arc(at, radius, start + i * angle, start + (i + 0.58) * angle, 6, tint, 2.5, true)

func cog(at: Vector2, radius: float, rotation: float, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in 40:
		var depth := 1.0 if i % 4 in [1, 2] else 0.77
		points.append(at + Vector2.from_angle(rotation + i * TAU / 40) * radius * depth)
	draw_circle(at, radius + 4, Color(tint, 0.17), true, -1, true)
	draw_colored_polygon(points, tint)
	draw_circle(at, radius * 0.67, INK, true, -1, true)
	draw_circle(at, radius * 0.56, tint, false, 1, true)
	for i in 3:
		var d := Vector2.from_angle(rotation + i * TAU / 3)
		draw_line(at + d * radius * 0.14, at + d * radius * 0.57, tint, 2, true)
	draw_circle(at, radius * 0.17, IVORY, true, -1, true)

func character(at: Vector2) -> void:
	var player = run.player
	var gait := sin(visual_time * 27) * minf(1.0, player.velocity.length() / 160)
	var side := -1.0 if player.facing.x < -0.15 else 1.0
	var back: Vector2 = -player.facing
	draw_set_transform(at + Vector2(0, -absf(gait) * 1.7))
	draw_circle(Vector2(0, 7), 18, Color("#060d17ad"), true, -1, true)
	var scarf := PackedVector2Array([Vector2(0, -1), back * 15 + Vector2(0, -1), back * 32 + Vector2(0, sin(visual_time * 13) * 3 - 6), back * 25 + Vector2(0, 3), back * 10 + Vector2(0, 5)])
	draw_colored_polygon(scarf, Color("#db985a"))
	draw_line(Vector2(-5, 7), Vector2(-7 + gait * 3, 13), INK, 6, true)
	draw_line(Vector2(5, 7), Vector2(7 - gait * 3, 13), INK, 6, true)
	draw_colored_polygon(PackedVector2Array([Vector2(-10, -1), Vector2(10, -1), Vector2(12, 10), Vector2(0, 13), Vector2(-11, 9)]), Color("#206e77"))
	draw_line(Vector2(-7, 7), Vector2(8, 6), CYAN, 1.4, true)
	draw_circle(Vector2(0, -7), 12, INK, true, -1, true)
	draw_colored_polygon(PackedVector2Array([Vector2(-11, -11), Vector2(-7, -17), Vector2(6, -17), Vector2(11, -11), Vector2(10, -4), Vector2(0, -1), Vector2(-10, -5)]), IVORY)
	draw_colored_polygon(PackedVector2Array([Vector2(-8 + side * 2, -11), Vector2(8 + side * 2, -11), Vector2(7 + side * 2, -5), Vector2(-7 + side * 2, -5)]), Color("#123747"))
	draw_line(Vector2(-4 + side * 3, -8), Vector2(4 + side * 3, -8), CYAN, 2.4, true)
	if player.grace > 0 or player.dash_active:
		var opacity := 0.55 + 0.18 * sin(visual_time * 17.0)
		dashes(Vector2.ZERO, 20, visual_time, visual_time + TAU, Color(CYAN, opacity), 5)
	draw_set_transform(Vector2.ZERO)

func draw_rules() -> void:
	var rules = run.rules
	if rules.zone_left > 0:
		draw_circle(rules.zone, 163, Color("#a980ed1d"), true, -1, true)
		dashes(rules.zone, 163, visual_time * 0.13, visual_time * 0.13 + TAU, Color("#bb9ef387"), 32)
	for trail in rules.trails:
		var tint := Color(0.37, 0.9, 1.0, trail.left * 0.21)
		draw_line(trail.from, trail.to, tint, 41, true)
		draw_line(trail.from, trail.to, Color(tint, tint.a * 1.65), 2, true)
	if rules.owned.has("guardian"):
		cog(rules.guardian_pos, 11 if rules.ready("guardian") else 7, visual_time * -3, CYAN)
	if rules.ready("bubble"):
		draw_arc(run.player.pos, 24, -2.8, -0.35, 31, Color(CYAN, 0.76), 2.0, true)
	if rules.ready("reflect"):
		dashes(run.player.pos, 41, visual_time, visual_time + TAU, Color(CYAN, 0.65), 4)
