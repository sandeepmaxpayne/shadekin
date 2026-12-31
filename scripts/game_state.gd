extends Node
## Autoload singleton storing Trust, Echo Chimes, level progression, and settings for Shadekin.

signal trust_changed(new_trust: int)
signal progress_changed(unlocked_level: int)

var room_index: int = 0       # 0..29 (Level 1..30)
var block_index: int = 0      # Current block inside the active level (0..block_count-1)
var unlocked_level: int = 30  # Allow players to jump straight into any of the 30 Sanctum levels
var cleared_levels: Dictionary = {}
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

func mark_level_cleared(level_num: int) -> void:
	cleared_levels[level_num] = true
	if level_num >= unlocked_level and unlocked_level < 30:
		unlocked_level = level_num + 1
	progress_changed.emit(unlocked_level)

func is_level_cleared(level_num: int) -> bool:
	return bool(cleared_levels.get(level_num, false))

func reset_run() -> void:
	room_index = 0
	block_index = 0
	trust = 55
	echo_count = 0
	trust_changed.emit(trust)

func vibrate_ms(duration_ms: int) -> void:
	if haptics_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(duration_ms)
