extends CanvasLayer
const MODAL = preload("res://scripts/ui/menu_modal.gd")
const SETTINGS = preload("res://scripts/ui/settings_panel.gd")
const CHAPTER_SELECT = preload("res://scripts/ui/chapter_select.gd")
var panel: Control
var subpanel: Control
var resume_button: Button
var flow: Node

func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	flow = get_parent()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.physical_keycode != KEY_ESCAPE:
		return
	if is_instance_valid(subpanel):
		return
	get_viewport().set_input_as_handled()
	if not is_instance_valid(panel) and flow.has_method("cancel_active_interface") and flow.cancel_active_interface():
		return
	if is_instance_valid(panel):
		panel.close()
	else:
		_open()

func _unhandled_key_input(event: InputEvent) -> void:
	var index := CHAPTER_SELECT.index_for_key(event)
	if index < 0 or get_tree().paused or get_tree().get_first_node_in_group(MODAL.INPUT_GROUP) != null:
		return
	if flow.has_method("chapter_keys_reserved") and flow.chapter_keys_reserved():
		return
	get_viewport().set_input_as_handled()
	var error := await CHAPTER_SELECT.start_chapter(get_tree(), index)
	if error != OK:
		push_error("Chapter Select: %s" % error_string(error))

func _open() -> void:
	get_tree().paused = true
	panel = MODAL.new("Game Dijeda", Vector2(670, 574))
	panel.content.add_theme_constant_override("separation", 14)
	var checkpoint := SaveManager.read_checkpoint()
	var message := "Belum ada autosave." if checkpoint.is_empty() else "Autosave · " + SaveManager.checkpoint_name(checkpoint)
	if flow.chapter_practice:
		message = "Mode latihan · Tanpa autosave"
	var status: Label = panel.add_label(message, 28)
	status.add_theme_color_override("font_color", Color("c5cfe1"))
	resume_button = _action("Lanjutkan", panel.close)
	var primary := StyleBoxFlat.new()
	primary.bg_color = Color("303b56")
	primary.border_color = Color("a99469")
	primary.set_border_width_all(2)
	primary.content_margin_left = 18
	primary.content_margin_right = 18
	resume_button.add_theme_stylebox_override("normal", primary)
	resume_button.add_theme_color_override("font_color", Color("ffe6b4"))
	_action("Chapter Select", _chapters)
	_action("Settings", _settings)
	_action("Main Menu", _main_menu)
	_action("Exit", _exit)
	var hint: Label = panel.add_label("", 22)
	hint.add_theme_color_override("font_color", Color("9fb0d0"))
	var controller := get_tree().root.get_node_or_null("ControllerInput")
	if is_instance_valid(controller):
		controller.bind_label(hint, "↑↓: Pilih  ·  Enter: Buka  ·  Esc: Lanjut", "Stick / D-Pad: Pilih  ·  A: Buka  ·  B / Start: Lanjut", "Ketuk menu  ·  Tombol Kembali: Lanjut")
	else:
		hint.text = "↑↓: Pilih  ·  Enter: Buka  ·  Esc: Lanjut"
	panel.closed.connect(_resume)
	add_child(panel)
	resume_button.grab_focus()

func _action(text: String, callback: Callable) -> Button:
	var button: Button = panel.add_button(text, callback)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 62
	button.add_theme_stylebox_override("focus", MODAL.UI_THEME.get_stylebox("hover", "Button"))
	return button

func _resume() -> void:
	panel = null
	get_tree().paused = false

func _settings() -> void:
	_open_subpanel(SETTINGS.new())

func _chapters() -> void:
	_open_subpanel(CHAPTER_SELECT.new())

func _open_subpanel(next: Control) -> void:
	panel.hide()
	panel.set_process_input(false)
	subpanel = next
	subpanel.closed.connect(func():
		subpanel = null
		panel.show()
		panel.set_process_input(true)
		resume_button.grab_focus())
	add_child(subpanel)

func _main_menu() -> void:
	get_tree().paused = false
	get_viewport().canvas_transform = Transform2D.IDENTITY
	get_tree().change_scene_to_file("res://scenes/menu/main_menu.tscn")

func _exit() -> void:
	get_tree().quit()
