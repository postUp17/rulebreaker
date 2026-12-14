extends SceneTree

const GAME = preload("res://main.tscn")
const H = preload("res://game/hazards.gd")
var run
var heading := Vector2.ZERO
var steps := 0
var next_turn := 0

func _initialize() -> void:
	call_deferred("play")

func plan() -> Array:
	var best := -INF
	var result: Array = [Vector2.ZERO, false]
	var p = run.player
	for use_dash in [false, true]:
		if use_dash and p.charges <= 0:
			continue
		for index in 13:
			var direction := Vector2.ZERO if index == 12 else Vector2.from_angle(index * TAU / 12.0)
			if use_dash and direction == Vector2.ZERO:
				continue
			var score: float = -12.0 if use_dash else 0.0
			score += direction.dot(heading) * 2
			for sample in range(1, 10):
				var t := sample * 0.078
				var distance := 227 * t
				if use_dash:
					distance += (670 - 227) * minf(0.16, t)
				var point: Vector2 = p.pos + direction * distance
				point = point.clamp(H.ARENA.position + Vector2.ONE * 11, H.ARENA.end - Vector2.ONE * 11)
				score -= point.distance_to(H.ARENA.get_center()) * 0.007
				if use_dash and t < 0.16:
					continue
				for hazard in run.hazards.live:
					var predicted: Dictionary = hazard.duplicate()
					predicted.age += t
					if predicted.kind == "cog":
						predicted.at += hazard.vel * minf(t, maxf(0, predicted.age - predicted.warn))
					if H.hits(predicted, point, 12):
						score -= 35.0 + 48.0 * (0.75 - t)
					elif H.hits(predicted, point, 29):
						score -= 5
			if score > best:
				best = score
				result = [direction, use_dash]
	return result

func play() -> void:
	run = GAME.instantiate()
	root.add_child(run)
	run.set_physics_process(false)
	run.audio.muted = true
	var successes := 0
	var save_path := OS.get_temp_dir().path_join("rulebreaker-pilot-%s.cfg" % OS.get_process_id())
	for seed_value in [11, 19, 54, 419, 829, 2910]:
		run.start(seed_value)
		run.save_path = save_path
		steps = 0
		next_turn = 0
		heading = Vector2.ZERO
		while run.seconds < 180 and run.mode != "over":
			var dash := false
			if steps >= next_turn and run.player.dash_left <= 0:
				var move := plan()
				heading = move[0]
				dash = move[1]
				next_turn = steps + 7
			run.simulate(1.0 / 60.0, heading, dash)
			steps += 1
			if run.mode == "draft":
				var priority := ["bubble", "reflect", "guardian", "conversion", "double", "repel", "trail"]
				var pick: String = run.offers[0]
				for id in priority:
					if id in run.offers:
						pick = id
						break
				run.choose(pick)
				run.set_mode("play")
		successes += int(run.seconds >= 180)
		print("Pilot seed %d: %s, %d hearts, %d boss clears, %d dashes" % [seed_value, run.clock(run.seconds), run.player.hearts, run.king.survived, run.player.dashes])
	print("Pilot clears: ", successes, "/6")
	run.free()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	quit(int(successes < 5))
