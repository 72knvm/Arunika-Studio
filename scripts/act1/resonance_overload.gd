extends Node2D
## Brief world-space charge before the involuntary jump from the dam.

const GRID := Vector2(4, 4)
const CYAN := Color("8dd5dd")
const VIOLET := Color("ad82d6")
const SUCTION_START := 1.45
const SUCTION_DURATION := 0.55

var rift_center := Vector2.ZERO
var elapsed := 0.0


func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()


func _draw() -> void:
	var charge := smoothstep(0.05, 0.6, elapsed)
	var pull := smoothstep(SUCTION_START, SUCTION_START + SUCTION_DURATION, elapsed)
	for index in range(22):
		var seed := float(index)
		var life := fposmod(elapsed * 1.55 + seed * 0.37, 1.0)
		var spread := lerpf(1.2, 0.24, life) * lerpf(1.0, 0.54, pull)
		var direction := Vector2.from_angle(seed * 2.4 + elapsed * 0.45)
		var at := (direction * Vector2(305, 168) * spread + Vector2(14, 27)).snapped(GRID)
		var tint := CYAN if index % 3 != 0 else VIOLET
		tint.a = sin(life * PI) * charge * lerpf(0.68, 1.0, pull)
		draw_rect(Rect2(at, Vector2(12, 4) if index % 4 == 0 else GRID), tint)

	for beat: float in [0.18, 0.91]:
		var pulse := (elapsed - beat) / 0.62
		if pulse > 0.0 and pulse < 1.0:
			var tint := Color(CYAN, (1.0 - pulse) * 0.52)
			draw_arc(Vector2.ZERO, lerpf(25.0, 136.0, pulse), -2.6, -0.35, 10, tint, 5.0)
			draw_arc(Vector2.ZERO, lerpf(25.0, 136.0, pulse), 0.3, 2.2, 9, tint, 5.0)

	if elapsed < SUCTION_START:
		return
	var target := to_local(rift_center)
	var arc := PackedVector2Array([Vector2.ZERO])
	for index in range(1, 8):
		var progress := index / 8.0
		var bend := sin(float(index) * 1.8 + elapsed * 18.0) * 28.0
		arc.append((target * progress + Vector2(0, bend)).snapped(GRID))
	arc.append(target.snapped(GRID))
	draw_polyline(arc, Color(VIOLET, 0.62), 12.0)
	draw_polyline(arc, Color(CYAN, 0.84), 4.0)
