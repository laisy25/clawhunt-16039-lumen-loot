extends Node2D
## LUMEN LOOT — playable 2–4 player local party game prototype.
## The screen is drawn entirely from code so the project has no image, audio,
## or font asset dependencies.

const Core = preload("res://core.gd")
const Bots = preload("res://bots.gd")
const InputSetup = preload("res://input_setup.gd")

const MATCH_SEED := 20261229
const TICK_DT := 1.0 / 60.0
const SAVE_NOTE := "prototype slice"

const COL_BG := Color(0.031, 0.043, 0.078)
const COL_BG2 := Color(0.052, 0.071, 0.122)
const COL_PANEL := Color(0.071, 0.094, 0.153)
const COL_PANEL2 := Color(0.098, 0.129, 0.204)
const COL_TEXT := Color(0.957, 0.945, 0.875)
const COL_MUTED := Color(0.557, 0.620, 0.733)
const COL_GOLD := Color(1.0, 0.819, 0.392)
const COL_RED := Color(1.0, 0.302, 0.345)
const SEAT_COLORS := [
	Color(0.345, 0.898, 0.878),
	Color(1.0, 0.408, 0.478),
	Color(1.0, 0.804, 0.412),
	Color(0.537, 0.918, 0.592),
]

var screen := "title"
var core
var human_count := 1
var paused := false
var accumulator := 0.0
var dash_prev: Array[bool] = [false, false, false, false]
var anim_time := 0.0
var font: Font
var debug_autoplay := false


func _ready() -> void:
	font = ThemeDB.fallback_font
	InputSetup.ensure_actions()
	queue_redraw()


func _process(delta: float) -> void:
	anim_time += delta
	if screen == "game" and not paused:
		accumulator += minf(delta, 0.25)
		var steps := 0
		while accumulator >= TICK_DT and steps < 12:
			accumulator -= TICK_DT
			_step_once()
			steps += 1
			if core.phase == "match_end":
				screen = "match_end"
				break
	queue_redraw()


func _step_once() -> void:
	if core == null:
		return
	var moves: Array = []
	var dashes: Array = []
	for seat in 4:
		if debug_autoplay or seat >= human_count:
			var decision: Array = Bots.decide(core, seat)
			moves.append(decision[0])
			dashes.append(bool(decision[1]))
		else:
			var inp: Array = InputSetup.read_human(seat)
			var pressed: bool = bool(inp[1])
			moves.append(inp[0])
			dashes.append(pressed and not dash_prev[seat])
			dash_prev[seat] = pressed
	core.step(moves, dashes)


func start_match(match_seed: int = MATCH_SEED, humans: int = -1) -> void:
	if humans > 0:
		human_count = clampi(humans, 1, 4)
	core = Core.new()
	core.start_match(match_seed, human_count)
	paused = false
	accumulator = 0.0
	dash_prev = [false, false, false, false]
	screen = "game"
	queue_redraw()


func _to_title() -> void:
	screen = "title"
	paused = false
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.keycode
	if screen == "title":
		if key >= KEY_1 and key <= KEY_4:
			human_count = key - KEY_1 + 1
			queue_redraw()
		elif key == KEY_ENTER:
			start_match(MATCH_SEED, human_count)
	elif screen == "game":
		if key == KEY_P:
			paused = not paused
			queue_redraw()
		elif key == KEY_R:
			start_match(MATCH_SEED, human_count)
		elif key == KEY_ESCAPE:
			_to_title()
	elif screen == "match_end":
		if key == KEY_R:
			start_match(MATCH_SEED, human_count)
		elif key == KEY_ESCAPE:
			_to_title()


func debug_fast_forward(seconds: float, autoplay: bool = true) -> void:
	debug_autoplay = autoplay
	var ticks: int = int(round(seconds / TICK_DT))
	for i in ticks:
		if core == null or core.phase == "match_end":
			break
		_step_once()
	debug_autoplay = false
	if core != null and core.phase == "match_end":
		screen = "match_end"
	queue_redraw()


func debug_show_countdown() -> void:
	if core != null:
		screen = "game"
		core.phase = "countdown"
		core.phase_time = 2.0
		queue_redraw()


func _draw() -> void:
	if screen == "title":
		_draw_title()
		return
	if screen == "game" or screen == "match_end":
		_draw_game()
		if paused and screen == "game":
			_draw_pause_overlay()
		if screen == "match_end":
			_draw_match_end_overlay()


# ---------------------------------------------------------------------------
# Shared drawing helpers
# ---------------------------------------------------------------------------

func _alpha(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, alpha)


func _panel(
	rect: Rect2,
	color: Color,
	border: Color = Color(0, 0, 0, 0),
	radius: int = 16,
	border_width: int = 2
) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.border_width_left = border_width
	box.border_width_top = border_width
	box.border_width_right = border_width
	box.border_width_bottom = border_width
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius
	box.anti_aliasing = true
	draw_style_box(box, rect)


func _text(x: float, baseline: float, text: String, size: int, color: Color) -> void:
	draw_string(font, Vector2(x, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _ctext(
	center_x: float,
	baseline: float,
	text: String,
	size: int,
	color: Color,
	shadow: bool = false
) -> void:
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if shadow:
		draw_string(
			font,
			Vector2(center_x - width * 0.5 + 2.0, baseline + 2.0),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			size,
			Color(0.0, 0.0, 0.0, 0.42)
		)
	draw_string(
		font,
		Vector2(center_x - width * 0.5, baseline),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		size,
		color
	)


func _rtext(right_x: float, baseline: float, text: String, size: int, color: Color) -> void:
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(
		font,
		Vector2(right_x - width, baseline),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		size,
		color
	)


func _diamond(center: Vector2, radius: float, fill: Color, outline: Color = Color(1, 1, 1, 0.45)) -> void:
	var points := PackedVector2Array([
		center + Vector2(0.0, -radius),
		center + Vector2(radius, 0.0),
		center + Vector2(0.0, radius),
		center + Vector2(-radius, 0.0),
	])
	draw_colored_polygon(points, fill)
	var closed := PackedVector2Array([
		points[0], points[1], points[2], points[3], points[0],
	])
	draw_polyline(closed, outline, 1.5, true)


func _draw_background() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), COL_BG)
	for x in range(0, 1281, 64):
		draw_line(Vector2(x, 0), Vector2(x, 720), Color(0.35, 0.48, 0.70, 0.035), 1.0)
	for y in range(0, 721, 64):
		draw_line(Vector2(0, y), Vector2(1280, y), Color(0.35, 0.48, 0.70, 0.035), 1.0)
	draw_circle(Vector2(640, 350), 360, Color(0.10, 0.18, 0.38, 0.12))
	draw_circle(Vector2(170, 660), 210, Color(0.34, 0.16, 0.28, 0.08))
	draw_circle(Vector2(1120, 80), 220, Color(0.10, 0.28, 0.30, 0.08))


# ---------------------------------------------------------------------------
# Title
# ---------------------------------------------------------------------------

func _draw_title() -> void:
	_draw_background()
	_draw_title_sweep()
	_ctext(640, 119, "A 1–4 PLAYER LOCAL PARTY GAME", 15, COL_MUTED)
	_ctext(640, 208, "LUMEN LOOT", 86, COL_TEXT, true)
	_ctext(
		640,
		252,
		"Bank the sparks. Break the leader. Stay out of the light.",
		20,
		COL_MUTED
	)

	for seat in 4:
		var color: Color = SEAT_COLORS[seat]
		var rect := Rect2(240.0 + float(seat) * 205.0, 294.0, 185.0, 150.0)
		var is_human: bool = seat < human_count
		_panel(
			rect,
			_alpha(color, 0.11 if is_human else 0.035),
			_alpha(color, 0.82 if is_human else 0.22),
			16,
			2 if is_human else 1
		)
		_ctext(rect.position.x + 92.5, 347.0, str(seat + 1), 52, _alpha(color, 0.92), true)
		_ctext(rect.position.x + 92.5, 385.0, "HUMAN" if is_human else "BOT", 16, COL_TEXT if is_human else COL_MUTED)
		_ctext(rect.position.x + 92.5, 412.0, "SEAT %d" % (seat + 1), 13, _alpha(color, 0.82))

	_ctext(640, 483, "Press 1–4 to choose human seats, then ENTER to start", 20, COL_TEXT)

	_panel(Rect2(170.0, 510.0, 940.0, 154.0), COL_PANEL, COL_PANEL2, 18, 1)
	var left_x := 206.0
	var right_x := 620.0
	_text(left_x, 548.0, "P1  W A S D  ·  SPACE burst", 17, SEAT_COLORS[0])
	_text(left_x, 582.0, "P2  ARROW KEYS  ·  ENTER burst", 17, SEAT_COLORS[1])
	_text(right_x, 548.0, "P3  I J K L  ·  U burst", 17, SEAT_COLORS[2])
	_text(right_x, 582.0, "P4  NUMPAD 8456  ·  0 burst", 17, SEAT_COLORS[3])
	_text(right_x + 322.0, 582.0, "or T F G H  ·  V", 14, COL_MUTED)
	draw_line(Vector2(206.0, 604.0), Vector2(1074.0, 604.0), COL_PANEL2, 1.0)
	_ctext(640, 636.0, "P  pause   ·   R  restart   ·   ESC  title", 14, COL_MUTED)

	_ctext(640, 694.0, "Three 30-second rounds. Most light banked wins.", 14, COL_MUTED)


func _draw_title_sweep() -> void:
	var direction := Vector2.from_angle(anim_time * 0.28)
	for sign in [-1, 1]:
		var arm := direction * float(sign)
		var from: Vector2 = Vector2(640, 350) + arm * 170.0
		var to: Vector2 = Vector2(640, 350) + arm * 470.0
		draw_line(from, to, _alpha(COL_GOLD, 0.035), 20.0, true)
	draw_circle(Vector2(640, 350), 114, Color(0.99, 0.82, 0.42, 0.035))
	for i in 9:
		var angle: float = anim_time * 0.08 + TAU * float(i) / 9.0
		var p: Vector2 = Vector2(640, 350) + Vector2.from_angle(angle) * (260.0 + float(i % 3) * 42.0)
		draw_circle(p, 2.5, Color(1.0, 0.85, 0.52, 0.16))


# ---------------------------------------------------------------------------
# Game board
# ---------------------------------------------------------------------------

func _draw_game() -> void:
	_draw_background()
	_draw_top_bar()
	_draw_arena()
	_draw_beam()
	_draw_docks()
	_draw_sparks()
	_draw_actors()
	_draw_footer()
	if core.phase == "countdown":
		_draw_countdown_overlay()
	elif core.phase == "round_end":
		_draw_round_end_overlay()


func _draw_top_bar() -> void:
	draw_rect(Rect2(0, 0, 1280, 88), COL_PANEL)
	draw_line(Vector2(0, 88), Vector2(1280, 88), Color(0.21, 0.29, 0.45, 0.75), 1.0)
	if core == null:
		return
	var rule: Dictionary = Core.RULES[core.round_index]
	_text(28, 25, "ROUND %d / 3" % (core.round_index + 1), 15, COL_MUTED)
	_text(28, 55, String(rule.name), 28, COL_TEXT)
	_text(252, 55, String(rule.subtitle), 15, COL_MUTED)

	var remaining: float = core.time_remaining()
	var double_active: bool = float(rule.final_double) > 0.0 and remaining <= float(rule.final_double) + 0.0001
	if core.phase == "countdown":
		_text(588, 22, "TIME", 12, COL_MUTED)
		_ctext(640, 60, "READY", 30, COL_TEXT)
	else:
		_text(588, 22, "DOUBLE POINTS" if double_active else "TIME", 12, COL_GOLD if double_active else COL_MUTED)
		_ctext(640, 60, "%.1f" % remaining, 36, COL_GOLD if double_active else COL_TEXT)

	for seat in 4:
		var color: Color = SEAT_COLORS[seat]
		var x: float = 834.0 + float(seat) * 100.0
		var rect := Rect2(x, 13.0, 94.0, 61.0)
		_panel(rect, _alpha(color, 0.11), _alpha(color, 0.48), 12, 1)
		_text(x + 9.0, 35.0, "P%d" % (seat + 1), 14, _alpha(color, 0.95))
		_text(x + 9.0, 61.0, str(int(core.actors[seat].score)), 25, COL_TEXT)


func _draw_arena() -> void:
	draw_rect(Core.ARENA, Color(0.043, 0.063, 0.110))
	draw_rect(Core.ARENA, Color(0.17, 0.25, 0.42), false, 2.0)
	for x in range(64, 1217, 72):
		draw_line(Vector2(x, 90), Vector2(x, 650), Color(0.35, 0.48, 0.72, 0.035), 1.0)
	for y in range(90, 651, 70):
		draw_line(Vector2(64, y), Vector2(1216, y), Color(0.35, 0.48, 0.72, 0.035), 1.0)
	for radius in [100, 205, 310]:
		draw_arc(Core.CENTER, float(radius), 0.0, TAU, 76, Color(0.54, 0.68, 0.90, 0.065), 1.5, true)
	for i in 8:
		var p: Vector2 = Core.CENTER + Vector2.from_angle(TAU * (float(i) + 0.5) / 8.0) * Core.SPAWN_RING_RADIUS
		draw_arc(p, 22.0, 0.0, TAU, 24, Color(0.58, 0.68, 0.86, 0.07), 1.0, true)


func _draw_beam() -> void:
	if core == null:
		return
	var direction: Vector2 = Vector2.from_angle(core.beam_angle)
	var pulse: float = 0.5 + 0.5 * sin(anim_time * 5.0)
	var double_active: bool = (
		float(Core.RULES[core.round_index].final_double) > 0.0
		and core.time_remaining() <= float(Core.RULES[core.round_index].final_double) + 0.0001
	)
	var beam_color: Color = COL_RED if double_active else COL_GOLD
	for sign in [-1, 1]:
		var arm: Vector2 = direction * float(sign)
		var from: Vector2 = Core.CENTER + arm * Core.BEAM_INNER
		var to: Vector2 = Core.CENTER + arm * Core.BEAM_OUTER
		draw_line(from, to, _alpha(beam_color, 0.10 + 0.03 * pulse), 32.0, true)
		draw_line(from, to, _alpha(beam_color, 0.22 + 0.05 * pulse), 11.0, true)
		draw_line(from, to, Color(1.0, 1.0, 1.0, 0.52), 2.0, true)
		draw_circle(to, 5.0, _alpha(beam_color, 0.50))
		for step in 5:
			var t: float = float(step + 1) / 6.0
			draw_circle(from.lerp(to, t), 3.0, _alpha(COL_BG, 0.70))
	draw_circle(Core.CENTER, 45.0, COL_BG2)
	draw_arc(Core.CENTER, 45.0, 0.0, TAU, 50, _alpha(beam_color, 0.75), 3.0, true)
	draw_arc(Core.CENTER, 28.0, 0.0, TAU, 40, _alpha(beam_color, 0.35), 1.5, true)
	draw_circle(Core.CENTER, 11.0 + 2.0 * sin(anim_time * 4.0), _alpha(beam_color, 0.85))


func _draw_docks() -> void:
	for seat in 4:
		var color: Color = SEAT_COLORS[seat]
		var dock: Vector2 = Core.DOCK_POSITIONS[seat]
		draw_circle(dock, 55.0, _alpha(color, 0.055))
		draw_circle(dock, 43.0, COL_PANEL2)
		draw_arc(dock, 43.0, 0.0, TAU, 56, _alpha(color, 0.64), 3.0, true)
		draw_arc(dock, 34.0, 0.0, TAU, 48, _alpha(color, 0.22), 1.0, true)
		_ctext(dock.x, dock.y + 8.0, "P%d" % (seat + 1), 25, _alpha(color, 0.92))
		_ctext(dock.x, dock.y + 66.0, "HOME", 11, _alpha(color, 0.48))


func _draw_sparks() -> void:
	if core == null:
		return
	for spark in core.sparks:
		var p: Vector2 = spark.pos
		var pulse: float = 0.5 + 0.5 * sin(anim_time * 4.5 + float(spark.id))
		var locked_seat: int = int(spark.lock_seat)
		if locked_seat >= 0 and float(spark.lock_time) > 0.0:
			draw_arc(p, 19.0, 0.0, TAU, 28, _alpha(SEAT_COLORS[locked_seat], 0.55), 2.0, true)
		if bool(spark.gilded):
			draw_circle(p, 18.0 + 2.5 * pulse, Color(1.0, 0.81, 0.39, 0.10))
			_diamond(p, 11.0, COL_GOLD)
			draw_arc(p, 14.5, 0.0, TAU, 28, Color(1.0, 0.90, 0.60, 0.45), 1.0, true)
		else:
			draw_circle(p, 15.0 + 1.5 * pulse, Color(0.75, 0.91, 1.0, 0.08))
			draw_circle(p, 8.0, Color(0.92, 0.97, 1.0))
			draw_circle(p, 4.0, Color(1.0, 0.98, 0.88))
			draw_arc(p, 12.0, 0.0, TAU, 24, Color(0.70, 0.88, 1.0, 0.34), 1.0, true)


func _draw_actors() -> void:
	if core == null:
		return
	for actor in core.actors:
		var seat: int = int(actor.seat)
		var color: Color = SEAT_COLORS[seat]
		var pos: Vector2 = actor.pos
		if float(actor.dash_left) > 0.0:
			for trail in 3:
				var trail_pos: Vector2 = pos - actor.dash_dir * (16.0 + float(trail) * 10.0)
				draw_circle(trail_pos, 13.0 - float(trail) * 3.0, _alpha(color, 0.17 - float(trail) * 0.04))
		draw_circle(pos + Vector2(0, 6), 23.0, Color(0.0, 0.0, 0.0, 0.30))
		draw_circle(pos, 30.0, _alpha(color, 0.10))
		draw_circle(pos, 20.0, color if float(actor.stun) <= 0.0 else _alpha(color, 0.68))
		draw_arc(pos, 20.0, 0.0, TAU, 40, COL_BG, 3.0, true)
		draw_line(pos + actor.facing * 20.0, pos + actor.facing * 31.0, _alpha(COL_TEXT, 0.88), 3.0, true)
		_ctext(pos.x, pos.y + 7.0, str(seat + 1), 18, COL_BG)
		if float(actor.stun) > 0.0:
			for star in 2:
				var angle: float = anim_time * 7.0 + float(star) * PI
				var star_pos: Vector2 = pos + Vector2(cos(angle) * 22.0, -27.0 + sin(angle) * 6.0)
				draw_circle(star_pos, 3.0, COL_TEXT)
		var carried: Array = actor.carried
		var count: int = carried.size()
		for i in count:
			var pip: Vector2 = pos + Vector2((float(i) - float(count - 1) * 0.5) * 14.0, -36.0)
			if int(carried[i]) > 1:
				_diamond(pip, 6.0, COL_GOLD)
			else:
				draw_circle(pip, 5.0, COL_TEXT)
				draw_arc(pip, 7.0, 0.0, TAU, 16, _alpha(color, 0.8), 1.0, true)


func _draw_footer() -> void:
	draw_rect(Rect2(0, 650, 1280, 70), COL_BG2)
	draw_line(Vector2(0, 650), Vector2(1280, 650), Color(0.18, 0.25, 0.40, 0.75), 1.0)
	_text(28, 689, "P  pause   ·   R  restart   ·   ESC  title", 15, COL_MUTED)
	_ctext(640, 689, "Burst knocks one spark loose  ·  Bank at your HOME dock", 15, COL_TEXT)
	_rtext(1252, 689, "3 × 30s", 15, COL_MUTED)


# ---------------------------------------------------------------------------
# Overlays
# ---------------------------------------------------------------------------

func _draw_countdown_overlay() -> void:
	draw_rect(Rect2(0, 88, 1280, 562), Color(0.01, 0.02, 0.05, 0.28))
	var rect := Rect2(410.0, 236.0, 460.0, 236.0)
	_panel(rect, _alpha(COL_PANEL, 0.97), Color(0.29, 0.40, 0.62, 0.8), 20, 2)
	var rule: Dictionary = Core.RULES[core.round_index]
	_ctext(640, 280, "ROUND %d / 3" % (core.round_index + 1), 16, COL_MUTED)
	_ctext(640, 323, String(rule.name), 36, COL_TEXT, true)
	_ctext(640, 354, String(rule.subtitle), 15, COL_MUTED)
	var countdown: int = maxi(1, int(ceil(core.phase_time)))
	_ctext(640, 432, str(countdown), 78, COL_GOLD, true)


func _draw_round_end_overlay() -> void:
	draw_rect(Rect2(0, 88, 1280, 562), Color(0.01, 0.02, 0.05, 0.38))
	var rect := Rect2(340.0, 198.0, 600.0, 310.0)
	_panel(rect, _alpha(COL_PANEL, 0.97), Color(0.29, 0.40, 0.62, 0.8), 20, 2)
	_ctext(640, 245, "ROUND %d COMPLETE" % (core.round_index + 1), 17, COL_MUTED)
	_ctext(640, 288, "Score carries to the next round", 24, COL_TEXT, true)
	var points: Array = core.history_points[core.round_index]
	for seat in 4:
		var color: Color = SEAT_COLORS[seat]
		var y: float = 335.0 + float(seat) * 38.0
		draw_circle(Vector2(408.0, y - 8.0), 5.0, color)
		_text(424.0, y, "P%d" % (seat + 1), 20, color)
		_rtext(760.0, y, "+%d this round" % int(points[seat]), 19, COL_TEXT)
		_rtext(886.0, y, "total %d" % int(core.actors[seat].score), 15, COL_MUTED)
	_ctext(640, 486, "Next round starts automatically", 13, COL_MUTED)


func _draw_pause_overlay() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.01, 0.02, 0.05, 0.64))
	var rect := Rect2(430.0, 252.0, 420.0, 196.0)
	_panel(rect, COL_PANEL, Color(0.31, 0.43, 0.65, 0.85), 20, 2)
	_ctext(640, 306, "PAUSED", 48, COL_TEXT, true)
	_ctext(640, 346, "Press P to resume", 18, COL_MUTED)
	_ctext(640, 391, "R  restart     ·     ESC  title", 16, COL_GOLD)


func _draw_match_end_overlay() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.01, 0.02, 0.05, 0.73))
	var rect := Rect2(300.0, 94.0, 680.0, 532.0)
	_panel(rect, COL_PANEL, Color(0.34, 0.46, 0.67, 0.9), 22, 2)
	var winner: int = core.winner_seat()
	var winner_color: Color = SEAT_COLORS[winner]
	_ctext(640, 138, "MATCH COMPLETE", 16, COL_MUTED)
	_ctext(640, 199, "P%d WINS" % (winner + 1), 56, winner_color, true)
	_ctext(640, 229, "%d total light banked" % int(core.actors[winner].score), 18, COL_MUTED)

	# Column headings.
	_text(352, 276, "SEAT", 13, COL_MUTED)
	_ctext(554, 276, "R1", 13, COL_MUTED)
	_ctext(634, 276, "R2", 13, COL_MUTED)
	_ctext(714, 276, "R3", 13, COL_MUTED)
	_rtext(916, 276, "TOTAL", 13, COL_MUTED)
	draw_line(Vector2(344, 288), Vector2(936, 288), COL_PANEL2, 1.0)

	var order: Array = core.round_rankings()
	for row in 4:
		var seat: int = int(order[row])
		var color: Color = SEAT_COLORS[seat]
		var y: float = 328.0 + float(row) * 47.0
		if row == 0:
			_panel(
				Rect2(334.0, y - 29.0, 612.0, 40.0),
				_alpha(color, 0.08),
				_alpha(color, 0.34),
				10,
				1
			)
		draw_circle(Vector2(358.0, y - 8.0), 7.0, color)
		_ctext(520.0, y, "P%d" % (seat + 1), 20, color)
		_ctext(554.0, y, str(int(core.history_points[0][seat])), 18, COL_TEXT)
		_ctext(634.0, y, str(int(core.history_points[1][seat])), 18, COL_TEXT)
		_ctext(714.0, y, str(int(core.history_points[2][seat])), 18, COL_TEXT)
		_rtext(916.0, y, str(int(core.actors[seat].score)), 24, COL_TEXT)

	_ctext(640, 524, "Tie-break: more banked sparks, then fewer stuns, then seat order.", 13, COL_MUTED)
	draw_line(Vector2(390, 544), Vector2(890, 544), COL_PANEL2, 1.0)
	_ctext(640, 575, "R — REMATCH        ESC — TITLE", 17, COL_GOLD)
	_ctext(640, 604, "Seed %d  ·  three rounds" % int(core.seed_value), 12, COL_MUTED)
