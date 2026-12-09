extends CanvasLayer

const LAYOUT := preload("res://scripts/ui/playback_layout.gd")

var button: Button


func _ready() -> void:
	layer = 75
	button = Button.new()
	button.name = "PlaybackSpeed"
	button.add_to_group(LAYOUT.SPEED_GROUP)
	LAYOUT.style_button(button)
	button.toggle_mode = true
	button.tooltip_text = "Kecepatan permainan"
	button.toggled.connect(_set_speed)
	add_child(button)
	LAYOUT.place_right(button)
	get_viewport().size_changed.connect(_relayout)
	visibility_changed.connect(_on_visibility_changed)
	call_deferred("_bind_input_mode")
	reset()


func _bind_input_mode() -> void:
	var ctrl := get_tree().root.get_node_or_null("ControllerInput")
	if is_instance_valid(ctrl) and not ctrl.input_mode_changed.is_connected(_on_input_mode_changed):
		ctrl.input_mode_changed.connect(_on_input_mode_changed)
	_relayout()


func _on_input_mode_changed(_mode: StringName) -> void:
	_relayout()


func _on_visibility_changed() -> void:
	if visible:
		_relayout()


func _relayout() -> void:
	if is_instance_valid(button):
		LAYOUT.place_right(button)


func reset() -> void:
	button.set_pressed_no_signal(false)
	_set_speed(false)
	hide()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.physical_keycode != KEY_T:
		return
	if get_tree().paused or get_tree().get_first_node_in_group("game_modal") != null:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	button.button_pressed = not button.button_pressed
	get_viewport().set_input_as_handled()


func _set_speed(fast: bool) -> void:
	Engine.time_scale = 2.0 if fast else 1.0
	button.text = "x2 ON" if fast else "x2"
