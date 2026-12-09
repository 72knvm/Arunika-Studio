extends SceneTree

const GAME_ART := preload("res://scripts/core/game_art.gd")

const VIEW := Vector2i(1672, 941)


func _initialize() -> void:
	start_scene.call_deferred()


func start_scene() -> void:
	root.title = "KALA · Gema Altar"
	root.content_scale_size = VIEW
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	var altar := AltarLevel.new()
	root.add_child(altar)


class EchoSection extends Node2D:
	var plaque_icons: Array[Sprite2D] = []
	var seal_icons: Array[Sprite2D] = []
	var clue_icon: Sprite2D
	var bridge: Sprite2D


class AltarLevel extends Node2D:
	signal dialogue_advanced
	signal act_finished
	enum PullPhase { IDLE, PULLING, WARNING, LUNGE }

	const WALKER := preload("res://scripts/act1/saka_walk.gd")
	const FONT := preload("res://assets/fonts/pixelify.ttf")
	const DIALOGUE_PANEL := "res://scenes/ui/dialogue_panel.tscn"
	const KEY_PROGRESS = preload("res://scripts/ui/key_progress.gd")
	const TAP_PRESSURE = preload("res://scripts/core/tap_pressure.gd")
	const DIALOGUE_CAMERA = preload("res://scripts/act1/dialogue_camera.gd")
	const ART := "res://assets/act1/scene5/"
	const SOUND := "res://assets/audio/prolog/"
	const GLYPH_REGIONS := [Rect2(262, 78, 217, 584), Rect2(849, 252, 474, 274), Rect2(1537, 246, 547, 269)]
	const NOTES := [1.24, 0.70, 0.94]
	const ORDERS := [[1, 2, 0], [2, 0, 1, 0], [0, 2, 1, 2, 0]]
	const BRIDGE_LINES := [
		["Buset… batunya bisa geser sendiri.", "Kalau yang berikutnya gua geser sendiri aja… bisa kali, ya?"],
		["Lho… bunyi ukiran yang terakhir kedengeran lagi dari seberang.", "Cuma gema, kan?"],
		["Oh… itu tangganya. Tinggi juga.", "Sebentar lagi, Tara."],
	]
	const BRIDGE_SUMMARIES := [
		"Jalur pertama bergeser terbuka. Saka beranjak ke prasasti berikutnya.",
		"Jalur kedua terbuka. Nada terakhir dari ukiran terdengar kembali dari seberang.",
		"Jalur ketiga terbuka. Obor menerangi tangga menuju altar.",
	]
	const NOTE_LENGTHS := [0.54, 0.39, 0.30]
	const PLAQUE_X := [582.0, 888.0, 1068.0]
	const PRASASTI_X := 391.0
	const HALL_WIDTH := 1671.0
	const ENTRANCE_WIDTH := HALL_WIDTH
	const PUZZLE_LOOK_X := ENTRANCE_WIDTH + PRASASTI_X - 63.0
	const GAP_START := 1288.0
	const GAP_END := 1490.0
	const GAP_PROMPT_X := 1248.0
	const FLOOR := 792.0
	const WALL_REGION := Rect2(0, 0, HALL_WIDTH, 580)
	const PAVING_TOP := 774.0
	const PAVING_OFFSET := FLOOR - PAVING_TOP
	const PAVING_PERIOD := HALL_WIDTH / 3.0
	const PAVING_REGION := Rect2(0, 274, 2172, 174)
	const PAVING_SCALE := Vector2(PAVING_PERIOD / PAVING_REGION.size.x, 56.0 / PAVING_REGION.size.y)
	const FOUNDATION_REGION := Rect2(535, 830, 455, 111)
	const BRIDGE_REGION := Rect2((GAP_START - 2.0 * PAVING_PERIOD) / PAVING_SCALE.x, PAVING_REGION.position.y, (GAP_END - GAP_START) / PAVING_SCALE.x, PAVING_REGION.size.y)
	const PILLAR_CENTERS := [274.0, 779.0, 1194.0]
	const WALK_SPEED := 245.0
	const CLIMB_SPEED := 230.0
	const STAIR_HALL_X := ENTRANCE_WIDTH + HALL_WIDTH * 3.0
	const STAIRS_START_X := STAIR_HALL_X + 335.0
	const STAIR_PIXEL := 4.0
	const STAIR_STEP_SIZE := Vector2(72, 32)
	const STAIR_STEP_COUNT := 58
	const STAIR_RUN := STAIR_STEP_SIZE.x * STAIR_STEP_COUNT
	const STAIR_TORCH_OFFSETS := [274.0, 779.0, 1194.0, HALL_WIDTH + 274.0, HALL_WIDTH + 1194.0, 2.0 * HALL_WIDTH + 274.0, 2.0 * HALL_WIDTH + 779.0]
	const STAIR_INTRO_TORCH_COUNT := 3
	const TORCH_DIM := Color("66616a")
	const SUMMIT_X := STAIRS_START_X + STAIR_RUN
	const SUMMIT_FLOOR := FLOOR - STAIR_STEP_SIZE.y * STAIR_STEP_COUNT
	const ALTAR_X := SUMMIT_X + 3276.0
	const ALTAR_SCALE := 4.0
	const ALTAR_NOTCH := Vector2(49, 2)
	const ALTAR_POSITION := Vector2(ALTAR_X - ALTAR_NOTCH.x * ALTAR_SCALE, SUMMIT_FLOOR - 40.0 * ALTAR_SCALE)
	const KERIS_REST := ALTAR_POSITION + ALTAR_NOTCH * ALTAR_SCALE + Vector2(0, 6)
	const WORLD_END := ALTAR_X + VIEW.x * 0.58
	const DIALOGUE_FLOOR_DEPTH := 160.0
	const DIALOGUE_BOUNDS := Rect2(0, -VIEW.y * 3.0, WORLD_END, VIEW.y * 4.0 + DIALOGUE_FLOOR_DEPTH)
	const MONSTER_REGION := Rect2(30, 90, 1730, 740)
	const MONSTER_OFFSETS := [-677.0, -340.0, 340.0, 677.0]
	const MONSTER_CLOSE := [-493.0, -232.0, 232.0, 493.0]
	const MONSTER_WIDTHS := [368.0, 492.0, 492.0, 368.0]
	const MONSTER_ENTRANCE_ORDER := [1, 2, 0, 3]
	const LUNGING_MONSTER := 2
	const PULL_WARNING_AT := 25.0
	const PULL_PANIC_AT := 36.0
	const PULL_TARA_AT := 72.0
	const PULL_MIN_TAPS := 25
	const PULL_IDLE_LIMIT := 3.5
	const PULL_CLOSEUP := 1.72
	const KERIS_STRAIN_VOLUME := -15.0
	const KERIS_MUSIC_START_DB := -19.0
	const KERIS_MUSIC_PEAK_DB := -11.0
	const LUNGE_WINDUP := 0.16
	const LUNGE_DURATION := 0.28
	const BLACKOUT_BEFORE_END_CARD := 1.50
	const CLIMB_CAPTIONS := [
		"Huft… dari bawah kayaknya nggak setinggi ini.",
		"Serius, ini tangga nggak ada abisnya, apa?",
	]
	const CLIMB_MARKS := [STAIRS_START_X + STAIR_RUN * 0.18, STAIRS_START_X + STAIR_RUN * 0.65]
	const INACTIVE := Color("93aeb7")
	const ACTIVE := Color("ffdf99")

	var world := Node2D.new()
	var continue_to_menu := false
	var start_at_keris := false
	var saka: Node2D
	var glyphs: Array[AtlasTexture] = []
	var sections: Array[EchoSection] = []
	var prompt: Label
	var objective: Label
	var feedback: Label
	var controls_hint: Label
	var dialogue: Control
	var blackout: ColorRect
	var end_card: Label
	var result_caption: Label
	var replay_hint: Label
	var pull_meter: Range
	var pull_caption: Label
	var danger_tint: ColorRect
	var keris: Sprite2D
	var monsters: Array[Sprite2D] = []
	var route_torches: Array[Sprite2D] = []
	var altar_torches: Array[Sprite2D] = []
	var torch_sources: Array[Sprite2D] = []
	var next_route_torch := 0
	var ambience: AudioStreamPlayer
	var torch_fire: AudioStreamPlayer
	var note: AudioStreamPlayer
	var bridge_sound: AudioStreamPlayer
	var echo_sound: AudioStreamPlayer2D
	var stair_rumble: AudioStreamPlayer
	var keris_strain: AudioStreamPlayer
	var keris_percussion: AudioStreamPlayer
	var cliffhanger_rumble: AudioStreamPlayer
	var cliffhanger_audio: Tween
	var knock: AudioStreamPlayer2D
	var scrape: AudioStreamPlayer2D
	var monster_step: AudioStreamPlayer2D
	var monster_growls: Array[AudioStreamPlayer2D] = []
	var lunge_growl: AudioStreamPlayer
	var section_index := 0
	var progress := 0
	var climb_caption_index := 0
	var caption_time := 0.0
	var listened := false
	var bridge_open := false
	var busy := false
	var ended := false
	var puzzle_intro_pending := true
	var dialogue_skipped := false
	var summit_dialogue_pending := true
	var altar_dialogue_pending := true
	var pull_phase := PullPhase.IDLE
	var tap_pressure := TAP_PRESSURE.new(TAP_PRESSURE.MAX_PRESSURE / PULL_MIN_TAPS, 21.5, 0.16)
	var peak_pressure := 0.0
	var pull_failed := false
	var pull_frame := Vector2.ZERO
	var pull_zoom := 1.0
	var pull_zoom_tween: Tween
	var pull_elapsed := 0.0
	var pull_kick := 0.0
	var pull_caption_time := 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(world)
		make_glyphs()
		build_route()
		torch_sources.append_array(route_torches)
		make_saka()
		make_interface()
		ambience = sound("wind.ogg", -35.0)
		ambience.stream = ambience.stream.duplicate()
		ambience.stream.loop = true
		torch_fire = sound("res://assets/audio/act1/torch.ogg", -58.0)
		torch_fire.name = "TorchCrackle"
		torch_fire.stream = torch_fire.stream.duplicate()
		(torch_fire.stream as AudioStreamOggVorbis).loop = true
		note = sound("bowl.ogg", -16.0)
		bridge_sound = sound("door.ogg", -17.0)
		echo_sound = sound_behind("bowl.ogg", -5.0, 1.0)
		stair_rumble = sound("rumble.ogg", -21.0)
		keris_strain = sound("door_strain.ogg", KERIS_STRAIN_VOLUME)
		keris_percussion = sound("res://assets/audio/act1/keris_percussion.ogg", KERIS_MUSIC_START_DB)
		keris_percussion.name = "KerisPercussion"
		keris_percussion.stream = keris_percussion.stream.duplicate()
		(keris_percussion.stream as AudioStreamOggVorbis).loop = true
		cliffhanger_rumble = sound("rumble.ogg", -12.0)
		cliffhanger_rumble.pitch_scale = 0.75
		knock = sound_behind("bowl.ogg", -11.0, 0.53)
		scrape = sound_behind("door_strain.ogg", -13.0, 0.83)
		monster_step = sound_behind("step_1.ogg", -5.0, 0.64)
		var growl_path := "res://assets/audio/act1/monster_growl.ogg"
		monster_growls.append(sound_behind(growl_path, -15.0, 0.91))
		monster_growls.append(sound_behind(growl_path, -15.0, 1.05))
		lunge_growl = sound(growl_path, -8.5)
		lunge_growl.pitch_scale = 1.14
		reset_scene()

	func build_route() -> void:
		var wall := load_art("aula_gema.png")
		var paving := load_art("lantai_batu_aula.png")
		var relief := load_art("relief_sederhana.png")
		var torch := load_art("obor_sederhana.png")
		var vases := load_art("vas_sederhana.png")
		build_entrance(wall, paving, torch)
		for stage in ORDERS.size():
			var section := EchoSection.new()
			section.position.x = ENTRANCE_WIDTH + stage * HALL_WIDTH
			world.add_child(section)
			sections.append(section)
			var above := Rect2(0, 0, HALL_WIDTH, PAVING_TOP)
			var below := Rect2(0, 830, HALL_WIDTH, VIEW.y - 830)
			add_region(wall, above, Vector2.ZERO, above.size, section)
			add_region(wall, below, below.position, below.size, section)
			var lower_wall := add_region(wall, below, Vector2(0, VIEW.y), Vector2(HALL_WIDTH, DIALOGUE_FLOOR_DEPTH), section)
			lower_wall.flip_v = true
			var gap := Rect2(1305, PAVING_TOP, 174, 56)
			add_region(wall, gap, Vector2(GAP_START, PAVING_TOP), Vector2(GAP_END - GAP_START, 56), section)
			add_paving(paving, 0.0, GAP_START, FLOOR, section)
			add_paving(paving, GAP_END, HALL_WIDTH, FLOOR, section)
			section.bridge = add_region(paving, BRIDGE_REGION, Vector2(GAP_START, PAVING_TOP), BRIDGE_REGION.size * PAVING_SCALE, section)
			decorate_echo_chamber(relief, torch, vases, paving, section, stage)
			var order: Array = ORDERS[stage]
			for index in glyphs.size():
				section.plaque_icons.append(add_glyph(section, index, Vector2(PLAQUE_X[index], 622), 41.0))
				add_glyph(section, index, Vector2(PRASASTI_X + (index - 1) * 21, 622), 17.0)
			for index in order.size():
				var x := (GAP_START + GAP_END) * 0.5 + (index - (order.size() - 1) * 0.5) * 29.0
				section.seal_icons.append(add_glyph(section, order[index], Vector2(x, 728), 21.0))
			section.clue_icon = add_glyph(section, 0, Vector2(PRASASTI_X, 529), 57.0)
		build_upper_wall(wall)
		build_floor_foundation(wall, STAIR_HALL_X, SUMMIT_X, FLOOR, VIEW.y - 830 + int(DIALOGUE_FLOOR_DEPTH))
		add_paving(paving, STAIR_HALL_X, SUMMIT_X, FLOOR)
		var stairs := add_art(world, load_art("tangga_batu_padat.png"), Vector2(STAIRS_START_X, SUMMIT_FLOOR - PAVING_OFFSET), STAIR_PIXEL)
		stairs.centered = false
		build_floor_foundation(wall, SUMMIT_X, WORLD_END, SUMMIT_FLOOR, VIEW.y)
		add_paving(paving, SUMMIT_X, WORLD_END, SUMMIT_FLOOR)
		decorate_upper_path(relief, torch, vases, paving)
		var altar := load_art("altar_sederhana.png")
		add_art(world, altar, ALTAR_POSITION, ALTAR_SCALE).centered = false
		build_monsters()
		keris = add_art(world, load_art("keris_sederhana.png"), KERIS_REST, 3.0)
		keris.offset.y = 0.5 - keris.texture.get_height() * 0.5
		keris.z_index = 3
		# The front lip covers the blade tip inside the notch.
		var slot := Rect2(46, 3, 7, 2)
		var altar_lip := add_region(altar, slot, ALTAR_POSITION + slot.position * ALTAR_SCALE, slot.size * ALTAR_SCALE)
		altar_lip.z_index = 4

	func build_entrance(wall: Texture2D, paving: Texture2D, torch: Texture2D) -> void:
		add_region(wall, WALL_REGION, Vector2.ZERO, WALL_REGION.size)
		var lower_height := PAVING_TOP - WALL_REGION.end.y
		var lower := Rect2(0, WALL_REGION.end.y - lower_height, ENTRANCE_WIDTH, lower_height)
		add_region(wall, lower, Vector2(0, WALL_REGION.end.y), lower.size).flip_v = true
		var door := Rect2(0, 367, 228, PAVING_TOP - 367.0)
		add_region(load_art("ruang_altar_tinggi.png"), door, door.position, door.size)
		add_paving(paving, 0.0, ENTRANCE_WIDTH, FLOOR)
		build_floor_foundation(wall, 0.0, ENTRANCE_WIDTH, FLOOR, VIEW.y - 830 + int(DIALOGUE_FLOOR_DEPTH))
		torch_sources.append(add_art(world, torch, Vector2(PILLAR_CENTERS[0], 490), 4.0))
		torch_sources.append(add_art(world, torch, Vector2(PILLAR_CENTERS[2], 432), 4.0))

	func build_upper_wall(wall: Texture2D) -> void:
		var top_row := floori((SUMMIT_FLOOR - FLOOR) / WALL_REGION.size.y)
		var bottom_row := ceili(float(VIEW.y) / WALL_REGION.size.y)
		var columns := ceili(WORLD_END / HALL_WIDTH)
		for column in columns:
			var x := column * HALL_WIDTH
			# At ground height the puzzle chambers already supply their own walls.
			var end_row := 0 if x < STAIR_HALL_X else bottom_row
			for row in range(top_row, end_row):
				var tile := add_region(wall, WALL_REGION, Vector2(x, row * WALL_REGION.size.y), WALL_REGION.size)
				tile.flip_v = posmod(row, 2) == 1

	func build_floor_foundation(wall: Texture2D, from_x: float, to_x: float, footing: float, depth: int) -> void:
		var floor_width := roundi(to_x) - roundi(from_x)
		var base := Vector2(roundf(from_x), roundf(footing - PAVING_OFFSET) + PAVING_REGION.size.y * PAVING_SCALE.y)
		for x in range(0, floor_width, int(FOUNDATION_REGION.size.x)):
			for y in range(0, depth, int(FOUNDATION_REGION.size.y)):
				var region := FOUNDATION_REGION
				region.size.x = minf(region.size.x, floor_width - x)
				region.size.y = minf(region.size.y, depth - y)
				add_region(wall, region, base + Vector2(x, y), region.size)

	func decorate_echo_chamber(relief: Texture2D, torch: Texture2D, vases: Texture2D, paving: Texture2D, section: EchoSection, stage: int) -> void:
		const RELIEF_X := [529.0, 963.0, 539.0]
		const SHELF_X := [1064.0, 544.0, 1064.0]
		add_art(section, relief, Vector2(RELIEF_X[stage], 367), 4.0)
		add_offering_shelf(vases, paving, Vector2(SHELF_X[stage], 448), section)
		torch_sources.append(add_art(section, torch, Vector2(PILLAR_CENTERS[0], 414 - stage * 22), 4.0))
		torch_sources.append(add_art(section, torch, Vector2(PILLAR_CENTERS[2], 451), 4.0))

	func decorate_upper_path(relief: Texture2D, torch: Texture2D, vases: Texture2D, paving: Texture2D) -> void:
		for offset: float in STAIR_TORCH_OFFSETS:
			var x := STAIR_HALL_X + offset
			route_torches.append(add_art(world, torch, Vector2(x, floor_at(x) - 328.0), 4.0))
		var upper_hall := STAIR_HALL_X + HALL_WIDTH * 3.0
		for x: float in [SUMMIT_X + 25.0, upper_hall + PILLAR_CENTERS[0], upper_hall + PILLAR_CENTERS[2], ALTAR_X - 1060.0]:
			route_torches.append(add_art(world, torch, Vector2(x, SUMMIT_FLOOR - 378.0), 4.0))
		for offset: float in [-530.0, 505.0]:
			var sconce := add_art(world, torch, Vector2(ALTAR_X + offset, SUMMIT_FLOOR - 378.0), 4.0)
			route_torches.append(sconce)
			altar_torches.append(sconce)
		add_art(world, relief, Vector2(upper_hall + 968.0, SUMMIT_FLOOR - 433.0), 4.0)
		add_offering_shelf(vases, paving, Vector2(ALTAR_X - 1250.0, SUMMIT_FLOOR - 245.0))

	func add_offering_shelf(vases: Texture2D, paving: Texture2D, anchor: Vector2, parent: Node = null) -> void:
		var slab := Rect2(56, 274, 407, 67)
		add_region(paving, slab, anchor + Vector2(-53, 0), Vector2(106, 17), parent)
		var bracket := Rect2(739, 346, 60, 55)
		for offset: float in [-37.0, 23.0]:
			add_region(paving, bracket, anchor + Vector2(offset, 15), Vector2(14, 15), parent)
		var size := vases.get_size() * 2.0
		add_art(world if parent == null else parent, vases, anchor - Vector2(size.x * 0.5, size.y), 2.0).centered = false

	func add_paving(texture: Texture2D, from_x: float, to_x: float, footing: float, parent: Node = null) -> void:
		var x := roundf(from_x)
		var end := roundf(to_x)
		var y := roundf(footing - PAVING_OFFSET)
		while x < end:
			# Match the stone pattern on both sides of a hall edge or a bridge.
			var offset := fposmod(x, PAVING_PERIOD)
			var width := minf(PAVING_PERIOD - offset, end - x)
			var region := PAVING_REGION
			region.position.x += offset / PAVING_SCALE.x
			region.size.x = width / PAVING_SCALE.x
			add_region(texture, region, Vector2(x, y), region.size * PAVING_SCALE, parent)
			x += width

	func add_region(texture: Texture2D, region: Rect2, at: Vector2, dimensions: Vector2, parent: Node = null) -> Sprite2D:
		var item := add_art(world if parent == null else parent, texture, at, 1.0)
		item.centered = false
		item.region_enabled = true
		item.region_filter_clip_enabled = true
		item.region_rect = region
		item.scale = dimensions / region.size
		return item

	func add_art(parent: Node, texture: Texture2D, at: Vector2, zoom: float) -> Sprite2D:
		var item := Sprite2D.new()
		item.texture = texture
		item.position = at
		item.scale = Vector2.ONE * zoom
		parent.add_child(item)
		return item

	func load_art(file_name: String) -> ImageTexture:
		return ImageTexture.create_from_image(GAME_ART.read_image(ART + file_name))

	func make_glyphs() -> void:
		var sheet := load_art("ukiran_gema.png")
		for region: Rect2 in GLYPH_REGIONS:
			var tile := AtlasTexture.new()
			tile.atlas = sheet
			tile.region = region
			tile.filter_clip = true
			glyphs.append(tile)

	func add_glyph(parent: Node, index: int, at: Vector2, extent: float) -> Sprite2D:
		var icon := add_art(parent, glyphs[index], at, 1.0)
		icon.self_modulate = INACTIVE
		icon.z_index = 1
		set_glyph(icon, index, extent)
		return icon

	func set_glyph(icon: Sprite2D, index: int, extent: float) -> void:
		icon.texture = glyphs[index]
		var bounds := icon.texture.get_size()
		icon.scale = Vector2.ONE * extent / maxf(bounds.x, bounds.y)

	func make_saka() -> void:
		saka = WALKER.new()
		saka.display_height = 218.0
		saka.footstep_volume_db = -13.0
		saka.footstep_pitch = 0.95
		saka.left_limit = 150.0
		saka.z_index = 2
		var sprite := AnimatedSprite2D.new()
		sprite.name = "Sprite"
		saka.add_child(sprite)
		var ears := AudioListener2D.new()
		saka.add_child(ears)
		world.add_child(saka)
		ears.make_current()
		saka.set_physics_process(false)
		saka.set_jarik_equipped(true)
		sprite.material = null

	func make_interface() -> void:
		var ui := CanvasLayer.new()
		add_child(ui)
		danger_tint = ColorRect.new()
		danger_tint.size = Vector2(VIEW)
		danger_tint.color = Color("73343b00")
		danger_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(danger_tint)
		label(ui, "KUIL · RUANG ALTAR", Rect2(28, 23, 480, 42), 28)
		objective = label(ui, "", Rect2(942, 24, 700, 42), 26, HORIZONTAL_ALIGNMENT_RIGHT)
		prompt = label(ui, "", Rect2(0, 494, 300, 46), 26, HORIZONTAL_ALIGNMENT_CENTER)
		feedback = label(ui, "", Rect2(246, 846, 1180, 50), 31, HORIZONTAL_ALIGNMENT_CENTER)
		controls_hint = label(ui, "", Rect2(28, 901, 870, 34), 21)
		var ctrl_altar := get_tree().root.get_node_or_null("ControllerInput")
		if ctrl_altar:
			ctrl_altar.bind_label(controls_hint, "A/D atau ←/→ · Jalan     E · Interaksi     Esc · Keluar", "Stick / D-Pad · Jalan     X · Interaksi     Start · Pause", "")
		else:
			controls_hint.text = "A/D atau ←/→ · Jalan     E · Interaksi     Esc · Keluar"
		dialogue = load(DIALOGUE_PANEL).instantiate()
		dialogue.get_node("Background").material = null
		dialogue.playback_controls = true
		dialogue.position = Vector2(150, 166)
		dialogue.scale = Vector2.ONE * 0.82
		ui.add_child(dialogue)
		dialogue.advance_requested.connect(func() -> void: dialogue_advanced.emit())
		dialogue.conversation_skipped.connect(func() -> void:
			dialogue_skipped = true
			dialogue_advanced.emit()
		)
		make_pull_key(ui)
		pull_caption = label(ui, "", Rect2(246, 204, 1180, 48), 33, HORIZONTAL_ALIGNMENT_CENTER)
		blackout = ColorRect.new()
		blackout.color = Color.BLACK
		blackout.size = Vector2(VIEW)
		blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(blackout)
		end_card = label(blackout, "ACT 1 SELESAI", Rect2(0, 392, VIEW.x, 100), 65, HORIZONTAL_ALIGNMENT_CENTER)
		result_caption = label(blackout, "", Rect2(0, 501, VIEW.x, 48), 28, HORIZONTAL_ALIGNMENT_CENTER)
		replay_hint = label(blackout, "", Rect2((VIEW.x - 580.0) * 0.5, 564, 580, 48), 27, HORIZONTAL_ALIGNMENT_CENTER)
		var end_button := Button.new()
		end_button.size = replay_hint.size
		end_button.self_modulate.a = 0.0
		end_button.focus_mode = Control.FOCUS_NONE
		end_button.pressed.connect(accept_end_action)
		replay_hint.add_child(end_button)

	func make_pull_key(ui: CanvasLayer) -> void:
		pull_meter = KEY_PROGRESS.new()
		pull_meter.position = Vector2((VIEW.x - 224.0) * 0.5, 24)
		ui.add_child(pull_meter)
		var ctrl_pull := get_tree().root.get_node_or_null("ControllerInput")
		if ctrl_pull:
			ctrl_pull.bind_label(pull_meter.hint, "Tekan cepat!", "Tekan X cepat!", "Ketuk cepat!")
		else:
			pull_meter.hint.text = "Ketuk cepat!" if get_tree().root.get_node("MobileInput").enabled else "Tekan cepat!"
		var touch_target := Button.new()
		touch_target.position = KEY_PROGRESS.CAP_POSITION
		touch_target.size = KEY_PROGRESS.CAP_SIZE
		touch_target.self_modulate.a = 0.0
		touch_target.focus_mode = Control.FOCUS_NONE
		pull_meter.add_child(touch_target)
		touch_target.button_down.connect(func() -> void:
			pull_meter.set_pressed(true)
			tap_keris()
		)
		touch_target.button_up.connect(func() -> void:
			pull_meter.set_pressed(tap_pressure.key_held)
		)

	func label(parent: Node, line: String, bounds: Rect2, size: int, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
		var item := Label.new()
		item.text = line
		item.position = bounds.position
		item.size = bounds.size
		item.horizontal_alignment = alignment
		item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_theme_font_override("font", FONT)
		item.add_theme_font_size_override("font_size", size)
		item.add_theme_color_override("font_color", Color("efe2c4"))
		item.add_theme_color_override("font_outline_color", Color("08131a"))
		item.add_theme_constant_override("outline_size", 5)
		parent.add_child(item)
		return item

	func sound(file_name: String, volume: float) -> AudioStreamPlayer:
		var player := AudioStreamPlayer.new()
		player.stream = load(file_name if file_name.begins_with("res://") else SOUND + file_name)
		player.volume_db = volume
		add_child(player)
		return player

	func sound_behind(file_name: String, volume: float, pitch: float) -> AudioStreamPlayer2D:
		var player := AudioStreamPlayer2D.new()
		player.stream = load(file_name if file_name.begins_with("res://") else SOUND + file_name)
		player.volume_db = volume
		player.pitch_scale = pitch
		player.max_distance = 1300.0
		player.panning_strength = 1.6
		world.add_child(player)
		return player

	func reset_scene(retry_at_altar := false) -> void:
		var skip_to_keris := start_at_keris or retry_at_altar
		stop_cliffhanger_audio()
		keris_strain.stop()
		keris_strain.volume_db = KERIS_STRAIN_VOLUME
		section_index = sections.size() if skip_to_keris else 0
		progress = 0
		climb_caption_index = 0
		caption_time = 0.0
		next_route_torch = route_torches.size() if skip_to_keris else 0
		for torch in route_torches:
			torch.self_modulate = Color.WHITE if skip_to_keris else TORCH_DIM
		listened = false
		bridge_open = false
		busy = true
		ended = false
		puzzle_intro_pending = not skip_to_keris
		summit_dialogue_pending = not skip_to_keris
		altar_dialogue_pending = not skip_to_keris
		pull_phase = PullPhase.IDLE
		tap_pressure.reset()
		peak_pressure = 0.0
		pull_failed = false
		pull_zoom = 1.0
		pull_elapsed = 0.0
		pull_kick = 0.0
		pull_caption_time = 0.0
		pull_caption.text = ""
		for section in sections:
			section.bridge.hide()
			section.clue_icon.hide()
			for icon in section.seal_icons:
				icon.hide()
			for icon in section.plaque_icons:
				icon.self_modulate = INACTIVE
		blackout.color.a = 1.0
		blackout.show()
		end_card.hide()
		result_caption.hide()
		replay_hint.hide()
		controls_hint.hide()
		prompt.hide()
		dialogue.hide()
		dialogue.interaction_key_advances = true
		pull_meter.hide()
		pull_meter.set_pressed(false)
		danger_tint.color = Color("73343b00")
		keris.position = KERIS_REST
		keris.rotation = 0.0
		scrape.pitch_scale = 0.83
		for monster in monsters:
			monster.hide()
		saka.sprite.rotation = 0.0
		saka.right_limit = ALTAR_X - 45.0 if skip_to_keris else PUZZLE_LOOK_X
		saka.position = Vector2(ALTAR_X - 45.0, SUMMIT_FLOOR) if skip_to_keris else Vector2(208, FLOOR)
		saka.facing_left = false
		saka.advance(0.0, 0.0)
		update_camera()
		feedback.text = ""
		objective.text = ""
		ambience.play()
		torch_fire.volume_db = -58.0
		torch_fire.play()
		if skip_to_keris:
			fade_blackout(0.0, 0.22)
			objective.text = "Ambil keris"
			controls_hint.show()
			busy = false
			update_prompt()
			if retry_at_altar and continue_to_menu:
				get_tree().root.get_node("PlaybackSpeed").show()
		else:
			enter_aula.call_deferred()

	func enter_aula() -> void:
		await fade_blackout(0.0, 0.58)
		await say([
			"Gede amat… atapnya aja nggak kelihatan.",
			"Kata Maran, kerisnya di altar. Gua cari itu dulu.",
		], "Saka masuk ke aula kuil untuk mencari keris yang disebut Maran.")
		objective.text = "Susuri aula"
		controls_hint.show()
		busy = false

	func introduce_puzzles() -> void:
		busy = true
		puzzle_intro_pending = false
		saka.advance(0.0, 0.0)
		prompt.hide()
		controls_hint.hide()
		objective.text = ""
		await say(["Lho, ada ukiran di dinding."], "Saka melihat ukiran di dinding aula.")
		var edge := sections[0].position.x + GAP_START - 29.0
		saka.right_limit = edge
		saka.sprite.play(&"walk")
		var walk := create_tween()
		walk.tween_method(move_to_ledge, saka.position.x, edge, 2.25)
		await walk.finished
		saka.advance(0.0, 0.0)
		await say(["Yang di seberang juga sama."], "Dari tepi jalur, Saka melihat ukiran serupa di seberang.")
		var sweep := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var previous_x := world.position.x
		for index in sections.size():
			var focus_x := -sections[index].position.x
			sweep.tween_method(set_pan_x, previous_x, focus_x, 0.66 if index == 0 else 1.4)
			sweep.tween_interval(0.42)
			previous_x = focus_x
		await sweep.finished
		await fade_blackout(1.0, 0.18)
		update_camera()
		await fade_blackout(0.0, 0.26)
		await say([
			"Tiga-tiganya putus. Dalem juga… dasarnya aja nggak kelihatan.",
			"Atau gua loncat aja?",
			["Arkeo-Optics", "Mana mungkin. Game ini cuma ngasih lu jalan sama interaksi."],
			"Ya udah. Prasasti yang tadi kayaknya ada hubungannya sama ukiran ini. Gua cek dulu.",
		], "Tiga jalur menuju altar terputus. Saka mulai mencari petunjuk dari prasasti pertama.")
		begin_section()
		busy = false
		controls_hint.show()
		update_prompt()

	func move_to_ledge(x: float) -> void:
		saka.position.x = x
		update_camera()

	func set_pan_x(x: float) -> void:
		world.position.x = roundf(x)

	func fade_blackout(alpha: float, seconds: float) -> void:
		blackout.show()
		var fade := create_tween()
		fade.tween_property(blackout, "color:a", alpha, seconds)
		await fade.finished
		if is_zero_approx(alpha):
			blackout.hide()

	func say(lines: Array, summary: String, before_line := {}) -> void:
		# The keris warning already has its own close-up and four-monster reveal.
		var focus_dialogue := pull_phase == PullPhase.IDLE
		var walking_position := world.position
		var walking_zoom := world.scale
		if focus_dialogue:
			var close_frame := DIALOGUE_CAMERA.focused_position(saka.position, Vector2(VIEW), DIALOGUE_BOUNDS)
			await DIALOGUE_CAMERA.move(world, close_frame, Vector2.ONE * DIALOGUE_CAMERA.ZOOM, DIALOGUE_CAMERA.PUSH_IN_SECONDS)
		dialogue_skipped = false
		dialogue.set_conversation_summary(summary)
		for index in lines.size():
			if before_line.has(index):
				dialogue.hide()
				var cue: Callable = before_line[index]
				await cue.call()
			var line: Variant = lines[index]
			if line is Array:
				dialogue.show_line(line[0], line[1])
			else:
				dialogue.show_line("Saka (batin)", line)
			await dialogue_advanced
			if dialogue_skipped:
				break
		dialogue.hide()
		if focus_dialogue:
			await DIALOGUE_CAMERA.move(world, walking_position, walking_zoom, DIALOGUE_CAMERA.PULL_OUT_SECONDS)

	func begin_section() -> void:
		listened = false
		bridge_open = false
		progress = 0
		feedback.text = ""
		if section_index < sections.size():
			saka.right_limit = sections[section_index].position.x + GAP_START - 29.0
			objective.text = "Gema %d/%d · Periksa prasasti" % [section_index + 1, sections.size()]
		else:
			saka.right_limit = ALTAR_X - 45.0
			objective.text = "Naik ke punden"

	func _process(delta: float) -> void:
		if keris_percussion.playing and pull_phase in [PullPhase.PULLING, PullPhase.WARNING]:
			var intensity := smoothstep(0.0, PULL_TARA_AT, peak_pressure)
			var target_db := lerpf(KERIS_MUSIC_START_DB, KERIS_MUSIC_PEAK_DB, intensity)
			if pull_phase == PullPhase.WARNING:
				var monsters_entering := monsters[MONSTER_ENTRANCE_ORDER[0]].visible and not dialogue.visible
				target_db = -16.0 if monsters_entering else -30.0
			keris_percussion.volume_db = move_toward(keris_percussion.volume_db, target_db, delta * 72.0)
		if torch_fire == null or not torch_fire.playing:
			return
		var presence := 0.0
		if pull_phase != PullPhase.LUNGE and not ended:
			var listener: Vector2 = saka.position - Vector2(0, 185)
			for torch in torch_sources:
				var distance := listener.distance_to(world.to_local(torch.global_position))
				var brightness := smoothstep(0.50, 0.97, torch.self_modulate.r)
				presence = maxf(presence, (1.0 - smoothstep(175.0, 640.0, distance)) * brightness)
		torch_fire.volume_db = move_toward(torch_fire.volume_db, lerpf(-58.0, -14.5, presence), delta * 55.0)

	func _physics_process(delta: float) -> void:
		if pull_phase == PullPhase.PULLING:
			update_keris_pull(delta)
		if busy or ended:
			prompt.hide()
			return
		var right := Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D)
		var left := Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)
		saka.move_speed = CLIMB_SPEED if saka.position.x >= STAIRS_START_X and saka.position.x < SUMMIT_X else WALK_SPEED
		saka.advance(float(right) - float(left), delta)
		saka.position.y = move_toward(saka.position.y, floor_at(saka.position.x), 1130.0 * delta)
		update_camera()
		if puzzle_intro_pending and saka.position.x >= PUZZLE_LOOK_X:
			introduce_puzzles()
			return
		if bridge_open and saka.position.x >= sections[section_index].position.x + HALL_WIDTH:
			section_index += 1
			begin_section()
		if section_index == sections.size():
			light_route_ahead()
			update_climb_caption(delta)
			if summit_dialogue_pending and saka.position.x >= SUMMIT_X + 92.0:
				rest_at_summit()
				return
			if altar_dialogue_pending and saka.position.x >= ALTAR_X - 78.0:
				inspect_altar()
				return
		update_prompt()

	func update_camera() -> void:
		var approach := smoothstep(ALTAR_X - 770.0, ALTAR_X - 140.0, saka.position.x)
		var framing := lerpf(0.42, 0.5, approach)
		var climb := smoothstep(STAIRS_START_X - 90.0, STAIRS_START_X + 235.0, saka.position.x)
		climb *= 1.0 - smoothstep(SUMMIT_X - 170.0, SUMMIT_X + 92.0, saka.position.x)
		var zoom := lerpf(1.0, 1.13, climb)
		world.scale = Vector2.ONE * zoom
		world.position = Vector2(
			-roundf(clampf(saka.position.x * zoom - VIEW.x * framing, 0.0, WORLD_END * zoom - VIEW.x)),
			roundf(FLOOR - saka.position.y * zoom)
		)

	func floor_at(at_x: float) -> float:
		if at_x < STAIRS_START_X:
			return FLOOR
		if at_x >= SUMMIT_X:
			return SUMMIT_FLOOR
		var tread := floori((at_x - STAIRS_START_X) / STAIR_STEP_SIZE.x)
		return FLOOR - (tread + 1) * STAIR_STEP_SIZE.y

	func update_climb_caption(delta: float) -> void:
		if caption_time > 0.0:
			caption_time = maxf(0.0, caption_time - delta)
			if caption_time == 0.0:
				feedback.text = ""
		if climb_caption_index < CLIMB_MARKS.size() and saka.position.x >= CLIMB_MARKS[climb_caption_index]:
			feedback.text = "Saka (batin) · " + CLIMB_CAPTIONS[climb_caption_index]
			caption_time = 3.0
			climb_caption_index += 1

	func rest_at_summit() -> void:
		summit_dialogue_pending = false
		busy = true
		saka.advance(0.0, 0.0)
		prompt.hide()
		controls_hint.hide()
		feedback.text = ""
		await say([
			"Hah… bentar. Kaki gua udah gemeteran.",
			"Oke… jalan datar lagi. Altarnya harusnya di depan.",
		], "Saka berhenti sebentar untuk mengambil napas setelah naik tangga.")
		objective.text = "Susuri pelataran"
		controls_hint.show()
		busy = false

	func inspect_altar() -> void:
		altar_dialogue_pending = false
		busy = true
		saka.advance(0.0, 0.0)
		prompt.hide()
		controls_hint.hide()
		await say([
			"Itu dia. Maran bener soal kerisnya.",
			"Cara nyabutnya gimana, ya?",
			"Mesti worthy kayak Thor dulu… apa bebas?",
			"Ya udah. Tarik aja.",
		], "Saka menemukan keris yang tertancap di altar. Setelah ragu sebentar, dia memutuskan untuk menariknya.", {3: wait_for.bind(0.55)})
		objective.text = "Ambil keris"
		controls_hint.show()
		busy = false
		update_prompt()

	func update_prompt() -> void:
		var action := current_action()
		if action.is_empty():
			prompt.hide()
			return
		var screen_x := float(action.x) * world.scale.x + world.position.x
		prompt.position = Vector2(clampf(screen_x - prompt.size.x * 0.5, 16.0, VIEW.x - prompt.size.x - 16.0), 490.0)
		prompt.text = "E · " + action.title
		prompt.show()

	func current_action() -> Dictionary:
		if section_index == sections.size():
			if not altar_dialogue_pending and is_near(ALTAR_X, 82.0):
				return {"x": ALTAR_X, "title": "Tarik keris", "kind": &"keris"}
			return {}
		if bridge_open or puzzle_intro_pending:
			return {}
		var base := sections[section_index].position.x
		if is_near(base + PRASASTI_X):
			return {"x": base + PRASASTI_X, "title": "Ulang gema" if listened else "Periksa prasasti", "kind": &"clue"}
		if is_near(base + GAP_PROMPT_X):
			return {"x": base + GAP_PROMPT_X, "title": "Periksa jalur", "kind": &"gap"}
		for index in PLAQUE_X.size():
			if is_near(base + PLAQUE_X[index]):
				return {"x": base + PLAQUE_X[index], "title": "Ketuk ukiran", "kind": &"plaque", "glyph": index}
		return {}

	func is_near(at_x: float, reach := 80.0) -> bool:
		return absf(saka.position.x - at_x) < reach

	func _unhandled_key_input(event: InputEvent) -> void:
		if not event is InputEventKey:
			return
		if ended and event.pressed and not event.echo:
			var retry_key: bool = event.physical_keycode == KEY_R and (pull_failed or not continue_to_menu)
			if retry_key or event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
				get_viewport().set_input_as_handled()
				accept_end_action()
				return
		if event.physical_keycode == KEY_E and pull_phase != PullPhase.IDLE:
			var new_press := tap_pressure.read_key(event)
			if pull_phase == PullPhase.PULLING:
				pull_meter.set_pressed(tap_pressure.key_held)
				if new_press:
					tap_keris()
			get_viewport().set_input_as_handled()
			return
		if not event.pressed or event.echo:
			return
		match event.physical_keycode:
			KEY_ESCAPE:
				close_scene()
			KEY_E:
				if not busy and not ended:
					interact(current_action())

	func accept_end_action() -> void:
		if not ended:
			return
		if pull_failed:
			reset_scene(true)
		elif continue_to_menu:
			return_to_menu()
		else:
			reset_scene()

	func close_scene() -> void:
		set_process_unhandled_key_input(false)
		set_physics_process(false)
		stop_cliffhanger_audio()
		dialogue.hide()
		dialogue.typing.reset()
		dialogue.typing.stream = null
		for player in [ambience, torch_fire, note, bridge_sound, echo_sound, stair_rumble, keris_strain, keris_percussion, cliffhanger_rumble, knock, scrape, monster_step, lunge_growl]:
			player.stop()
			player.stream = null
		for growl in monster_growls:
			growl.stop()
			growl.stream = null
		await wait_for(0.10)
		get_tree().quit()

	func return_to_menu() -> void:
		if ended:
			get_tree().change_scene_to_file("res://scenes/menu/main_menu.tscn")

	func interact(action: Dictionary) -> void:
		match action.get("kind", &""):
			&"keris":
				reach_for_keris()
			&"clue":
				play_clue()
			&"gap":
				feedback.text = "Saka (batin) · Jalannya putus. Gua cek prasasti dulu."
			&"plaque":
				strike(action.glyph)

	func play_clue() -> void:
		busy = true
		saka.advance(0.0, 0.0)
		objective.text = "Amati urutan gema"
		feedback.text = ""
		var section := sections[section_index]
		var duration: float = NOTE_LENGTHS[section_index]
		for glyph: int in ORDERS[section_index]:
			set_glyph(section.clue_icon, glyph, 57.0)
			section.clue_icon.self_modulate = ACTIVE
			section.clue_icon.show()
			await play_note(glyph, section.plaque_icons[glyph], duration)
			section.clue_icon.hide()
			await wait_for(duration * 0.35)
		listened = true
		objective.text = "Gema %d/%d · Ulangi urutan" % [section_index + 1, sections.size()]
		busy = false

	func play_note(glyph: int, icon: Sprite2D, seconds: float) -> void:
		icon.self_modulate = ACTIVE
		note.pitch_scale = NOTES[glyph]
		note.play()
		await wait_for(seconds)
		icon.self_modulate = INACTIVE

	func strike(glyph: int) -> void:
		if not listened:
			feedback.text = "Saka (batin) · Simbolnya sama kayak di prasasti tadi."
			return
		busy = true
		saka.advance(0.0, 0.0)
		var section := sections[section_index]
		var order: Array = ORDERS[section_index]
		if glyph != order[progress]:
			progress = 0
			for icon in section.seal_icons:
				icon.hide()
			note.pitch_scale = 0.49
			note.play()
			feedback.text = "Gemanya putus. Coba lagi dari awal."
			await wait_for(0.30)
		else:
			section.seal_icons[progress].self_modulate = ACTIVE
			section.seal_icons[progress].show()
			progress += 1
			feedback.text = ""
			await play_note(glyph, section.plaque_icons[glyph], 0.30)
			if progress == order.size():
				await restore_bridge(section)
		busy = false

	func restore_bridge(section: EchoSection) -> void:
		objective.text = ""
		controls_hint.hide()
		var opening := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		opening.tween_method(slide_bridge.bind(section), 0.01, 1.0, 0.62)
		await opening.finished
		bridge_sound.play()
		match section_index:
			0:
				var recoil := create_tween()
				recoil.tween_property(saka, "position:x", saka.position.x - 20.0, 0.16)
				await recoil.finished
				update_camera()
			1:
				await echo_across_bridge(section, ORDERS[section_index].back())
			2:
				await show_stairway()
		await say(BRIDGE_LINES[section_index], BRIDGE_SUMMARIES[section_index])
		controls_hint.show()
		objective.text = "Jalur terbuka"
		bridge_open = true
		var next := section_index + 1
		saka.right_limit = sections[next].position.x + GAP_START - 29.0 if next < sections.size() else ALTAR_X - 45.0

	func slide_bridge(progress_fraction: float, section: EchoSection) -> void:
		var width := BRIDGE_REGION.size.x * progress_fraction
		# Reveal the leading end first as the slab slides out of the left bank.
		section.bridge.region_rect = Rect2(BRIDGE_REGION.end.x - width, BRIDGE_REGION.position.y, width, BRIDGE_REGION.size.y)
		section.bridge.show()

	func echo_across_bridge(section: EchoSection, glyph: int) -> void:
		await wait_for(bridge_sound.stream.get_length() + 0.12)
		if echo_sound.stream == null:
			return
		echo_sound.position = section.position + Vector2(GAP_END + 46.0, FLOOR - 120.0)
		echo_sound.pitch_scale = NOTES[glyph]
		echo_sound.play()
		await wait_for(echo_sound.stream.get_length() / echo_sound.pitch_scale + 0.20)

	func show_stairway() -> void:
		stair_rumble.play()
		var return_frame := world.position
		var reveal := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		reveal.tween_method(set_camera_frame, return_frame, Vector2(-STAIRS_START_X + 575, 0), 0.86)
		for index in STAIR_INTRO_TORCH_COUNT:
			reveal.tween_property(route_torches[index], "self_modulate", Color.WHITE, 0.23)
		var above := STAIRS_START_X + 760.0
		var higher_frame := Vector2(-above + VIEW.x * 0.45, FLOOR - floor_at(above))
		reveal.tween_method(set_camera_frame, Vector2(-STAIRS_START_X + 575, 0), higher_frame, 1.15)
		reveal.tween_interval(0.38)
		await reveal.finished
		next_route_torch = STAIR_INTRO_TORCH_COUNT
		await fade_blackout(1.0, 0.16)
		set_camera_frame(return_frame)
		await fade_blackout(0.0, 0.24)

	func set_camera_frame(frame: Vector2) -> void:
		world.position = frame.round()

	func light_route_ahead() -> void:
		if next_route_torch >= route_torches.size():
			return
		var torch := route_torches[next_route_torch]
		if saka.position.x + 610.0 >= torch.position.x:
			create_tween().tween_property(torch, "self_modulate", Color.WHITE, 0.38)
			next_route_torch += 1

	func reach_for_keris() -> void:
		busy = true
		pull_phase = PullPhase.PULLING
		pull_frame = world.position
		tap_pressure.key_held = true
		objective.text = ""
		feedback.text = ""
		prompt.hide()
		controls_hint.hide()
		saka.facing_left = false
		saka.advance(0.0, 0.0)
		ambience.stop()
		keris_percussion.volume_db = KERIS_MUSIC_START_DB
		keris_percussion.play()
		keris_strain.pitch_scale = 0.75
		keris_strain.play()
		pull_meter.value = tap_pressure.value
		pull_meter.set_pressed(true)
		pull_meter.show()
		draw_pull_camera()
		zoom_pull_to(PULL_CLOSEUP, 0.22)

	func tap_keris() -> void:
		if pull_phase != PullPhase.PULLING:
			return
		tap_pressure.tap()
		pull_kick = 7.0
		pull_meter.value = tap_pressure.value
		var previous_peak := peak_pressure
		peak_pressure = maxf(tap_pressure.value, peak_pressure)
		if previous_peak < PULL_WARNING_AT and peak_pressure >= PULL_WARNING_AT:
			warn_about_monsters()
			return
		if previous_peak < PULL_TARA_AT and peak_pressure >= PULL_TARA_AT:
			pull_caption.text = "Tara… Kakak bakal bawa kamu pulang."
			pull_caption_time = 2.6
		elif previous_peak < PULL_PANIC_AT and peak_pressure >= PULL_PANIC_AT:
			pull_caption.text = "Sial… lepas! Ayo, lepas!"
			pull_caption_time = 2.3
		keris_strain.pitch_scale = lerpf(0.71, 1.08, tap_pressure.value / 100.0)
		if not keris_strain.playing or keris_strain.get_playback_position() > 0.3:
			keris_strain.play()
		if tap_pressure.value >= TAP_PRESSURE.MAX_PRESSURE:
			finish_keris_pull(true)

	func update_keris_pull(delta: float) -> void:
		tap_pressure.advance(delta / Engine.time_scale)
		if tap_pressure.idle_seconds >= PULL_IDLE_LIMIT:
			finish_keris_pull(false)
			return
		pull_meter.value = tap_pressure.value
		pull_elapsed += delta
		pull_kick = move_toward(pull_kick, 0.0, delta * 32.0)
		if pull_caption_time > 0.0:
			pull_caption_time = maxf(0.0, pull_caption_time - delta)
			if pull_caption_time == 0.0:
				pull_caption.text = ""
		keris.position.y = lerpf(keris.position.y, KERIS_REST.y - tap_pressure.value * 0.1, 1.0 - exp(-18.0 * delta))
		var danger := smoothstep(PULL_WARNING_AT, TAP_PRESSURE.MAX_PRESSURE, peak_pressure)
		if danger > 0.0:
			for index in monsters.size():
				var offset := lerpf(MONSTER_OFFSETS[index], MONSTER_CLOSE[index], danger)
				var target_x: float = saka.position.x + offset
				monsters[index].position.x = move_toward(monsters[index].position.x, target_x, 450.0 * delta)
		danger_tint.color.a = danger * 0.24
		draw_pull_camera()

	func zoom_pull_to(zoom: float, seconds: float) -> Tween:
		if is_instance_valid(pull_zoom_tween):
			pull_zoom_tween.kill()
		pull_zoom_tween = create_tween().set_trans(Tween.TRANS_SINE)
		pull_zoom_tween.tween_method(set_pull_zoom, pull_zoom, zoom, seconds)
		return pull_zoom_tween

	func set_pull_zoom(zoom: float) -> void:
		pull_zoom = zoom
		draw_pull_camera()

	func draw_pull_camera() -> void:
		var blend := (pull_zoom - 1.0) / (PULL_CLOSEUP - 1.0)
		var focus := Vector2(lerpf(saka.position.x, ALTAR_X, 0.55), saka.position.y - 170.0)
		var screen_focus := (pull_frame + focus).lerp(Vector2(VIEW.x * 0.5, 585.0), blend)
		var shake := Vector2(sin(pull_elapsed * 61.0), cos(pull_elapsed * 47.0)) * pull_kick
		world.scale = Vector2.ONE * pull_zoom
		world.position = (screen_focus - focus * pull_zoom + shake).round()

	func warn_about_monsters() -> void:
		pull_phase = PullPhase.WARNING
		keris_strain.stop()
		pull_kick = 0.0
		await wait_for(0.19)
		pull_meter.hide()
		pull_meter.set_pressed(false)
		knock.position = saka.position + Vector2(-326, -92)
		scrape.position = saka.position + Vector2(340, -92)
		knock.play()
		await wait_for(0.17)
		scrape.play()
		saka.sprite.rotation = 0.0
		saka.facing_left = true
		saka.advance(0.0, 0.0)
		dialogue.interaction_key_advances = false
		await say([
			["Arkeo-Optics", "Peringatan. Ada yang bergerak dari kiri dan kanan."],
			["Saka", "Siapa di situ?"],
			["Arkeo-Optics", "Empat sosok tak dikenal. Mereka mendekat."],
		], "Saka melihat empat makhluk mengepung altar saat keris masih tertancap.", {2: reveal_altar_monsters})
		if not monsters[0].visible:
			await reveal_altar_monsters()
		dialogue.interaction_key_advances = true
		saka.facing_left = false
		saka.advance(0.0, 0.0)
		tap_pressure.idle_seconds = 0.0
		pull_meter.set_pressed(tap_pressure.key_held)
		pull_meter.show()
		draw_pull_camera()
		pull_phase = PullPhase.PULLING

	func reveal_altar_monsters() -> void:
		await wait_for(0.28)
		var lights := create_tween().set_parallel()
		for index in altar_torches.size():
			lights.tween_property(altar_torches[index], "self_modulate", TORCH_DIM, 0.31).set_delay(index * 0.26)
		var wide := zoom_pull_to(1.0, 0.27)
		await wide.finished
		await surround_altar()
		saka.facing_left = false
		saka.advance(0.0, 0.0)

	func finish_keris_pull(succeeded: bool) -> void:
		pull_phase = PullPhase.LUNGE
		pull_failed = not succeeded
		pull_meter.hide()
		pull_caption.text = ""
		var striker := monsters[LUNGING_MONSTER]
		if succeeded:
			pull_caption.text = "Keris berhasil dicabut!"
			var release := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			release.tween_property(keris, "position", saka.position + Vector2(32, -93), 0.28)
			release.parallel().tween_property(keris, "rotation", -0.40, 0.28)
			await release.finished
		elif not striker.visible:
			await zoom_pull_to(1.0, 0.18).finished
			striker.position = Vector2(saka.position.x + MONSTER_OFFSETS[LUNGING_MONSTER], SUMMIT_FLOOR + 1.0)
			striker.show()
		start_cliffhanger_audio()
		await wait_for(LUNGE_WINDUP)
		keris_strain.stop()
		scrape.pitch_scale = 1.1
		scrape.play()
		var focus := saka.position + Vector2(0, -115)
		var lunge := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		lunge.tween_method(attack_zoom.bind(focus), 0.0, 1.0, LUNGE_DURATION)
		var target := Vector2(saka.position.x + MONSTER_CLOSE[LUNGING_MONSTER] * 0.36, SUMMIT_FLOOR - 18.0)
		lunge.tween_property(striker, "position", target, LUNGE_DURATION)
		await lunge.finished
		keris_percussion.stop()
		blackout.color.a = 1.0
		blackout.show()
		if continue_to_menu:
			get_tree().root.get_node("PlaybackSpeed").hide()
		pull_caption.text = ""
		danger_tint.color.a = 0.0
		await wait_for(BLACKOUT_BEFORE_END_CARD)
		var mobile: bool = get_tree().root.get_node("MobileInput").enabled
		var ctrl_end := get_tree().root.get_node_or_null("ControllerInput")
		if succeeded:
			end_card.text = "ACT 1 SELESAI"
			result_caption.text = "Keris berhasil dicabut."
			if ctrl_end:
				if continue_to_menu:
					ctrl_end.bind_label(replay_hint, "Enter · Main Menu", "A · Main Menu", "Ketuk: Main Menu")
				else:
					ctrl_end.bind_label(replay_hint, "R · Ulang     Esc · Keluar", "R · Ulang     B / Start · Keluar", "Ketuk: Ulang")
			else:
				replay_hint.text = ("Ketuk: Main Menu" if continue_to_menu else "Ketuk: Ulang") if mobile else ("Enter · Main Menu" if continue_to_menu else "R · Ulang     Esc · Keluar")
		else:
			end_card.text = "GAME OVER"
			result_caption.text = "Saka keburu diterjang. Keris masih tertancap."
			if ctrl_end:
				ctrl_end.bind_label(replay_hint, "Ulang dari altar · R / Enter", "Ulang dari altar · A", "Ketuk: Ulang dari altar")
			else:
				replay_hint.text = "Ketuk: Ulang dari altar" if mobile else "Ulang dari altar · R / Enter"
		end_card.show()
		result_caption.show()
		replay_hint.show()
		ended = true
		if succeeded:
			act_finished.emit()

	func start_cliffhanger_audio() -> void:
		cliffhanger_rumble.volume_db = -12.0
		cliffhanger_rumble.play(0.16)
		lunge_growl.play(0.28)
		var rise_time := LUNGE_WINDUP + LUNGE_DURATION + BLACKOUT_BEFORE_END_CARD
		cliffhanger_audio = create_tween()
		cliffhanger_audio.tween_property(cliffhanger_rumble, "volume_db", -1.0, rise_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		cliffhanger_audio.parallel().tween_property(keris_strain, "volume_db", -42.0, LUNGE_WINDUP)
		cliffhanger_audio.parallel().tween_property(keris_percussion, "volume_db", -55.0, LUNGE_WINDUP)
		cliffhanger_audio.tween_interval(0.32)
		cliffhanger_audio.tween_property(cliffhanger_rumble, "volume_db", -52.0, 1.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		cliffhanger_audio.tween_callback(cliffhanger_rumble.stop)

	func stop_cliffhanger_audio() -> void:
		if is_instance_valid(cliffhanger_audio):
			cliffhanger_audio.kill()
		cliffhanger_rumble.stop()
		keris_percussion.stop()
		lunge_growl.stop()
		for growl in monster_growls:
			growl.stop()

	func attack_zoom(amount: float, focus: Vector2) -> void:
		world.scale = Vector2.ONE * lerpf(1.0, 1.11, amount)
		var shake := Vector2(sin(amount * TAU * 2.0), cos(amount * TAU * 3.0)) * amount * 17.0
		world.position = (pull_frame + focus - focus * world.scale + shake).round()
		danger_tint.color = Color(0.67, 0.19, 0.20, lerpf(0.22, 0.57, amount))

	func build_monsters() -> void:
		var texture := load_art("bayangan_utusan.png")
		for index in MONSTER_OFFSETS.size():
			var zoom: float = MONSTER_WIDTHS[index] / MONSTER_REGION.size.x
			var monster := add_art(world, texture, Vector2.ZERO, zoom)
			monster.name = "Utusan%d" % (index + 1)
			monster.region_enabled = true
			monster.region_rect = MONSTER_REGION
			monster.offset.y = -MONSTER_REGION.size.y * 0.5
			monster.flip_h = MONSTER_OFFSETS[index] > 0.0
			monster.z_index = 1
			monster.hide()
			monsters.append(monster)

	func surround_altar() -> void:
		var last_entrance: Tween
		for turn in MONSTER_ENTRANCE_ORDER.size():
			var index: int = MONSTER_ENTRANCE_ORDER[turn]
			var monster := monsters[index]
			var offset: float = MONSTER_OFFSETS[index]
			var side := signf(offset)
			var final_x: float = saka.position.x + offset
			var from_edge: float = VIEW.x * 0.5 + MONSTER_WIDTHS[index] * 0.40
			monster.position = Vector2(saka.position.x + side * from_edge, SUMMIT_FLOOR + 1.0)
			monster.self_modulate.a = 0.0
			monster.scale.y = monster.scale.x * 0.82
			var entrance := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			entrance.tween_interval(turn * 0.31)
			entrance.tween_callback(monster.show)
			if turn < monster_growls.size():
				var growl := monster_growls[turn]
				growl.position = Vector2(final_x, SUMMIT_FLOOR - 128.0)
				entrance.tween_callback(growl.play)
			entrance.tween_property(monster, "position:x", final_x + side * 88.0, 0.56)
			entrance.parallel().tween_property(monster, "scale:y", monster.scale.x, 0.56)
			entrance.parallel().tween_property(monster, "self_modulate:a", 1.0, 0.42)
			entrance.tween_interval(0.12)
			entrance.tween_callback(play_monster_step.bind(monster))
			entrance.tween_property(monster, "position:x", final_x, 0.27)
			last_entrance = entrance
		await last_entrance.finished

	func play_monster_step(monster: Sprite2D) -> void:
		monster_step.position = monster.position
		monster_step.play()

	func wait_for(seconds: float) -> void:
		await get_tree().create_timer(seconds, false).timeout
