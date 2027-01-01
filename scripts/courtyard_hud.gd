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

var _settings_overlay: ColorRect
var _settings_audio_btn: Button
var _settings_haptic_btn: Button
var _archive_overlay: ColorRect
var _archive_body_lbl: Label

var _splash_overlay: ColorRect
var _splash_shader_mat: ShaderMaterial
var _splash_elapsed: float = 0.0
var _splash_active: bool = false
var _splash_med_holder: Control
var _splash_wm_rect: TextureRect
var _home_overlay: Control
var _home_top_brand: VBoxContainer
var _home_wm_rect: TextureRect
var _home_bot_stack: VBoxContainer
var _home_bl_row: HBoxContainer
var _home_br_wrap: Control
var _home_story_btn: Button
var _home_story_sub: Label
var _home_daily_btn: Button
var _home_audio_lbl: Label
var _home_progress_lbl: Label
var _home_daily_info: PanelContainer
var _home_daily_lbl: Label
var _ctrl_panel: PanelContainer
var _levels_card: PanelContainer
var _levels_scroll: ScrollContainer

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
	get_viewport().size_changed.connect(_apply_viewport_layout)
	_apply_viewport_layout()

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
		_home_story_btn.text = "PLAY STORY MODE"
		if _home_story_sub != null:
			_home_story_sub.text = "50/50 Complete ★ · Replay Any Level"
	elif cleared > 0:
		_home_story_btn.text = "PLAY STORY MODE"
		if _home_story_sub != null:
			if GameState.is_trial_expired():
				_home_story_sub.text = "Continue L%02d · Free Slice (L01–L05)" % next_lvl
			elif GameState.full_game_unlocked:
				_home_story_sub.text = "Continue L%02d · Batch Unlock" % next_lvl
			else:
				_home_story_sub.text = "Continue L%02d · Trial %s" % [next_lvl, GameState.get_trial_time_text()]
	else:
		_home_story_btn.text = "PLAY STORY MODE"
		if _home_story_sub != null:
			_home_story_sub.text = "L01–L05 Free · Batch Unlock"

	# Daily Challenge sits beside 50 LEVELS matching the reference screen:
	# strictly LOCKED until Level 50 is completed, then unlocked & glowing teal!
	_home_daily_btn.visible = true
	_home_daily_btn.disabled = not l50_done
	if l50_done:
		var done_today := GameState.is_daily_completed(str(_daily_preview.get("daily_date", "")))
		_home_daily_btn.text = "DAILY CHALLENGE ✓" if done_today else "DAILY CHALLENGE"
		_style_btn(_home_daily_btn, "daily")
		_home_daily_btn.custom_minimum_size = Vector2(204, 42)
		_home_daily_btn.add_theme_font_size_override("font_size", 13)
		if _home_daily_info != null:
			_home_daily_info.visible = false
		if _home_progress_lbl != null:
			_home_progress_lbl.text = "TAP TO ENTER THE SANCTUM · DAILY UNLOCKED"
	else:
		_home_daily_btn.text = "🔒 DAILY CHALLENGE"
		_home_daily_btn.add_theme_stylebox_override("disabled", _box(Color(0.08, 0.11, 0.16, 0.88), Color(0.54, 0.48, 0.36, 0.52), 18, 2, 16, 8))
		_home_daily_btn.add_theme_color_override("font_disabled_color", Color(0.68, 0.72, 0.78, 0.82))
		_home_daily_btn.custom_minimum_size = Vector2(204, 42)
		_home_daily_btn.add_theme_font_size_override("font_size", 12)
		if _home_daily_info != null:
			_home_daily_info.visible = false
		if _home_progress_lbl != null:
			_home_progress_lbl.text = "TAP TO ENTER THE SANCTUM"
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

	_ctrl_panel = PanelContainer.new()
	_ctrl_panel.custom_minimum_size = Vector2(620, 0)
	_ctrl_panel.add_theme_stylebox_override("panel", _box(COL_PANEL, COL_LINE, 16, 1, 14, 7))
	c_center.add_child(_ctrl_panel)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 10)
	_ctrl_panel.add_child(ctrl_row)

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

	# === HOME SCREEN OVERLAY (Exact illustrated diorama match — NO version text) ===
	_home_overlay = Control.new()
	_home_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_home_overlay)

	var home_bg := TextureRect.new()
	var hbg_tex := load("res://assets/home_bg.png") as Texture2D
	if hbg_tex != null:
		home_bg.texture = hbg_tex
	home_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	home_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	home_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_home_overlay.add_child(home_bg)

	# Subtle dark bottom/top edge scrim so buttons & wordmark pop crisply
	var top_scrim := ColorRect.new()
	top_scrim.color = Color(0.03, 0.05, 0.10, 0.24)
	top_scrim.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_scrim.offset_bottom = 175
	top_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_overlay.add_child(top_scrim)

	var bot_scrim := ColorRect.new()
	bot_scrim.color = Color(0.03, 0.05, 0.10, 0.36)
	bot_scrim.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_scrim.offset_top = -175
	bot_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_overlay.add_child(bot_scrim)

	# Top-center carved antique-gold SHADEKIN wordmark + tagline (NO version label!)
	_home_top_brand = VBoxContainer.new()
	_home_top_brand.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_home_top_brand.offset_top = 28
	_home_top_brand.offset_bottom = 198
	_home_top_brand.alignment = BoxContainer.ALIGNMENT_CENTER
	_home_top_brand.add_theme_constant_override("separation", 2)
	_home_top_brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_overlay.add_child(_home_top_brand)

	var wm_wrap := CenterContainer.new()
	wm_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_top_brand.add_child(wm_wrap)

	_home_wm_rect = TextureRect.new()
	var wm_tex := load("res://assets/shadekin_wordmark.png") as Texture2D
	if wm_tex != null:
		_home_wm_rect.texture = wm_tex
	_home_wm_rect.custom_minimum_size = Vector2(540, 144)
	_home_wm_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_home_wm_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_home_wm_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wm_wrap.add_child(_home_wm_rect)

	var htag := Label.new()
	htag.text = "LIGHT ANCHORS  ·  SHADOWS REMEMBER"
	htag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	htag.add_theme_color_override("font_color", Color(0.96, 0.87, 0.66))
	htag.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.12, 0.92))
	htag.add_theme_constant_override("outline_size", 5)
	htag.add_theme_font_size_override("font_size", 15)
	_home_top_brand.add_child(htag)

	# Bottom-center beveled dark-slate & brushed-gold buttons
	_home_bot_stack = VBoxContainer.new()
	_home_bot_stack.anchor_left = 0.5
	_home_bot_stack.anchor_right = 0.5
	_home_bot_stack.anchor_top = 1.0
	_home_bot_stack.anchor_bottom = 1.0
	_home_bot_stack.offset_left = -230
	_home_bot_stack.offset_right = 230
	_home_bot_stack.offset_top = -170
	_home_bot_stack.offset_bottom = -14
	_home_bot_stack.alignment = BoxContainer.ALIGNMENT_END
	_home_bot_stack.add_theme_constant_override("separation", 10)
	_home_overlay.add_child(_home_bot_stack)

	var story_wrap := CenterContainer.new()
	_home_bot_stack.add_child(story_wrap)

	_home_story_btn = Button.new()
	_home_story_btn.text = "PLAY STORY MODE"
	_home_story_btn.custom_minimum_size = Vector2(316, 62)
	_home_story_btn.add_theme_stylebox_override("normal", _box(Color(0.068, 0.132, 0.212, 0.94), Color(0.84, 0.68, 0.38, 0.92), 18, 2, 24, 6))
	_home_story_btn.add_theme_stylebox_override("hover", _box(Color(0.105, 0.200, 0.305, 0.98), Color(0.98, 0.84, 0.52, 1.0), 18, 2, 24, 6))
	_home_story_btn.add_theme_stylebox_override("pressed", _box(Color(0.048, 0.095, 0.155, 0.98), Color(0.96, 0.72, 0.34, 1.0), 18, 2, 24, 6))
	_home_story_btn.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88))
	_home_story_btn.add_theme_font_size_override("font_size", 19)
	_home_story_btn.pressed.connect(func():
		hide_home_screen()
		story_pressed.emit()
	)
	story_wrap.add_child(_home_story_btn)

	# Subtitle directly inside bottom edge of PLAY STORY MODE button
	_home_story_sub = Label.new()
	_home_story_sub.text = "L01–L05 Free · Batch Unlock"
	_home_story_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_home_story_sub.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_home_story_sub.offset_top = -21
	_home_story_sub.offset_bottom = -5
	_home_story_sub.add_theme_color_override("font_color", Color(0.86, 0.82, 0.74, 0.92))
	_home_story_sub.add_theme_font_size_override("font_size", 10)
	_home_story_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_story_btn.add_child(_home_story_sub)

	# Move primary label slightly upward inside the tall button so subtitle never overlaps
	var s_box_n := _home_story_btn.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	s_box_n.content_margin_bottom = 18
	_home_story_btn.add_theme_stylebox_override("normal", s_box_n)
	var s_box_h := _home_story_btn.get_theme_stylebox("hover").duplicate() as StyleBoxFlat
	s_box_h.content_margin_bottom = 18
	_home_story_btn.add_theme_stylebox_override("hover", s_box_h)
	var s_box_p := _home_story_btn.get_theme_stylebox("pressed").duplicate() as StyleBoxFlat
	s_box_p.content_margin_bottom = 18
	_home_story_btn.add_theme_stylebox_override("pressed", s_box_p)

	var sub_row := HBoxContainer.new()
	sub_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_row.add_theme_constant_override("separation", 14)
	_home_bot_stack.add_child(sub_row)

	var hlevels_btn := Button.new()
	hlevels_btn.text = "50 LEVELS"
	hlevels_btn.custom_minimum_size = Vector2(204, 42)
	hlevels_btn.add_theme_stylebox_override("normal", _box(Color(0.068, 0.132, 0.212, 0.92), Color(0.82, 0.66, 0.36, 0.82), 18, 2, 16, 8))
	hlevels_btn.add_theme_stylebox_override("hover", _box(Color(0.11, 0.20, 0.30, 0.96), Color(0.98, 0.82, 0.48, 1.0), 18, 2, 16, 8))
	hlevels_btn.add_theme_stylebox_override("pressed", _box(Color(0.05, 0.09, 0.15, 0.98), Color(0.96, 0.72, 0.34, 1.0), 18, 2, 16, 8))
	hlevels_btn.add_theme_color_override("font_color", Color(0.96, 0.93, 0.86))
	hlevels_btn.add_theme_font_size_override("font_size", 13)
	hlevels_btn.pressed.connect(func():
		refresh_level_badges()
		_levels_overlay.visible = true
	)
	sub_row.add_child(hlevels_btn)

	_home_daily_btn = Button.new()
	_home_daily_btn.text = "🔒 DAILY CHALLENGE"
	_home_daily_btn.custom_minimum_size = Vector2(204, 42)
	_home_daily_btn.disabled = true
	_home_daily_btn.pressed.connect(func():
		if not GameState.is_level_50_completed():
			return
		hide_home_screen()
		daily_pressed.emit()
	)
	sub_row.add_child(_home_daily_btn)

	_home_daily_info = PanelContainer.new()
	_home_daily_info.visible = false
	_home_bot_stack.add_child(_home_daily_info)
	_home_daily_lbl = Label.new()
	_home_daily_info.add_child(_home_daily_lbl)

	_home_progress_lbl = Label.new()
	_home_progress_lbl.text = "TAP TO ENTER THE SANCTUM"
	_home_progress_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_home_progress_lbl.add_theme_color_override("font_color", Color(0.84, 0.82, 0.78, 0.78))
	_home_progress_lbl.add_theme_font_size_override("font_size", 11)
	_home_bot_stack.add_child(_home_progress_lbl)

	# Bottom-left circular gold icon buttons: SETTINGS & AUDIO
	_home_bl_row = HBoxContainer.new()
	_home_bl_row.anchor_left = 0.0
	_home_bl_row.anchor_right = 0.0
	_home_bl_row.anchor_top = 1.0
	_home_bl_row.anchor_bottom = 1.0
	_home_bl_row.offset_left = 20
	_home_bl_row.offset_right = 200
	_home_bl_row.offset_top = -86
	_home_bl_row.offset_bottom = -12
	_home_bl_row.add_theme_constant_override("separation", 14)
	_home_overlay.add_child(_home_bl_row)

	var settings_col := _make_round_home_btn("⚙", "SETTINGS", func():
		_refresh_settings_modal()
		_settings_overlay.visible = true
	)
	_home_bl_row.add_child(settings_col["box"])

	var audio_col := _make_round_home_btn("♪", "AUDIO", func():
		audio_toggled.emit()
	)
	_home_audio_lbl = audio_col["label"]
	_home_bl_row.add_child(audio_col["box"])

	# Bottom-right circular gold icon button: TRUST ARCHIVE
	_home_br_wrap = Control.new()
	_home_br_wrap.anchor_left = 1.0
	_home_br_wrap.anchor_right = 1.0
	_home_br_wrap.anchor_top = 1.0
	_home_br_wrap.anchor_bottom = 1.0
	_home_br_wrap.offset_left = -114
	_home_br_wrap.offset_right = -18
	_home_br_wrap.offset_top = -86
	_home_br_wrap.offset_bottom = -12
	_home_overlay.add_child(_home_br_wrap)

	var archive_col := _make_round_home_btn("📜", "TRUST ARCHIVE", func():
		_refresh_archive_modal()
		_archive_overlay.visible = true
	)
	_home_br_wrap.add_child(archive_col["box"])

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

	_levels_card = PanelContainer.new()
	_levels_card.custom_minimum_size = Vector2(900, 445)
	_levels_card.add_theme_stylebox_override("panel", _box(Color(0.075, 0.102, 0.172, 0.98), Color(0.96, 0.72, 0.34, 0.42), 20, 1, 20, 16))
	lc.add_child(_levels_card)

	var lcol := VBoxContainer.new()
	lcol.add_theme_constant_override("separation", 8)
	_levels_card.add_child(lcol)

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

	_levels_scroll = ScrollContainer.new()
	_levels_scroll.custom_minimum_size = Vector2(856, 306)
	_levels_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lcol.add_child(_levels_scroll)

	_levels_grid = GridContainer.new()
	_levels_grid.columns = 5
	_levels_grid.add_theme_constant_override("h_separation", 8)
	_levels_grid.add_theme_constant_override("v_separation", 8)
	_levels_scroll.add_child(_levels_grid)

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

func _make_round_home_btn(icon_txt: String, caption_txt: String, on_press: Callable) -> Dictionary:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 4)
	var btn := Button.new()
	btn.text = icon_txt
	btn.custom_minimum_size = Vector2(48, 48)
	btn.add_theme_stylebox_override("normal", _box(Color(0.068, 0.118, 0.192, 0.92), Color(0.84, 0.68, 0.36, 0.88), 24, 2, 0, 0))
	btn.add_theme_stylebox_override("hover", _box(Color(0.115, 0.195, 0.295, 0.96), Color(0.98, 0.84, 0.50, 1.0), 24, 2, 0, 0))
	btn.add_theme_stylebox_override("pressed", _box(Color(0.050, 0.088, 0.145, 0.98), Color(0.96, 0.72, 0.34, 1.0), 24, 2, 0, 0))
	btn.add_theme_color_override("font_color", Color(0.96, 0.86, 0.62))
	btn.add_theme_font_size_override("font_size", 20)
	btn.pressed.connect(on_press)
	var wrap := CenterContainer.new()
	wrap.add_child(btn)
	col.add_child(wrap)
	var lbl := Label.new()
	lbl.text = caption_txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", Color(0.92, 0.89, 0.82, 0.92))
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.10, 0.9))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.add_theme_font_size_override("font_size", 9)
	col.add_child(lbl)
	return {"box": col, "btn": btn, "label": lbl}

func _build_settings_modal() -> void:
	_settings_overlay = ColorRect.new()
	_settings_overlay.color = Color(0.035, 0.048, 0.092, 0.78)
	_settings_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.visible = false
	add_child(_settings_overlay)

	var sc := CenterContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.add_child(sc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(380, 0)
	card.add_theme_stylebox_override("panel", _box(Color(0.075, 0.102, 0.172, 0.98), Color(0.84, 0.68, 0.38, 0.72), 20, 1, 26, 22))
	sc.add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)

	var title := Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", COL_AMBER)
	title.add_theme_font_size_override("font_size", 16)
	col.add_child(title)

	_settings_audio_btn = Button.new()
	_style_btn(_settings_audio_btn)
	_settings_audio_btn.pressed.connect(func():
		audio_toggled.emit()
		_refresh_settings_modal()
	)
	col.add_child(_settings_audio_btn)

	_settings_haptic_btn = Button.new()
	_style_btn(_settings_haptic_btn)
	_settings_haptic_btn.pressed.connect(func():
		GameState.haptics_enabled = not GameState.haptics_enabled
		GameState.save_progress()
		_refresh_settings_modal()
	)
	col.add_child(_settings_haptic_btn)

	var close_btn := Button.new()
	close_btn.text = "Close"
	_style_btn(close_btn, "primary")
	close_btn.pressed.connect(func(): _settings_overlay.visible = false)
	col.add_child(close_btn)

func _refresh_settings_modal() -> void:
	if _settings_audio_btn != null:
		_settings_audio_btn.text = "Audio: Off" if GameState.muted else "Audio: On"
	if _settings_haptic_btn != null:
		_settings_haptic_btn.text = "Haptics: On" if GameState.haptics_enabled else "Haptics: Off"

func _build_archive_modal() -> void:
	_archive_overlay = ColorRect.new()
	_archive_overlay.color = Color(0.035, 0.048, 0.092, 0.78)
	_archive_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_archive_overlay.visible = false
	add_child(_archive_overlay)

	var ac := CenterContainer.new()
	ac.set_anchors_preset(Control.PRESET_FULL_RECT)
	_archive_overlay.add_child(ac)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(440, 0)
	card.add_theme_stylebox_override("panel", _box(Color(0.075, 0.102, 0.172, 0.98), Color(0.84, 0.68, 0.38, 0.72), 20, 1, 28, 22))
	ac.add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)

	var title := Label.new()
	title.text = "TRUST ARCHIVE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", COL_AMBER)
	title.add_theme_font_size_override("font_size", 16)
	col.add_child(title)

	_archive_body_lbl = Label.new()
	_archive_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_archive_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_archive_body_lbl.add_theme_color_override("font_color", COL_CREAM)
	_archive_body_lbl.add_theme_font_size_override("font_size", 13)
	col.add_child(_archive_body_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close"
	_style_btn(close_btn, "primary")
	close_btn.pressed.connect(func(): _archive_overlay.visible = false)
	col.add_child(close_btn)

func _refresh_archive_modal() -> void:
	if _archive_body_lbl == null:
		return
	var cleared := GameState.get_cleared_count()
	var hi_lvl := GameState.get_highest_unlocked_level()
	var hi_batch := GameState.get_batch_number(hi_lvl)
	var trial_txt := "Full Game Unlocked" if GameState.full_game_unlocked else ("Trial Ended (Free Slice L01–L05)" if GameState.is_trial_expired() else "Free Trial: %s left" % GameState.get_trial_time_text())
	var daily_txt := "Unlocked ★ (Streak: %d · Shards: %d)" % [GameState.daily_streak, GameState.ember_shards] if GameState.is_level_50_completed() else "Locked — Clear Level 50"
	_archive_body_lbl.text = (
		"Story Progress: %d / 50 Levels\n" % cleared +
		"Open Batches: B1–B%d (L01–L%02d)\n" % [hi_batch, hi_lvl] +
		"Current Trust: %d%%\n" % GameState.trust +
		"Echo Chimes Found: %d\n" % GameState.echo_count +
		"Access: %s\n" % trial_txt +
		"Daily Challenge: %s" % daily_txt
	)

func _build_splash_screen() -> void:
	_build_settings_modal()
	_build_archive_modal()

	_splash_overlay = ColorRect.new()
	_splash_overlay.color = Color(0.047, 0.059, 0.110, 1.0)
	_splash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_splash_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash_overlay.add_child(center)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	center.add_child(col)

	# Precision medallion: Kira holding lantern -> Umbra shadow slowly emerges out of her!
	var med_wrap := CenterContainer.new()
	col.add_child(med_wrap)

	_splash_med_holder = Control.new()
	_splash_med_holder.custom_minimum_size = Vector2(316, 316)
	_splash_med_holder.pivot_offset = Vector2(158, 158)
	med_wrap.add_child(_splash_med_holder)

	var kira_base := TextureRect.new()
	var kira_tex := load("res://assets/splash_kira.png") as Texture2D
	if kira_tex != null:
		kira_base.texture = kira_tex
	kira_base.set_anchors_preset(Control.PRESET_FULL_RECT)
	kira_base.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	kira_base.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	kira_base.modulate.a = 0.0
	_splash_med_holder.add_child(kira_base)

	var full_reveal := TextureRect.new()
	var full_tex := load("res://assets/splash_full.png") as Texture2D
	if full_tex != null:
		full_reveal.texture = full_tex
	full_reveal.set_anchors_preset(Control.PRESET_FULL_RECT)
	full_reveal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	full_reveal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var emerge_sh := load("res://shaders/shadow_emerge.gdshader") as Shader
	if emerge_sh != null:
		_splash_shader_mat = ShaderMaterial.new()
		_splash_shader_mat.shader = emerge_sh
		_splash_shader_mat.set_shader_parameter("progress", 0.0)
		_splash_shader_mat.set_shader_parameter("time_sec", 0.0)
		full_reveal.material = _splash_shader_mat
	_splash_med_holder.add_child(full_reveal)

	var wm_wrap := CenterContainer.new()
	col.add_child(wm_wrap)

	_splash_wm_rect = TextureRect.new()
	var wm_tex := load("res://assets/shadekin_wordmark.png") as Texture2D
	if wm_tex != null:
		_splash_wm_rect.texture = wm_tex
	_splash_wm_rect.custom_minimum_size = Vector2(440, 118)
	_splash_wm_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_splash_wm_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_splash_wm_rect.modulate.a = 0.0
	wm_wrap.add_child(_splash_wm_rect)

	var s_sub := Label.new()
	s_sub.text = "LIGHT ANCHORS  ·  SHADOWS REMEMBER"
	s_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_sub.add_theme_color_override("font_color", Color(0.95, 0.84, 0.62))
	s_sub.add_theme_font_size_override("font_size", 13)
	s_sub.modulate.a = 0.0
	col.add_child(s_sub)

	_splash_elapsed = 0.0
	_splash_active = true

	_splash_overlay.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			_dismiss_splash()
	)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(kira_base, "modulate:a", 1.0, 0.55)
	tw.tween_property(_splash_med_holder, "scale", Vector2(1.03, 1.03), 3.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_splash_wm_rect, "modulate:a", 1.0, 1.1).set_delay(1.25)
	tw.tween_property(s_sub, "modulate:a", 1.0, 0.9).set_delay(1.85)

	get_tree().create_timer(4.2).timeout.connect(_dismiss_splash)

func _dismiss_splash() -> void:
	if _splash_overlay == null or not _splash_overlay.visible:
		return
	_splash_active = false
	var tw := create_tween()
	tw.tween_property(_splash_overlay, "modulate:a", 0.0, 0.55)
	tw.tween_callback(func():
		if _splash_overlay != null:
			_splash_overlay.visible = false
	)

func _process(delta: float) -> void:
	if _splash_active and _splash_shader_mat != null:
		_splash_elapsed += delta
		# Wait 0.45s showing Kira holding the lantern calmly, then slowly emerge Umbra over 2.6s!
		var raw_p := clampf((_splash_elapsed - 0.45) / 2.6, 0.0, 1.0)
		var smooth_p := raw_p * raw_p * (3.0 - 2.0 * raw_p)
		_splash_shader_mat.set_shader_parameter("progress", smooth_p)
		_splash_shader_mat.set_shader_parameter("time_sec", _splash_elapsed)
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
	if _home_audio_lbl != null:
		_home_audio_lbl.text = "MUTED" if muted else "AUDIO"
	if _settings_audio_btn != null:
		_settings_audio_btn.text = "Audio: Off" if muted else "Audio: On"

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

func _apply_viewport_layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return

	# Convert hardware safe area (camera cutouts / rounded corners / gesture bars) into logical viewport margins
	var safe_l := 0.0
	var safe_r := 0.0
	var safe_t := 0.0
	var safe_b := 0.0
	var win_sz := DisplayServer.window_get_size()
	var safe_px := DisplayServer.get_display_safe_area()
	if win_sz.x > 0 and win_sz.y > 0 and safe_px.size.x > 0 and safe_px.size.y > 0:
		var sx := vp.x / float(win_sz.x)
		var sy := vp.y / float(win_sz.y)
		safe_l = clampf(float(safe_px.position.x) * sx, 0.0, 96.0)
		safe_t = clampf(float(safe_px.position.y) * sy, 0.0, 64.0)
		safe_r = clampf(float(win_sz.x - (safe_px.position.x + safe_px.size.x)) * sx, 0.0, 96.0)
		safe_b = clampf(float(win_sz.y - (safe_px.position.y + safe_px.size.y)) * sy, 0.0, 64.0)

	# 1. Gameplay Top HUD & Bottom Controls
	if _top_bar != null:
		_top_bar.offset_left = 12.0 + safe_l
		_top_bar.offset_right = -12.0 - safe_r
		_top_bar.offset_top = 10.0 + safe_t
	if _bot_vbox != null:
		_bot_vbox.offset_left = 14.0 + safe_l
		_bot_vbox.offset_right = -14.0 - safe_r
		_bot_vbox.offset_bottom = -10.0 - safe_b
	if _ctrl_panel != null:
		var avail_ctrl := maxf(360.0, vp.x - safe_l - safe_r - 36.0)
		_ctrl_panel.custom_minimum_size = Vector2(minf(640.0, avail_ctrl), 0.0)
	if _hint_panel != null:
		var hw := minf(374.0, maxf(280.0, vp.x * 0.36))
		_hint_panel.offset_right = -14.0 - safe_r
		_hint_panel.offset_left = _hint_panel.offset_right - hw
		_hint_panel.offset_top = 74.0 + safe_t

	# 2. Home Screen Wordmark, Buttons & Corner Icon Safe Margins
	if _home_wm_rect != null:
		var wm_w := clampf(minf(vp.x * 0.44, vp.y * 0.74), 320.0, 560.0)
		var wm_h := wm_w * (256.0 / 960.0)
		_home_wm_rect.custom_minimum_size = Vector2(wm_w, wm_h)
	if _home_top_brand != null:
		_home_top_brand.offset_top = 18.0 + safe_t
		_home_top_brand.offset_bottom = _home_top_brand.offset_top + 180.0
	if _home_bot_stack != null:
		_home_bot_stack.offset_bottom = -12.0 - safe_b
		_home_bot_stack.offset_top = _home_bot_stack.offset_bottom - 156.0
	if _home_bl_row != null:
		_home_bl_row.offset_left = 18.0 + safe_l
		_home_bl_row.offset_right = _home_bl_row.offset_left + 170.0
		_home_bl_row.offset_bottom = -12.0 - safe_b
		_home_bl_row.offset_top = _home_bl_row.offset_bottom - 74.0
	if _home_br_wrap != null:
		_home_br_wrap.offset_right = -18.0 - safe_r
		_home_br_wrap.offset_left = _home_br_wrap.offset_right - 96.0
		_home_br_wrap.offset_bottom = -12.0 - safe_b
		_home_br_wrap.offset_top = _home_br_wrap.offset_bottom - 74.0

	# 3. 50-Level Selector Modal (fits 4:3 tablets through 21:9 phones)
	if _levels_card != null and _levels_scroll != null:
		var mw := clampf(vp.x - safe_l - safe_r - 48.0, 620.0, 900.0)
		var mh := clampf(vp.y - safe_t - safe_b - 44.0, 360.0, 460.0)
		_levels_card.custom_minimum_size = Vector2(mw, mh)
		_levels_scroll.custom_minimum_size = Vector2(mw - 44.0, mh - 140.0)
		if _levels_grid != null:
			_levels_grid.columns = 5 if mw >= 840.0 else (4 if mw >= 680.0 else 3)

	# 4. Opening Splash Medallion & Wordmark Scaling
	if _splash_med_holder != null:
		var ms := clampf(minf(vp.y * 0.44, vp.x * 0.34), 210.0, 326.0)
		_splash_med_holder.custom_minimum_size = Vector2(ms, ms)
		_splash_med_holder.pivot_offset = Vector2(ms * 0.5, ms * 0.5)
	if _splash_wm_rect != null:
		var sw := clampf(minf(vp.x * 0.52, vp.y * 0.66), 280.0, 460.0)
		_splash_wm_rect.custom_minimum_size = Vector2(sw, sw * (256.0 / 960.0))
