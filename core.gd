extends RefCounted
## Deterministic 60 Hz rules for LUMEN LOOT.
## The renderer and keyboard/AI input layers only read this state. No physics
## bodies, timers, or rendering code are used inside the simulation.

const TICK_DT := 1.0 / 60.0
const ARENA := Rect2(64.0, 90.0, 1152.0, 560.0)
const MOVE_BOUNDS := Rect2(100.0, 126.0, 1080.0, 488.0)
const CENTER := Vector2(640.0, 370.0)
const DOCK_POSITIONS: Array[Vector2] = [
	Vector2(196.0, 186.0),
	Vector2(1084.0, 186.0),
	Vector2(1084.0, 554.0),
	Vector2(196.0, 554.0),
]
const DOCK_RADIUS := 46.0
const PLAYER_RADIUS := 17.0
const BASE_SPEED := 270.0
const DASH_SPEED := 760.0
const DASH_TIME := 0.16
const DASH_HIT_RADIUS := 43.0
const SPARK_PICKUP_RADIUS := 27.0
const SPARK_MAX := 8
const BEAM_INNER := 70.0
const BEAM_OUTER := 334.0
const BEAM_HALF_WIDTH := 13.0
const COUNTDOWN_TIME := 2.0
const ROUND_END_TIME := 2.0
const STUN_HIT := 0.45
const STUN_BEAM := 0.60
const BEAM_GRACE := 0.9
const SPARK_LOCK := 0.6

const RULES: Array[Dictionary] = [
	{
		"name": "WARM GLOW",
		"subtitle": "Bank 2 sparks at your dock",
		"duration": 30.0,
		"beam_speed": 40.0,
		"spawn_interval": 1.05,
		"gilded_every": 5,
		"final_double": 0.0,
		"dash_cooldown": 2.2,
	},
	{
		"name": "QUICK CURRENT",
		"subtitle": "Faster beam, faster sparks, faster dash",
		"duration": 30.0,
		"beam_speed": 56.0,
		"spawn_interval": 0.88,
		"gilded_every": 4,
		"final_double": 0.0,
		"dash_cooldown": 1.8,
	},
	{
		"name": "GOLD RUSH",
		"subtitle": "Gold every third spark · final 10s scores x2",
		"duration": 30.0,
		"beam_speed": 68.0,
		"spawn_interval": 0.95,
		"gilded_every": 3,
		"final_double": 10.0,
		"dash_cooldown": 2.0,
	},
]

const SPAWN_POINT_COUNT := 8
const SPAWN_RING_RADIUS := 205.0

var phase := "countdown"
var round_index := 0
var round_time := 0.0
var phase_time := 0.0
var tick := 0
var beam_angle := 0.0
var spawn_timer := 0.0
var spawn_counter := 0
var next_spark_id := 1
var seed_value := 0
var rng := RandomNumberGenerator.new()
var actors: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var history_points: Array = [
	[0, 0, 0, 0],
	[0, 0, 0, 0],
	[0, 0, 0, 0],
]


func start_match(match_seed: int, human_seats: int = 1) -> void:
	seed_value = match_seed
	rng = RandomNumberGenerator.new()
	rng.seed = match_seed
	human_seats = clampi(human_seats, 1, 4)
	actors.clear()
	for seat in 4:
		actors.append(_new_actor(seat, seat < human_seats))
	sparks.clear()
	history_points = [
		[0, 0, 0, 0],
		[0, 0, 0, 0],
		[0, 0, 0, 0],
	]
	round_index = 0
	tick = 0
	next_spark_id = 1
	_begin_round()


func _new_actor(seat: int, human: bool) -> Dictionary:
	var dock: Vector2 = DOCK_POSITIONS[seat]
	return {
		"seat": seat,
		"human": human,
		"pos": dock,
		"facing": (CENTER - dock).normalized(),
		"carried": [],
		"score": 0,
		"deposited": 0,
		"stuns": 0,
		"dash_left": 0.0,
		"dash_cd": 0.0,
		"dash_dir": Vector2.RIGHT,
		"dash_hit_done": false,
		"stun": 0.0,
		"beam_grace": 0.0,
	}


func _begin_round() -> void:
	phase = "countdown"
	phase_time = COUNTDOWN_TIME
	round_time = 0.0
	spawn_timer = 0.45
	spawn_counter = 0
	sparks.clear()
	beam_angle = 0.0
	for seat in 4:
		var actor: Dictionary = actors[seat]
		actor.pos = DOCK_POSITIONS[seat]
		actor.facing = (CENTER - DOCK_POSITIONS[seat]).normalized()
		actor.carried = []
		actor.stun = 0.0
		actor.beam_grace = 0.0
		actor.dash_left = 0.0
		actor.dash_cd = 0.0
		actor.dash_hit_done = false


func _rule() -> Dictionary:
	return RULES[round_index]


func step(moves: Array, dashes: Array) -> void:
	if phase == "match_end":
		return
	tick += 1

	if phase == "countdown":
		phase_time -= TICK_DT
		if phase_time <= 0.000001:
			phase = "playing"
			phase_time = 0.0
		return

	if phase == "round_end":
		phase_time -= TICK_DT
		if phase_time <= 0.000001:
			if round_index < 2:
				round_index += 1
				_begin_round()
			else:
				phase = "match_end"
				phase_time = 0.0
		return

	round_time += TICK_DT
	phase_time = round_time
	beam_angle = wrapf(
		beam_angle + deg_to_rad(float(_rule().beam_speed)) * TICK_DT,
		0.0,
		TAU
	)

	for seat in 4:
		_advance_actor(seat, moves, dashes)

	_apply_beam_hits()
	_apply_dash_hits()
	_collect_sparks()
	_advance_spark_locks()
	_bank_at_docks()
	_spawn_sparks()

	if round_time >= float(_rule().duration) - 0.000001:
		_end_round()


func _advance_actor(seat: int, moves: Array, dashes: Array) -> void:
	var actor: Dictionary = actors[seat]
	actor.beam_grace = maxf(0.0, float(actor.beam_grace) - TICK_DT)
	actor.dash_cd = maxf(0.0, float(actor.dash_cd) - TICK_DT)

	if float(actor.stun) > 0.0:
		actor.stun = maxf(0.0, float(actor.stun) - TICK_DT)
		actor.dash_left = 0.0
		return

	var move: Vector2 = Vector2.ZERO
	if seat < moves.size():
		move = moves[seat]
	if move.length_squared() > 1.0:
		move = move.normalized()

	if float(actor.dash_left) > 0.0:
		actor.pos += actor.dash_dir * DASH_SPEED * TICK_DT
		actor.dash_left = maxf(0.0, float(actor.dash_left) - TICK_DT)
	else:
		var wants_dash: bool = seat < dashes.size() and bool(dashes[seat])
		if wants_dash and float(actor.dash_cd) <= 0.0:
			var dash_dir: Vector2 = move
			if dash_dir.length_squared() == 0.0:
				dash_dir = actor.facing
			if dash_dir.length_squared() == 0.0:
				dash_dir = Vector2.RIGHT
			actor.dash_dir = dash_dir.normalized()
			actor.facing = actor.dash_dir
			actor.dash_left = DASH_TIME
			actor.dash_cd = float(_rule().dash_cooldown)
			actor.dash_hit_done = false
			actor.pos += actor.dash_dir * DASH_SPEED * TICK_DT
			actor.dash_left = maxf(0.0, float(actor.dash_left) - TICK_DT)
		else:
			actor.pos += move * BASE_SPEED * TICK_DT
			if move.length_squared() > 0.0:
				actor.facing = move.normalized()

	actor.pos.x = clampf(actor.pos.x, MOVE_BOUNDS.position.x, MOVE_BOUNDS.end.x)
	actor.pos.y = clampf(actor.pos.y, MOVE_BOUNDS.position.y, MOVE_BOUNDS.end.y)


func _apply_beam_hits() -> void:
	var direction := Vector2.from_angle(beam_angle)
	var a1: Vector2 = CENTER + direction * BEAM_INNER
	var a2: Vector2 = CENTER + direction * BEAM_OUTER
	var b1: Vector2 = CENTER - direction * BEAM_INNER
	var b2: Vector2 = CENTER - direction * BEAM_OUTER
	for seat in 4:
		var actor: Dictionary = actors[seat]
		if float(actor.stun) > 0.0 or float(actor.beam_grace) > 0.0:
			continue
		var p: Vector2 = actor.pos
		var closest_a := Geometry2D.get_closest_point_to_segment(p, a1, a2)
		var closest_b := Geometry2D.get_closest_point_to_segment(p, b1, b2)
		var distance: float = minf(p.distance_to(closest_a), p.distance_to(closest_b))
		if distance <= BEAM_HALF_WIDTH + PLAYER_RADIUS:
			_apply_stun(actor, STUN_BEAM)
			actor.beam_grace = BEAM_GRACE
			_drop_one(actor)


func _apply_dash_hits() -> void:
	for seat in 4:
		var attacker: Dictionary = actors[seat]
		if float(attacker.dash_left) <= 0.0 or bool(attacker.dash_hit_done):
			continue
		if float(attacker.stun) > 0.0:
			continue
		for other in 4:
			if other == seat:
				continue
			var target: Dictionary = actors[other]
			if attacker.pos.distance_to(target.pos) <= DASH_HIT_RADIUS:
				attacker.dash_hit_done = true
				_apply_stun(target, STUN_HIT)
				target.dash_left = 0.0
				_drop_one(target)
				break


func _apply_stun(actor: Dictionary, duration: float) -> void:
	if float(actor.stun) <= 0.0:
		actor.stuns = int(actor.stuns) + 1
	actor.stun = maxf(float(actor.stun), duration)
	actor.dash_left = 0.0


func _drop_one(actor: Dictionary) -> void:
	var carried: Array = actor.carried
	if carried.is_empty():
		return
	var value: int = int(carried.pop_back())
	var seat: int = int(actor.seat)
	var side := Vector2.from_angle(TAU * float(seat) / 4.0) * 16.0
	var p: Vector2 = actor.pos + side
	p.x = clampf(p.x, MOVE_BOUNDS.position.x, MOVE_BOUNDS.end.x)
	p.y = clampf(p.y, MOVE_BOUNDS.position.y, MOVE_BOUNDS.end.y)
	_spawn_spark(p, value, value > 1, seat, SPARK_LOCK)


func _collect_sparks() -> void:
	for index in range(sparks.size() - 1, -1, -1):
		var spark: Dictionary = sparks[index]
		for seat in 4:
			var actor: Dictionary = actors[seat]
			if float(actor.stun) > 0.0:
				continue
			if (actor.carried as Array).size() >= 2:
				continue
			if float(spark.lock_time) > 0.0 and int(spark.lock_seat) == seat:
				continue
			if actor.pos.distance_to(spark.pos) <= SPARK_PICKUP_RADIUS:
				actor.carried.append(int(spark.value))
				sparks.remove_at(index)
				break


func _advance_spark_locks() -> void:
	for spark in sparks:
		spark.age = float(spark.age) + TICK_DT
		var lock_time: float = float(spark.lock_time) - TICK_DT
		spark.lock_time = maxf(0.0, lock_time)
		if float(spark.lock_time) == 0.0:
			spark.lock_seat = -1


func _bank_at_docks() -> void:
	var double_active: bool = false
	var final_double: float = float(_rule().final_double)
	if final_double > 0.0:
		double_active = float(_rule().duration) - round_time <= final_double + 0.0001
	for seat in 4:
		var actor: Dictionary = actors[seat]
		if float(actor.stun) > 0.0 or (actor.carried as Array).is_empty():
			continue
		if actor.pos.distance_to(DOCK_POSITIONS[seat]) > DOCK_RADIUS:
			continue
		var raw_value := 0
		var count := 0
		for value in actor.carried:
			raw_value += int(value)
			count += 1
		var earned := raw_value * (2 if double_active else 1)
		actor.score = int(actor.score) + earned
		actor.deposited = int(actor.deposited) + count
		history_points[round_index][seat] += earned
		actor.carried = []


func _spawn_sparks() -> void:
	spawn_timer -= TICK_DT
	if spawn_timer > 0.0:
		return
	spawn_timer += float(_rule().spawn_interval)
	if sparks.size() >= SPARK_MAX:
		return
	spawn_counter += 1
	var gilded: bool = spawn_counter % int(_rule().gilded_every) == 0
	var position: Vector2 = _pick_spawn_position()
	_spawn_spark(position, 2 if gilded else 1, gilded, -1, 0.0)


func _pick_spawn_position() -> Vector2:
	var candidate: Vector2 = CENTER
	for attempt in 8:
		var index: int = rng.randi_range(0, SPAWN_POINT_COUNT - 1)
		candidate = CENTER + Vector2.from_angle(
			TAU * (float(index) + 0.5) / float(SPAWN_POINT_COUNT)
		) * SPAWN_RING_RADIUS
		var occupied := false
		for spark in sparks:
			if candidate.distance_to(spark.pos) < 34.0:
				occupied = true
				break
		if not occupied:
			return candidate
	return candidate


func _spawn_spark(
	position: Vector2,
	value: int,
	gilded: bool,
	lock_seat: int,
	lock_time: float
) -> Dictionary:
	var spark := {
		"id": next_spark_id,
		"pos": position,
		"value": value,
		"gilded": gilded,
		"age": 0.0,
		"lock_seat": lock_seat,
		"lock_time": lock_time,
	}
	next_spark_id += 1
	sparks.append(spark)
	return spark


func _end_round() -> void:
	phase = "round_end"
	phase_time = ROUND_END_TIME
	for actor in actors:
		actor.dash_left = 0.0


func debug_spawn_spark(
	position: Vector2,
	value: int = 1,
	gilded: bool = false
) -> Dictionary:
	return _spawn_spark(position, value, gilded, -1, 0.0)


func debug_clear_sparks() -> void:
	sparks.clear()


func debug_set_playing() -> void:
	phase = "playing"
	phase_time = 0.0
	round_time = 0.0
	phase_time = 0.0


func total_score() -> Array:
	var values: Array = []
	for actor in actors:
		values.append(int(actor.score))
	return values


func round_rankings() -> Array:
	var seats: Array = [0, 1, 2, 3]
	seats.sort_custom(func(a: int, b: int) -> bool:
		var actor_a: Dictionary = actors[a]
		var actor_b: Dictionary = actors[b]
		if int(actor_a.score) != int(actor_b.score):
			return int(actor_a.score) > int(actor_b.score)
		if int(actor_a.deposited) != int(actor_b.deposited):
			return int(actor_a.deposited) > int(actor_b.deposited)
		if int(actor_a.stuns) != int(actor_b.stuns):
			return int(actor_a.stuns) < int(actor_b.stuns)
		return a < b
	)
	return seats


func winner_seat() -> int:
	return int(round_rankings()[0])


func time_remaining() -> float:
	return maxf(0.0, float(_rule().duration) - round_time)


func snapshot() -> Dictionary:
	var actor_rows: Array = []
	for actor in actors:
		actor_rows.append({
			"seat": int(actor.seat),
			"human": bool(actor.human),
			"pos": [actor.pos.x, actor.pos.y],
			"carried": (actor.carried as Array).duplicate(),
			"score": int(actor.score),
			"deposited": int(actor.deposited),
			"stuns": int(actor.stuns),
			"dash_left": float(actor.dash_left),
			"dash_cd": float(actor.dash_cd),
			"stun": float(actor.stun),
			"beam_grace": float(actor.beam_grace),
		})
	var spark_rows: Array = []
	for spark in sparks:
		spark_rows.append({
			"id": int(spark.id),
			"pos": [spark.pos.x, spark.pos.y],
			"value": int(spark.value),
			"gilded": bool(spark.gilded),
			"age": float(spark.age),
			"lock_seat": int(spark.lock_seat),
			"lock_time": float(spark.lock_time),
		})
	return {
		"phase": phase,
		"round_index": round_index,
		"round_time": round_time,
		"phase_time": phase_time,
		"tick": tick,
		"beam_angle": beam_angle,
		"spawn_timer": spawn_timer,
		"spawn_counter": spawn_counter,
		"next_spark_id": next_spark_id,
		"seed": seed_value,
		"rng_state": rng.state,
		"actors": actor_rows,
		"sparks": spark_rows,
		"history_points": (history_points as Array).duplicate(true),
	}


func state_digest() -> String:
	return JSON.stringify(snapshot()).sha256_text()
