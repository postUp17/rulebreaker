extends RefCounted

signal activation(title: String, at: Vector2, color: Color, radius: float)

const Cards = preload("res://game/cards.gd")
const CYAN = Color("#6ceadf")
const GOLD = Color("#ffe2a0")
const VIOLET = Color("#cab0ff")

var owned: Dictionary = {}
var combos: Array = []
var cooldown: Dictionary = {}
var trails: Array[Dictionary] = []
var zone := Vector2.ZERO
var zone_left := 0.0
var zone_scale := 1.0
var trail_start := Vector2.ZERO
var interceptions := 0
var protected_hits := 0
var guardian_pos := Vector2.ZERO

func take(id: String, player: RefCounted) -> Array:
	owned[id] = 1
	if id == "double":
		player.max_charges = 2
		player.charges += 1
	var before := combos
	combos = Cards.discover(owned).map(func(link): return link[0])
	return combos.filter(func(combo): return not before.has(combo))

func ready(id: String) -> bool:
	return owned.has(id) and cooldown.get(id, 0.0) <= 0

func tick(dt: float, seconds: float, player: RefCounted) -> void:
	var rate := 1.4 if owned.has("overclock") else 1.0
	for id in cooldown:
		cooldown[id] = maxf(0, cooldown[id] - dt * rate)
	for trail in trails:
		trail.left -= dt
	trails = trails.filter(func(trail): return trail.left > 0)
	guardian_pos = player.pos + Vector2.from_angle(seconds * 3.1) * 52
	zone_left = maxf(0, zone_left - dt)
	if ready("frozen") and player.still >= 0.6:
		player.still = 0.0
		cooldown.frozen = 8.0
		freeze(player.pos, 1.6, 0.24, "FROZEN TIME")

func freeze(at: Vector2, duration: float, scale: float, title: String) -> void:
	zone = at
	zone_left = duration
	zone_scale = scale
	activation.emit(title, at, VIOLET, 163.0)

func dash_finished(player: RefCounted) -> void:
	var fifth: bool = owned.has("clock") and player.dashes % 5 == 0
	if owned.has("trail"):
		trails.append({"from": trail_start, "to": player.pos, "left": 2.0, "scale": 0.0 if fifth else 0.35})
	if fifth:
		freeze(player.pos, 1.0, 0.0, "STILL CORRIDOR" if combos.has("corridor") else "CLOCKBREAKER")

func scale(h: Dictionary) -> float:
	if h.age < h.warn:
		return 1.0
	var result := 1.0
	if zone_left > 0 and zone.distance_to(h.at) < 163.0 and h.kind in ["cog", "impact"]:
		result = zone_scale
	if h.kind == "cog":
		for trail in trails:
			if h.at.distance_to(Geometry2D.get_closest_point_to_segment(h.at, trail.from, trail.to)) < 25:
				result = minf(result, trail.scale)
	return result

func intercept(h: Dictionary, player: RefCounted, live: Array) -> void:
	if h.kind != "cog" or h.age < h.warn or h.age >= h.life or h.safe > 0:
		return
	var source := ""
	if ready("guardian") and guardian_pos.distance_to(h.at) < h.radius + 13:
		source = "guardian"
		cooldown.guardian = 3.0
	elif ready("reflect") and player.pos.distance_to(h.at) < h.radius + 43:
		source = "reflect"
		cooldown.reflect = 9.0
	if source.is_empty():
		return
	h.safe = 1.0
	h.life = minf(h.life, h.age + 1.25)
	h.vel = player.pos.direction_to(h.at) * 310.0
	activation.emit(Cards.DATA[source][0].to_upper(), h.at, CYAN, 54.0)
	if ready("domino"):
		var targets := 0
		for other in live:
			if other.kind == "cog" and other.safe <= 0 and other.age >= other.warn and other.age < other.life and other.at.distance_to(h.at) < 158:
				other.life = other.age
				activation.emit("", other.at, GOLD, 45.0)
				targets += 1
				if targets == 2:
					break
		if targets > 0:
			cooldown.domino = 4.0
			activation.emit("DOMINO EFFECT", h.at, GOLD, 116.0)
	if owned.has("conversion"):
		interceptions = mini(interceptions + 1, 5)
		var needed := 3 if combos.has("immortal") else 5
		if interceptions >= needed and player.hearts < 3:
			interceptions = 0
			player.hearts += 1
			activation.emit("HEART RESTORED", player.pos, Color("#b1ffa3"), 94.0)

func absorb(player: RefCounted) -> bool:
	if not ready("bubble"):
		return false
	cooldown.bubble = 15.0
	protected_hits += 1
	activation.emit("BUBBLE WRAP", player.pos, CYAN, 77.0)
	return true
