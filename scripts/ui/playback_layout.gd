extends RefCounted

const STYLE := preload("res://assets/themes/playback.tres")
const BUTTON_SIZE := Vector2(136, 64)
const GAP := 10
const SPEED_GROUP := &"playback_speed"


static func style_button(button: Button) -> void:
	button.theme = STYLE
	button.custom_minimum_size = BUTTON_SIZE
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func is_touch_bar_shown(node: Node) -> bool:
	var tree := node.get_tree()
	if tree == null:
		return false
	var mobile := tree.root.get_node_or_null("MobileInput")
	if not is_instance_valid(mobile) or not mobile.enabled:
		return false
	var ctrl := tree.root.get_node_or_null("ControllerInput")
	if not is_instance_valid(ctrl) or not ctrl.is_node_ready():
		return Input.get_connected_joypads().is_empty()
	return ctrl.get("touch_active") == true


static func place_right(control: Control, slots := 1, before_speed := false) -> void:
	if not is_instance_valid(control) or not control.is_inside_tree():
		return
	var width := BUTTON_SIZE.x * slots + GAP * (slots - 1)
	var right := control.get_viewport_rect().size.x - 44.0
	var touch_shown := is_touch_bar_shown(control)
	if touch_shown:
		right -= 130.0
	if before_speed and control.get_tree().has_group(SPEED_GROUP):
		right -= BUTTON_SIZE.x + GAP
	var top := 44.0 if touch_shown else 64.0
	control.position = Vector2(right - width, top)
	control.size = Vector2(width, BUTTON_SIZE.y)
