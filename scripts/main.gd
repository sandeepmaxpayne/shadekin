# res://scripts/main.gd
# Shadekin — 30-Level Shifting Sanctum (Godot 4.8-stable).
# Multi-storey connected 3D courtyard blocks suspended in a parallax pagoda abyss.
# Clearing a block plays a smooth moving transition across the stair / brass lift
# connector while the 3D camera glides and locks focus onto the player's current block.
extends Node3D

var _world_env: WorldEnvironment
var _moon_light: DirectionalLight3D
var _cam_pivot: Node3D
var _camera: Camera3D
var _abyss_root: Node3D
var _level_root: Node3D
var _hud: CourtyardHud

# Camera orbit & dynamic block focus
var _cam_yaw: float = 0.34
var _cam_target_yaw: float = 0.34
var _cam_pitch: float = -0.43
var _cam_dist: float = 13.8
var _cam_target_dist: float = 13.8
var _cam_focus: Vector3 = Vector3(0.0, 1.0, -0.8)
var _cam_focus_target: Vector3 = Vector3(0.0, 1.0, -0.8)
var _trauma: float = 0.0

# Level & multi-block state
var _levels: Array[Dictionary] = []
var _level: Dictionary = {}
var _block_idx: int = 0
var _block_nodes: Array[Dictionary] = []
var _connector_nodes: Array[Dictionary] = []
var _abyss_floaters: Array[Dictionary] = []
var _cur_block: Dictionary = {}
var _cur_block_node: Node3D

# Active-block dynamic refs (bound to _block_nodes[_block_idx])
var _lamp_pivot: Node3D
var _lamp_orb: MeshInstance3D
var _lamp_light: SpotLight3D
var _door_left: MeshInstance3D
var _door_right: MeshInstance3D
var _door_glow_mat: StandardMaterial3D
var _sw_body_mat: StandardMaterial3D
var _sw_shadow_mat: StandardMaterial3D
var _lure_node: Node3D
var _glare_node: Node3D
var _echo_node: MeshInstance3D

# Actors (local to active block during play, global during block transition)
var _kira: Node3D
var _kira_pos: Vector3 = Vector3(-2.4, 0.0, 0.85)
var _kira_target: Vector3 = Vector3(-2.4, 0.0, 0.85)
var _kira_phase: float = 0.0

var _umbra: Node3D
var _umbra_badge: Label3D
var _umbra_pos: Vector3 = Vector3(-1.8, 0.0, -0.4)
var _umbra_wall: bool = false
var _umbra_fsm: String = "FOLLOW"
var _umbra_cd: float = 0.0
var _ribbon: MeshInstance3D
var _ribbon_mesh: ImmediateMesh

# Play state
var _started: bool = false
var _level_cleared: bool = false
var _transitioning: bool = false
var _trans_time: float = 0.0
var _trans_duration: float = 1.65
var _trans_from_idx: int = 0
var _trans_to_idx: int = 0
var _trans_from_world: Vector3 = Vector3.ZERO
var _trans_to_world: Vector3 = Vector3.ZERO
var _trans_conn_label: String = ""
var _trans_conn_type: String = ""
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
var _glare_cd: float = 0.0
var _resist_cd: float = 0.0
var _echo_collected: bool = false

var _sw_body_active: bool = false
var _sw_shadow_active: bool = false
var _hold_door_timer: float = 0.0
var _door_open: float = 0.0

var _dragging_mode: String = ""
var _last_ptr: Vector2 = Vector2.ZERO
var _sim_time: float = 0.0

func _ready() -> void:
	_levels = CourtyardData.get_levels()
	_setup_env()
	_setup_camera()
	_abyss_root = Node3D.new()
	add_child(_abyss_root)
	_build_parallax_abyss()
	_level_root = Node3D.new()
	add_child(_level_root)
	_build_hud()
	_hud.populate_levels(_levels)
	_load_level(0)

func _setup_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.082, 0.110, 0.180)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.42, 0.62)
	env.ambient_light_energy = 0.58
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.110, 0.145, 0.235)
	env.fog_density = 0.012

	_world_env = WorldEnvironment.new()
	_world_env.environment = env
	add_child(_world_env)

	_moon_light = DirectionalLight3D.new()
	_moon_light.light_color = Color(0.72, 0.80, 1.0)
	_moon_light.light_energy = 0.55
	_moon_light.shadow_enabled = false
	_moon_light.rotation_degrees = Vector3(-40.0, 30.0, 0.0)
	add_child(_moon_light)

func _setup_camera() -> void:
	_cam_pivot = Node3D.new()
	_cam_pivot.position = _cam_focus
	add_child(_cam_pivot)

	_camera = Camera3D.new()
	_camera.fov = 42.0
	_camera.far = 220.0
	_camera.current = true
	_cam_pivot.add_child(_camera)

func _build_hud() -> void:
	_hud = CourtyardHud.new()
	_hud.start_pressed.connect(func():
		_started = true
		AdaptiveMusic.set_track("prologue_belfry_drift")
	)
	_hud.next_pressed.connect(func():
		if GameState.room_index >= _levels.size() - 1:
			GameState.reset_run()
			_load_level(0)
		else:
			_load_level(GameState.room_index + 1)
	)
	_hud.replay_pressed.connect(func(): _load_level(GameState.room_index))
	_hud.reset_pressed.connect(func(): _load_level(GameState.room_index))
	_hud.level_selected.connect(func(idx: int):
		_started = true
		_load_level(idx)
	)
	_hud.audio_toggled.connect(func():
		GameState.muted = not GameState.muted
		_hud.set_audio_label(GameState.muted)
	)
	_hud.lamp_slider_changed.connect(func(v: float): _lamp_target_x = clampf(v, -3.6, 3.6))
	_hud.cam_orbit_pressed.connect(func(d: int): _cam_target_yaw = clampf(_cam_target_yaw + float(d) * 0.34, -0.88, 0.88))
	_hud.cam_center_pressed.connect(func():
		_cam_target_yaw = -0.28 if (_block_idx % 2 == 1) else 0.32
		_cam_target_dist = 13.8
	)
	add_child(_hud)
	_hud.set_audio_label(GameState.muted)
	GameState.trust_changed.connect(func(v: int): _hud.set_trust(v))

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
	# Infinite Castle atmosphere: distant shifting pagoda towers & floating timber beams
	var tower_mat := _mat(Color(0.11, 0.14, 0.24), 0.92, 0.04)
	var trim_mat := _mat(Color(0.20, 0.18, 0.24), 0.85, 0.12)
	var lantern_mat := _mat(Color(1.0, 0.82, 0.45), 0.2, 0.0, Color(0.96, 0.72, 0.34), 1.6)

	var positions := [
		Vector3(-24, -8, -26), Vector3(-12, -14, -32), Vector3(4, -10, -34),
		Vector3(20, -6, -28), Vector3(30, -12, -20), Vector3(-28, 4, -18),
		Vector3(28, 9, -24), Vector3(-16, 12, -30), Vector3(14, 15, -36),
	]
	for i in range(positions.size()):
		var t_root := Node3D.new()
		t_root.position = positions[i]
		var w := 4.5 + float(i % 3) * 1.4
		var h := 14.0 + float((i * 7) % 10)
		_add_box(t_root, Vector3(0, 0, 0), Vector3(w, h, w), tower_mat)
		for tier in range(3):
			var ty := h * 0.5 - float(tier) * 4.2
			_add_box(t_root, Vector3(0, ty, 0), Vector3(w + 1.8, 0.45, w + 1.8), trim_mat)
		_add_box(t_root, Vector3(0, h * 0.32, w * 0.5 + 0.15), Vector3(0.45, 0.72, 0.25), lantern_mat)
		_abyss_root.add_child(t_root)
		_abyss_floaters.append({
			"node": t_root,
			"base_pos": positions[i],
			"phase": float(i) * 1.15,
			"amp": 0.65 + float(i % 3) * 0.35,
			"spd": 0.28 + float(i % 4) * 0.08,
		})

func _load_level(idx: int) -> void:
	if _levels.is_empty():
		return
	GameState.room_index = clampi(idx, 0, _levels.size() - 1)
	GameState.block_index = 0
	_level = _levels[GameState.room_index]

	for c in _level_root.get_children():
		c.queue_free()
	_block_nodes.clear()
	_connector_nodes.clear()
	_trans_platform = null

	_level_cleared = false
	_transitioning = false
	_trans_time = 0.0
	_block_idx = 0

	var pal := CourtyardData.get_palette(int(_level["world"]))
	_world_env.environment.background_color = pal["sky"]
	_world_env.environment.fog_light_color = pal["fog"]
	_world_env.environment.ambient_light_color = pal["ambient"]
	_moon_light.light_color = pal["moon"]

	var blocks: Array = _level["blocks"]
	var by_id: Dictionary = {}

	# Build every connected block in the multi-storey Sanctum!
	for i in range(blocks.size()):
		var b: Dictionary = blocks[i]
		var rec := _build_block(b, i, pal)
		_block_nodes.append(rec)
		by_id[str(b["id"])] = rec

	# Build staircases & brass pulley lifts connecting adjacent blocks
	for conn in _level["connectors"]:
		var from_id := str(conn["from_block"])
		var to_id := str(conn["to_block"])
		if by_id.has(from_id) and by_id.has(to_id):
			var cre := _build_connector(conn, by_id[from_id], by_id[to_id], pal)
			_connector_nodes.append(cre)

	# Build Kira, Umbra & moving transition platform (attached to active block or level_root during transit)
	_build_actors()

	# Activate Block 0 immediately & snap camera focus smoothly onto it
	_activate_block(0, true)
	_hud.refresh_level_badges()

func _build_block(b: Dictionary, idx: int, pal: Dictionary) -> Dictionary:
	var root := Node3D.new()
	var origin: Vector3 = b["origin"]
	root.position = origin
	_level_root.add_child(root)

	var stone_a := _mat(pal["stone_a"])
	var stone_b := _mat(pal["stone_b"])
	var wall_mat := _mat(pal["wall"])
	var trim_mat := _mat(pal["trim"], 0.72)
	var accent_col: Color = pal["accent"]
	var brass_mat := _mat(Color(0.80, 0.58, 0.26), 0.34, 0.78)
	var dark_stone := _mat(Color(0.32, 0.30, 0.34))
	var is_shifting := str(b["shift_mode"]) != "ANCHORED"

	# 1. Floating Infinity Castle underside & plinth
	_add_box(root, Vector3(0.0, -0.55, -0.2), Vector3(CourtyardData.BLOCK_W + 0.5, 1.05, CourtyardData.BLOCK_D + 0.6), dark_stone)
	var rail_trim_mat := _mat(Color(0.65, 0.54, 0.98), 0.4, 0.2, Color(0.65, 0.54, 0.98), 0.45) if is_shifting else _mat(accent_col, 0.45, 0.3, accent_col, 0.22)
	_add_box(root, Vector3(0.0, -1.12, -0.2), Vector3(CourtyardData.BLOCK_W - 0.6, 0.14, CourtyardData.BLOCK_D - 0.4), rail_trim_mat)

	# Checkerboard sandstone floor
	var tw := CourtyardData.BLOCK_W / 7.0
	var td := CourtyardData.BLOCK_D / 5.0
	for rz in range(5):
		for cx in range(7):
			var px := -CourtyardData.BLOCK_W * 0.5 + (float(cx) + 0.5) * tw
			var pz := -CourtyardData.BLOCK_D * 0.5 + (float(rz) + 0.5) * td
			_add_box(root, Vector3(px, 0.01, pz), Vector3(tw - 0.03, 0.04, td - 0.03), stone_a if (cx + rz) % 2 == 0 else stone_b)

	# 2. Carved back wall + pilasters + arched windows
	_add_box(root, Vector3(0.0, 1.95, CourtyardData.WALL_Z - 0.36), Vector3(CourtyardData.BLOCK_W + 0.5, CourtyardData.WALL_H, 0.72), wall_mat)
	for px in [-3.95, -1.42, 1.42, 3.95]:
		_add_box(root, Vector3(px, 2.08, CourtyardData.WALL_Z + 0.06), Vector3(0.50, 4.16, 0.24), trim_mat)
		_add_box(root, Vector3(px, 4.18, CourtyardData.WALL_Z + 0.02), Vector3(0.68, 0.20, 0.46), trim_mat)
	_add_box(root, Vector3(0.0, 3.95, CourtyardData.WALL_Z - 0.32), Vector3(CourtyardData.BLOCK_W + 0.7, 0.22, 0.88), trim_mat)

	var win_mat := _mat(accent_col.darkened(0.25), 0.3, 0.1, accent_col, 0.45)
	for wx in [-2.68, 2.68]:
		_add_box(root, Vector3(wx, 2.45, CourtyardData.WALL_Z + 0.03), Vector3(0.95, 1.50, 0.06), win_mat)

	# Low stepped side walls
	_add_box(root, Vector3(-CourtyardData.BLOCK_W * 0.5 - 0.22, 1.25, -1.8), Vector3(0.42, 2.5, 3.0), wall_mat)
	_add_box(root, Vector3(CourtyardData.BLOCK_W * 0.5 + 0.22, 1.05, -2.0), Vector3(0.42, 2.1, 2.6), wall_mat)

	# 3. Shoji Portal OR Dawn Door frame
	var is_gate := bool(b["is_gate_block"])
	var has_shoji := bool(b["shoji_portal"]) and not is_gate
	_add_box(root, Vector3(0.0, 1.32, CourtyardData.WALL_Z + 0.02), Vector3(2.05, 2.68, 0.14), brass_mat)
	var d_glow_mat := _mat(Color(0.22, 0.26, 0.38), 0.4, 0.0, Color(0.18, 0.77, 0.71) if has_shoji else Color(0.96, 0.74, 0.36), 0.22)
	_add_box(root, Vector3(0.0, 1.26, CourtyardData.WALL_Z + 0.05), Vector3(1.68, 2.48, 0.08), d_glow_mat)
	var leaf_col := Color(0.84, 0.80, 0.72) if has_shoji else Color(0.28, 0.24, 0.22)
	var leaf_mat := _mat(leaf_col, 0.65, 0.15, Color(0.96, 0.82, 0.58) if has_shoji else Color(0, 0, 0), 0.16 if has_shoji else 0.0)
	var d_left := _add_box(root, Vector3(-0.42, 1.26, CourtyardData.WALL_Z + 0.10), Vector3(0.82, 2.46, 0.09), leaf_mat)
	var d_right := _add_box(root, Vector3(0.42, 1.26, CourtyardData.WALL_Z + 0.10), Vector3(0.82, 2.46, 0.09), leaf_mat)

	# Block label sign above gate
	var sign_lbl := Label3D.new()
	sign_lbl.position = Vector3(0.0, 3.05, CourtyardData.WALL_Z + 0.20)
	sign_lbl.text = "%s · %s" % [str(b["id"]), "EXIT GATE" if is_gate else "BRIDGE GATE"]
	sign_lbl.font_size = 34
	sign_lbl.pixel_size = 0.006
	sign_lbl.modulate = Color(0.98, 0.84, 0.52) if is_gate else Color(0.55, 0.94, 0.90)
	root.add_child(sign_lbl)

	# 4. Switches (Kira floor plate + Umbra wall seal)
	var sw_b_mat := _mat(Color(0.96, 0.72, 0.34, 0.88), 0.4, 0.2, Color(0.96, 0.72, 0.34), 0.32)
	var sb_pos: Vector3 = b["sw_body"]
	_add_box(root, Vector3(sb_pos.x, 0.05, sb_pos.z), Vector3(1.26, 0.06, 1.26), sw_b_mat)

	var sw_s_mat := _mat(Color(0.44, 0.52, 0.92), 0.4, 0.2, Color(0.52, 0.60, 0.98), 0.42)
	var ss_pos: Vector3 = b["sw_shadow"]
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.38
	tm.outer_radius = 0.54
	ring.mesh = tm
	ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	ring.position = Vector3(ss_pos.x, ss_pos.y, CourtyardData.WALL_Z + 0.07)
	ring.material_override = sw_s_mat
	root.add_child(ring)

	# 5. Overhead brass rail & swinging Amber Lantern
	_add_box(root, Vector3(-3.75, 1.15, CourtyardData.LAMP_Z), Vector3(0.20, 2.30, 0.20), brass_mat)
	_add_box(root, Vector3(3.75, 1.15, CourtyardData.LAMP_Z), Vector3(0.20, 2.30, 0.20), brass_mat)
	_add_box(root, Vector3(0.0, 2.30, CourtyardData.LAMP_Z), Vector3(7.7, 0.08, 0.08), brass_mat)

	var lp := Node3D.new()
	lp.position = Vector3(float(b["lamp_start"]), 2.30, CourtyardData.LAMP_Z)
	root.add_child(lp)
	_add_box(lp, Vector3(0.0, -0.22, 0.0), Vector3(0.04, 0.44, 0.04), brass_mat)

	var lo := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	lo.mesh = sm
	lo.position = Vector3(0.0, -0.45, 0.0)
	lo.material_override = _mat(Color(1.0, 0.92, 0.70), 0.2, 0.0, Color(0.96, 0.72, 0.34), 2.3)
	lp.add_child(lo)

	var ll := SpotLight3D.new()
	ll.light_color = Color(1.0, 0.80, 0.48)
	ll.light_energy = 10.0 if idx == 0 else 4.2
	ll.spot_range = 16.0
	ll.spot_angle = 62.0
	ll.shadow_enabled = (idx == 0)
	ll.position = Vector3(0.0, -0.45, 0.0)
	lp.add_child(ll)

	# 6. Optional Chime Lure + Safe Alcove
	var lure_n: Node3D = null
	if bool(b["has_lure"]):
		var sa: Vector3 = b["safe_alcove"]
		var sa_mat := _mat(Color(0.18, 0.77, 0.71), 0.5, 0.0, Color(0.18, 0.77, 0.71), 0.38)
		_add_box(root, Vector3(sa.x, 0.04, sa.z), Vector3(1.55, 0.04, 1.45), sa_mat)
		lure_n = Node3D.new()
		lure_n.position = b["lure_start"]
		var lm := MeshInstance3D.new()
		var ls := SphereMesh.new()
		ls.radius = 0.22
		ls.height = 0.44
		lm.mesh = ls
		lm.material_override = _mat(Color(0.45, 0.95, 0.90), 0.2, 0.0, Color(0.18, 0.77, 0.71), 1.8)
		lure_n.add_child(lm)
		root.add_child(lure_n)

	# 7. Optional Stone Pillar & Sweeping Moonwell Glare
	if bool(b["has_pillar"]):
		var p_pos: Vector3 = b["pillar_pos"]
		var p_sz: Vector3 = b["pillar_size"]
		_add_box(root, p_pos, p_sz, _mat(Color(0.50, 0.49, 0.52)), true)
		_add_box(root, Vector3(p_pos.x, p_sz.y + 0.12, p_pos.z), Vector3(p_sz.x + 0.26, 0.24, p_sz.z + 0.26), trim_mat)

	var glare_n: Node3D = null
	if bool(b["has_glare"]):
		glare_n = Node3D.new()
		glare_n.position = Vector3(-2.6, 0.0, -2.65)
		var g_mat := _mat(Color(0.36, 0.62, 1.0, 0.35), 0.2, 0.0, Color(0.36, 0.62, 1.0), 1.3)
		g_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_add_box(glare_n, Vector3(0.0, 1.5, -0.68), Vector3(2.0, 3.0, 0.08), g_mat)
		_add_box(glare_n, Vector3(0.0, 0.05, 0.0), Vector3(2.0, 0.04, 1.4), g_mat)
		root.add_child(glare_n)

	# 8. Optional Echo Chime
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
		echo_n.material_override = _mat(Color(0.50, 1.0, 0.96), 0.1, 0.0, Color(0.18, 0.77, 0.71), 2.1)
		root.add_child(echo_n)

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
		"door_left": d_left,
		"door_right": d_right,
		"door_glow_mat": d_glow_mat,
		"sw_body_mat": sw_b_mat,
		"sw_shadow_mat": sw_s_mat,
		"lure_node": lure_n,
		"glare_node": glare_n,
		"echo_node": echo_n,
	}

func _build_connector(conn: Dictionary, from_rec: Dictionary, to_rec: Dictionary, pal: Dictionary) -> Dictionary:
	var p1: Vector3 = from_rec["base_origin"]
	var p2: Vector3 = to_rec["base_origin"]
	var ctype := str(conn["type"])
	var is_lift := ctype.begins_with("LIFT")

	var c_root := Node3D.new()
	_level_root.add_child(c_root)

	var mat_col: Color = Color(0.18, 0.77, 0.71) if is_lift else pal["accent"]
	var mat := _mat(Color(0.42, 0.36, 0.30), 0.6, 0.35, mat_col, 0.35)
	var rail_mat := _mat(Color(0.84, 0.64, 0.28), 0.3, 0.8, mat_col, 0.28)

	var steps := 10
	for i in range(steps):
		var t := float(i + 0.5) / float(steps)
		var pos := p1.lerp(p2, t) + Vector3(0.0, -0.05, 0.0)
		var step_w := 1.45 if is_lift else 1.85
		var step_h := 0.14 if is_lift else 0.22
		var mi := _add_box(c_root, pos, Vector3(step_w, step_h, 0.75 if is_lift else 1.15), mat)
		if is_lift:
			mi.visible = (i == 0 or i == steps - 1)
	# Tension cables / glowing bridge guide rails
	var mid := (p1 + p2) * 0.5
	var dist := p1.distance_to(p2)
	var guide := _add_box(c_root, mid + Vector3(0.0, 0.15, 0.0), Vector3(dist, 0.08, 0.12), rail_mat)
	guide.look_at(p2 + Vector3(0.0, 0.15, 0.0), Vector3.UP)
	guide.rotate_object_local(Vector3.UP, PI * 0.5)

	var lbl := Label3D.new()
	lbl.position = mid + Vector3(0.0, 0.85, 0.5)
	lbl.text = str(conn["label"])
	lbl.font_size = 32
	lbl.pixel_size = 0.006
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = mat_col
	c_root.add_child(lbl)

	return {
		"data": conn,
		"root": c_root,
		"mat": mat,
		"rail_mat": rail_mat,
		"from_id": str(conn["from_block"]),
		"to_id": str(conn["to_block"]),
	}

func _build_actors() -> void:
	_kira = Node3D.new()
	var cloak := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.32
	cm.height = 0.95
	cloak.mesh = cm
	cloak.position = Vector3(0.0, 0.50, 0.0)
	cloak.material_override = _mat(Color(0.86, 0.52, 0.20), 0.78)
	cloak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_kira.add_child(cloak)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.18
	hm.height = 0.36
	head.mesh = hm
	head.position = Vector3(0.0, 1.15, 0.0)
	head.material_override = _mat(Color(0.95, 0.81, 0.66), 0.7)
	_kira.add_child(head)

	var hood := MeshInstance3D.new()
	var hdm := SphereMesh.new()
	hdm.radius = 0.20
	hdm.height = 0.24
	hood.mesh = hdm
	hood.position = Vector3(0.0, 1.22, -0.02)
	hood.material_override = _mat(Color(0.18, 0.23, 0.33), 0.9)
	_kira.add_child(hood)

	var hand_lamp := MeshInstance3D.new()
	var hl := SphereMesh.new()
	hl.radius = 0.09
	hl.height = 0.18
	hand_lamp.mesh = hl
	hand_lamp.position = Vector3(0.36, 0.82, 0.22)
	hand_lamp.material_override = _mat(Color(1.0, 0.90, 0.60), 0.2, 0.0, Color(0.96, 0.72, 0.34), 2.1)
	_kira.add_child(hand_lamp)
	_level_root.add_child(_kira)

	_umbra = Node3D.new()
	var body := MeshInstance3D.new()
	var bm := CapsuleMesh.new()
	bm.radius = 0.30
	bm.height = 1.05
	body.mesh = bm
	body.scale = Vector3(1.05, 1.0, 0.32)
	body.position = Vector3(0.0, 0.55, 0.0)
	body.material_override = _mat(Color(0.055, 0.063, 0.141), 0.95)
	_umbra.add_child(body)

	var eye_mat := _mat(Color(1.0, 0.84, 0.54), 0.2, 0.0, Color(1.0, 0.84, 0.54), 1.8)
	var es := SphereMesh.new()
	es.radius = 0.055
	es.height = 0.11
	for ex in [-0.10, 0.10]:
		var eye := MeshInstance3D.new()
		eye.mesh = es
		eye.position = Vector3(ex, 0.78, 0.11)
		eye.material_override = eye_mat
		_umbra.add_child(eye)

	_umbra_badge = Label3D.new()
	_umbra_badge.position = Vector3(0.0, 1.32, 0.08)
	_umbra_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_umbra_badge.font_size = 36
	_umbra_badge.pixel_size = 0.005
	_umbra_badge.text = "FOLLOW"
	_umbra_badge.modulate = Color(0.92, 0.94, 1.0)
	_umbra.add_child(_umbra_badge)
	_level_root.add_child(_umbra)

	_ribbon_mesh = ImmediateMesh.new()
	_ribbon = MeshInstance3D.new()
	_ribbon.mesh = _ribbon_mesh
	_ribbon.material_override = _mat(Color(0.06, 0.07, 0.16, 0.82), 0.9)
	_level_root.add_child(_ribbon)

	# Glowing moving ferry platform shown during block-to-block transitions
	_trans_platform = _add_box(_level_root, Vector3.ZERO, Vector3(2.2, 0.18, 1.8), _mat(Color(0.82, 0.62, 0.28), 0.3, 0.7, Color(0.96, 0.72, 0.34), 0.9))
	_trans_platform.visible = false

func _activate_block(idx: int, snap_camera: bool = false) -> void:
	_block_idx = clampi(idx, 0, _block_nodes.size() - 1)
	GameState.block_index = _block_idx

	for i in range(_block_nodes.size()):
		var ll: SpotLight3D = _block_nodes[i]["lamp_light"]
		ll.shadow_enabled = (i == _block_idx)
		ll.light_energy = 10.5 if i == _block_idx else 3.8

	var rec: Dictionary = _block_nodes[_block_idx]
	_cur_block = rec["data"]
	_cur_block_node = rec["root"]

	_lamp_pivot = rec["lamp_pivot"]
	_lamp_orb = rec["lamp_orb"]
	_lamp_light = rec["lamp_light"]
	_door_left = rec["door_left"]
	_door_right = rec["door_right"]
	_door_glow_mat = rec["door_glow_mat"]
	_sw_body_mat = rec["sw_body_mat"]
	_sw_shadow_mat = rec["sw_shadow_mat"]
	_lure_node = rec["lure_node"]
	_glare_node = rec["glare_node"]
	_echo_node = rec["echo_node"]

	_sw_body_active = false
	_sw_shadow_active = false
	_hold_door_timer = 0.0
	_door_open = 0.0
	_lure_safe = false
	_lure_sated = false
	_echo_collected = false
	_glare_x = -2.6
	_glare_dir = 1.0
	_glare_cd = 0.0
	_resist_cd = 0.0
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

	# Attach Kira, Umbra, and ribbon directly inside the active block so they ride it!
	_reparent_actor(_kira, _cur_block_node, _kira_pos)
	_reparent_actor(_umbra, _cur_block_node, _umbra_pos)
	_reparent_actor(_ribbon, _cur_block_node, Vector3.ZERO)

	# Smoothly focus camera onto the active block where the player is!
	var b_origin: Vector3 = rec["base_origin"]
	_cam_focus_target = b_origin + Vector3(0.0, 1.0, -0.6)
	_cam_target_yaw = -0.28 if (_block_idx % 2 == 1) else 0.32
	_cam_target_dist = 13.8
	if snap_camera:
		_cam_focus = _cam_focus_target
		_cam_yaw = _cam_target_yaw
		_cam_dist = _cam_target_dist

	var kicker := "WORLD %d · %s OF 30 · %s" % [int(_level["world"]), str(_level["code"]), str(_level["difficulty"])]
	var goal := CourtyardData.get_block_goal(_level, _block_idx)
	_hud.set_room_header(kicker, "%s — %s" % [str(_level["title"]), str(_cur_block["label"])], goal, _lamp_x, _block_idx, int(_level["block_count"]), str(_cur_block["shift_mode"]))
	_hud.set_trust(GameState.trust)

	if _block_idx == 0:
		_hud.show_whisper("UMBRA", "Light locks the shifting stone beneath us. Let's cross together.", 4.6)
	else:
		_hud.show_whisper("SANCTUM", "Arrived at %s. Camera locked to current block." % str(_cur_block["label"]), 4.0)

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

	# Lookup connector label & type
	_trans_conn_label = "Shifting Bridge"
	_trans_conn_type = "STAIR_L"
	var from_id := str(from_rec["data"]["id"])
	var to_id := str(to_rec["data"]["id"])
	for c_rec in _connector_nodes:
		if str(c_rec["from_id"]) == from_id and str(c_rec["to_id"]) == to_id:
			_trans_conn_label = str(c_rec["data"]["label"])
			_trans_conn_type = str(c_rec["data"]["type"])
			c_rec["rail_mat"].emission_energy_multiplier = 2.6
			c_rec["mat"].emission_energy_multiplier = 1.4

	# Move Kira & Umbra onto level_root so they travel cleanly between blocks in world space!
	_reparent_actor(_kira, _level_root, _trans_from_world)
	_reparent_actor(_umbra, _level_root, _trans_from_world + Vector3(-0.6, 0.6, -0.4))
	_ribbon_mesh.clear_surfaces()
	_trans_platform.visible = true
	_trans_platform.position = _trans_from_world + Vector3(0.0, -0.1, 0.0)

	# Pull camera back slightly during transit to show off the Infinity Castle multi-storey jump!
	_cam_target_dist = 20.5
	AdaptiveMusic.play_sfx("door")
	_trauma = 0.42
	_hud.show_whisper("SANCTUM", "Moving via %s → %s!" % [_trans_conn_label, str(to_rec["data"]["label"])], 3.2)

func _unhandled_input(event: InputEvent) -> void:
	if not _started or _transitioning:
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
	var world_hit := origin + dir * t
	return _cur_block_node.to_local(world_hit)

func _handle_pointer_down(pos: Vector2) -> void:
	_last_ptr = pos
	if _lamp_orb != null:
		var lscr := _camera.unproject_position(_lamp_orb.global_position)
		if lscr.distance_to(pos) < 56.0:
			_dragging_mode = "lamp"
			return
	if _lure_node != null and not _lure_safe:
		var cscr := _camera.unproject_position(_lure_node.global_position)
		if cscr.distance_to(pos) < 56.0:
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
		_cam_target_yaw = clampf(_cam_target_yaw - (pos.x - _last_ptr.x) * 0.008, -0.88, 0.88)
	_last_ptr = pos

func _process(delta: float) -> void:
	_sim_time += delta

	# 1. Animate distant Infinity Castle parallax pagodas
	for fl in _abyss_floaters:
		var n: Node3D = fl["node"]
		var base: Vector3 = fl["base_pos"]
		n.position.y = base.y + sin(_sim_time * float(fl["spd"]) + float(fl["phase"])) * float(fl["amp"])

	# 2. Animate shifting multi-storey blocks!
	# Active block locks steady under lantern light; inactive blocks shift/tilt in the abyss!
	for i in range(_block_nodes.size()):
		var rec: Dictionary = _block_nodes[i]
		var root: Node3D = rec["root"]
		var base_o: Vector3 = rec["base_origin"]
		var mode := str(rec["data"]["shift_mode"])
		var ph := float(rec["phase"])
		var target_pos := base_o
		var target_rot := Vector3.ZERO
		if i != _block_idx and not bool(rec["cleared"]):
			match mode:
				"RAIL_SLIDE":
					target_pos.x += sin(_sim_time * 0.9 + ph) * 0.85
				"DRIFT_VERTICAL":
					target_pos.y += sin(_sim_time * 1.1 + ph) * 0.65
				"FLIP_90":
					target_pos.y += sin(_sim_time * 0.8 + ph) * 0.35
					target_rot.z = sin(_sim_time * 0.7 + ph) * 0.14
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

	# 4. Handle block-to-block moving animation & camera focus transition!
	if _transitioning:
		_trans_time += delta
		var raw_t := clampf(_trans_time / _trans_duration, 0.0, 1.0)
		var ease_t := raw_t * raw_t * (3.0 - 2.0 * raw_t)
		var arc_y := sin(raw_t * PI) * (1.2 if _trans_conn_type.begins_with("LIFT") else 0.75)
		var mover_pos := _trans_from_world.lerp(_trans_to_world, ease_t) + Vector3(0.0, arc_y, 0.0)
		_kira.position = mover_pos
		_kira.rotation.y = atan2(_trans_to_world.x - _trans_from_world.x, _trans_to_world.z - _trans_from_world.z)
		_umbra.position = mover_pos + Vector3(-0.45, 0.65 + sin(_sim_time * 8.0) * 0.15, -0.35)
		_trans_platform.position = mover_pos + Vector3(0.0, -0.10, 0.0)
		_cam_focus_target = mover_pos + Vector3(0.0, 1.0, -0.5)
		if raw_t >= 1.0:
			_transitioning = false
			_trans_platform.visible = false
			_activate_block(_trans_to_idx, false)
	else:
		_update_active_block(delta)

	# 5. Smooth camera follow & orbit around current block focus
	_cam_focus = _cam_focus.lerp(_cam_focus_target, 1.0 - exp(-5.0 * delta))
	_cam_yaw = lerpf(_cam_yaw, _cam_target_yaw, 1.0 - exp(-5.5 * delta))
	_cam_dist = lerpf(_cam_dist, _cam_target_dist, 1.0 - exp(-4.0 * delta))
	_cam_pivot.position = _cam_focus
	var cp := cos(_cam_pitch)
	var sp := sin(_cam_pitch)
	_camera.global_position = _cam_pivot.global_position + Vector3(_cam_dist * cp * sin(_cam_yaw), -_cam_dist * sp, _cam_dist * cp * cos(_cam_yaw))
	_camera.look_at(_cam_pivot.global_position, Vector3.UP)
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

	# Kira smooth movement inside current block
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
			_hud.show_whisper("ECHO CHIME", "\"Patience anchors even the shifting stone.\" (+12 Trust)", 4.6)

	# Sweeping Moonwell Glare
	if _glare_node != null and not block_cleared:
		_glare_x += _glare_dir * float(_cur_block["glare_speed"]) * delta
		if _glare_x > float(_cur_block["glare_max_x"]):
			_glare_x = float(_cur_block["glare_max_x"])
			_glare_dir = -1.0
		elif _glare_x < float(_cur_block["glare_min_x"]):
			_glare_x = float(_cur_block["glare_min_x"])
			_glare_dir = 1.0
		_glare_node.position.x = _glare_x

	# Project Umbra from Lantern through Kira onto the block's back wall seam
	var lpos := Vector3(_lamp_x, CourtyardData.LAMP_Y, CourtyardData.LAMP_Z)
	var ktop := Vector3(_kira_pos.x, 1.72, _kira_pos.z)
	var dir := ktop - lpos
	var proj := Vector3(_kira_pos.x, 0.0, _kira_pos.z - 0.95)
	var on_wall := false
	if dir.z < -0.25:
		var t_wall := (CourtyardData.WALL_Z - lpos.z) / dir.z
		var wx := lpos.x + dir.x * t_wall
		var wy := lpos.y + dir.y * t_wall
		on_wall = wy > 0.22 and absf(wx) < 4.25
		proj = Vector3(clampf(wx, -4.0, 4.0), clampf(wy, 0.28, 3.2) if on_wall else 0.0, CourtyardData.WALL_Z + 0.08 if on_wall else clampf(_kira_pos.z + dir.z, -3.1, 2.5))

	_umbra_cd = maxf(0.0, _umbra_cd - delta)
	_glare_cd = maxf(0.0, _glare_cd - delta)
	_resist_cd = maxf(0.0, _resist_cd - delta)

	# Chime Lure check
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
			_hud.show_whisper("UMBRA", "Thank you for sheltering the chime. (+15 Trust)", 4.2)
		elif not _lure_sated and proj.distance_to(_lure_pos) < 3.4:
			lure_pull = true

	var target_pos := proj
	var target_wall := on_wall
	var sw_sh: Vector3 = _cur_block["sw_shadow"]
	var near_sw := on_wall and Vector2(proj.x - sw_sh.x, proj.y - sw_sh.y).length() < 0.98
	var glare_hit := _glare_node != null and not block_cleared and absf(_umbra_pos.x - _glare_x) < 0.95 and _umbra_wall and not (bool(_cur_block["has_pillar"]) and absf(_umbra_pos.x - float(_cur_block["pillar_pos"].x)) < 0.95)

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
			_hud.show_whisper("UMBRA", "Cold glare! Shade me behind the pillar.", 3.0)
	elif lure_pull:
		next_fsm = "INVESTIGATE"
		target_pos = Vector3(_lure_pos.x, 0.1, _lure_pos.z)
		target_wall = false
		if _resist_cd <= 0.0:
			_resist_cd = 6.0
			_hud.show_whisper("UMBRA", "Drag the teal Chime Lure to the alcove first.", 4.2)
	elif near_sw and GameState.trust >= 30:
		next_fsm = "COOPERATE"
		target_pos = Vector3(sw_sh.x, sw_sh.y, CourtyardData.WALL_Z + 0.08)
		target_wall = true

	if next_fsm != _umbra_fsm and _umbra_cd <= 0.0:
		_umbra_fsm = next_fsm
		_umbra_cd = 0.35
		_umbra_badge.text = _umbra_fsm

	_umbra_pos = _umbra_pos.lerp(target_pos, 1.0 - exp(-5.8 * delta))
	_umbra_wall = target_wall or _umbra_pos.y > 0.25
	_umbra.position = _umbra_pos
	_rebuild_ribbon()

	# Switches & Block/Level Clear
	var sw_b: Vector3 = _cur_block["sw_body"]
	var prev_b := _sw_body_active
	var prev_s := _sw_shadow_active
	_sw_body_active = Vector2(_kira_pos.x - sw_b.x, _kira_pos.z - sw_b.z).length() < 0.88
	_sw_shadow_active = _umbra_wall and Vector2(_umbra_pos.x - sw_sh.x, _umbra_pos.y - sw_sh.y).length() < 0.84 and _umbra_fsm == "COOPERATE"

	_sw_body_mat.emission_energy_multiplier = 2.0 if _sw_body_active else 0.32
	_sw_shadow_mat.emission_energy_multiplier = 2.2 if _sw_shadow_active else 0.42
	if (_sw_body_active and not prev_b) or (_sw_shadow_active and not prev_s):
		AdaptiveMusic.play_sfx("switch")

	if not block_cleared and _sw_body_active and _sw_shadow_active:
		_hold_door_timer += delta
		if _hold_door_timer >= 0.42:
			_block_nodes[_block_idx]["cleared"] = true
			if _block_idx < _block_nodes.size() - 1:
				# Connected block cleared! Launch moving transition & camera focus!
				GameState.shift_trust(5)
				_start_block_transition(_block_idx + 1)
			else:
				# Final gateBlock cleared! Level complete!
				_level_cleared = true
				var lvl_num := int(_level["level"])
				GameState.mark_level_cleared(lvl_num)
				GameState.shift_trust(8)
				AdaptiveMusic.play_sfx("door")
				_trauma = 0.50
				_hud.refresh_level_badges()
				var is_last := GameState.room_index >= _levels.size() - 1
				var ending_title := "Ending A — Dawn Together" if GameState.trust >= 75 else ("Ending — Cautious Allies" if GameState.trust >= 45 else "Ending B — The Long Light")
				get_tree().create_timer(0.85).timeout.connect(func():
					_hud.show_end_modal(
						"Shifting Sanctum Complete" if is_last else "World %d · %s Unsealed" % [int(_level["world"]), str(_level["code"])],
						ending_title if is_last else "%s Cleared!" % str(_level["title"]),
						"%s Final Trust: %d%%" % [str(_level["summary"]), GameState.trust] if is_last else "%d/%d connected blocks cleared · Trust: %d%%" % [int(_level["block_count"]), int(_level["block_count"]), GameState.trust],
						"Play From L01" if is_last else "Next Level →"
					)
				)
	elif not block_cleared:
		_hold_door_timer = maxf(0.0, _hold_door_timer - delta * 1.5)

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
