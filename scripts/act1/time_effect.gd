extends Node2D
## Efek pecahan resonansi dan transisi lompatan waktu.

signal jump_finished

const VIEW := Vector2(1672, 941)
const SHARDS := "res://assets/shaders/act1_shards.gdshader"
const FLIGHT := "res://assets/shaders/act1_flight.gdshader"

var level: Node2D
var fragment: ColorRect
var fragment_material: ShaderMaterial
var flight: ColorRect
var flight_material: ShaderMaterial
var flash: ColorRect
var belt: Node2D
var source_capture: SubViewport
var target_capture: SubViewport
var sounds: Dictionary = {}
var cue_age := 0.0
var jumping := false
var jump_age := 0.0
var jump_duration := 3.0
var flash_age := 1.0
var ready_played := false
var rumble_played := false
var sync_played := false
var rush_played := false
var shard_flashes_played := 0


func setup(owner_level: Node2D) -> void:
	level = owner_level
	fragment_material = ShaderMaterial.new()
	fragment_material.shader = load(SHARDS)
	fragment = ColorRect.new()
	fragment.size = VIEW
	fragment.z_index = 50
	fragment.material = fragment_material
	fragment.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fragment.visible = false
	add_child(fragment)
	var cinematic := CanvasLayer.new()
	cinematic.layer = 80
	add_child(cinematic)
	flight_material = ShaderMaterial.new()
	flight_material.shader = load(FLIGHT)
	flight = ColorRect.new()
	flight.size = VIEW
	flight.material = flight_material
	flight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flight.visible = false
	cinematic.add_child(flight)
	flash = ColorRect.new()
	flash.size = VIEW
	flash.color = Color(0.87, 0.93, 0.92, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cinematic.add_child(flash)
	belt = Node2D.new()
	belt.position = Vector2(8, -133)
	belt.z_index = 2
	level.saka.add_child(belt)
	var halo := Polygon2D.new()
	halo.color = Color(0.50, 0.77, 0.90, 0.22)
	halo.polygon = PackedVector2Array([Vector2(-24, 0), Vector2(-12, -12), Vector2(0, -24), Vector2(12, -12), Vector2(24, 0), Vector2(12, 12), Vector2(0, 24), Vector2(-12, 12)])
	belt.add_child(halo)
	var core := Polygon2D.new()
	core.color = Color(0.75, 0.91, 0.95, 0.85)
	core.polygon = PackedVector2Array([Vector2(-4,-4), Vector2(4,-4), Vector2(4,4), Vector2(-4,4)])
	belt.add_child(core)
	belt.modulate.a = 0.0
	for definition in [
		["rumble", "rumble.ogg", -16.0], ["sync", "belt_sync.ogg", -11.0],
		["shard", "portal_lightning.ogg", -8.0],
		["ready", "archive_success.ogg", -15.0], ["launch", "portal_split.ogg", -9.0],
		["travel", "portal_bed.ogg", -12.0], ["rush", "portal_pull.ogg", -9.0],
		["land", "portal_merge.ogg", -10.0]
	]:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/audio/prolog/" + definition[1])
		player.volume_db = definition[2]
		add_child(player)
		sounds[definition[0]] = player


func begin_cue(target_era: bool, center: Vector2) -> void:
	release_captures()
	source_capture = level.capture_environment(level.future)
	target_capture = level.capture_environment(target_era)
	fragment_material.set_shader_parameter("other_era", target_capture.get_texture())
	fragment_material.set_shader_parameter("cue_center", center)
	fragment_material.set_shader_parameter("jump", 0.0)
	flight_material.set_shader_parameter("past_texture", source_capture.get_texture())
	flight_material.set_shader_parameter("future_texture", target_capture.get_texture())
	cue_age = 0.0
	ready_played = false
	rumble_played = false
	sync_played = false
	shard_flashes_played = 0
	fragment.visible = true


func advance_cue(delta: float) -> void:
	cue_age += delta
	var intensity := 0.18 + pow(maxf(0.0, sin((cue_age - 3.8) * 1.8)), 4.0) * 0.24
	if cue_age < 1.5:
		intensity = smoothstep(0.05, 0.22, cue_age) * (1.0 - smoothstep(1.08, 1.5, cue_age)) * 0.90
	elif cue_age < 2.2:
		intensity = 0.0
	elif cue_age < 3.8:
		intensity = smoothstep(2.2, 2.48, cue_age) * (1.0 - smoothstep(3.42, 3.8, cue_age)) * 0.79
	fragment.visible = intensity > 0.001
	fragment_material.set_shader_parameter("elapsed", cue_age)
	fragment_material.set_shader_parameter("glimpse", intensity)
	belt.modulate.a = pow(maxf(0.0, sin((cue_age - 1.8) * 4.2)), 2.0) * smoothstep(1.7, 2.2, cue_age)
	level.ambient.volume_db = lerpf(-18.0, -30.0, intensity)
	level.ambient.pitch_scale = lerpf(1.0, 0.65, intensity)
	level.dust_flow = 0.0 if cue_age < 0.55 else (-1.8 if cue_age >= 2.2 and cue_age < 3.15 else 0.45)
	if not rumble_played:
		rumble_played = true
		sounds.rumble.play()
	if cue_age > 1.5:
		sounds.rumble.stop()
	if cue_age >= 0.12 and shard_flashes_played == 0:
		shard_flashes_played = 1
		sounds.shard.pitch_scale = 1.12
		sounds.shard.play()
	elif cue_age >= 2.30 and shard_flashes_played == 1:
		shard_flashes_played = 2
		sounds.shard.pitch_scale = 0.96
		sounds.shard.play()
	if cue_age >= 2.2 and not sync_played:
		sync_played = true
		sounds.sync.play()


func show_ready() -> void:
	if not ready_played:
		sounds.ready.play()
		ready_played = true


func begin_jump(unstable := false, launch_origin := Vector2(0.378, 0.748)) -> void:
	jumping = true
	jump_age = 0.0
	jump_duration = 2.25 if unstable else 3.0
	rush_played = false
	fragment.visible = false
	flight.visible = true
	flight_material.set_shader_parameter("progress", 0.0)
	flight_material.set_shader_parameter("elapsed", 0.0)
	flight_material.set_shader_parameter("unstable", unstable)
	flight_material.set_shader_parameter("launch_origin", launch_origin)
	sounds.launch.play()
	sounds.travel.play()
	level.ambient.volume_db = -31.0


func advance(delta: float) -> void:
	if flash_age < 0.26:
		flash_age += delta
		flash.color.a = maxf(0.0, 1.0 - flash_age / 0.26)
	if not jumping:
		return
	jump_age += delta
	var progress := clampf(jump_age / jump_duration, 0.0, 1.0)
	flight_material.set_shader_parameter("progress", progress)
	flight_material.set_shader_parameter("elapsed", jump_age)
	belt.modulate.a = maxf(0.0, 1.0 - jump_age / 0.45)
	sounds.travel.pitch_scale = lerpf(0.8, 1.35, progress)
	if jump_age > 0.42 and not rush_played:
		rush_played = true
		sounds.rush.play()
	if progress >= 1.0:
		jumping = false
		flight.visible = false
		flash.color.a = 1.0
		flash_age = 0.0
		sounds.travel.stop()
		sounds.rush.stop()
		sounds.land.play()
		jump_finished.emit()


func release_captures() -> void:
	if source_capture != null:
		source_capture.queue_free()
		source_capture = null
	if target_capture != null:
		target_capture.queue_free()
		target_capture = null


func stop_audio() -> void:
	for player: AudioStreamPlayer in sounds.values():
		player.stop()
		player.stream = null
	fragment_material.set_shader_parameter("other_era", null)
	flight_material.set_shader_parameter("past_texture", null)
	flight_material.set_shader_parameter("future_texture", null)
	release_captures()
