extends RefCounted

const COST = {"cog": 1, "impact": 2, "ring": 3, "gate": 4}
const NAMES = {"cog": "a wandering cog", "impact": "an orbital impact", "ring": "a shockwave", "gate": "a clockwork gate"}
const ARENA := Rect2(54, 112, 1172, 550)

var live: Array[Dictionary] = []
var next := 0.5
var opening := 0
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
			h.merge({"vertical": vertical, "reverse": variant % 4 >= 2, "gap": gap, "speed": 267.0 if boss else 245.0}, true)
			h.life = (ARENA.size.x if vertical else ARENA.size.y) / h.speed + 1.38
			h.warn = 1.2
	live.append(h)
	return h

func direct(dt: float, seconds: float, target: Vector2) -> bool:
	next -= dt
	if next > 0:
		return false
	next = maxf(1.22, 2.15 - seconds / 250)
	# Stage each warning language before the director starts mixing them.
	if opening < 6:
		const OPENING = ["cog", "cog", "impact", "cog", "ring", "gate"]
		const BEATS = [2.1, 2.8, 2.5, 3.3, 4.4, 3.0]
		spawn(OPENING[opening], target, seconds, rng.randi_range(0, 3))
		next = BEATS[opening]
		opening += 1
		return true
	var budget := mini(19, 4 + floori(seconds / 14))
	var spent := 0
	var heavy := false
	for h in live:
		if h.safe <= 0:
			spent += COST[h.kind]
			heavy = heavy or h.kind in ["ring", "gate"]
	var options: Array[String] = ["cog", "cog"]
	options.append_array(["impact", "impact"])
	if not heavy:
		options.append_array(["ring", "gate"])
	var kind := options[rng.randi_range(0, options.size() - 1)]
	if spent + COST[kind] > budget:
		return false
	var position := target
	if kind == "impact" and seconds > 20:
		position += Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(0, 86)
	spawn(kind, position, seconds, rng.randi_range(0, 3))
	return true

func step(h: Dictionary, dt: float, target: Vector2, repulsion: bool) -> void:
	h.age += dt
	if h.kind != "cog" or h.age < h.warn:
		return
	var velocity: Vector2 = h.vel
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
		"cog", "impact":
			return target.distance_to(h.at) < h.radius + radius - 3
		"ring":
			var distance: float = h.at.distance_to(target)
			var front: float = (h.age - h.warn) * h.speed
			var offset := absf(angle_difference(h.gap, h.at.angle_to_point(target)))
			return absf(front - distance) < radius + 6 and offset > 0.53
		"gate":
			var axis := target.x if h.vertical else target.y
			var cross := target.y if h.vertical else target.x
			return absf(axis - gate_axis(h)) < radius + 9 and absf(cross - h.gap) > 74 - radius * 0.6
	return false
