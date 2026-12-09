extends Node
## Standardized gamepad support (Xbox / PlayStation / SDL) routed through existing UI focus and gameplay keys.

signal mode_changed(gamepad_active: bool)
signal input_mode_changed(mode: StringName)

const STICK_DEADZONE := 0.35
const TRIGGER_THRESHOLD := 0.45
const MODAL_GROUP := &"game_modal"
const DIALOGUE_GROUP := &"dialogue_panel"
const MODE_KEYBOARD := &"keyboard"
const MODE_GAMEPAD := &"gamepad"
const MODE_TOUCH := &"touch"

var input_mode: StringName = MODE_KEYBOARD
var gamepad_active := false
var touch_active := false
var _synthesizing := false
var _held_keys: Dictionary = {}
var _left_sources := {"stick": false, "dpad": false}
var _right_sources := {"stick": false, "dpad": false}
var _space_sources := {"rb": false, "rt": false, "lb": false}
var _escape_sources := {"b": false, "start": false}
var _a_emitted_key: Key = KEY_NONE
var _x_held := false
var _y_held := false
var _lb_backspace_held := false
var _lb_auto_held := false
var _lt_held := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sync_initial_mode()
	_bind_ui_joy_button(&"ui_accept", JOY_BUTTON_A)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _is_touch_platform() -> bool:
	return OS.has_feature("android") or "--touch-preview" in OS.get_cmdline_user_args()


func _sync_initial_mode() -> void:
	if not Input.get_connected_joypads().is_empty():
		input_mode = MODE_GAMEPAD
	elif _is_touch_platform():
		input_mode = MODE_TOUCH
	else:
		input_mode = MODE_KEYBOARD
	gamepad_active = input_mode == MODE_GAMEPAD
	touch_active = input_mode == MODE_TOUCH


func _bind_ui_joy_button(action: StringName, button: JoyButton) -> void:
	if not InputMap.has_action(action):
		return
	for existing in InputMap.action_get_events(action):
		if existing is InputEventJoypadButton and existing.button_index == button:
			return
	var joy_event := InputEventJoypadButton.new()
	joy_event.device = -1
	joy_event.button_index = button
	InputMap.action_add_event(action, joy_event)


func pick(keyboard_text: String, gamepad_text: String) -> String:
	return gamepad_text if gamepad_active else keyboard_text


func pick_mode(keyboard_text: String, gamepad_text: String, touch_text: String) -> String:
	match input_mode:
		MODE_GAMEPAD:
			return gamepad_text
		MODE_TOUCH:
			return touch_text
	return keyboard_text


func prompt_key(key_text: String) -> String:
	if gamepad_active:
		match key_text.to_upper():
			"E":
				return "X"
			"Q":
				return "Y"
			"SPASI", "SPACE":
				return "RB"
			"ENTER":
				return "A"
			"ESC":
				return "B"
	elif touch_active:
		match key_text.to_upper():
			"SPASI", "SPACE":
				return "Napas"
			"ENTER":
				return "Ketuk"
			"ESC":
				return "||"
	return key_text


func bind_callback(owner: Node, callback: Callable, invoke_now := true) -> void:
	var apply := func(_mode: StringName) -> void:
		if is_instance_valid(owner):
			callback.call()
	if invoke_now:
		apply.call(input_mode)
	input_mode_changed.connect(apply)
	owner.tree_exited.connect(func() -> void:
		if input_mode_changed.is_connected(apply):
			input_mode_changed.disconnect(apply)
	)


func bind_label(label: Label, keyboard_text: String, gamepad_text: String, touch_text: String = "__INHERIT_KB__") -> void:
	var resolved_touch := keyboard_text if touch_text == "__INHERIT_KB__" else touch_text
	bind_callback(label, func() -> void:
		label.text = pick_mode(keyboard_text, gamepad_text, resolved_touch)
	)


func _set_input_mode(mode: StringName) -> void:
	if input_mode == mode:
		return
	var prev_gamepad := gamepad_active
	input_mode = mode
	gamepad_active = input_mode == MODE_GAMEPAD
	touch_active = input_mode == MODE_TOUCH
	if prev_gamepad != gamepad_active:
		mode_changed.emit(gamepad_active)
	input_mode_changed.emit(input_mode)


func _set_mode(active: bool) -> void:
	if active:
		_set_input_mode(MODE_GAMEPAD)
	else:
		_set_input_mode(MODE_TOUCH if _is_touch_platform() else MODE_KEYBOARD)


func _process(_delta: float) -> void:
	if _held_keys.is_empty():
		return
	if get_tree().paused or _has_ui_focus():
		_release_movement()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		if event.pressed:
			_set_input_mode(MODE_GAMEPAD)
		_handle_button(event)
	elif event is InputEventJoypadMotion:
		if absf(event.axis_value) >= STICK_DEADZONE:
			_set_input_mode(MODE_GAMEPAD)
		_handle_motion(event)
	elif event is InputEventScreenTouch and event.pressed and _is_touch_platform():
		_set_input_mode(MODE_TOUCH)
	elif not _synthesizing and event.device >= 0 and ((event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed)):
		_set_input_mode(MODE_KEYBOARD)


func _handle_button(event: InputEventJoypadButton) -> void:
	var down := event.pressed
	match event.button_index:
		JOY_BUTTON_DPAD_LEFT:
			_set_direction_source(_left_sources, "dpad", down, KEY_LEFT)
		JOY_BUTTON_DPAD_RIGHT:
			_set_direction_source(_right_sources, "dpad", down, KEY_RIGHT)
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			if down:
				_ensure_ui_focus()
		JOY_BUTTON_A:
			_handle_accept_button(down)
		JOY_BUTTON_B:
			_set_source(_escape_sources, "b", down, KEY_ESCAPE)
		JOY_BUTTON_START:
			_set_source(_escape_sources, "start", down, KEY_ESCAPE)
		JOY_BUTTON_X:
			_handle_interact_button(down)
		JOY_BUTTON_Y:
			if down and not _menu_or_modal_blocking():
				_y_held = true
				_emit_key(KEY_Q, true)
			elif not down and _y_held:
				_y_held = false
				_emit_key(KEY_Q, false)
		JOY_BUTTON_RIGHT_SHOULDER:
			_set_space_source("rb", down)
		JOY_BUTTON_LEFT_SHOULDER:
			if _is_safe_keypad_open():
				if down:
					_lb_backspace_held = true
					_emit_key(KEY_BACKSPACE, true)
				elif _lb_backspace_held:
					_lb_backspace_held = false
					_emit_key(KEY_BACKSPACE, false)
			elif down and not _menu_or_modal_blocking() and _has_active_playback_dialogue(true, false):
				_lb_auto_held = true
				_emit_key(KEY_F, true)
			elif not down and _lb_auto_held:
				_lb_auto_held = false
				_emit_key(KEY_F, false)
			else:
				if not down and _lb_backspace_held:
					_lb_backspace_held = false
					_emit_key(KEY_BACKSPACE, false)
				_set_space_source("lb", down)
		JOY_BUTTON_BACK:
			if down and is_instance_valid(PlaybackSpeed) and PlaybackSpeed.visible and is_instance_valid(PlaybackSpeed.button):
				PlaybackSpeed.button.button_pressed = not PlaybackSpeed.button.button_pressed


func _handle_motion(event: InputEventJoypadMotion) -> void:
	match event.axis:
		JOY_AXIS_LEFT_X:
			var left := event.axis_value <= -STICK_DEADZONE
			var right := event.axis_value >= STICK_DEADZONE
			if left or right:
				_ensure_ui_focus()
			_set_direction_source(_left_sources, "stick", left, KEY_LEFT)
			_set_direction_source(_right_sources, "stick", right, KEY_RIGHT)
		JOY_AXIS_LEFT_Y:
			if absf(event.axis_value) >= STICK_DEADZONE:
				_ensure_ui_focus()
		JOY_AXIS_TRIGGER_LEFT:
			var lt_active := event.axis_value >= TRIGGER_THRESHOLD
			if lt_active and not _lt_held:
				if not _menu_or_modal_blocking() and (_has_active_playback_dialogue(false, true) or _has_warehouse_guard_skip()):
					_lt_held = true
					_emit_key(KEY_V, true)
			elif not lt_active and _lt_held:
				_lt_held = false
				_emit_key(KEY_V, false)
		JOY_AXIS_TRIGGER_RIGHT:
			_set_space_source("rt", event.axis_value >= TRIGGER_THRESHOLD)


func _handle_accept_button(down: bool) -> void:
	if not down:
		if _a_emitted_key != KEY_NONE:
			var held := _a_emitted_key
			_a_emitted_key = KEY_NONE
			_emit_key(held, false)
		return
	if _has_ui_focus():
		_a_emitted_key = KEY_NONE
		return
	if _ensure_ui_focus():
		_a_emitted_key = KEY_NONE
		return
	if _should_emit_enter():
		_a_emitted_key = KEY_ENTER
		_emit_key(KEY_ENTER, true)
	else:
		_a_emitted_key = KEY_E
		_emit_key(KEY_E, true)


func _handle_interact_button(down: bool) -> void:
	if down:
		if _has_system_menu_open():
			return
		_x_held = true
		_emit_key(KEY_E, true)
	elif _x_held:
		_x_held = false
		_emit_key(KEY_E, false)


func _set_direction_source(sources: Dictionary, key_name: String, active: bool, code: Key) -> void:
	var was_active: bool = true in sources.values()
	if not active:
		sources[key_name] = false
		if was_active and not (true in sources.values()):
			_emit_key(code, false)
		return
	if _has_ui_focus() or get_tree().paused:
		sources[key_name] = false
		_ensure_ui_focus()
		return
	sources[key_name] = true
	if not was_active:
		_emit_key(code, true)


func _set_space_source(key_name: String, active: bool) -> void:
	if active and _has_ui_focus():
		return
	_set_source(_space_sources, key_name, active, KEY_SPACE)


func _set_source(sources: Dictionary, key_name: String, active: bool, code: Key) -> void:
	var was_active: bool = true in sources.values()
	sources[key_name] = active
	var now_active: bool = true in sources.values()
	if now_active != was_active:
		_emit_key(code, now_active)


func _emit_key(code: Key, down: bool) -> void:
	if down:
		if _held_keys.get(code, false):
			return
		_held_keys[code] = true
	else:
		if not _held_keys.get(code, false):
			return
		_held_keys.erase(code)
	var event := InputEventKey.new()
	event.device = -99
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	_synthesizing = true
	Input.parse_input_event(event)
	_synthesizing = false


func _release_movement() -> void:
	_left_sources["stick"] = false
	_left_sources["dpad"] = false
	_right_sources["stick"] = false
	_right_sources["dpad"] = false
	_emit_key(KEY_LEFT, false)
	_emit_key(KEY_RIGHT, false)


func _release_all() -> void:
	_release_movement()
	for k in _space_sources.keys():
		_space_sources[k] = false
	for k in _escape_sources.keys():
		_escape_sources[k] = false
	_x_held = false
	_y_held = false
	_lb_backspace_held = false
	_lb_auto_held = false
	_lt_held = false
	_a_emitted_key = KEY_NONE
	for code: Key in _held_keys.keys():
		_emit_key(code, false)


func _has_ui_focus() -> bool:
	var owner := get_viewport().gui_get_focus_owner()
	return is_instance_valid(owner) and owner.is_visible_in_tree()


func _has_system_menu_open() -> bool:
	if get_tree().paused:
		return true
	if get_tree().get_first_node_in_group(MODAL_GROUP) != null:
		return true
	var scene := get_tree().current_scene
	return is_instance_valid(scene) and scene.get("menu_buttons") != null and not is_instance_valid(scene.get("modal"))


func _menu_or_modal_blocking() -> bool:
	return _has_system_menu_open() or _is_safe_open() or _is_computer_open()


func _has_active_playback_dialogue(require_auto: bool, require_skip: bool) -> bool:
	for node in get_tree().get_nodes_in_group(DIALOGUE_GROUP):
		if not (node is Control) or not node.is_visible_in_tree():
			continue
		if node.get("locked") or not node.get("playback_controls"):
			continue
		if is_instance_valid(node.get("_skip_dialog")):
			continue
		if require_auto:
			var auto_btn: Variant = node.get("auto_button")
			if not is_instance_valid(auto_btn) or not auto_btn.visible:
				continue
		if require_skip:
			var skip_btn: Variant = node.get("skip_button")
			if not is_instance_valid(skip_btn) or not skip_btn.visible:
				continue
		return true
	return false


func _has_warehouse_guard_skip() -> bool:
	var scene := get_tree().current_scene
	if not is_instance_valid(scene):
		return false
	var skip_btn: Variant = scene.get("guard_skip_button")
	return is_instance_valid(skip_btn) and skip_btn.visible and not is_instance_valid(scene.get("guard_summary_modal"))


func _is_safe_open() -> bool:
	var scene := get_tree().current_scene
	return is_instance_valid(scene) and scene.has_method("_safe_open") and scene._safe_open()


func _is_safe_keypad_open() -> bool:
	if not _is_safe_open():
		return false
	var safe: Variant = get_tree().current_scene.get("safe")
	return is_instance_valid(safe) and safe.get("state") == "keypad"


func _is_computer_open() -> bool:
	var scene := get_tree().current_scene
	return is_instance_valid(scene) and scene.has_method("_computer_open") and scene._computer_open()


func _should_emit_enter() -> bool:
	for node in get_tree().get_nodes_in_group(DIALOGUE_GROUP):
		if node is Control and node.is_visible_in_tree() and not node.get("locked"):
			return true
	var scene := get_tree().current_scene
	if is_instance_valid(scene):
		var altar: Variant = scene.get("altar_level")
		if is_instance_valid(altar) and altar.get("ended") == true:
			return true
	return false


func _ensure_ui_focus() -> bool:
	if _has_ui_focus():
		return false
	var modal := get_tree().get_first_node_in_group(MODAL_GROUP)
	if modal != null and _focus_first_control(modal):
		return true
	var scene := get_tree().current_scene
	if not is_instance_valid(scene):
		return false
	if scene.get("menu_controls") is Control and scene.menu_controls.visible:
		return _focus_first_control(scene.menu_controls)
	if scene.get("choice") is Control and scene.choice.visible:
		return _focus_first_control(scene.choice)
	if _is_computer_open():
		return _focus_first_control(scene.get("computer"))
	if _is_safe_open():
		return _focus_first_control(scene.get("safe"))
	return false


func _focus_first_control(root: Node) -> bool:
	if not is_instance_valid(root):
		return false
	if root is Control and root.is_visible_in_tree() and root.focus_mode == Control.FOCUS_ALL:
		if not ("disabled" in root and root.disabled):
			root.grab_focus()
			return true
	for child in root.get_children():
		if _focus_first_control(child):
			return true
	return false


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if not connected:
		_release_all()
	_set_mode(not Input.get_connected_joypads().is_empty())


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_release_all()
