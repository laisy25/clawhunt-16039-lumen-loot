extends RefCounted
## Deterministic demo opponents. They only read the same public snapshot data
## that a human can see (positions, carried counts, spark values, timers).

const ATTACK_RANGE := 92.0
const AGGRESSIVE_RANGE := 118.0
const STOP_DISTANCE := 5.0


static func decide(core, seat: int) -> Array:
	if core.phase != "playing":
		return [Vector2.ZERO, false]
	var actor: Dictionary = core.actors[seat]
	if float(actor.stun) > 0.0:
		return [Vector2.ZERO, false]

	var opponent = _dash_target(core, seat)
	if not opponent.is_empty() and float(actor.dash_cd) <= 0.0:
		var toward: Vector2 = opponent.pos - actor.pos
		if toward.length_squared() > 0.0:
			return [toward.normalized(), true]

	var goal := _goal(core, seat)
	var delta: Vector2 = goal - actor.pos
	if delta.length() <= STOP_DISTANCE:
		return [Vector2.ZERO, false]
	return [delta.normalized(), false]


static func _dash_target(core, seat: int):
	var actor: Dictionary = core.actors[seat]
	var best = {}
	var best_distance := 100000.0
	var reach := ATTACK_RANGE
	if seat == 2:
		reach = AGGRESSIVE_RANGE
	for other in 4:
		if other == seat:
			continue
		var candidate: Dictionary = core.actors[other]
		if (candidate.carried as Array).is_empty():
			continue
		var distance: float = actor.pos.distance_to(candidate.pos)
		if distance <= reach and distance < best_distance:
			best_distance = distance
			best = candidate
	return best


static func _goal(core, seat: int) -> Vector2:
	var actor: Dictionary = core.actors[seat]
	var carried: Array = actor.carried
	var dock: Vector2 = core.DOCK_POSITIONS[seat]
	if carried.size() >= 2:
		return dock
	if core.sparks.is_empty():
		return dock

	var best_position: Vector2 = dock
	var best_utility: float = -100000.0
	var saver_mode: bool = seat == 3
	for spark in core.sparks:
		if int(spark.lock_seat) == seat and float(spark.lock_time) > 0.0:
			continue
		var distance: float = actor.pos.distance_to(spark.pos)
		var value_weight: float = 130.0
		if seat == 1:
			value_weight = 230.0
		var utility: float = float(int(spark.value)) * value_weight - distance
		if utility > best_utility:
			best_utility = utility
			best_position = spark.pos

	# Seat 3 is the cautious banker: with one spark it heads home once the dock
	# is closer than the next grab. Other seats only bank when both hands are full.
	if saver_mode and carried.size() == 1:
		if actor.pos.distance_to(dock) <= 105.0:
			return dock
		if actor.pos.distance_to(best_position) > actor.pos.distance_to(dock) * 1.65:
			return dock
	return best_position
