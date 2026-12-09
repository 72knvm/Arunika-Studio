extends Node
## Shortcut jendela (fullscreen / borderless) global.

var _previous_mode: Window.Mode = Window.MODE_WINDOWED
var _windowed_size := Vector2i(1152, 648)
var _windowed_position := Vector2i.ZERO
var _embedded_hint_shown := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	var is_shortcut: bool = code == KEY_F11 or (event.alt_pressed and code in [KEY_ENTER, KEY_KP_ENTER])
	if not is_shortcut:
		return
	# Consume Alt+Enter before the dialogue sees Enter as an advance command.
	get_viewport().set_input_as_handled()
	toggle_fullscreen()


func toggle_fullscreen() -> void:
	if Engine.is_embedded_in_editor():
		if not _embedded_hint_shown:
			print("Fullscreen: hentikan game, pilih jendela tanpa toolbar di tab Game Godot, lalu F5 dan F11.")
			_embedded_hint_shown = true
		return
	if not can_use_fullscreen():
		return
	GameSettings.set_fullscreen(not _is_fullscreen(get_window()))
	if GameSettings.save_preferences() != OK:
		push_warning("Pengaturan fullscreen belum tersimpan.")


func can_use_fullscreen() -> bool:
	return not OS.has_feature("android") and DisplayServer.get_name() != "headless" and not Engine.is_embedded_in_editor()


func apply_fullscreen(enabled: bool) -> void:
	if not can_use_fullscreen():
		return
	var window := get_window()
	if _is_fullscreen(window) == enabled:
		return
	if enabled:
		_previous_mode = window.mode
		_windowed_size = window.size
		_windowed_position = window.position
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = _previous_mode
		if _previous_mode == Window.MODE_WINDOWED:
			window.size = _windowed_size
			window.position = _windowed_position


func _is_fullscreen(window: Window) -> bool:
	return window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
