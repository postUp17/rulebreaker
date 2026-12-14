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

func phase() -> int:
	return mini(2, floori(elapsed / 13.0))

func step(dt: float, seconds: float, target: Vector2, hazards: RefCounted) -> String:
	if not active and seconds >= starts:
		active = true
		elapsed = 0.0
		beat = 0
		last_phase = 0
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
	var current := phase()
	if current != last_phase:
		last_phase = current
		beat = 0
		next = elapsed + 0.55
		return "phase"
	if elapsed < next:
		return ""
	match current:
		0:
			if beat % 2 == 0:
				hazards.spawn("beam", target, seconds, beat / 2, true)
			else:
				hazards.spawn("gate", target, seconds, (beat * 3 + survived) % 4, true)
			next += 4.9
		1:
			var angle := beat * 1.4
			for offset in [-1, 0, 1]:
				hazards.spawn("impact", target + Vector2.from_angle(angle) * 106 * offset, seconds, 0, true)
			if beat % 2 == 0:
				hazards.spawn("split", target, seconds, beat, true)
			next += 2.65
		2:
			if beat % 2 == 0:
				hazards.spawn("ring", target, seconds, 0, true)
				var offset := Vector2.from_angle(beat * 0.85 + elapsed) * 100
				hazards.spawn("impact", target + offset, seconds, 0, true)
			else:
				hazards.spawn("gate", target, seconds, (beat + survived) % 4, true)
			next += 3.15
	beat += 1
	return "beat"
