extends SceneTree

const Game = preload("res://main.tscn")
const Runner = preload("res://game/runner.gd")
const Hazards = preload("res://game/hazards.gd")
const Patterns = preload("res://game/patterns.gd")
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
	var temporary_profile := OS.get_temp_dir().path_join("rulebreaker-suite-%d.cfg" % OS.get_process_id())
	run.save_path = temporary_profile
	root.add_child(run)
	run.set_physics_process(false)
	run.audio.muted = true
	check(run.mode == "menu", "Main scene opens at the menu")
	check(run.title.start_button != null, "Play page exposes the working start button")
	run.title.start_button.pressed.emit()
	check(run.title.entering and run.mode == "menu", "Start button triggers the title transition first")
	run.title.finish_entry()
	check(run.mode == "play", "Skipping the title transition enters survival")
	title_navigation()
	movement()
	geometry()
	collision()
	cards()
	foundry()
	dash_buffer()
	late_event()
	mastery()
	integration()
	records()
	run.free()
	if FileAccess.file_exists(temporary_profile):
		DirAccess.remove_absolute(temporary_profile)
	await process_frame
	await process_frame
	print("RULEBREAKER smoke complete. Failures: ", failures)
	quit(0 if failures == 0 else 1)

func title_navigation() -> void:
	run.simulate(DT, Vector2.RIGHT, false)
	var before: Vector2 = run.player.pos
	var saved_time: float = run.seconds
	run.set_mode("pause")
	run.set_mode("menu")
	check(run.resume_available and run.title.visible, "Leaving pause exposes an in-session continuation")
	for section in ["Characters", "Rule Collection", "Records", "Settings", "Play"]:
		run.title.navigate(section)
		check(run.title.page == section and run.title.content.get_child_count() > 0, "Title navigation opens " + section)
	run.title.resume()
	check(run.mode == "play" and run.seconds == saved_time and run.player.pos == before, "Resume preserves the in-session run")
	run.profile.reduced_motion = true
	run.set_mode("menu")
	run.title.start_button.pressed.emit()
	check(run.mode == "play" and run.seconds == 0.0, "Reduced motion starts survival without the portal animation")
	run.profile.reduced_motion = false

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
	for kind in Hazards.COST.keys() + Patterns.COST.keys():
		var h := field.spawn(kind, Vector2(640, 380), 60)
		h.age = h.warn - 0.01
		check(not Hazards.hits(h, h.at, 10), kind + " warning is harmless")
		h.age = h.warn + 0.03
		match kind:
			"cog", "impact", "orb", "split", "spiral", "gravity", "beam":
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
			"collapse", "refuge":
				check(not Hazards.hits(h, h.at, 10), kind + " has a safe interior")
				check(Hazards.hits(h, Vector2(66, 127), 10), kind + " catches the outer edge")
	var gear := field.spawn("split", Vector2(640, 380), 60)
	gear.age = gear.life
	var before := field.live.size()
	check(field.split_expired() and field.live.size() == before + 3, "Fracture gear releases exactly three orbs")
	for child in field.live.slice(before):
		check(not Hazards.hits(child, child.at, 10), "Split orbs have their own warning")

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
			check(field.live.filter(func(h): return h.life == h.age).size() == 3, "Domino caps its chain at three without recursion")
		rules.tick(10.0, 0.0, p)
	check(p.hearts == 2, "Immortal Guardian heals after three interceptions")
	rules.tick(10.0, 0.0, p)
	cog.at = rules.guardian_pos
	cog.safe = 0.0
	rules.intercept(cog, p, field.live)
	check(rules.cooldown.guardian > 0 and cog.safe > 0 and rules.combos.has("relay_clock"), "Overclock improves Guardian cadence and reach")
	check(rules.combos.has("afterimage") and rules.combos.has("cascade"), "New mobility and reflection discoveries")
	rules.take("blackhole", p)
	field.live.clear()
	cog = field.spawn("cog", p.pos, 0)
	cog.at = p.pos + Vector2(130, 0)
	cog.age = cog.warn
	rules.target_vortex(p, field.live)
	check(rules.vortex_left > 0 and rules.combos.has("accretion"), "Black Hole locates a target and pairs with Conversion")
	var before_conversion := rules.interceptions
	cog.at = rules.vortex
	rules.attract(cog, DT, p)
	check(cog.safe > 0 and rules.captures == 1 and rules.interceptions == before_conversion + 1, "Vortex capture is harmless and feeds Conversion")
	check(rules.freeze_armed == false, "Standing still does not rearm Frozen Time after the effect expires")
	p.velocity = Vector2(80, 0)
	rules.tick(DT, 0.0, p)
	check(rules.freeze_armed, "Movement rearms Frozen Time")


func foundry() -> void:
	var rules := Rules.new()
	var pilot := Runner.new()
	var field := Hazards.new()
	for id in ["blackhole", "domino", "conversion"]:
		rules.take(id, pilot)
	check(rules.combos.has("foundry"), "The vortex, Domino and Conversion discover Paradox Foundry")
	pilot.hearts = 1
	rules.vortex = Vector2(640, 410)
	rules.vortex_left = 3.0
	var caught := field.spawn("orb", rules.vortex, 150)
	caught.at = rules.vortex
	caught.age = caught.warn
	var other_hazards: Array[Dictionary] = []
	for i in 4:
		var h := field.spawn("cog", rules.vortex, 150)
		h.at = rules.vortex + Vector2(43 + i * 17, 0)
		h.age = h.warn
		other_hazards.append(h)
	rules.attract(caught, DT, pilot, field.live)
	check(rules.interceptions == 3 and rules.cooldown.domino > 0, "A capture and two chain shards charge Conversion through a shared cooldown")
	check(other_hazards.filter(func(h): return h.life == h.age).size() == 2, "Foundry does not recursively consume additional hazards")

func dash_buffer() -> void:
	run.start(17)
	run.player.charges = 0
	run.player.recharge = 0.032
	var press := InputEventKey.new()
	press.physical_keycode = KEY_SPACE
	press.pressed = true
	run._input(press)
	for i in 5:
		run._physics_process(DT)
	check(run.player.dashes == 1, "A dash pressed just before recharge is buffered and fires once")

func late_event() -> void:
	run.start(17)
	run.encounters.event_at = 420.0
	run.encounters.mini_at = INF
	var outcome: String = run.encounters.step(420.0, run.player.pos, run.hazards)
	check(outcome == "event" and run.encounters.event_name == "SECOND HAND" and run.hazards.live.size() == 5, "Later cycles introduce the Second Hand crossfire")
	for hazard in run.hazards.live:
		check(hazard.age < hazard.warn, "Second Hand telegraphs every hazard before activation")

func mastery() -> void:
	var rules := Rules.new()
	var player := Runner.new()
	var field := Hazards.new()
	rules.take("rift", player)
	var near := field.spawn("orb", player.pos, 0)
	near.at = player.pos + Vector2(32, 0)
	near.age = near.warn
	var untouched: Dictionary = near.duplicate()
	rules.dash_finished(player, [near, untouched])
	check(near.safe > 0 and untouched.safe == 0, "Rift Wake breaks one nearby moving hazard")
	rules.take("aegis", player)
	rules.graze(player)
	check(rules.absorb(player) and not rules.absorb(player), "Aegis consumes a single near-miss shield")
	rules.take("tempo", player)
	rules.graze(player)
	check(rules.zone_left == 0.75 and rules.zone_scale == 0, "Stolen Tempo converts a near miss to a local freeze")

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
		var early_pressure := 0
		var late_pressure := 0
		var king_peak := 0
		for frame in 60 * 360:
			# Isolate pacing from human skill so all boss phases and repeated cycles run.
			run.player.grace = 2.0
			run.simulate(DT, Vector2.from_angle(frame * 0.011).normalized(), frame % 173 == 0)
			if run.mode == "draft":
				var frozen: float = run.seconds
				if absf(frozen - 160.0) < DT:
					check(run.mastery_draft and run.offers == Cards.MASTERY, "160-second mastery draft offers three distinct specializations")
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
				king_peak = maxi(king_peak, run.hazards.live.size())
			if frame >= 60 * 25 and frame < 60 * 55:
				early_pressure += run.hazards.live.size()
			if frame >= 60 * 315 and frame < 60 * 345:
				late_pressure += run.hazards.live.size()
			for h in run.hazards.live:
				encountered[h.kind] = true
				if Hazards.hits(h, run.player.pos, Runner.RADIUS):
					hit_count += 1
			observed_max = maxi(observed_max, run.hazards.live.size())
		check(phases.size() == 3 and run.king.survived == 2, "All Clockwork King phases and repeat encounters complete")
		check(encountered.size() == Hazards.COST.size() + Patterns.COST.size() and observed_max <= 52 and draft_count == Cards.DATA.size() - Cards.MASTERY.size() + 1, "Director varies hazards, caps density and exhausts the card pool")
		check(late_pressure > early_pressure * 2, "Late survival sustains more than twice the early hazard density")
		check(king_peak >= 9, "King phases overlap multiple attacks")
		print("  Early average %.1f, late average %.1f, King peak %d" % [early_pressure / 1800.0, late_pressure / 1800.0, king_peak])
		check(run.encounters.mini_clears == 2, "Both scripted Warden encounters complete")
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
	run.profile.learn("trail", ["afterimage"])
	run.profile.dash_key = KEY_SHIFT
	run.profile.music_level = 0.45
	run.profile.low_effects = true
	run.save_record()
	var config := ConfigFile.new()
	check(config.load(path) == OK, "Record file is readable after atomic replacement")
	check(config.get_value("records", "best", 0) == 184.0, "Record survives settings save")
	check(config.get_value("settings", "sound", true) == false, "Sound preference is persisted")
	var reopened := Game.instantiate()
	reopened.save_path = path
	root.add_child(reopened)
	check(reopened.best == 184.0 and not reopened.sound, "Fresh game instance restores record and settings")
	check(reopened.profile.history[0].seconds == 184.0 and "trail" in reopened.profile.discovered and "afterimage" in reopened.profile.combinations, "History and discovered rules survive reopening")
	check(reopened.profile.dash_key == KEY_SHIFT and is_equal_approx(reopened.audio.music_level, 0.45) and reopened.profile.low_effects, "Control, graphics and audio settings survive reopening")
	reopened.free()
	DirAccess.remove_absolute(path)
