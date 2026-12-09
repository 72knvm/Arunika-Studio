extends "res://scripts/prolog/saka_walk.gd"

const JARIK_FRAMES := "res://assets/characters/saka/jarik/walk.tres"
const JARIK_HEIGHT := 634.0
const JARIK_FLOOR := 704.0
const STEP_SOUNDS: Array[AudioStream] = [
	preload("res://assets/audio/act1/footstep_1.ogg"),
	preload("res://assets/audio/act1/footstep_2.ogg"),
	preload("res://assets/audio/act1/footstep_3.ogg"),
]
const FIRST_STEP_DISTANCE := 15.0
const STRIDE_DISTANCE := 71.0

var jarik_equipped := false
var footstep_volume_db := -12.0
var footstep_pitch := 1.0
var _jarik_frames: SpriteFrames
var _footsteps := AudioStreamPlayer.new()
var _stride_remaining := FIRST_STEP_DISTANCE
var _standing_time := 0.0


func _ready() -> void:
	super._ready()
	var steps := AudioStreamRandomizer.new()
	steps.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	steps.random_pitch = 1.05
	steps.random_volume_offset_db = 0.8
	for stream in STEP_SOUNDS:
		steps.add_stream(steps.streams_count, stream)
	_footsteps.name = "SakaFootsteps"
	_footsteps.stream = steps
	_footsteps.max_polyphony = 2
	add_child(_footsteps)


func advance(direction: float, delta: float) -> void:
	var old_x := position.x
	super.advance(direction, delta)
	var distance := absf(position.x - old_x)
	if distance <= 0.01 or not is_visible_in_tree():
		_standing_time += delta
		if _standing_time >= 0.18:
			_stride_remaining = minf(_stride_remaining, FIRST_STEP_DISTANCE)
		return
	_standing_time = 0.0
	_stride_remaining -= distance
	if _stride_remaining <= 0.0:
		_stride_remaining = STRIDE_DISTANCE
		_footsteps.volume_db = footstep_volume_db
		_footsteps.pitch_scale = footstep_pitch
		_footsteps.play()


func set_jarik_equipped(equipped: bool) -> void:
	if jarik_equipped == equipped:
		return
	var animation := sprite.animation
	if equipped and _jarik_frames == null:
		_jarik_frames = load(JARIK_FRAMES) as SpriteFrames
	jarik_equipped = equipped
	if equipped:
		sprite.sprite_frames = _jarik_frames
	elif belt_equipped:
		sprite.sprite_frames = belt_frames()
	else:
		sprite.sprite_frames = FRAMES
	sprite.play(animation)
	sprite.set_frame_and_progress(0, 0.0)
	_align_frame()


func _align_frame() -> void:
	if sprite == null or sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(sprite.animation):
		return
	if not jarik_equipped:
		super._align_frame()
		return
	var texture := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if texture == null:
		return
	var size := texture.get_size()
	sprite.flip_h = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * display_height / JARIK_HEIGHT
	sprite.offset = Vector2(0.0, size.y * 0.5 - JARIK_FLOOR)
	sprite.position = Vector2.ZERO
