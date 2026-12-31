extends Node
## Autoload singleton storing Trust, Echo Chimes, and settings for Shadow Soul.

signal trust_changed(new_trust: int)

var room_index: int = 0
var trust: int = 55
var echo_count: int = 0
var muted: bool = false
var haptics_enabled: bool = true

func shift_trust(delta: int) -> int:
	var updated := clampi(trust + delta, 0, 100)
	if updated != trust:
		trust = updated
		trust_changed.emit(trust)
	return trust

func reset_run() -> void:
	room_index = 0
	trust = 55
	echo_count = 0
	trust_changed.emit(trust)

func vibrate_ms(duration_ms: int) -> void:
	if haptics_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(duration_ms)
