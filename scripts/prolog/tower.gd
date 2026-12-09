extends "res://scripts/prolog/waterfront.gd"
## Solo entrance with a continuous first-person repeated-press interaction.

signal door_opened

enum Phase { APPROACH, MASHING, OPENING, OPEN }

const ENTRY_X := 1380.0
const INTERACT_X := 670.0
const INTERACT_RADIUS := 70.0
const DOOR_ORIGIN := Vector2(280, 420)
const DOOR_SIZE := Vector2(300, 450)
const FACADE_OUTLINE := [
	Vector2(0, 0), Vector2(894, 0), Vector2(894, 48), Vector2(876, 48),
	Vector2(876, 72), Vector2(864, 72), Vector2(864, 84), Vector2(852, 84),
	Vector2(852, 96), Vector2(828, 96), Vector2(828, 138), Vector2(900, 138),
	Vector2(900, 174), Vector2(894, 174), Vector2(894, 192), Vector2(888, 192),
	Vector2(888, 228), Vector2(882, 228), Vector2(882, 240), Vector2(870, 240),
	Vector2(870, 288), Vector2(858, 288), Vector2(858, 318), Vector2(918, 318),
	Vector2(918, 408), Vector2(912, 408), Vector2(912, 420), Vector2(900, 420),
	Vector2(900, 516), Vector2(942, 516), Vector2(942, 564), Vector2(936, 564),
	Vector2(936, 576), Vector2(918, 576), Vector2(918, 708), Vector2(1110, 708),
	Vector2(1110, 696), Vector2(1158, 696), Vector2(1158, 708), Vector2(1452, 708),
	Vector2(1452, 696), Vector2(1500, 696), Vector2(1500, 708), Vector2(1672, 708),
	Vector2(1672, 941), Vector2(0, 941),
]
const TAP_PRESSURE = preload("res://scripts/core/tap_pressure.gd")
const POV = preload("res://scripts/ui/door_pov.gd")

@export var exterior_texture: Texture2D
@export var door_texture: Texture2D

@onready var strain_sound: AudioStreamPlayer = $StrainSound

var phase := Phase.APPROACH
var tap_pressure := TAP_PRESSURE.new(9.0, 16.0, 0.16)
var pressure: float:
	get:
		return tap_pressure.value
var midpoint_shown := false
var _strain_started := false
var door_leaves: Array[Node2D] = []
var door_clip: Control
var gate_hud: CanvasLayer
var pov: Control
var progress: Range
var _lines: Dictionary


func _ready() -> void:
	var editor_layout := get_node_or_null("TampilanEditor")
	if editor_layout != null:
		editor_layout.hide()
		editor_layout.queue_free()
	spawn_x = ENTRY_X
	route_length = VIEW_SIZE.x
	camera_lead_ratio = 0.0
	super._ready()
	saka.left_limit = INTERACT_X
	saka.facing_left = true
	saka.advance(0, 0)
	saka.z_index = 2
	tara.hide()
	tara.stop_follow()
	_use_doomsday_backdrop()
	update_camera()
	bridge.hide()
	lamps.hide()
	_lines = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/tower.json"))
	_build_entrance()
	gate_hud = CanvasLayer.new()
	gate_hud.name = "DoorCloseup"
	gate_hud.layer = 30
	add_child(gate_hud)
	pov = POV.new()
	gate_hud.add_child(pov)
	progress = pov.progress
	var ctrl := get_tree().root.get_node_or_null("ControllerInput")
	if ctrl:
		ctrl.bind_label(pov.progress.hint, "Tekan cepat!", "Tekan X cepat!", "Ketuk cepat!")
	else:
		pov.progress.hint.text = "Ketuk cepat!" if MobileInput.enabled else "Tekan cepat!"
	gate_hud.hide()
	var help_label: Label = $Overlay/Panel/Margin/Rows/Help
	if ctrl:
		ctrl.bind_label(help_label, "A/D: Jalan | E: Periksa pintu / tekan berulang", "Stick / D-Pad: Jalan | X: Periksa pintu / tekan berulang", "Ketuk tombol layar untuk bergerak & periksa")
	else:
		help_label.text = "A/D: Jalan | E: Periksa pintu / tekan berulang"


func _build_entrance() -> void:
	var facade := Node2D.new()
	facade.name = "EntranceFacade"
	facade.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(facade)
	move_child(facade, saka.get_index())
	# The exterior sheet includes a painted skyline. Keep the facade and railing in front of the shared backdrop.
	var art := Polygon2D.new()
	art.name = "Exterior"
	art.texture = exterior_texture
	art.polygon = PackedVector2Array(FACADE_OUTLINE)
	var source_scale := exterior_texture.get_size() / VIEW_SIZE
	var source_uv := PackedVector2Array()
	for point: Vector2 in FACADE_OUTLINE:
		source_uv.append(point * source_scale)
	art.uv = source_uv
	facade.add_child(art)
	# Continue the opaque bottom edge beyond the walkable floor.
	var edge := AtlasTexture.new()
	edge.atlas = exterior_texture
	edge.region = Rect2(0, exterior_texture.get_height() - 1, exterior_texture.get_width(), 1)
	edge.filter_clip = true
	var foundation := Sprite2D.new()
	foundation.name = "GroundExtension"
	foundation.texture = edge
	foundation.centered = false
	foundation.position.y = VIEW_SIZE.y
	foundation.scale = Vector2(VIEW_SIZE.x / edge.get_width(), FLOOR_EXTENSION_HEIGHT)
	facade.add_child(foundation)
	door_clip = Control.new()
	door_clip.name = "DoorOpening"
	door_clip.position = DOOR_ORIGIN
	door_clip.size = DOOR_SIZE
	door_clip.clip_contents = true
	door_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	facade.add_child(door_clip)
	for side in range(2):
		var leaf := Node2D.new()
		leaf.position.x = side * DOOR_SIZE.x * .5
		door_clip.add_child(leaf)
		door_leaves.append(leaf)
		var atlas := AtlasTexture.new()
		atlas.atlas = door_texture
		atlas.region = Rect2(side * door_texture.get_width() * .5, 0, door_texture.get_width() * .5, door_texture.get_height())
		atlas.filter_clip = true
		var leaf_art := Sprite2D.new()
		leaf_art.texture = atlas
		leaf_art.centered = false
		leaf_art.scale = Vector2(DOOR_SIZE.x * .5, DOOR_SIZE.y) / atlas.get_size()
		leaf.add_child(leaf_art)


func advance(direction: float, delta: float) -> void:
	if phase == Phase.APPROACH:
		saka.advance(direction, delta)
		update_camera()


func can_interact() -> bool:
	return phase == Phase.APPROACH and absf(saka.position.x - INTERACT_X) <= INTERACT_RADIUS


func is_pov_active() -> bool:
	return phase != Phase.APPROACH


func handle_interaction_input(event: InputEventKey) -> void:
	if event.physical_keycode != KEY_E:
		return
	var new_press := tap_pressure.read_key(event)
	if not event.pressed:
		pov.set_key_pressed(false)
		return
	if event.echo:
		return
	if can_interact():
		get_viewport().set_input_as_handled()
		_begin_effort()
	elif phase == Phase.MASHING and new_press:
		pov.set_key_pressed(true)
		get_viewport().set_input_as_handled()
		_tap()


func _begin_effort() -> void:
	phase = Phase.MASHING
	tap_pressure.key_held = true
	pov.set_key_pressed(true)
	stop_characters()
	saka.facing_left = true
	gate_hud.show()
	pov.modulate.a = 0.0
	var closeup := create_tween()
	closeup.tween_property(pov, "modulate:a", 1.0, .22)
	_say_stage("gate_locked")


func _tap() -> void:
	tap_pressure.tap()
	var ratio := tap_pressure.value / TAP_PRESSURE.MAX_PRESSURE
	pov.set_pressure(ratio)
	pov.tap()
	if not _strain_started:
		_strain_started = true
		strain_sound.play()
	if ratio >= 1.0:
		_open_door()
	elif not midpoint_shown and ratio >= 0.5:
		midpoint_shown = true
		strain_sound.pitch_scale = 0.87
		strain_sound.volume_db = -7.0
		strain_sound.play()
		_say_stage("gate_strain")


func animate_effects(delta: float) -> void:
	if phase != Phase.MASHING:
		return
	tap_pressure.advance(delta / Engine.time_scale)
	var ratio := tap_pressure.value / TAP_PRESSURE.MAX_PRESSURE
	pov.set_pressure(ratio)
	var opening := ratio * 48.0
	door_leaves[0].position.x = -opening
	door_leaves[1].position.x = DOOR_SIZE.x * .5 + opening


func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED:
		# Releases while paused never reach the gameplay handler.
		tap_pressure.key_held = Input.is_physical_key_pressed(KEY_E)
		if is_instance_valid(pov):
			pov.set_key_pressed(tap_pressure.key_held)


func _say_stage(stage: String, replace := false) -> void:
	pov.say(_lines[stage][0].text, replace)


func _open_door() -> void:
	phase = Phase.OPENING
	strain_sound.stop()
	$DoorSound.play()
	_say_stage("gate_open", true)
	var opening := create_tween().set_parallel(true)
	opening.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	opening.tween_property(door_leaves[0], "position:x", -160.0, .85)
	opening.tween_property(door_leaves[1], "position:x", 310.0, .85)
	await pov.open_fully()
	await get_tree().create_timer(.8, false).timeout
	phase = Phase.OPEN
	door_opened.emit()


func help_text() -> String:
	if phase != Phase.APPROACH:
		return ""
	var ctrl := get_tree().root.get_node_or_null("ControllerInput")
	var move_hint: String = ctrl.pick_mode("A/D atau ←/→: Jalan · Dekati pintu megabuilding", "Stick / D-Pad: Jalan · Dekati pintu megabuilding", "") if ctrl else "A/D atau ←/→: Jalan · Dekati pintu megabuilding"
	return move_hint
