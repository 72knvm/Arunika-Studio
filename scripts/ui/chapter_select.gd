extends "res://scripts/ui/menu_modal.gd"
## Shared list and entry points for playing a scene from its beginning.

const SCENES_PER_ACT := 5
const PROLOG_SCENE := "res://scenes/prolog/prolog.tscn"
const ACT_ONE_SCENE := "res://scenes/act1/campaign.tscn"
const CHAPTERS := [
	"Kamar Saka", "Jembatan Astanapura", "Kedai Mak Inah", "Doomsday", "Megabuilding",
	"Pesisir Wanua", "Hutan Bakau", "Gudang Rempah", "Kaki Bukit Kuil", "Ruang Altar",
]
const NUMBER_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0]
const NUMPAD_KEYS := [
	KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4, KEY_KP_5,
	KEY_KP_6, KEY_KP_7, KEY_KP_8, KEY_KP_9, KEY_KP_0,
]

var chapter_buttons: Array[Button] = []
var feedback: Label
static var _switch_pending := false


func _init() -> void:
	super._init("Chapter Select", Vector2(1200, 664))
	add_label("Mode latihan tanpa autosave. Tekan 1–0 saat bermain untuk pindah scene.", 27)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 36)
	content.add_child(columns)
	_add_column(columns, "Prolog", 0)
	_add_column(columns, "Act 1", SCENES_PER_ACT)
	feedback = add_label("", 26)
	feedback.hide()
	var back := add_button("Kembali", close)
	back.add_theme_stylebox_override("focus", UI_THEME.get_stylebox("hover", "Button"))


func _ready() -> void:
	chapter_buttons[0].grab_focus()


func _add_column(columns: HBoxContainer, title_text: String, first: int) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	columns.add_child(column)
	var act_title := Label.new()
	act_title.text = title_text
	act_title.add_theme_font_size_override("font_size", 34)
	column.add_child(act_title)
	for index in range(first, first + SCENES_PER_ACT):
		var button := Button.new()
		button.name = "Chapter%d" % (index + 1)
		button.text = "%d   %s" % [(index + 1) % 10, CHAPTERS[index]]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 58
		button.add_theme_font_size_override("font_size", 33)
		button.add_theme_stylebox_override("focus", UI_THEME.get_stylebox("hover", "Button"))
		button.pressed.connect(MenuAudio.play)
		button.pressed.connect(_choose.bind(index))
		column.add_child(button)
		chapter_buttons.append(button)


static func index_for_key(event: InputEvent) -> int:
	if not event is InputEventKey or not event.pressed or event.echo or event.get_modifiers_mask() != 0:
		return -1
	var index := NUMBER_KEYS.find(event.physical_keycode)
	return index if index >= 0 else NUMPAD_KEYS.find(event.physical_keycode)


func _input(event: InputEvent) -> void:
	super._input(event)
	if closing or not is_visible_in_tree():
		return
	var index := index_for_key(event)
	if index >= 0:
		get_viewport().set_input_as_handled()
		chapter_buttons[index].pressed.emit()


func _choose(index: int) -> void:
	var error := await start_chapter(get_tree(), index)
	if error != OK:
		feedback.text = "Scene gagal dibuka. Coba pilih lagi."
		feedback.show()
		push_error("Chapter Select: %s" % error_string(error))


static func start_chapter(tree: SceneTree, index: int) -> Error:
	if index < 0 or index >= CHAPTERS.size():
		return ERR_INVALID_PARAMETER
	if _switch_pending:
		return OK
	var path := PROLOG_SCENE if index < SCENES_PER_ACT else ACT_ONE_SCENE
	var scene := load(path) as PackedScene
	if scene == null:
		return ERR_CANT_OPEN
	# Let the current scene finish this frame before detaching its running sequences.
	var previous_id := tree.current_scene.get_instance_id()
	_switch_pending = true
	await tree.create_timer(0.0).timeout
	_switch_pending = false
	if tree.current_scene == null or tree.current_scene.get_instance_id() != previous_id:
		return OK
	var next := scene.instantiate()
	next.prepare_chapter(index % SCENES_PER_ACT + 1)
	var was_paused := tree.paused
	tree.paused = false
	var error := tree.change_scene_to_node(next)
	if error != OK:
		tree.paused = was_paused
		next.free()
	return error
