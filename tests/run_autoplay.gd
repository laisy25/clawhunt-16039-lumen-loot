extends SceneTree
## Full deterministic four-bot match. Writes a machine-readable result.
## Run: godot --headless --path . --script res://tests/run_autoplay.gd

const Core = preload("res://core.gd")
const Bots = preload("res://bots.gd")

const MAX_TICKS := 7000


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var core = Core.new()
	core.start_match(20261229, 4)
	var ticks := 0
	while core.phase != "match_end" and ticks < MAX_TICKS:
		var moves: Array = []
		var dashes: Array = []
		for seat in 4:
			var decision: Array = Bots.decide(core, seat)
			moves.append(decision[0])
			dashes.append(bool(decision[1]))
		core.step(moves, dashes)
		ticks += 1
	var completed: bool = core.phase == "match_end"
	var scores: Array = core.total_score()
	var report := {
		"description": "Deterministic 4-bot match used as the playability smoke test.",
		"engine": "Godot 4.8-stable",
		"seed": int(core.seed_value),
		"ticks": ticks,
		"seconds": snappedf(float(ticks) / 60.0, 0.001),
		"match_complete": completed,
		"winner_seat": core.winner_seat() + 1 if completed else -1,
		"scores": scores,
		"deposits": [
			int(core.actors[0].deposited),
			int(core.actors[1].deposited),
			int(core.actors[2].deposited),
			int(core.actors[3].deposited),
		],
		"stuns": [
			int(core.actors[0].stuns),
			int(core.actors[1].stuns),
			int(core.actors[2].stuns),
			int(core.actors[3].stuns),
		],
		"round_points": core.history_points.duplicate(true),
		"state_digest": core.state_digest(),
	}
	var path := "res://tests/autoplay-result.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "  ") + "\n")
		file.close()
	print("AUTOPLAY seed=%d ticks=%d seconds=%.3f complete=%s winner=P%d scores=%s" % [
		report.seed,
		report.ticks,
		report.seconds,
		str(completed),
		report.winner_seat if completed else 0,
		str(scores),
	])
	print("AUTOPLAY_RESULT: %s" % ("MATCH_COMPLETE" if completed else "NOT_COMPLETE"))
	quit(0 if completed else 1)
