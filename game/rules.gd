extends RefCounted

signal activation(title: String, at: Vector2, color: Color, radius: float)

const Patterns = preload("res://game/patterns.gd")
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
var vortex := Vector2.ZERO
var vortex_left := 0.0
var captures := 0
var links: Array[Dictionary] = []
var freeze_armed := true
var dash_rebate := 0.0
var aegis_charged := false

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
	vortex_left = maxf(0, vortex_left - dt)
	for link in links:
		link.left -= dt
	links = links.filter(func(link): return link.left > 0)
	if player.velocity.length() >= 65:
		freeze_armed = true
	if dash_rebate > 0 and player.charges < player.max_charges:
		player.recharge = maxf(0, player.recharge - dash_rebate)
	dash_rebate = 0
	if ready("frozen") and freeze_armed and player.still >= 0.6:
		freeze_armed = false
		player.still = 0.0
		cooldown.frozen = 8.0
		freeze(player.pos, 1.6, 0.24, "FROZEN TIME")

func freeze(at: Vector2, duration: float, scale: float, title: String) -> void:
	zone = at
	zone_left = duration
	zone_scale = scale
	activation.emit(title, at, VIOLET, 163.0)

func dash_finished(player: RefCounted, nearby: Array = []) -> void:
	var fifth: bool = owned.has("clock") and player.dashes % 5 == 0
	if owned.has("trail"):
		var cold: bool = combos.has("afterimage")
		var duration := 2.0 if fifth else (3.4 if cold else 2.8)
		trails.append({"from": trail_start, "to": player.pos, "left": duration, "duration": duration, "scale": 0.0 if fifth else (0.08 if cold else 0.2)})
	if fifth:
		freeze(player.pos, 1.0, 0.0, "STILL CORRIDOR" if combos.has("corridor") else "CLOCKBREAKER")
	if owned.has("rift"):
		for h in nearby:
			if h.kind in ["orb", "cog", "spiral"] and h.age >= h.warn and h.age < h.life and h.safe <= 0 and player.pos.distance_to(h.at) < 74:
				h.safe = 1.0
				h.life = h.age
				activation.emit("RIFT WAKE", h.at, Color("#e9afff"), 90.0)
				break

func scale(h: Dictionary) -> float:
	if h.age < h.warn:
		return 1.0
	var result := 1.0
	if zone_left > 0 and zone.distance_to(h.at) < 163.0 and (h.kind in Patterns.MOBILE or h.kind == "impact"):
		result = zone_scale
	if h.kind in Patterns.MOBILE:
		for trail in trails:
			if h.at.distance_to(Geometry2D.get_closest_point_to_segment(h.at, trail.from, trail.to)) < 31:
				result = minf(result, trail.scale)
	return result

func intercept(h: Dictionary, player: RefCounted, live: Array) -> void:
	if h.kind not in Patterns.MOBILE or h.age < h.warn or h.age >= h.life or h.safe > 0:
		return
	var source := ""
	if ready("guardian") and guardian_pos.distance_to(h.at) < h.radius + (20 if combos.has("relay_clock") else 13):
		source = "guardian"
		cooldown.guardian = 3.0
	elif ready("reflect") and player.pos.distance_to(h.at) < h.radius + 43:
		source = "reflect"
		cooldown.reflect = 7.5
	if source.is_empty():
		return
	h.safe = 1.0
	h.life = minf(h.life, h.age + 1.25)
	h.vel = player.pos.direction_to(h.at) * 460.0
	activation.emit(Cards.DATA[source][0].to_upper(), h.at, CYAN, 54.0)
	if ready("domino"):
		var cascade: bool = source == "reflect" and combos.has("cascade")
		var reach := 204.0 if cascade else 158.0
		if chain(h.at, live, reach, 3, GOLD) > 0:
			cooldown.domino = 3.0 if cascade else 4.0
			activation.emit("MIRROR CASCADE" if cascade else "DOMINO EFFECT", h.at, GOLD, reach * 0.72)
	feed_conversion(player)

func chain(at: Vector2, live: Array, reach: float, limit: int, tint: Color) -> int:
	var count := 0
	for other in live:
		if other.kind not in Patterns.MOBILE or other.safe > 0 or other.age < other.warn or other.age >= other.life or at.distance_to(other.at) >= reach:
			continue
		other.life = other.age
		links.append({"from": at, "to": other.at, "left": 0.36, "color": tint})
		activation.emit("", other.at, tint, 45.0)
		count += 1
		if count == limit:
			break
	return count

func feed_conversion(player: RefCounted) -> void:
	if owned.has("conversion"):
		interceptions = mini(interceptions + 1, 5)
		var needed := 3 if combos.has("immortal") else 5
		if interceptions >= needed and player.hearts < 3:
			interceptions = 0
			player.hearts += 1
			activation.emit("HEART RESTORED", player.pos, Color("#b1ffa3"), 94.0)

func graze(player: RefCounted) -> void:
	if owned.has("repel"):
		dash_rebate = 0.35
	if ready("aegis") and not aegis_charged:
		aegis_charged = true
		cooldown.aegis = 9.0
		activation.emit("PRISM AEGIS", player.pos, GOLD, 54.0)
	if ready("tempo"):
		cooldown.tempo = 4.5
		freeze(player.pos, 0.75, 0.0, "STOLEN TEMPO")

func target_vortex(player: RefCounted, live: Array) -> void:
	if not ready("blackhole"):
		return
	for h in live:
		if h.kind in ["cog", "split", "orb"] and h.safe <= 0 and h.age >= h.warn and h.age < h.life:
			var distance: float = player.pos.distance_to(h.at)
			if distance < 305 and distance > 76:
				vortex = h.at + player.pos.direction_to(h.at) * 54
				vortex_left = 3.0
				captures = 0
				cooldown.blackhole = 11.0
				activation.emit("BLACK HOLE", vortex, VIOLET, 178.0)
				return

func attract(h: Dictionary, dt: float, player: RefCounted, live: Array = []) -> void:
	if vortex_left <= 0 or captures >= 2 or h.kind not in ["cog", "orb", "split"] or h.safe > 0 or h.age < h.warn or h.age >= h.life:
		return
	var distance: float = h.at.distance_to(vortex)
	if distance < 24:
		captures += 1
		h.safe = 1.0
		h.life = h.age
		links.append({"from": h.at, "to": vortex, "left": 0.36})
		activation.emit("CAPTURED", vortex, VIOLET, 69.0)
		feed_conversion(player)
		if combos.has("foundry") and ready("domino"):
			var fused := chain(vortex, live, 176.0, 2, VIOLET)
			if fused > 0:
				cooldown.domino = 4.0
				for fragment in fused:
					feed_conversion(player)
				activation.emit("PARADOX FOUNDRY", vortex, GOLD, 148.0)
	elif distance < 196:
		h.vel = h.vel.move_toward(h.at.direction_to(vortex) * 350.0, 900.0 * dt)

func absorb(player: RefCounted) -> bool:
	if aegis_charged:
		aegis_charged = false
		protected_hits += 1
		activation.emit("PRISM AEGIS", player.pos, GOLD, 77.0)
		return true
	if not ready("bubble"):
		return false
	cooldown.bubble = 15.0
	protected_hits += 1
	activation.emit("BUBBLE WRAP", player.pos, CYAN, 77.0)
	return true
