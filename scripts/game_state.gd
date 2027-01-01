extends Node
## Autoload singleton storing Trust, Echo Chimes, 50-level Story progress,
## persistent save data, and post-L50 Daily Challenge state for Shadekin.

signal trust_changed(new_trust: int)
signal progress_changed()

const SAVE_PATH := "user://save_data.json"
const TOTAL_LEVELS := 50

var play_mode: String = "story"    # "story" | "daily"
var room_index: int = 0            # 0..49 (Level 1..50)
var block_index: int = 0           # Current block inside the active level
var cleared_levels: Dictionary = {}
var level_50_completed: bool = false
var trust: int = 55
var echo_count: int = 0
var muted: bool = false
var haptics_enabled: bool = true

# Daily Challenge progression (unlocked strictly after Level 50 is completed)
var daily_streak: int = 0
var ember_shards: int = 0
var completed_daily_dates: Dictionary = {}
var active_daily: Dictionary = {}

func _ready() -> void:
	load_progress()

func shift_trust(delta: int) -> int:
	var updated := clampi(trust + delta, 0, 100)
	if updated != trust:
		trust = updated
		trust_changed.emit(trust)
	return trust

func is_level_cleared(level_num: int) -> bool:
	return bool(cleared_levels.get(str(level_num), false)) or bool(cleared_levels.get(level_num, false))

func get_cleared_count() -> int:
	var count := 0
	for n in range(1, TOTAL_LEVELS + 1):
		if is_level_cleared(n):
			count += 1
	return count

func get_next_story_index() -> int:
	for n in range(1, TOTAL_LEVELS + 1):
		if not is_level_cleared(n):
			return n - 1
	return TOTAL_LEVELS - 1

func is_level_50_completed() -> bool:
	return level_50_completed or is_level_cleared(TOTAL_LEVELS)

func mark_level_cleared(level_num: int) -> void:
	cleared_levels[str(level_num)] = true
	if level_num >= TOTAL_LEVELS:
		level_50_completed = true
	save_progress()
	progress_changed.emit()

func mark_daily_completed(date_str: String, shard_reward: int) -> bool:
	var first_today := not bool(completed_daily_dates.get(date_str, false))
	if first_today:
		completed_daily_dates[date_str] = true
		daily_streak += 1
		ember_shards += maxi(1, shard_reward)
		save_progress()
		progress_changed.emit()
	return first_today

func is_daily_completed(date_str: String) -> bool:
	return bool(completed_daily_dates.get(date_str, false))

func reset_run() -> void:
	play_mode = "story"
	room_index = 0
	block_index = 0
	trust = 55
	echo_count = 0
	trust_changed.emit(trust)

func reset_for_daily() -> void:
	play_mode = "daily"
	block_index = 0
	trust = 55
	echo_count = 0
	trust_changed.emit(trust)

func save_progress() -> void:
	var payload := {
		"cleared_levels": cleared_levels,
		"level_50_completed": level_50_completed,
		"daily_streak": daily_streak,
		"ember_shards": ember_shards,
		"completed_daily_dates": completed_daily_dates,
		"muted": muted,
		"haptics_enabled": haptics_enabled,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload))
		f.close()

func load_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	var data: Dictionary = parsed
	var cl: Variant = data.get("cleared_levels", {})
	if cl is Dictionary:
		cleared_levels = cl
	level_50_completed = bool(data.get("level_50_completed", false)) or is_level_cleared(TOTAL_LEVELS)
	daily_streak = int(data.get("daily_streak", 0))
	ember_shards = int(data.get("ember_shards", 0))
	var cd: Variant = data.get("completed_daily_dates", {})
	if cd is Dictionary:
		completed_daily_dates = cd
	muted = bool(data.get("muted", false))
	haptics_enabled = bool(data.get("haptics_enabled", true))

func vibrate_ms(duration_ms: int) -> void:
	if haptics_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(duration_ms)
