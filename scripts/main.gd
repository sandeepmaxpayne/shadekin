# res://scripts/main.gd
# Shadekin — 50-Level Shifting Sanctum (Godot 4.8-stable).
# Multi-storey connected 3D courtyard blocks suspended in a parallax pagoda abyss,
# including World 7 (The Converging Triad), World 8 (Apex Gauntlets / 5-block Cruciform),
# Outer Inverted Stair camera-flip transitions, Home Screen (Story Mode + post-L50 Daily Challenge).
extends Node3D

var _world_env: WorldEnvironment
var _moon_light: DirectionalLight3D
var _cam_pivot: Node3D
var _camera: Camera3D
var _abyss_root: Node3D
var _level_root: Node3D
var _hud: CourtyardHud

# Camera orbit, roll (for inverted stair flip!) & dynamic block focus
var _cam_yaw: float = 0.34
var _cam_target_yaw: float = 0.34
var _cam_pitch: float = -0.43
var _cam_roll: float = 0.0
var _cam_target_roll: float = 0.0
var _cam_dist: float = 13.8
var _cam_target_dist: float = 13.8
var _cam_focus: Vector3 = Vector3(0.0, 1.0, -0.8)
var _cam_focus_target: Vector3 = Vector3(0.0, 1.0, -0.8)
var _trauma: float = 0.0

# Level & multi-block state
var _levels: Array[Dictionary] = []
var _daily_level: Dictionary = {}
var _level: Dictionary = {}
var _block_idx: int = 0
var _block_nodes: Array[Dictionary] = []
var _connector_nodes: Array[Dictionary] = []
var _abyss_floaters: Array[Dictionary] = []
var _cur_block: Dictionary = {}
var _cur_block_node: Node3D

# Active-block dynamic refs
var _lamp_pivot: Node3D
var _lamp_orb: MeshInstance3D
var _lamp_light: SpotLight3D
var _door_left: MeshInstance3D
var _door_right: MeshInstance3D
var _door_glow_mat: StandardMaterial3D
var _sw_body_mat: StandardMaterial3D
var _sw_shadow_mat: StandardMaterial3D
var _sw_body_rune: MeshInstance3D
var _sw_shadow_rune: MeshInstance3D
var _dust_particles: CPUParticles3D
var _lure_node: Node3D
var _glare_node: Node3D
var _glare_twin_node: Node3D
var _hazard_node: Node3D
var _hazard_mat: StandardMaterial3D
var _echo_node: MeshInstance3D

# Actors
var _kira: Node3D
var _kira_pos: Vector3 = Vector3(-2.4, 0.0, 0.85)
var _kira_target: Vector3 = Vector3(-2.4, 0.0, 0.85)
var _kira_phase: float = 0.0

var _umbra: Node3D
var _umbra_eye_mat: StandardMaterial3D
var _umbra_badge: Label3D
var _umbra_pos: Vector3 = Vector3(-1.8, 0.0, -0.4)
var _umbra_wall: bool = false
var _umbra_fsm: String = "FOLLOW"
var _umbra_cd: float = 0.0
var _ribbon: MeshInstance3D
var _ribbon_mesh: ImmediateMesh

# Play state
var _started: bool = false
var _on_home: bool = true
var _is_daily: bool = false
var _daily_modifier: String = ""
var _osc_mult: float = 1.0
var _level_cleared: bool = false
var _transitioning: bool = false
var _trans_time: float = 0.0
var _trans_duration: float = 1.75
var _trans_from_idx: int = 0
var _trans_to_idx: int = 0
var _trans_from_world: Vector3 = Vector3.ZERO
var _trans_to_world: Vector3 = Vector3.ZERO
var _trans_conn_label: String = ""
var _trans_conn_type: String = ""
var _trans_roll_deg: float = 0.0
var _trans_bow_vec: Vector3 = Vector3.ZERO
var _trans_platform: MeshInstance3D

var _lamp_x: float = -1.0
var _lamp_target_x: float = -1.0
var _lamp_swing: float = 0.0
var _lamp_swing_vel: float = 0.0

var _lure_pos: Vector3 = Vector3.ZERO
var _lure_safe: bool = false
var _lure_sated: bool = false
var _glare_x: float = -2.6
var _glare_dir: float = 1.0
var _glare_twin_x: float = 2.6
var _glare_twin_dir: float = -1.0
var _glare_cd: float = 0.0
var _resist_cd: float = 0.0
var _hazard_cd: float = 0.0
var _hazard_off_timer: float = 0.0
var _hazard_suppress_charge: float = 0.0
var _hazard_rearm_cd: float = 0.0
var _echo_collected: bool = false

var _sw_body_active: bool = false
var _sw_shadow_active: bool = false
var _hold_door_timer: float = 0.0

var _block_elapsed: float = 0.0
var _hint_unlocked: bool = false
var _hint_refresh_t: float = 0.0
var _hint_beacon: MeshInstance3D = null
var _exit_walking: bool = false
var _exit_walk_t: float = 0.0
var _exit_walk_dur: float = 1.55
var _exit_walk_start: Vector3 = Vector3.ZERO
var _exit_pending_modal: Dictionary = {}
var _teleport_beam: Node3D = null
var _teleporting: bool = false
var _fast_respawn: bool = false

var _dragging_mode: String = ""
var _last_ptr: Vector2 = Vector2.ZERO
var _sim_time: float = 0.0

func _ready() -> void:
	_levels = CourtyardData.get_levels()
	_daily_level = CourtyardData.build_daily_challenge(_levels)
	_setup_env()
	_setup_camera()
	_abyss_root = Node3D.new()
	add_child(_abyss_root)
	_build_parallax_abyss()
	_level_root = Node3D.new()
	add_child(_level_root)
	_build_hud()
	_hud.populate_levels(_levels, _daily_level)
	# Preview Level 1 (or L50 if unlocked) softly behind the Home Screen!
	_load_level_dict(_levels[GameState.get_next_story_index()], GameState.get_next_story_index(), false)
	_on_home = true
	_started = false
	_hud.show_home_screen()

func _setup_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.072, 0.098, 0.168)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.38, 0.46, 0.68)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.58
	env.glow_strength = 0.85
	env.glow_bloom = 0.18
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.14
	env.fog_enabled = true
	env.fog_light_color = Color(0.105, 0.142, 0.240)
	env.fog_density = 0.013

	_world_env = WorldEnvironment.new()
	_world_env.environment = env
	add_child(_world_env)

	_moon_light = DirectionalLight3D.new()
	_moon_light.light_color = Color(0.68, 0.78, 1.0)
	_moon_light.light_energy = 0.64
	_moon_light.shadow_enabled = false
	_moon_light.rotation_degrees = Vector3(-40.0, 30.0, 0.0)
	add_child(_moon_light)

func _setup_camera() -> void:
	_cam_pivot = Node3D.new()
	_cam_pivot.position = _cam_focus
	add_child(_cam_pivot)

	_camera = Camera3D.new()
	_camera.fov = 42.0
	_camera.far = 260.0
	_camera.current = true
	_cam_pivot.add_child(_camera)

func _build_hud() -> void:
	_hud = CourtyardHud.new()
	_hud.story_pressed.connect(func():
		_on_home = false
		_started = true
		AdaptiveMusic.set_track("prologue_belfry_drift")
		var start_idx := GameState.get_next_story_index()
		_load_level(start_idx)
	)
	_hud.daily_pressed.connect(func():
		if not GameState.is_level_50_completed():
			return
		_on_home = false
		_started = true
		AdaptiveMusic.set_track("prologue_belfry_drift")
		_daily_level = CourtyardData.build_daily_challenge(_levels)
		GameState.active_daily = _daily_level
		GameState.reset_for_daily()
		_load_level_dict(_daily_level, GameState.room_index, true)
	)
	_hud.home_pressed.connect(func():
		_on_home = true
		_started = false
		_transitioning = false
		_exit_walking = false
		_hud.refresh_home_screen()
	)
	_hud.next_pressed.connect(func():
		if _is_daily:
			_on_home = true
			_started = false
			_hud.show_home_screen()
		elif GameState.room_index >= _levels.size() - 1:
			GameState.reset_run()
			_load_level(0)
		else:
			var next_idx := GameState.room_index + 1
			var next_lvl_num := next_idx + 1
			if not GameState.is_level_unlocked(next_lvl_num):
				_hud.refresh_level_badges()
				_whisper("SANCTUM", "Clear L%02d first to unlock the next 5 levels." % GameState.get_gate_level_for_batch(GameState.get_batch_number(next_lvl_num)), 4.0)
				return
			_load_level(next_idx)
	)
	_hud.replay_pressed.connect(func():
		if _is_daily:
			GameState.reset_for_daily()
			_load_level_dict(_daily_level, GameState.room_index, true)
		else:
			_load_level(GameState.room_index)
	)
	_hud.reset_pressed.connect(func():
		if _is_daily:
			GameState.reset_for_daily()
			_load_level_dict(_daily_level, GameState.room_index, true)
		else:
			_load_level(GameState.room_index)
	)
	_hud.level_selected.connect(func(idx: int):
		var target_lvl_num := idx + 1
		if not GameState.is_level_unlocked(target_lvl_num):
			_whisper("SANCTUM", "Locked — %s to unlock L%02d." % [GameState.get_lock_reason(target_lvl_num), target_lvl_num], 3.8)
			return
		_on_home = false
		_started = true
		AdaptiveMusic.set_track("prologue_belfry_drift")
		_load_level(idx)
	)
	_hud.audio_toggled.connect(func():
		GameState.muted = not GameState.muted
		GameState.save_progress()
		_hud.set_audio_label(GameState.muted)
	)
	_hud.lamp_slider_changed.connect(func(v: float): _lamp_target_x = clampf(v, -3.6, 3.6))
	_hud.cam_orbit_pressed.connect(func(d: int): _cam_target_yaw = clampf(_cam_target_yaw + float(d) * 0.34, -0.92, 0.92))
	_hud.cam_center_pressed.connect(func():
		_cam_target_yaw = -0.28 if (_block_idx % 2 == 1) else 0.32
		_cam_target_dist = 13.8
		_cam_target_roll = 0.0
	)
	_hud.hint_pressed.connect(func(): _toggle_hint_panel())
	add_child(_hud)
	_hud.set_audio_label(GameState.muted)
	GameState.trust_changed.connect(func(v: int): _hud.set_trust(v))
	GameState.progress_changed.connect(func():
		_daily_level = CourtyardData.build_daily_challenge(_levels)
		_hud.populate_levels(_levels, _daily_level)
	)

func _build_hint_state_dict() -> Dictionary:
	return {
		"lure_safe": _lure_safe,
		"sw_body_active": _sw_body_active,
		"trust": GameState.trust,
		"echo_collected": _echo_collected,
	}

func _toggle_hint_panel() -> void:
	if not _hint_unlocked or _cur_block.is_empty():
		return
	if _hud.is_hint_panel_open():
		_hud.hide_hint_panel()
	else:
		var hd := CourtyardData.get_block_hint(_level, _block_idx, _build_hint_state_dict())
		_hud.show_hint_panel(hd)
		if _hint_beacon != null:
			_hint_beacon.visible = true

func _whisper(speaker: String, text: String, dur: float = 4.4) -> void:
	if _is_daily and _daily_modifier == "SILENT_COMPANION" and speaker != "ECHO CHIME" and speaker != "DAILY":
		return
	_hud.show_whisper(speaker, text, dur)

func _mat(col: Color, rough: float = 0.84, metallic: float = 0.06, emit_col: Color = Color(0, 0, 0), emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metallic
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_e
	return m

func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, shadow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _build_parallax_abyss() -> void:
	var tower_mat := _mat(Color(0.11, 0.14, 0.24), 0.92, 0.04)
	var trim_mat := _mat(Color(0.20, 0.18, 0.24), 0.85, 0.12)
	var lantern_mat := _mat(Color(1.0, 0.82, 0.45), 0.2, 0.0, Color(0.96, 0.72, 0.34), 1.6)

	var positions := [
		Vector3(-28, -10, -30), Vector3(-14, -18, -36), Vector3(4, -12, -38),
		Vector3(24, -8, -32), Vector3(34, -16, -24), Vector3(-32, 6, -22),
		Vector3(32, 12, -26), Vector3(-18, 16, -34), Vector3(16, 18, -40),
	]
	for i in range(positions.size()):
		var t_root := Node3D.new()
		t_root.position = positions[i]
		var w := 4.5 + float(i % 3) * 1.5
		var h := 16.0 + float((i * 7) % 10)
		_add_box(t_root, Vector3(0, 0, 0), Vector3(w, h, w), tower_mat)
		for tier in range(3):
			var ty := h * 0.5 - float(tier) * 4.6
			_add_box(t_root, Vector3(0, ty, 0), Vector3(w + 1.9, 0.45, w + 1.9), trim_mat)
		_add_box(t_root, Vector3(0, h * 0.32, w * 0.5 + 0.15), Vector3(0.45, 0.72, 0.25), lantern_mat)
		_abyss_root.add_child(t_root)
		_abyss_floaters.append({
			"node": t_root,
			"base_pos": positions[i],
			"phase": float(i) * 1.15,
			"amp": 0.7 + float(i % 3) * 0.38,
			"spd": 0.28 + float(i % 4) * 0.08,
		})

func _load_level(idx: int) -> void:
	if _levels.is_empty():
		return
	var clamped := clampi(idx, 0, _levels.size() - 1)
	_load_level_dict(_levels[clamped], clamped, false)

func _load_level_dict(lvl_dict: Dictionary, story_idx: int, is_daily: bool) -> void:
	_is_daily = is_daily
	GameState.play_mode = "daily" if is_daily else "story"
	if not is_daily:
		GameState.room_index = clampi(story_idx, 0, _levels.size() - 1)
	GameState.block_index = 0
	_level = lvl_dict
	_daily_modifier = str(_level.get("daily_modifier", "")) if is_daily else ""
	_osc_mult = float(_level.get("osc_multiplier", 1.0)) if is_daily else 1.0

	for c in _level_root.get_children():
		c.queue_free()
	_block_nodes.clear()
	_connector_nodes.clear()
	_trans_platform = null
	_hint_beacon = null
	_block_elapsed = 0.0
	_hint_unlocked = false
	if _hud != null:
		_hud.set_hint_available(false)

	_level_cleared = false
	_transitioning = false
	_exit_walking = false
	_exit_walk_t = 0.0
	_exit_pending_modal = {}
	_trans_time = 0.0
	_block_idx = 0
	_cam_roll = 0.0
	_cam_target_roll = 0.0

	var pal := CourtyardData.get_palette(int(_level["world"]))
	_world_env.environment.background_color = pal["sky"]
	_world_env.environment.fog_light_color = pal["fog"]
	_world_env.environment.ambient_light_color = pal["ambient"]
	_moon_light.light_color = pal["moon"]

	var blocks: Array = _level["blocks"]
	var by_id: Dictionary = {}
	var obs_list: Array = _level.get("deadly_obstacles", [])

	for i in range(blocks.size()):
		var b: Dictionary = blocks[i]
		var rec := _build_block(b, i, pal, obs_list)
		_block_nodes.append(rec)
		by_id[str(b["id"])] = rec

	for conn in _level["connectors"]:
		var from_id := str(conn["from_block"])
		var to_id := str(conn["to_block"])
		if by_id.has(from_id) and by_id.has(to_id):
			_connector_nodes.append(_build_connector(conn, by_id[from_id], by_id[to_id], pal))

	_build_actors()
	_activate_block(0, true)
	_hud.refresh_level_badges()

func _build_block(b: Dictionary, idx: int, pal: Dictionary, obs_list: Array) -> Dictionary:
	var root := Node3D.new()
	var origin: Vector3 = b["origin"]
	root.position = origin
	_level_root.add_child(root)

	var w_num := int(_level["world"])
	var stone_a := VisualFactory.make_stone_material("w%d_fa" % w_num, pal["stone_a"], 11 + w_num, 2, 2, Vector3(1.0, 1.0, 1.0))
	var stone_b := VisualFactory.make_stone_material("w%d_fb" % w_num, pal["stone_b"], 29 + w_num, 2, 2, Vector3(1.0, 1.0, 1.0))
	var wall_mat := VisualFactory.make_stone_material("w%d_wall" % w_num, pal["wall"], 47 + w_num, 5, 4, Vector3(2.2, 1.2, 1.0))
	var trim_mat := VisualFactory.make_stone_material("w%d_trim" % w_num, pal["trim"], 63 + w_num, 2, 3, Vector3(1.4, 1.0, 1.0))
	var dark_stone := VisualFactory.make_stone_material("w%d_dark" % w_num, Color(0.28, 0.27, 0.32), 81 + w_num, 3, 4, Vector3(2.0, 1.0, 1.0))
	var accent_col: Color = pal["accent"]
	var brass_mat := _mat(Color(0.84, 0.62, 0.28), 0.28, 0.86)
	var iron_mat := _mat(Color(0.20, 0.21, 0.25), 0.48, 0.72)
	var moss_mat := _mat(Color(0.20, 0.34, 0.22), 0.94, 0.0)
	var is_shifting := str(b["shift_mode"]) != "ANCHORED"
	var is_converge := str(b["shift_mode"]).begins_with("CONVERGE")

	# 1. Floating Infinity Castle underside & stepped stone plinth
	_add_box(root, Vector3(0.0, -0.56, -0.2), Vector3(CourtyardData.BLOCK_W + 0.6, 1.06, CourtyardData.BLOCK_D + 0.65), dark_stone)
	var under_col := Color(0.92, 0.42, 0.52) if is_converge else (Color(0.65, 0.54, 0.98) if is_shifting else accent_col)
	var rail_trim_mat := _mat(under_col, 0.36, 0.25, under_col, 0.85 if is_shifting else 0.32)
	_add_box(root, Vector3(0.0, -1.14, -0.2), Vector3(CourtyardData.BLOCK_W - 0.5, 0.14, CourtyardData.BLOCK_D - 0.35), rail_trim_mat)
	# Subtle corner bevel trim skirt
	_add_box(root, Vector3(0.0, -0.02, CourtyardData.BLOCK_D * 0.5 + 0.08), Vector3(CourtyardData.BLOCK_W + 0.7, 0.16, 0.26), trim_mat)

	var tw := CourtyardData.BLOCK_W / 7.0
	var td := CourtyardData.BLOCK_D / 5.0
	for rz in range(5):
		for cx in range(7):
			var px := -CourtyardData.BLOCK_W * 0.5 + (float(cx) + 0.5) * tw
			var pz := -CourtyardData.BLOCK_D * 0.5 + (float(rz) + 0.5) * td
			_add_box(root, Vector3(px, 0.01, pz), Vector3(tw - 0.035, 0.05, td - 0.035), stone_a if (cx + rz) % 2 == 0 else stone_b)

	# 2. Carved masonry back wall + pilasters + stepped pagoda roof eaves + arched mullioned windows
	_add_box(root, Vector3(0.0, 1.98, CourtyardData.WALL_Z - 0.36), Vector3(CourtyardData.BLOCK_W + 0.55, CourtyardData.WALL_H, 0.72), wall_mat)
	for px in [-3.98, -1.46, 1.46, 3.98]:
		_add_box(root, Vector3(px, 2.08, CourtyardData.WALL_Z + 0.08), Vector3(0.54, 4.18, 0.30), trim_mat)
		_add_box(root, Vector3(px, 0.18, CourtyardData.WALL_Z + 0.12), Vector3(0.66, 0.34, 0.38), trim_mat)
		_add_box(root, Vector3(px, 4.18, CourtyardData.WALL_Z + 0.04), Vector3(0.74, 0.22, 0.50), trim_mat)
	# Stepped pagoda eaves
	_add_box(root, Vector3(0.0, 4.00, CourtyardData.WALL_Z - 0.24), Vector3(CourtyardData.BLOCK_W + 1.0, 0.22, 1.15), trim_mat)
	_add_box(root, Vector3(0.0, 4.24, CourtyardData.WALL_Z - 0.12), Vector3(CourtyardData.BLOCK_W + 1.45, 0.16, 1.45), dark_stone)
	_add_box(root, Vector3(0.0, 4.42, CourtyardData.WALL_Z - 0.22), Vector3(CourtyardData.BLOCK_W + 0.9, 0.14, 1.02), brass_mat)

	# Arched twilight windows with dark mullions & soft glow
	var win_mat := _mat(accent_col.darkened(0.18), 0.2, 0.05, accent_col, 0.95)
	for wx in [-2.72, 2.72]:
		_add_box(root, Vector3(wx, 2.48, CourtyardData.WALL_Z + 0.02), Vector3(1.12, 1.66, 0.10), iron_mat)
		_add_box(root, Vector3(wx, 2.48, CourtyardData.WALL_Z + 0.05), Vector3(0.94, 1.46, 0.06), win_mat)
		# Mullion crossbars
		_add_box(root, Vector3(wx, 2.48, CourtyardData.WALL_Z + 0.09), Vector3(0.06, 1.48, 0.05), iron_mat)
		_add_box(root, Vector3(wx, 2.52, CourtyardData.WALL_Z + 0.09), Vector3(0.96, 0.06, 0.05), iron_mat)
		# Arched sill & lintel
		_add_box(root, Vector3(wx, 1.64, CourtyardData.WALL_Z + 0.12), Vector3(1.26, 0.14, 0.22), trim_mat)
		_add_box(root, Vector3(wx, 3.36, CourtyardData.WALL_Z + 0.10), Vector3(1.26, 0.16, 0.22), trim_mat)

	# Stepped ruined side walls + mossy vine clusters
	_add_box(root, Vector3(-CourtyardData.BLOCK_W * 0.5 - 0.22, 1.30, -1.8), Vector3(0.46, 2.6, 3.1), wall_mat)
	_add_box(root, Vector3(-CourtyardData.BLOCK_W * 0.5 - 0.22, 0.65, 0.65), Vector3(0.46, 1.3, 2.0), wall_mat)
	_add_box(root, Vector3(CourtyardData.BLOCK_W * 0.5 + 0.22, 1.08, -2.0), Vector3(0.46, 2.16, 2.7), wall_mat)
	_add_box(root, Vector3(CourtyardData.BLOCK_W * 0.5 + 0.22, 0.48, 0.6), Vector3(0.46, 0.96, 2.5), wall_mat)
	# Subtle moss/vine clusters
	for vpos in [Vector3(-4.18, 2.5, -2.6), Vector3(-4.18, 1.7, -1.2), Vector3(4.18, 2.1, -2.9), Vector3(-3.75, 3.55, CourtyardData.WALL_Z + 0.22), Vector3(3.65, 3.25, CourtyardData.WALL_Z + 0.22)]:
		_add_box(root, vpos, Vector3(0.28, 0.55, 0.22), moss_mat)

	# Corner stone braziers with glowing warm embers
	var ember_mat := _mat(Color(1.0, 0.78, 0.42), 0.2, 0.0, Color(1.0, 0.58, 0.18), 2.8)
	for bx in [-3.88, 3.88]:
		var bz := CourtyardData.WALL_Z + 0.85
		_add_box(root, Vector3(bx, 0.42, bz), Vector3(0.46, 0.84, 0.46), trim_mat)
		_add_box(root, Vector3(bx, 0.88, bz), Vector3(0.58, 0.16, 0.58), iron_mat)
		var em := MeshInstance3D.new()
		var esm := SphereMesh.new()
		esm.radius = 0.16
		esm.height = 0.24
		em.mesh = esm
		em.position = Vector3(bx, 1.02, bz)
		em.material_override = ember_mat
		root.add_child(em)

	# 3. Carved Shoji Portal OR Temple Dawn Door
	var is_gate := bool(b["is_gate_block"])
	var has_shoji := bool(b["shoji_portal"]) and not is_gate
	_add_box(root, Vector3(0.0, 1.34, CourtyardData.WALL_Z + 0.04), Vector3(2.18, 2.74, 0.18), brass_mat)
	_add_box(root, Vector3(0.0, 2.78, CourtyardData.WALL_Z + 0.12), Vector3(2.44, 0.18, 0.30), trim_mat)
	var d_glow_mat := _mat(Color(0.20, 0.25, 0.36), 0.35, 0.0, Color(0.18, 0.77, 0.71) if has_shoji else Color(1.0, 0.76, 0.38), 0.32)
	_add_box(root, Vector3(0.0, 1.26, CourtyardData.WALL_Z + 0.06), Vector3(1.68, 2.48, 0.08), d_glow_mat)
	var leaf_col := Color(0.92, 0.86, 0.74) if has_shoji else Color(0.32, 0.25, 0.20)
	var leaf_mat := VisualFactory.make_door_material(leaf_col, has_shoji)
	var d_left := _add_box(root, Vector3(-0.42, 1.26, CourtyardData.WALL_Z + 0.12), Vector3(0.82, 2.46, 0.10), leaf_mat)
	var d_right := _add_box(root, Vector3(0.42, 1.26, CourtyardData.WALL_Z + 0.12), Vector3(0.82, 2.46, 0.10), leaf_mat)

	var sign_lbl := Label3D.new()
	sign_lbl.position = Vector3(0.0, 3.16, CourtyardData.WALL_Z + 0.24)
	var role_txt := str(b.get("role", ""))
	sign_lbl.text = "%s · %s" % [str(b["id"]), "EXIT GATE" if is_gate else (role_txt.replace("_", " ") if not role_txt.is_empty() else "BRIDGE GATE")]
	sign_lbl.font_size = 30
	sign_lbl.pixel_size = 0.006
	sign_lbl.modulate = Color(0.98, 0.84, 0.52) if is_gate else Color(0.55, 0.94, 0.90)
	root.add_child(sign_lbl)

	# 4. Switches with glowing concentric procedural rune seals!
	var sw_b_mat := _mat(Color(0.96, 0.72, 0.34, 0.90), 0.35, 0.28, Color(0.96, 0.72, 0.34), 0.45)
	var sb_pos: Vector3 = b["sw_body"]
	_add_box(root, Vector3(sb_pos.x, 0.05, sb_pos.z), Vector3(1.32, 0.07, 1.32), sw_b_mat)
	var sw_b_rune := MeshInstance3D.new()
	var bqm := QuadMesh.new()
	bqm.size = Vector2(1.55, 1.55)
	sw_b_rune.mesh = bqm
	sw_b_rune.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	sw_b_rune.position = Vector3(sb_pos.x, 0.10, sb_pos.z)
	sw_b_rune.material_override = VisualFactory.make_rune_material(Color(1.0, 0.78, 0.36), 1.4)
	root.add_child(sw_b_rune)

	var sw_s_mat := _mat(Color(0.46, 0.54, 0.96), 0.35, 0.25, Color(0.54, 0.62, 1.0), 0.65)
	var ss_pos: Vector3 = b["sw_shadow"]
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.40
	tm.outer_radius = 0.55
	ring.mesh = tm
	ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	ring.position = Vector3(ss_pos.x, ss_pos.y, CourtyardData.WALL_Z + 0.08)
	ring.material_override = sw_s_mat
	root.add_child(ring)

	var sw_s_rune := MeshInstance3D.new()
	var sqm := QuadMesh.new()
	sqm.size = Vector2(1.48, 1.48)
	sw_s_rune.mesh = sqm
	sw_s_rune.position = Vector3(ss_pos.x, ss_pos.y, CourtyardData.WALL_Z + 0.11)
	sw_s_rune.material_override = VisualFactory.make_rune_material(Color(0.68, 0.58, 1.0), 1.8)
	root.add_child(sw_s_rune)

	# 5. Overhead brass rail & detailed swinging Amber Lantern cage + volumetric beam cone
	_add_box(root, Vector3(-3.75, 1.15, CourtyardData.LAMP_Z), Vector3(0.20, 2.30, 0.20), brass_mat)
	_add_box(root, Vector3(3.75, 1.15, CourtyardData.LAMP_Z), Vector3(0.20, 2.30, 0.20), brass_mat)
	_add_box(root, Vector3(0.0, 2.30, CourtyardData.LAMP_Z), Vector3(7.7, 0.09, 0.09), brass_mat)

	var lp := Node3D.new()
	lp.position = Vector3(float(b["lamp_start"]), 2.30, CourtyardData.LAMP_Z)
	root.add_child(lp)
	_add_box(lp, Vector3(0.0, -0.20, 0.0), Vector3(0.04, 0.40, 0.04), iron_mat)
	# Lantern brass cap & base
	_add_box(lp, Vector3(0.0, -0.32, 0.0), Vector3(0.42, 0.07, 0.42), brass_mat)
	_add_box(lp, Vector3(0.0, -0.62, 0.0), Vector3(0.36, 0.06, 0.36), brass_mat)
	for sx in [-0.16, 0.16]:
		for sz in [-0.16, 0.16]:
			_add_box(lp, Vector3(sx, -0.47, sz), Vector3(0.03, 0.30, 0.03), iron_mat)

	var lo := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.30
	lo.mesh = sm
	lo.position = Vector3(0.0, -0.47, 0.0)
	lo.material_override = _mat(Color(1.0, 0.94, 0.72), 0.15, 0.0, Color(1.0, 0.78, 0.36), 3.4)
	lp.add_child(lo)

	var ll := SpotLight3D.new()
	ll.light_color = Color(1.0, 0.79, 0.46)
	ll.light_energy = 12.5 if idx == 0 else 4.8
	ll.spot_range = 17.5
	ll.spot_angle = 64.0
	ll.spot_attenuation = 0.95
	ll.shadow_enabled = (idx == 0)
	ll.position = Vector3(0.0, -0.47, 0.0)
	lp.add_child(ll)

	# Volumetric additive golden light cone hanging under the lantern
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22
	cm.bottom_radius = 1.85
	cm.height = 2.65
	cm.cap_top = false
	cm.cap_bottom = false
	cone.mesh = cm
	cone.position = Vector3(0.0, -1.78, 0.0)
	cone.material_override = VisualFactory.make_cone_material(Color(1.0, 0.78, 0.38), 0.20 if idx == 0 else 0.09)
	lp.add_child(cone)

	# 6. Optional Chime Lure + Safe Alcove with teal glow rune
	var lure_n: Node3D = null
	if bool(b["has_lure"]):
		var sa: Vector3 = b["safe_alcove"]
		var sa_mat := _mat(Color(0.18, 0.77, 0.71), 0.45, 0.0, Color(0.18, 0.77, 0.71), 0.45)
		_add_box(root, Vector3(sa.x, 0.04, sa.z), Vector3(1.58, 0.05, 1.48), sa_mat)
		var sa_rune := MeshInstance3D.new()
		var rqm := QuadMesh.new()
		rqm.size = Vector2(1.45, 1.45)
		sa_rune.mesh = rqm
		sa_rune.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		sa_rune.position = Vector3(sa.x, 0.09, sa.z)
		sa_rune.material_override = VisualFactory.make_rune_material(Color(0.24, 0.92, 0.86), 1.4)
		root.add_child(sa_rune)

		lure_n = Node3D.new()
		lure_n.position = b["lure_start"]
		var lm := MeshInstance3D.new()
		var ls := SphereMesh.new()
		ls.radius = 0.23
		ls.height = 0.46
		lm.mesh = ls
		lm.material_override = _mat(Color(0.48, 0.98, 0.94), 0.15, 0.1, Color(0.18, 0.84, 0.78), 2.8)
		lure_n.add_child(lm)
		var lure_light := OmniLight3D.new()
		lure_light.light_color = Color(0.24, 0.94, 0.88)
		lure_light.light_energy = 1.8
		lure_light.omni_range = 3.8
		lure_n.add_child(lure_light)
		root.add_child(lure_n)

	# 7. Carved Stone Pillar & Volumetric Sweeping Moonwell Glare
	if bool(b["has_pillar"]):
		var p_pos: Vector3 = b["pillar_pos"]
		var p_sz: Vector3 = b["pillar_size"]
		var p_mat := VisualFactory.make_stone_material("w%d_pillar" % w_num, pal["stone_b"].darkened(0.12), 95 + w_num, 5, 2, Vector3(1.0, 1.5, 1.0))
		_add_box(root, p_pos, p_sz, p_mat, true)
		_add_box(root, Vector3(p_pos.x, 0.12, p_pos.z), Vector3(p_sz.x + 0.26, 0.24, p_sz.z + 0.26), trim_mat)
		_add_box(root, Vector3(p_pos.x, p_sz.y + 0.12, p_pos.z), Vector3(p_sz.x + 0.30, 0.26, p_sz.z + 0.30), trim_mat)

	var glare_n: Node3D = null
	var glare_twin_n: Node3D = null
	var want_glare := bool(b["has_glare"]) or (_is_daily and _daily_modifier == "GLARE_STORM")
	if want_glare:
		var beam_w := 1.25 if (_is_daily and _daily_modifier == "GLARE_STORM") else 2.0
		glare_n = Node3D.new()
		glare_n.position = Vector3(-2.6, 0.0, -2.65)
		var g_mat := VisualFactory.make_cone_material(Color(0.36, 0.66, 1.0), 0.34)
		_add_box(glare_n, Vector3(0.0, 1.65, -0.68), Vector3(beam_w, 3.3, 0.08), g_mat)
		_add_box(glare_n, Vector3(0.0, 0.06, 0.0), Vector3(beam_w, 0.04, 1.5), g_mat)
		root.add_child(glare_n)
		if _is_daily and _daily_modifier == "GLARE_STORM":
			glare_twin_n = Node3D.new()
			glare_twin_n.position = Vector3(2.6, 0.0, -2.65)
			_add_box(glare_twin_n, Vector3(0.0, 1.65, -0.68), Vector3(beam_w, 3.3, 0.08), g_mat)
			_add_box(glare_twin_n, Vector3(0.0, 0.06, 0.0), Vector3(beam_w, 0.04, 1.5), g_mat)
			root.add_child(glare_twin_n)

	# 8. Deadly obstacle hazard marker for Worlds 7–8 & Daily Challenge
	var hazard_n: Node3D = null
	var hazard_m: StandardMaterial3D = null
	if not obs_list.is_empty():
		hazard_n = Node3D.new()
		hazard_n.position = Vector3(0.0, 0.09, -0.85)
		hazard_m = _mat(Color(0.95, 0.34, 0.46, 0.52), 0.2, 0.0, Color(0.98, 0.30, 0.44), 2.4)
		hazard_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_add_box(hazard_n, Vector3(0.0, 0.0, 0.0), Vector3(CourtyardData.BLOCK_W * 0.72, 0.06, 0.30), hazard_m)
		root.add_child(hazard_n)

	# 9. Optional Echo Chime with teal point light
	var echo_n: MeshInstance3D = null
	if bool(b["has_echo"]):
		echo_n = MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.21
		es.height = 0.46
		es.radial_segments = 4
		es.rings = 1
		echo_n.mesh = es
		echo_n.position = b["echo_pos"]
		echo_n.material_override = _mat(Color(0.55, 1.0, 0.96), 0.1, 0.0, Color(0.18, 0.86, 0.78), 3.0)
		var elight := OmniLight3D.new()
		elight.light_color = Color(0.32, 0.98, 0.90)
		elight.light_energy = 1.6
		elight.omni_range = 3.2
		echo_n.add_child(elight)
		root.add_child(echo_n)

	# Soft atmospheric depth-fade shroud shown on non-active outer floors (e.g. B2–B5 in L50)
	var shroud_mat := StandardMaterial3D.new()
	shroud_mat.albedo_color = Color(0.05, 0.06, 0.12, 0.54)
	shroud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shroud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shroud_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shroud_mat.cull_mode = BaseMaterial3D.CULL_BACK
	var depth_shroud := MeshInstance3D.new()
	var shm := BoxMesh.new()
	shm.size = Vector3(CourtyardData.BLOCK_W + 1.6, CourtyardData.WALL_H + 1.8, CourtyardData.BLOCK_D + 1.6)
	depth_shroud.mesh = shm
	depth_shroud.position = Vector3(0.0, 1.85, -0.35)
	depth_shroud.material_override = shroud_mat
	depth_shroud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	depth_shroud.visible = (idx != 0)
	root.add_child(depth_shroud)

	return {
		"data": b,
		"root": root,
		"base_origin": origin,
		"idx": idx,
		"phase": float(idx) * 1.4,
		"cleared": false,
		"door_open": 0.0,
		"lamp_pivot": lp,
		"lamp_orb": lo,
		"lamp_light": ll,
		"lamp_cone": cone,
		"door_left": d_left,
		"door_right": d_right,
		"door_glow_mat": d_glow_mat,
		"sw_body_mat": sw_b_mat,
		"sw_shadow_mat": sw_s_mat,
		"sw_body_rune": sw_b_rune,
		"sw_shadow_rune": sw_s_rune,
		"lure_node": lure_n,
		"glare_node": glare_n,
		"glare_twin_node": glare_twin_n,
		"hazard_node": hazard_n,
		"hazard_mat": hazard_m,
		"echo_node": echo_n,
		"sign_lbl": sign_lbl,
		"depth_shroud": depth_shroud,
	}

func _build_connector(conn: Dictionary, from_rec: Dictionary, to_rec: Dictionary, _pal: Dictionary) -> Dictionary:
	var p1: Vector3 = from_rec["base_origin"]
	var p2: Vector3 = to_rec["base_origin"]
	var ctype := str(conn["type"])
	var is_lift := ctype.begins_with("LIFT")
	var is_inverted := bool(conn.get("inverted_outer", false)) or ctype == "OUTER_INVERTED_STAIR"

	var c_root := Node3D.new()
	_level_root.add_child(c_root)

	# Match the temple palette: weathered slate/obsidian stone steps + warm brass/amber edge trim
	var mat := _mat(Color(0.22, 0.23, 0.28), 0.72, 0.18, Color(0.16, 0.18, 0.24), 0.08)
	var brass_col := Color(0.84, 0.62, 0.28)
	var rail_mat := _mat(brass_col, 0.32, 0.78, brass_col, 0.14)

	# Snap stairs strictly to the exterior back-left or back-right corners (never the foreground +Z)
	var delta := p2 - p1
	var is_vertical := absf(delta.y) >= absf(delta.x)
	var start_anchor: Vector3
	var end_anchor: Vector3
	var bow_vec: Vector3
	if is_vertical or is_inverted:
		var side_sign: float = -1.0 if (p1.x + p2.x) < -0.2 else (1.0 if (p1.x + p2.x) > 0.2 else (-1.0 if int(from_rec["idx"]) % 2 == 0 else 1.0))
		var edge_x: float = side_sign * (CourtyardData.BLOCK_W * 0.5 + 0.95)
		var edge_z: float = CourtyardData.WALL_Z - 1.15
		start_anchor = p1 + Vector3(edge_x, 0.0, edge_z)
		end_anchor = p2 + Vector3(edge_x, 0.0, edge_z)
		bow_vec = Vector3(side_sign * 0.95, 0.0, -0.75)
	else:
		var dir_x: float = signf(delta.x) if absf(delta.x) > 0.01 else 1.0
		var edge_z: float = CourtyardData.WALL_Z - 0.95
		start_anchor = p1 + Vector3(dir_x * (CourtyardData.BLOCK_W * 0.5 + 0.35), 0.0, edge_z)
		end_anchor = p2 + Vector3(-dir_x * (CourtyardData.BLOCK_W * 0.5 + 0.35), 0.0, edge_z)
		bow_vec = Vector3(0.0, 0.0, -0.65)

	var steps := 12 if is_inverted else 10
	for i in range(steps):
		var t := float(i + 0.5) / float(steps)
		var arc := sin(t * PI)
		var pos := start_anchor.lerp(end_anchor, t) + bow_vec * arc + Vector3(0.0, -0.05, 0.0)
		var step_w := 1.35 if is_lift else 1.75
		var step_h := 0.14 if is_lift else 0.20
		var step_d := 0.72 if is_lift else 1.02
		var mi := _add_box(c_root, pos, Vector3(step_w, step_h, step_d), mat)
		var trim := _add_box(c_root, pos + Vector3(0.0, step_h * 0.5 + 0.015, step_d * 0.42), Vector3(step_w + 0.06, 0.04, 0.10), rail_mat)
		if is_lift:
			var show_lift_step := (i == 0 or i == steps - 1)
			mi.visible = show_lift_step
			trim.visible = show_lift_step

	# No floating guide/connecting line between floors (kept invisible per user request)

	var mid := start_anchor.lerp(end_anchor, 0.5) + bow_vec * 0.85
	var lbl := Label3D.new()
	lbl.position = mid + Vector3(0.0, 0.95, 0.0)
	lbl.text = str(conn["label"])
	lbl.font_size = 28
	lbl.pixel_size = 0.0055
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(0.45, 0.94, 0.88)
	lbl.outline_modulate = Color(0.05, 0.07, 0.12, 0.9)
	lbl.outline_size = 6
	lbl.visible = false
	c_root.add_child(lbl)

	return {
		"data": conn,
		"root": c_root,
		"mat": mat,
		"rail_mat": rail_mat,
		"lbl": lbl,
		"start_anchor": start_anchor,
		"end_anchor": end_anchor,
		"bow_vec": bow_vec,
		"from_id": str(conn["from_block"]),
		"to_id": str(conn["to_block"]),
		"inverted_outer": is_inverted,
		"roll_deg": float(conn.get("roll_deg", 0.0)),
	}

func _build_actors() -> void:
	_kira = Node3D.new()
	# Boots
	var boot_mat := _mat(Color(0.20, 0.16, 0.14), 0.85, 0.05)
	for bx in [-0.11, 0.11]:
		_add_box(_kira, Vector3(bx, 0.09, 0.02), Vector3(0.12, 0.18, 0.18), boot_mat)

	# Layered ochre-amber traveler cloak
	var cloak := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.34
	cm.height = 0.92
	cloak.mesh = cm
	cloak.position = Vector3(0.0, 0.54, 0.0)
	cloak.material_override = _mat(Color(0.86, 0.52, 0.19), 0.72, 0.04)
	cloak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_kira.add_child(cloak)

	# Cream scarf collar
	var scarf := MeshInstance3D.new()
	var scm := TorusMesh.new()
	scm.inner_radius = 0.12
	scm.outer_radius = 0.21
	scarf.mesh = scm
	scarf.position = Vector3(0.0, 1.00, 0.0)
	scarf.material_override = _mat(Color(0.95, 0.88, 0.74), 0.86)
	_kira.add_child(scarf)

	# Leather explorer backpack
	var pack_mat := _mat(Color(0.42, 0.29, 0.18), 0.82, 0.08)
	_add_box(_kira, Vector3(0.0, 0.78, -0.24), Vector3(0.32, 0.40, 0.20), pack_mat)
	_add_box(_kira, Vector3(0.0, 0.96, -0.26), Vector3(0.28, 0.10, 0.14), _mat(Color(0.56, 0.38, 0.22), 0.80))

	# Head & deep-indigo hood
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.17
	hm.height = 0.34
	head.mesh = hm
	head.position = Vector3(0.0, 1.16, 0.02)
	head.material_override = _mat(Color(0.95, 0.81, 0.66), 0.65)
	_kira.add_child(head)

	var hood := MeshInstance3D.new()
	var hdm := SphereMesh.new()
	hdm.radius = 0.20
	hdm.height = 0.28
	hood.mesh = hdm
	hood.position = Vector3(0.0, 1.22, -0.02)
	hood.material_override = _mat(Color(0.18, 0.23, 0.35), 0.86)
	_kira.add_child(hood)

	# Hand lantern with warm point light
	var hand_lamp := MeshInstance3D.new()
	var hl := SphereMesh.new()
	hl.radius = 0.095
	hl.height = 0.19
	hand_lamp.mesh = hl
	hand_lamp.position = Vector3(0.38, 0.82, 0.22)
	hand_lamp.material_override = _mat(Color(1.0, 0.92, 0.66), 0.15, 0.0, Color(1.0, 0.78, 0.36), 3.2)
	_kira.add_child(hand_lamp)
	var hand_light := OmniLight3D.new()
	hand_light.light_color = Color(1.0, 0.80, 0.44)
	hand_light.light_energy = 2.2
	hand_light.omni_range = 4.2
	hand_light.position = Vector3(0.38, 0.86, 0.24)
	_kira.add_child(hand_light)
	_level_root.add_child(_kira)

	# Expressive Umbra with wisps/ears, soft halo & mood-reactive eyes
	_umbra = Node3D.new()
	var umbra_mat := _mat(Color(0.045, 0.052, 0.125), 0.92, 0.08, Color(0.28, 0.32, 0.58), 0.25)
	var body := MeshInstance3D.new()
	var bm := CapsuleMesh.new()
	bm.radius = 0.30
	bm.height = 1.02
	body.mesh = bm
	body.scale = Vector3(1.08, 1.0, 0.36)
	body.position = Vector3(0.0, 0.56, 0.0)
	body.material_override = umbra_mat
	_umbra.add_child(body)

	# Pointed shadow ears/wisps
	for ex in [-0.18, 0.18]:
		var ear := MeshInstance3D.new()
		var em := CylinderMesh.new()
		em.top_radius = 0.02
		em.bottom_radius = 0.09
		em.height = 0.26
		ear.mesh = em
		ear.position = Vector3(ex, 1.04, 0.0)
		ear.rotation_degrees = Vector3(0.0, 0.0, -18.0 if ex > 0 else 18.0)
		ear.material_override = umbra_mat
		_umbra.add_child(ear)

	# Soft translucent aura disc behind Umbra
	var aura := MeshInstance3D.new()
	var aqm := QuadMesh.new()
	aqm.size = Vector2(1.45, 1.65)
	aura.mesh = aqm
	aura.position = Vector3(0.0, 0.58, -0.06)
	var amat := StandardMaterial3D.new()
	amat.albedo_texture = VisualFactory.get_soft_glow_texture()
	amat.albedo_color = Color(0.46, 0.54, 1.0, 0.36)
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	amat.cull_mode = BaseMaterial3D.CULL_DISABLED
	aura.material_override = amat
	_umbra.add_child(aura)

	_umbra_eye_mat = _mat(Color(1.0, 0.88, 0.58), 0.1, 0.0, Color(1.0, 0.82, 0.44), 2.8)
	var es := SphereMesh.new()
	es.radius = 0.06
	es.height = 0.12
	for ex in [-0.105, 0.105]:
		var eye := MeshInstance3D.new()
		eye.mesh = es
		eye.position = Vector3(ex, 0.78, 0.12)
		eye.material_override = _umbra_eye_mat
		_umbra.add_child(eye)

	_umbra_badge = Label3D.new()
	_umbra_badge.position = Vector3(0.0, 1.38, 0.08)
	_umbra_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_umbra_badge.font_size = 34
	_umbra_badge.pixel_size = 0.005
	_umbra_badge.text = "FOLLOW"
	_umbra_badge.modulate = Color(0.92, 0.94, 1.0)
	_umbra.add_child(_umbra_badge)
	_level_root.add_child(_umbra)

	_ribbon_mesh = ImmediateMesh.new()
	_ribbon = MeshInstance3D.new()
	_ribbon.mesh = _ribbon_mesh
	_ribbon.material_override = _mat(Color(0.05, 0.06, 0.15, 0.88), 0.92, 0.0, Color(0.45, 0.52, 0.95), 0.20)
	_level_root.add_child(_ribbon)

	# Floating golden atmospheric dust motes inside the active courtyard
	_dust_particles = CPUParticles3D.new()
	_dust_particles.amount = 36
	_dust_particles.lifetime = 5.5
	_dust_particles.preprocess = 2.0
	_dust_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust_particles.emission_box_extents = Vector3(4.2, 2.2, 3.0)
	_dust_particles.position = Vector3(0.0, 2.0, -0.5)
	_dust_particles.gravity = Vector3(0.0, 0.04, 0.0)
	_dust_particles.initial_velocity_min = 0.04
	_dust_particles.initial_velocity_max = 0.14
	_dust_particles.direction = Vector3(0.2, 1.0, 0.1)
	_dust_particles.spread = 180.0
	var pqm := QuadMesh.new()
	pqm.size = Vector2(0.11, 0.11)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_texture = VisualFactory.get_soft_glow_texture()
	pmat.albedo_color = Color(1.0, 0.88, 0.56, 0.72)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pqm.material = pmat
	_dust_particles.mesh = pqm
	_level_root.add_child(_dust_particles)

	_trans_platform = _add_box(_level_root, Vector3.ZERO, Vector3(2.2, 0.18, 1.8), _mat(Color(0.84, 0.62, 0.28), 0.28, 0.78, Color(0.96, 0.72, 0.34), 1.1))
	_trans_platform.visible = false

	var tb_scene := load("res://scenes/teleport_beam.tscn") as PackedScene
	if tb_scene != null:
		_teleport_beam = tb_scene.instantiate() as Node3D
		_teleport_beam.visible = false
		_level_root.add_child(_teleport_beam)

func _activate_block(idx: int, snap_camera: bool = false) -> void:
	_block_idx = clampi(idx, 0, _block_nodes.size() - 1)
	GameState.block_index = _block_idx

	for i in range(_block_nodes.size()):
		var is_active: bool = (i == _block_idx)
		var b_rec: Dictionary = _block_nodes[i]
		var ll: SpotLight3D = b_rec["lamp_light"]
		ll.shadow_enabled = is_active
		ll.light_energy = 12.5 if is_active else 2.4
		var lc_cone: MeshInstance3D = b_rec["lamp_cone"]
		if lc_cone != null and lc_cone.material_override is StandardMaterial3D:
			(lc_cone.material_override as StandardMaterial3D).albedo_color.a = 0.22 if is_active else 0.04
		var shroud: MeshInstance3D = b_rec.get("depth_shroud", null)
		if shroud != null:
			shroud.visible = not is_active
		var b_sign: Label3D = b_rec.get("sign_lbl", null)
		if b_sign != null:
			b_sign.modulate.a = 1.0 if is_active else 0.25
		var b_rune: MeshInstance3D = b_rec.get("sw_body_rune", null)
		if b_rune != null:
			b_rune.visible = is_active
		var s_rune: MeshInstance3D = b_rec.get("sw_shadow_rune", null)
		if s_rune != null:
			s_rune.visible = is_active

	var rec: Dictionary = _block_nodes[_block_idx]
	_cur_block = rec["data"]
	_cur_block_node = rec["root"]

	# Show only the label & subtle teal edge glow on the next active connector leaving this block
	var active_id := str(_cur_block["id"])
	for c_rec in _connector_nodes:
		var is_next_conn: bool = (str(c_rec["from_id"]) == active_id)
		var c_lbl: Label3D = c_rec.get("lbl", null)
		if c_lbl != null:
			c_lbl.visible = is_next_conn
		var r_mat: StandardMaterial3D = c_rec.get("rail_mat", null)
		if r_mat != null:
			if is_next_conn:
				r_mat.albedo_color = Color(0.24, 0.86, 0.80)
				r_mat.emission = Color(0.18, 0.77, 0.71)
				r_mat.emission_energy_multiplier = 0.95
			else:
				r_mat.albedo_color = Color(0.84, 0.62, 0.28)
				r_mat.emission = Color(0.84, 0.62, 0.28)
				r_mat.emission_energy_multiplier = 0.14
		var m_mat: StandardMaterial3D = c_rec.get("mat", null)
		if m_mat != null:
			m_mat.emission_energy_multiplier = 0.16 if is_next_conn else 0.06

	_lamp_pivot = rec["lamp_pivot"]
	_lamp_orb = rec["lamp_orb"]
	_lamp_light = rec["lamp_light"]
	_door_left = rec["door_left"]
	_door_right = rec["door_right"]
	_door_glow_mat = rec["door_glow_mat"]
	_sw_body_mat = rec["sw_body_mat"]
	_sw_shadow_mat = rec["sw_shadow_mat"]
	_sw_body_rune = rec["sw_body_rune"]
	_sw_shadow_rune = rec["sw_shadow_rune"]
	_lure_node = rec["lure_node"]
	_glare_node = rec["glare_node"]
	_glare_twin_node = rec["glare_twin_node"]
	_hazard_node = rec["hazard_node"]
	_echo_node = rec["echo_node"]

	_sw_body_active = false
	_sw_shadow_active = false
	_hold_door_timer = 0.0
	_lure_safe = false
	_lure_sated = false
	_echo_collected = false
	_glare_x = -2.6
	_glare_dir = 1.0
	_glare_twin_x = 2.6
	_glare_twin_dir = -1.0
	_glare_cd = 0.0
	_resist_cd = 0.0
	_hazard_cd = 0.0
	_block_elapsed = 0.0
	_hint_unlocked = false
	_hint_refresh_t = 0.0
	if _hud != null:
		_hud.set_hint_available(false)
	if _hint_beacon != null:
		_hint_beacon.visible = false
		_reparent_actor(_hint_beacon, _cur_block_node, Vector3.ZERO)
	_umbra_fsm = "FOLLOW"
	_umbra_badge.text = "FOLLOW"

	_lamp_x = float(_cur_block["lamp_start"])
	_lamp_target_x = _lamp_x
	_lamp_swing = 0.0
	_lamp_swing_vel = 0.0

	_kira_pos = _cur_block["kira_start"]
	_kira_target = _kira_pos
	_umbra_pos = _kira_pos + Vector3(0.45, 0.0, -0.75)
	_umbra_wall = false
	if bool(_cur_block["has_lure"]):
		_lure_pos = _cur_block["lure_start"]

	_reparent_actor(_kira, _cur_block_node, _kira_pos)
	_reparent_actor(_umbra, _cur_block_node, _umbra_pos)
	_reparent_actor(_ribbon, _cur_block_node, Vector3.ZERO)
	if _dust_particles != null:
		_reparent_actor(_dust_particles, _cur_block_node, Vector3(0.0, 2.0, -0.5))

	var b_origin: Vector3 = rec["base_origin"]
	_cam_focus_target = b_origin + Vector3(0.0, 1.0, -0.6)
	_cam_target_yaw = -0.28 if (_block_idx % 2 == 1) else 0.32
	_cam_target_dist = 13.8
	_cam_target_roll = 0.0
	if snap_camera:
		_cam_focus = _cam_focus_target
		_cam_yaw = _cam_target_yaw
		_cam_dist = _cam_target_dist
		_cam_roll = 0.0

	var kicker := "%s · %s" % [str(_level["code"]), str(_level["difficulty"])] if _is_daily else "WORLD %d · %s OF 50 · %s" % [int(_level["world"]), str(_level["code"]), str(_level["difficulty"])]
	var goal := CourtyardData.get_block_goal(_level, _block_idx)
	var mod_lbl := str(_level.get("daily_modifier_label", "")) if _is_daily else ""
	_hud.set_room_header(kicker, "%s — %s" % [str(_level["title"]), str(_cur_block["label"])], goal, _lamp_x, _block_idx, int(_level["block_count"]), str(_cur_block["shift_mode"]), mod_lbl)
	_hud.set_trust(GameState.trust)

	if _block_idx == 0:
		if _is_daily:
			_whisper("DAILY", "%s — %s" % [str(_level["daily_modifier_label"]), str(_level["daily_modifier_rule"])], 5.2)
		else:
			_whisper("UMBRA", "Light anchors the shifting stone beneath us. Let's cross together.", 4.6)
	else:
		_whisper("SANCTUM", "Arrived at %s. Camera locked to current block." % str(_cur_block["label"]), 3.8)

	# Play teleport arrival effect only when spawning into a floor during active play
	var use_fast := _fast_respawn
	_fast_respawn = false
	if _teleport_beam != null and _started and not _on_home:
		_teleporting = true
		_reparent_actor(_teleport_beam, _cur_block_node, Vector3(_kira_pos.x, 0.0, _kira_pos.z))
		_teleport_beam.call("play_teleport_in", _kira, _umbra, use_fast, func():
			_teleporting = false
		)
	else:
		_teleporting = false
		if _teleport_beam != null:
			_teleport_beam.visible = false
		_kira.scale = Vector3.ONE
		_umbra.scale = Vector3.ONE

func _reparent_actor(node: Node3D, new_parent: Node3D, local_pos: Vector3) -> void:
	if node.get_parent() != new_parent:
		node.get_parent().remove_child(node)
		new_parent.add_child(node)
	node.position = local_pos

func _start_block_transition(next_idx: int) -> void:
	_transitioning = true
	_trans_time = 0.0
	_trans_from_idx = _block_idx
	_trans_to_idx = next_idx

	var from_rec: Dictionary = _block_nodes[_block_idx]
	var to_rec: Dictionary = _block_nodes[next_idx]
	_trans_from_world = from_rec["base_origin"] + Vector3(0.0, 0.25, 0.0)
	_trans_to_world = to_rec["base_origin"] + to_rec["data"]["kira_start"] + Vector3(0.0, 0.25, 0.0)

	_trans_conn_label = "Shifting Bridge"
	_trans_conn_type = "STAIR_L"
	_trans_roll_deg = 0.0
	_trans_bow_vec = Vector3(0.0, 0.0, -0.75)
	var from_id := str(from_rec["data"]["id"])
	var to_id := str(to_rec["data"]["id"])
	for c_rec in _connector_nodes:
		var c_lbl: Label3D = c_rec.get("lbl", null)
		if c_lbl != null:
			c_lbl.visible = false
		if str(c_rec["from_id"]) == from_id and str(c_rec["to_id"]) == to_id:
			_trans_conn_label = str(c_rec["data"]["label"])
			_trans_conn_type = str(c_rec["data"]["type"])
			_trans_roll_deg = float(c_rec.get("roll_deg", 0.0)) if bool(c_rec.get("inverted_outer", false)) else 0.0
			_trans_from_world = c_rec.get("start_anchor", _trans_from_world)
			_trans_to_world = c_rec.get("end_anchor", _trans_to_world)
			_trans_bow_vec = c_rec.get("bow_vec", Vector3(0.0, 0.0, -0.75))
			var r_mat: StandardMaterial3D = c_rec.get("rail_mat", null)
			if r_mat != null:
				r_mat.albedo_color = Color(0.24, 0.86, 0.80)
				r_mat.emission = Color(0.18, 0.77, 0.71)
				r_mat.emission_energy_multiplier = 1.9
			var m_mat: StandardMaterial3D = c_rec.get("mat", null)
			if m_mat != null:
				m_mat.emission_energy_multiplier = 0.55

	_trans_duration = 2.05 if _trans_conn_type == "OUTER_INVERTED_STAIR" else 1.65

	_reparent_actor(_kira, _level_root, _trans_from_world)
	_reparent_actor(_umbra, _level_root, _trans_from_world + Vector3(-0.6, 0.6, -0.4))
	_ribbon_mesh.clear_surfaces()
	_trans_platform.visible = true
	_trans_platform.position = _trans_from_world + Vector3(0.0, -0.1, 0.0)

	_cam_target_dist = 23.0 if _trans_conn_type == "OUTER_INVERTED_STAIR" else 20.5
	AdaptiveMusic.play_sfx("door")
	_trauma = 0.45
	_whisper("SANCTUM", "Moving via %s → %s!" % [_trans_conn_label, str(to_rec["data"]["label"])], 3.2)

func _unhandled_input(event: InputEvent) -> void:
	if not _started or _on_home or _transitioning or _teleporting or _exit_walking:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_dragging_mode = "orbit" if event.pressed else ""
			_last_ptr = event.position
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_handle_pointer_down(event.position)
			else:
				_dragging_mode = ""
	elif event is InputEventMouseMotion and _dragging_mode != "":
		_handle_pointer_drag(event.position)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_handle_pointer_down(event.position)
		else:
			_dragging_mode = ""
	elif event is InputEventScreenDrag and _dragging_mode != "":
		_handle_pointer_drag(event.position)

func _hit_block_plane_y(screen_pos: Vector2, local_y: float) -> Variant:
	if _cur_block_node == null:
		return null
	var world_y := _cur_block_node.global_position.y + local_y
	var origin := _camera.project_ray_origin(screen_pos)
	var dir := _camera.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.001:
		return null
	var t := (world_y - origin.y) / dir.y
	if t <= 0.0:
		return null
	return _cur_block_node.to_local(origin + dir * t)

func _handle_pointer_down(pos: Vector2) -> void:
	_last_ptr = pos
	if _lamp_orb != null:
		if _camera.unproject_position(_lamp_orb.global_position).distance_to(pos) < 56.0:
			_dragging_mode = "lamp"
			return
	if _lure_node != null and not _lure_safe:
		if _camera.unproject_position(_lure_node.global_position).distance_to(pos) < 56.0:
			_dragging_mode = "lure"
			return
	var fhit: Variant = _hit_block_plane_y(pos, 0.0)
	if fhit is Vector3:
		var hp: Vector3 = fhit
		if absf(hp.x) <= CourtyardData.BLOCK_W * 0.52 and hp.z >= CourtyardData.WALL_Z and hp.z <= CourtyardData.BLOCK_D * 0.52:
			_kira_target = Vector3(clampf(hp.x, -3.85, 3.85), 0.0, clampf(hp.z, -2.8, 2.5))

func _handle_pointer_drag(pos: Vector2) -> void:
	if _dragging_mode == "lamp":
		var p: Variant = _hit_block_plane_y(pos, CourtyardData.LAMP_Y)
		if p is Vector3:
			_lamp_target_x = clampf(p.x, -3.6, 3.6)
			_hud.set_lamp_slider(_lamp_target_x)
	elif _dragging_mode == "lure" and _lure_node != null:
		var p2: Variant = _hit_block_plane_y(pos, 0.36)
		if p2 is Vector3:
			_lure_pos = Vector3(clampf(p2.x, -3.8, 3.8), 0.36, clampf(p2.z, -2.9, 2.2))
			_lure_node.position = _lure_pos
	elif _dragging_mode == "orbit":
		_cam_target_yaw = clampf(_cam_target_yaw - (pos.x - _last_ptr.x) * 0.008, -0.92, 0.92)
	_last_ptr = pos

func _process(delta: float) -> void:
	_sim_time += delta

	# Gentle scenic orbit on Home Screen
	if _on_home:
		_cam_target_yaw = sin(_sim_time * 0.24) * 0.42
		_cam_target_dist = 17.0

	# 1. Animate distant Infinity Castle parallax pagodas
	for fl in _abyss_floaters:
		var n: Node3D = fl["node"]
		var base: Vector3 = fl["base_pos"]
		n.position.y = base.y + sin(_sim_time * float(fl["spd"]) + float(fl["phase"])) * float(fl["amp"])

	# 2. Animate shifting & converging multi-storey blocks
	for i in range(_block_nodes.size()):
		var rec: Dictionary = _block_nodes[i]
		var root: Node3D = rec["root"]
		var base_o: Vector3 = rec["base_origin"]
		var mode := str(rec["data"]["shift_mode"])
		var ph := float(rec["phase"])
		var target_pos := base_o
		var target_rot := Vector3.ZERO
		if i != _block_idx and not bool(rec["cleared"]):
			var s := _sim_time * _osc_mult
			match mode:
				"RAIL_SLIDE":
					target_pos.x += sin(s * 0.9 + ph) * 0.85
				"DRIFT_VERTICAL":
					target_pos.y += sin(s * 1.1 + ph) * 0.65
				"FLIP_90":
					target_pos.y += sin(s * 0.8 + ph) * 0.35
					target_rot.z = sin(s * 0.7 + ph) * 0.16
				"CONVERGE_UP":
					target_pos.y += (sin(s * 0.95 + ph) * 0.5 + 0.5) * 1.15
				"CONVERGE_DOWN":
					target_pos.y -= (sin(s * 0.95 + ph) * 0.5 + 0.5) * 1.15
				"CONVERGE_RIGHT":
					target_pos.x += (sin(s * 0.9 + ph) * 0.5 + 0.5) * 1.25
				"CONVERGE_LEFT":
					target_pos.x -= (sin(s * 0.9 + ph) * 0.5 + 0.5) * 1.25
		root.position = root.position.lerp(target_pos, 1.0 - exp(-4.0 * delta))
		root.rotation = root.rotation.lerp(target_rot, 1.0 - exp(-4.5 * delta))

	# 3. Animate sliding doors for cleared blocks
	for i in range(_block_nodes.size()):
		var rec: Dictionary = _block_nodes[i]
		if bool(rec["cleared"]):
			rec["door_open"] = lerpf(float(rec["door_open"]), 1.0, 1.0 - exp(-3.4 * delta))
			var op := float(rec["door_open"])
			rec["door_left"].position.x = -0.42 - op * 0.74
			rec["door_right"].position.x = 0.42 + op * 0.74
			rec["door_glow_mat"].emission_energy_multiplier = 0.25 + op * 2.2

	# 4. Block-to-block moving animation, exit-door walk, & active block logic
	if _exit_walking:
		_exit_walk_t += delta
		var door_target := Vector3(0.0, 0.0, CourtyardData.WALL_Z + 0.34)
		var walk_raw := clampf((_exit_walk_t - 0.18) / maxf(_exit_walk_dur - 0.32, 0.2), 0.0, 1.0)
		var walk_ease := walk_raw * walk_raw * (3.0 - 2.0 * walk_raw)
		_kira_pos = _exit_walk_start.lerp(door_target, walk_ease)
		var wdir := door_target - _exit_walk_start
		if wdir.length() > 0.05:
			_kira.rotation.y = lerp_angle(_kira.rotation.y, atan2(wdir.x, wdir.z), 1.0 - exp(-9.0 * delta))
		_kira_phase += delta * 11.5
		var bob := absf(sin(_kira_phase)) * 0.09 if walk_raw > 0.0 and walk_raw < 1.0 else 0.0
		_kira.position = _kira_pos + Vector3(0.0, bob, 0.0)
		var umbra_door := _kira_pos + Vector3(-0.32, 0.58 + sin(_sim_time * 7.0) * 0.10, -0.18)
		_umbra_pos = _umbra_pos.lerp(umbra_door, 1.0 - exp(-5.0 * delta))
		_umbra.position = _umbra_pos
		_rebuild_ribbon()
		if _cur_block_node != null:
			_cam_focus_target = _cur_block_node.position + Vector3(0.0, 1.25, CourtyardData.WALL_Z * 0.55)
		_cam_target_dist = 11.6
		if _exit_walk_t >= _exit_walk_dur:
			_exit_walking = false
			var pending := _exit_pending_modal.duplicate()
			_exit_pending_modal = {}
			if not pending.is_empty():
				_hud.show_end_modal(
					str(pending.get("kicker", "")),
					str(pending.get("title", "")),
					str(pending.get("body", "")),
					str(pending.get("next_label", "Next Level →")),
					bool(pending.get("show_daily", false))
				)
	elif _transitioning:
		_trans_time += delta
		var raw_t := clampf(_trans_time / _trans_duration, 0.0, 1.0)
		var ease_t := raw_t * raw_t * (3.0 - 2.0 * raw_t)
		var is_inv := _trans_conn_type == "OUTER_INVERTED_STAIR"
		var arc_y := sin(raw_t * PI) * (1.3 if _trans_conn_type.begins_with("LIFT") else 0.85)
		var mover_pos := _trans_from_world.lerp(_trans_to_world, ease_t) + _trans_bow_vec * sin(raw_t * PI) + Vector3(0.0, arc_y, 0.0)
		_kira.position = mover_pos
		_kira.rotation.y = atan2(_trans_to_world.x - _trans_from_world.x, _trans_to_world.z - _trans_from_world.z)
		_umbra.position = mover_pos + Vector3(-0.45, 0.65 + sin(_sim_time * 8.0) * 0.15, -0.35)
		_trans_platform.position = mover_pos + Vector3(0.0, -0.10, 0.0)
		_cam_focus_target = mover_pos + Vector3(0.0, 1.0, -0.5)
		# Dramatic Infinity Castle camera roll on Outer Inverted Stairs, returning level on arrival
		_cam_target_roll = deg_to_rad(_trans_roll_deg) * sin(raw_t * PI) * 0.25 if is_inv else 0.0
		if raw_t >= 1.0:
			_transitioning = false
			_trans_platform.visible = false
			_activate_block(_trans_to_idx, false)
	elif _started and not _on_home and not _teleporting:
		_update_active_block(delta)

	# 5. Smooth camera follow, orbit, and roll
	_cam_focus = _cam_focus.lerp(_cam_focus_target, 1.0 - exp(-5.0 * delta))
	_cam_yaw = lerpf(_cam_yaw, _cam_target_yaw, 1.0 - exp(-5.5 * delta))
	var vp_sz := get_viewport().get_visible_rect().size
	var aspect := vp_sz.x / maxf(vp_sz.y, 1.0)
	var aspect_pad := clampf((1.72 - aspect) * 6.8, 0.0, 4.6)
	_cam_dist = lerpf(_cam_dist, _cam_target_dist + aspect_pad, 1.0 - exp(-4.0 * delta))
	_cam_roll = lerpf(_cam_roll, _cam_target_roll, 1.0 - exp(-4.5 * delta))
	_cam_pivot.position = _cam_focus
	var cp := cos(_cam_pitch)
	var sp := sin(_cam_pitch)
	_camera.global_position = _cam_pivot.global_position + Vector3(_cam_dist * cp * sin(_cam_yaw), -_cam_dist * sp, _cam_dist * cp * cos(_cam_yaw))
	_camera.look_at(_cam_pivot.global_position, Vector3.UP)
	_camera.rotate_object_local(Vector3.FORWARD, _cam_roll)
	if _trauma > 0.002:
		var s := _trauma * _trauma * 0.15
		_camera.h_offset = randf_range(-s, s)
		_camera.v_offset = randf_range(-s, s)
		_trauma = maxf(0.0, _trauma - delta * 2.2)
	else:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0

func _update_active_block(delta: float) -> void:
	if _cur_block.is_empty():
		return

	# Lantern slide + pendulum sway
	var prev_lx := _lamp_x
	_lamp_x = lerpf(_lamp_x, _lamp_target_x, 1.0 - exp(-10.0 * delta))
	var lamp_vel := (_lamp_x - prev_lx) / maxf(delta, 0.001)
	_lamp_swing_vel += (-_lamp_swing * 28.0 - _lamp_swing_vel * 4.2 - lamp_vel * 0.16) * delta
	_lamp_swing = clampf(_lamp_swing + _lamp_swing_vel * delta, -0.45, 0.45)
	if _lamp_pivot != null:
		_lamp_pivot.position = Vector3(_lamp_x, 2.30, CourtyardData.LAMP_Z)
		_lamp_pivot.rotation.z = _lamp_swing
	if _lamp_light != null and _cur_block_node != null:
		_lamp_light.look_at(_cur_block_node.to_global(_kira_pos + Vector3(0.0, 0.6, -1.5)), Vector3.UP)

	var block_cleared := bool(_block_nodes[_block_idx]["cleared"])
	var diff := _kira_target - _kira_pos
	diff.y = 0.0
	if diff.length() > 0.06 and not block_cleared:
		_kira_pos += diff.normalized() * minf(diff.length(), 3.6 * delta)
		_kira_phase += delta * 11.0
		_kira.rotation.y = lerp_angle(_kira.rotation.y, atan2(diff.x, diff.z), 1.0 - exp(-10.0 * delta))
		_kira.position = _kira_pos + Vector3(0.0, absf(sin(_kira_phase)) * 0.08, 0.0)
	else:
		_kira.position = _kira_pos

	# Echo Chime pickup
	if _echo_node != null and not _echo_collected:
		_echo_node.position.y = float(_cur_block["echo_pos"].y) + sin(_sim_time * 4.0) * 0.10
		if _kira_pos.distance_to(_cur_block["echo_pos"]) < 0.9:
			_echo_collected = true
			_echo_node.visible = false
			GameState.echo_count += 1
			GameState.shift_trust(12)
			AdaptiveMusic.play_sfx("echo")
			_whisper("ECHO CHIME", "\"Patience anchors even the shifting stone.\" (+12 Trust)", 4.6)

	# Sweeping Moonwell Glare (+ twin sweep in GLARE_STORM daily!)
	var glare_spd := float(_cur_block["glare_speed"]) * _osc_mult
	if _glare_node != null and not block_cleared:
		_glare_x += _glare_dir * glare_spd * delta
		if _glare_x > float(_cur_block["glare_max_x"]):
			_glare_x = float(_cur_block["glare_max_x"])
			_glare_dir = -1.0
		elif _glare_x < float(_cur_block["glare_min_x"]):
			_glare_x = float(_cur_block["glare_min_x"])
			_glare_dir = 1.0
		_glare_node.position.x = _glare_x
	if _glare_twin_node != null and not block_cleared:
		_glare_twin_x += _glare_twin_dir * glare_spd * 1.15 * delta
		if _glare_twin_x > float(_cur_block["glare_max_x"]):
			_glare_twin_x = float(_cur_block["glare_max_x"])
			_glare_twin_dir = -1.0
		elif _glare_twin_x < float(_cur_block["glare_min_x"]):
			_glare_twin_x = float(_cur_block["glare_min_x"])
			_glare_twin_dir = 1.0
		_glare_twin_node.position.x = _glare_twin_x

	# Pulsing deadly obstacle seam in Worlds 7–8 / Daily
	# Option 1: Aiming the Lantern over the center suppresses/switches it off for 4s; amber Floor Plate is a safe zone.
	_hazard_cd = maxf(0.0, _hazard_cd - delta)
	_hazard_rearm_cd = maxf(0.0, _hazard_rearm_cd - delta)
	if _hazard_node != null and not block_cleared:
		_hazard_node.position.z = -1.85 + sin(_sim_time * 1.25 * _osc_mult) * 1.35
		var sw_b_safe: Vector3 = _cur_block["sw_body"]
		var on_safe_plate := Vector2(_kira_pos.x - sw_b_safe.x, _kira_pos.z - sw_b_safe.z).length() < 0.85

		if _hazard_off_timer > 0.0:
			_hazard_off_timer = maxf(0.0, _hazard_off_timer - delta)
			if _hazard_mat != null:
				_hazard_mat.albedo_color.a = 0.07
				_hazard_mat.emission_energy_multiplier = 0.15
			if _hazard_off_timer <= 0.0:
				_hazard_rearm_cd = 0.9
		else:
			var lamp_suppressing := _hazard_rearm_cd <= 0.0 and absf(_lamp_x) < 0.95
			if lamp_suppressing:
				_hazard_suppress_charge = minf(0.45, _hazard_suppress_charge + delta)
			else:
				_hazard_suppress_charge = maxf(0.0, _hazard_suppress_charge - delta * 1.5)

			var dim_t := clampf(_hazard_suppress_charge / 0.45, 0.0, 1.0)
			if _hazard_mat != null:
				var rearm_fade := 1.0 - clampf(_hazard_rearm_cd / 0.9, 0.0, 1.0) * 0.65
				_hazard_mat.albedo_color.a = lerpf(0.52 * rearm_fade, 0.12, dim_t)
				_hazard_mat.emission_energy_multiplier = lerpf(2.4 * rearm_fade, 0.35, dim_t)

			if _hazard_suppress_charge >= 0.45:
				_hazard_suppress_charge = 0.0
				_hazard_off_timer = 4.0
				AdaptiveMusic.play_sfx("switch")
				_whisper("SANCTUM", "Crimson seam suppressed for 4s by the lantern!", 2.8)
			elif _hazard_rearm_cd <= 0.0 and not on_safe_plate and absf(_kira_pos.z - _hazard_node.position.z) < 0.28 and _hazard_cd <= 0.0:
				_hazard_cd = 2.8
				GameState.shift_trust(-2)
				_trauma = 0.30
				AdaptiveMusic.play_sfx("glare")
				_whisper("SANCTUM", "Seam pulse! Shine the lantern at center to switch it off.", 2.8)
	elif _hazard_node != null and block_cleared and _hazard_mat != null:
		_hazard_mat.albedo_color.a = 0.08
		_hazard_mat.emission_energy_multiplier = 0.2

	# Project Umbra from Lantern through Kira onto back wall seam
	var lpos := Vector3(_lamp_x, CourtyardData.LAMP_Y, CourtyardData.LAMP_Z)
	var ktop := Vector3(_kira_pos.x, 1.72, _kira_pos.z)
	var dir := ktop - lpos
	var proj := Vector3(_kira_pos.x, 0.0, _kira_pos.z - 0.95)
	var on_wall := false
	if dir.z < -0.25:
		var t_wall := (CourtyardData.WALL_Z - lpos.z) / dir.z
		var wx := lpos.x + dir.x * t_wall
		var wy := lpos.y + dir.y * t_wall
		var max_w := 3.55 if (_is_daily and _daily_modifier == "FRAGILE_TETHER") else 4.25
		on_wall = wy > 0.22 and absf(wx) < max_w
		proj = Vector3(clampf(wx, -max_w, max_w), clampf(wy, 0.28, 3.2) if on_wall else 0.0, CourtyardData.WALL_Z + 0.08 if on_wall else clampf(_kira_pos.z + dir.z, -3.1, 2.5))

	_umbra_cd = maxf(0.0, _umbra_cd - delta)
	_glare_cd = maxf(0.0, _glare_cd - delta)
	_resist_cd = maxf(0.0, _resist_cd - delta)

	var lure_pull := false
	if _lure_node != null and not _lure_safe:
		var sa: Vector3 = _cur_block["safe_alcove"]
		if Vector2(_lure_pos.x - sa.x, _lure_pos.z - sa.z).length() < 0.95:
			_lure_safe = true
			_lure_pos = Vector3(sa.x, 0.36, sa.z)
			_lure_node.position = _lure_pos
			_lure_sated = true
			GameState.shift_trust(15)
			AdaptiveMusic.play_sfx("trust")
			_whisper("UMBRA", "Thank you for sheltering the chime. (+15 Trust)", 4.2)
		elif not _lure_sated and proj.distance_to(_lure_pos) < 3.4:
			lure_pull = true

	var target_pos := proj
	var target_wall := on_wall
	var sw_sh: Vector3 = _cur_block["sw_shadow"]
	var near_sw := on_wall and Vector2(proj.x - sw_sh.x, proj.y - sw_sh.y).length() < 0.98
	var has_cover_pillar := bool(_cur_block["has_pillar"]) or (_is_daily and _daily_modifier == "GLARE_STORM")
	var shielded := has_cover_pillar and absf(_umbra_pos.x - float(_cur_block["pillar_pos"].x)) < 0.95
	var glare_hit_1 := _glare_node != null and not block_cleared and absf(_umbra_pos.x - _glare_x) < 0.95 and _umbra_wall and not shielded
	var glare_hit_2 := _glare_twin_node != null and not block_cleared and absf(_umbra_pos.x - _glare_twin_x) < 0.72 and _umbra_wall and not shielded
	var glare_hit := glare_hit_1 or glare_hit_2

	var next_fsm := "FOLLOW"
	if block_cleared:
		next_fsm = "COOPERATE"
		target_pos = Vector3(sw_sh.x, sw_sh.y, CourtyardData.WALL_Z + 0.08)
		target_wall = true
	elif glare_hit:
		next_fsm = "HIDE"
		target_pos = Vector3(float(_cur_block["pillar_pos"].x), 0.65, CourtyardData.WALL_Z + 0.08)
		target_wall = true
		if _glare_cd <= 0.0:
			_glare_cd = 2.6
			GameState.shift_trust(-3)
			AdaptiveMusic.play_sfx("glare")
			_trauma = 0.38
			_whisper("UMBRA", "Cold glare! Shade me behind the pillar.", 3.0)
	elif lure_pull:
		next_fsm = "INVESTIGATE"
		target_pos = Vector3(_lure_pos.x, 0.1, _lure_pos.z)
		target_wall = false
		if _resist_cd <= 0.0:
			_resist_cd = 6.0
			_whisper("UMBRA", "Drag the teal Chime Lure to the alcove first.", 4.2)
	elif near_sw and GameState.trust >= 30:
		next_fsm = "COOPERATE"
		target_pos = Vector3(sw_sh.x, sw_sh.y, CourtyardData.WALL_Z + 0.08)
		target_wall = true

	if next_fsm != _umbra_fsm and _umbra_cd <= 0.0:
		_umbra_fsm = next_fsm
		_umbra_cd = 0.35
		_umbra_badge.text = _umbra_fsm
		if _umbra_eye_mat != null:
			var ecol := Color(1.0, 0.84, 0.48)
			if _umbra_fsm == "COOPERATE":
				ecol = Color(0.50, 0.98, 0.72)
			elif _umbra_fsm == "INVESTIGATE":
				ecol = Color(0.32, 0.96, 0.90)
			elif _umbra_fsm == "HIDE":
				ecol = Color(0.52, 0.76, 1.0)
			_umbra_eye_mat.albedo_color = ecol
			_umbra_eye_mat.emission = ecol

	_umbra_pos = _umbra_pos.lerp(target_pos, 1.0 - exp(-5.8 * delta))
	_umbra_wall = target_wall or _umbra_pos.y > 0.25
	_umbra.position = _umbra_pos
	_rebuild_ribbon()

	var sw_b: Vector3 = _cur_block["sw_body"]
	var prev_b := _sw_body_active
	var prev_s := _sw_shadow_active
	_sw_body_active = Vector2(_kira_pos.x - sw_b.x, _kira_pos.z - sw_b.z).length() < 0.88
	_sw_shadow_active = _umbra_wall and Vector2(_umbra_pos.x - sw_sh.x, _umbra_pos.y - sw_sh.y).length() < 0.84 and _umbra_fsm == "COOPERATE"

	_sw_body_mat.emission_energy_multiplier = 2.6 if _sw_body_active else 0.45
	_sw_shadow_mat.emission_energy_multiplier = 2.8 if _sw_shadow_active else 0.60
	if _sw_body_rune != null:
		_sw_body_rune.rotation.y += delta * (1.8 if _sw_body_active else 0.32)
		if _sw_body_rune.material_override is StandardMaterial3D:
			(_sw_body_rune.material_override as StandardMaterial3D).emission_energy_multiplier = 2.8 if _sw_body_active else 1.2
	if _sw_shadow_rune != null:
		_sw_shadow_rune.rotation.z += delta * (2.0 if _sw_shadow_active else -0.36)
		if _sw_shadow_rune.material_override is StandardMaterial3D:
			(_sw_shadow_rune.material_override as StandardMaterial3D).emission_energy_multiplier = 3.2 if _sw_shadow_active else 1.5
	if (_sw_body_active and not prev_b) or (_sw_shadow_active and not prev_s):
		AdaptiveMusic.play_sfx("switch")

	if not block_cleared and _sw_body_active and _sw_shadow_active:
		_hold_door_timer += delta
		if _hold_door_timer >= 0.42:
			_block_nodes[_block_idx]["cleared"] = true
			if _block_idx < _block_nodes.size() - 1:
				GameState.shift_trust(5)
				_start_block_transition(_block_idx + 1)
			else:
				_handle_level_clear()
	elif not block_cleared:
		_hold_door_timer = maxf(0.0, _hold_door_timer - delta * 1.5)

	# 3-minute struggle hint system (Level 30 onwards + Daily Challenge)
	if not block_cleared and CourtyardData.is_hint_eligible(_level):
		_block_elapsed += delta
		if not _hint_unlocked and _block_elapsed >= CourtyardData.HINT_DELAY_SEC:
			_hint_unlocked = true
			var hd := CourtyardData.get_block_hint(_level, _block_idx, _build_hint_state_dict())
			_hud.set_hint_available(true)
			_hud.update_hint_marker(float(hd["target_lamp_x"]), true)
			_hud.show_whisper("HINT", "Need a hand? Tap ? Hint for a step-by-step gate guide.", 6.5)
			if _hint_beacon != null:
				_hint_beacon.visible = true
		elif _hint_unlocked:
			_hint_refresh_t += delta
			if _hint_refresh_t >= 0.45:
				_hint_refresh_t = 0.0
				if _hud.is_hint_panel_open():
					_hud.show_hint_panel(CourtyardData.get_block_hint(_level, _block_idx, _build_hint_state_dict()))
			_update_hint_beacon(delta)
	elif _hint_beacon != null:
		_hint_beacon.visible = false

func _update_hint_beacon(delta: float) -> void:
	if _hint_beacon == null or _cur_block.is_empty():
		return
	var target_pos: Vector3
	var rot_x: float = 0.0
	if bool(_cur_block.get("has_lure", false)) and not _lure_safe:
		var sa: Vector3 = _cur_block["safe_alcove"]
		target_pos = Vector3(sa.x, 0.30 + sin(_sim_time * 3.8) * 0.08, sa.z)
	elif not _sw_body_active:
		var sb: Vector3 = _cur_block["sw_body"]
		target_pos = Vector3(sb.x, 0.28 + sin(_sim_time * 3.8) * 0.08, sb.z)
	else:
		var ss: Vector3 = _cur_block["sw_shadow"]
		target_pos = Vector3(ss.x, ss.y, CourtyardData.WALL_Z + 0.16 + sin(_sim_time * 3.8) * 0.05)
		rot_x = PI * 0.5
	_hint_beacon.visible = true
	_hint_beacon.position = _hint_beacon.position.lerp(target_pos, 1.0 - exp(-6.0 * delta))
	_hint_beacon.rotation.x = lerpf(_hint_beacon.rotation.x, rot_x, 1.0 - exp(-6.0 * delta))
	var sc := 0.94 + 0.12 * sin(_sim_time * 4.2)
	_hint_beacon.scale = Vector3(sc, sc, sc)

func _handle_level_clear() -> void:
	_level_cleared = true
	if _hud != null:
		_hud.set_hint_available(false)
	if _hint_beacon != null:
		_hint_beacon.visible = false
	GameState.shift_trust(8)
	AdaptiveMusic.play_sfx("door")
	_trauma = 0.50

	if _is_daily:
		var date_str := str(_level.get("daily_date", CourtyardData.get_today_utc_str()))
		var reward := int(_level.get("shard_reward", 1))
		var first := GameState.mark_daily_completed(date_str, reward)
		_hud.refresh_level_badges()
		var body_txt := "Streak: %d  ·  Ember Shards: %d (%s)" % [
			GameState.daily_streak,
			GameState.ember_shards,
			"+%d today!" % reward if first else "already claimed today"
		]
		_exit_walking = true
		_exit_walk_t = 0.0
		_exit_walk_start = _kira_pos
		_exit_pending_modal = {
			"kicker": "Daily Challenge Cleared",
			"title": str(_level["title"]),
			"body": body_txt,
			"next_label": "Back to Home",
			"show_daily": false,
		}
		return

	var lvl_num := int(_level["level"])
	var unlocked_new_batch := GameState.mark_level_cleared(lvl_num)
	_hud.refresh_level_badges()
	var is_last := lvl_num >= GameState.TOTAL_LEVELS
	var ending_title := "Ending A — Dawn Together" if GameState.trust >= 75 else ("Ending — Cautious Allies" if GameState.trust >= 45 else "Ending B — The Long Light")
	var kicker_txt := "World %d · %s Unsealed" % [int(_level["world"]), str(_level["code"])]
	var title_txt := "%s Cleared!" % str(_level["title"])
	var body_txt := "%d/%d connected blocks cleared · Trust: %d%%" % [int(_level["block_count"]), int(_level["block_count"]), GameState.trust]
	var next_lbl := "Next Level →"

	if is_last:
		kicker_txt = "Level 50 Complete · Daily Challenge Unlocked!"
		title_txt = ending_title
		body_txt = "You conquered all 50 levels! Daily Challenge is now unlocked on the Home Screen. Final Trust: %d%%" % GameState.trust
		next_lbl = "Play Story Again"
	elif GameState.is_batch_gate_level(lvl_num) and unlocked_new_batch:
		var next_batch := GameState.get_batch_number(lvl_num) + 1
		var br := GameState.get_batch_range(next_batch)
		var blbl := GameState.get_batch_label(next_batch)
		kicker_txt = "Batch %d Unlocked · %s!" % [next_batch, blbl]
		title_txt = "L%02d–L%02d Now Open!" % [br.x, br.y]
		body_txt = "Cleared gate level L%02d! Batch %d (%s) is now unlocked · Trust: %d%%" % [lvl_num, next_batch, blbl, GameState.trust]
		next_lbl = "Enter L%02d →" % br.x

	_exit_walking = true
	_exit_walk_t = 0.0
	_exit_walk_start = _kira_pos
	_exit_pending_modal = {
		"kicker": kicker_txt,
		"title": title_txt,
		"body": body_txt,
		"next_label": next_lbl,
		"show_daily": is_last,
	}

func _rebuild_ribbon() -> void:
	if _ribbon_mesh == null:
		return
	_ribbon_mesh.clear_surfaces()
	var a := Vector3(_kira_pos.x, 0.06, _kira_pos.z)
	var b := _umbra_pos
	if a.distance_to(b) < 0.2:
		return
	_ribbon_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(9):
		var t := float(i) / 8.0
		var p := a.lerp(b, t)
		if _umbra_wall and t < 0.65:
			p.y = 0.06
		var side := Vector3(0.20, 0.0, 0.0)
		_ribbon_mesh.surface_add_vertex(p - side)
		_ribbon_mesh.surface_add_vertex(p + side)
	_ribbon_mesh.surface_end()
