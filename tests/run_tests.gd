extends SceneTree
## Headless rules and end-to-end checks for LUMEN LOOT.
## Run: godot --headless --path . --script res://tests/run_tests.gd

const Core = preload("res://core.gd")
const Bots = preload("res://bots.gd")
const InputSetup = preload("res://input_setup.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
		print("PASS  ", label)
	else:
		failed += 1
		print("FAIL  ", label)


func _new_playing(seed: int = 1):
	var core = Core.new()
	core.start_match(seed, 4)
	for i in 120:
		core.step([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [false, false, false, false])
	return core


func _idle_step(core, ticks: int = 1) -> void:
	for i in ticks:
		core.step([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [false, false, false, false])


func _run() -> void:
	_test_initial_state()
	_test_movement_and_bounds()
	_test_pickup_and_banking()
	_test_carry_cap_and_gold_value()
	_test_dash_hit_drops_one()
	_test_beam_hazard()
	_test_round_timing()
	_test_gold_rush_double()
	_test_tie_breakers()
	_test_spawn_rules()
	_test_deterministic_replay()
	_test_full_bot_match()
	await _test_ui_input()
	await _test_input_actions()
	print("")
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _test_initial_state() -> void:
	var core = Core.new()
	core.start_match(20261229, 2)
	_check(core.phase == "countdown", "match starts in 2 second countdown")
	_check(core.round_index == 0, "match starts on round 1")
	_check(core.actors.size() == 4, "four seats are allocated")
	_check(core.actors[0].human and core.actors[1].human and not core.actors[2].human, "human/AI seats follow the selected count")
	_check(core.sparks.is_empty(), "no sparks exist before play")
	_check(core.time_remaining() == 30.0, "round starts with 30 seconds")
	_check(core.actors[0].pos == core.DOCK_POSITIONS[0], "players start on their own dock")


func _test_movement_and_bounds() -> void:
	var core = _new_playing()
	core.debug_clear_sparks()
	core.actors[0].pos = Vector2(300.0, 370.0)
	core.actors[0].stun = 0.0
	core.actors[0].beam_grace = 10.0
	var start_x: float = core.actors[0].pos.x
	var moves: Array = [Vector2.RIGHT, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for i in 30:
		core.step(moves, [false, false, false, false])
	_check(core.actors[0].pos.x > start_x + 100.0, "held movement advances the actor at 60 Hz")
	_check(core.actors[0].pos.y == 370.0, "horizontal input does not drift vertically")

	core.debug_clear_sparks()
	core.actors[0].pos = Vector2(1170.0, 600.0)
	core.actors[0].beam_grace = 10.0
	for i in 60:
		core.step(moves, [false, false, false, false])
	_check(core.actors[0].pos.x <= 1180.0 and core.actors[0].pos.y <= 614.0, "movement is clamped inside the arena")
	_check(is_equal_approx(core.actors[0].pos.x, 1180.0), "right edge stops exactly at the movement bound")


func _test_pickup_and_banking() -> void:
	var core = _new_playing()
	core.debug_clear_sparks()
	core.actors[0].pos = Core.CENTER
	core.debug_spawn_spark(Core.CENTER, 1, false)
	_idle_step(core)
	_check(core.actors[0].carried.size() == 1, "a player with a free hand picks up a spark")
	_check(core.sparks.is_empty(), "a picked-up spark is removed from the field")

	core.actors[0].pos = core.DOCK_POSITIONS[0]
	_idle_step(core)
	_check(core.actors[0].carried.is_empty(), "banking clears carried sparks")
	_check(core.actors[0].score == 1, "banking one normal spark awards one point")
	_check(core.history_points[0][0] == 1, "round history records the banked point")

	# A spark at another player's dock must not score for seat 0.
	core.actors[0].pos = core.DOCK_POSITIONS[1]
	core.actors[0].carried = [1]
	_idle_step(core)
	_check(core.actors[0].score == 1 and core.actors[0].carried.size() == 1, "only the owner's dock accepts a deposit")


func _test_carry_cap_and_gold_value() -> void:
	var core = _new_playing()
	core.debug_clear_sparks()
	core.actors[0].pos = Core.CENTER
	core.debug_spawn_spark(Core.CENTER, 1, false)
	core.debug_spawn_spark(Core.CENTER, 2, true)
	core.debug_spawn_spark(Core.CENTER, 1, false)
	_idle_step(core)
	_check(core.actors[0].carried.size() == 2, "carrying is capped at two sparks")
	_check(core.sparks.size() == 1, "a third spark stays on the field when both hands are full")
	core.actors[0].pos = core.DOCK_POSITIONS[0]
	_idle_step(core)
	_check(core.actors[0].score == 3, "carried values are banked together (1 + 2)")
	_check(core.actors[0].deposited == 2, "deposit count tracks sparks, not points")


func _test_dash_hit_drops_one() -> void:
	var core = _new_playing()
	core.debug_clear_sparks()
	core.actors[0].pos = Vector2(640.0, 370.0)
	core.actors[1].pos = Vector2(685.0, 370.0)
	core.actors[1].carried = [1]
	core.actors[1].beam_grace = 10.0
	core.actors[0].beam_grace = 10.0
	core.actors[0].dash_cd = 0.0
	core.step(
		[Vector2.RIGHT, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO],
		[true, false, false, false]
	)
	_check(core.actors[1].stun > 0.0, "a dash hit stuns the target")
	_check(core.actors[1].carried.is_empty(), "a dash hit knocks one carried spark loose")
	_check(core.actors[0].dash_cd > 0.0, "a dash starts its cooldown")
	_check(core.sparks.size() == 1, "the knocked spark is placed on the field")
	if core.sparks.size() == 1:
		_check(core.sparks[0].lock_seat == 1, "the dropped spark is briefly locked to the victim")
		_check(core.sparks[0].value == 1, "the dropped spark keeps its value")


func _test_beam_hazard() -> void:
	var core = _new_playing()
	core.debug_clear_sparks()
	core.actors[0].pos = Core.CENTER + Vector2(180.0, 0.0)
	core.actors[0].beam_grace = 0.0
	core.actors[0].stun = 0.0
	core.beam_angle = 0.0
	_idle_step(core)
	_check(core.actors[0].stun > 0.0, "the rotating beam stuns a player in its lane")
	_check(core.actors[0].stuns == 1, "beam contact is counted as a stun")
	core.actors[0].carried = [1]
	core.actors[0].beam_grace = 0.0
	core.actors[0].stun = 0.0
	core.beam_angle = 0.0
	_idle_step(core)
	_check(core.actors[0].carried.is_empty(), "a beam hit knocks one carried spark loose")


func _test_round_timing() -> void:
	var core = Core.new()
	core.start_match(7, 1)
	_idle_step(core, 120)
	_check(core.phase == "playing", "countdown ends after exactly 2 seconds")
	_idle_step(core, 1800)
	_check(core.phase == "round_end", "round 1 ends after 30 playing seconds")
	_idle_step(core, 120)
	_check(core.phase == "countdown" and core.round_index == 1, "round 2 countdown begins after the break")
	_idle_step(core, 1800 + 120 + 1800 + 120 + 1800 + 120)
	_check(core.phase == "match_end", "three rounds plus breaks complete the match")


func _test_gold_rush_double() -> void:
	var core = _new_playing(3)
	core.debug_clear_sparks()
	core.round_index = 2
	core.phase = "playing"
	core.round_time = 20.5
	core.actors[0].pos = core.DOCK_POSITIONS[0]
	core.actors[0].carried = [2]
	core.actors[0].beam_grace = 10.0
	_idle_step(core)
	_check(core.actors[0].score == 4, "gold rush doubles a 2-point deposit inside the final 10s")
	_check(core.history_points[2][0] == 4, "the doubled amount is recorded in round 3 history")


func _test_tie_breakers() -> void:
	var core = _new_playing(4)
	for actor in core.actors:
		actor.score = 5
		actor.deposited = 1
		actor.stuns = 1
	core.actors[1].deposited = 2
	_check(core.winner_seat() == 1, "equal scores are broken by more banked sparks")
	core.actors[1].deposited = 1
	core.actors[2].stuns = 0
	_check(core.winner_seat() == 2, "equal score and deposits are broken by fewer stuns")
	core.actors[2].stuns = 1
	_check(core.winner_seat() == 0, "a still-tied order falls back to the lower seat number")


func _test_spawn_rules() -> void:
	var core = _new_playing(5)
	core.debug_clear_sparks()
	core.spawn_timer = 0.0
	for actor in core.actors:
		actor.stun = 99.0
	core.step([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [false, false, false, false])
	_check(core.spawn_counter == 1, "the first scheduled spark is generated")
	_check(core.sparks.size() == 1 and not core.sparks[0].gilded, "the first spark is a normal 1-point spark")
	for i in 400:
		if core.spawn_counter >= 5:
			break
		core.step([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [false, false, false, false])
	_check(core.spawn_counter == 5, "five scheduled sparks are generated in the sample window")
	var gilded_count := 0
	for spark in core.sparks:
		if spark.gilded:
			gilded_count += 1
	_check(gilded_count == 1, "warm glow spawns exactly one gilded spark in the first five")
	_check(core.sparks.size() <= 8, "the field never exceeds eight scheduled sparks")

	var capped = _new_playing(6)
	capped.debug_clear_sparks()
	for actor in capped.actors:
		actor.stun = 99.0
	for i in 900:
		capped.step([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [false, false, false, false])
	_check(capped.sparks.size() <= Core.SPARK_MAX, "spawn generation respects the field cap")


func _test_deterministic_replay() -> void:
	var first = Core.new()
	var second = Core.new()
	first.start_match(991, 4)
	second.start_match(991, 4)
	for tick in 900:
		var moves_a: Array = []
		var dashes_a: Array = []
		var moves_b: Array = []
		var dashes_b: Array = []
		for seat in 4:
			var decision_a: Array = Bots.decide(first, seat)
			var decision_b: Array = Bots.decide(second, seat)
			moves_a.append(decision_a[0])
			dashes_a.append(bool(decision_a[1]))
			moves_b.append(decision_b[0])
			dashes_b.append(bool(decision_b[1]))
		first.step(moves_a, dashes_a)
		second.step(moves_b, dashes_b)
	_check(first.state_digest() == second.state_digest(), "same seed + same inputs produce identical state after 900 ticks")
	_check(first.actors[0].score == second.actors[0].score, "replay scores match")


func _test_full_bot_match() -> void:
	var core = Core.new()
	core.start_match(20261229, 4)
	var ticks := 0
	while core.phase != "match_end" and ticks < 7000:
		var moves: Array = []
		var dashes: Array = []
		for seat in 4:
			var decision: Array = Bots.decide(core, seat)
			moves.append(decision[0])
			dashes.append(bool(decision[1]))
		core.step(moves, dashes)
		ticks += 1
	_check(core.phase == "match_end", "a complete 3-round bot match reaches match_end")
	_check(core.round_index == 2, "the bot match reaches round 3")
	_check(core.total_score()[0] + core.total_score()[1] + core.total_score()[2] + core.total_score()[3] > 0, "the bot match produces banked light")
	print("      full match ticks=%d scores=%s winner=P%d" % [
		ticks,
		str(core.total_score()),
		core.winner_seat() + 1,
	])


func _test_ui_input() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)

	# Warm the synthetic event path after the headless SceneTree gains focus.
	var warm := InputEventKey.new()
	warm.physical_keycode = KEY_0
	warm.pressed = true
	Input.parse_input_event(warm)
	await process_frame
	var warm_up := InputEventKey.new()
	warm_up.physical_keycode = KEY_0
	warm_up.pressed = false
	Input.parse_input_event(warm_up)
	await process_frame

	main.start_match(20261229, 1)
	main.debug_fast_forward(2.2, false)
	_check(main.core.phase == "playing", "live scene reaches play after the 2 second countdown")
	var start_y: float = main.core.actors[0].pos.y
	var w_down := InputEventKey.new()
	w_down.physical_keycode = KEY_W
	w_down.pressed = true
	Input.parse_input_event(w_down)
	await process_frame
	main.debug_fast_forward(0.25, false)
	_check(
		main.core.actors[0].pos.y < start_y - 20.0,
		"real W key moves P1 through the live game scene"
	)
	var w_up := InputEventKey.new()
	w_up.physical_keycode = KEY_W
	w_up.pressed = false
	Input.parse_input_event(w_up)
	await process_frame

	var dash_down := InputEventKey.new()
	dash_down.physical_keycode = KEY_SPACE
	dash_down.pressed = true
	Input.parse_input_event(dash_down)
	await process_frame
	main.debug_fast_forward(0.04, false)
	_check(main.core.actors[0].dash_cd > 0.0, "real Space key starts P1's dash cooldown")
	var dash_up := InputEventKey.new()
	dash_up.physical_keycode = KEY_SPACE
	dash_up.pressed = false
	Input.parse_input_event(dash_up)
	await process_frame

	main.queue_free()
	await process_frame


func _test_input_actions() -> void:
	InputSetup.ensure_actions()
	for action in InputSetup.BINDINGS:
		_check(InputMap.has_action(action), "input action exists: " + action)
	_check(InputSetup.BINDINGS["p4_left"].size() == 2, "P4 has a numpad and laptop key binding")

	# The first synthetic event after this headless SceneTree gains focus is
	# discarded by the engine; warm the input path before checking bindings.
	var warmup := InputEventKey.new()
	warmup.physical_keycode = KEY_0
	warmup.pressed = true
	Input.parse_input_event(warmup)
	await process_frame
	var warmup_up := InputEventKey.new()
	warmup_up.physical_keycode = KEY_0
	warmup_up.pressed = false
	Input.parse_input_event(warmup_up)
	await process_frame

	var p1_event := InputEventKey.new()
	p1_event.physical_keycode = KEY_W
	p1_event.pressed = true
	Input.parse_input_event(p1_event)
	await process_frame
	_check(Input.is_action_pressed("p1_up"), "physical W reaches the P1 up action")
	var p1_up := InputEventKey.new()
	p1_up.physical_keycode = KEY_W
	p1_up.pressed = false
	Input.parse_input_event(p1_up)
	await process_frame
	_check(not Input.is_action_pressed("p1_up"), "releasing W clears the P1 up action")

	var p4_event := InputEventKey.new()
	p4_event.physical_keycode = KEY_F
	p4_event.pressed = true
	Input.parse_input_event(p4_event)
	await process_frame
	_check(Input.is_action_pressed("p4_left"), "F reaches the laptop P4-left alias")
	var p4_up := InputEventKey.new()
	p4_up.physical_keycode = KEY_F
	p4_up.pressed = false
	Input.parse_input_event(p4_up)
	await process_frame
