extends "res://scripts/act1/wanua_scroll.gd"

const NPC_OUTLINE_SHADER := preload("res://assets/shaders/act1_npc_outline.gdshader")
const NPC_OUTLINE_WIDTH := 2.6
const DIALOGUE_PANEL := "res://scenes/ui/dialogue_panel.tscn"
const FLOATING_DIALOGUE := "res://scenes/ui/floating_dialogue.tscn"
const INTERACTION_PROMPT := "res://scenes/ui/interaction_prompt.tscn"
const GOSSIP_SCRIPT := preload("res://scripts/act1/wanua_gossip.gd")
const PRANATA_SCENE := preload("res://assets/characters/pranata/idle.tscn")
const PRANATA_DIALOGUE := "res://data/dialogue/pranata.json"
const JARIK_WALKER := preload("res://scripts/act1/saka_walk.gd")
const PRANATA_X := 8410.0
const PRANATA_HEIGHT := 285.0
const LEMAN_X := 2300.0
const MOTHER_X := 2750.0
const TALK_RANGE := 190.0
const MOTHER_PASS_X := MOTHER_X + TALK_RANGE - 36.0
const MOTHER_REMINDER := "Kayaknya gua harus ngobrol sama ibu tadi dulu. Gua belum tahu ini di mana."
const LEMAN_START_X := LEMAN_X - 800.0
const LEMAN_END_X := MOTHER_X - TALK_RANGE - 40.0
const LEMAN_LINE := "Mak! Mata abang itu nyala biru!"
const CAMERA_BLEND_TIME := 0.42
const SHORE_LINES := [
	["Saka", "Hhh… dingin. Baju gua basah kuyup."],
	["Saka", "Gua… di mana?"],
	["Saka", "Oh… jadi gini suara laut yang asli. Jauh beda sama rekaman yang biasa kita denger."],
	["Saka", "Dek... nanti kita dengerin bareng, ya. Kakak masih inget janji kita."],
]
const MOTHER_LINES := [
	["Saka", "Permisi, Bu. Ini daerah mana, ya?"],
	["Ibu Penjemur Ikan", "Ini Wanua, Bujang. Astaga, bajumu basah kuyup! Kau baru naik dari laut?"],
	["Saka", "Iya, Bu... saya kebawa arus. Tadi cuma bisa pegangan sama kayu sampai ke sini."],
	["Ibu Penjemur Ikan", "Ya ampun... masih kuat jalan? Kau sampai menggigil begitu."],
	["Saka", "Masih, Bu. Cuma dingin..."],
	["Ibu Penjemur Ikan", "Cari kain kering dulu, Bujang. Jangan kelamaan pakai baju basah."],
	["Ibu Penjemur Ikan", "Coba ke galangan Ki Pranata, di ujung dermaga. Biasanya beliau punya kain lebih."],
	["Saka", "Baik, Bu. Terima kasih."],
	["Saka (batin)", "Ki Pranata... gua cari beliau dulu. Gua nggak bisa terus begini."],
]
const MOTHER_REPEAT_LINES := [
	["Ibu Penjemur Ikan", "Galangannya di ujung dermaga, Bujang. Ikuti jalan ini saja."],
]

class Villager extends Node2D:
	var display_height: float


class InteractInput extends Node:
	signal requested

	func _unhandled_key_input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
			requested.emit()


var player: Node2D
var mother: Villager
var pranata: Villager
var pranata_spoken := false
var pranata_dialogue: Dictionary
var dialogue: Control
var bubble: Control
var prompt: Control
var lines: Array = []
var line_index := 0
var dialogue_pause := false
var leman_seen := false
var leman_finished := false
var mother_spoken := false
var mother_conversation_done := false
var mother_conversation_active := false
var mother_reminder_ready := true
var mother_route_limit := 0.0
var route_completed := false
var focus_progress := 0.0
var dialogue_focus_x := 0.0
var gossip: Node
var outfit_transition := false
var pranata_phase: StringName = &""
var pranata_after_change_done := false
var outfit_fade: ColorRect
var outfit_caption: Label
var npc_art_directory := WORK + "npc/"
var npc_outline_width := NPC_OUTLINE_WIDTH


func _ready() -> void:
	player_script = JARIK_WALKER
	props_folder = "wanua_layers_simple/"
	use_prolog_background = true
	run.call_deferred()


func play_route(stage: Node2D, saka: Node2D, camera: Camera2D, sky: Sprite2D, surf: AudioStreamPlayer) -> void:
	player = saka
	player.z_index = 2
	mother_route_limit = player.right_limit
	player.right_limit = minf(mother_route_limit, MOTHER_PASS_X)
	(surf.stream as AudioStreamOggVorbis).loop = true
	var outline := NPC_OUTLINE_SHADER
	var leman := place_villager(stage, outline, "leman", LEMAN_X, 187.0)
	mother = place_villager(stage, outline, "ibu_ikan_v02", MOTHER_X, 268.0)
	if village_extension > 0.0:
		pranata = place_pranata(stage)
		pranata_dialogue = JSON.parse_string(FileAccess.get_file_as_string(PRANATA_DIALOGUE))
	var interface := CanvasLayer.new()
	interface.layer = 20
	stage.add_child(interface)
	bubble = (load(FLOATING_DIALOGUE) as PackedScene).instantiate()
	interface.add_child(bubble)
	bubble.advance_requested.connect(finish_leman_line)
	prompt = (load(INTERACTION_PROMPT) as PackedScene).instantiate()
	interface.add_child(prompt)
	dialogue = (load(DIALOGUE_PANEL) as PackedScene).instantiate()
	dialogue.playback_controls = true
	dialogue.scale = Vector2(0.82, 0.82)
	dialogue.position = Vector2(150.0, 166.0)
	interface.add_child(dialogue)
	dialogue.advance_requested.connect(advance_line)
	dialogue.conversation_skipped.connect(skip_conversation)
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 40
	stage.add_child(fade_layer)
	outfit_fade = ColorRect.new()
	outfit_fade.size = VIEW_SIZE
	outfit_fade.color = Color(0, 0, 0, 0)
	outfit_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	fade_layer.add_child(outfit_fade)
	outfit_caption = Label.new()
	outfit_caption.text = "Beberapa saat kemudian..."
	outfit_caption.position = Vector2(100, VIEW_SIZE.y * 0.5 - 45)
	outfit_caption.size = Vector2(VIEW_SIZE.x - 200, 90)
	outfit_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outfit_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	outfit_caption.add_theme_font_override("font", load("res://assets/fonts/pixelify.ttf"))
	outfit_caption.add_theme_font_size_override("font_size", 36)
	outfit_caption.add_theme_color_override("font_color", Color("fff4df"))
	outfit_fade.add_child(outfit_caption)
	outfit_caption.hide()
	outfit_fade.hide()
	if village_extension > 0.0:
		var villagers: Array = []
		for spec in [
			[3900.0, 260.0, Color("546b75"), true],
			[4180.0, 274.0, Color("77584a"), false],
			[5600.0, 266.0, Color("785462"), true],
			[5980.0, 278.0, Color("536747"), false],
		]:
			villagers.append(place_villager(stage, outline, "ibu_ikan_v02", spec[0], spec[1], spec[2], spec[3]))
		gossip = GOSSIP_SCRIPT.new()
		stage.add_child(gossip)
		gossip.setup(interface, villagers)
	var input := InteractInput.new()
	input.requested.connect(interact)
	stage.add_child(input)
	var location := make_label(interface, Vector2(32, 27), 26)
	var hint := make_label(interface, Vector2(32, 892), 20)
	var ctrl := get_tree().root.get_node_or_null("ControllerInput")
	if ctrl:
		ctrl.bind_label(hint, "A/D atau ←/→  ·  Jalan", "Stick / D-Pad  ·  Jalan", "")
	else:
		hint.text = "A/D atau ←/→  ·  Jalan"
	dialogue_focus_x = saka.position.x
	focus_progress = 1.0
	show_conversation(SHORE_LINES, "Saka terdampar dengan baju basah. Suara laut mengingatkannya pada janji untuk mendengarkan ombak bersama adiknya.")

	while is_inside_tree() and not route_completed:
		if get_tree().paused:
			await process_frame
			continue
		var delta := stage.get_process_delta_time()
		var right := Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
		var left := Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
		var direction := 0.0 if dialogue.visible or dialogue_pause or outfit_transition else float(right) - float(left)
		direction = enforce_mother_conversation(direction)
		var listening: bool = gossip != null and gossip.is_npc_speaking()
		saka.move_speed = 135.0 if listening else 245.0
		(saka.get_node("Sprite") as AnimatedSprite2D).speed_scale = saka.move_speed / 245.0 if not is_zero_approx(direction) else 1.0
		saka.advance(direction, delta)
		var x := saka.position.x
		focus_progress = move_toward(focus_progress, 1.0 if dialogue.visible or dialogue_pause or outfit_transition else 0.0, delta / CAMERA_BLEND_TIME)
		update_view(x, camera, sky, surf, dialogue_focus_x, smoothstep(0.0, 1.0, focus_progress))
		if not leman_seen and x >= LEMAN_START_X and x < LEMAN_END_X and not dialogue.visible and not outfit_transition:
			leman_seen = true
			bubble.show_line(leman, LEMAN_LINE)
		if x >= LEMAN_END_X:
			bubble.hide()
		if gossip != null:
			gossip.update_route(x, dialogue.visible or outfit_transition or not mother_spoken or pranata_spoken)
		if not dialogue.visible and not outfit_transition and can_talk_to_pranata():
			prompt.show_above(pranata, "Bicara")
		elif not dialogue.visible and not outfit_transition and can_talk_to_mother():
			prompt.show_above(mother, "Bicara")
		else:
			prompt.hide()
		if x < 1900.0:
			location.text = "PESISIR WANUA"
		elif x < 3740.0 + village_extension:
			location.text = "KAMPUNG WANUA"
		else:
			location.text = "GALANGAN KI PRANATA"
		hint.visible = not dialogue.visible and not outfit_transition and (gossip == null or not gossip.thought.visible)
		await process_frame


func enforce_mother_conversation(direction: float) -> float:
	if mother_conversation_done:
		return direction
	if player.position.x < MOTHER_PASS_X - 80.0:
		mother_reminder_ready = true
	if direction <= 0.0 or player.position.x < MOTHER_PASS_X - 1.0:
		return direction
	if mother_reminder_ready:
		mother_reminder_ready = false
		dialogue_focus_x = player.position.x
		prompt.hide()
		bubble.hide()
		show_conversation([["Saka (batin)", MOTHER_REMINDER]])
	return 0.0


func place_villager(stage: Node2D, shader: Shader, art_name: String, x: float, height: float, cloth_tint := Color.TRANSPARENT, face_right := false) -> Villager:
	var art := GAME_ART.read_image(npc_art_directory + art_name + ".png")
	if is_zero_approx(npc_outline_width):
		art = art.get_region(art.get_used_rect())
	var villager := Villager.new()
	villager.display_height = height
	villager.position = Vector2(x, WALK_FLOOR)
	villager.z_index = 1
	stage.add_child(villager)
	var shadow := Polygon2D.new()
	shadow.color = Color(0.26, 0.17, 0.23, 0.23)
	shadow.polygon = PackedVector2Array([Vector2(-29, 2), Vector2(-19, -3), Vector2(21, -3), Vector2(32, 2), Vector2(20, 8), Vector2(-20, 8)])
	villager.add_child(shadow)
	var sprite := Sprite2D.new()
	sprite.texture = ImageTexture.create_from_image(art)
	sprite.offset.y = -art.get_height() * 0.5
	sprite.flip_h = face_right
	sprite.scale = Vector2.ONE * height / art.get_height()
	if npc_outline_width > 0.0 or cloth_tint.a > 0.0:
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("art", sprite.texture)
		material.set_shader_parameter("width_pixels", npc_outline_width / sprite.scale.x)
		material.set_shader_parameter("cloth_tint", cloth_tint)
		sprite.material = material
	villager.add_child(sprite)
	return villager


func make_label(parent: CanvasLayer, at: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.position = at
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("fff4df"))
	label.add_theme_color_override("font_outline_color", Color("2c2523"))
	label.add_theme_constant_override("outline_size", 5)
	parent.add_child(label)
	return label


func place_pranata(stage: Node2D) -> Villager:
	var character := Villager.new()
	character.name = "Pranata"
	character.display_height = PRANATA_HEIGHT
	character.position = Vector2(PRANATA_X, WALK_FLOOR)
	character.z_index = 1
	stage.add_child(character)
	var shadow := Polygon2D.new()
	shadow.color = Color(0.26, 0.17, 0.23, 0.23)
	shadow.polygon = PackedVector2Array([Vector2(-46, 2), Vector2(-30, -3), Vector2(24, -3), Vector2(38, 2), Vector2(20, 8), Vector2(-30, 8)])
	character.add_child(shadow)
	var sprite := PRANATA_SCENE.instantiate() as AnimatedSprite2D
	sprite.scale = Vector2.ONE * PRANATA_HEIGHT / 560.0
	character.add_child(sprite)
	return character


func can_talk_to_mother() -> bool:
	return absf(player.position.x - MOTHER_X) <= TALK_RANGE


func can_talk_to_pranata() -> bool:
	return pranata != null and absf(player.position.x - pranata.position.x) <= TALK_RANGE and (gossip == null or not gossip.active)


func interact() -> void:
	if dialogue.visible or outfit_transition:
		return
	if can_talk_to_pranata():
		talk_to_pranata()
	elif can_talk_to_mother():
		talk_to_mother()


func talk_to_pranata() -> void:
	if dialogue.visible or outfit_transition or not can_talk_to_pranata():
		return
	var entries: Array = []
	if not pranata_spoken:
		pranata_phase = &"before_change"
		entries.append_array(pranata_dialogue["intro" if mother_spoken else "intro_alone"])
		entries.append_array(pranata_dialogue["conversation"])
	else:
		pranata_phase = &"repeat"
		entries.append_array(pranata_dialogue["repeat_after_change"] if player.jarik_equipped else pranata_dialogue["repeat"])
	var conversation: Array = []
	for entry: Dictionary in entries:
		conversation.append([entry.speaker, entry.text])
	pranata_spoken = true
	prompt.hide()
	bubble.hide()
	if gossip != null:
		gossip.update_route(player.position.x, true)
	root.set_input_as_handled()
	player.facing_left = player.position.x > pranata.position.x
	dialogue_focus_x = (player.position.x + pranata.position.x) * 0.5
	show_conversation(conversation, "Ki Pranata mendengar cerita Saka dan menawarinya kain kering untuk mengganti pakaian basah." if pranata_phase == &"before_change" else "Saka kembali menyapa Ki Pranata sebelum meneruskan perjalanan.")


func finish_leman_line() -> void:
	leman_finished = true
	bubble.hide()


func talk_to_mother() -> void:
	if dialogue.visible or outfit_transition or not can_talk_to_mother():
		return
	var first_conversation := not mother_spoken
	mother_spoken = true
	mother_conversation_active = first_conversation
	prompt.hide()
	bubble.hide()
	if gossip != null:
		gossip.update_route(player.position.x, true)
	root.set_input_as_handled()
	player.facing_left = player.position.x > mother.position.x
	dialogue_focus_x = (player.position.x + mother.position.x) * 0.5
	show_conversation(MOTHER_LINES if first_conversation else MOTHER_REPEAT_LINES, "Saka berada di Wanua. Ibu penjemur ikan menyuruhnya mencari kain kering ke galangan Ki Pranata di ujung dermaga.")


func show_conversation(conversation: Array, summary := "") -> void:
	lines = conversation
	line_index = 0
	dialogue.set_conversation_summary(summary)
	dialogue.show_line(lines[0][0], lines[0][1])


func skip_conversation() -> void:
	line_index = lines.size() - 1
	advance_line()


func advance_line() -> void:
	if outfit_transition or not dialogue.visible:
		return
	line_index += 1
	if line_index >= lines.size():
		dialogue.hide()
		if mother_conversation_active:
			mother_conversation_active = false
			mother_conversation_done = true
			player.right_limit = mother_route_limit
		if pranata_phase == &"before_change":
			pranata_phase = &""
			outfit_transition = true
			change_clothes.call_deferred()
		elif pranata_phase == &"after_change":
			pranata_phase = &""
			pranata_after_change_done = true
			player.right_limit = map_width - 120.0
		else:
			pranata_phase = &""
		return
	if lines == SHORE_LINES and line_index == 2:
		dialogue_pause = true
		dialogue.hide()
		await create_timer(1.1).timeout
		dialogue_pause = false
	dialogue.show_line(lines[line_index][0], lines[line_index][1])


func change_clothes() -> void:
	prompt.hide()
	bubble.hide()
	dialogue.locked = true
	player.advance(0.0, 0.0)
	outfit_fade.show()
	var fade_in := create_tween()
	fade_in.tween_property(outfit_fade, "color:a", 1.0, 0.35)
	await fade_in.finished
	outfit_caption.show()
	await create_timer(0.25).timeout
	player.set_jarik_equipped(true)
	await create_timer(0.8).timeout
	outfit_caption.hide()
	var fade_out := create_tween()
	fade_out.tween_property(outfit_fade, "color:a", 0.0, 0.4)
	await fade_out.finished
	outfit_fade.hide()
	dialogue.locked = false
	var continuation: Array = []
	for entry: Dictionary in pranata_dialogue["after_change"]:
		continuation.append([entry.speaker, entry.text])
	pranata_phase = &"after_change"
	show_conversation(continuation, "Ki Pranata memperingatkan Saka tentang petir ungu di kuil pesisir. Saka mengenali ciri-ciri jejak Kala dan ingin mencari petunjuk tentang Tara di sana.")
	outfit_transition = false
