extends RefCounted

const FIRST_MINI := 90.0
const MINI_LENGTH := 19.0

var event_at := 60.0
var mini_at := FIRST_MINI
var mini_start := -100.0
var mini_phase := -1
var event_name := ""
var event_end := 0.0
var mini_clears := 0
var deployed_spiral := false
var next_warden_volley := INF

func step(seconds: float, target: Vector2, field: RefCounted) -> String:
	if mini_phase >= 0:
		var elapsed := seconds - mini_start
		if elapsed >= MINI_LENGTH:
			mini_phase = -1
			mini_clears += 1
			field.live.clear()
			field.next = 0.95
			return "mini_clear"
		if elapsed >= 10.5 and mini_phase == 0:
			mini_phase = 1
			next_warden_volley = 13.4
			field.spawn("split", target, seconds, 1, true)
			field.spawn("gate", target, seconds, 3, true)
			return "mini_phase"
		if elapsed >= next_warden_volley and mini_phase == 1:
			var lane := Vector2.from_angle((elapsed + mini_clears) * 1.36)
			for i in [-1, 1]:
				var impact: Dictionary = field.spawn("impact", target + lane * i * 74.0, seconds, 0, true)
				impact.radius = 49.0
				impact.warn += 0.15 if i == 1 else 0.0
				impact.life = impact.warn + 0.46
			next_warden_volley += 2.75
			return "beat"
		if elapsed >= 4.0 and mini_phase == 0 and not deployed_spiral:
			deployed_spiral = true
			spiral(field, target, seconds)
			return "beat"
		return ""
	if seconds >= mini_at:
		mini_start = seconds
		mini_at += 180.0
		mini_phase = 0
		deployed_spiral = false
		next_warden_volley = INF
		field.live.clear()
		field.spawn("split", target, seconds, 0, true)
		return "mini_enter"
	if seconds >= event_at:
		field.live.clear()
		field.next = 10.0
		var crossfire := event_at >= 420.0 and floori((event_at - 420.0) / 120.0) % 2 == 0
		var eclipse := event_at >= 300.0 and not crossfire
		var refuge := eclipse or int(round((event_at - 60) / 120.0)) % 2 == 1
		event_at += 120.0
		event_name = "SECOND HAND" if crossfire else ("ECLIPSE ENGINE" if eclipse else ("DRIFT STORM" if refuge else "GRAVITY BLOOM"))
		event_end = seconds + (9.3 if refuge else 8.8)
		if crossfire:
			field.spawn("beam", target, seconds, mini_clears % 2)
			for i in 4:
				var shot: Dictionary = field.spawn("orb", target, seconds, i)
				shot.warn += 0.35 * i
			return "event"
		var hazard: Dictionary = field.spawn("refuge" if refuge else "gravity", target, seconds, 0)
		if eclipse:
			hazard.radius = 156.0
			for i in [0, 2, 4]:
				var spark: Dictionary = field.spawn("spiral", target, seconds, i)
				spark.warn = 2.85
				spark.life = 5.75
		elif not refuge:
			spiral(field, target, seconds)
		return "event"
	if not event_name.is_empty() and seconds >= event_end:
		event_name = ""
		return "event_clear"
	return ""

static func spiral(field: RefCounted, target: Vector2, seconds: float) -> void:
	for i in 5:
		field.spawn("spiral", target, seconds, i)
