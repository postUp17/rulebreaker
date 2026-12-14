extends RefCounted

const FIRST := 126.0
const DURATION := 39.0
const NAMES = ["THE PENDULUM", "THE ESCAPEMENT", "THE FINAL CHIME"]

var starts := FIRST
var elapsed := 0.0
var beat := 0
var next := 0.0
var active := false
var survived := 0

func phase() -> int:
	return mini(2, floori(elapsed / 13.0))

func step(dt: float, seconds: float, target: Vector2, hazards: RefCounted) -> String:
	if not active and seconds >= starts:
		active = true
		elapsed = 0.0
		beat = 0
		next = 2.4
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
	if elapsed < next:
		return ""
	var current := phase()
	match current:
		0:
			hazards.spawn("gate", target, seconds, beat % 4, true)
			next += 4.9
		1:
			var angle := beat * 1.4
			for offset in [-1, 0, 1]:
				hazards.spawn("impact", target + Vector2.from_angle(angle) * 106 * offset, seconds, 0, true)
			if beat % 2 == 0:
				hazards.spawn("cog", target, seconds, 0, true)
			next += 2.65
		2:
			if beat % 2 == 0:
				hazards.spawn("ring", target, seconds, 0, true)
			else:
				hazards.spawn("gate", target, seconds, beat % 4, true)
			next += 3.7
	beat += 1
	return "beat"
