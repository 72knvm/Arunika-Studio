extends Control

signal advance_requested
signal line_revealed
signal conversation_skipped

const TYPING_SOUND = preload("res://scripts/ui/dialogue_tick.gd")
const SUMMARY = preload("res://scripts/ui/menu_modal.gd")
const PLAYBACK = preload("res://scripts/ui/playback_layout.gd")

@export var playback_controls := false
var interaction_key_advances := true

@onready var speaker: Label = $Speaker
@onready var body: RichTextLabel = $Body
@onready var hint: Label = $Hint
@onready var auto_button: Button = $Playback/Auto
@onready var skip_button: Button = $Playback/Skip
@onready var typing: TYPING_SOUND = $Typing
var locked := false
var _elapsed := 0.0
var _line_revealed := false
var _auto_elapsed := 0.0
var _conversation_summary := ""
var _skip_dialog: Control


func _ready() -> void:
	add_to_group(&"dialogue_panel")
	var row := $Playback as HBoxContainer
	row.visible = playback_controls
	if not playback_controls:
		return
	row.top_level = true
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", PLAYBACK.GAP)
	PLAYBACK.style_button(auto_button)
	PLAYBACK.style_button(skip_button)
	_relayout_playback()
	get_viewport().size_changed.connect(_relayout_playback)


func _relayout_playback() -> void:
	if not playback_controls:
		return
	var row := get_node_or_null("Playback") as HBoxContainer
	if is_instance_valid(row):
		PLAYBACK.place_right(row, 2, true)


func set_conversation_summary(summary: String) -> void:
	_conversation_summary = summary
	skip_button.tooltip_text = "Ringkasan dan lewati percakapan"
	skip_button.visible = not summary.is_empty()


func show_line(name_text: String, dialogue_text: String) -> void:
	speaker.text = name_text
	speaker.add_theme_font_size_override("font_size", 32 if name_text.length() > 10 else 42)
	body.text = dialogue_text
	body.visible_characters = 0
	_elapsed = 0.0
	_auto_elapsed = 0.0
	typing.reset()
	_line_revealed = false
	_relayout_playback()
	show()
	_update_hint()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or locked or _summary_visible():
		return
	if _line_revealed:
		if playback_controls and auto_button.button_pressed:
			_auto_elapsed += delta
			var read_time := clampf(body.get_total_character_count() / 32.0, 1.15, 3.6)
			if _auto_elapsed >= read_time:
				_auto_elapsed = 0.0
				advance_requested.emit()
		return
	var previous_count := body.visible_characters
	_elapsed += delta * GameSettings.text_speed
	body.visible_characters = mini(int(_elapsed), body.get_total_character_count())
	typing.update_reveal(delta, body.text, previous_count, body.visible_characters)
	_update_hint()


func reveal_all() -> void:
	typing.reset()
	body.visible_characters = -1
	_update_hint()


func _on_auto_toggled(enabled: bool) -> void:
	auto_button.text = "Auto ON" if enabled else "Auto"
	_auto_elapsed = 0.0


func _on_skip_pressed() -> void:
	if locked or not is_visible_in_tree() or _summary_visible():
		return
	if not _conversation_summary.is_empty():
		_show_summary()
		return
	reveal_all()
	# A revealed line can start a timed story event before the next page is available.
	if not locked and is_visible_in_tree():
		advance_requested.emit()


func _show_summary() -> void:
	_skip_dialog = SUMMARY.open_conversation_summary(self, _conversation_summary, func() -> void:
		_conversation_summary = ""
		conversation_skipped.emit()
	)
	_skip_dialog.closed.connect(func() -> void:
		_skip_dialog = null
	)


func _summary_visible() -> bool:
	return is_instance_valid(_skip_dialog) and _skip_dialog.visible


func _on_input_mode_changed(_mode: StringName) -> void:
	_relayout_playback()
	_update_hint()

func _update_hint() -> void:
	var complete := body.visible_characters == -1 or body.visible_characters >= body.get_total_character_count()
	var tree := get_tree()
	var ctrl := tree.root.get_node_or_null("ControllerInput") if tree else null
	if ctrl and not ctrl.input_mode_changed.is_connected(_on_input_mode_changed):
		ctrl.input_mode_changed.connect(_on_input_mode_changed)
	var is_touch: bool = ctrl.touch_active if ctrl else MobileInput.enabled
	if is_touch:
		hint.text = "Ketuk: Lanjut ▸" if complete else "Ketuk: Tampilkan teks"
	else:
		var kb_keys := "E / Space / Enter" if interaction_key_advances else "Space / Enter"
		var pad_keys := "A / X / RB" if interaction_key_advances else "A / RB"
		var keys: String = ctrl.pick(kb_keys, pad_keys) if ctrl else kb_keys
		var prefix_parts: Array[String] = []
		if playback_controls:
			if is_instance_valid(auto_button) and auto_button.visible:
				prefix_parts.append(ctrl.pick("F: Auto", "LB: Auto") if ctrl else "F: Auto")
			if is_instance_valid(skip_button) and skip_button.visible:
				prefix_parts.append(ctrl.pick("V: Skip", "LT: Skip") if ctrl else "V: Skip")
			var speed_node := tree.root.get_node_or_null("PlaybackSpeed") if tree else null
			if is_instance_valid(speed_node) and speed_node.visible:
				prefix_parts.append(ctrl.pick("T: 2x", "Back: 2x") if ctrl else "T: 2x")
		var advance_text := keys + (": Lanjut ▸" if complete else ": Tampilkan teks")
		if prefix_parts.is_empty():
			hint.text = advance_text
		else:
			hint.text = "  ·  ".join(prefix_parts) + "  ·  " + advance_text
	if complete and not _line_revealed:
		_line_revealed = true
		line_revealed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or locked or _summary_visible():
		return
	var accepted := false
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode
		if playback_controls and code == KEY_F and is_instance_valid(auto_button) and auto_button.visible:
			get_viewport().set_input_as_handled()
			auto_button.button_pressed = not auto_button.button_pressed
			_update_hint()
			return
		if playback_controls and code == KEY_V and is_instance_valid(skip_button) and skip_button.visible:
			get_viewport().set_input_as_handled()
			_on_skip_pressed()
			return
		accepted = code in [KEY_SPACE, KEY_ENTER] or (code == KEY_E and interaction_key_advances)
	elif event is InputEventMouseButton:
		accepted = event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if not accepted:
		return
	get_viewport().set_input_as_handled()
	if body.visible_characters != -1 and body.visible_characters < body.get_total_character_count():
		reveal_all()
	else:
		advance_requested.emit()
