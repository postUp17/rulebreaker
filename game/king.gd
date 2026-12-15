extends RefCounted

const FIRST := 120.0
const DURATION := 39.0
const NAMES = ["THE PENDULUM", "THE ESCAPEMENT", "THE FINAL CHIME"]

var starts := FIRST
var elapsed := 0.0
var beat := 0
var last_phase := 0
var next := 0.0
var active := false
var survived := 0
var pursuit_at := INF

func phase() -> int:
	return mini(2, floori(elapsed / 13.0))

func step(dt: float, seconds: float, target: Vector2, velocity: Vector2, hazards: RefCounted) -> String:
	if not active and seconds >= starts:
		active = true
		elapsed = 0.0
		beat = 0
		last_phase = 0
		next = 1.8
		pursuit_at = INF
		hazards.live.clear()
		return "enter"
	if not active:
		return ""
	elapsed += dt
	if elapsed >= DURATION:
		active = false
		survived += 1
		starts += 108.0
		hazards.live.clear()
		hazards.next = 3.0
		return "clear"
	var current := phase()
	if current != last_phase:
		last_phase = current
		beat = 0
		next = elapsed + 0.48
		pursuit_at = INF
		return "phase"
	if elapsed >= pursuit_at:
		pursuit_at = INF
		var aim := target + velocity.limit_length(290.0) * 0.38
		var queued: Dictionary = hazards.spawn("impact", aim, seconds, 0, true)
		queued.radius = 70.0
		return "beat"
	if elapsed < next:
		return ""
	var pressure := minf(0.45, survived * 0.16)
	match current:
		0:
			if beat % 2 == 0:
				var beam: Dictionary = hazards.spawn("beam", target, seconds, beat / 2, true)
				beam.spin *= 1.37
				beam.life = 4.85
				var pursuit: Dictionary = hazards.spawn("orb", target, seconds, beat, true)
				pursuit.warn = 1.65
			else:
				hazards.spawn("gate", target, seconds, (beat * 3 + survived) % 4, true)
				barrage(hazards, target, seconds, beat, 2, 0.25)
			next += 3.75 - pressure
		1:
			barrage(hazards, target, seconds, beat, 5, 0.0)
			pursuit_at = elapsed + 0.74
			if beat % 2 == 0:
				hazards.spawn("split", target, seconds, beat, true)
			else:
				hazards.spawn("orb", target, seconds, beat, true)
			next += 2.05 - pressure
		2:
			if beat % 2 == 0:
				var ring: Dictionary = hazards.spawn("ring", target, seconds, 0, true)
				ring.gap = ring.at.angle_to_point(target) + (0.65 if beat % 4 == 0 else -0.65)
				barrage(hazards, target, seconds, beat, 3, 0.27)
			else:
				var gate: Dictionary = hazards.spawn("gate", target, seconds, (beat + survived) % 4, true)
				gate.speed *= 1.14
				hazards.spawn("split" if beat % 4 == 1 else "orb", target, seconds, beat, true)
				barrage(hazards, target, seconds, beat, 2, 0.15)
			if survived > 0 and beat % 2 == 0:
				hazards.spawn("orb", target, seconds, beat + survived, true)
			pursuit_at = elapsed + 0.72
			next += 2.55 - pressure
	beat += 1
	return "beat"

func barrage(hazards: RefCounted, target: Vector2, seconds: float, index: int, count: int, lead: float) -> void:
	# The impacts travel down a line. Moving across it leaves a clear escape route.
	var axis := Vector2.from_angle(index * 1.77 + survived * 0.43)
	for mark in count:
		var offset := (mark - (count - 1) * 0.5) * 94.0
		var point := target + axis * offset
		if point.x < 98 or point.x > 1182 or point.y < 155 or point.y > 618:
			if absf(offset) > 49:
				continue
		var impact: Dictionary = hazards.spawn("impact", point, seconds, 0, true)
		var stagger := lead + mark * 0.11
		impact.warn += stagger
		impact.life += stagger
