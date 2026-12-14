extends RefCounted

const MOBILE = ["cog", "orb", "split", "spiral"]
const FIELD = ["beam", "gate", "ring", "collapse", "refuge", "gravity"]
const COST = {"beam": 5, "orb": 2, "split": 3, "spiral": 1, "collapse": 5, "refuge": 6, "gravity": 4}
const NAMES = {
	"beam": "an observatory laser", "orb": "a ricocheting energy ball",
	"split": "a fracture gear", "spiral": "a spiral spark",
	"collapse": "a disappearing floor", "refuge": "the drift storm",
	"gravity": "a gravity well",
}

static func configure(h: Dictionary, target: Vector2, variant: int, arena: Rect2) -> void:
	var center := arena.get_center()
	match h.kind:
		"beam":
			h.merge({"at": center, "angle": center.angle_to_point(target) + 0.85, "spin": 0.46 if variant % 2 == 0 else -0.46, "warn": 1.35, "life": 5.9}, true)
		"orb", "split":
			var start := Vector2(arena.position.x + 47, center.y - 120)
			if variant % 2 == 1:
				start = Vector2(arena.end.x - 47, center.y + 120)
			h.merge({"at": start, "radius": 35.0 if h.kind == "split" else 26.0, "vel": start.direction_to(target) * (172.0 if h.kind == "split" else 236.0), "warn": 1.05, "life": 5.0 if h.kind == "split" else 13.0}, true)
		"spiral":
			var theta := variant * TAU / 5.0
			h.merge({"at": center + Vector2.from_angle(theta) * 52, "radius": 13.0, "angle": theta, "warn": 1.1, "life": 4.6}, true)
		"collapse":
			h.merge({"at": center, "radius": 258.0, "warn": 2.35, "life": 5.65}, true)
		"refuge":
			h.merge({"at": center, "radius": 182.0, "warn": 2.7, "life": 9.3, "angle": variant * PI / 2}, true)
		"gravity":
			var at := center.lerp(target, 0.26)
			h.merge({"at": at, "radius": 188.0, "warn": 1.55, "life": 7.0}, true)

static func refuge_at(h: Dictionary) -> Vector2:
	var t := maxf(0, h.age - h.warn)
	return h.at + Vector2(sin(h.angle + t * 0.74) * 88, sin(t * 1.02) * 53)

static func beam_angle(h: Dictionary) -> float:
	return h.angle + h.spin * maxf(0, h.age - h.warn)

static func hits(h: Dictionary, target: Vector2, radius: float) -> bool:
	match h.kind:
		"beam":
			var heading := Vector2.from_angle(beam_angle(h))
			var relative: Vector2 = target - h.at
			return absf(relative.cross(heading)) < radius + 10.0
		"collapse":
			return target.distance_to(h.at) > h.radius - radius * 0.6
		"refuge":
			return target.distance_to(refuge_at(h)) > h.radius - radius * 0.6
		"gravity":
			return target.distance_to(h.at) < 28 + radius
	return false

static func pull(h: Dictionary, target: Vector2) -> Vector2:
	if h.age < h.warn or h.age >= h.life or h.kind != "gravity":
		return Vector2.ZERO
	var distance: float = target.distance_to(h.at)
	return target.direction_to(h.at) * 115.0 * clampf(1.0 - distance / h.radius, 0, 1)
