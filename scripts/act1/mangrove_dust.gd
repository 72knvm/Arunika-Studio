extends Node2D
## The same particles can drift, stop, or reverse when the local time flow changes.

var clock := 0.0
var intensity := 0.2


func advance(delta: float, flow: float, brightness: float) -> void:
	clock += delta * flow
	intensity = brightness
	queue_redraw()


func _draw() -> void:
	for index in range(25):
		var seed_value := float(index) * 2.399963
		var x := 742.0 + fposmod(index * 91.0 + sin(clock * 0.4 + seed_value) * 26.0, 758.0)
		var y := 430.0 + fposmod(index * 43.0 + clock * 38.0, 380.0)
		var position := Vector2(roundf(x / 6.0), roundf(y / 6.0)) * 6.0
		var alpha := (0.23 + 0.22 * sin(seed_value)) * intensity
		draw_rect(Rect2(position, Vector2(6, 6)), Color(0.91, 0.82, 0.60, alpha))
