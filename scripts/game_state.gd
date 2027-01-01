extends Node
## Autoload singleton storing Trust, Echo Chimes, 50-level Story progress,
## persistent save data, and post-L50 Daily Challenge state for Shadekin.

signal trust_changed(new_trust: int)
signal progress_changed()
signal trial_expired()

const SAVE_PATH := "user://save_data.json"
const TOTAL_LEVELS := 50
const BATCH_SIZE := 5
const FREE_SLICE_MAX := 5
const TRIAL_DURATION_SEC := 600.0  # 10-minute trial on fresh Play Store download

var play_mode: String = "story"    # "story" | "daily"
var room_index: int = 0            # 0..49 (Level 1..50)
var block_index: int = 0           # Current block inside the active level
var cleared_levels: Dictionary = {}
var level_50_completed: bool = false
var trust: int = 55
var echo_count: int = 0
var muted: bool = false
var haptics_enabled: bool = true

# Trial & Full-Unlock state (persisted locally)
var full_game_unlocked: bool = false
var trial_elapsed_sec: float = 0.0
var trial_expired_emitted: bool = false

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

func get_batch_number(level_num: int) -> int:
	return int(floor(float(clampi(level_num, 1, TOTAL_LEVELS) - 1) / float(BATCH_SIZE))) + 1

func get_batch_label(batch_num: int) -> String:
	if batch_num <= 1:
		return "Free Slice"
	elif batch_num <= 6:
		return "Sanctum"
	elif batch_num <= 8:
		return "Triad"
	return "Apex & Cruciform"

func get_batch_range(batch_num: int) -> Vector2i:
	var clamped := clampi(batch_num, 1, 10)
	var start_lvl := (clamped - 1) * BATCH_SIZE + 1
	return Vector2i(start_lvl, mini(TOTAL_LEVELS, start_lvl + BATCH_SIZE - 1))

func get_gate_level_for_batch(batch_num: int) -> int:
	if batch_num <= 1:
		return 0
	return (batch_num - 1) * BATCH_SIZE

func is_batch_gate_level(level_num: int) -> bool:
	return level_num > 0 and level_num < TOTAL_LEVELS and (level_num % BATCH_SIZE == 0)

func get_trial_remaining_sec() -> float:
	if full_game_unlocked:
		return INF
	return maxf(0.0, TRIAL_DURATION_SEC - trial_elapsed_sec)

func is_trial_active() -> bool:
	return (not full_game_unlocked) and (trial_elapsed_sec < TRIAL_DURATION_SEC)

func is_trial_expired() -> bool:
	return (not full_game_unlocked) and (trial_elapsed_sec >= TRIAL_DURATION_SEC)

func get_trial_time_text() -> String:
	if full_game_unlocked:
		return "FULL"
	var rem := int(ceil(get_trial_remaining_sec()))
	var mins := int(floor(float(rem) / 60.0))
	var secs := rem % 60
	return "%02d:%02d" % [mins, secs]

func advance_trial_time(delta: float) -> void:
	if full_game_unlocked or delta <= 0.0:
		return
	var was_expired := is_trial_expired()
	trial_elapsed_sec = minf(TRIAL_DURATION_SEC, trial_elapsed_sec + delta)
	if not was_expired and is_trial_expired() and not trial_expired_emitted:
		trial_expired_emitted = true
		save_progress()
		progress_changed.emit()
		trial_expired.emit()

func unlock_full_game() -> void:
	if not full_game_unlocked:
		full_game_unlocked = true
		save_progress()
		progress_changed.emit()

func is_level_batch_unlocked(level_num: int) -> bool:
	if level_num <= FREE_SLICE_MAX:
		return true
	var batch_num := get_batch_number(level_num)
	var gate_lvl := get_gate_level_for_batch(batch_num)
	return is_level_cleared(gate_lvl)

func is_level_unlocked(level_num: int) -> bool:
	if level_num <= FREE_SLICE_MAX:
		return true
	if is_trial_expired():
		return false
	return is_level_batch_unlocked(level_num)

func get_highest_unlocked_level() -> int:
	var highest := FREE_SLICE_MAX
	for n in range(FREE_SLICE_MAX + 1, TOTAL_LEVELS + 1):
		if is_level_unlocked(n):
			highest = n
		else:
			break
	return highest

func get_lock_reason(level_num: int) -> String:
	if is_level_unlocked(level_num):
		return ""
	var gate_lvl := get_gate_level_for_batch(get_batch_number(level_num))
	if is_trial_expired():
		return "Full Unlock"
	return "Clear L%02d" % gate_lvl

func get_next_story_index() -> int:
	for n in range(1, TOTAL_LEVELS + 1):
		if not is_level_unlocked(n):
			return clampi(n - 2, 0, TOTAL_LEVELS - 1)
		if not is_level_cleared(n):
			return n - 1
	return TOTAL_LEVELS - 1

func is_level_50_completed() -> bool:
	return level_50_completed or is_level_cleared(TOTAL_LEVELS)

func mark_level_cleared(level_num: int) -> bool:
	var first_clear := not is_level_cleared(level_num)
	cleared_levels[str(level_num)] = true
	if level_num >= TOTAL_LEVELS:
		level_50_completed = true
	save_progress()
	progress_changed.emit()
	return first_clear and is_batch_gate_level(level_num)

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
		"full_game_unlocked": full_game_unlocked,
		"trial_elapsed_sec": trial_elapsed_sec,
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
	full_game_unlocked = bool(data.get("full_game_unlocked", false))
	trial_elapsed_sec = clampf(float(data.get("trial_elapsed_sec", 0.0)), 0.0, TRIAL_DURATION_SEC)
	trial_expired_emitted = is_trial_expired()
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
