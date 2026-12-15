extends Node2D

const Illustration = preload("res://game/illustration.gd")
const CRATER = preload("res://art/impact_crater.png")
const PROPS = preload("res://art/observatory_props.png")
const WALK = preload("res://art/zero_walk.png")
const Patterns = preload("res://game/patterns.gd")
const Hazards = preload("res://game/hazards.gd")
const ARENA = Hazards.ARENA
const BACK = preload("res://art/observatory.png")
const DEEP = preload("res://art/deep_observatory.png")
const KING = preload("res://art/king.png")
const ZERO = preload("res://art/zero.png")
const WARDEN = preload("res://art/warden.png")
const INK = Color("#111926")
const IVORY = Color("#f8f0df")
const COPPER = Color("#ffae68")
const HOT = Color("#f46e53")
const CYAN = Color("#77f4df")
const VIOLET = Color("#cab0ff")

var run: Node
var sparks: Array[Dictionary] = []
var ripples: Array[Dictionary] = []
var floor_lights: Array[Dictionary] = []
var tags: Array[Dictionary] = []
var ghosts: Array[Dictionary] = []
var visual_rng := RandomNumberGenerator.new()
var visual_time := 0.0
var ghost_wait := 0.0
var props: Array[AtlasTexture]
var walk_frames: Array[AtlasTexture]
var step_phase := 0.0
var side := 1.0
var ambient_rng := RandomNumberGenerator.new()
var beam_glow := GradientTexture2D.new()
var impact_falloff := GradientTexture2D.new()
var orb_glass: GradientTexture2D
var reflected_glass: GradientTexture2D
var motes: Array[Vector3] = []

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	props = Illustration.regions(PROPS, 4, 2)
	walk_frames = Illustration.regions(WALK, 3, 2)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.22, 0.33, 0.405, 0.468, 0.5, 0.532, 0.595, 0.67, 0.78, 1.0])
	gradient.colors = PackedColorArray([Color("#ee335c00"), Color("#fc33631d"), Color("#ff517978"), Color("#ff537bdf"), Color("#ffaa8fff"), Color("#fff5d9"), Color("#ffaa8fff"), Color("#ff537bdf"), Color("#ff517978"), Color("#fc33631d"), Color("#ee335c00")])
	beam_glow.gradient = gradient
	beam_glow.fill_from = Vector2(0, 0)
	beam_glow.fill_to = Vector2(0, 1)
	beam_glow.width = 4
	beam_glow.height = 128
	var falloff := Gradient.new()
	falloff.offsets = PackedFloat32Array([0.0, 0.41, 0.72, 1.0])
	falloff.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.65), Color(1, 1, 1, 0.20), Color(1, 1, 1, 0)])
	impact_falloff.gradient = falloff
	impact_falloff.fill = GradientTexture2D.FILL_RADIAL
	impact_falloff.fill_from = Vector2(0.5, 0.5)
	impact_falloff.fill_to = Vector2(1.0, 0.5)
	impact_falloff.width = 128
	impact_falloff.height = 128
	orb_glass = glass(Color("#f9b68b"), Color("#c54c43"), Color("#501f30"))
	reflected_glass = glass(Color("#b3f3df"), Color("#3b9e93"), Color("#163f53"))
	ambient_rng.seed = 1377
	for i in 52:
		motes.append(Vector3(ambient_rng.randf_range(0, 1280), ambient_rng.randf_range(0, 550), ambient_rng.randf_range(0, TAU)))

func glass(highlight: Color, midtone: Color, edge: Color) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.27, 0.68, 1.0])
	gradient.colors = PackedColorArray([highlight, midtone, edge, edge.darkened(0.46)])
	var result := GradientTexture2D.new()
	result.gradient = gradient
	result.fill = GradientTexture2D.FILL_RADIAL
	result.fill_from = Vector2(0.37, 0.27)
	result.fill_to = Vector2(0.95, 0.90)
	result.width = 72
	result.height = 72
	return result

func reset() -> void:
	sparks.clear()
	ripples.clear()
	floor_lights.clear()
	tags.clear()
	ghosts.clear()
	ghost_wait = 0.0
	step_phase = 0.0
	side = 1.0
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
	if absf(player.facing.x) > 0.18:
		side = signf(player.facing.x)
	if not player.dash_active:
		step_phase = fposmod(step_phase + player.velocity.length() * dt / 17.0, walk_frames.size())
	ghost_wait -= dt
	if player.velocity.length() > 30.0 and ghost_wait <= 0:
		var dash: bool = player.dash_active
		ghost_wait = 0.022 if dash else 0.046
		ghosts.append({"at": player.pos, "facing": player.facing, "life": 0.23 if dash else 0.18, "dash": dash})

func advance_effects(dt: float) -> void:
	for effect_list in [sparks, ripples, tags, ghosts, floor_lights]:
		for item in effect_list:
			item.life -= dt
	# Purge effects in-place so all lists remain bounded during endless play.
	sparks = sparks.filter(func(item): return item.life > 0)
	ripples = ripples.filter(func(item): return item.life > 0)
	floor_lights = floor_lights.filter(func(item): return item.life > 0)
	tags = tags.filter(func(item): return item.life > 0)
	ghosts = ghosts.filter(func(item): return item.life > 0)
	for spark in sparks:
		spark.at += spark.vel * dt
		spark.vel *= pow(0.11, dt)

func burst(at: Vector2, color: Color, radius: float, count: int) -> void:
	ripples.append({"at": at, "color": color, "radius": radius, "life": 0.46})
	var amount := mini(count, 46)
	if run.profile.low_effects:
		amount = mini(amount, 8)
	for index in amount:
		var direction := Vector2.from_angle(TAU * index / amount + visual_rng.randf_range(-0.14, 0.14))
		sparks.append({"at": at, "vel": direction * visual_rng.randf_range(45, 288), "color": color, "life": visual_rng.randf_range(0.22, 0.58)})

func impact_light(at: Vector2, tint: Color, radius: float) -> void:
	if floor_lights.size() >= 8:
		floor_lights.pop_front()
	floor_lights.append({"at": at, "tint": tint, "radius": radius, "life": 0.72})

func illuminated_floor() -> void:
	for light in floor_lights:
		var progress: float = 1.0 - light.life / 0.72
		var extent: Vector2 = Vector2.ONE * light.radius * lerpf(0.73, 2.0, progress)
		var intensity := 0.20 * (1.0 - progress) * (0.55 if run.profile.low_effects else 1.0)
		draw_texture_rect(impact_falloff, Rect2(light.at - extent * 0.5, extent), false, Color(light.tint, intensity))
		if not run.profile.low_effects:
			for i in 3:
				var angle := i * TAU / 3 + progress * 0.48
				draw_arc(light.at, extent.x * 0.32, angle, angle + 0.59, 25, Color(light.tint, intensity * 2.0), 1.8, true)

func tag(title: String, at: Vector2, color: Color) -> void:
	tags.append({"title": title, "at": at, "color": color, "life": 1.05})

func _draw() -> void:
	if run.mode == "menu":
		return
	draw_texture_rect(BACK, Rect2(0, 0, 1280, 720), false)
	var descent := descent_amount()
	if descent > 0.0:
		draw_texture_rect(DEEP, Rect2(0, 0, 1280, 720), false, Color(1.0, 1.0, 1.0, descent))
	atmosphere()
	illuminated_floor()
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
			var across: Vector2 = ghost.facing.orthogonal()
			for i in [-1, 1]:
				var start: Vector2 = at - ghost.facing * 29 + across * (i * 10)
				draw_line(start, at + across * (i * 5), Color(tint, tint.a * 0.45), 3.5, true)
				draw_circle(start, 2.1, tint, true, -1, true)
			draw_line(at - ghost.facing * 37, at + ghost.facing * 2, tint, 2.1, true)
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

func descent_amount() -> float:
	return smoothstep(165.0, 182.0, run.seconds) * 0.91

func draw_king() -> void:
	var at := Vector2(640, 380)
	var entry: float = smoothstep(0.0, 2.3, run.king.elapsed)
	var phase_mix := smoothstep(0.0, 1.0, fmod(run.king.elapsed, 13.0))
	var phase_color := [COPPER, Color("#f99255"), Color("#f9bf79")][run.king.phase()] as Color
	var windup := 1.0 - smoothstep(0.0, 0.63, maxf(0.0, run.king.next - run.king.elapsed))
	var wing := lerpf(58, 184, entry) + 16.0 * windup
	var lens := Vector2(427, 307)
	draw_texture_rect(impact_falloff, Rect2(at - lens * 0.5, lens), false, Color(phase_color, 0.14 + windup * 0.09))
	for side in [-1, 1]:
		var angle: float = run.king.elapsed * (0.28 if side == 1 else -0.46)
		var offset := Vector2(side * wing, 0)
		var gear_at := at + offset.rotated(sin(run.king.elapsed * 0.7) * 0.19)
		orrery(gear_at, 41 + run.king.phase() * 8 * phase_mix, angle, Color(phase_color, 0.49 + windup * 0.14))
		draw_line(at + offset.normalized() * 78, gear_at, Color("#151922ce"), 17, true)
		draw_line(at + offset.normalized() * 78, gear_at, Color(phase_color, 0.57), 2.2, true)
		cog(gear_at, 31.0, angle * 3.1, phase_color)
	for hand in [Vector2(0, -124).rotated(run.king.elapsed * 0.57), Vector2(0, -95).rotated(run.king.elapsed * -0.26)]:
		draw_line(at, at + hand, Color(phase_color, 0.38), 3, true)
		draw_circle(at + hand, 4, Color(phase_color, 0.60), true, -1, true)
	var alpha := lerpf(0.98, 0.67, entry)
	orrery(at, 110 + run.king.phase() * 9, run.king.elapsed * 0.36, Color(COPPER, 0.56))
	var size := lerpf(330, 243, entry) + windup * 6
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
				painted_hazard(h, radius, tint)
		"impact":
			var radius: float = h.radius
			if warning:
				draw_circle(at, radius, Color(tint, 0.10), true, -1, true)
				dashes(at, radius, 0, TAU, tint, 14)
				draw_arc(at, radius * 0.63, -PI / 2, -PI / 2 + TAU * phase, 35, tint, 2, true)
				draw_line(at - Vector2(8, 8), at + Vector2(8, 8), tint, 2, true)
				draw_line(at + Vector2(-8, 8), at + Vector2(8, -8), tint, 2, true)
				var fall := smoothstep(0.56, 1.0, phase)
				if fall > 0:
					var meteor := at + Vector2(-82, -151) * (1.0 - fall)
					draw_line(meteor + Vector2(-29, -54), meteor, Color(tint, fall * 0.34), 14 * fall, true)
					draw_line(meteor + Vector2(-16, -31), meteor, Color(IVORY, fall * 0.82), 3 * fall, true)
					var size := 10.0 + fall * 18.0
					draw_texture_rect(props[2], Illustration.fit(props[2], meteor, Vector2.ONE * size), false, Color(1, 0.86, 0.77, fall))
			else:
				draw_impact(at, radius, h.age - h.warn, h.life - h.age)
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
				draw_laser_ring(at, radius, a, b, h.age)
		"gate":
			var axis := Hazards.gate_axis(h)
			var gap: float = h.gap
			var low := ARENA.position.y if h.vertical else ARENA.position.x
			var high := ARENA.end.y if h.vertical else ARENA.end.x
			gate_segment(axis, low, gap - h.gap_width, h.vertical, tint, warning, true)
			gate_segment(axis, gap + h.gap_width, high, h.vertical, tint, warning, false)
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
			if warning:
				dashes(at, h.radius, 0, TAU, Color("#aab6e5a5"), 30)
				draw_arc(at, 29, -PI * 0.5, -PI * 0.5 + TAU * phase, 35, COPPER, 2.0, true)
			else:
				gravity_bloom(at, h.radius, h.age - h.warn, h.life - h.age)

func draw_impact(at: Vector2, radius: float, elapsed: float, remaining: float) -> void:
	var fade := smoothstep(0.0, 0.18, remaining)
	var heat_left := 1.0 - smoothstep(0.0, 0.56, elapsed)
	var angle := sin(at.x * 0.061 + at.y * 0.078) * PI
	var scorch := Vector2(2.75, 2.27) * radius
	draw_set_transform(at, angle)
	draw_texture_rect(impact_falloff, Rect2(-scorch * 0.5, scorch), false, Color(0.024, 0.039, 0.043, (0.25 + fade * 0.42)))
	var size := Vector2.ONE * radius * 1.94
	draw_texture_rect(CRATER, Illustration.fit(CRATER, Vector2.ZERO, size), false, Color(0.68, 0.73, 0.73, 0.28 * fade))
	draw_set_transform(Vector2.ZERO)
	for i in 7:
		var heading := angle + i * TAU / 7 + sin(i * 6.32 + angle) * 0.32
		var axis := Vector2.from_angle(heading)
		var across := axis.orthogonal()
		var length := radius * (0.54 + 0.45 * absf(sin(i * 5.21 + angle)))
		var bend := sin(i * 2.52 + angle) * 13
		var crack := PackedVector2Array([at + axis * (0.04 * radius), at + axis * (length * 0.31) + across * bend * 0.31, at + axis * (length * 0.61) - across * bend * 0.37, at + axis * (length * 0.81) + across * bend * 0.09, at + axis * length])
		for j in crack.size() - 1:
			var weight := 1.0 - j * 0.21
			draw_line(crack[j], crack[j + 1], Color(0.02, 0.035, 0.04, fade * weight * 0.83), 2.6 * weight, true)
			draw_line(crack[j] + Vector2(0, 1.3), crack[j + 1] + Vector2(0, 1.3), Color(0.44, 0.55, 0.51, fade * weight * 0.28), 1.05, true)
			if heat_left > 0:
				draw_line(crack[j], crack[j + 1], Color(1, 0.47, 0.16, heat_left * weight * 0.65), 1.0, true)
		var tile := PackedVector2Array([crack[1], crack[2], crack[2] + across * (5 + i % 3), crack[1] + across * 8])
		var uv := PackedVector2Array()
		for point in tile:
			uv.append(point / Vector2(1280, 720))
		var lifted := PackedVector2Array()
		for point in tile:
			lifted.append(point + axis * (2.5 + heat_left * 2) + Vector2(0, -1.5))
		draw_polygon(lifted, PackedColorArray([Color(0.81, 0.92, 0.95, fade * 0.74)]), uv, BACK)
		draw_line(lifted[1], lifted[2], Color(0.015, 0.03, 0.03, fade * 0.6), 1.2, true)
	var fire_size := Vector2.ONE * radius * (0.66 + 0.33 * (1.0 - heat_left))
	draw_texture_rect(impact_falloff, Rect2(at - fire_size * 0.5, fire_size), false, Color(1.0, 0.43, 0.17, heat_left * 0.51))
	for i in 14:
		var progress := clampf(elapsed * (1.7 + float(i % 4) * 0.27), 0.0, 1.0)
		var direction := Vector2.from_angle(i * 2.39996)
		var travel := lerpf(0.10, 0.94, progress)
		var ember := at + direction * radius * travel
		var heat := (1.0 - progress) * 0.85
		if heat > 0.025:
			draw_line(ember - direction * (2.0 + heat * 8), ember, Color(1, 0.45 + heat * 0.34, 0.21, heat), 1.1 + heat * 1.15, true)

func gate_segment(axis: float, low: float, high: float, vertical: bool, tint: Color, warning: bool, gap_at_end: bool) -> void:
	var start := Vector2(axis, low) if vertical else Vector2(low, axis)
	var end := Vector2(axis, high) if vertical else Vector2(high, axis)
	var total := start.distance_to(end)
	if total <= 1.0:
		return
	if warning:
		draw_line(start, end, Color(tint, 0.13), 18, true)
		draw_dashed_line(start, end, tint, 2, 12, true, true)
		return
	var count := maxi(1, ceili(total / 93))
	var length := total / count
	draw_set_transform(start, start.angle_to_point(end))
	draw_line(Vector2(1, 4), Vector2(total, 4), Color("#090e16aa"), 23, true)
	draw_texture_rect(beam_glow, Rect2(0, -21, total, 42), false, Color(1.0, 0.59, 0.34, 0.29))
	for i in count:
		var patina := lerpf(0.78, 0.94, 0.5 + 0.5 * sin(i * 2.38))
		draw_texture_rect(props[4], Rect2(i * length, -10, length, 20), false, Color(patina, patina * 0.97, patina * 0.92))
		var join := (i + 1) * length
		if i + 1 < count:
			draw_line(Vector2(join, -8), Vector2(join, 8), Color("#171717"), 1.5, true)
	draw_line(Vector2(2, -5), Vector2(total - 2, -5), Color("#ffc68aab"), 1.4, true)
	draw_line(Vector2(2, 5), Vector2(total - 2, 5), Color("#b76539"), 1.3, true)
	var tip := Vector2(total if gap_at_end else 0, 0)
	draw_line(tip + Vector2(0, -8), tip + Vector2(0, 8), Color("#e8c695"), 3.0, true)
	draw_circle(tip, 2.0, Color("#8de4cd"), true, -1, true)
	draw_set_transform(Vector2.ZERO)

func dashes(at: Vector2, radius: float, start: float, finish: float, tint: Color, count: int) -> void:
	var angle := (finish - start) / count
	for i in count:
		draw_arc(at, radius, start + i * angle, start + (i + 0.58) * angle, 6, tint, 2.5, true)

func cog(at: Vector2, radius: float, rotation: float, tint: Color, fractured := false) -> void:
	var metal := Color("#a47b54").lerp(tint, 0.26)
	var edge := Color("#dbb78b").lerp(tint, 0.20)
	var teeth := 10 if fractured else 8
	draw_set_transform(at, rotation)
	var rim := PackedVector2Array()
	for i in teeth * 4:
		var reach := radius if i % 4 in [1, 2] else radius * 0.82
		rim.append(Vector2.from_angle(TAU * i / (teeth * 4)) * reach)
	draw_colored_polygon(rim, metal)
	rim.append(rim[0])
	draw_polyline(rim, edge, 1.15, true)
	draw_circle(Vector2.ZERO, radius * 0.64, Color("#222b30"), true, -1, true)
	draw_arc(Vector2.ZERO, radius * 0.70, 0, TAU, 40, Color("#544538"), 1.6, true)
	for i in (5 if fractured else 3):
		var d := Vector2.from_angle(i * TAU / (5.0 if fractured else 3.0))
		draw_line(d * radius * 0.2, d * radius * 0.65, metal, radius * 0.14, true)
		draw_circle(d * radius * 0.73, maxf(0.8, radius * 0.047), edge, true, -1, true)
	draw_circle(Vector2.ZERO, radius * 0.27, Color("#442b2c"), true, -1, true)
	draw_circle(Vector2.ZERO, radius * 0.16, tint, true, -1, true)
	if fractured:
		var crack := PackedVector2Array([Vector2(0.47, -0.43), Vector2(0.63, -0.32), Vector2(0.58, -0.18), Vector2(0.83, -0.09)])
		for i in crack.size():
			crack[i] *= radius
		draw_polyline(crack, Color("#f3a16b"), 1.5, true)
	draw_set_transform(Vector2.ZERO)

func spiral_rotor(at: Vector2, radius: float, rotation: float, tint: Color) -> void:
	draw_set_transform(at, rotation)
	for i in 3:
		var direction := Vector2.from_angle(i * TAU / 3)
		var flank := direction.orthogonal()
		var blade := PackedVector2Array([direction * radius * 0.98, direction * radius * 0.60 + flank * radius * 0.27, flank * radius * 0.32, -flank * radius * 0.22])
		draw_colored_polygon(blade, Color("#88664b"))
		draw_line(blade[0], blade[1], Color("#dbb78b"), 1.1, true)
	draw_circle(Vector2.ZERO, radius * 0.36, Color("#33292c"), true, -1, true)
	draw_circle(Vector2.ZERO, radius * 0.2, tint, true, -1, true)
	draw_set_transform(Vector2.ZERO)

func character(at: Vector2) -> void:
	var player = run.player
	var pace := minf(1.0, player.velocity.length() / 227.0)
	var stride := cos(step_phase * TAU / 3.0) * pace
	var bob := sin(visual_time * 4.2) * (1 - pace) - absf(stride) * 1.6
	var tilt := clampf(player.velocity.x / 2270.0, -0.19, 0.19) + stride * 0.04
	var scale_factor := Vector2(1.10, 0.91) if player.dash_active else Vector2(1.0 + absf(stride) * 0.035, 1.0 - absf(stride) * 0.04)
	draw_texture_rect(impact_falloff, Rect2(at + Vector2(-23, -3), Vector2(46, 28)), false, Color("#030810d8"))
	draw_texture_rect(impact_falloff, Rect2(at + Vector2(-10, 9), Vector2(20, 10)), false, Color("#020811bc"))
	if player.grace > 0 or player.dash_active:
		for i in 4:
			var a := visual_time * 1.65 + i * TAU / 4
			draw_arc(at, 26, a, a + 0.62, 15, Color(CYAN, 0.17), 5, true)
			draw_arc(at, 26, a, a + 0.62, 15, Color(CYAN, 0.87), 1.5, true)
	var moving: bool = player.velocity.length() > 32.0
	var frame: Texture2D = ZERO
	var height := 57.0
	var anchor := 0.66
	if moving:
		frame = walk_frames[0 if player.dash_active else floori(step_phase)]
		height = 51.0
		anchor = 0.69
	var extent := frame.get_size() * (height / frame.get_height())
	draw_set_transform(at + Vector2(0, bob), tilt, scale_factor * Vector2(side, 1))
	draw_texture_rect(frame, Rect2(Vector2(-extent.x * 0.5, -extent.y * anchor), extent), false)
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
		draw_polyline(zigzag, Color(connection.get("color", VIOLET), opacity * 0.70), 6, true)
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
		var size := 24.0 if rules.ready("guardian") else 17.0
		draw_circle(rules.guardian_pos, size * 0.55, Color(CYAN, 0.17), true, -1, true)
		draw_set_transform(rules.guardian_pos, visual_time * -2)
		draw_texture_rect(props[7], Illustration.fit(props[7], Vector2.ZERO, Vector2.ONE * size), false)
		draw_set_transform(Vector2.ZERO)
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
	elif run.seconds >= 165:
		tint = Color("#9078ba")
	draw_rect(ARENA, Color(tint, 0.07))
	for i in 4:
		var radius := 115.0 + i * 49.0
		draw_arc(origin, radius, 0, TAU, 78, Color(tint, 0.105), 1, true)
		for j in 3:
			var start: float = visual_time * (0.11 + i * 0.023) * (-1 if i % 2 == 0 else 1) + j * TAU / 3 + i
			draw_arc(origin, radius, start, start + 0.49, 21, Color(tint, 0.29), 2, true)
	for at in [Vector2(40,151), Vector2(1239,151), Vector2(40,583), Vector2(1239,583)]:
		var pulse := 0.25 + 0.13 * sin(visual_time * 2.1 + at.x)
		draw_circle(at, 23, Color(tint, pulse * 0.31), true, -1, true)
		draw_set_transform(at, visual_time * 0.43)
		draw_texture_rect(props[7], Illustration.fit(props[7], Vector2.ZERO, Vector2(25, 25)), false, Color(1, 1, 1, 0.59))
		draw_set_transform(Vector2.ZERO)
		orrery(at, 22, visual_time * 0.42, Color(tint, pulse * 1.6))
	if run.profile.low_effects:
		return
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

func draw_orb(at: Vector2, radius: float, age: float, reflected: bool) -> void:
	var lens := reflected_glass if reflected else orb_glass
	var warm := Color("#7fc4b5") if reflected else Color("#c18b5b")
	var shadow := Vector2(radius * 2.05, radius * 1.3)
	draw_texture_rect(impact_falloff, Rect2(at + Vector2(3, radius * 0.37) - shadow * 0.5, shadow), false, Color("#070b13a5"))
	draw_circle(at, radius, Color("#241b21"), true, -1, true)
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 50:
		var d := Vector2.from_angle(i * TAU / 50)
		points.append(at + d * (radius - 2.0))
		uvs.append(Vector2(0.5, 0.5) + d * 0.5)
	draw_polygon(points, PackedColorArray([Color.WHITE]), uvs, lens)
	draw_arc(at, radius - 1.1, 0, TAU, 48, Color(warm, 0.8), 1.65, true)
	# A rotating bronze seam leaves the rounded glass and fixed studio highlight legible.
	draw_set_transform(at, age * 2.0)
	var band_height := radius * 0.21
	var band := PackedVector2Array([Vector2(-radius + 1, -band_height * 0.55), Vector2(-radius * 0.48, -band_height), Vector2(radius * 0.48, -band_height), Vector2(radius - 1, -band_height * 0.55), Vector2(radius - 1, band_height * 0.55), Vector2(radius * 0.48, band_height), Vector2(-radius * 0.48, band_height), Vector2(-radius + 1, band_height * 0.55)])
	draw_colored_polygon(band, Color("#392a29") if not reflected else Color("#233b39"))
	draw_line(band[1], band[2], warm, 1.25, true)
	draw_line(band[5], band[6], Color(warm, 0.48), 1.0, true)
	for side in [-1, 1]:
		draw_circle(Vector2(radius * side * 0.64, 0), maxf(1.2, radius * 0.077), warm, true, -1, true)
	draw_set_transform(Vector2.ZERO)
	draw_arc(at - Vector2(1, 1), radius * 0.75, 3.65, 4.55, 14, Color(1, 0.91, 0.80, 0.56), 1.4, true)

func painted_hazard(h: Dictionary, radius: float, tint: Color) -> void:
	var at: Vector2 = h.at
	if h.kind == "orb":
		draw_orb(at, radius, h.age, h.safe > 0)
		return
	var shadow := Vector2(radius * 2.2, radius * 1.24)
	draw_texture_rect(impact_falloff, Rect2(at + Vector2(1, radius * 0.32) - shadow / 2, shadow), false, Color("#040a12b2"))
	if h.kind == "spiral":
		spiral_rotor(at, radius, h.age * 5.0, tint)
	else:
		cog(at, radius, h.age * 2.3, tint, h.kind == "split")
	if h.kind == "split" and h.safe <= 0 and h.life - h.age < 0.82:
		var pulse: float = 0.45 + 0.3 * sin(visual_time * 22)
		dashes(at, radius + 5, 0, TAU, Color(IVORY, pulse), 8)

func draw_laser_ring(at: Vector2, radius: float, start: float, finish: float, age: float) -> void:
	var outer := radius + 28.0
	var inner := maxf(0.4, radius - 28.0)
	const SEGMENTS := 120
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in SEGMENTS + 1:
		var fraction := float(i) / SEGMENTS
		var direction := Vector2.from_angle(lerpf(start, finish, fraction))
		vertices.append(at + direction * outer)
		vertices.append(at + direction * inner)
		uvs.append(Vector2(fraction, 0))
		uvs.append(Vector2(fraction, 1))
		if i < SEGMENTS:
			var vertex := i * 2
			indices.append_array(PackedInt32Array([vertex, vertex + 1, vertex + 2, vertex + 2, vertex + 1, vertex + 3]))
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, vertices, PackedColorArray([Color.WHITE]), uvs, PackedInt32Array(), PackedFloat32Array(), beam_glow.get_rid())
	for i in clampi(ceili(radius * (finish - start) / 49.0), 2, 48):
		var angle := start + fposmod(age * 280.0 + i * 49.0, radius * (finish - start)) / radius
		var trail_angle := maxf(start, angle - 13.0 / radius)
		var jitter := sin(angle * 9 + age * 22) * 4.0
		var spark_radius := maxf(1, radius + jitter)
		var spark := at + Vector2.from_angle(angle) * spark_radius
		var tail := at + Vector2.from_angle(trail_angle) * (spark_radius + 1)
		draw_line(tail, spark, Color("#fff3d4a0"), 1.4, true)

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
		draw_set_transform(h.at, heading.angle())
		draw_texture_rect(beam_glow, Rect2(-edge, -28, edge * 2, 56), false)
		var interval := 45.0
		for i in ceili(edge / interval):
			var track: float = fposmod(h.age * 570.0 + i * interval, edge)
			for side in [-1, 1]:
				var x: float = side * track
				var offset := sin(track * 0.07 + h.age * 19.0) * 5.0
				var tail := Vector2(clampf(x - side * 16, -edge, edge), offset + 2)
				draw_line(tail, Vector2(x, offset), Color("#fff3d4a0"), 1.4, true)
		draw_set_transform(Vector2.ZERO)
	laser_emitter(h.at, heading, h.age, phase, warning)

func laser_emitter(at: Vector2, heading: Vector2, age: float, phase: float, warning: bool) -> void:
	var accent := Color("#eeb376") if warning else Color("#f9684f")
	draw_texture_rect(impact_falloff, Rect2(at - Vector2(39, 32), Vector2(78, 68)), false, Color("#050d15d0"))
	draw_circle(at, 29, Color("#172328"), true, -1, true)
	draw_circle(at, 28, Color("#73614e"), false, 1.6, true)
	draw_circle(at, 23.5, Color("#29383b"), false, 2.0, true)
	for i in 4:
		var bolt := at + Vector2.from_angle(PI * 0.25 + i * PI * 0.5) * 25.0
		draw_circle(bolt, 2.0, Color("#a08a69"), true, -1, true)
		draw_line(bolt - Vector2(1, 0.5), bolt + Vector2(1, 0.5), Color("#253034"), 1, true)
	var rotation := heading.angle()
	draw_set_transform(at, rotation)
	for side in [-1, 1]:
		var mouth := PackedVector2Array([Vector2(11 * side, -7), Vector2(22 * side, -7), Vector2(25 * side, -4), Vector2(25 * side, 4), Vector2(22 * side, 7), Vector2(11 * side, 7)])
		draw_colored_polygon(mouth, Color("#70543e"))
		draw_line(Vector2(12 * side, -6), Vector2(22 * side, -6), Color("#bea38a"), 1.4, true)
		draw_line(Vector2(23 * side, -3), Vector2(23 * side, 3), accent, 2.2, true)
	draw_circle(Vector2.ZERO, 15.0, Color("#202327"), true, -1, true)
	draw_circle(Vector2.ZERO, 13.0, Color("#a07a59"), false, 1.8, true)
	var power := phase if warning else 0.87 + sin(age * 8) * 0.10
	draw_circle(Vector2.ZERO, 8.6, Color("#382027"), true, -1, true)
	draw_texture_rect(impact_falloff, Rect2(-10, -10, 20, 20), false, Color(accent, 0.74 * power))
	draw_line(Vector2(-4.5, 0), Vector2(4.5, 0), Color(accent, power), 1.5, true)
	draw_set_transform(Vector2.ZERO)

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
		var outer := Color(shade, shade.a * (0.84 + 0.15 * sin(i * TAU / 96.0 * 3 + h.age * 0.7)))
		var near := Color(shade.lightened(0.20), shade.a * 0.43)
		draw_polygon(PackedVector2Array([a, donut[i], donut[j], b]), PackedColorArray([near, outer, outer, near]))
		if i % 4 == 0:
			var progress := fposmod(i * 0.618 + h.age * 0.20, 1.0)
			var p := a.lerp(donut[i], progress)
			var q := a.lerp(donut[i], minf(1, progress + 0.13))
			draw_line(p, q, Color(rim, sin(PI * progress) * 0.24), 1, true)
	if warning:
		dashes(at, radius, 0, TAU, rim, 43)
	else:
		draw_circle(at, radius, Color(rim, 0.28), false, 13, true)
		draw_circle(at, radius, rim, false, 3, true)

func gravity_bloom(at: Vector2, radius: float, age: float, remaining: float) -> void:
	var strength := smoothstep(0.0, 0.28, age) * smoothstep(0.0, 0.55, remaining)
	warp_gravity_floor(at, radius, age, strength)
	var shadow := Vector2.ONE * radius * 1.9
	draw_texture_rect(impact_falloff, Rect2(at - shadow / 2, shadow), false, Color(0.05, 0.04, 0.09, 0.59 * strength))
	draw_texture_rect(impact_falloff, Rect2(at - Vector2(59, 59), Vector2(118, 118)), false, Color(0.29, 0.20, 0.43, 0.58 * strength))
	var strands: int = 22 if run.profile.low_effects else 57
	for i in strands:
		var seed := fposmod(i * 0.618034, 1)
		var travel := fposmod(seed + age * (0.36 + fposmod(i * 0.17, 0.24)), 1.0)
		var angle := i * 2.39996 + age * 0.34 + travel * (2.8 + seed * 1.1)
		var orbit := lerpf(radius * (0.61 + 0.37 * seed), 23.0, travel)
		var fade := sin(PI * travel) * strength
		var head := at + Vector2.from_angle(angle) * orbit
		var tail := at + Vector2.from_angle(angle - (0.04 + travel * 0.14)) * (orbit + 3 + travel * 9)
		var tint := Color("#bb94df") if i % 3 != 0 else Color("#ecc6a6")
		draw_line(tail, head, Color(tint, fade * (0.16 + seed * 0.43)), 0.75 + 0.85 * seed, true)
	for i in 3:
		var offset := age * (0.38 + 0.17 * i) + i * 1.64
		draw_arc(at, 26 + i * 4, offset, offset + 0.8 + i * 0.24, 22, Color("#e0aac1", strength * (0.77 - i * 0.17)), 2.2 - i * 0.37, true)
	draw_circle(at, 22, Color("#0a0814"), true, -1, true)

func warp_gravity_floor(at: Vector2, radius: float, age: float, strength: float) -> void:
	const GRID := 12
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var colors := PackedColorArray()
	for row in GRID + 1:
		for column in GRID + 1:
			var local := (Vector2(column, row) * (2.0 / GRID) - Vector2.ONE) * radius
			var point := at + local
			var distance := local.length() / radius
			var falloff := 1.0 - smoothstep(0.12, 1.0, distance)
			var twisted := local.rotated(strength * falloff * (0.96 + 0.18 * sin(age * 2.2 + distance * 13)))
			vertices.append(point)
			uvs.append((at + twisted) / Vector2(1280, 720))
			colors.append(Color(0.75, 0.69, 0.86, falloff * strength * 0.91))
			if row < GRID and column < GRID:
				var corner := row * (GRID + 1) + column
				indices.append_array(PackedInt32Array([corner, corner + 1, corner + GRID + 1, corner + 1, corner + GRID + 2, corner + GRID + 1]))
	var backdrop := DEEP if descent_amount() > 0.52 else BACK
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, vertices, colors, uvs, PackedInt32Array(), PackedFloat32Array(), backdrop.get_rid())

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
