extends Node2D

const GAME_ART := preload("res://scripts/core/game_art.gd")

signal completed
signal milestone(label: String)

const WALKER := preload("res://scripts/act1/saka_walk.gd")
const EFFECT := preload("res://scripts/act1/time_effect.gd")
const DUST := preload("res://scripts/act1/mangrove_dust.gd")
const PLUME := preload("res://scripts/act1/mangrove_plume.gd")
const WANUA_COOPERATIVE: Texture2D = preload("res://assets/act1/scene2/koperasi_desa_wanua.png")
const VIEW := Vector2(1672, 941)
const GATE_ROUTE_EXTENSION := 4650.0
const WIDTH := 7600.0 + GATE_ROUTE_EXTENSION
const FLOOR_Y := 839.0
const GROUND_Y := 797.0
const EXIT_X := 6100.0 + GATE_ROUTE_EXTENSION
const REAR_REMARK_DISTANCE := 170.0
const COOPERATIVE_X := 3160.0
const COOPERATIVE_SCALE := 2.9
const COOPERATIVE_THOUGHT_OFFSETS := [850.0, 1420.0]
const COOPERATIVE_THOUGHT_PAUSE := 0.7
const GATE_THOUGHT_DISTANCE := 740.0
const FOREST := "res://assets/act1/mangrove/"
const RUINS := "res://assets/act1/astanapura/"
const GATE_ART := "res://assets/act1/mangrove/gerbang/"

enum State { EXPLORE, DIALOGUE, PREPARE, CUE, READY, JUMP, COMPLETE }

var entering := false
var state := State.EXPLORE
var future := false
var second_jump := false
var first_arrival_done := false
var rear_remark_seen := false
var steam_seen := false
var gate_inspected := false
var finished := false
var thought_seen := false
var cooperative_line_index := 0
var cooperative_pause := 0.0
var thinking_time := 0.0
var camera_x := 0.0
var focus_amount := 0.0
var cue_zoom := 0.0
var landing_age := 10.0
var dust_flow := 0.45
var gate_stop := 0.0
var wall_end := 0.0
var steam_stop := 0.0
var jump_position := Vector2.ZERO
var jump_camera := 0.0
var world: Node2D
var past_backdrop: Node2D
var past_geometry: Node2D
var future_geometry: Node2D
var foreground: Node2D
var saka: Node2D
var sprite: AnimatedSprite2D
var steam: Node2D
var dust: Node2D
var ambient: AudioStreamPlayer
var birds: AudioStreamPlayer
var thunder: AudioStreamPlayer
var thunder_repeat: Tween
var effect: Node2D
var dialogue: Control
var prompt: Control
var location: Label
var thought: Label
var guide: Label
var script_data: Dictionary
var conversation: Array = []
var line_index := 0
var after_dialogue: Callable
var cue_lines: Array = []
var cue_index := -1
var cue_end := 0.0


func _ready() -> void:
	get_viewport().canvas_transform = Transform2D.IDENTITY
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	script_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/scene2.json"))
	world = Node2D.new()
	world.name = "WalkingLane"
	add_child(world)
	build_past()
	build_future()
	build_actor()
	build_interface()
	ambient = AudioStreamPlayer.new()
	var wind_stream := preload("res://assets/audio/prolog/wind.ogg").duplicate() as AudioStreamOggVorbis
	wind_stream.loop = true
	ambient.stream = wind_stream
	ambient.volume_db = -25.0
	add_child(ambient)
	ambient.play()
	birds = AudioStreamPlayer.new()
	birds.name = "MangroveBirds"
	var bird_stream := preload("res://assets/audio/act1/forest_birds.ogg").duplicate() as AudioStreamOggVorbis
	bird_stream.loop = true
	birds.stream = bird_stream
	birds.volume_db = -48.0
	add_child(birds)
	thunder = AudioStreamPlayer.new()
	thunder.name = "DistantThunder"
	thunder.stream = preload("res://assets/audio/prolog/rumble.ogg")
	add_child(thunder)
	dust = Node2D.new()
	dust.set_script(DUST)
	dust.z_index = 30
	add_child(dust)
	effect = EFFECT.new()
	add_child(effect)
	effect.setup(self)
	effect.jump_finished.connect(finish_jump)
	apply_era(false)
	if entering:
		state = State.PREPARE
	update_view(0.0)
	milestone.emit("scene2_hutan")


func texture_file(path: String) -> ImageTexture:
	var image := GAME_ART.read_image(path)
	return ImageTexture.create_from_image(image)


func panel(parent: Node, texture: Texture2D, at: Vector2, mirrored := false) -> Sprite2D:
	var result := Sprite2D.new()
	result.texture = texture
	result.centered = false
	result.position = at
	result.flip_h = mirrored
	parent.add_child(result)
	return result


func fill_lower_ground(parent: Node, color: Color) -> void:
	var fill := Polygon2D.new()
	fill.color = color
	fill.polygon = PackedVector2Array([Vector2(-1800, 941), Vector2(WIDTH + 1800, 941), Vector2(WIDTH + 1800, 1461), Vector2(-1800, 1461)])
	parent.add_child(fill)


func build_past() -> void:
	past_backdrop = Node2D.new()
	past_backdrop.name = "DistantMangroves"
	add_child(past_backdrop)
	move_child(past_backdrop, 0)
	var background := texture_file(FOREST + "backdrop.png")
	for index in range(2):
		var trees := panel(past_backdrop, background, Vector2(index * 1672.0 * 1.4, GROUND_Y - 797.0 * 1.4), index % 2 == 1)
		trees.scale = Vector2.ONE * 1.4
	past_geometry = Node2D.new()
	past_geometry.name = "PastGroundAndGate"
	world.add_child(past_geometry)
	var ground := texture_file(FOREST + "ground_mud.png")
	fill_lower_ground(past_geometry, ground.get_image().get_pixel(0, ground.get_height() - 1))
	var ground_width := float(ground.get_width())
	for index in range(ceili(WIDTH / ground_width)):
		panel(past_geometry, ground, Vector2(index * ground_width, GROUND_Y), index % 2 == 1)
	var cooperative_top := FLOOR_Y - 15.0 - WANUA_COOPERATIVE.get_height() * COOPERATIVE_SCALE
	var cooperative := panel(past_geometry, WANUA_COOPERATIVE, Vector2(COOPERATIVE_X, cooperative_top))
	cooperative.name = "KoperasiDesaWanua"
	cooperative.scale = Vector2.ONE * COOPERATIVE_SCALE
	var metadata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GATE_ART + "gate.json"))
	var near := Vector2(metadata.near_world[0], metadata.near_world[1])
	near.x += GATE_ROUTE_EXTENSION
	var factor: float = metadata.display_post_height / (metadata.near_foot[1] - metadata.near_post_top)
	var gate_position := near - Vector2(metadata.near_foot[0], metadata.near_foot[1]) * factor
	var gate := panel(past_geometry, texture_file(GATE_ART + "gate.png"), gate_position)
	gate.name = "ClosedGate"
	gate.scale = Vector2.ONE * factor
	gate.z_index = 2
	var wall := panel(past_geometry, texture_file(GATE_ART + "fence.png"), gate_position + Vector2(metadata.fence_offset[0], metadata.fence_offset[1]) * factor)
	wall.name = "TimberWall"
	wall.scale = gate.scale
	wall.z_index = 10
	gate_stop = gate_position.x + metadata.opaque_left * factor - 95.0
	wall_end = wall.position.x + wall.texture.get_width() * factor
	steam_stop = gate_stop + 1750.0
	foreground = Node2D.new()
	foreground.name = "NearTrees"
	foreground.z_index = 200
	add_child(foreground)
	var front_tree := texture_file(FOREST + "foreground.png")
	var tree_positions := [1240.0, 7600.0, WIDTH]
	for index in range(tree_positions.size()):
		var height := 1500.0 if index == 0 else 1440.0
		var x: float = tree_positions[index]
		var tree := panel(foreground, front_tree, Vector2(x - height * 0.5, 1250.0 - height), index % 2 == 1)
		tree.scale = Vector2.ONE * height / front_tree.get_height()
		tree.modulate = Color(0.40, 0.49, 0.45)


func build_future() -> void:
	future_geometry = Node2D.new()
	future_geometry.name = "FutureStreetAndSteam"
	world.add_child(future_geometry)
	fill_lower_ground(future_geometry, Color8(44, 70, 80))
	var facade := texture_file(RUINS + "backdrop.png")
	var ground := texture_file(RUINS + "ground.png")
	var origin := gate_stop - 640.0
	for index in range(-2, 5):
		var x := origin + index * VIEW.x
		panel(future_geometry, facade, Vector2(x, 0), absi(index) % 2 == 1)
		panel(future_geometry, ground, Vector2(x, GROUND_Y), absi(index) % 2 == 1)
		if index > -2:
			var pier := Polygon2D.new()
			pier.position.x = x
			pier.color = Color8(20, 45, 54)
			pier.polygon = PackedVector2Array([Vector2(-24,0), Vector2(24,0), Vector2(24,797), Vector2(-24,797)])
			future_geometry.add_child(pier)
	var pipe := panel(future_geometry, texture_file("res://assets/act1/astanapura/pipa.png"), Vector2(steam_stop + 20, 190))
	pipe.scale = Vector2.ONE * 440.0 / 640.0
	steam = Node2D.new()
	steam.set_script(PLUME)
	steam.position = Vector2(steam_stop + 182, 594)
	steam.z_index = 2
	future_geometry.add_child(steam)


func build_actor() -> void:
	saka = Node2D.new()
	saka.name = "Saka"
	saka.set_script(WALKER)
	saka.position = Vector2(640, FLOOR_Y)
	saka.display_height = 249.0 * 737.0 / 620.0
	saka.move_speed = 245.0
	saka.z_index = 100
	var shadow := Polygon2D.new()
	shadow.color = Color(0.04, 0.09, 0.12, 0.28)
	shadow.polygon = PackedVector2Array([Vector2(-35,2), Vector2(-23,-3), Vector2(24,-3), Vector2(38,2), Vector2(25,8), Vector2(-24,8)])
	saka.add_child(shadow)
	sprite = AnimatedSprite2D.new()
	sprite.name = "Sprite"
	saka.add_child(sprite)
	world.add_child(saka)
	saka.set_physics_process(false)
	saka.set_belt_equipped(true)
	saka.set_jarik_equipped(true)
	saka.advance(0.0, 0.0)


func make_label(parent: Node, at: Vector2, size: int) -> Label:
	var result := Label.new()
	result.position = at
	result.add_theme_font_override("font", load("res://assets/fonts/pixelify.ttf"))
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", Color("eee1bd"))
	result.add_theme_color_override("font_outline_color", Color("0d1b22"))
	result.add_theme_constant_override("outline_size", 6)
	parent.add_child(result)
	return result


func build_interface() -> void:
	var interface := CanvasLayer.new()
	interface.layer = 20
	add_child(interface)
	location = make_label(interface, Vector2(25,24), 28)
	thought = make_label(interface, Vector2(60,881), 32)
	thought.size = Vector2(1552,48)
	thought.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guide = make_label(interface, Vector2(25,897), 20)
	dialogue = load("res://scenes/ui/dialogue_panel.tscn").instantiate()
	dialogue.playback_controls = true
	dialogue.position = Vector2(150,166)
	dialogue.scale = Vector2.ONE * 0.82
	interface.add_child(dialogue)
	dialogue.advance_requested.connect(advance_dialogue)
	dialogue.conversation_skipped.connect(finish_conversation)
	prompt = load("res://scenes/ui/interaction_prompt.tscn").instantiate()
	interface.add_child(prompt)


func show_lines(key: String, callback: Callable) -> void:
	state = State.DIALOGUE
	conversation = script_data[key]
	line_index = 0
	after_dialogue = callback
	prompt.hide()
	thought.text = ""
	dialogue.set_conversation_summary(script_data.summaries[key])
	dialogue.show_line(conversation[0].speaker, conversation[0].text)


func advance_dialogue() -> void:
	if state != State.DIALOGUE:
		return
	line_index += 1
	if line_index < conversation.size():
		dialogue.show_line(conversation[line_index].speaker, conversation[line_index].text)
	else:
		finish_conversation()


func finish_conversation() -> void:
	dialogue.hide()
	after_dialogue.call()


func inspect_gate() -> void:
	if state != State.EXPLORE or future or gate_inspected:
		return
	gate_inspected = true
	milestone.emit("scene2_periksa_gerbang")
	show_lines("gate", func() -> void: prepare_cue(false))


func prepare_cue(is_second: bool) -> void:
	state = State.PREPARE
	second_jump = is_second
	await get_tree().create_timer(0.5).timeout
	cue_lines = script_data.second_cue if is_second else script_data.first_cue
	cue_index = -1
	cue_end = 0.0
	effect.begin_cue(not future, Vector2(940, 460) if is_second else Vector2(1040,610))
	state = State.CUE
	milestone.emit("scene2_pecahan_kedua" if is_second else "scene2_pecahan_pertama")


func jump() -> void:
	if state != State.READY:
		return
	state = State.JUMP
	stop_distant_thunder()
	prompt.hide()
	thought.text = ""
	jump_position = saka.position
	jump_camera = camera_x
	effect.begin_jump()
	milestone.emit("scene2_lompatan_kedua" if second_jump else "scene2_lompatan_pertama")


func finish_jump() -> void:
	apply_era(not future)
	landing_age = 0.0
	state = State.PREPARE
	await get_tree().create_timer(0.45).timeout
	if future:
		show_lines("first_arrival", func() -> void:
			first_arrival_done = true
			state = State.EXPLORE
			milestone.emit("scene2_jalan_masa_depan")
		)
	else:
		show_lines("second_arrival", func() -> void:
			state = State.EXPLORE
			thought.text = "Saka (batin): Sekarang cari sumber petir itu."
			thinking_time = 4.0
			cue_distant_thunder(-8.5)
			milestone.emit("scene2_kembali_hutan")
		)


func apply_era(is_future: bool) -> void:
	future = is_future
	future_geometry.visible = future
	past_geometry.visible = not future
	past_backdrop.visible = not future
	foreground.visible = not future
	dust.visible = true
	saka.footstep_volume_db = -11.0 if future else -13.0
	saka.footstep_pitch = 1.0 if future else 0.89
	if future:
		birds.stop()
		saka.left_limit = jump_position.x
		saka.right_limit = steam_stop
	else:
		birds.volume_db = -48.0
		birds.play(3.0 if second_jump else 0.0)
		saka.left_limit = wall_end + 70.0 if second_jump else 120.0
		saka.right_limit = WIDTH - 120.0 if second_jump else gate_stop
	location.text = "ASTANAPURA — SETELAH DOOMSDAY" if future else "HUTAN BAKAU"
	var ctrl := get_tree().root.get_node_or_null("ControllerInput")
	if ctrl:
		if not guide.has_meta("_ctrl_bound"):
			guide.set_meta("_ctrl_bound", true)
			ctrl.bind_label(guide, "A/D atau ←/→ · Jalan", "Stick / D-Pad · Jalan", "")
	else:
		guide.text = "A/D atau ←/→ · Jalan"


func capture_environment(target_future: bool) -> SubViewport:
	var capture := SubViewport.new()
	capture.size = Vector2i(VIEW)
	capture.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	capture.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(capture)
	if not target_future:
		var back := past_backdrop.duplicate() as Node2D
		back.visible = true
		capture.add_child(back)
	var lane := Node2D.new()
	lane.position = world.position
	capture.add_child(lane)
	var geometry := (future_geometry if target_future else past_geometry).duplicate() as Node2D
	geometry.visible = true
	lane.add_child(geometry)
	if not target_future:
		var front := foreground.duplicate() as Node2D
		front.visible = true
		capture.add_child(front)
	capture.canvas_transform = Transform2D.IDENTITY
	return capture


func update_view(delta: float) -> void:
	camera_x = clampf(saka.position.x - 640.0, 0.0, WIDTH - VIEW.x)
	world.position.x = -roundf(camera_x)
	past_backdrop.position.x = -roundf(camera_x * 0.22)
	foreground.position.x = -roundf(camera_x * 1.18)
	focus_amount = move_toward(focus_amount, 1.0 if state == State.DIALOGUE else 0.0, delta / 0.42)
	cue_zoom = move_toward(cue_zoom, 1.0 if state in [State.CUE,State.READY,State.JUMP] else 0.0, delta / 0.6)
	var zoom := 1.0 + 0.19 * focus_amount + 0.045 * cue_zoom * (1.0 - focus_amount)
	var origin := Vector2(0,0).lerp(Vector2(-116,606.0 - FLOOR_Y * 1.19), focus_amount)
	origin += Vector2(840,660) * (-0.045 * cue_zoom * (1.0 - focus_amount))
	var transform := Transform2D.IDENTITY.scaled(Vector2.ONE * zoom)
	transform.origin = origin
	if landing_age < 0.42:
		transform.origin += Vector2(6 * sin(landing_age * 65), 3 * cos(landing_age * 53)) * (1 - landing_age / 0.42)
	get_viewport().canvas_transform = transform


func update_past_thoughts() -> void:
	if future or second_jump or thinking_time > 0.0 or cooperative_pause > 0.0:
		return
	if cooperative_line_index < COOPERATIVE_THOUGHT_OFFSETS.size() and saka.position.x >= COOPERATIVE_X + COOPERATIVE_THOUGHT_OFFSETS[cooperative_line_index]:
		var line: Dictionary = script_data.cooperative_pass[cooperative_line_index]
		cooperative_line_index += 1
		thought.text = "Saka (batin): " + line.text
		thinking_time = line.hold
	elif not thought_seen and saka.position.x >= gate_stop - GATE_THOUGHT_DISTANCE:
		thought_seen = true
		thought.text = "Saka (batin): Petirnya makin deket..."
		thinking_time = 3.5
		cue_distant_thunder(-11.5)


func cue_distant_thunder(volume_db: float) -> void:
	stop_distant_thunder()
	play_distant_thunder(volume_db, 0.87)
	thunder_repeat = create_tween().set_ignore_time_scale(true)
	thunder_repeat.tween_interval(thunder.stream.get_length() / thunder.pitch_scale + 0.5)
	thunder_repeat.tween_callback(play_distant_thunder.bind(volume_db - 2.0, 0.79))


func play_distant_thunder(volume_db: float, pitch: float) -> void:
	thunder.volume_db = volume_db
	thunder.pitch_scale = pitch
	thunder.play()


func stop_distant_thunder() -> void:
	if is_instance_valid(thunder_repeat):
		thunder_repeat.kill()
		thunder_repeat = null
	thunder.stop()


func _process(delta: float) -> void:
	if finished:
		return
	var step := minf(delta, 0.05 * Engine.time_scale)
	landing_age += step
	birds.volume_db = move_toward(birds.volume_db, -48.0 if state == State.JUMP else -22.0, step * 24.0)
	steam.advance(step)
	effect.advance(step)
	dust.advance(step, dust_flow, 0.35)
	var direction := 0.0
	if state == State.EXPLORE:
		direction = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	elif entering or (state == State.COMPLETE and saka.position.x < EXIT_X + 650.0):
		direction = 1.0
	saka.advance(direction, step)
	if entering and saka.position.x >= 800.0:
		entering = false
		state = State.EXPLORE
	if state == State.EXPLORE:
		cooperative_pause = maxf(0.0, cooperative_pause - step)
		ambient.volume_db = move_toward(ambient.volume_db, -18.0 if future else -25.0, step * 8.0)
		ambient.pitch_scale = move_toward(ambient.pitch_scale, 1.0, step * 0.4)
		update_past_thoughts()
		if not future and not gate_inspected and saka.position.x >= gate_stop - 190.0:
			prompt.show_above(saka, "Periksa gerbang")
		elif future and first_arrival_done and not rear_remark_seen and direction > 0.0 and saka.position.x >= jump_position.x + REAR_REMARK_DISTANCE:
			rear_remark_seen = true
			show_lines("rear_block", func() -> void: state = State.EXPLORE)
		elif future and first_arrival_done and not steam_seen and direction > 0.0 and is_equal_approx(saka.position.x, steam_stop):
			steam_seen = true
			milestone.emit("scene2_terhalang_uap")
			show_lines("steam", func() -> void: prepare_cue(true))
		elif second_jump and not future and saka.position.x >= EXIT_X:
			complete_route()
		else:
			prompt.hide()
	if state == State.CUE or state == State.READY:
		effect.advance_cue(step)
		if state == State.CUE and effect.cue_age >= cue_end:
			cue_index += 1
			if cue_index >= cue_lines.size():
				state = State.READY
				thought.text = ""
				effect.show_ready()
			else:
				thought.text = cue_lines[cue_index].speaker + ": " + cue_lines[cue_index].text
				cue_end += cue_lines[cue_index].hold
		if state == State.READY:
			prompt.show_above(saka, "Lompatan waktu", "Q")
	if thinking_time > 0.0 and state == State.EXPLORE:
		thinking_time -= step
		if thinking_time <= 0.0:
			thought.text = ""
			if cooperative_line_index == 1 and not future and not second_jump:
				cooperative_pause = COOPERATIVE_THOUGHT_PAUSE
	guide.visible = state == State.EXPLORE and thought.text.is_empty()
	update_view(step)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_ESCAPE:
		get_tree().quit()
	elif event.physical_keycode == KEY_E and state == State.EXPLORE and not future and not second_jump and absf(saka.position.x - gate_stop) <= 190.0:
		get_viewport().set_input_as_handled()
		inspect_gate()
	elif event.physical_keycode == KEY_Q and state == State.READY:
		get_viewport().set_input_as_handled()
		jump()


func complete_route() -> void:
	state = State.COMPLETE
	prompt.hide()
	guide.hide()
	thought.text = "Saka (batin): Bau kayu sama rempah… pasti ada gudang di depan."
	milestone.emit("scene2_selesai")
	await get_tree().create_timer(2.0).timeout
	completed.emit()


func stop_audio() -> void:
	ambient.stop()
	ambient.stream = null
	birds.stop()
	birds.stream = null
	stop_distant_thunder()
	thunder.stream = null
	effect.stop_audio()
