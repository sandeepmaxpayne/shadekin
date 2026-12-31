# res://scripts/courtyard_hud.gd
# Minimal floating glassmorphic HUD matching the attached Shadow Soul 3D Courtyard HTML.
extends CanvasLayer
class_name CourtyardHud

signal start_pressed()
signal next_pressed()
signal replay_pressed()
signal reset_pressed()
signal audio_toggled()
signal lamp_slider_changed(x_val: float)
signal cam_orbit_pressed(dir: int)
signal cam_center_pressed()

const COL_PANEL := Color(0.063, 0.086, 0.149, 0.80)   # rgba(16,22,38,0.80)
const COL_LINE := Color(0.839, 0.776, 0.667, 0.28)    # warm parchment line
const COL_AMBER := Color(0.961, 0.722, 0.337)         # #f5b856
const COL_CREAM := Color(0.957, 0.925, 0.878)         # #f4ece0
const COL_MUTED := Color(0.714, 0.753, 0.831)         # #b6c0d4
const COL_TEAL := Color(0.180, 0.769, 0.714)          # #2ec4b6
const COL_INDIGO := Color(0.655, 0.706, 1.0)          # #a7b4ff
const COL_GREEN := Color(0.416, 0.827, 0.584)         # #6ad395
const COL_ROSE := Color(0.910, 0.420, 0.510)          # #e86b82

var _kicker_lbl: Label
var _title_lbl: Label
var _goal_lbl: Label
var _trust_bar: ProgressBar
var _trust_val: Label
var _audio_btn: Button
var _whisper_panel: PanelContainer
var _whisper_speaker: Label
var _whisper_text: Label
var _whisper_timer: float = 0.0
var _lamp_slider: HSlider

var _splash_overlay: ColorRect
var _intro_overlay: ColorRect
var _end_overlay: ColorRect
var _end_kicker: Label
var _end_title: Label
var _end_body: Label
var _end_next_btn: Button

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

func _style_btn(b: Button, primary: bool = false) -> void:
	var bg := COL_AMBER if primary else COL_PANEL
	var fg := Color(0.10, 0.07, 0.02) if primary else COL_CREAM
	var bd := Color(1.0, 0.94, 0.82, 0.85) if primary else COL_LINE
	b.add_theme_stylebox_override("normal", _box(bg, bd, 12, 1, 14, 8))
	b.add_theme_stylebox_override("hover", _box(bg.lightened(0.08), COL_AMBER, 12, 1, 14, 8))
	b.add_theme_stylebox_override("pressed", _box(bg.darkened(0.10), COL_AMBER, 12, 1, 14, 8))
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_font_size_override("font_size", 13)
	b.custom_minimum_size = Vector2(0, 38)

func _build_ui() -> void:
	# === TOP HUD ===
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 14
	top_bar.offset_right = -14
	top_bar.offset_top = 12
	top_bar.add_theme_constant_override("separation", 10)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_bar)

	var room_pill := PanelContainer.new()
	room_pill.add_theme_stylebox_override("panel", _box(COL_PANEL, COL_LINE, 14, 1, 14, 9))
	top_bar.add_child(room_pill)

	var r_col := VBoxContainer.new()
	r_col.add_theme_constant_override("separation", 2)
	room_pill.add_child(r_col)

	_kicker_lbl = Label.new()
	_kicker_lbl.text = "CHAMBER 01 OF 03"
	_kicker_lbl.add_theme_color_override("font_color", COL_AMBER)
	_kicker_lbl.add_theme_font_size_override("font_size", 10)
	r_col.add_child(_kicker_lbl)

	_title_lbl = Label.new()
	_title_lbl.text = "The Warm Seam"
	_title_lbl.add_theme_color_override("font_color", COL_CREAM)
	_title_lbl.add_theme_font_size_override("font_size", 15)
	r_col.add_child(_title_lbl)

	_goal_lbl = Label.new()
	_goal_lbl.text = "Tap the floor plate for Kira, then drag the lantern."
	_goal_lbl.add_theme_color_override("font_color", COL_MUTED)
	_goal_lbl.add_theme_font_size_override("font_size", 12)
	r_col.add_child(_goal_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(spacer)

	var right_row := HBoxContainer.new()
	right_row.add_theme_constant_override("separation", 8)
	top_bar.add_child(right_row)

	var trust_pill := PanelContainer.new()
	trust_pill.add_theme_stylebox_override("panel", _box(COL_PANEL, COL_LINE, 14, 1, 13, 8))
	right_row.add_child(trust_pill)

	var t_row := HBoxContainer.new()
	t_row.add_theme_constant_override("separation", 9)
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
	_trust_bar.custom_minimum_size = Vector2(88, 10)
	_trust_bar.add_theme_stylebox_override("background", _box(Color(1, 1, 1, 0.12), Color(0, 0, 0, 0), 5, 0, 0, 0))
	_trust_bar.add_theme_stylebox_override("fill", _box(COL_AMBER, Color(0, 0, 0, 0), 5, 0, 0, 0))
	t_row.add_child(_trust_bar)

	_trust_val = Label.new()
	_trust_val.text = "55"
	_trust_val.add_theme_color_override("font_color", COL_AMBER)
	_trust_val.add_theme_font_size_override("font_size", 12)
	t_row.add_child(_trust_val)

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

	# === BOTTOM WHISPER & CONTROLS ===
	var bot_vbox := VBoxContainer.new()
	bot_vbox.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_vbox.offset_left = 14
	bot_vbox.offset_right = -14
	bot_vbox.offset_bottom = -12
	bot_vbox.offset_top = -114
	bot_vbox.alignment = BoxContainer.ALIGNMENT_END
	bot_vbox.add_theme_constant_override("separation", 8)
	bot_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bot_vbox)

	var w_center := CenterContainer.new()
	w_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_vbox.add_child(w_center)

	_whisper_panel = PanelContainer.new()
	_whisper_panel.add_theme_stylebox_override("panel", _box(Color(0.055, 0.071, 0.125, 0.88), Color(0.96, 0.72, 0.34, 0.38), 20, 1, 16, 7))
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
	_whisper_text.add_theme_font_size_override("font_size", 13)
	w_row.add_child(_whisper_text)

	var c_center := CenterContainer.new()
	c_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_vbox.add_child(c_center)

	var ctrl_panel := PanelContainer.new()
	ctrl_panel.custom_minimum_size = Vector2(620, 0)
	ctrl_panel.add_theme_stylebox_override("panel", _box(COL_PANEL, COL_LINE, 16, 1, 14, 8))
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
	_lamp_slider.min_value = -4.0
	_lamp_slider.max_value = 4.0
	_lamp_slider.step = 0.02
	_lamp_slider.value = -0.9
	_lamp_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lamp_slider.custom_minimum_size = Vector2(180, 28)
	_lamp_slider.value_changed.connect(func(v: float): lamp_slider_changed.emit(v))
	ctrl_row.add_child(_lamp_slider)

	for item in [["⟲ 3D", -1], ["Center", 0], ["3D ⟳", 1]]:
		var b := Button.new()
		b.text = str(item[0])
		_style_btn(b)
		b.custom_minimum_size = Vector2(0, 34)
		var dir := int(item[1])
		if dir == 0:
			b.pressed.connect(func(): cam_center_pressed.emit())
		else:
			b.pressed.connect(func(): cam_orbit_pressed.emit(dir))
		ctrl_row.add_child(b)

	# === INTRO OVERLAY ===
	_intro_overlay = ColorRect.new()
	_intro_overlay.color = Color(0.047, 0.063, 0.110, 0.62)
	_intro_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_intro_overlay)

	var ic := CenterContainer.new()
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro_overlay.add_child(ic)

	var icard := PanelContainer.new()
	icard.custom_minimum_size = Vector2(460, 0)
	icard.add_theme_stylebox_override("panel", _box(Color(0.086, 0.114, 0.184, 0.96), Color(0.96, 0.72, 0.34, 0.45), 22, 1, 30, 28))
	ic.add_child(icard)

	var icol := VBoxContainer.new()
	icol.add_theme_constant_override("separation", 10)
	icard.add_child(icol)

	var ieye := Label.new()
	ieye.text = "INTERACTIVE 3D TEMPLE PROTOTYPE"
	ieye.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ieye.add_theme_color_override("font_color", COL_AMBER)
	ieye.add_theme_font_size_override("font_size", 10)
	icol.add_child(ieye)

	var ititle := Label.new()
	ititle.text = "Shadow Soul"
	ititle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ititle.add_theme_color_override("font_color", COL_CREAM)
	ititle.add_theme_font_size_override("font_size", 38)
	icol.add_child(ititle)

	var idesc := Label.new()
	idesc.text = "Walk Kira inside a sunlit-and-moonlit 3D temple courtyard and earn the trust of Umbra—your living shadow climbing across the stone floor and up the carved wall."
	idesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	idesc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	idesc.add_theme_color_override("font_color", COL_MUTED)
	idesc.add_theme_font_size_override("font_size", 13)
	icol.add_child(idesc)

	var start_btn := Button.new()
	start_btn.text = "Enter Courtyard"
	_style_btn(start_btn, true)
	start_btn.custom_minimum_size = Vector2(200, 46)
	start_btn.pressed.connect(func():
		_intro_overlay.visible = false
		start_pressed.emit()
	)
	icol.add_child(start_btn)

	# === END / NEXT CHAMBER OVERLAY ===
	_end_overlay = ColorRect.new()
	_end_overlay.color = Color(0.047, 0.063, 0.110, 0.62)
	_end_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_overlay.visible = false
	add_child(_end_overlay)

	var ec := CenterContainer.new()
	ec.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_overlay.add_child(ec)

	var ecard := PanelContainer.new()
	ecard.custom_minimum_size = Vector2(440, 0)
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
	_end_title.text = "Chamber Cleared"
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
	ebtns.add_theme_constant_override("separation", 10)
	ecol.add_child(ebtns)

	_end_next_btn = Button.new()
	_end_next_btn.text = "Next Chamber →"
	_style_btn(_end_next_btn, true)
	_end_next_btn.pressed.connect(func():
		_end_overlay.visible = false
		next_pressed.emit()
	)
	ebtns.add_child(_end_next_btn)

	var rep_btn := Button.new()
	rep_btn.text = "Replay"
	_style_btn(rep_btn)
	rep_btn.pressed.connect(func():
		_end_overlay.visible = false
		replay_pressed.emit()
	)
	ebtns.add_child(rep_btn)

	_build_splash_screen()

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
	s_title.text = "SHADOW SOUL"
	s_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_title.add_theme_color_override("font_color", COL_CREAM)
	s_title.add_theme_font_size_override("font_size", 36)
	s_title.modulate.a = 0.0
	col.add_child(s_title)

	var s_sub := Label.new()
	s_sub.text = "3D TEMPLE COURTYARD"
	s_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_sub.add_theme_color_override("font_color", COL_AMBER)
	s_sub.add_theme_font_size_override("font_size", 12)
	s_sub.modulate.a = 0.0
	col.add_child(s_sub)

	# Allow tapping anywhere to skip the splash immediately
	_splash_overlay.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			_dismiss_splash()
	)

	# Smooth intro animation sequence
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

func set_room_header(kicker: String, title: String, goal: String, lamp_x: float) -> void:
	_kicker_lbl.text = kicker.to_upper()
	_title_lbl.text = title
	_goal_lbl.text = goal
	_lamp_slider.set_value_no_signal(lamp_x)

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
	elif speaker == "ECHO CHIME":
		_whisper_speaker.add_theme_color_override("font_color", COL_TEAL)
	else:
		_whisper_speaker.add_theme_color_override("font_color", COL_AMBER)
	_whisper_text.text = text
	_whisper_panel.visible = true
	_whisper_timer = duration

func show_end_modal(kicker: String, title: String, body: String, next_label: String) -> void:
	_end_kicker.text = kicker.to_upper()
	_end_title.text = title
	_end_body.text = body
	_end_next_btn.text = next_label
	_end_overlay.visible = true

func hide_end_modal() -> void:
	_end_overlay.visible = false
