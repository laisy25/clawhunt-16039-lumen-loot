extends RefCounted
## Runtime input map. Physical key codes keep WASD/arrow positions stable across
## keyboard layouts. P4 has both numpad and a laptop-friendly alternate cluster.

const BINDINGS: Dictionary = {
	"p1_left": [KEY_A],
	"p1_right": [KEY_D],
	"p1_up": [KEY_W],
	"p1_down": [KEY_S],
	"p1_dash": [KEY_SPACE],
	"p2_left": [KEY_LEFT],
	"p2_right": [KEY_RIGHT],
	"p2_up": [KEY_UP],
	"p2_down": [KEY_DOWN],
	"p2_dash": [KEY_ENTER],
	"p3_left": [KEY_J],
	"p3_right": [KEY_L],
	"p3_up": [KEY_I],
	"p3_down": [KEY_K],
	"p3_dash": [KEY_U],
	"p4_left": [KEY_KP_4, KEY_F],
	"p4_right": [KEY_KP_6, KEY_H],
	"p4_up": [KEY_KP_8, KEY_T],
	"p4_down": [KEY_KP_5, KEY_G],
	"p4_dash": [KEY_KP_0, KEY_V],
}


static func ensure_actions() -> void:
	for action in BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		if InputMap.action_get_events(action).is_empty():
			for key in BINDINGS[action]:
				var event := InputEventKey.new()
				event.physical_keycode = key
				InputMap.action_add_event(action, event)


static func read_human(seat: int) -> Array:
	var prefix := "p%d_" % (seat + 1)
	var move := Vector2(
		float(Input.is_action_pressed(prefix + "right")) - float(Input.is_action_pressed(prefix + "left")),
		float(Input.is_action_pressed(prefix + "down")) - float(Input.is_action_pressed(prefix + "up"))
	)
	return [move, Input.is_action_pressed(prefix + "dash")]
