extends RefCounted

const Patterns = preload("res://game/patterns.gd")
const COST = {"cog": 1, "impact": 2, "ring": 3, "gate": 4}
const NAMES = {"cog": "a wandering cog", "impact": "an orbital impact", "ring": "a shockwave", "gate": "a clockwork gate"}
const ARENA := Rect2(54, 112, 1172, 550)

var live: Array[Dictionary] = []
var next := 0.5
var opening := 0
var last_collapse := 5.0
var rng := RandomNumberGenerator.new()

func spawn(kind: String, target: Vector2, seconds: float, variant := 0, boss := false) -> Dictionary:
	var h := {"kind": kind, "at": target, "age": 0.0, "warn": 1.0, "safe": 0.0, "boss": boss}
	match kind:
		"cog":
			var side := rng.randi_range(0, 3)
			var p := Vector2(rng.randf_range(84, 1196), rng.randf_range(140, 630))
			if side < 2:
				p.x = 80.0 if side == 0 else 1200.0
			else:
				p.y = 140.0 if side == 2 else 630.0
			var heading := p.direction_to(target).rotated(rng.randf_range(-0.45, 0.45))
			h.merge({"at": p, "vel": heading * rng.randf_range(110, 175), "radius": rng.randf_range(16, 23), "life": 19.0}, true)
		"impact":
			h.merge({"at": target.clamp(Vector2(125, 184), Vector2(1155, 590)), "radius": 61.0 if boss else 52.0, "life": 1.55}, true)
		"ring":
			var origin := ARENA.get_center().lerp(target, 0.34)
			h.merge({"at": origin, "gap": origin.angle_to_point(target) + rng.randf_range(-0.47, 0.47), "speed": 207.0 if boss else 180.0, "life": 4.6}, true)
			h.warn = 1.15
		"gate":
			var vertical := variant % 2 == 0
			var gap := target.y if vertical else target.x
			gap += rng.randf_range(-128, 128)
			gap = clampf(gap, 210, 565) if vertical else clampf(gap, 177, 1101)
			h.merge({"gap_width": 62.0 if boss else 68.0, "vertical": vertical, "reverse": variant % 4 >= 2, "gap": gap, "speed": 267.0 if boss else 245.0}, true)
			h.life = (ARENA.size.x if vertical else ARENA.size.y) / h.speed + 1.38
			h.warn = 1.2
		_:
			Patterns.configure(h, target, variant, ARENA)
	live.append(h)
	return h

func direct(dt: float, seconds: float, target: Vector2) -> bool:
	next -= dt
	if next > 0:
		return false
	# Teach the sweep and impact silhouettes before mixing large patterns.
	if opening < 8:
		const OPENING = ["beam", "orb", "impact", "orb", "ring", "gate", "split", "impact"]
		const BEATS = [2.55, 2.5, 2.6, 3.1, 4.1, 4.1, 2.7, 1.7]
		spawn(OPENING[opening], target, seconds, opening)
		next = BEATS[opening]
		opening += 1
		return true
	var tier := mini(8, floori(seconds / 45.0))
	next = maxf(0.56, 1.49 - tier * 0.105)
	var budget := mini(48, 11 + tier * 5 + floori(seconds / 60.0))
	var spent := 0
	var heavy := false
	for h in live:
		if h.safe <= 0:
			spent += COST.get(h.kind, Patterns.COST.get(h.kind, 1))
			heavy = heavy or h.kind in Patterns.FIELD
	var options: Array[String] = ["orb", "cog", "impact", "impact", "split"]
	if not heavy:
		options.append_array(["ring", "beam", "gate"])
		if seconds >= 39:
			options.append_array(["collapse", "collapse"])
		if seconds >= 278:
			options.append_array(["refuge", "refuge"])
	var kind := options[rng.randi_range(0, options.size() - 1)]
	if seconds >= 39 and seconds - last_collapse > 34 and not heavy:
		kind = "collapse"
	var cost: int = COST.get(kind, Patterns.COST.get(kind, 1))
	if spent + cost > budget:
		next = 0.4
		return false
	var position := target
	if kind == "impact":
		position += Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(0, 43)
	if kind == "collapse":
		last_collapse = seconds
		# Safe interior should remain navigable while the outer deck is gone.
		live = live.filter(func(h): return h.kind != "split")
	var variant := rng.randi_range(0, 3)
	spawn(kind, position, seconds, variant)
	# Side threats build up steadily while the director reserves room for one large field.
	var available := budget - spent - cost
	if tier >= 2 and available >= 2 and kind not in ["collapse", "refuge", "gravity"]:
		var group := mini(3, mini(tier / 2, available / 2))
		for i in group:
			var side := (variant + i + 1) % 4
			var extra := spawn("orb" if (tier + i) % 2 == 0 else "cog", target, seconds, side)
			extra.warn += 0.2 + i * 0.17
		available -= group * 2
	if tier >= 4 and kind == "impact" and available >= 4:
		var offset := Vector2.from_angle(rng.randf_range(0, TAU)) * 112.0
		var impact := spawn("impact", target + offset, seconds)
		impact.warn += 0.3
		impact.life += 0.3
	return true

func step(h: Dictionary, dt: float, target: Vector2, repulsion: bool) -> void:
	h.age += dt
	if h.kind not in Patterns.MOBILE or h.age < h.warn:
		return
	if h.kind == "spiral" and h.safe <= 0:
		var t: float = h.age - h.warn
		h.at = ARENA.get_center() + Vector2.from_angle(h.angle + t * 1.22) * (52 + t * 119)
		return
	var velocity: Vector2 = h.get("vel", Vector2.ZERO)
	if repulsion and h.safe <= 0 and target.distance_to(h.at) < 95:
		var outward := target.direction_to(h.at)
		velocity = (velocity + outward * 780.0 * dt).normalized() * velocity.length()
	h.at += velocity * dt
	var bounds := ARENA.grow(-float(h.radius))
	if h.at.x < bounds.position.x or h.at.x > bounds.end.x:
		velocity.x = -velocity.x
	if h.at.y < bounds.position.y or h.at.y > bounds.end.y:
		velocity.y = -velocity.y
	h.vel = velocity
	h.at = h.at.clamp(bounds.position, bounds.end)

static func gate_axis(h: Dictionary) -> float:
	var low := ARENA.position.x if h.vertical else ARENA.position.y
	var high := ARENA.end.x if h.vertical else ARENA.end.y
	var travel: float = maxf(0, h.age - h.warn) * h.speed
	return high - travel if h.reverse else low + travel

static func hits(h: Dictionary, target: Vector2, radius: float) -> bool:
	if h.age < h.warn or h.age >= h.life or h.safe > 0:
		return false
	match h.kind:
		"cog", "impact", "orb", "split", "spiral":
			return target.distance_to(h.at) < h.radius + radius - 3
		"ring":
			var distance: float = h.at.distance_to(target)
			var front: float = (h.age - h.warn) * h.speed
			var offset := absf(angle_difference(h.gap, h.at.angle_to_point(target)))
			return absf(front - distance) < radius + 6 and offset > 0.53
		"gate":
			var axis := target.x if h.vertical else target.y
			var cross := target.y if h.vertical else target.x
			return absf(axis - gate_axis(h)) < radius + 9 and absf(cross - h.gap) > h.gap_width - radius * 0.6
	return Patterns.hits(h, target, radius)

func split_expired() -> bool:
	var fractured := false
	for h in live.duplicate():
		if h.kind != "split" or h.safe > 0 or h.age < h.life:
			continue
		fractured = true
		var heading: float = h.vel.angle()
		for offset in [-0.82, 0.0, 0.82]:
			var direction := Vector2.from_angle(heading + offset)
			live.append({"kind": "orb", "at": (h.at + direction * 23).clamp(ARENA.position + Vector2.ONE * 20, ARENA.end - Vector2.ONE * 20), "radius": 16.0, "vel": direction * 221, "age": 0.0, "warn": 0.85, "life": 6.2, "safe": 0.0, "boss": h.boss})
	return fractured
