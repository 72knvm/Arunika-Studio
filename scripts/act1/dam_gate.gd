extends Node2D
## The workshop art is split into the moving wood and the parts revealed by draining.

const PIN_POSITIONS := [Vector2(403, 459), Vector2(1033, 459)]
const PIN_OUTLINE := [
	Vector2(1, 9), Vector2(12, 1), Vector2(49, 1), Vector2(52, 6),
	Vector2(52, 23), Vector2(44, 28), Vector2(44, 41), Vector2(49, 43),
	Vector2(50, 49), Vector2(45, 54), Vector2(45, 57), Vector2(50, 60),
	Vector2(49, 66), Vector2(44, 70), Vector2(44, 115), Vector2(6, 115),
	Vector2(6, 70), Vector2(1, 66), Vector2(1, 61), Vector2(7, 57),
	Vector2(7, 54), Vector2(1, 50), Vector2(1, 45), Vector2(7, 41),
	Vector2(7, 28), Vector2(1, 25),
]
const RESERVOIR := Rect2(0, 418, 1672, 157)
const OPENING := Rect2(478, 607, 546, 334)

var pins_removed := 0
var wet_art: Texture2D
var dry_art: Texture2D


func setup(wet_texture: Texture2D, dry_texture: Texture2D) -> void:
	wet_art = wet_texture
	dry_art = dry_texture


func pull_pin(index: int) -> void:
	if index != pins_removed:
		return
	var at: Vector2 = PIN_POSITIONS[index]
	var water_sample_x := 64.0 if index == 0 else -62.0
	add_patch(wet_art, Rect2(at + Vector2(water_sample_x, -3), Vector2(60, 108)), at + Vector2(-4, -3))
	var socket_area := Rect2(at + Vector2(-7, 105), Vector2(65, 43))
	add_patch(dry_art, socket_area, socket_area.position)
	var pin := Polygon2D.new()
	pin.position = at
	pin.texture = wet_art
	pin.polygon = PackedVector2Array(PIN_OUTLINE)
	var uv := PackedVector2Array()
	for vertex: Vector2 in PIN_OUTLINE:
		uv.append(at + vertex)
	pin.uv = uv
	add_child(pin)
	var pull := create_tween()
	pull.tween_property(pin, "position", at + Vector2(-8, -36), 0.32).set_trans(Tween.TRANS_QUAD)
	pull.tween_property(pin, "position", at + Vector2(-106, 176), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	pull.parallel().tween_property(pin, "rotation", -0.8, 0.38)
	pull.parallel().tween_property(pin, "modulate:a", 0.0, 0.18).set_delay(0.2)
	await pull.finished
	pin.queue_free()
	pins_removed += 1


func drain() -> void:
	if pins_removed != PIN_POSITIONS.size():
		return
	add_patch(dry_art, OPENING, OPENING.position)
	var spill := Polygon2D.new()
	spill.color = Color(0.20, 0.48, 0.53, 0.76)
	spill.polygon = PackedVector2Array([
		Vector2(498, 607), Vector2(1006, 607), Vector2(1006, 658),
		Vector2(908, 772), Vector2(950, 869), Vector2(866, 941),
		Vector2(568, 941), Vector2(591, 835), Vector2(509, 739),
	])
	add_child(spill)
	var panel := add_patch(wet_art, OPENING, OPENING.position)
	var dry_reservoir := add_patch(dry_art, Rect2(RESERVOIR.position, Vector2(RESERVOIR.size.x, 1)), RESERVOIR.position)
	# Reveal the exposed bank from the old waterline downward as the panel falls.
	var release := create_tween().set_parallel(true)
	release.tween_property(panel, "position:y", OPENING.end.y, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	release.tween_property(spill, "modulate:a", 0.0, 0.72).set_delay(0.47)
	release.tween_method(func(depth: float) -> void:
		dry_reservoir.region_rect = Rect2(RESERVOIR.position, Vector2(RESERVOIR.size.x, ceilf(depth)))
	, 1.0, RESERVOIR.size.y, 1.40).set_delay(0.18)
	await release.finished
	panel.queue_free()
	spill.queue_free()


func add_patch(texture: Texture2D, region: Rect2, at: Vector2) -> Sprite2D:
	var patch := Sprite2D.new()
	patch.texture = texture
	patch.centered = false
	patch.region_enabled = true
	patch.region_filter_clip_enabled = true
	patch.region_rect = region
	patch.position = at
	add_child(patch)
	return patch
