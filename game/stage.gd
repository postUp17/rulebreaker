extends Node2D

const Patterns = preload("res://game/patterns.gd")
const Hazards = preload("res://game/hazards.gd")
const ARENA = Hazards.ARENA
const BACK = preload("res://art/observatory.png")
const KING = preload("res://art/king.png")
const WARDEN = preload("res://art/warden.png")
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
var scarf := Vector2.LEFT
var ambient_rng := RandomNumberGenerator.new()
var motes: Array[Vector3] = []

func _ready() -> void:
	ambient_rng.seed = 1377
	for i in 52:
		motes.append(Vector3(ambient_rng.randf_range(0, 1280), ambient_rng.randf_range(0, 550), ambient_rng.randf_range(0, TAU)))

func reset() -> void:
	sparks.clear()
	ripples.clear()
	tags.clear()
	ghosts.clear()
	ghost_wait = 0.0
	scarf = Vector2.LEFT
	visual_time = 0.0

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
	scarf = scarf.lerp(-player.facing, 1.0 - exp(-12.0 * dt))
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
	atmosphere()
	draw_rect(ARENA, Color("#ccb48870"), false, 1)
	draw_rect(ARENA.grow(3), Color("#0a141e70"), false, 2)
	for corner in [ARENA.position, Vector2(ARENA.end.x, ARENA.position.y), Vector2(ARENA.position.x, ARENA.end.y), ARENA.end]:
		var inward: Vector2 = corner.direction_to(ARENA.get_center()).sign()
		draw_line(corner, corner + Vector2(inward.x * 20, 0), COPPER, 2, true)
		draw_line(corner, corner + Vector2(0, inward.y * 20), COPPER, 2, true)
	if run.king.active:
		draw_king()
	elif run.encounters.mini_phase >= 0:
		draw_warden()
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
		"cog", "orb", "split", "spiral":
			var radius: float = h.radius
			if warning:
				dashes(at, radius + 8, 0, TAU, tint, 9)
				draw_arc(at, radius + 4, -PI / 2, -PI / 2 + TAU * phase, 28, IVORY, 2, true)
				draw_line(at, at + h.get("vel", Vector2.ZERO).normalized() * (46 + radius), tint, 2, true)
			else:
				if h.safe > 0:
					tint = CYAN
				for i in 3:
					var tail: Vector2 = at - h.get("vel", Vector2.ZERO).normalized() * float(i + 1) * 9
					draw_circle(tail, radius * (0.87 - 0.20 * i), Color(tint, 0.18 - i * 0.045), true, -1, true)
				if h.kind in ["cog", "split"]:
					cog(at, radius, h.age * 5.2, tint)
					if h.kind == "split":
						cog(at, radius * 0.56, h.age * -3.0, Color("#f9db9d") if h.safe == 0 else CYAN)
						for i in 3:
							var d := Vector2.from_angle(h.age * 2.7 + i * TAU / 3)
							draw_line(at + d * 8, at + d * (radius - 4), IVORY, 2.0, true)
				else:
					energy_ball(h, tint)
		"impact":
			var radius: float = h.radius
			draw_circle(at, radius, Color(tint, 0.12 if warning else 0.29), true, -1, true)
			if warning:
				dashes(at, radius, 0, TAU, tint, 14)
				draw_arc(at, radius * 0.63, -PI / 2, -PI / 2 + TAU * phase, 35, tint, 2, true)
				draw_line(at - Vector2(8, 8), at + Vector2(8, 8), tint, 2, true)
				draw_line(at + Vector2(-8, 8), at + Vector2(8, -8), tint, 2, true)
				var fall := smoothstep(0.56, 1.0, phase)
				if fall > 0:
					var meteor := at + Vector2(-82, -151) * (1.0 - fall)
					draw_line(meteor + Vector2(-29, -54), meteor, Color(tint, fall * 0.34), 14 * fall, true)
					draw_line(meteor + Vector2(-16, -31), meteor, Color(IVORY, fall * 0.82), 3 * fall, true)
					draw_circle(meteor, 6 * fall, Color(tint, fall), true, -1, true)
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
			gate_segment(axis, low, gap - h.gap_width, h.vertical, tint, warning)
			gate_segment(axis, gap + h.gap_width, high, h.vertical, tint, warning)
			if warning:
				var start := Vector2(axis, gap) if h.vertical else Vector2(gap, axis)
				var direction := Vector2.RIGHT if h.vertical else Vector2.DOWN
				if h.reverse:
					direction *= -1
				var length := ARENA.size.x if h.vertical else ARENA.size.y
				var perpendicular: Vector2 = direction.orthogonal() * (h.gap_width - 3)
				for boundary in [start + perpendicular, start - perpendicular]:
					for marker in floori(length / 33.0):
						var at_marker: Vector2 = boundary + direction * (8 + marker * 33)
						draw_line(at_marker, at_marker + direction * 12, Color(CYAN, 0.12 + phase * 0.24), 1.3, true)
				draw_line(start, start + direction * 55, CYAN, 2, true)
				var point := start + direction * (29 + 41 * phase)
				draw_line(point - direction * 12 + direction.orthogonal() * 7, point, CYAN, 2, true)
				draw_line(point - direction * 12 - direction.orthogonal() * 7, point, CYAN, 2, true)
		"beam":
			laser(h, warning, phase)
		"collapse", "refuge":
			safe_floor(h, warning)
		"gravity":
			swirl(at, h.radius, Color("#a38fff") if warning else Color("#ed8af3"), h.age, warning)
			if not warning:
				draw_circle(at, 29, Color("#fa9074"), false, 4, true)
				draw_circle(at, 21, Color("#160b2b"), true, -1, true)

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
	var back: Vector2 = scarf
	var squash := Vector2(1.48, 1.25) if player.dash_active else Vector2(1.36, 1.36 - absf(gait) * 0.035)
	var bob := -absf(gait) * 2.2 + sin(visual_time * 4.3) * (1.0 - absf(gait))
	draw_set_transform(at + Vector2(0, bob), 0.11 * player.velocity.x / 227.0, squash)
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
	var blink := fmod(visual_time, 4.2) > 4.06
	draw_line(Vector2(-4 + side * 3, -8), Vector2(4 + side * 3, -8), CYAN, 1.0 if blink else 2.4, true)
	draw_line(Vector2(-8, 0), Vector2(6, 1), Color("#ffb067"), 2.0, true)
	draw_line(Vector2(-7, -15), Vector2(4, -15), Color.WHITE, 1.0, true)
	if player.grace > 0 or player.dash_active:
		var opacity := 0.55 + 0.18 * sin(visual_time * 17.0)
		dashes(Vector2.ZERO, 20, visual_time, visual_time + TAU, Color(CYAN, opacity), 5)
	draw_set_transform(Vector2.ZERO)

func draw_rules() -> void:
	var rules = run.rules
	if rules.zone_left > 0:
		draw_circle(rules.zone, 163, Color("#a980ed24"), true, -1, true)
		orrery(rules.zone, 161, visual_time * -0.65, Color("#d0acffd0"))
		for i in 4:
			var t: float = fmod(visual_time * 0.8 + i * 0.25, 1.0)
			draw_arc(rules.zone, 30 + t * 132, t * TAU, t * TAU + 2.5, 25, Color(0.67, 0.76, 1.0, (1 - t) * 0.48), 2, true)
	if rules.vortex_left > 0 and rules.captures < 2:
		swirl(rules.vortex, 184, Color("#bd79ff"), visual_time * 1.8, false)
	for connection in rules.links:
		var opacity: float = connection.left / 0.36
		var start: Vector2 = connection.from
		var end: Vector2 = connection.to
		var zigzag := PackedVector2Array([start, start.lerp(end, 0.30) + Vector2(0, -13), start.lerp(end, 0.55) + Vector2(0, 11), start.lerp(end, 0.82) + Vector2(0, -10), end])
		draw_polyline(zigzag, Color(CYAN, opacity * 0.78), 7, true)
		draw_polyline(zigzag, Color(IVORY, opacity), 2, true)
	for trail in rules.trails:
		var fade: float = trail.left / trail.duration
		var tint := Color(0.55, 0.60, 1.0, fade * 0.29) if trail.scale < 0.1 else Color(0.37, 0.9, 1.0, fade * 0.28)
		draw_line(trail.from, trail.to, tint, 59, true)
		draw_line(trail.from, trail.to, Color(tint, tint.a * 1.5), 19, true)
		draw_line(trail.from, trail.to, Color(IVORY, fade * 0.79), 2, true)
		for i in 5:
			var at: Vector2 = trail.from.lerp(trail.to, i / 4.0)
			draw_arc(at, 10 + sin(visual_time * 11.0 + i) * 4, 0.2, 5.5, 13, Color(tint, fade * 0.63), 1, true)
	if rules.owned.has("guardian"):
		cog(rules.guardian_pos, 11 if rules.ready("guardian") else 7, visual_time * -3, CYAN)
	if rules.ready("bubble"):
		draw_arc(run.player.pos, 24, -2.8, -0.35, 31, Color(CYAN, 0.76), 2.0, true)
	if rules.aegis_charged:
		dashes(run.player.pos, 33, 0, TAU, Color("#ffd890"), 6)
	if rules.ready("reflect"):
		dashes(run.player.pos, 41, visual_time, visual_time + TAU, Color(CYAN, 0.65), 4)

func atmosphere() -> void:
	var origin := ARENA.get_center()
	var tint := Color("#58b9c3")
	if run.king.active:
		tint = Color("#d1755e")
	elif run.encounters.event_name == "ECLIPSE ENGINE":
		tint = Color("#e689c0")
	elif not run.encounters.event_name.is_empty():
		tint = Color("#a081fa")
	elif run.encounters.mini_phase >= 0:
		tint = Color("#6ac2eb")
	elif run.seconds >= 280:
		tint = Color("#bf74c2")
	draw_rect(ARENA, Color(tint, 0.07))
	for i in 4:
		var radius := 115.0 + i * 49.0
		draw_arc(origin, radius, 0, TAU, 78, Color(tint, 0.105), 1, true)
		for j in 3:
			var start: float = visual_time * (0.11 + i * 0.023) * (-1 if i % 2 == 0 else 1) + j * TAU / 3 + i
			draw_arc(origin, radius, start, start + 0.49, 21, Color(tint, 0.29), 2, true)
	for at in [Vector2(40,151), Vector2(1239,151), Vector2(40,583), Vector2(1239,583)]:
		var pulse := 0.25 + 0.13 * sin(visual_time * 2.1 + at.x)
		draw_circle(at, 17, Color(tint, pulse * 0.31), true, -1, true)
		orrery(at, 22, visual_time * 0.42, Color(tint, pulse * 1.6))
	for mote in motes:
		var point := Vector2(fposmod(mote.x + visual_time * cos(mote.z) * 8, 1280.0), 104 + fposmod(mote.y + visual_time * 8, 562.0))
		draw_circle(point, 1.0 + 0.7 * sin(mote.z), Color(tint, 0.14 + 0.13 * sin(visual_time * 1.7 + mote.z)), true, -1, true)

func draw_warden() -> void:
	var t: float = run.seconds - run.encounters.mini_start
	var at := Vector2(640, 391 + sin(t * 2.1) * 12)
	var tint := Color("#8cebfa") if run.encounters.mini_phase == 0 else Color("#f6a473")
	var size := lerpf(42, 108, smoothstep(0.0, 1.0, t))
	orrery(at, size + 22, t * -0.48, Color(tint, 0.64))
	for i in 3:
		var d := Vector2.from_angle(t * 0.65 + i * TAU / 3)
		var pod := at + d * size
		draw_line(at, pod, Color(tint, 0.28), 13, true)
		cog(pod, 24, t * -2.1, Color(tint, 0.62))
	var extent := Vector2(1.12, 1.39) * size
	var lean := sin(t * 1.35) * 0.09
	draw_set_transform(at, lean)
	draw_texture_rect(WARDEN, Rect2(-extent / 2, extent), false, Color(Color.WHITE.lerp(tint, 0.11), 0.89))
	draw_set_transform(Vector2.ZERO)

func energy_ball(h: Dictionary, tint: Color) -> void:
	var at: Vector2 = h.at
	var radius: float = h.radius
	draw_circle(at, radius + 7, Color(tint, 0.20), true, -1, true)
	draw_circle(at, radius, Color("#6e273b") if h.safe == 0 else Color("#19666b"), true, -1, true)
	draw_circle(at, radius - 1, tint, false, 3, true)
	var turn: float = h.age * 5.0
	for i in 3:
		var angle := turn + i * TAU / 3
		draw_arc(at, radius * 0.70, angle, angle + 1.3, 13, IVORY, 2, true)
	draw_circle(at, radius * 0.24, IVORY, true, -1, true)

func laser(h: Dictionary, warning: bool, phase: float) -> void:
	var heading := Vector2.from_angle(Patterns.beam_angle(h))
	var edge := minf((ARENA.size.x * 0.5) / maxf(0.001, absf(heading.x)), (ARENA.size.y * 0.5) / maxf(0.001, absf(heading.y)))
	var from: Vector2 = h.at - heading * edge
	var to: Vector2 = h.at + heading * edge
	if warning:
		draw_line(from, to, Color(HOT, 0.16 + phase * 0.18), 18, true)
		draw_dashed_line(from, to, COPPER, 2 + phase * 1.6, 16, true, true)
		dashes(h.at, 24, 0, TAU, COPPER, 10)
		draw_arc(h.at, 31, 0, phase * TAU, 34, IVORY, 2, true)
		for side in [-1, 1]:
			var arrow_at: Vector2 = h.at + heading * side * 144
			var tangent: Vector2 = heading.orthogonal() * signf(h.spin) * side
			draw_line(arrow_at, arrow_at + tangent * 34, COPPER, 2, true)
			draw_line(arrow_at + tangent * 34, arrow_at + tangent * 24 + heading * 5, COPPER, 2, true)
			draw_line(arrow_at + tangent * 34, arrow_at + tangent * 24 - heading * 5, COPPER, 2, true)
	else:
		draw_line(from, to, Color("#fa438955"), 43, true)
		draw_line(from, to, Color("#ff607f"), 20, true)
		draw_line(from, to, Color("#ff9a9d"), 11, true)
		draw_line(from, to, IVORY, 3, true)
		draw_circle(h.at, 16, Color("#ff98a4"), false, 3, true)

func safe_floor(h: Dictionary, warning: bool) -> void:
	var at: Vector2 = Patterns.refuge_at(h) if h.kind == "refuge" else h.at
	var radius: float = h.radius
	var rim := CYAN if h.kind == "refuge" else COPPER
	var shade := Color("#b24c651a") if warning else Color("#571443b0")
	if h.kind == "collapse":
		shade = Color("#bf604929") if warning else Color("#4f223abd")
	elif run.encounters.event_name == "ECLIPSE ENGINE":
		shade = Color("#ab50793d") if warning else Color("#8e286db8")
		rim = Color("#83f1e1")
	var donut := PackedVector2Array()
	for i in 96:
		var d := Vector2.from_angle(i * TAU / 96)
		# Use the same ray to reach the rectangular arena boundary.
		var dx := (ARENA.end.x - at.x if d.x > 0 else at.x - ARENA.position.x) / maxf(0.001, absf(d.x))
		var dy := (ARENA.end.y - at.y if d.y > 0 else at.y - ARENA.position.y) / maxf(0.001, absf(d.y))
		var endpoint := at + d * minf(dx, dy)
		donut.append(endpoint)
	for i in 96:
		var j := (i + 1) % 96
		var a := at + Vector2.from_angle(i * TAU / 96) * radius
		var b := at + Vector2.from_angle((i+1) * TAU / 96) * radius
		draw_colored_polygon(PackedVector2Array([a, donut[i], donut[j], b]), shade)
		if i % 4 == 0:
			draw_line(a.lerp(donut[i], 0.35), a.lerp(donut[i], 0.9), Color(rim, 0.24), 1, true)
	if warning:
		dashes(at, radius, 0, TAU, rim, 43)
	else:
		draw_circle(at, radius, Color(rim, 0.28), false, 13, true)
		draw_circle(at, radius, rim, false, 3, true)

func swirl(at: Vector2, radius: float, tint: Color, time: float, warning: bool) -> void:
	var fade := 0.43 if warning else 0.72
	draw_circle(at, radius, Color(tint, 0.065), true, -1, true)
	dashes(at, radius, time * -0.41, time * -0.41 + TAU, Color(tint, fade), 36)
	for arm in 4:
		var points := PackedVector2Array()
		for i in 31:
			var f := i / 30.0
			var angle := arm * TAU / 4 + f * 3.3 - time * 1.3
			points.append(at + Vector2.from_angle(angle) * lerpf(18, radius * 0.93, f))
		draw_polyline(points, Color(tint, fade * 0.28), 7 if not warning else 3, true)
		draw_polyline(points, Color(tint, fade * 0.8), 1.5, true)
	draw_circle(at, 14, Color("#080f20"), true, -1, true)
