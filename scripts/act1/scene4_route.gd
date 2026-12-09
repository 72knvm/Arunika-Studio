extends SceneTree

const GAME_ART := preload("res://scripts/core/game_art.gd")

const VIEW := Vector2i(1672,941)

func _initialize() -> void:
	start_scene.call_deferred()

func start_scene() -> void:
	root.content_scale_size = VIEW
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.title = "KALA · Scene 4"
	var level := RouteLevel.new()
	level.manual_controls = true
	level.finished.connect(func() -> void:
		level.queue_free()
		await process_frame
		await process_frame
		quit()
	)
	root.add_child(level)


class RouteLevel extends Node2D:
	signal finished
	signal key_accepted
	signal dialogue_advanced
	signal walk_frame(delta: float)

	const WALKER := preload("res://scripts/act1/saka_walk.gd")
	const EFFECT := preload("res://scripts/act1/time_effect.gd")
	const DAM_GATE := preload("res://scripts/act1/dam_gate.gd")
	const OVERLOAD := preload("res://scripts/act1/resonance_overload.gd")
	const DIALOGUE_CAMERA := preload("res://scripts/act1/dialogue_camera.gd")
	const FONT := preload("res://assets/fonts/pixelify.ttf")
	const MANGROVE_BACKDROP := preload("res://assets/act1/mangrove/backdrop.png")
	const DOOMSDAY_SKY := preload("res://assets/world/ruins/sky.png")
	const DOOMSDAY_CITY := preload("res://assets/world/ruins/city.tres")
	const ART := "res://assets/act1/scene4/"
	const SOUND := "res://assets/audio/prolog/"
	const VIEW_SIZE := Vector2(1672,941)
	const FUTURE_ART_SIZE := Vector2i(418, 236)
	const FUTURE_ART_SCALE := Vector2(4, 4)
	const FOOTING := Vector2(652,799)
	const FUTURE_ANCHOR := Vector2(164,722)
	const DAM_ENTRY := Vector2(138,604)
	const RESONANCE_OFFSET := Vector2(240, -170)
	const TUNNEL_APPROACH := 1210.0
	const TUNNEL_MOUTH := 1400.0
	const TUNNEL_ART_SIZE := Vector2i(627, 236)
	const TUNNEL_SCALE := 941.0 / 236.0
	const TUNNEL_FLOOR := 206.0 * TUNNEL_SCALE
	const MARAN_ASIDE := Vector2(373, 198) * TUNNEL_SCALE
	const DIALOGUE_FLOOR_DEPTH := 190.0
	const TEMPLE_GATE_LEFT := Vector2(541, 109)
	const TEMPLE_GATE_RIGHT := Vector2(582, 95)
	const TEMPLE_GATE_LEFT_FOOT := Vector2(541, 190)
	const TEMPLE_GATE_RIGHT_FOOT := Vector2(582, 195)

	var future := false
	var manual_controls := false
	var continue_to_altar := false
	var start_at_tunnel := false
	var waiting_for_walk := false
	var skip_dialogue := false
	var dam_drained := false
	var walk_on_drained_floor := false
	var expected_key := KEY_NONE
	var dust_flow := 0.0
	var saka: Node2D
	var ambient: AudioStreamPlayer
	var water: AudioStreamPlayer
	var maran_foot: AudioStreamPlayer
	var confirm: AudioStreamPlayer
	var sync_error: AudioStreamPlayer
	var gate_rumble: AudioStreamPlayer
	var pipe_click: AudioStreamPlayer
	var stone_scrape: AudioStreamPlayer
	var temple_door_sound: AudioStreamPlayer
	var pendant_sound: AudioStreamPlayer
	var effect: Node2D
	var dialogue: Control
	var prompt: Control
	var mangrove_backdrop: Sprite2D
	var backdrop: Sprite2D
	var marker: Node2D
	var place: Label
	var controls_hint: Label
	var walking_caption: Label
	var curtain: ColorRect
	var past_art: Texture2D
	var backdrop_bottom: Sprite2D
	var future_foreground_art: Texture2D
	var future_acid_art: Texture2D
	var future_environment: Node2D
	var dam_art: Texture2D
	var dam_drained_art: Texture2D
	var dam_gate: Node2D
	var pull_pose: Sprite2D
	var tunnel: Node2D
	var maran: Sprite2D
	var maran_scanner: ColorRect
	var temple_gate: Polygon2D
	var temple_gate_left: Polygon2D
	var temple_gate_right: Polygon2D
	var temple_flash: Node2D
	var cue_active := false
	var started_at := 0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		past_art = load_art("foothill/master_682_lumpur.png")
		future_foreground_art = load_art("foothill/foreground_2150_pixel.png", FUTURE_ART_SIZE)
		future_acid_art = load_art("foothill/acid_2150_pixel.png", FUTURE_ART_SIZE)
		dam_art = load_art("dam/master_lumpur.png")
		dam_drained_art = load_art("dam/master_surut.png")
		mangrove_backdrop = add_art(self, MANGROVE_BACKDROP)
		mangrove_backdrop.name = "MangroveBackdrop"
		mangrove_backdrop.position = Vector2(0, -24)
		backdrop = add_art(self,past_art)
		backdrop_bottom = extend_art_below(backdrop)
		future_environment = add_future_environment(self, true)
		future_environment.hide()
		make_saka()
		make_ui()
		ambient = sound(SOUND + "wind.ogg",-27.0,true)
		water = sound("res://assets/act1/intro/surf.ogg",-26.0,true)
		confirm = sound(SOUND + "archive_select.ogg",-22.0)
		sync_error = sound(SOUND + "archive_error.ogg",-17.0)
		gate_rumble = sound(SOUND + "rumble.ogg",-19.0)
		effect = EFFECT.new()
		add_child(effect)
		effect.setup(self)
		saka.z_index = effect.fragment.z_index + 1
		started_at = Engine.get_process_frames()
		route.call_deferred()

	func load_art(path: String, _expected_size := Vector2i(VIEW_SIZE)) -> Texture2D:
		var image := GAME_ART.read_image(ART + path)
		return ImageTexture.create_from_image(image)

	func add_art(parent: Node, texture: Texture2D) -> Sprite2D:
		var item := Sprite2D.new()
		item.centered = false
		item.texture = texture
		parent.add_child(item)
		return item

	func extend_art_below(art: Sprite2D) -> Sprite2D:
		var edge := add_art(art, art.texture)
		var size := art.texture.get_size()
		edge.region_enabled = true
		edge.region_filter_clip_enabled = true
		edge.region_rect = Rect2(0, size.y - 1, size.x, 1)
		edge.position.y = size.y
		edge.scale.y = DIALOGUE_FLOOR_DEPTH / art.scale.y
		return edge

	func add_future_environment(parent: Node, flooded: bool) -> Node2D:
		var environment := Node2D.new()
		environment.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var sky := add_art(environment, DOOMSDAY_SKY)
		sky.name = "DoomsdaySky"
		sky.position.y = -86.0
		var city := add_art(environment, DOOMSDAY_CITY)
		city.name = "DoomsdayCity"
		city.position = Vector2(72, -38)
		city.scale = Vector2.ONE * 0.76
		var foreground := add_art(environment, future_foreground_art)
		foreground.name = "Foreground"
		foreground.scale = FUTURE_ART_SCALE
		extend_art_below(foreground)
		var acid := add_art(environment, future_acid_art)
		acid.name = "Acid"
		acid.scale = FUTURE_ART_SCALE
		acid.visible = flooded
		extend_art_below(acid)
		parent.add_child(environment)
		return environment

	func make_saka() -> void:
		saka = WALKER.new()
		saka.left_limit = 0.0
		saka.right_limit = VIEW_SIZE.x
		saka.display_height = 250.0
		saka.footstep_volume_db = -13.0
		saka.footstep_pitch = 0.89
		var shadow := Polygon2D.new()
		shadow.color = Color(0.08,0.12,0.14,0.23)
		shadow.polygon = PackedVector2Array([Vector2(-31,2),Vector2(-21,-3),
			Vector2(25,-3),Vector2(32,2),Vector2(22,7),Vector2(-23,7)])
		saka.add_child(shadow)
		var sprite := AnimatedSprite2D.new()
		sprite.name = "Sprite"
		saka.add_child(sprite)
		add_child(saka)
		saka.set_physics_process(false)
		saka.set_jarik_equipped(true)
		marker = Node2D.new()
		add_child(marker)

	func make_ui() -> void:
		var ui := CanvasLayer.new()
		ui.layer = 20
		add_child(ui)
		place = label(ui,Vector2(28,24),Vector2(1100,48),29)
		if manual_controls:
			controls_hint = label(ui,Vector2(750,27),Vector2(540,46),23)
			controls_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		walking_caption = label(ui,Vector2(60,852),Vector2(1552,48),32)
		walking_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dialogue = load("res://scenes/ui/dialogue_panel.tscn").instantiate()
		dialogue.playback_controls = manual_controls
		dialogue.position = Vector2(150, 166)
		dialogue.scale = Vector2.ONE * 0.82
		ui.add_child(dialogue)
		dialogue.advance_requested.connect(func() -> void: dialogue_advanced.emit())
		dialogue.conversation_skipped.connect(func() -> void:
			skip_dialogue = true
			dialogue_advanced.emit()
		)
		prompt = load("res://scenes/ui/interaction_prompt.tscn").instantiate()
		ui.add_child(prompt)
		prompt.hide()
		var transition := CanvasLayer.new()
		transition.layer = 90
		add_child(transition)
		curtain = ColorRect.new()
		curtain.size = VIEW_SIZE
		curtain.color = Color.BLACK
		curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
		transition.add_child(curtain)

	func label(parent: Node, at: Vector2, bounds: Vector2, point_size: int) -> Label:
		var result := Label.new()
		result.position = at
		result.size = bounds
		result.add_theme_font_override("font",FONT)
		result.add_theme_font_size_override("font_size",point_size)
		result.add_theme_color_override("font_color",Color("eee1bd"))
		result.add_theme_color_override("font_outline_color",Color("142a31"))
		result.add_theme_constant_override("outline_size",5)
		parent.add_child(result)
		return result

	func sound(path: String, volume: float, loop := false) -> AudioStreamPlayer:
		var player := AudioStreamPlayer.new()
		player.stream = load(path)
		assert(player.stream != null)
		if loop:
			player.stream = player.stream.duplicate()
			player.stream.loop = true
		player.volume_db = volume
		add_child(player)
		return player

	func capture_environment(target_future: bool) -> SubViewport:
		var capture := SubViewport.new()
		capture.size = Vector2i(VIEW_SIZE)
		capture.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		add_child(capture)
		if target_future:
			add_future_environment(capture, not dam_drained)
		elif is_instance_valid(dam_gate):
			var dam_bg := mangrove_backdrop.duplicate() as Sprite2D
			dam_bg.visible = true
			capture.add_child(dam_bg)
			add_art(capture, dam_art)
			capture.add_child(dam_gate.duplicate(0))
		else:
			var past_bg := mangrove_backdrop.duplicate() as Sprite2D
			past_bg.visible = true
			capture.add_child(past_bg)
			add_art(capture, past_art)
		capture.render_target_update_mode = SubViewport.UPDATE_ONCE
		return capture

	func _process(delta: float) -> void:
		if controls_hint != null:
			if waiting_for_walk:
				var ctrl := get_tree().root.get_node_or_null("ControllerInput")
				controls_hint.text = ctrl.pick_mode("A/D atau ←/→ · Jalan", "Stick / D-Pad · Jalan", "") if ctrl else ("A/D atau ←/→ · Jalan" if not get_tree().root.get_node("MobileInput").enabled else "")
			else:
				controls_hint.text = ""
		if effect != null:
			effect.advance(delta)
			if cue_active:
				effect.advance_cue(delta)
		walk_frame.emit(delta)

	func stand(at: Vector2, face_left := false) -> void:
		saka.position = at
		saka.facing_left = face_left
		advance_saka(0.0, 0.0)

	func advance_saka(direction: float, delta: float) -> void:
		saka.advance(direction, delta)
		if is_instance_valid(tunnel):
			var limit := TUNNEL_ART_SIZE.x * TUNNEL_SCALE - VIEW_SIZE.x
			tunnel.position.x = -roundf(clampf(saka.position.x - VIEW_SIZE.x * 0.44, 0.0, limit))
		if walk_on_drained_floor:
			var x: float = saka.position.x
			saka.position.y = FUTURE_ANCHOR.y + 42.0 * smoothstep(248.0, 296.0, x) + 50.0 * smoothstep(296.0, 360.0, x)

	func walk_to(target_x: float, seconds: float) -> void:
		if manual_controls:
			await walk_with_input(target_x)
			return
		await walk_automatically(target_x, seconds)

	func walk_automatically(target_x: float, seconds: float, stop_at_end := true, target_y := INF) -> void:
		var start_y: float = saka.position.y
		var target := Vector2(target_x, start_y if is_inf(target_y) else target_y)
		var direction := signf(target_x - saka.position.x)
		var elapsed := 0.0
		saka.move_speed = absf(target_x - saka.position.x) / seconds
		while elapsed < seconds and not is_equal_approx(elapsed, seconds):
			var frame_delta: float = await walk_frame
			var delta := minf(frame_delta, seconds - elapsed)
			elapsed += delta
			advance_saka(direction, delta)
			if not is_inf(target_y):
				saka.position.y = lerpf(start_y, target.y, smoothstep(0.0, 1.0, elapsed / seconds))
		if stop_at_end:
			stand(target,direction < 0.0)
		else:
			saka.position.x = target_x

	func walk_with_input(target_x: float) -> void:
		waiting_for_walk = true
		var start_x: float = saka.position.x
		var original_limits := Vector2(saka.left_limit, saka.right_limit)
		saka.left_limit = minf(start_x, target_x)
		saka.right_limit = maxf(start_x, target_x)
		saka.move_speed = 180.0
		while not is_equal_approx(saka.position.x, target_x):
			var delta: float = await walk_frame
			var right := Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
			var left := Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
			advance_saka(float(right) - float(left), delta)
		saka.left_limit = original_limits.x
		saka.right_limit = original_limits.y
		waiting_for_walk = false
		stand(Vector2(target_x, saka.position.y), target_x < start_x)

	func wait_for(seconds: float) -> void:
		var delay := create_tween()
		delay.tween_interval(seconds)
		await delay.finished

	func wait_for_action(key: Key, preview_seconds: float) -> void:
		if manual_controls:
			expected_key = key
			await key_accepted
		else:
			await wait_for(preview_seconds)

	func _unhandled_key_input(event: InputEvent) -> void:
		if expected_key == KEY_NONE or not event is InputEventKey:
			return
		if not event.pressed or event.echo or event.physical_keycode != expected_key:
			return
		get_viewport().set_input_as_handled()
		expected_key = KEY_NONE
		key_accepted.emit()

	func converse(entries: Array, summary: String, before_page := {}, focus_x := INF) -> void:
		var walking_position := position
		var walking_zoom := scale
		var feet := to_local(saka.global_position)
		if not is_inf(focus_x):
			feet.x = focus_x
		var bounds := Rect2(0, 0, VIEW_SIZE.x, VIEW_SIZE.y + DIALOGUE_FLOOR_DEPTH)
		if is_instance_valid(tunnel):
			bounds.position.x = tunnel.position.x
			bounds.size.x = TUNNEL_ART_SIZE.x * TUNNEL_SCALE
		var close_frame := DIALOGUE_CAMERA.focused_position(feet, VIEW_SIZE, bounds)
		await DIALOGUE_CAMERA.move(self, close_frame, Vector2.ONE * DIALOGUE_CAMERA.ZOOM, DIALOGUE_CAMERA.PUSH_IN_SECONDS)
		skip_dialogue = false
		dialogue.set_conversation_summary(summary)
		for page in entries.size():
			var entry: Array = entries[page]
			if before_page.has(page):
				dialogue.hide()
				var cue: Callable = before_page[page]
				await cue.call()
			dialogue.show_line(entry[0], entry[1])
			if manual_controls:
				await dialogue_advanced
			else:
				await wait_for(clampf(entry[1].length() / 26.0 + 1.0, 1.7, 4.5))
			if skip_dialogue:
				break
		dialogue.hide()
		await DIALOGUE_CAMERA.move(self, walking_position, walking_zoom, DIALOGUE_CAMERA.PULL_OUT_SECONDS)

	func first_resonance_dialogue() -> void:
		await wait_for(0.32)
		await converse([
			["Arkeo-Optics", "Resonansi waktu terdeteksi."],
			["Saka", "Lho, resonansi lagi?"],
			["Saka", "Di gerbang tadi sih ngebantu. Tapi kali ini bakal sama nggak, ya?"],
			["Arkeo-Optics", "Resonansi stabil. Sinkronisasi tersedia."],
			["Saka", "Stabil… terus kali ini gua bakal dibawa ke mana? Mau nggak mau, gua harus coba."]
		], "Optik menemukan resonansi di tepian. Saka mencoba lagi untuk mencari jalan ke seberang.")
		effect.show_ready()
		mark("dialog_resonansi_682_selesai")

	func fade(alpha: float, seconds: float) -> void:
		var tween := create_tween()
		tween.tween_property(curtain,"color:a",alpha,seconds)
		await tween.finished

	func mark(_tag: String) -> void:
		pass

	func start_resonance(to_future: bool) -> void:
		marker.position = saka.position
		var cue_center := marker.position + RESONANCE_OFFSET
		effect.begin_cue(to_future,cue_center)
		effect.fragment_material.set_shader_parameter("origin",marker.position + Vector2(0,-80))
		cue_active = true
		mark("resonansi_muncul")

	func show_jump_prompt() -> void:
		prompt.show_at(marker,Vector2(0,-saka.display_height - 104),"Pindah era","Q")
		mark("prompt_q")
		await wait_for_action(KEY_Q,1.50)
		prompt.hide()

	func retry_return_sync() -> void:
		cue_active = false
		effect.belt.modulate.a = 0.9
		await wait_for(0.18)
		effect.belt.modulate.a = 0.0
		effect.fragment.hide()
		effect.sounds.sync.stop()
		sync_error.play()
		mark("sinkronisasi_2150_gagal")
		await converse([
			["Arkeo-Optics", "Sinkronisasi gagal. Mencari ulang resonansi."],
			["Saka", "Lho… kok mati? Jangan sekarang, gua baru aja tahu harus ngapain."]
		], "Sinkronisasi gagal saat Saka mencoba kembali ke masa lalu. Optik mencari resonansi lagi.")
		await wait_for(2.0)
		start_resonance(false)
		mark("resonansi_2150_pulih")
		await wait_for(0.32)
		await converse([
			["Arkeo-Optics", "Resonansi stabil. Sinkronisasi tersedia."],
			["Saka", "Oke… kali ini jangan putus lagi."]
		], "Resonansi pulih. Saka siap mencoba lompatan waktu lagi.")
		effect.show_ready()

	func switch_era(to_future: bool) -> void:
		start_resonance(to_future)
		if to_future:
			await first_resonance_dialogue()
		else:
			await wait_for(0.78)
			await show_jump_prompt()
			await retry_return_sync()
		await show_jump_prompt()
		cue_active = false
		effect.begin_jump()
		await effect.jump_finished
		land_in_era(to_future)

	func land_in_era(to_future: bool) -> void:
		future = to_future
		mangrove_backdrop.visible = not future
		backdrop.visible = not future
		if not future:
			mangrove_backdrop.position = Vector2(0, -24)
			mangrove_backdrop.scale = Vector2.ONE
			backdrop.texture = past_art
			backdrop_bottom.texture = past_art
		future_environment.visible = future
		future_environment.get_node("Acid").visible = not dam_drained
		saka.footstep_pitch = 1.0 if future else 0.89
		place.text = "ASTANAPURA · SETELAH DOOMSDAY" if future else "KAKI BUKIT KUIL PESISIR · 682 M"
		stand(FUTURE_ANCHOR if future else FOOTING)
		ambient.volume_db = -31.0 if future else -27.0
		ambient.pitch_scale = 1.0
		water.volume_db = -39.0 if future else -26.0
		effect.release_captures()

	func setup_dam() -> void:
		mangrove_backdrop.position = Vector2(-470, -320)
		mangrove_backdrop.scale = Vector2.ONE * 1.45
		mangrove_backdrop.show()
		backdrop.texture = dam_art
		backdrop_bottom.texture = dam_art
		dam_gate = DAM_GATE.new()
		dam_gate.setup(dam_art, dam_drained_art)
		dam_gate.z_index = 1
		add_child(dam_gate)
		var pose_image := GAME_ART.read_image(ART + "foothill/saka_tarik_pasak.png")
		pull_pose = add_art(saka, ImageTexture.create_from_image(pose_image))
		pull_pose.material = saka.sprite.material
		var pose_scale: float = saka.display_height / 1220.0
		pull_pose.scale = Vector2.ONE * pose_scale
		pull_pose.position = -Vector2(490, 1380) * pose_scale
		pull_pose.hide()

	func remove_dam_pin(index: int) -> void:
		var pin: Vector2 = DAM_GATE.PIN_POSITIONS[index]
		await walk_to(pin.x - 30.0, 0.4 if index == 0 else 1.9)
		marker.position = pin + Vector2(26, -57)
		prompt.show_at(marker, Vector2.ZERO, "Cabut pasak kiri" if index == 0 else "Cabut pasak kanan")
		mark("prompt_pasak_%d" % (index + 1))
		await wait_for_action(KEY_E, 1.30)
		prompt.hide()
		confirm.play()
		saka.sprite.hide()
		pull_pose.show()
		await dam_gate.pull_pin(index)
		pull_pose.hide()
		saka.sprite.show()
		mark("pasak_%d_tercabut" % (index + 1))

	func forced_dam_jump() -> void:
		start_resonance(true)
		var overload := OVERLOAD.new()
		overload.name = "ForcedResonanceCharge"
		overload.rift_center = marker.position + RESONANCE_OFFSET
		overload.position = effect.belt.position
		overload.z_as_relative = false
		overload.z_index = effect.fragment.z_index
		saka.add_child(overload)
		sync_error.play()
		walking_caption.text = "Arkeo-Optics: Gangguan resonansi. Pembatalan gagal."
		mark("resonansi_tak_terkendali")
		await wait_for(OVERLOAD.SUCTION_START)
		walking_caption.text = "Saka: Lho? Gua belum—"
		cue_active = false
		effect.fragment.show()
		effect.belt.modulate.a = 0.9
		var pull := create_tween().set_parallel(true)
		pull.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		pull.tween_property(saka, "position", saka.position + Vector2(64, -34), OVERLOAD.SUCTION_DURATION)
		pull.tween_property(effect.fragment_material, "shader_parameter/jump", 0.10, OVERLOAD.SUCTION_DURATION)
		pull.tween_property(effect.fragment_material, "shader_parameter/glimpse", 0.62, OVERLOAD.SUCTION_DURATION)
		await pull.finished
		walking_caption.text = ""
		overload.queue_free()
		effect.sounds.rumble.stop()
		mark("lompatan_paksa")
		effect.begin_jump(true, effect.belt.global_position / VIEW_SIZE)
		await effect.jump_finished
		dam_gate.queue_free()
		dam_gate = null
		land_in_era(true)
		mark("tiba_2150_setelah_surut")

	func open_dam() -> void:
		await converse([
			["Saka", "Pintunya ditahan dua pasak kayu. Kalau satu dicabut, yang satunya masih nahan."],
			["Saka", "Gua cabut yang kiri dulu. Habis itu yang di ujung sana."]
		], "Dua pasak kayu menahan pintu air. Saka harus mencabut keduanya.")
		await remove_dam_pin(0)
		walking_caption.text = "Saka (batin): Satu lepas. Pintu masih ketahan."
		await wait_for(1.2)
		walking_caption.text = ""
		await remove_dam_pin(1)
		gate_rumble.play()
		water.volume_db = -16.0
		mark("pintu_air_jatuh")
		await dam_gate.drain()
		water.volume_db = -37.0
		dam_drained = true
		mark("air_bendungan_surut")
		walking_caption.text = "Saka (batin): Airnya turun… berhasil."
		await wait_for(0.85)
		await forced_dam_jump()
		await wait_for(0.45)
		await converse([
			["Saka", "Gua tadi nggak milih lompat. Kok bisa…?"],
			["Saka", "Bentar… asamnya udah surut. Terowongannya kebuka."]
		], "Resonansi menarik Saka ke Astanapura. Jalur terowongan sudah kering.")
		walk_on_drained_floor = true
		await walk_to(TUNNEL_APPROACH, 3.9)
		mark("depan_terowongan_2150")

	func explore_2150() -> void:
		await wait_for(0.55)
		await converse([
			["Saka", "Astanapura lagi…? Bagian sini juga hancur."],
			["Saka", "Terowongan itu… searah sama gua tadi, kan?"]
		], "Saka tiba di reruntuhan Astanapura dan melihat terowongan searah dengan jalan di masa lalu.")
		await walk_to(236,0.47)
		await converse([
			["Arkeo-Optics", "Peringatan. Cairan korosif terdeteksi."],
			["Saka", "Asam? Pantes warnanya aneh. Padahal tinggal turun, terus lurus…"],
			["Saka", "Bentar. Bendungan tadi nahan airnya. Kalau gua buka salurannya… bisa surut juga di sini?"],
			["Saka", "Ya udah. Gua balik dulu."]
		], "Cairan korosif menghalangi terowongan. Saka ingin membuka saluran bendungan di masa lalu agar jalurnya surut.")
		await walk_to(FUTURE_ANCHOR.x,0.50)
		stand(FUTURE_ANCHOR)

	func build_tunnel() -> void:
		tunnel = Node2D.new()
		tunnel.name = "Terowongan"
		add_child(tunnel)
		var walls := add_art(tunnel, load_art("terowongan/master_pintu_altar.png", TUNNEL_ART_SIZE))
		walls.scale = Vector2.ONE * TUNNEL_SCALE
		extend_art_below(walls)
		build_temple_gate(walls.texture)
		var foreground := add_art(tunnel, load_art("terowongan/pipa_depan.png", TUNNEL_ART_SIZE))
		foreground.name = "PipaDepan"
		foreground.scale = walls.scale
		foreground.z_index = 2

		saka.reparent(tunnel, false)
		saka.z_index = 4
		saka.right_limit = TUNNEL_ART_SIZE.x * TUNNEL_SCALE
		saka.position = Vector2(48.0 * TUNNEL_SCALE, TUNNEL_FLOOR)

		maran = add_art(tunnel, load_art("maran/pose_pistol_left.png", Vector2i(64, 144)))
		maran.name = "Maran"
		maran.position = Vector2(411, 198) * TUNNEL_SCALE
		maran.scale = Vector2.ONE * 2.0
		maran.offset = Vector2(-35, -136)
		maran.self_modulate = Color("353744")
		maran.z_index = 1
		maran_scanner = ColorRect.new()
		maran_scanner.position = Vector2(-1, -69)
		maran_scanner.size = Vector2(3, 2)
		maran_scanner.color = Color("c8faff")
		maran_scanner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		maran_scanner.hide()
		maran.add_child(maran_scanner)
		pipe_click = sound(SOUND + "archive_select.ogg", -13.0)
		maran_foot = sound(SOUND + "step_1.ogg", -16.0)
		pipe_click.pitch_scale = 0.70
		stone_scrape = sound(SOUND + "door_strain.ogg", -14.0)
		temple_door_sound = sound(SOUND + "door.ogg", -12.0)
		pendant_sound = sound(SOUND + "pendant.ogg", -22.0)

	func build_temple_gate(texture: Texture2D) -> void:
		temple_gate = Polygon2D.new()
		temple_gate.name = "GerbangKuil"
		temple_gate.scale = Vector2.ONE * TUNNEL_SCALE
		temple_gate.z_index = 1
		temple_gate.color = Color("0b121e")
		temple_gate.polygon = gate_section(0.0, 1.0)
		temple_gate.hide()
		tunnel.add_child(temple_gate)
		temple_gate_left = Polygon2D.new()
		temple_gate_left.texture = texture
		temple_gate.add_child(temple_gate_left)
		temple_gate_right = Polygon2D.new()
		temple_gate_right.texture = texture
		temple_gate.add_child(temple_gate_right)

		temple_flash = Node2D.new()
		temple_flash.scale = temple_gate.scale
		temple_flash.z_index = 1
		temple_flash.hide()
		tunnel.add_child(temple_flash)
		var reflection := Polygon2D.new()
		reflection.color = Color("a45ce34d")
		reflection.polygon = PackedVector2Array([
			Vector2(561, 191), Vector2(567, 192), Vector2(573, 199),
			Vector2(561, 199), Vector2(551, 195)
		])
		temple_flash.add_child(reflection)
		var seam := Line2D.new()
		seam.points = PackedVector2Array([Vector2(563, 103), Vector2(563, 190)])
		seam.width = 1.0
		seam.default_color = Color("e1a6ff")
		temple_flash.add_child(seam)

	func gate_section(left: float, right: float) -> PackedVector2Array:
		return PackedVector2Array([
			TEMPLE_GATE_LEFT.lerp(TEMPLE_GATE_RIGHT, left).round(),
			TEMPLE_GATE_LEFT.lerp(TEMPLE_GATE_RIGHT, right).round(),
			TEMPLE_GATE_LEFT_FOOT.lerp(TEMPLE_GATE_RIGHT_FOOT, right).round(),
			TEMPLE_GATE_LEFT_FOOT.lerp(TEMPLE_GATE_RIGHT_FOOT, left).round(),
		])

	func slide_temple_gate(progress: float) -> void:
		const SEAM := 0.54
		var travel := 0.38 * progress
		temple_gate_left.polygon = gate_section(0.0, SEAM - travel)
		temple_gate_left.uv = gate_section(travel, SEAM)
		temple_gate_right.polygon = gate_section(SEAM + travel, 1.0)
		temple_gate_right.uv = gate_section(SEAM, 1.0 - travel)

	func enter_tunnel() -> void:
		fade(1.0, 0.46)
		await walk_automatically(TUNNEL_MOUTH, 0.82, false)
		future_environment.hide()
		walk_on_drained_floor = false
		water.stop()
		ambient.volume_db = -35.0
		build_tunnel()
		place.text = "ASTANAPURA · TEROWONGAN"
		fade(0.0, 0.55)
		mark("masuk_terowongan")

		walking_caption.text = "Saka (batin): Kering sih… tapi bau asamnya masih nempel."
		await walk_automatically(168.0 * TUNNEL_SCALE, 2.6, false)
		walking_caption.text = "Saka (batin): Sepi amat. Yang kedengeran cuma langkah gua."
		await walk_automatically(303.0 * TUNNEL_SCALE, 3.0)
		walking_caption.text = ""
		await wait_for(0.35)
		await meet_maran()
		await enter_temple_gate()

	func meet_maran() -> void:
		pipe_click.play()
		mark("kokangan_di_balik_pipa")
		await converse([
			["Orang Asing", "Berhenti. Angkat tangan."],
			["Saka", "Oke, oke. Gua berhenti."],
			["Orang Asing", "Genangan asam di luar baru aja surut. Scanner gua sempat ngaco. Lu lihat apa pas masuk?"],
			["Saka", "Pas gua sampai, jalannya udah kering."],
			["Orang Asing", "Terus lu masuk sini buat apa?"],
			["Saka", "Nyari adik gua. Tara. Ada cahaya ungu di jembatan, terus dia ketarik masuk. Lu lihat dia?"],
			["Orang Asing", "Gua lihat cahaya ungu juga. Dari balik gerbang itu."],
			["Saka", "Kalau gitu gua cek."],
			["Orang Asing", "Denger itu? Tadi gua lihat ada makhluk aneh lewat di dalam."],
			["Saka", "Makhluk apaan?"],
			["Orang Asing", "Gua cuma sempat lihat bayangannya. Tapi dari info yang gua dapet, ada keris tua di altar. Katanya keris itu bisa ngelukain makhluk tadi."],
			["Saka", "Lu dapet info itu dari siapa?"],
			["Orang Asing", "Itu urusan gua. Kalau lu tetap mau masuk, cari kerisnya dulu."],
			["Saka", "Setidaknya kasih tau nama lu."],
			["Maran", "Maran."],
			["Saka", "Gua Saka."]
		], "Maran melihat cahaya ungu seperti yang menarik Tara. Dari balik gerbang, ia melihat bayangan makhluk aneh. Kata sumbernya, keris tua di altar bisa melukai makhluk itu.", {
			2: reveal_maran,
			6: lower_maran_weapon,
			8: play_stone_scrape,
			13: move_maran_aside,
		}, tunnel.position.x + 335.0 * TUNNEL_SCALE)
		if skip_dialogue:
			set_maran_idle()
			maran.self_modulate = Color.WHITE
			maran.position = MARAN_ASIDE
		maran.z_index = 1
		mark("maran_dialog_selesai")

	func reveal_maran() -> void:
		mark("maran_mulai_keluar")
		maran_foot.play()
		var reveal := create_tween().set_trans(Tween.TRANS_SINE)
		reveal.tween_property(maran, "position", Vector2(390, 201) * TUNNEL_SCALE, 0.28)
		reveal.parallel().tween_property(maran, "self_modulate", Color("9295a2"), 0.28)
		reveal.tween_callback(maran_foot.play)
		reveal.tween_property(maran, "position", Vector2(373.0 * TUNNEL_SCALE, TUNNEL_FLOOR), 0.34)
		reveal.parallel().tween_property(maran, "self_modulate", Color.WHITE, 0.34)
		await reveal.finished
		maran.z_index = 3
		maran_scanner.show()
		var scanner_pulse := maran_scanner.create_tween().set_loops(2)
		scanner_pulse.tween_property(maran_scanner, "modulate:a", 0.12, 0.18)
		scanner_pulse.tween_property(maran_scanner, "modulate:a", 1.0, 0.13)
		scanner_pulse.finished.connect(maran_scanner.hide)
		mark("maran_terlihat")

	func lower_maran_weapon() -> void:
		pendant_sound.play()
		await wait_for(0.36)
		set_maran_idle()
		await wait_for(0.20)

	func set_maran_idle() -> void:
		maran.texture = load_art("maran/master_idle_left.png", Vector2i(64, 144))

	func move_maran_aside() -> void:
		maran_foot.play()
		var step := create_tween().set_trans(Tween.TRANS_SINE)
		step.tween_property(maran, "position", MARAN_ASIDE, 0.34)
		await step.finished

	func play_stone_scrape() -> void:
		stone_scrape.play()
		await wait_for(stone_scrape.stream.get_length() + 0.20)

	func enter_temple_gate() -> void:
		mark("kontrol_kembali_di_terowongan")
		await walk_to(522.0 * TUNNEL_SCALE, 3.4)
		mark("saka_di_depan_gerbang_kuil")
		await play_stone_scrape()
		temple_flash.modulate.a = 0.0
		temple_flash.show()
		mark("kilatan_ungu_gerbang")
		var flash := create_tween()
		flash.tween_property(temple_flash, "modulate:a", 1.0, 0.12)
		flash.tween_property(temple_flash, "modulate:a", 0.32, 0.12)
		flash.tween_property(temple_flash, "modulate:a", 0.85, 0.10)
		flash.tween_property(temple_flash, "modulate:a", 0.0, 0.42)
		await flash.finished
		temple_flash.hide()
		await converse([
			["Saka (batin)", "Ungu yang sama kayak di jembatan…"],
			["Saka (batin)", "Kerisnya dulu. Baru gua cari asal cahayanya."]
		], "Saka melihat cahaya ungu dari celah gerbang. Ia akan mencari keris dulu sebelum menyelidiki cahayanya.", {1: hesitate_at_temple_gate})
		await walk_automatically(537.0 * TUNNEL_SCALE, 0.40)
		var sprite: AnimatedSprite2D = saka.get_node("Sprite")
		slide_temple_gate(0.0)
		temple_gate.show()
		temple_door_sound.play()
		var opening := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		opening.tween_property(sprite, "rotation", 0.12, 0.28)
		opening.parallel().tween_method(slide_temple_gate, 0.0, 1.0, 1.0)
		opening.tween_property(sprite, "rotation", 0.0, 0.18)
		await opening.finished
		mark("gerbang_kuil_terbuka")
		await walk_automatically(557.0 * TUNNEL_SCALE, 0.50, true, 197.0 * TUNNEL_SCALE)
		fade(1.0, 0.52)
		await walk_automatically(568.0 * TUNNEL_SCALE, 0.60, true, 190.0 * TUNNEL_SCALE)
		if continue_to_altar:
			return
		var next_scene := label(curtain, Vector2(0, 420), Vector2(VIEW_SIZE.x, 100), 58)
		next_scene.text = "SCENE 5"
		next_scene.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark("transisi_scene_5")
		await wait_for(1.6)

	func hesitate_at_temple_gate() -> void:
		var sprite: AnimatedSprite2D = saka.get_node("Sprite")
		var hesitation := create_tween().set_trans(Tween.TRANS_SINE)
		hesitation.tween_property(sprite, "rotation", 0.08, 0.24)
		hesitation.tween_interval(0.25)
		hesitation.tween_property(sprite, "rotation", 0.0, 0.20)
		await hesitation.finished

	func play_foothill_and_dam() -> void:
		place.text = "KAKI BUKIT KUIL PESISIR · 682 M"
		stand(Vector2(90,FOOTING.y))
		fade(0.0,0.65)
		walking_caption.text = "Saka (batin): Huft… akhirnya bisa napas lega."
		await walk_automatically(220,1.50)
		walking_caption.text = ""
		await walk_to(FOOTING.x,2.4)
		mark("ujung_tepian_bawah")
		await converse([
			["Saka", "Lho… habis jalannya?"],
			["Saka", "Ada mulut gua di seberang. Mungkin dari situ bisa masuk ke kuil."],
			["Saka", "Tapi dasar airnya aja nggak kelihatan. Gua nyebrangnya gimana?"]
		], "Jalan buntu di tepian yang dalam. Saka melihat mulut gua di seberang dan mencari cara untuk menyeberang.")
		await wait_for(0.65)
		await switch_era(true)
		mark("tiba_2150")
		await explore_2150()
		await switch_era(false)
		mark("kembali_682")
		await converse([
			["Saka", "Balik juga. Airnya masih setinggi tadi."],
			["Saka", "Gua periksa bendungannya dari dekat dulu. Harusnya ada yang bisa dibuka."]
		], "Saka kembali ke kaki bukit dan memutuskan memeriksa bendungan sebelum mencoba menyeberang.")
		prompt.show_above(saka,"Ke bendungan")
		mark("prompt_e_bendungan")
		await wait_for_action(KEY_E,1.40)
		confirm.play()
		prompt.hide()
		await fade(1.0,0.34)
		setup_dam()
		place.text = "BENDUNGAN KUIL PESISIR · 682 M"
		stand(DAM_ENTRY)
		fade(0.0,0.45)
		walking_caption.text = "Saka (batin): Nah, ini bendungannya."
		await walk_automatically(235,1.0)
		walking_caption.text = ""
		mark("tiba_bendungan")
		await walk_to(333,1.0)
		await open_dam()

	func route() -> void:
		ambient.play()
		water.play()
		if start_at_tunnel:
			dam_drained = true
			land_in_era(true)
			walk_on_drained_floor = true
			stand(Vector2(TUNNEL_APPROACH, FUTURE_ANCHOR.y))
			await fade(0.0, 0.5)
		else:
			await play_foothill_and_dam()
		await enter_tunnel()
		dialogue.typing.reset()
		dialogue.typing.stream = null
		for player: AudioStreamPlayer in [ambient, water, maran_foot, confirm, sync_error, gate_rumble, pipe_click, stone_scrape, temple_door_sound, pendant_sound]:
			player.stop()
			player.stream = null
		effect.stop_audio()
		mark("selesai")
		finished.emit()
