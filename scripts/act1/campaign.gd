extends "res://scripts/act1/wanua_compact.gd"
## Mengatur alur dan transisi antar-scene di Act 1.

const FOREST_LEVEL := preload("res://scripts/act1/scene2.gd")
const OPENING_SCENE := preload("res://scenes/act1/intro.tscn")
const STEALTH_LEVEL := preload("res://scripts/act1/warehouse/scene.gd")
const FOOTHILL_ROUTE := preload("res://scripts/act1/scene4_route.gd")
const ALTAR_LEVEL := preload("res://scripts/act1/scene5_altar.gd")
const MAIN_MENU := "res://scenes/menu/main_menu.tscn"
const PAUSE_MENU := preload("res://scripts/ui/pause_menu.gd")

class SessionInput extends Node:
	signal exit_requested

	func _unhandled_key_input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
			exit_requested.emit()

@export var full_campaign := true

var scene1_active := false
var session_veil: ColorRect
var session_caption: Label
var walking_caption: Label
var exit_prompt: Control
var forest_level: Node2D
var original_text_speed := 42.0
var starting_scene := 1
var chapter_practice := false
var record_checkpoints := false
var scene3_active := false
var stealth_level: Node2D
var foothill_level: Node2D
var altar_level: Node2D


func prepare_chapter(scene_number: int) -> void:
	starting_scene = scene_number
	chapter_practice = true


func _ready() -> void:
	var editor_layout := get_node_or_null("TampilanEditor")
	if editor_layout != null:
		editor_layout.hide()
		editor_layout.queue_free()
	if full_campaign and not chapter_practice:
		var handoff := SaveManager.consume_act1_entry()
		record_checkpoints = handoff > 0
		starting_scene = maxi(1, handoff)
	super._ready()


func run() -> void:
	root.content_scale_size = Vector2i(VIEW_SIZE)
	root.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.title = "KALA"
	original_text_speed = root.get_node("GameSettings").text_speed
	build_session_veil()
	PlaybackSpeed.show()
	if full_campaign:
		var pause_menu := PAUSE_MENU.new()
		pause_menu.name = "PauseMenu"
		add_child(pause_menu)
		pause_menu.layer = 220
	else:
		var session_input := SessionInput.new()
		session_input.exit_requested.connect(func() -> void:
			if not scene3_active:
				quit()
		)
		add_child(session_input)
	root.get_node("MobileInput").act1_controls = touch_keys
	match starting_scene:
		2:
			await play_scene2()
			return
		3:
			await play_scene3()
			return
		4:
			await play_scene4()
			return
		5:
			play_scene5()
			return
	var opening := OPENING_SCENE.instantiate()
	opening.continue_to_wanua = true
	add_child(opening)
	await opening.opening_finished
	session_veil.color.a = 1.0
	opening.surf.stop()
	opening.surf.stream = null
	opening.gulls.stop()
	opening.gulls.stream = null
	opening.queue_free()
	await process_frame
	if is_inside_tree():
		await super.run()


func _exit_tree() -> void:
	var mobile := root.get_node("MobileInput")
	if mobile.act1_controls == touch_keys:
		mobile.act1_controls = Callable()
	PlaybackSpeed.hide()


func touch_keys() -> Array:
	if get_tree().paused or (is_instance_valid(altar_level) and altar_level.pull_phase == altar_level.PullPhase.LUNGE and altar_level.blackout.visible):
		return []
	var buttons := active_touch_keys()
	if full_campaign:
		buttons.append(KEY_ESCAPE)
	return buttons


func active_touch_keys() -> Array:
	if scene1_active and is_instance_valid(dialogue):
		if dialogue.visible or dialogue_pause or outfit_transition:
			return []
		return [KEY_LEFT, KEY_RIGHT, KEY_E]
	if is_instance_valid(forest_level):
		if forest_level.state == forest_level.State.READY:
			return [KEY_Q]
		if forest_level.state == forest_level.State.EXPLORE:
			return [KEY_LEFT, KEY_RIGHT] if forest_level.future else [KEY_LEFT, KEY_RIGHT, KEY_E]
	if scene3_active and is_instance_valid(stealth_level):
		if stealth_level.state == stealth_level.State.BREATH:
			return [KEY_SPACE]
		if stealth_level.state == stealth_level.State.CUTSCENE:
			return [KEY_E] if stealth_level.bubble.visible and not is_instance_valid(stealth_level.guard_summary_modal) else []
		if stealth_level.state == stealth_level.State.PLAY:
			return [KEY_E] if stealth_level.is_hiding else [KEY_LEFT, KEY_RIGHT, KEY_E]
	if is_instance_valid(foothill_level):
		if foothill_level.expected_key != KEY_NONE:
			return [foothill_level.expected_key]
		if foothill_level.waiting_for_walk:
			return [KEY_LEFT, KEY_RIGHT]
	if is_instance_valid(altar_level):
		if altar_level.pull_phase == altar_level.PullPhase.PULLING:
			return [KEY_E]
		if not altar_level.busy and not altar_level.ended:
			return [KEY_LEFT, KEY_RIGHT, KEY_E]
	return []


func build_session_veil() -> void:
	var interface := CanvasLayer.new()
	interface.layer = 200
	add_child(interface)
	walking_caption = Label.new()
	walking_caption.position = Vector2(150, 835)
	walking_caption.size = Vector2(VIEW_SIZE.x - 300, 60)
	walking_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	walking_caption.add_theme_font_override("font", load("res://assets/fonts/pixelify.ttf"))
	walking_caption.add_theme_font_size_override("font_size", 34)
	walking_caption.add_theme_color_override("font_color", Color("eee1bd"))
	walking_caption.add_theme_color_override("font_outline_color", Color("172022"))
	walking_caption.add_theme_constant_override("outline_size", 6)
	interface.add_child(walking_caption)
	session_veil = ColorRect.new()
	session_veil.size = VIEW_SIZE
	session_veil.color = Color(0,0,0,0)
	session_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	interface.add_child(session_veil)
	session_caption = Label.new()
	session_caption.position = Vector2(100, VIEW_SIZE.y * 0.5 - 45)
	session_caption.size = Vector2(VIEW_SIZE.x - 200,90)
	session_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	session_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	session_caption.add_theme_font_override("font", load("res://assets/fonts/pixelify.ttf"))
	session_caption.add_theme_font_size_override("font_size",36)
	session_caption.add_theme_color_override("font_color",Color("eee1bd"))
	interface.add_child(session_caption)
	session_caption.hide()


func play_route(stage: Node2D, saka: Node2D, camera: Camera2D, sky: Sprite2D, surf: AudioStreamPlayer) -> void:
	scene1_active = true
	setup_exit_prompt.call_deferred(stage)
	var reveal := create_tween()
	reveal.tween_property(session_veil,"color:a",0.0,0.65)
	await super.play_route(stage,saka,camera,sky,surf)
	scene1_active = false
	if not is_inside_tree():
		return
	walking_caption.text = "Saka (batin): Hutan bakau, ya? Semoga jalannya nggak susah dicari."
	saka.right_limit = map_width + 240.0
	var fade := create_tween()
	fade.tween_interval(0.9)
	fade.tween_property(session_veil,"color:a",1.0,0.45)
	while is_inside_tree() and fade.is_running():
		if not get_tree().paused:
			var delta := stage.get_process_delta_time()
			saka.advance(1.0, delta)
			update_view(saka.position.x, camera, sky, surf)
		await process_frame
	if not is_inside_tree():
		return
	walking_caption.text = ""
	await create_timer(0.38).timeout
	if not is_inside_tree():
		return
	surf.stop()
	camera.enabled = false
	stage.hide()
	stage.process_mode = Node.PROCESS_MODE_DISABLED
	for child in stage.find_children("*","CanvasLayer",true,false):
		child.visible = false
	await play_scene2()


func play_scene2() -> void:
	if record_checkpoints:
		SaveManager.save_act1_entry(2)
	root.canvas_transform = Transform2D.IDENTITY
	forest_level = FOREST_LEVEL.new()
	forest_level.entering = true
	add_child(forest_level)
	session_caption.hide()
	var uncover := create_tween()
	uncover.tween_property(session_veil,"color:a",0.0,0.55)
	await forest_level.completed
	await process_frame
	if not is_inside_tree():
		return
	root.get_node("GameSettings").text_speed = original_text_speed
	var finish := create_tween()
	finish.tween_property(session_veil,"color:a",1.0,0.45)
	await finish.finished
	forest_level.finished = true
	forest_level.stop_audio()
	forest_level.queue_free()
	await process_frame
	if is_inside_tree():
		await play_scene3()


func play_scene3() -> void:
	if record_checkpoints:
		SaveManager.save_act1_entry(3)
	await create_timer(0.38).timeout
	if not is_inside_tree():
		return
	root.canvas_transform = Transform2D.IDENTITY
	scene3_active = true
	stealth_level = STEALTH_LEVEL.new()
	stealth_level.entering = true
	stealth_level.quit_requested.connect(func() -> void: quit())
	add_child(stealth_level)
	for frame in 2:
		await process_frame
		if not is_inside_tree():
			return
	session_caption.hide()
	var reveal := create_tween()
	reveal.tween_property(session_veil,"color:a",0.0,0.55)
	await stealth_level.completed
	scene3_active = false
	session_veil.color.a = 1.0
	stealth_level.queue_free()
	await process_frame
	if not is_inside_tree():
		return
	await play_scene4()


func play_scene4() -> void:
	if record_checkpoints:
		SaveManager.save_act1_entry(4)
	await create_timer(0.38).timeout
	if not is_inside_tree():
		return
	root.canvas_transform = Transform2D.IDENTITY
	foothill_level = FOOTHILL_ROUTE.RouteLevel.new()
	foothill_level.manual_controls = true
	foothill_level.continue_to_altar = full_campaign
	add_child(foothill_level)
	session_caption.hide()
	session_veil.color.a = 0.0
	await foothill_level.finished
	session_veil.color.a = 1.0
	foothill_level.queue_free()
	await process_frame
	if not is_inside_tree():
		return
	if full_campaign:
		play_scene5()
		return
	session_caption.text = "Act 1 Scene 1–4 selesai"
	session_caption.show()
	await create_timer(2.0).timeout


func play_scene5() -> void:
	if record_checkpoints:
		SaveManager.save_act1_entry(5)
	altar_level = ALTAR_LEVEL.AltarLevel.new()
	altar_level.continue_to_menu = true
	altar_level.name = "GemaAltar"
	add_child(altar_level)
	session_veil.hide()
	await altar_level.act_finished


func setup_exit_prompt(stage: Node2D) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 25
	stage.add_child(layer)
	exit_prompt = load(INTERACTION_PROMPT).instantiate()
	layer.add_child(exit_prompt)
	exit_prompt.hide()


func _process(_delta: float) -> void:
	if scene1_active and exit_prompt != null and player != null:
		if pranata_after_change_done and not dialogue.visible and not outfit_transition and player.position.x >= map_width - 330.0:
			exit_prompt.show_above(player,"Ke hutan bakau")
		else:
			exit_prompt.hide()


func interact() -> void:
	if scene1_active and exit_prompt != null and exit_prompt.visible:
		root.set_input_as_handled()
		exit_prompt.hide()
		route_completed = true
		return
	super.interact()
