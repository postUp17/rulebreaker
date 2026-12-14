extends SceneTree

const Game = preload("res://main.tscn")
const Runner = preload("res://game/runner.gd")
const Hazards = preload("res://game/hazards.gd")
const Rules = preload("res://game/rules.gd")
const Cards = preload("res://game/cards.gd")
const DT := 1.0 / 60.0

var run
var failures := 0

func _initialize() -> void:
	call_deferred("verify")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)

func verify() -> void:
	run = Game.instantiate()
	root.add_child(run)
	run.set_physics_process(false)
	run.audio.muted = true
	check(run.mode == "menu", "Main scene opens at the menu")
	run.ui.buttons[0].pressed.emit()
	check(run.mode == "play", "Begin survival button enters the run")
	movement()
	geometry()
	collision()
	cards()
	integration()
	records()
	run.free()
	await process_frame
	await process_frame
	print("RULEBREAKER smoke complete. Failures: ", failures)
	quit(0 if failures == 0 else 1)

func movement() -> void:
	var p := Runner.new()
	var q := Runner.new()
	for i in 40:
		p.step(DT, Vector2.RIGHT, false, Hazards.ARENA, false)
		q.step(DT, Vector2.ONE.normalized(), false, Hazards.ARENA, false)
	check(is_equal_approx(p.velocity.length(), q.velocity.length()), "Diagonal speed matches cardinal speed")
	check(p.step(DT, Vector2.UP, true, Hazards.ARENA, false), "Dash begins on input")
	check(p.protected() and p.charges == 0 and p.velocity.y < -600, "Dash direction, charge consumption and invulnerability")
	p.pos = Vector2(640, Hazards.ARENA.position.y + 10)
	for i in 130:
		p.step(DT, Vector2.UP, false, Hazards.ARENA, false)
	check(p.pos.y >= Hazards.ARENA.position.y + p.RADIUS and p.charges == 1, "Arena bounds and dash recharge")
	var brisk := Runner.new()
	for i in 145:
		brisk.step(DT, Vector2.RIGHT, false, Hazards.ARENA, true)
	check(brisk.velocity.length() > Runner.SPEED * 1.28, "Momentum builds speed during sustained movement")
	brisk.step(DT, Vector2.ZERO, false, Hazards.ARENA, true)
	check(brisk.motion == 0, "Momentum resets on release")

func geometry() -> void:
	var field := Hazards.new()
	for kind in Hazards.COST:
		var h := field.spawn(kind, Vector2(640, 380), 60)
		h.age = h.warn - 0.01
		check(not Hazards.hits(h, h.at, 10), kind + " warning is harmless")
		h.age = h.warn + 0.03
		match kind:
			"cog", "impact":
				check(Hazards.hits(h, h.at, 10), kind + " active centre can hit")
			"gate":
				var axis := Hazards.gate_axis(h)
				check(not Hazards.hits(h, Vector2(axis, h.gap), 10), "Gate gap is safe")
				check(Hazards.hits(h, Vector2(axis, 130), 10), "Gate rail can hit")
			"ring":
				h.age = h.warn + 0.5
				var edge: float = 0.5 * h.speed
				check(not Hazards.hits(h, h.at + Vector2.from_angle(h.gap) * edge, 10), "Ring opening is safe")
				check(Hazards.hits(h, h.at + Vector2.from_angle(h.gap + PI) * edge, 10), "Ring front can hit")

func collision() -> void:
	run.start(17)
	run.hazards.next = 90.0
	run.player.grace = 0.0
	var impact: Dictionary = run.hazards.spawn("impact", run.player.pos, 7.0)
	impact.age = impact.warn - 0.2
	run.simulate(DT, Vector2.ZERO, false)
	check(run.player.hearts == 3, "Impact warnings cannot deal damage")
	impact.age = impact.warn
	run.simulate(DT, Vector2.RIGHT, true)
	check(run.player.hearts == 3, "Dash crosses an active impact without losing health")
	run.player.dash_left = 0.0
	run.simulate(DT, Vector2.ZERO, false)
	check(run.player.hearts == 2 and run.player.grace >= 1.24, "Active contact removes one heart and grants recovery")
	run.simulate(DT, Vector2.ZERO, false)
	check(run.player.hearts == 2, "Repeated contact during recovery does not stack hits")


func cards() -> void:
	var p := Runner.new()
	var rules := Rules.new()
	var field := Hazards.new()
	rules.take("double", p)
	check(p.charges == 2 and p.max_charges == 2, "Double Dash immediately grants a charge")
	rules.take("bubble", p)
	check(rules.absorb(p) and not rules.absorb(p), "Bubble Wrap protects once")
	rules.take("overclock", p)
	rules.tick(1.0, 0.0, p)
	check(is_equal_approx(rules.cooldown.bubble, 13.6), "Overclock increases rule recovery by 40 percent")
	rules.take("frozen", p)
	p.still = 0.65
	rules.tick(DT, 0.0, p)
	var cog := field.spawn("cog", p.pos, 0)
	cog.at = p.pos + Vector2(0, 23)
	check(is_equal_approx(rules.scale(cog), 1.0), "Frozen Time preserves warning length")
	cog.age = cog.warn
	check(is_equal_approx(rules.scale(cog), 0.24), "Frozen Time slows eligible hazards")
	rules.take("trail", p)
	rules.take("clock", p)
	p.dashes = 5
	rules.trail_start = p.pos - Vector2(100, 0)
	rules.dash_finished(p)
	check(rules.combos.has("corridor") and rules.scale(cog) == 0, "Fifth dash creates Still Corridor")
	rules.take("repel", p)
	var velocity := Vector2(-150, 0)
	cog.at = p.pos + Vector2(50, 20)
	cog.vel = velocity
	field.step(cog, DT, p.pos, true)
	check(cog.vel.y > 0, "Repulsion deflects cog trajectories")

	rules.take("reflect", p)
	rules.take("guardian", p)
	rules.take("conversion", p)
	rules.take("domino", p)
	check(rules.combos.has("relay") and rules.combos.has("immortal"), "Interception discoveries")
	p.hearts = 1
	for n in 3:
		field.live.clear()
		cog = field.spawn("cog", p.pos, 0)
		cog.at = p.pos + Vector2(13, 0)
		cog.age = cog.warn
		for i in 5:
			var target := field.spawn("cog", p.pos, 0)
			target.at = p.pos + Vector2(100, i * 8)
			target.age = target.warn
		rules.intercept(cog, p, field.live)
		check(cog.safe > 0, "Reflector makes an intercepted cog harmless")
		if n == 0:
			check(field.live.filter(func(h): return h.life == h.age).size() == 2, "Domino caps its chain at two without recursion")
		rules.tick(10.0, 0.0, p)
	check(p.hearts == 2, "Immortal Guardian heals after three interceptions")
	rules.tick(10.0, 0.0, p)
	cog.at = rules.guardian_pos
	cog.safe = 0.0
	rules.intercept(cog, p, field.live)
	check(rules.cooldown.guardian > 0 and cog.safe > 0, "Guardian intercepts within satellite reach")

func integration() -> void:
	run.start(88)
	run.simulate(DT, Vector2.ZERO, false)
	run.set_mode("pause")
	var paused: float = run.seconds
	for i in 120:
		run.simulate(DT, Vector2.RIGHT, false)
	check(run.seconds == paused, "Pause stops timer and simulation")
	run.set_mode("play")
	check(run.player.grace >= 0.48, "Resume starts with recovery window")
	var before := {}
	for seed_value in [11, 19, 54, 829, 2910, 77043]:
		run.start(seed_value)
		var encountered := {}
		var phases := {}
		var draft_count := 0
		var observed_max := 0
		var hit_count := 0
		for frame in 60 * 360:
			# Isolate pacing from human skill so all boss phases and repeated cycles run.
			run.player.grace = 2.0
			run.simulate(DT, Vector2.from_angle(frame * 0.011).normalized(), frame % 173 == 0)
			if run.mode == "draft":
				var frozen: float = run.seconds
				var unique := {}
				for id in run.offers:
					unique[id] = true
					check(not run.rules.owned.has(id), "Draft excludes owned cards")
				check(unique.size() == run.offers.size(), "Draft has distinct offers")
				if draft_count == 0:
					check(absf(frozen - 20.0) < DT, "First draft at 20 seconds")
					check(run.offers.size() == 3, "Opening offers three cards")
					before[seed_value] = run.offers.duplicate()
					run.redraw_draft()
					check(not run.reroll and run.offers.size() == 3, "Only free reroll refreshes three cards")
				run.simulate(DT, Vector2.RIGHT, true)
				check(run.seconds == frozen, "Draft stops clock")
				run.choose(run.offers[0])
				run.simulate(DT, Vector2.RIGHT, true)
				check(run.mode == "selected" and run.seconds == frozen, "Selection requires explicit resume")
				run.set_mode("play")
				draft_count += 1
			if run.king.active:
				phases[run.king.phase()] = true
			for h in run.hazards.live:
				encountered[h.kind] = true
				if Hazards.hits(h, run.player.pos, Runner.RADIUS):
					hit_count += 1
			observed_max = maxi(observed_max, run.hazards.live.size())
		check(phases.size() == 3 and run.king.survived == 2, "All Clockwork King phases and repeat encounters complete")
		check(encountered.size() == 4 and observed_max < 23 and draft_count == 12, "Director varies hazards, caps density and exhausts the card pool")
		print("Seed %d · %s · %d drafts · %d boss clears · peak %d hazards · %d unprotected-contact frames" % [seed_value, run.clock(run.seconds), draft_count, run.king.survived, observed_max, hit_count])
	run.start(11)
	while run.mode == "play":
		run.player.grace = 2
		run.simulate(DT, Vector2.ZERO, false)
	check(before[11] == run.offers, "Seed reproduces the first offer independently of earlier runs")
	run.set_mode("play")
	run.best = 1000
	for i in 3:
		run.damage("impact")
	check(run.mode == "over" and run.player.hearts == 0, "Final heart stops the run")
	run.ui.buttons[0].pressed.emit()
	check(run.mode == "play" and run.player.hearts == 3 and run.seconds == 0.0, "Result screen supports one-click fresh restart")


func records() -> void:
	var path := OS.get_temp_dir().path_join("rulebreaker-record-test-%d.cfg" % OS.get_process_id())
	run.save_path = path
	run.best = 2.0
	run.seconds = 184.0
	run.player.hearts = 1
	run.damage("cog")
	check(run.was_best and run.best == 184.0, "New record is recognized on death")
	run.toggle_sound()
	var config := ConfigFile.new()
	check(config.load(path) == OK, "Record file is readable after atomic replacement")
	check(config.get_value("records", "best", 0) == 184.0, "Record survives settings save")
	check(config.get_value("settings", "sound", true) == false, "Sound preference is persisted")
	var reopened := Game.instantiate()
	reopened.save_path = path
	root.add_child(reopened)
	check(reopened.best == 184.0 and not reopened.sound, "Fresh game instance restores record and settings")
	reopened.free()
	DirAccess.remove_absolute(path)
