extends Node
## Ambient conversations that leave movement and player interaction available.

const BUBBLE_SCENE := "res://scenes/ui/floating_dialogue.tscn"
const SEGMENTS := [
	{"x": 3200.0, "cues": [
		{"speaker": 0, "text": "Kau kenal anak muda itu?"},
		{"speaker": 1, "text": "Tidak. Pakaiannya asing benar."},
		{"speaker": 0, "text": "Barangkali orang dari kapal yang singgah."},
		{"text": "Pantes diliatin... baju mereka memang beda semua."},
	]},
	{"x": 4900.0, "cues": [
		{"speaker": 2, "text": "Lihat matanya... warnanya tidak sama?"},
		{"speaker": 3, "text": "Jangan kau tatap terus. Nanti anak itu sungkan."},
		{"speaker": 2, "text": "Aku hanya heran. Belum pernah kulihat mata begitu."},
		{"speaker": 3, "text": "Sudahlah. Biarkan ia lewat. Kelihatannya sudah kelelahan."},
		{"text": "Gua masih bisa dengar, tahu..."},
	]},
	{"x": 7050.0, "cues": [
		{"text": "Itu galangannya?"},
		{"text": "Moga-moga Ki Pranata ada. Gua udah nggak tahan pakai baju basah begini..."},
	]},
]

var bubble: Control
var thought: Label
var speakers: Array
var segment_index := 0
var cue_index := 0
var active := false
var blocked := false
var completed_npc_lines := 0
var completed_thoughts := 0
var _cues: Array = []
var _thought_remaining := 0.0


func setup(interface: CanvasLayer, villagers: Array) -> void:
	speakers = villagers
	bubble = (load(BUBBLE_SCENE) as PackedScene).instantiate()
	interface.add_child(bubble)
	bubble.advance_requested.connect(_advance)
	thought = Label.new()
	thought.position = Vector2(160, 845)
	thought.size = Vector2(1352, 80)
	thought.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	thought.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	thought.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	thought.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thought.add_theme_font_size_override("font_size", 30)
	thought.add_theme_color_override("font_color", Color("fff4df"))
	thought.add_theme_color_override("font_outline_color", Color("2c2523"))
	thought.add_theme_constant_override("outline_size", 5)
	interface.add_child(thought)
	thought.hide()


func update_route(player_x: float, dialogue_open: bool) -> void:
	if blocked != dialogue_open:
		blocked = dialogue_open
		_refresh_visibility()
	if not blocked and not active and segment_index < SEGMENTS.size():
		if player_x >= SEGMENTS[segment_index].x:
			_cues = SEGMENTS[segment_index].cues
			segment_index += 1
			cue_index = 0
			active = true
			_show_cue()


func is_npc_speaking() -> bool:
	return active and not blocked and _cues[cue_index].has("speaker")


func is_finished() -> bool:
	return segment_index == SEGMENTS.size() and not active


func current_speaker() -> Node2D:
	return speakers[_cues[cue_index].speaker] if is_npc_speaking() else null


func _process(delta: float) -> void:
	if active and not blocked and not _cues[cue_index].has("speaker"):
		_thought_remaining -= delta
		if _thought_remaining <= 0.0:
			_advance()


func _show_cue() -> void:
	var cue: Dictionary = _cues[cue_index]
	if cue.has("speaker"):
		bubble.show_line(speakers[cue.speaker], cue.text)
		# Short overheard remarks appear whole, without requiring an input press.
		bubble.reveal_all()
	else:
		thought.text = "Saka (batin): " + cue.text
		_thought_remaining = maxf(2.0, cue.text.split(" ", false).size() / 3.0 + 0.45)
	_refresh_visibility()


func _refresh_visibility() -> void:
	var npc_line: bool = active and _cues[cue_index].has("speaker")
	bubble.visible = npc_line and not blocked
	bubble.set_process(npc_line and not blocked)
	thought.visible = active and not npc_line and not blocked


func _advance() -> void:
	if not active or blocked:
		return
	if _cues[cue_index].has("speaker"):
		completed_npc_lines += 1
	else:
		completed_thoughts += 1
	active = false
	bubble.hide()
	thought.hide()
	cue_index += 1
	if cue_index < _cues.size():
		active = true
		_show_cue()
