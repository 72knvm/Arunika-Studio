extends Node2D

const GAME_ART := preload("res://scripts/core/game_art.gd")

const WALKER := preload("res://scripts/act1/saka_walk.gd")
const GUARD := preload("res://scripts/act1/warehouse/guard.gd")
const OUTSIDE := preload("res://scripts/act1/warehouse/outside.gd")
const BREATH := preload("res://scripts/act1/warehouse/breath.gd")
const YARD := preload("res://scripts/act1/warehouse/yard.gd")
const WAREHOUSE := preload("res://scripts/act1/warehouse/warehouse.gd")
const INTERIOR := preload("res://scripts/act1/warehouse/interior.gd")
const PLAYBACK := preload("res://scripts/ui/playback_layout.gd")
const ART := "res://assets/act1/gudang/"
const VIEW := Vector2(1672,941)
const FLOOR_Y := 839.0
const ENTRY_X := 3200.0
const BUSH_HEIGHT := 255.0
const GUARD_DIALOGUE_ZOOM := 1.22
const FOREST := "res://assets/act1/mangrove/"
const PATROL_CHAT := ["Bau pala sampai ke pintu.", "Petinya harus tetap kering.", "Semoga giliran jagaku lekas selesai.", "Angin dari dermaga makin kencang."]
const INSPECTION_CHAT := ["Ada suara dekat peti ini?", "Hm… kukira tadi ada yang bergerak.", "Coba kulihat sela petinya.", "Barangkali cuma tikus."]
signal completed
signal quit_requested
signal milestone(label: String)
signal guard_line_advanced

enum State { PLAY, CUTSCENE, BREATH, TRANSITION, CAUGHT, DONE }
var state := State.TRANSITION
var area := "outside"
var area_walk_target := -INF
var is_hiding := false
var hiding_spot := -1
var suspicion := 0.0
var caught_count := 0
var hide_count := 0
var safe_passes := 0
var outside_passed := false
var inside_passed := false
var audio_enabled := true
var e_was_down := false
var ending := false
var thought_time := 0.0
var thought_text := ""
var patrol_step_age := 0.0
var guards: Array = []
var covers: Array = []
var covers_near: Array = []
var cover_markers: Array[Node2D] = []
var textures: Dictionary = {}
var stage: Node2D
var world: Node2D
var outside_art: Node2D
var outside_forest: Node2D
var inside_art: Node2D
var exit_art: Node2D
var saka: Node2D
var crate_peek: Sprite2D
var entering := false
var patrol_bubble: Control
var patrol_chat_time := 6.0
var patrol_line_time := 0.0
var recent_patrol_line := ""
var prompt: Control
var bubble: Control
var place: Label
var objective: Label
var guard_skip_button: Button
var guard_summary_modal: Control
var guard_summary := ""
var guard_conversation_skipped := false
var thought: Label
var guide: Label
var curtain: ColorRect
var caption: Label
var wind: AudioStreamPlayer
var water: AudioStreamPlayer
var birds: AudioStreamPlayer
var heartbeat: AudioStreamPlayer
var patrol_foot: AudioStreamPlayer
var click: AudioStreamPlayer
var exterior: RefCounted
var interior_briefed := false
var interior_departed := 0
var interior_deployed: Array[bool] = []
var interior_cleared := 0
var interior_inspector := -1
var interior_withdrawing := -1
var interior_check_wait := 0.0
var interior_route_hint := true
var breath: Control
var cinematic_bars: Array = []
var camera_left := 220.0
var camera_zoom := 1.0
var camera_scripted := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	audio_enabled = DisplayServer.get_name() != "headless"
	run.call_deferred()


func texture_file(path: String) -> Texture2D:
	if not textures.has(path):
		textures[path] = ImageTexture.create_from_image(GAME_ART.read_image(ART + path))
	return textures[path]


func art(parent: Node, texture: Texture2D, at: Vector2, scale_factor := Vector2.ONE, flip := false) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.position = at
	sprite.scale = scale_factor
	sprite.flip_h = flip
	parent.add_child(sprite)
	return sprite


func run() -> void:
	stage = Node2D.new()
	add_child(stage)
	world = Node2D.new()
	stage.add_child(world)
	build_environment()
	build_player()
	build_ui()
	build_audio()
	exterior = OUTSIDE.new(self)
	setup_area("outside")
	state = State.TRANSITION if entering else State.PLAY
	say("Saka (batin): Jalannya ketutup gudang... gua harus lewat dalam.",4.0)
	while is_inside_tree() and entering and not ending:
		await get_tree().process_frame


func build_environment() -> void:
	outside_art = Node2D.new()
	world.add_child(outside_art)
	outside_forest = build_forest(outside_art)
	WAREHOUSE.build(outside_art,texture_file("warehouse.png"),null,ENTRY_X,FLOOR_Y)
	YARD.build(outside_art,texture_file("interior.png"),null)
	inside_art = Node2D.new()
	world.add_child(inside_art)
	INTERIOR.build(inside_art,texture_file("interior.png"),null)
	exit_art = Node2D.new()
	world.add_child(exit_art)
	build_forest(exit_art)
	YARD.fence(exit_art,548,int(VIEW.x),797.0)
	WAREHOUSE.build_rear(exit_art,texture_file("belakang.png"),null,FLOOR_Y)


func build_forest(parent: Node2D) -> Node2D:
	var distant := Node2D.new()
	parent.add_child(distant)
	var background := ImageTexture.create_from_image(GAME_ART.read_image(FOREST + "backdrop.png"))
	for index in range(-1,3):
		art(distant,background,Vector2(index * 1672.0 * 1.4,797.0 - 797.0 * 1.4),Vector2.ONE * 1.4,absi(index) % 2 == 1)
	var ground := ImageTexture.create_from_image(GAME_ART.read_image(FOREST + "ground_mud.png"))
	for index in range(-1,9):
		art(parent,ground,Vector2(index * 792.0,797),Vector2.ONE,absi(index) % 2 == 1)
	return distant


func build_player() -> void:
	saka = Node2D.new()
	saka.set_script(WALKER)
	saka.display_height = 249.0 * 737.0 / 620.0
	saka.move_speed = 245.0
	saka.z_index = 10
	var shadow := Polygon2D.new()
	shadow.color = Color(0.06,0.10,0.10,0.24)
	shadow.polygon = PackedVector2Array([Vector2(-35,2),Vector2(-23,-3),Vector2(24,-3),Vector2(38,2),Vector2(25,8),Vector2(-24,8)])
	saka.add_child(shadow)
	var sprite := AnimatedSprite2D.new()
	sprite.name = "Sprite"
	saka.add_child(sprite)
	world.add_child(saka)
	saka.set_physics_process(false)
	saka.set_belt_equipped(true)
	saka.set_jarik_equipped(true)
	saka.advance(0,0)

	crate_peek = Sprite2D.new()
	crate_peek.texture = texture_file("saka_peek.png")
	crate_peek.centered = false
	crate_peek.region_enabled = true
	crate_peek.region_rect = Rect2(297,360,660,555)
	crate_peek.scale = Vector2.ONE * (88.0 / crate_peek.region_rect.size.x)
	crate_peek.z_index = 15
	crate_peek.hide()
	world.add_child(crate_peek)


func label(parent: Node, at: Vector2, font_size: int) -> Label:
	var result := Label.new()
	result.position = at
	result.add_theme_font_override("font",load("res://assets/fonts/pixelify.ttf"))
	result.add_theme_font_size_override("font_size",font_size)
	result.add_theme_color_override("font_color",Color("eee1bd"))
	result.add_theme_color_override("font_outline_color",Color("173135"))
	result.add_theme_constant_override("outline_size",5)
	parent.add_child(result)
	return result


func build_ui() -> void:
	var interface := CanvasLayer.new()
	interface.layer = 20
	stage.add_child(interface)
	place = label(interface,Vector2(26,24),28)
	objective = label(interface,Vector2(760,28),23)
	objective.size = Vector2(720,40)
	objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	thought = label(interface,Vector2(50,868),32)
	thought.size = Vector2(1572,55)
	thought.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guide = label(interface,Vector2(26,910),20)
	var ctrl_guide := get_tree().root.get_node_or_null("ControllerInput")
	if ctrl_guide:
		ctrl_guide.bind_callback(guide, _sync_warehouse_guide)
	else:
		_sync_warehouse_guide()
	prompt = load("res://scenes/ui/interaction_prompt.tscn").instantiate()
	interface.add_child(prompt)
	bubble = load("res://scenes/ui/floating_dialogue.tscn").instantiate()
	interface.add_child(bubble)
	bubble.auto_advance = true
	bubble.body.add_theme_font_override("normal_font",load("res://assets/fonts/pixelify.ttf"))
	if not audio_enabled:
		bubble.typing.stream = null
	bubble.advance_requested.connect(advance_guard_line)
	guard_skip_button = Button.new()
	guard_skip_button.text = "Skip"
	PLAYBACK.style_button(guard_skip_button)
	guard_skip_button.pressed.connect(open_guard_summary)
	interface.add_child(guard_skip_button)
	PLAYBACK.place_right(guard_skip_button, 1, true)
	guard_skip_button.hide()
	patrol_bubble = load("res://scenes/ui/floating_dialogue.tscn").instantiate()
	interface.add_child(patrol_bubble)
	patrol_bubble.auto_advance = false
	patrol_bubble.typing.stream = null
	breath = BREATH.new()
	interface.add_child(breath)
	breath.completed.connect(func() -> void:
		if area == "inside":
			finish_interior_inspection()
		else:
			exterior.inspection_completed()
	)
	breath.failed.connect(func() -> void:
		mark("napas_terlepas")
		caught()
	)
	for at in [Vector2.ZERO,Vector2(0,889)]:
		var bar := ColorRect.new()
		bar.position = at
		bar.size = Vector2(VIEW.x,52)
		bar.color = Color("0c1b20")
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		interface.add_child(bar)
		bar.hide()
		cinematic_bars.append(bar)
	var overlay := CanvasLayer.new()
	overlay.layer = 100
	stage.add_child(overlay)
	curtain = ColorRect.new()
	curtain.size = VIEW
	curtain.color = Color(0,0,0,0)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(curtain)
	caption = label(overlay,Vector2(100,420),36)
	caption.size = Vector2(1472,80)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.hide()


func audio(stream_path: String, volume: float) -> AudioStreamPlayer:
	var result := AudioStreamPlayer.new()
	result.stream = load(stream_path)
	result.volume_db = volume
	stage.add_child(result)
	return result


func build_audio() -> void:
	wind = audio("res://assets/audio/prolog/wind.ogg",-29)
	water = audio("res://assets/act1/intro/surf.ogg",-33)
	birds = audio("res://assets/audio/act1/forest_birds.ogg",-25)
	birds.name = "MangroveBirds"
	heartbeat = audio("res://assets/audio/act1/heartbeat.ogg",-50)
	heartbeat.name = "HiddenHeartbeat"
	wind.stream = wind.stream.duplicate()
	water.stream = water.stream.duplicate()
	birds.stream = birds.stream.duplicate()
	heartbeat.stream = heartbeat.stream.duplicate()
	(wind.stream as AudioStreamOggVorbis).loop = true
	(water.stream as AudioStreamOggVorbis).loop = true
	(birds.stream as AudioStreamOggVorbis).loop = true
	(heartbeat.stream as AudioStreamOggVorbis).loop = true
	if audio_enabled:
		wind.play()
		water.play()
		birds.play()
	patrol_foot = audio("res://assets/audio/prolog/step_2.ogg",-27)
	click = audio("res://assets/audio/prolog/archive_select.ogg",-27)


func make_guard(x: float, minimum: float, maximum: float, pace: float) -> Node2D:
	var guard := GUARD.new()
	guard.position = Vector2(x,FLOOR_Y)
	guard.left_end = minimum
	guard.right_end = maximum
	guard.speed = pace
	guard.z_index = 30
	world.add_child(guard)
	guards.append(guard)
	return guard


func reed_cover(x: float) -> void:
	var plant := Sprite2D.new()
	plant.texture = texture_file("bush.png")
	plant.centered = false
	plant.scale = Vector2.ONE * BUSH_HEIGHT / 153.0
	plant.position = Vector2(x - 220.0 * plant.scale.x * 0.5,FLOOR_Y - BUSH_HEIGHT)
	plant.z_index = 5
	world.add_child(plant)
	covers_near.append(plant)
	covers.append({"x":x,"radius":120.0,"kind":"semak"})


func crate_cover(center: float, points: Array, anchor: Vector2, at: Vector2) -> void:
	var shape := INTERIOR.place_cargo(world,texture_file("interior.png"),null,points,anchor,at)
	shape.z_index = 5
	covers_near.append(shape)
	var top := INF
	for point: Vector2 in points:
		top = minf(top,point.y)
	var lip_y := shape.position.y + top
	covers.append({"x":center,"radius":110.0,"kind":"peti","lip_y":lip_y})
	var marker := Node2D.new()
	marker.position = Vector2(center,lip_y - 17.0)
	marker.z_index = 24
	world.add_child(marker)
	var sign := label(marker,Vector2(-93,-42),26)
	sign.text = "SEMBUNYI"
	sign.size = Vector2(186,35)
	sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var arrow := Polygon2D.new()
	arrow.polygon = PackedVector2Array([Vector2(-9,-9),Vector2(9,-9),Vector2(0,2)])
	arrow.color = Color("eee1bd")
	marker.add_child(arrow)
	cover_markers.append(marker)
	marker.hide()


func setup_area(next_area: String) -> void:
	for guard in guards:
		guard.queue_free()
	guards.clear()
	interior_deployed.clear()
	interior_departed = 0
	interior_inspector = -1
	interior_withdrawing = -1
	interior_route_hint = true
	for marker in cover_markers:
		marker.queue_free()
	cover_markers.clear()
	for cover in covers_near:
		cover.queue_free()
	covers_near.clear()
	covers.clear()
	area = next_area
	saka.footstep_volume_db = -12.0 if area == "inside" else -14.0
	saka.footstep_pitch = 0.96 if area == "inside" else 0.88
	is_hiding = false
	hiding_spot = -1
	suspicion = 0.0
	breath.cancel()
	camera_scripted = false
	camera_zoom = 1.0
	cinematic(false)
	crate_peek.hide()
	saka.show()
	saka.position.y = FLOOR_Y
	outside_art.visible = area == "outside"
	inside_art.visible = area == "inside"
	exit_art.visible = area == "exit"
	if area == "outside":
		saka.position.x = 450
		saka.left_limit = 320
		saka.right_limit = ENTRY_X
		place.text = "DERMAGA — DEPAN GUDANG"
		objective.text = "Lewati penjagaan dan masuk gudang"
		make_guard(ENTRY_X - 240,400,ENTRY_X,205)
		make_guard(ENTRY_X - 80,540,ENTRY_X,190)
		for x in OUTSIDE.BUSHES:
			reed_cover(x)
		exterior.reset()
	elif area == "inside":
		saka.position.x = INTERIOR.PATROL_APPROACHES[interior_cleared]
		saka.left_limit = 150
		set_interior_walk_limit()
		place.text = "DI DALAM GUDANG"
		objective.text = "Lewati patroli menuju pintu belakang"
		for route in INTERIOR.GUARD_ROUTES:
			var guard := make_guard(route.start if interior_briefed else route.meeting_x,route.left,route.right,route.speed)
			guard.facing = route.facing if interior_briefed else (1 if guards.size() == 1 else -1)
			guard.turn_pause = 1.4
			guard.sight_distance = 205.0
			guard.advance(0,false)
			interior_deployed.append(interior_briefed)
		if interior_briefed:
			interior_departed = guards.size()
		crate_cover(INTERIOR.PATROL_COVERS[0],INTERIOR.CRATE,Vector2(604,811),Vector2(604,811))
		crate_cover(INTERIOR.PATROL_APPROACHES[1],INTERIOR.RIGHT_STACK,Vector2(1225,812),Vector2(INTERIOR.PATROL_APPROACHES[1],FLOOR_Y))
		crate_cover(INTERIOR.PATROL_COVERS[1],INTERIOR.LEFT_STACK,Vector2(430,809),Vector2(INTERIOR.PATROL_COVERS[1],FLOOR_Y))
		crate_cover(INTERIOR.PATROL_APPROACHES[2],INTERIOR.CRATE,Vector2(604,811),Vector2(INTERIOR.PATROL_APPROACHES[2],FLOOR_Y))
		crate_cover(INTERIOR.PATROL_COVERS[2],INTERIOR.RIGHT_STACK,Vector2(1225,812),Vector2(INTERIOR.PATROL_COVERS[2],FLOOR_Y))
		crate_cover(1225 + INTERIOR.EXTENSION,INTERIOR.RIGHT_STACK,Vector2(1225,812),Vector2(1225 + INTERIOR.EXTENSION,812))
	else:
		saka.position.x = WAREHOUSE.REAR_DOOR_CENTER
		saka.left_limit = WAREHOUSE.REAR_DOOR_CENTER - 55.0
		saka.right_limit = 1570
		place.text = "DERMAGA — BELAKANG GUDANG"
		objective.text = "Lanjut menuju bendungan"
	saka.advance(0,0)
	prompt.hide()
	bubble.hide()
	patrol_bubble.hide()
	patrol_chat_time = randf_range(4.0, 7.0)
	update_camera()


func advance_guard_line() -> void:
	if state == State.CUTSCENE:
		guard_line_advanced.emit()


func say(text: String, duration: float) -> void:
	thought_text = text
	thought_time = duration


func cinematic(enabled: bool) -> void:
	for bar in cinematic_bars:
		bar.visible = enabled


func begin_guard_conversation(summary: String) -> void:
	guard_summary = summary
	guard_conversation_skipped = false


func open_guard_summary() -> void:
	if not guard_skip_button.visible or is_instance_valid(guard_summary_modal):
		return
	bubble.set_process(false)
	guard_summary_modal = load("res://scripts/ui/menu_modal.gd").open_conversation_summary(stage, guard_summary, func() -> void:
		guard_conversation_skipped = true
		advance_guard_line()
	)
	guard_summary_modal.closed.connect(func() -> void:
		guard_summary_modal = null
		bubble.set_process(true)
	)


func guard_line(character: Node2D, text: String) -> void:
	if guard_conversation_skipped:
		return
	bubble.show_line(character,text)
	guard_skip_button.show()
	_sync_warehouse_guide()
	await guard_line_advanced
	guard_skip_button.hide()
	_sync_warehouse_guide()
	bubble.hide()


func _sync_warehouse_guide() -> void:
	if not is_instance_valid(guide):
		return
	var ctrl := get_tree().root.get_node_or_null("ControllerInput")
	var touch: bool = ctrl.touch_active if is_instance_valid(ctrl) else MobileInput.enabled
	if touch:
		guide.text = ""
		return
	var pad: bool = is_instance_valid(ctrl) and ctrl.gamepad_active
	var show_skip := is_instance_valid(guard_skip_button) and guard_skip_button.visible
	if pad:
		guide.text = "Stick / D-Pad · Jalan     X · Interaksi     RB · Atur napas" + ("     LT · Skip" if show_skip else "") + "     Start · Pause"
	else:
		guide.text = "A/D atau ←/→ · Jalan     E · Interaksi     SPASI · Atur napas" + ("     V · Skip" if show_skip else "") + "     Esc · Keluar"


func pan_camera(left: float, zoom: float, duration: float) -> void:
	camera_scripted = true
	var pan := create_tween().set_parallel(true)
	pan.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pan.tween_property(self,"camera_left",left,duration)
	pan.tween_property(self,"camera_zoom",zoom,duration)
	await pan.finished


func focus_guards(index: int) -> void:
	var center: float = (guards[0].position.x + guards[1].position.x) * 0.5 if index == 0 else guards[1].position.x
	await pan_camera(center - VIEW.x * 0.5 / GUARD_DIALOGUE_ZOOM, GUARD_DIALOGUE_ZOOM, 1.0)


func focus_player() -> void:
	await pan_camera(maxf(220.0,saka.position.x - 560.0),1.0,0.85)
	camera_scripted = false


func start_interior_briefing() -> void:
	state = State.CUTSCENE
	objective.text = "Dengarkan penjaga"
	cinematic(true)
	var center: float = (guards.front().position.x + guards.back().position.x) * 0.5
	await pan_camera(center - VIEW.x * 0.5 / GUARD_DIALOGUE_ZOOM, GUARD_DIALOGUE_ZOOM, 0.85)
	if ending:
		return
	mark("obrolan_tiga_penjaga_gudang")
	begin_guard_conversation("Tiga penjaga memeriksa kiriman peti dan berpencar untuk patroli. Saka harus melewati mereka untuk mencapai pintu belakang.")
	for line in INTERIOR.GUARD_LINES:
		guards[line[0]].facing = 1 if line[0] == 0 else -1
		guards[line[0]].advance(0,false)
		await guard_line(guards[line[0]],line[1])
		if ending:
			return
	for index in range(guards.size()):
		interior_departed += 1
		mark("penjaga_gudang_%d_berangkat" % (index + 1))
		await get_tree().create_timer(0.85).timeout
		if ending:
			return
	await pan_camera(0.0,1.0,0.85)
	if ending:
		return
	camera_scripted = false
	interior_briefed = true
	state = State.PLAY
	cinematic(false)
	objective.text = "Lewati patroli menuju pintu belakang"
	say("Saka (batin): Peti bertanda bisa buat sembunyi. Kalau diperiksa, tahan napas.",5.0)
	mark("patroli_gudang_dimulai")


func update_interior_guard(index: int, delta: float) -> void:
	var guard = guards[index]
	if index == interior_inspector:
		if state == State.BREATH:
			guard.facing = -1 if int(breath.elapsed) % 2 == 0 else 1
			guard.advance(delta,false)
			return
		if state == State.PLAY:
			interior_check_wait -= delta
			if interior_check_wait > 0.0:
				guard.advance(delta,false)
			elif guard.move_toward_position(saka.position.x + 96.0,delta):
				begin_interior_inspection()
			return
	if index >= interior_departed or state not in [State.PLAY,State.CUTSCENE]:
		guard.advance(delta,false)
		return
	if interior_deployed[index]:
		guard.advance(delta,state == State.PLAY)
		return
	var route: Dictionary = INTERIOR.GUARD_ROUTES[index]
	if guard.move_toward_position(route.start,delta):
		interior_deployed[index] = true
		guard.facing = route.facing
		guard.advance(0,false)


func set_interior_walk_limit() -> void:
	saka.right_limit = INTERIOR.EXIT_X if interior_cleared == INTERIOR.PATROL_COVERS.size() else INTERIOR.PATROL_COVERS[interior_cleared] + 130.0


func begin_interior_inspection() -> void:
	state = State.BREATH
	prompt.hide()
	var guard = guards[interior_inspector]
	guard.facing = -1
	guard.advance(0,false)
	objective.text = "Penjaga sedang memeriksa peti"
	show_patrol_chatter(guard, INSPECTION_CHAT)
	say("Saka (batin): Jangan sampai kedengeran...",3.0)
	breath.begin(INTERIOR.INSPECTION_SECONDS[interior_inspector])
	mark("napas_gudang_%d_dimulai" % (interior_inspector + 1))


func show_patrol_chatter(guard: Node2D, lines: Array) -> void:
	var choices := lines.duplicate()
	choices.erase(recent_patrol_line)
	recent_patrol_line = choices.pick_random()
	patrol_bubble.show_line(guard, recent_patrol_line)
	patrol_line_time = minf(3.8, patrol_bubble.get_page_duration(recent_patrol_line))
	patrol_chat_time = randf_range(6.0, 11.0)


func update_patrol_chatter(delta: float) -> void:
	if area != "inside" or state not in [State.PLAY, State.BREATH]:
		patrol_bubble.hide()
		return
	patrol_line_time = maxf(0.0, patrol_line_time - delta)
	if is_zero_approx(patrol_line_time):
		patrol_bubble.hide()
	if state != State.PLAY or interior_inspector >= 0:
		return
	patrol_chat_time -= delta
	if patrol_chat_time > 0.0:
		return
	for guard in guards:
		if guard.walking and absf(guard.position.x - saka.position.x) < 530.0:
			show_patrol_chatter(guard, PATROL_CHAT)
			return
	patrol_chat_time = 1.0


func finish_interior_inspection() -> void:
	var index := interior_inspector
	interior_inspector = -1
	interior_withdrawing = index
	interior_cleared += 1
	interior_route_hint = true
	safe_passes += 1
	set_interior_walk_limit()
	guards[index].facing = -1
	guards[index].pause_left = 0.0
	state = State.PLAY
	objective.text = "Tunggu penjaga menjauh"
	say("Saka (batin): Aman. Tunggu dia menjauh dulu.",3.0)
	mark("napas_gudang_%d_berhasil" % (index + 1))


func nearby_cover() -> int:
	var selected := -1
	var distance := INF
	for index in range(covers.size()):
		var offset: float = absf(saka.position.x - covers[index].x)
		if offset < covers[index].radius and offset < distance:
			selected = index
			distance = offset
	return selected


func interact() -> void:
	if state == State.CUTSCENE:
		if not bubble.visible or is_instance_valid(guard_summary_modal):
			return
		if bubble.body.visible_characters != -1 and bubble.body.visible_characters < bubble.body.get_total_character_count():
			bubble.reveal_all()
		else:
			advance_guard_line()
		return
	if state != State.PLAY:
		return
	if is_hiding:
		if interior_inspector < 0 and interior_withdrawing < 0:
			set_hidden(false)
	elif area == "outside" and exterior.is_clear() and saka.position.x >= ENTRY_X - 115:
		outside_passed = true
		change_area("inside")
	elif area == "inside" and saka.position.x >= INTERIOR.EXIT_REACH:
		inside_passed = true
		change_area("exit")
	elif nearby_cover() >= 0:
		hiding_spot = nearby_cover()
		set_hidden(true)


func set_hidden(value: bool) -> void:
	is_hiding = value
	if value:
		hide_count += 1
		var cover: Dictionary = covers[hiding_spot]
		saka.position.x = cover.x
		saka.hide()
		if cover.kind == "semak":
			covers_near[hiding_spot].texture = texture_file("bush_hide.png")
		else:
			var peek_size := crate_peek.region_rect.size * crate_peek.scale
			crate_peek.position = Vector2(cover.x - peek_size.x / 2.0,cover.lip_y + 4.0 - peek_size.y)
			crate_peek.show()
			if interior_cleared < INTERIOR.PATROL_COVERS.size() and is_equal_approx(saka.position.x,INTERIOR.PATROL_COVERS[interior_cleared]):
				interior_inspector = interior_cleared
				interior_deployed[interior_inspector] = true
				interior_check_wait = 1.0
				objective.text = "Bersiap tahan napas"
		suspicion = 0
		covers_near[hiding_spot].z_index = 20
		mark("sembunyi_semak" if area == "outside" else "sembunyi_peti")
		if area == "outside":
			var ctrl_say := get_tree().root.get_node_or_null("ControllerInput")
			var breath_msg: String = ctrl_say.pick_mode("Tekan SPASI di zona warna untuk menjaga napas.", "Tekan RB di zona warna untuk menjaga napas.", "Ketuk Napas di zona warna untuk menjaga napas.") if ctrl_say else "Tekan SPASI di zona warna untuk menjaga napas."
			say(breath_msg,4.5)
	else:
		crate_peek.hide()
		saka.show()
		if area == "inside":
			interior_inspector = -1
			objective.text = "Lewati patroli menuju pintu belakang"
		if hiding_spot >= 0:
			covers_near[hiding_spot].z_index = 5
			if covers[hiding_spot].kind == "semak":
				covers_near[hiding_spot].texture = texture_file("bush.png")
		hiding_spot = -1
		mark("keluar_persembunyian_" + area)
	if audio_enabled:
		click.play()


func change_area(next_area: String) -> void:
	state = State.TRANSITION
	prompt.hide()
	say("",0)
	var fade := create_tween()
	fade.tween_property(curtain,"color:a",1.0,0.35)
	await fade.finished
	setup_area(next_area)
	var left_limit: float = saka.left_limit
	if next_area == "inside":
		area_walk_target = saka.position.x
		saka.position.x -= 100.0
		saka.left_limit = saka.position.x
		say("Saka (batin): Baunya rempah banget di sini…",2.5)
	else:
		area_walk_target = WAREHOUSE.REAR_WALK_OUT_X
		say("Saka (batin): Akhirnya bisa keluar.",2.5)
	var reveal := create_tween()
	reveal.tween_property(curtain,"color:a",0.0,0.45)
	await reveal.finished
	while is_inside_tree() and not ending and saka.position.x < area_walk_target:
		await get_tree().process_frame
	if ending or not is_inside_tree():
		return
	saka.left_limit = left_limit
	area_walk_target = -INF
	state = State.PLAY
	if next_area == "exit":
		say("Saka: Aman. Sekarang tinggal cari jalan ke arah bendungan.",4.3)
	if next_area == "inside" and not interior_briefed:
		await start_interior_briefing()


func caught() -> void:
	if state == State.CAUGHT:
		return
	state = State.CAUGHT
	if area == "outside":
		exterior.cancel()
	breath.cancel()
	caught_count += 1
	prompt.hide()
	bubble.hide()
	mark("ketahuan")
	var fade := create_tween()
	fade.tween_property(curtain,"color:a",1.0,0.25)
	await fade.finished
	caption.text = "Ketahuan..."
	caption.show()
	await get_tree().create_timer(0.6).timeout
	setup_area(area)
	caption.hide()
	var reveal := create_tween()
	reveal.tween_property(curtain,"color:a",0.0,0.4)
	await reveal.finished
	state = State.PLAY
	say("Cari peti bertanda dan atur napas saat diperiksa." if area == "inside" else "Tunggu sampai penjaga lewat sebelum keluar.",3)
	mark("ulang_dari_checkpoint")


func update_camera() -> void:
	if not camera_scripted:
		if area == "outside":
			camera_left = maxf(220.0,saka.position.x - 560.0)
		elif area == "inside":
			camera_left = clampf(saka.position.x - 640.0,0.0,INTERIOR.WIDTH - VIEW.x)
		else:
			camera_left = 0.0
		camera_zoom = 1.0
	world.scale = Vector2.ONE * camera_zoom
	world.position = Vector2(-roundf(camera_left * camera_zoom),roundf(FLOOR_Y * (1.0 - camera_zoom)))
	# Scene2 uses a distant forest moving at22% of the ground/camera speed.
	outside_forest.position.x = roundf(camera_left * 0.78) if area == "outside" else 0.0
	get_tree().root.canvas_transform = Transform2D.IDENTITY


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		finish.call_deferred()
	elif event.physical_keycode == KEY_V and is_instance_valid(guard_skip_button) and guard_skip_button.visible and not is_instance_valid(guard_summary_modal):
		get_viewport().set_input_as_handled()
		open_guard_summary()


func _process(delta: float) -> void:
	if saka == null or ending:
		return
	var step := minf(delta, 0.05 * Engine.time_scale)
	var pressed := Input.is_physical_key_pressed(KEY_E)
	if pressed and not e_was_down:
		interact()
	e_was_down = pressed
	var direction := 0.0
	if state == State.PLAY and not is_hiding:
		direction = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
		if area == "outside" and saka.position.x >= ENTRY_X:
			direction = minf(direction,0.0)
	elif state == State.TRANSITION and saka.position.x < area_walk_target:
		direction = 1.0
	elif entering or (state == State.DONE and saka.position.x < saka.right_limit):
		direction = 1.0
	var old_x: float = saka.position.x
	saka.advance(direction,step)
	if state == State.TRANSITION and old_x < area_walk_target:
		saka.position.x = minf(saka.position.x, area_walk_target)
	if entering and saka.position.x >= 580.0:
		entering = false
		state = State.PLAY
	var moving := not is_equal_approx(saka.position.x,old_x)
	if area == "inside" and direction > 0.0 and not moving and interior_cleared < INTERIOR.PATROL_COVERS.size() and interior_route_hint:
		interior_route_hint = false
		say("Saka (batin): Gua mesti sembunyi di peti bertanda dulu.",3.5)
	var seen := false
	var patrol_moving := false
	if area == "outside":
		exterior.tick(step)
	for index in range(guards.size()):
		var guard = guards[index]
		if area == "inside":
			update_interior_guard(index,step)
		var searching: bool = interior_deployed[index] if area == "inside" else exterior.can_detect(index)
		guard.vision.visible = state == State.PLAY and searching and absf(guard.position.x - saka.position.x) < 520
		var exposed: bool = state == State.PLAY and searching and not is_hiding and guard.sees(saka.position)
		guard.alarm = move_toward(guard.alarm,1.0 if exposed else 0.0,step * (2.0 if exposed else 2.5))
		seen = seen or exposed
		patrol_moving = patrol_moving or guard.walking
	update_patrol_chatter(step)
	if state == State.PLAY and interior_withdrawing >= 0 and guards[interior_withdrawing].position.x <= saka.position.x - 100.0:
		interior_withdrawing = -1
		objective.text = "Aman untuk lanjut"
	if state == State.BREATH:
		breath.tick(step / Engine.time_scale,Input.is_physical_key_pressed(KEY_SPACE))
	if state == State.PLAY:
		suspicion = move_toward(suspicion,1.0 if seen else 0.0,step * (2.0 if seen else 2.5))
		if suspicion >= 1.0:
			caught()
		elif area == "exit" and saka.position.x >= 1180.0:
			complete()
	if state == State.PLAY:
		if is_hiding:
			if interior_inspector >= 0 or interior_withdrawing >= 0:
				prompt.hide()
			else:
				prompt.show_above(saka,"Keluar " + covers[hiding_spot].kind)
		elif area == "outside" and exterior.is_clear() and saka.position.x >= ENTRY_X - 115:
			prompt.show_above(saka,"Masuk gudang")
		elif area == "inside" and saka.position.x >= INTERIOR.EXIT_REACH:
			prompt.show_above(saka,"Pintu belakang")
		elif nearby_cover() >= 0:
			prompt.show_above(saka,"Bersembunyi")
		else:
			prompt.hide()
	else:
		prompt.hide()
	if area == "inside":
		var nearby := nearby_cover()
		for index in range(cover_markers.size()):
			cover_markers[index].visible = state == State.PLAY and index != nearby
	thought_time = maxf(0.0,thought_time - step)
	thought.text = thought_text if thought_time > 0 else ("TERSEMBUNYI" if is_hiding else "")
	thought.modulate = Color("bdd0ad") if is_hiding else Color.WHITE
	patrol_step_age += step
	if audio_enabled and patrol_moving and patrol_step_age >= 0.47:
		patrol_step_age = 0
		patrol_foot.pitch_scale = 0.78
		patrol_foot.play()
	update_ambience(step / Engine.time_scale)
	update_camera()
	return


func complete() -> void:
	state = State.DONE
	prompt.hide()
	say("Saka (batin): Nah… lebih adem. Bukitnya harusnya nggak jauh.",2.1)
	mark("selesai")
	await get_tree().create_timer(1.25).timeout
	var fade := create_tween()
	fade.tween_property(curtain,"color:a",1.0,0.4)
	await fade.finished
	await finish(true)


func mark(tag: String) -> void:
	milestone.emit(tag)


func update_ambience(delta: float) -> void:
	var indoors := area == "inside"
	water.volume_db = move_toward(water.volume_db, -44.0 if indoors else -33.0, delta * 14.0)
	wind.volume_db = move_toward(wind.volume_db, -41.0 if indoors else -29.0, delta * 14.0)
	birds.volume_db = move_toward(birds.volume_db, -53.0 if indoors else -25.0, delta * 26.0)
	if not audio_enabled:
		return
	if indoors and birds.volume_db <= -52.0:
		birds.stop()
	elif not indoors and not birds.playing:
		birds.play()
	var hidden := is_hiding and state in [State.PLAY, State.BREATH]
	var tension: float = 1.0 - breath.air / 100.0 if state == State.BREATH else 0.0
	if hidden and not heartbeat.playing:
		heartbeat.play()
	heartbeat.pitch_scale = move_toward(heartbeat.pitch_scale, lerpf(1.0, 1.25, tension), delta)
	var heartbeat_target := -50.0
	if hidden:
		heartbeat_target = lerpf(-13.0, -7.0, tension) if state == State.BREATH else -18.0
	heartbeat.volume_db = move_toward(heartbeat.volume_db, heartbeat_target, delta * 95.0)
	if not hidden and heartbeat.playing and heartbeat.volume_db <= -49.5:
		heartbeat.stop()


func finish(completed_run := false) -> void:
	if ending:
		return
	ending = true
	breath.cancel()
	bubble.hide()
	bubble.typing.reset()
	bubble.typing.stream = null
	for player: AudioStreamPlayer in [wind,water,birds,heartbeat,patrol_foot,click]:
		player.stop()
		player.stream = null
	stage.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	if completed_run:
		completed.emit()
	else:
		quit_requested.emit()
