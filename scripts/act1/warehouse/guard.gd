extends Node2D

const GAME_ART := preload("res://scripts/core/game_art.gd")
## Aktor penjaga patroli (4-frame walk sheet).

const ART := "res://assets/act1/gudang/guard.png"
const IDLE_ART := "res://assets/act1/gudang/guard_idle.png"
const META := "res://assets/act1/gudang/guard.json"

var display_height := 285.0
var left_end := 400.0
var right_end := 1700.0
var speed := 130.0
var sight_distance := 310.0
var facing := -1
var pause_left := 0.0
var turn_pause := 2.0
var alarm := 0.0
var elapsed := 0.0
var walking := false
var sprite: AnimatedSprite2D
var vision: Polygon2D
var warning: Label
var frames: Array
var idle_definition: Dictionary


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var metadata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(META))
	frames = metadata.frames
	idle_definition = metadata.idle
	var art := ImageTexture.create_from_image(GAME_ART.read_image(ART))
	var animation := SpriteFrames.new()
	animation.add_animation(&"walk")
	animation.set_animation_speed(&"walk", 6.0)
	for definition: Dictionary in frames:
		var atlas := AtlasTexture.new()
		atlas.atlas = art
		atlas.region = Rect2(definition.region[0],definition.region[1],definition.region[2],definition.region[3])
		atlas.filter_clip = true
		animation.add_frame(&"walk",atlas)
	animation.add_animation(&"idle")
	var idle := ImageTexture.create_from_image(GAME_ART.read_image(IDLE_ART))
	animation.add_frame(&"idle",idle)
	vision = Polygon2D.new()
	vision.color = Color(0.91,0.80,0.48,0.07)
	vision.z_index = -25
	add_child(vision)
	var shadow := Polygon2D.new()
	shadow.color = Color(0.06,0.10,0.10,0.2)
	shadow.polygon = PackedVector2Array([Vector2(-42,2),Vector2(-25,-3),Vector2(32,-3),Vector2(48,2),Vector2(30,8),Vector2(-30,8)])
	add_child(shadow)
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = animation
	var cutout := ShaderMaterial.new()
	cutout.shader = load("res://assets/shaders/cutout.gdshader")
	sprite.material = cutout
	add_child(sprite)
	sprite.frame_changed.connect(align_frame)
	sprite.play(&"walk")
	warning = Label.new()
	warning.text = "!"
	warning.position = Vector2(-12,-345)
	warning.add_theme_font_override("font",load("res://assets/fonts/pixelify.ttf"))
	warning.add_theme_font_size_override("font_size",48)
	warning.add_theme_color_override("font_outline_color",Color("173135"))
	warning.add_theme_constant_override("outline_size",5)
	add_child(warning)
	advance(0.0,false)


func align_frame() -> void:
	if sprite == null:
		return
	var definition: Dictionary = idle_definition if sprite.animation == &"idle" else frames[sprite.frame % frames.size()]
	var width: float = definition.region[2]
	var height: float = definition.region[3]
	var anchor: float = definition.anchor_x
	if facing > 0:
		anchor = width - anchor
	sprite.flip_h = facing > 0
	sprite.scale = Vector2.ONE * display_height / (definition.floor - 85.0)
	sprite.offset = Vector2(width * 0.5 - anchor,height * 0.5 - definition.floor)


func advance(delta: float, active: bool) -> void:
	elapsed += delta
	walking = false
	if active:
		if pause_left > 0.0:
			pause_left -= delta
			if pause_left <= 0.0:
				facing *= -1
		else:
			position.x = clampf(position.x + facing * speed * delta,left_end,right_end)
			walking = true
			if position.x <= left_end or position.x >= right_end:
				pause_left = turn_pause
	refresh_pose()


func move_toward_position(target_x: float, delta: float) -> bool:
	var old_x := position.x
	if not is_equal_approx(old_x,target_x):
		facing = 1 if target_x > old_x else -1
	position.x = move_toward(old_x,target_x,speed * delta)
	walking = not is_equal_approx(position.x,old_x)
	refresh_pose()
	return is_equal_approx(position.x,target_x)


func refresh_pose() -> void:
	if walking:
		if sprite.animation != &"walk" or not sprite.is_playing():
			sprite.play(&"walk")
	else:
		if sprite.animation != &"idle":
			sprite.play(&"idle")
		sprite.pause()
	align_frame()
	vision.polygon = PackedVector2Array([Vector2(0,-230),Vector2(facing * sight_distance,-290),Vector2(facing * sight_distance,12)])
	vision.color = Color(0.94,0.30,0.20,0.15) if alarm > 0.0 else Color(0.91,0.80,0.48,0.07)
	warning.visible = alarm > 0.03
	warning.modulate = Color("dd774f") if alarm > 0.6 else Color("e3c9a6")


func sees(point: Vector2) -> bool:
	var offset := point - position
	return absf(offset.y) < 100.0 and offset.x * facing > 0.0 and absf(offset.x) < sight_distance
