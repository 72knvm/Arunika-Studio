extends RefCounted
## Close framing for stopped dialogue in levels that move their world instead of a Camera2D.

const ZOOM := 1.24
const FEET_Y := 610.0
const PUSH_IN_SECONDS := 0.42
const PULL_OUT_SECONDS := 0.30


static func focused_position(feet: Vector2, viewport_size: Vector2, bounds: Rect2) -> Vector2:
	var screen_feet := Vector2(viewport_size.x * 0.5, FEET_Y)
	var minimum := viewport_size - bounds.end * ZOOM
	var maximum := -bounds.position * ZOOM
	return (screen_feet - feet * ZOOM).clamp(minimum, maximum).round()


static func move(world: Node2D, at: Vector2, zoom: Vector2, seconds: float) -> void:
	var tween := world.create_tween().set_parallel()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(world, "position", at, seconds)
	tween.tween_property(world, "scale", zoom, seconds)
	await tween.finished
