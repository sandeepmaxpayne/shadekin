# res://scripts/courtyard_hud.gd
# Minimal glassmorphic HUD + Home Screen for Shadekin — 50-Level Shifting Sanctum.
# Daily Challenge button sits right beside Story Mode and is ONLY shown once Level 50 is completed.
extends CanvasLayer
class_name CourtyardHud

signal story_pressed()
signal daily_pressed()
signal home_pressed()
signal next_pressed()
signal replay_pressed()
signal reset_pressed()
signal level_selected(level_idx: int)
signal audio_toggled()
signal lamp_slider_changed(x_val: float)
signal cam_orbit_pressed(dir: int)
signal cam_center_pressed()
signal hint_pressed()

const COL_PANEL := Color(0.063, 0.086, 0.149, 0.84)
const COL_PANEL_2 := Color(0.110, 0.149, 0.247, 0.94)
const COL_LINE := Color(0.839, 0.776, 0.667, 0.28)
const COL_AMBER := Color(0.961, 0.722, 0.337)
const COL_CREAM := Color(0.957, 0.925, 0.878)
const COL_MUTED := Color(0.714, 0.753, 0.831)
const COL_TEAL := Color(0.180, 0.769, 0.714)
const COL_INDIGO := Color(0.655, 0.706, 1.0)
const COL_VIOLET := Color(0.655, 0.545, 0.980)
const COL_GREEN := Color(0.416, 0.827, 0.584)
const COL_ROSE := Color(0.910, 0.420, 0.510)

var _top_bar: HBoxContainer
var _bot_vbox: VBoxContainer
var _kicker_lbl: Label
var _shift_badge: Label
var _block_dots: Label
var _title_lbl: Label
var _goal_lbl: Label
var _trust_bar: ProgressBar
var _trust_val: Label
var _trial_pill: PanelContainer
var _trial_lbl: Label
var _audio_btn: Button
var _hint_btn: Button
var _whisper_panel: PanelContainer
var _whisper_speaker: Label
var _whisper_text: Label
var _whisper_timer: float = 0.0
var _lamp_slider: HSlider
var _hint_marker: ColorRect
var _hint_target_x: float = 0.0
var _hint_show_marker: bool = false
var _hint_pulse_t: float = 0.0

var _hint_panel: PanelContainer
var _hint_title_lbl: Label
var _hint_body_lbl: Label

var _trial_overlay: ColorRect
var _trial_body_lbl: Label

var _splash_overlay: ColorRect
var _home_overlay: ColorRect
var _home_story_btn: Button
var _home_daily_btn: Button
var _home_progress_lbl: Label
var _home_daily_info: PanelContainer
var _home_daily_lbl: Label

var _end_overlay: ColorRect
var _end_kicker: Label
var _end_title: Label
var _end_body: Label
var _end_next_btn: Button
var _end_daily_btn: Button

var _levels_overlay: ColorRect
var _levels_batch_lbl: Label
var _levels_grid: GridContainer
var _level_buttons: Array[Button] = []
var _world_filter_btns: Array[Button] = []
var _selected_world: int = 0   # 0 = All 50
var _all_levels: Array[Dictionary] = []
var _daily_preview: Dictionary = {}

func _ready() -> void:
	layer = 10
	_build_ui()

func _box(bg: Color, bd: Color, r: int = 14, bw: int = 1, ph: int = 14, pv: int = 9) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bd
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(r)
	sb.content_margin_left = ph
	sb.content_margin_right = ph
	sb.content_margin_top = pv
	sb.content_margin_bottom = pv
	return sb

func _style_btn(b: Button, variant: String = "default") -> void:
	var bg := COL_PANEL
	var fg := COL_CREAM
	var bd := COL_LINE
	if variant == "primary":
		bg = COL_AMBER
		fg = Color(0.10, 0.07, 0.02)
		bd = Color(1.0, 0.94, 0.82, 0.88)
	elif variant == "daily":
		bg = Color(0.11, 0.42, 0.44, 0.96)
		fg = Color(0.92, 1.0, 0.98)
		bd = COL_TEAL
	elif variant == "active":
		bg = Color(0.28, 0.21, 0.09, 0.96)
		fg = COL_AMBER
		bd = COL_AMBER
	b.add_theme_stylebox_override("normal", _box(bg, bd, 12, 1, 12, 7))
	b.add_theme_stylebox_override("hover", _box(bg.lightened(0.09), COL_AMBER if variant != "daily" else COL_CREAM, 12, 1, 12, 7))
	b.add_theme_stylebox_override("pressed", _box(bg.darkened(0.10), COL_AMBER, 12, 1, 12, 7))
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_font_size_override("font_size", 12)
	b.custom_minimum_size = Vector2(0, 36)

func populate_levels(levels: Array[Dictionary], daily_preview: Dictionary = {}) -> void:
	_all_levels = levels
	_daily_preview = daily_preview
	_rebuild_levels_grid()
	refresh_home_screen()

func _rebuild_levels_grid() -> void:
	if _levels_grid == null:
		return
	for c in _levels_grid.get_children():
		c.queue_free()
	_level_buttons.clear()
	if _levels_batch_lbl != null:
		var hi_lvl := GameState.get_highest_unlocked_level()
		var hi_batch := GameState.get_batch_number(hi_lvl)
		if GameState.full_game_unlocked:
			_levels_batch_lbl.text = "Batch 1–%d Open (L01–L%02d)  ·  Clear every 5th level (L05, L10…L45) to unlock next 5  ·  L50 unlocks Daily" % [hi_batch, hi_lvl]
		elif GameState.is_trial_expired():
			_levels_batch_lbl.text = "Trial Ended — Free Slice Open (L01–L05)  ·  Full Unlock opens L06–L50 (Batches 2–10)"
		else:
			_levels_batch_lbl.text = "Trial: %s left  ·  Open: L01–L%02d (B1–B%d)  ·  Clear L05, L10…L45 to unlock next 5 levels" % [GameState.get_trial_time_text(), hi_lvl, hi_batch]
	for i in range(_all_levels.size()):
		var lvl: Dictionary = _all_levels[i]
		if _selected_world > 0 and int(lvl["world"]) != _selected_world:
			continue
		var lvl_num := int(lvl["level"])
		var batch_num := GameState.get_batch_number(lvl_num)
		var unlocked := GameState.is_level_unlocked(lvl_num)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(162, 56)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var bc := int(lvl["block_count"])
		var cleared := GameState.is_level_cleared(lvl_num)
		var is_cur := GameState.play_mode == "story" and i == GameState.room_index and unlocked
		var col: Color
		var bg: Color
		if unlocked:
			var mark := " ✓" if cleared else ""
			btn.text = "%s · B%d%s\n%s (%dB)" % [str(lvl["code"]), batch_num, mark, str(lvl["title"]), bc]
			col = COL_AMBER if is_cur else (COL_GREEN if cleared else (COL_ROSE if int(lvl["world"]) >= 7 else (COL_VIOLET if int(lvl["shifting_blocks"]) > 0 else COL_LINE)))
			bg = Color(0.24, 0.19, 0.10, 0.95) if is_cur else COL_PANEL_2
			btn.add_theme_color_override("font_color", COL_CREAM)
			var idx := i
			btn.pressed.connect(func():
				_levels_overlay.visible = false
				hide_home_screen()
				level_selected.emit(idx)
			)
		else:
			var reason := GameState.get_lock_reason(lvl_num)
			btn.text = "Locked · %s (B%d)\n%s" % [str(lvl["code"]), batch_num, reason]
			btn.disabled = true
			col = Color(0.32, 0.35, 0.44, 0.55)
			bg = Color(0.06, 0.08, 0.13, 0.72)
			btn.add_theme_color_override("font_disabled_color", Color(0.56, 0.60, 0.70, 0.85))
		btn.add_theme_stylebox_override("normal", _box(bg, col, 11, 2 if is_cur else 1, 10, 6))
		btn.add_theme_stylebox_override("disabled", _box(bg, col, 11, 1, 10, 6))
		btn.add_theme_stylebox_override("hover", _box(COL_PANEL_2.lightened(0.12), COL_AMBER, 11, 1, 10, 6))
		btn.add_theme_stylebox_override("pressed", _box(COL_AMBER.darkened(0.55), COL_AMBER, 11, 1, 10, 6))
		btn.add_theme_font_size_override("font_size", 11)
		_levels_grid.add_child(btn)
		_level_buttons.append(btn)

func refresh_level_badges() -> void:
	_rebuild_levels_grid()
	refresh_home_screen()

func refresh_home_screen() -> void:
	if _home_overlay == null:
		return
	var cleared := GameState.get_cleared_count()
	var total := maxi(50, _all_levels.size())
	var l50_done := GameState.is_level_50_completed()
	var next_lvl := GameState.get_next_story_index() + 1

	if cleared >= total:
		_home_story_btn.text = "Story Mode (50/50 ★)"
	elif cleared > 0:
		_home_story_btn.text = "Story Mode (Continue L%02d)" % next_lvl
	else:
		_home_story_btn.text = "Story Mode"

	# STRICT REQUIREMENT: Daily Challenge ONLY appears beside Story Mode after Level 50 is completed!
	_home_daily_btn.visible = l50_done
	_home_daily_info.visible = l50_done

	if l50_done:
		var seed_txt := str(_daily_preview.get("code", "DAILY"))
		var mod_txt := str(_daily_preview.get("daily_modifier_label", "Daily Trial"))
		var done_today := GameState.is_daily_completed(str(_daily_preview.get("daily_date", "")))
		_home_daily_btn.text = "Daily Challenge ✓" if done_today else "Daily Challenge"
		_home_daily_lbl.text = "%s · %s  |  Streak: %d  ·  Ember Shards: %d" % [
			seed_txt, mod_txt, GameState.daily_streak, GameState.ember_shards
		]
		_home_progress_lbl.text = "Story Mode Complete (%d/%d) — Daily Challenge Unlocked!" % [cleared, total]
	elif GameState.is_trial_expired():
		_home_progress_lbl.text = "10-Min Trial Ended  ·  Free Slice (L01–L05) Open  ·  Cleared: %d/%d" % [cleared, total]
	elif GameState.full_game_unlocked:
		var hi_lvl := GameState.get_highest_unlocked_level()
		_home_progress_lbl.text = "Progress: %d/%d  ·  Unlocked: L01–L%02d  ·  Clear every 5th level for next batch" % [cleared, total, hi_lvl]
	else:
		var hi_lvl := GameState.get_highest_unlocked_level()
		_home_progress_lbl.text = "Free Trial: %s left  ·  Open: L01–L%02d  ·  Clear L05, L10…L45 for next 5 levels" % [GameState.get_trial_time_text(), hi_lvl]
	update_trial_badge()

func show_home_screen() -> void:
	refresh_home_screen()
	_home_overlay.visible = true
	_top_bar.visible = false
	_bot_vbox.visible = false

func hide_home_screen() -> void:
	_home_overlay.visible = false
	_top_bar.visible = true
	_bot_vbox.visible = true

func _build_ui() -> void:
	# === TOP HUD (shown during gameplay) ===
	_top_bar = HBoxContainer.new()
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_left = 12
	_top_bar.offset_right = -12
	_top_bar.offset_top = 10
	_top_bar.add_theme_constant_override("separation", 8)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.visible = false
	add_child(_top_bar)

	var room_pill := PanelContainer.new()
	room_pill.add_theme_stylebox_override("panel", _box(COL_PANEL, COL_LINE, 14, 1, 12, 7))
	_top_bar.add_child(room_pill)

	var r_col := VBoxContainer.new()
	r_col.add_theme_constant_override("separation", 2)
	room_pill.add_child(r_col)

	var kicker_row := HBoxContainer.new()
	kicker_row.add_theme_constant_override("separation", 7)
	r_col.add_child(kicker_row)

	_kicker_lbl = Label.new()
	_kicker_lbl.text = "WORLD 1 · L01 OF 50"
	_kicker_lbl.add_theme_color_override("font_color", COL_AMBER)
	_kicker_lbl.add_theme_font_size_override("font_size", 10)
	kicker_row.add_child(_kicker_lbl)

	_block_dots = Label.new()
	_block_dots.text = "●"
	_block_dots.add_theme_color_override("font_color", COL_TEAL)
	_block_dots.add_theme_font_size_override("font_size", 11)
	kicker_row.add_child(_block_dots)

	_shift_badge = Label.new()
	_shift_badge.text = "ANCHORED"
	_shift_badge.add_theme_color_override("font_color", COL_VIOLET)
	_shift_badge.add_theme_font_size_override("font_size", 10)
	kicker_row.add_child(_shift_badge)

	_title_lbl = Label.new()
	_title_lbl.text = "The Warm Seam"
	_title_lbl.add_theme_color_override("font_color", COL_CREAM)
	_title_lbl.add_theme_font_size_override("font_size", 14)
	r_col.add_child(_title_lbl)

	_goal_lbl = Label.new()
	_goal_lbl.text = "Step on the floor plate & swing the lantern."
	_goal_lbl.add_theme_color_override("font_color", COL_MUTED)
	_goal_lbl.add_theme_font_size_override("font_size", 11)
	r_col.add_child(_goal_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(spacer)

	var right_row := HBoxContainer.new()
	right_row.add_theme_constant_override("separation", 6)
	_top_bar.add_child(right_row)

	var trust_pill := PanelContainer.new()
	trust_pill.add_theme_stylebox_override("panel", _box(COL_PANEL, COL_LINE, 14, 1, 11, 7))
	right_row.add_child(trust_pill)

	var t_row := HBoxContainer.new()
	t_row.add_theme_constant_override("separation", 7)
	t_row.alignment = BoxContainer.ALIGNMENT_CENTER
	trust_pill.add_child(t_row)

	var t_lbl := Label.new()
	t_lbl.text = "TRUST"
	t_lbl.add_theme_color_override("font_color", COL_MUTED)
	t_lbl.add_theme_font_size_override("font_size", 10)
	t_row.add_child(t_lbl)

	_trust_bar = ProgressBar.new()
	_trust_bar.min_value = 0
	_trust_bar.max_value = 100
	_trust_bar.value = 55
	_trust_bar.show_percentage = false
	_trust_bar.custom_minimum_size = Vector2(70, 9)
	_trust_bar.add_theme_stylebox_override("background", _box(Color(1, 1, 1, 0.12), Color(0, 0, 0, 0), 5, 0, 0, 0))
	_trust_bar.add_theme_stylebox_override("fill", _box(COL_AMBER, Color(0, 0, 0, 0), 5, 0, 0, 0))
	t_row.add_child(_trust_bar)

	_trust_val = Label.new()
	_trust_val.text = "55"
	_trust_val.add_theme_color_override("font_color", COL_AMBER)
	_trust_val.add_theme_font_size_override("font_size", 12)
	t_row.add_child(_trust_val)

	_trial_pill = PanelContainer.new()
	_trial_pill.add_theme_stylebox_override("panel", _box(COL_PANEL, Color(0.18, 0.77, 0.71, 0.55), 14, 1, 10, 7))
	right_row.add_child(_trial_pill)

	_trial_lbl = Label.new()
	_trial_lbl.text = "TRIAL 10:00"
	_trial_lbl.add_theme_color_override("font_color", COL_TEAL)
	_trial_lbl.add_theme_font_size_override("font_size", 10)
	_trial_pill.add_child(_trial_lbl)

	_hint_btn = Button.new()
	_hint_btn.text = "? Hint"
	_style_btn(_hint_btn, "daily")
	_hint_btn.visible = false
	_hint_btn.pressed.connect(func(): hint_pressed.emit())
	right_row.add_child(_hint_btn)

	var home_btn := Button.new()
	home_btn.text = "Home"
	_style_btn(home_btn)
	home_btn.pressed.connect(func():
		show_home_screen()
		home_pressed.emit()
	)
	right_row.add_child(home_btn)

	var levels_btn := Button.new()
	levels_btn.text = "50 Levels"
	_style_btn(levels_btn)
	levels_btn.pressed.connect(func():
		refresh_level_badges()
		_levels_overlay.visible = true
	)
	right_row.add_child(levels_btn)

	_audio_btn = Button.new()
	_audio_btn.text = "♪ Off"
	_style_btn(_audio_btn)
	_audio_btn.pressed.connect(func(): audio_toggled.emit())
	right_row.add_child(_audio_btn)

	var reset_btn := Button.new()
	reset_btn.text = "↺"
	_style_btn(reset_btn)
	reset_btn.pressed.connect(func(): reset_pressed.emit())
	right_row.add_child(reset_btn)

	# === BOTTOM WHISPER & CONTROLS (shown during gameplay) ===
	_bot_vbox = VBoxContainer.new()
	_bot_vbox.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bot_vbox.offset_left = 14
	_bot_vbox.offset_right = -14
	_bot_vbox.offset_bottom = -10
	_bot_vbox.offset_top = -110
	_bot_vbox.alignment = BoxContainer.ALIGNMENT_END
	_bot_vbox.add_theme_constant_override("separation", 7)
	_bot_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bot_vbox.visible = false
	add_child(_bot_vbox)

	var w_center := CenterContainer.new()
	w_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bot_vbox.add_child(w_center)

	_whisper_panel = PanelContainer.new()
	_whisper_panel.add_theme_stylebox_override("panel", _box(Color(0.055, 0.071, 0.125, 0.88), Color(0.96, 0.72, 0.34, 0.42), 20, 1, 16, 6))
	_whisper_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_center.add_child(_whisper_panel)

	var w_row := HBoxContainer.new()
	w_row.add_theme_constant_override("separation", 8)
	_whisper_panel.add_child(w_row)

	_whisper_speaker = Label.new()
	_whisper_speaker.text = "UMBRA"
	_whisper_speaker.add_theme_color_override("font_color", COL_INDIGO)
	_whisper_speaker.add_theme_font_size_override("font_size", 11)
	w_row.add_child(_whisper_speaker)

	_whisper_text = Label.new()
	_whisper_text.text = "...Cold. Don't yank too fast."
	_whisper_text.add_theme_color_override("font_color", COL_CREAM)
	_whisper_text.add_theme_font_size_override("font_size", 12)
	w_row.add_child(_whisper_text)

	var c_center := CenterContainer.new()
	c_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bot_vbox.add_child(c_center)

	var ctrl_panel := PanelContainer.new()
	ctrl_panel.custom_minimum_size = Vector2(620, 0)
	ctrl_panel.add_theme_stylebox_override("panel", _box(COL_PANEL, COL_LINE, 16, 1, 14, 7))
	c_center.add_child(ctrl_panel)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 10)
	ctrl_panel.add_child(ctrl_row)

	var l_lbl := Label.new()
	l_lbl.text = "LANTERN"
	l_lbl.add_theme_color_override("font_color", COL_AMBER)
	l_lbl.add_theme_font_size_override("font_size", 11)
	ctrl_row.add_child(l_lbl)

	_lamp_slider = HSlider.new()
	_lamp_slider.min_value = -3.6
	_lamp_slider.max_value = 3.6
	_lamp_slider.step = 0.02
	_lamp_slider.value = -0.9
	_lamp_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lamp_slider.custom_minimum_size = Vector2(180, 26)
	_lamp_slider.value_changed.connect(func(v: float): lamp_slider_changed.emit(v))
	ctrl_row.add_child(_lamp_slider)

	_hint_marker = ColorRect.new()
	_hint_marker.color = Color(0.28, 0.96, 0.88, 0.95)
	_hint_marker.size = Vector2(6, 22)
	_hint_marker.position = Vector2(0, 2)
	_hint_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_marker.visible = false
	_lamp_slider.add_child(_hint_marker)

	for item in [["⟲ 3D", -1], ["Center", 0], ["3D ⟳", 1]]:
		var b := Button.new()
		b.text = str(item[0])
		_style_btn(b)
		b.custom_minimum_size = Vector2(0, 32)
		var dir := int(item[1])
		if dir == 0:
			b.pressed.connect(func(): cam_center_pressed.emit())
		else:
			b.pressed.connect(func(): cam_orbit_pressed.emit(dir))
		ctrl_row.add_child(b)

	# === HOME SCREEN OVERLAY ===
	_home_overlay = ColorRect.new()
	_home_overlay.color = Color(0.042, 0.056, 0.105, 0.54)
	_home_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_home_overlay)

	var hc := CenterContainer.new()
	hc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_home_overlay.add_child(hc)

	var hcard := PanelContainer.new()
	hcard.custom_minimum_size = Vector2(580, 0)
	hcard.add_theme_stylebox_override("panel", _box(Color(0.075, 0.100, 0.168, 0.94), Color(0.96, 0.72, 0.34, 0.48), 24, 1, 34, 28))
	hc.add_child(hcard)

	var hcol := VBoxContainer.new()
	hcol.add_theme_constant_override("separation", 12)
	hcol.alignment = BoxContainer.ALIGNMENT_CENTER
	hcard.add_child(hcol)

	var heye := Label.new()
	heye.text = "50 LEVELS · 8 WORLDS · THE SHIFTING SANCTUM"
	heye.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heye.add_theme_color_override("font_color", COL_AMBER)
	heye.add_theme_font_size_override("font_size", 10)
	hcol.add_child(heye)

	var htitle := Label.new()
	htitle.text = "Shadekin"
	htitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	htitle.add_theme_color_override("font_color", COL_CREAM)
	htitle.add_theme_font_size_override("font_size", 42)
	hcol.add_child(htitle)

	var hdesc := Label.new()
	hdesc.text = "Walk Kira and her living shadow Umbra through 50 shifting, multi-storey stone chambers suspended above a moonlit pagoda abyss."
	hdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hdesc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdesc.add_theme_color_override("font_color", COL_MUTED)
	hdesc.add_theme_font_size_override("font_size", 13)
	hcol.add_child(hdesc)

	# Side-by-side Story Mode & Daily Challenge (Daily Challenge hidden until Level 50 cleared!)
	var mode_row := HBoxContainer.new()
	mode_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mode_row.add_theme_constant_override("separation", 14)
	hcol.add_child(mode_row)

	_home_story_btn = Button.new()
	_home_story_btn.text = "Story Mode"
	_style_btn(_home_story_btn, "primary")
	_home_story_btn.add_theme_font_size_override("font_size", 14)
	_home_story_btn.custom_minimum_size = Vector2(220, 48)
	_home_story_btn.pressed.connect(func():
		hide_home_screen()
		story_pressed.emit()
	)
	mode_row.add_child(_home_story_btn)

	_home_daily_btn = Button.new()
	_home_daily_btn.text = "Daily Challenge"
	_style_btn(_home_daily_btn, "daily")
	_home_daily_btn.add_theme_font_size_override("font_size", 14)
	_home_daily_btn.custom_minimum_size = Vector2(210, 48)
	_home_daily_btn.visible = false # Only shown after Level 50 completion!
	_home_daily_btn.pressed.connect(func():
		hide_home_screen()
		daily_pressed.emit()
	)
	mode_row.add_child(_home_daily_btn)

	_home_daily_info = PanelContainer.new()
	_home_daily_info.add_theme_stylebox_override("panel", _box(Color(0.08, 0.22, 0.24, 0.72), Color(0.18, 0.77, 0.71, 0.45), 12, 1, 14, 7))
	_home_daily_info.visible = false
	hcol.add_child(_home_daily_info)

	_home_daily_lbl = Label.new()
	_home_daily_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_home_daily_lbl.add_theme_color_override("font_color", Color(0.75, 0.98, 0.95))
	_home_daily_lbl.add_theme_font_size_override("font_size", 11)
	_home_daily_info.add_child(_home_daily_lbl)

	var hsub_row := HBoxContainer.new()
	hsub_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hsub_row.add_theme_constant_override("separation", 10)
	hcol.add_child(hsub_row)

	var hlevels_btn := Button.new()
	hlevels_btn.text = "Browse 50 Levels"
	_style_btn(hlevels_btn)
	hlevels_btn.pressed.connect(func():
		refresh_level_badges()
		_levels_overlay.visible = true
	)
	hsub_row.add_child(hlevels_btn)

	_home_progress_lbl = Label.new()
	_home_progress_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_home_progress_lbl.add_theme_color_override("font_color", COL_MUTED)
	_home_progress_lbl.add_theme_font_size_override("font_size", 11)
	hcol.add_child(_home_progress_lbl)

	# === END / NEXT LEVEL OVERLAY ===
	_end_overlay = ColorRect.new()
	_end_overlay.color = Color(0.047, 0.063, 0.110, 0.65)
	_end_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_overlay.visible = false
	add_child(_end_overlay)

	var ec := CenterContainer.new()
	ec.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_overlay.add_child(ec)

	var ecard := PanelContainer.new()
	ecard.custom_minimum_size = Vector2(490, 0)
	ecard.add_theme_stylebox_override("panel", _box(Color(0.086, 0.114, 0.184, 0.96), Color(0.96, 0.72, 0.34, 0.45), 22, 1, 28, 24))
	ec.add_child(ecard)

	var ecol := VBoxContainer.new()
	ecol.add_theme_constant_override("separation", 10)
	ecard.add_child(ecol)

	_end_kicker = Label.new()
	_end_kicker.text = "DAWN DOOR UNSEALED"
	_end_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_kicker.add_theme_color_override("font_color", COL_AMBER)
	_end_kicker.add_theme_font_size_override("font_size", 10)
	ecol.add_child(_end_kicker)

	_end_title = Label.new()
	_end_title.text = "Level Cleared"
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_color_override("font_color", COL_CREAM)
	_end_title.add_theme_font_size_override("font_size", 26)
	ecol.add_child(_end_title)

	_end_body = Label.new()
	_end_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_body.add_theme_color_override("font_color", COL_MUTED)
	_end_body.add_theme_font_size_override("font_size", 13)
	ecol.add_child(_end_body)

	var ebtns := HBoxContainer.new()
	ebtns.alignment = BoxContainer.ALIGNMENT_CENTER
	ebtns.add_theme_constant_override("separation", 8)
	ecol.add_child(ebtns)

	_end_next_btn = Button.new()
	_end_next_btn.text = "Next Level →"
	_style_btn(_end_next_btn, "primary")
	_end_next_btn.pressed.connect(func():
		_end_overlay.visible = false
		next_pressed.emit()
	)
	ebtns.add_child(_end_next_btn)

	_end_daily_btn = Button.new()
	_end_daily_btn.text = "Daily Challenge"
	_style_btn(_end_daily_btn, "daily")
	_end_daily_btn.visible = false
	_end_daily_btn.pressed.connect(func():
		_end_overlay.visible = false
		hide_home_screen()
		daily_pressed.emit()
	)
	ebtns.add_child(_end_daily_btn)

	var rep_btn := Button.new()
	rep_btn.text = "Replay"
	_style_btn(rep_btn)
	rep_btn.pressed.connect(func():
		_end_overlay.visible = false
		replay_pressed.emit()
	)
	ebtns.add_child(rep_btn)

	var ehome_btn := Button.new()
	ehome_btn.text = "Home"
	_style_btn(ehome_btn)
	ehome_btn.pressed.connect(func():
		_end_overlay.visible = false
		show_home_screen()
		home_pressed.emit()
	)
	ebtns.add_child(ehome_btn)

	# === 50-LEVEL SELECTOR MODAL ===
	_levels_overlay = ColorRect.new()
	_levels_overlay.color = Color(0.035, 0.050, 0.095, 0.84)
	_levels_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_levels_overlay.visible = false
	add_child(_levels_overlay)

	var lc := CenterContainer.new()
	lc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_levels_overlay.add_child(lc)

	var lcard := PanelContainer.new()
	lcard.custom_minimum_size = Vector2(900, 445)
	lcard.add_theme_stylebox_override("panel", _box(Color(0.075, 0.102, 0.172, 0.98), Color(0.96, 0.72, 0.34, 0.42), 20, 1, 20, 16))
	lc.add_child(lcard)

	var lcol := VBoxContainer.new()
	lcol.add_theme_constant_override("separation", 8)
	lcard.add_child(lcol)

	var lhead := HBoxContainer.new()
	lcol.add_child(lhead)

	var ltitle := Label.new()
	ltitle.text = "THE SHIFTING SANCTUM — 50 LEVELS (8 WORLDS)"
	ltitle.add_theme_color_override("font_color", COL_AMBER)
	ltitle.add_theme_font_size_override("font_size", 14)
	ltitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lhead.add_child(ltitle)

	var lclose := Button.new()
	lclose.text = "Close ✕"
	_style_btn(lclose)
	lclose.pressed.connect(func(): _levels_overlay.visible = false)
	lhead.add_child(lclose)

	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 5)
	lcol.add_child(filter_row)
	for w in range(9):
		var wb := Button.new()
		wb.text = "All 50" if w == 0 else "W%d" % w
		_style_btn(wb, "active" if w == 0 else "default")
		wb.custom_minimum_size = Vector2(56, 30)
		var wn := w
		wb.pressed.connect(func():
			_selected_world = wn
			for k in range(_world_filter_btns.size()):
				_style_btn(_world_filter_btns[k], "active" if k == wn else "default")
				_world_filter_btns[k].custom_minimum_size = Vector2(56, 30)
			_rebuild_levels_grid()
		)
		filter_row.add_child(wb)
		_world_filter_btns.append(wb)

	_levels_batch_lbl = Label.new()
	_levels_batch_lbl.text = "Batch 1 Free Slice (L01–L05)  ·  Clear L05, L10…L45 to unlock next 5 levels"
	_levels_batch_lbl.add_theme_color_override("font_color", COL_TEAL)
	_levels_batch_lbl.add_theme_font_size_override("font_size", 11)
	lcol.add_child(_levels_batch_lbl)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(856, 306)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lcol.add_child(scroll)

	_levels_grid = GridContainer.new()
	_levels_grid.columns = 5
	_levels_grid.add_theme_constant_override("h_separation", 8)
	_levels_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_levels_grid)

	_build_hint_panel()
	_build_trial_modal()
	_build_splash_screen()

func _build_trial_modal() -> void:
	_trial_overlay = ColorRect.new()
	_trial_overlay.color = Color(0.035, 0.048, 0.092, 0.78)
	_trial_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_trial_overlay.visible = false
	add_child(_trial_overlay)

	var tc := CenterContainer.new()
	tc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_trial_overlay.add_child(tc)

	var tcard := PanelContainer.new()
	tcard.custom_minimum_size = Vector2(520, 0)
	tcard.add_theme_stylebox_override("panel", _box(Color(0.082, 0.106, 0.176, 0.98), Color(0.96, 0.72, 0.34, 0.56), 22, 1, 30, 26))
	tc.add_child(tcard)

	var tcol := VBoxContainer.new()
	tcol.add_theme_constant_override("separation", 12)
	tcard.add_child(tcol)

	var teye := Label.new()
	teye.text = "PLAY STORE 10-MINUTE TRIAL ENDED"
	teye.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	teye.add_theme_color_override("font_color", COL_AMBER)
	teye.add_theme_font_size_override("font_size", 10)
	tcol.add_child(teye)

	var ttitle := Label.new()
	ttitle.text = "Free Slice Complete"
	ttitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttitle.add_theme_color_override("font_color", COL_CREAM)
	ttitle.add_theme_font_size_override("font_size", 26)
	tcol.add_child(ttitle)

	_trial_body_lbl = Label.new()
	_trial_body_lbl.text = "Your 10-minute trial of Shadekin has ended.\n\nBatch 1 (L01–L05 Free Slice) remains open to replay anytime.\nFull Unlock opens Batches 2–10 (L06–L50): Sanctum, Triad, Apex & Cruciform, plus Daily Challenge after clearing L50."
	_trial_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_trial_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_trial_body_lbl.add_theme_color_override("font_color", COL_MUTED)
	_trial_body_lbl.add_theme_font_size_override("font_size", 13)
	tcol.add_child(_trial_body_lbl)

	var tbtns := HBoxContainer.new()
	tbtns.alignment = BoxContainer.ALIGNMENT_CENTER
	tbtns.add_theme_constant_override("separation", 10)
	tcol.add_child(tbtns)

	var free_btn := Button.new()
	free_btn.text = "Replay Free Slice (L01–L05)"
	_style_btn(free_btn, "primary")
	free_btn.pressed.connect(func():
		hide_trial_modal()
		hide_home_screen()
		level_selected.emit(0)
	)
	tbtns.add_child(free_btn)

	var thome_btn := Button.new()
	thome_btn.text = "Home"
	_style_btn(thome_btn)
	thome_btn.pressed.connect(func():
		hide_trial_modal()
		show_home_screen()
		home_pressed.emit()
	)
	tbtns.add_child(thome_btn)

func _build_hint_panel() -> void:
	_hint_panel = PanelContainer.new()
	_hint_panel.anchor_left = 1.0
	_hint_panel.anchor_right = 1.0
	_hint_panel.anchor_top = 0.0
	_hint_panel.anchor_bottom = 0.0
	_hint_panel.offset_left = -388
	_hint_panel.offset_right = -14
	_hint_panel.offset_top = 74
	_hint_panel.offset_bottom = 320
	_hint_panel.grow_vertical = Control.GROW_DIRECTION_END
	_hint_panel.add_theme_stylebox_override("panel", _box(Color(0.060, 0.088, 0.156, 0.94), Color(0.24, 0.86, 0.80, 0.72), 16, 1, 16, 12))
	_hint_panel.visible = false
	add_child(_hint_panel)

	var hcol := VBoxContainer.new()
	hcol.add_theme_constant_override("separation", 8)
	_hint_panel.add_child(hcol)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	hcol.add_child(head)

	_hint_title_lbl = Label.new()
	_hint_title_lbl.text = "Gate Guide"
	_hint_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_title_lbl.add_theme_color_override("font_color", COL_TEAL)
	_hint_title_lbl.add_theme_font_size_override("font_size", 13)
	head.add_child(_hint_title_lbl)

	var close_btn := Button.new()
	close_btn.text = "Got it"
	_style_btn(close_btn)
	close_btn.custom_minimum_size = Vector2(68, 28)
	close_btn.pressed.connect(func(): hide_hint_panel())
	head.add_child(close_btn)

	_hint_body_lbl = Label.new()
	_hint_body_lbl.text = ""
	_hint_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_body_lbl.add_theme_color_override("font_color", COL_CREAM)
	_hint_body_lbl.add_theme_font_size_override("font_size", 12)
	hcol.add_child(_hint_body_lbl)

	var foot := Label.new()
	foot.text = "Teal notch on Lantern slider marks the target position."
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_theme_color_override("font_color", COL_MUTED)
	foot.add_theme_font_size_override("font_size", 10)
	hcol.add_child(foot)

func _build_splash_screen() -> void:
	_splash_overlay = ColorRect.new()
	_splash_overlay.color = Color(0.047, 0.063, 0.110, 1.0)
	_splash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_splash_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash_overlay.add_child(center)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	center.add_child(col)

	var logo_wrap := CenterContainer.new()
	col.add_child(logo_wrap)

	var halo := Panel.new()
	halo.custom_minimum_size = Vector2(180, 180)
	halo.pivot_offset = Vector2(90, 90)
	halo.add_theme_stylebox_override("panel", _box(Color(0.96, 0.72, 0.34, 0.12), Color(0.96, 0.72, 0.34, 0.62), 90, 2, 0, 0))
	logo_wrap.add_child(halo)

	var logo := TextureRect.new()
	var tex := load("res://assets/icon_192.png") as Texture2D
	if tex != null:
		logo.texture = tex
	logo.custom_minimum_size = Vector2(132, 132)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.pivot_offset = Vector2(66, 66)
	logo.scale = Vector2(0.65, 0.65)
	logo.modulate.a = 0.0
	logo_wrap.add_child(logo)

	var s_title := Label.new()
	s_title.text = "SHADEKIN"
	s_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_title.add_theme_color_override("font_color", COL_CREAM)
	s_title.add_theme_font_size_override("font_size", 36)
	s_title.modulate.a = 0.0
	col.add_child(s_title)

	var s_sub := Label.new()
	s_sub.text = "THE SHIFTING SANCTUM"
	s_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_sub.add_theme_color_override("font_color", COL_AMBER)
	s_sub.add_theme_font_size_override("font_size", 12)
	s_sub.modulate.a = 0.0
	col.add_child(s_sub)

	_splash_overlay.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			_dismiss_splash()
	)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(logo, "scale", Vector2.ONE, 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(logo, "modulate:a", 1.0, 0.55)
	tw.tween_property(halo, "scale", Vector2(1.22, 1.22), 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(halo, "modulate:a", 0.35, 1.4)
	tw.tween_property(s_title, "modulate:a", 1.0, 0.6).set_delay(0.25)
	tw.tween_property(s_sub, "modulate:a", 1.0, 0.6).set_delay(0.45)

	get_tree().create_timer(2.3).timeout.connect(_dismiss_splash)

func _dismiss_splash() -> void:
	if _splash_overlay == null or not _splash_overlay.visible:
		return
	var tw := create_tween()
	tw.tween_property(_splash_overlay, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func():
		if _splash_overlay != null:
			_splash_overlay.visible = false
	)

func _process(delta: float) -> void:
	if _whisper_timer > 0.0:
		_whisper_timer -= delta
		if _whisper_timer <= 0.0:
			_whisper_panel.visible = false
	if _hint_btn != null and _hint_btn.visible:
		_hint_pulse_t += delta
		var p := 0.86 + 0.14 * sin(_hint_pulse_t * 3.6)
		_hint_btn.modulate.a = 1.0 if (_hint_panel != null and _hint_panel.visible) else p
	if _hint_marker != null and _hint_show_marker and _lamp_slider != null:
		var sw: float = _lamp_slider.size.x
		if sw > 12.0:
			var span: float = _lamp_slider.max_value - _lamp_slider.min_value
			var ratio: float = clampf((_hint_target_x - _lamp_slider.min_value) / maxf(span, 0.001), 0.0, 1.0)
			_hint_marker.position.x = ratio * (sw - _hint_marker.size.x)
			_hint_marker.position.y = (_lamp_slider.size.y - _hint_marker.size.y) * 0.5
			_hint_marker.visible = true

func set_hint_available(avail: bool) -> void:
	if _hint_btn != null:
		_hint_btn.visible = avail
		if not avail:
			_hint_btn.modulate.a = 1.0
	if not avail:
		hide_hint_panel()
		update_hint_marker(0.0, false)

func update_hint_marker(target_x: float, show_marker: bool) -> void:
	_hint_target_x = clampf(target_x, -3.6, 3.6)
	_hint_show_marker = show_marker
	if _hint_marker != null and not show_marker:
		_hint_marker.visible = false

func show_hint_panel(hint_data: Dictionary) -> void:
	if _hint_panel == null:
		return
	_hint_title_lbl.text = str(hint_data.get("title", "Gate Guide"))
	var steps: Array = hint_data.get("steps", [])
	var lines: Array[String] = []
	for s in steps:
		lines.append(str(s))
	_hint_body_lbl.text = "\n\n".join(lines)
	_hint_panel.visible = true
	update_hint_marker(float(hint_data.get("target_lamp_x", 0.0)), true)

func hide_hint_panel() -> void:
	if _hint_panel != null:
		_hint_panel.visible = false

func is_hint_panel_open() -> bool:
	return _hint_panel != null and _hint_panel.visible

func set_room_header(kicker: String, title: String, goal: String, lamp_x: float, block_idx: int = 0, block_count: int = 1, shift_mode: String = "ANCHORED", modifier_label: String = "") -> void:
	_kicker_lbl.text = kicker.to_upper()
	_title_lbl.text = title
	_goal_lbl.text = goal
	_lamp_slider.set_value_no_signal(lamp_x)

	var dots := ""
	for i in range(block_count):
		dots += "● " if i == block_idx else ("◉ " if i < block_idx else "○ ")
	_block_dots.text = dots.strip_edges()

	var badge_txt := shift_mode.replace("_", " ")
	if not modifier_label.is_empty():
		badge_txt += " · " + modifier_label.to_upper()
	_shift_badge.text = badge_txt
	var scol := COL_TEAL if not modifier_label.is_empty() else (COL_AMBER if shift_mode == "ANCHORED" else (COL_ROSE if shift_mode.begins_with("CONVERGE") else (COL_VIOLET if shift_mode == "FLIP_90" else COL_INDIGO)))
	_shift_badge.add_theme_color_override("font_color", scol)

func set_lamp_slider(x_val: float) -> void:
	_lamp_slider.set_value_no_signal(x_val)

func set_trust(val: int) -> void:
	_trust_bar.value = val
	_trust_val.text = str(val)
	var col := COL_GREEN if val >= 75 else (COL_ROSE if val < 35 else COL_AMBER)
	_trust_bar.add_theme_stylebox_override("fill", _box(col, Color(0, 0, 0, 0), 5, 0, 0, 0))

func set_audio_label(muted: bool) -> void:
	_audio_btn.text = "♪ Off" if muted else "♪ On"

func show_whisper(speaker: String, text: String, duration: float = 4.6) -> void:
	_whisper_speaker.text = speaker
	if speaker == "UMBRA":
		_whisper_speaker.add_theme_color_override("font_color", COL_INDIGO)
	elif speaker == "ECHO CHIME" or speaker == "HINT":
		_whisper_speaker.add_theme_color_override("font_color", COL_TEAL)
	elif speaker == "SANCTUM" or speaker == "DAILY":
		_whisper_speaker.add_theme_color_override("font_color", COL_VIOLET)
	else:
		_whisper_speaker.add_theme_color_override("font_color", COL_AMBER)
	_whisper_text.text = text
	_whisper_panel.visible = true
	_whisper_timer = duration

func show_end_modal(kicker: String, title: String, body: String, next_label: String, show_daily_btn: bool = false) -> void:
	hide_hint_panel()
	_end_kicker.text = kicker.to_upper()
	_end_title.text = title
	_end_body.text = body
	_end_next_btn.text = next_label
	_end_daily_btn.visible = show_daily_btn
	_end_overlay.visible = true

func hide_end_modal() -> void:
	_end_overlay.visible = false

func update_trial_badge() -> void:
	if _trial_pill == null or _trial_lbl == null:
		return
	if GameState.full_game_unlocked:
		_trial_pill.visible = false
		return
	_trial_pill.visible = true
	if GameState.is_trial_expired():
		_trial_lbl.text = "FREE SLICE"
		_trial_lbl.add_theme_color_override("font_color", COL_AMBER)
		_trial_pill.add_theme_stylebox_override("panel", _box(COL_PANEL, COL_AMBER, 14, 1, 10, 7))
	else:
		var rem := GameState.get_trial_remaining_sec()
		_trial_lbl.text = "TRIAL %s" % GameState.get_trial_time_text()
		var urgent := rem <= 60.0
		_trial_lbl.add_theme_color_override("font_color", COL_ROSE if urgent else COL_TEAL)
		_trial_pill.add_theme_stylebox_override("panel", _box(COL_PANEL, COL_ROSE if urgent else Color(0.18, 0.77, 0.71, 0.55), 14, 1, 10, 7))

func show_trial_ended_modal() -> void:
	hide_hint_panel()
	if _levels_overlay != null:
		_levels_overlay.visible = false
	if _trial_overlay != null:
		_trial_overlay.visible = true

func hide_trial_modal() -> void:
	if _trial_overlay != null:
		_trial_overlay.visible = false
