extends RefCounted

const MAX_PRESSURE := 100.0
const PRESSURE_PER_TAP := 5.0
const DECAY_DELAY := 0.04
const DECAY_PER_SECOND := 32.0

var value := 0.0
var idle_seconds := 0.0
var key_held := false
var pressure_per_tap: float
var decay_per_second: float
var decay_delay: float


func _init(gain := PRESSURE_PER_TAP, loss := DECAY_PER_SECOND, grace := DECAY_DELAY) -> void:
	pressure_per_tap = gain
	decay_per_second = loss
	decay_delay = grace


func read_key(event: InputEventKey) -> bool:
	if not event.pressed:
		key_held = false
		return false
	if event.echo or key_held:
		return false
	key_held = true
	return true


func tap(limit := MAX_PRESSURE) -> void:
	idle_seconds = 0.0
	value = minf(limit, value + pressure_per_tap)


func reset() -> void:
	value = 0.0
	idle_seconds = 0.0
	key_held = false


func advance(delta: float) -> void:
	var previous_idle := idle_seconds
	idle_seconds += delta
	var decay_seconds := maxf(0.0, idle_seconds - decay_delay) - maxf(0.0, previous_idle - decay_delay)
	value = maxf(0.0, value - decay_per_second * decay_seconds)
