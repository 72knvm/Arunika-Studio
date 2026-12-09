extends Control
## Time distinct Space presses to the colored zone; air is the failure budget.

signal completed
signal failed

const KEY_PROGRESS := preload("res://scripts/ui/key_progress.gd")
const TRACK := Rect2(150,90,610,26)
const AIR_BAR := Rect2(150,150,610,12)
const BLUE := Color("63a8b6")
const GREEN := Color("92a665")
const CREAM := Color("eee1bd")
const ZONE_PROFILES := [Vector2(0.30,0.36),Vector2(0.23,0.29),Vector2(0.18,0.22)]

var key: Range
var instruction: Label
var feedback: Label
var active := false
var elapsed := 0.0
var duration := 8.0
var air := 65.0
var cursor := 0.0
var cursor_speed := 0.70
var zone_center := 0.55
var blue_half_width := 0.15
var green_half_width := 0.075
var hits := 0
var misses := 0
var last_hit_sweep := -1
var _space_was_down := false
var _feedback_time := 0.0
var rng := RandomNumberGenerator.new()
var zone_history: Array = []
var zone_sweep := -1


func _ready() -> void:
	rng.randomize()
	position = Vector2(436,88)
	size = Vector2(800,214)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	key = KEY_PROGRESS.new()
	key.position = Vector2(0,57)
	key.scale = Vector2.ONE * 0.68
	add_child(key)
	key.key_label.set_meta("_ctrl_bound", true)
	key.key_label.text = "SPASI"
	key.key_label.add_theme_font_size_override("font_size",28)
	key.hint.hide()
	make_label("Tenangkan napas",Vector2.ZERO,800,30)
	instruction = make_label("Tekan SPASI saat penanda masuk zona biru atau hijau.",Vector2(0,40),800,23)
	var bind_breath_hints := func() -> void:
		if not is_inside_tree():
			return
		var ctrl := get_tree().root.get_node_or_null("ControllerInput")
		if ctrl:
			ctrl.bind_label(key.key_label, "SPASI", "RB", "Napas")
			ctrl.bind_label(instruction, "Tekan SPASI saat penanda masuk zona biru atau hijau.", "Tekan RB saat penanda masuk zona biru atau hijau.", "Ketuk tombol Napas saat penanda masuk zona biru atau hijau.")
	if is_inside_tree():
		bind_breath_hints.call()
	else:
		ready.connect(bind_breath_hints)
	var air_label := make_label("NAPAS",Vector2(150,169),120,19)
	air_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	feedback = make_label("",Vector2(280,169),480,22)
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hide()


func make_label(text: String, at: Vector2, width: float, font_size: int) -> Label:
	var result := Label.new()
	result.text = text
	result.position = at
	result.size = Vector2(width,36)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.add_theme_font_override("font",load("res://assets/fonts/pixelify.ttf"))
	result.add_theme_font_size_override("font_size",font_size)
	result.add_theme_color_override("font_color",CREAM)
	result.add_theme_color_override("font_outline_color",Color("173135"))
	result.add_theme_constant_override("outline_size",5)
	add_child(result)
	return result


func begin(seconds: float) -> void:
	duration = seconds
	elapsed = 0
	air = 65
	cursor = 0
	hits = 0
	misses = 0
	last_hit_sweep = -1
	cursor_speed = 0.70 if seconds <= 8.0 else 0.78
	zone_history.clear()
	zone_sweep = -1
	roll_zone(0)
	_space_was_down = Input.is_physical_key_pressed(KEY_SPACE)
	_feedback_time = 0
	feedback.text = ""
	active = true
	key.value = 0
	key.set_pressed(false)
	show()
	queue_redraw()


func sweep() -> int:
	return int(elapsed * cursor_speed)


func roll_zone(next_sweep: int) -> void:
	var previous := zone_center
	var chance := rng.randf()
	var profile := 0 if chance < 0.45 else (1 if chance < 0.80 else 2)
	var limits: Vector2 = ZONE_PROFILES[profile]
	blue_half_width = rng.randf_range(limits.x,limits.y) * 0.5
	green_half_width = maxf(0.04,blue_half_width * rng.randf_range(0.45,0.52))
	var minimum := blue_half_width + 0.10
	var maximum := 1.0 - blue_half_width - 0.10
	# New targets appear only at the turn, with a visible lead-in from that edge.
	if next_sweep % 2 == 0:
		minimum = maxf(minimum,blue_half_width + (0.30 if next_sweep == 0 else 0.20))
	else:
		maximum = minf(maximum,0.80 - blue_half_width)
	for retry in range(8):
		zone_center = rng.randf_range(minimum,maximum)
		if zone_sweep < 0 or absf(zone_center - previous) >= 0.10:
			break
	if zone_sweep >= 0 and absf(zone_center - previous) < 0.10:
		zone_center = minimum if absf(minimum - previous) > absf(maximum - previous) else maximum
	zone_sweep = next_sweep
	zone_history.append({"sweep":next_sweep,"center":zone_center,"width":blue_half_width * 2.0,"profile":["besar","sedang","kecil"][profile]})


func in_blue_zone() -> bool:
	return absf(cursor - zone_center) <= blue_half_width


func in_green_zone() -> bool:
	return absf(cursor - zone_center) <= green_half_width


func tick(delta: float, pressed: bool) -> void:
	if not active:
		return
	elapsed = minf(duration,elapsed + delta)
	var cycle := fmod(elapsed * cursor_speed,2.0)
	cursor = cycle if cycle <= 1.0 else 2.0 - cycle
	if sweep() != zone_sweep:
		roll_zone(sweep())
	air = maxf(0,air - delta * 12.5)
	key.set_pressed(pressed)
	if pressed and not _space_was_down:
		attempt()
	_space_was_down = pressed
	_feedback_time -= delta
	if _feedback_time <= 0:
		feedback.text = ""
	queue_redraw()
	if air <= 0:
		active = false
		hide()
		failed.emit()
	elif elapsed >= duration:
		active = false
		hide()
		completed.emit()


func attempt() -> void:
	if in_blue_zone() and sweep() != last_hit_sweep:
		var perfect := in_green_zone()
		air = minf(100,air + (30.0 if perfect else 22.0))
		last_hit_sweep = sweep()
		hits += 1
		feedback.text = "Tenang..." if perfect else "Napas stabil"
		feedback.modulate = GREEN if perfect else BLUE
	else:
		air = maxf(0,air - 18.0)
		misses += 1
		feedback.text = "Terlalu cepat" if in_blue_zone() else "Terlewat — napas berkurang"
		feedback.modulate = Color("d59c77")
	_feedback_time = 1.1


func _draw() -> void:
	draw_rect(TRACK.grow(3),Color("0c1b20"))
	draw_rect(TRACK,Color("28464c"))
	for zone in [[blue_half_width,BLUE],[green_half_width,GREEN]]:
		var half: float = zone[0]
		var colored := Rect2(TRACK.position + Vector2((zone_center - half) * TRACK.size.x,0),Vector2(half * 2 * TRACK.size.x,TRACK.size.y))
		draw_rect(colored,zone[1])
	var x := TRACK.position.x + cursor * TRACK.size.x
	draw_rect(Rect2(x - 5,TRACK.position.y - 9,10,TRACK.size.y + 18),Color("0c1b20"))
	draw_rect(Rect2(x - 2,TRACK.position.y - 6,4,TRACK.size.y + 12),CREAM)
	draw_rect(AIR_BAR.grow(3),Color("0c1b20"))
	draw_rect(AIR_BAR,Color("28464c"))
	draw_rect(Rect2(AIR_BAR.position,Vector2(AIR_BAR.size.x * air / 100.0,AIR_BAR.size.y)),GREEN if air > 30 else Color("c98564"))


func cancel() -> void:
	active = false
	key.set_pressed(false)
	hide()

