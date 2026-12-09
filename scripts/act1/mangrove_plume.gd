extends Node2D
## Partikel uap di area pipa.

var elapsed := 0.0
var strength := 1.0
const GRID := 4.0


func advance(delta: float) -> void:
	elapsed += delta
	queue_redraw()


func block_rect(position: Vector2, size: Vector2, color: Color) -> void:
	var snapped := (position / GRID).floor() * GRID
	var snapped_size := (size / GRID).ceil() * GRID
	draw_rect(Rect2(snapped, snapped_size), color)


func _draw() -> void:
	# The narrow source becomes a wider descending jet across the walking lane.
	for index in range(54):
		var seed_value := float(index) * 2.399963
		var age := fposmod(elapsed * 0.66 + float(index) / 54.0, 1.0)
		var spread := 5.0 + age * 31.0
		var position := Vector2(310.0 * age, 245.0 * age)
		position += Vector2(sin(seed_value), cos(seed_value * 1.7)) * spread
		var radius := 8.0 + 29.0 * age
		var opacity := (1.0 - smoothstep(0.70, 1.0, age)) * (0.45 + 0.12 * sin(seed_value)) * strength
		var cloud := Color(0.69, 0.78, 0.77, opacity)
		block_rect(position - Vector2(radius, radius * 0.5), Vector2(radius * 2.0, radius), cloud)
		block_rect(position - Vector2(radius * 0.65, radius), Vector2(radius * 1.3, radius * 2.0), cloud)
		block_rect(position - Vector2(radius * 0.5, radius * 0.65), Vector2(radius, radius * 0.5), Color(0.91, 0.92, 0.84, opacity * 0.65))
	# A small low cloud breaks up as the jet reaches the pavement.
	for index in range(18):
		var seed_value := float(index) * 2.17
		var age := fposmod(elapsed * 0.36 + float(index) / 18.0, 1.0)
		var position := Vector2(235.0 + age * 140.0, 236.0 - age * 78.0 + sin(seed_value) * 16.0)
		var radius := 15.0 + age * 34.0
		var opacity := sin(age * PI) * 0.15 * strength
		block_rect(position - Vector2(radius, radius * 0.4), Vector2(radius * 2.0, radius * 0.8), Color(0.69, 0.78, 0.77, opacity))
