# res://scripts/main.gd
# Shadow Soul — 3D Temple Courtyard (Godot 4.8-stable).
# Implements the attached HTML prototype in full native 3D with Jolt Physics,
# orbiting camera, Kira + amber lantern, living shadow Umbra climbing the wall seam,
# draggable overhead brass lantern with pendulum sway, Chime Lure + Safe Alcove,
# sweeping Moonwell Glare + stone pillar shield, Echo Chime, and sliding Dawn Door.
extends Node3D

var _world_env: WorldEnvironment
var _cam_pivot: Node3D
var _camera: Camera3D
var _room_root: Node3D
var _hud: CourtyardHud

# Camera orbit state
var _cam_yaw: float = 0.34
var _cam_target_yaw: float = 0.34
var _cam_pitch: float = -0.44
var _cam_dist: float = 14.6
var _trauma: float = 0.0

# Actors & dynamic nodes
var _kira: Node3D
var _kira_pos: Vector3 = Vector3(-2.6, 0.0, 0.6)
var _kira_target: Vector3 = Vector3(-2.6, 0.0, 0.6)
var _kira_phase: float = 0.0
var _kira_walking: bool = false

var _umbra: Node3D
var _umbra_eye_l: MeshInstance3D
var _umbra_eye_r: MeshInstance3D
var _umbra_badge: Label3D
var _umbra_pos: Vector3 = Vector3(-2.4, 0.0, -0.2)
var _umbra_wall: bool = false
var _umbra_fsm: String = "FOLLOW"
var _umbra_cd: float = 0.0
var _lure_sated: bool = false
var _glare_cd: float = 0.0
var _resist_cd: float = 0.0
var _ribbon: MeshInstance3D
var _ribbon_mesh: ImmediateMesh

var _lamp_pivot: Node3D
var _lamp_orb: MeshInstance3D
var _lamp_light: SpotLight3D
var _lamp_x: float = -0.9
var _lamp_target_x: float = -0.9
var _lamp_swing: float = 0.0
var _lamp_swing_vel: float = 0.0

var _door_left: MeshInstance3D
var _door_right: MeshInstance3D
var _door_glow_mat: StandardMaterial3D
var _sw_body_mat: StandardMaterial3D
var _sw_shadow_mat: StandardMaterial3D

var _lure_node: Node3D
var _lure_pos: Vector3 = Vector3.ZERO
var _lure_safe: bool = false

var _glare_node: Node3D
var _glare_x: float = -2.8
var _glare_dir: float = 1.0

var _echo_node: MeshInstance3D
var _echo_collected: bool = false

var _rooms: Array[Dictionary] = []
var _room: Dictionary = {}
var _started: bool = false
var _cleared: bool = false
var _sw_body_active: bool = false
var _sw_shadow_active: bool = false
var _hold_door_timer: float = 0.0
var _door_open: float = 0.0
var _dragging_mode: String = ""
var _last_ptr: Vector2 = Vector2.ZERO

func _ready() -> void:
	_rooms = CourtyardData.get_rooms()
	_setup_env()
	_setup_camera()
	_room_root = Node3D.new()
	add_child(_room_root)
	_build_hud()
	_load_room(0)

func _setup_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.082, 0.110, 0.180)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.40, 0.62)
	env.ambient_light_energy = 0.56
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.11, 0.15, 0.24)
	env.fog_density = 0.015

	_world_env = WorldEnvironment.new()
	_world_env.environment = env
	add_child(_world_env)

	# Cool moonlight fill (no shadow so the Amber Lantern is our single hero shadow caster)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.68, 0.78, 1.0)
	moon.light_energy = 0.52
	moon.shadow_enabled = false
	moon.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	add_child(moon)

func _setup_camera() -> void:
	_cam_pivot = Node3D.new()
	_cam_pivot.position = Vector3(0.0, 1.05, -1.1)
	add_child(_cam_pivot)

	_camera = Camera3D.new()
	_camera.fov = 40.0
	_camera.current = true
	_cam_pivot.add_child(_camera)

func _build_hud() -> void:
	_hud = CourtyardHud.new()
	_hud.start_pressed.connect(func():
		_started = true
		AdaptiveMusic.set_track("prologue_belfry_drift")
	)
	_hud.next_pressed.connect(func():
		if GameState.room_index >= _rooms.size() - 1:
			GameState.reset_run()
			_load_room(0)
		else:
			_load_room(GameState.room_index + 1)
	)
	_hud.replay_pressed.connect(func(): _load_room(GameState.room_index))
	_hud.reset_pressed.connect(func(): _load_room(GameState.room_index))
	_hud.audio_toggled.connect(func():
		GameState.muted = not GameState.muted
		_hud.set_audio_label(GameState.muted)
	)
	_hud.lamp_slider_changed.connect(func(v: float): _lamp_target_x = clampf(v, -4.0, 4.0))
	_hud.cam_orbit_pressed.connect(func(d: int): _cam_target_yaw = clampf(_cam_target_yaw + float(d) * 0.32, -0.78, 0.78))
	_hud.cam_center_pressed.connect(func(): _cam_target_yaw = -0.32 if GameState.room_index == 2 else 0.34)
	add_child(_hud)
	_hud.set_audio_label(GameState.muted)
	GameState.trust_changed.connect(func(v: int): _hud.set_trust(v))

func _mat(col: Color, rough: float = 0.85, metallic: float = 0.05, emit_col: Color = Color(0, 0, 0), emit_e: float = 0.0) -> StandardMaterial3D:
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

func _load_room(idx: int) -> void:
	GameState.room_index = clampi(idx, 0, _rooms.size() - 1)
	_room = _rooms[GameState.room_index]
	for c in _room_root.get_children():
		c.queue_free()

	_cleared = false
	_door_open = 0.0
	_hold_door_timer = 0.0
	_sw_body_active = false
	_sw_shadow_active = false
	_lure_sated = false
	_lure_safe = false
	_glare_cd = 0.0
	_resist_cd = 0.0
	_umbra_fsm = "FOLLOW"
	_umbra_cd = 0.0
	_echo_collected = false
	_lamp_x = float(_room["lamp_start"])
	_lamp_target_x = _lamp_x
	_lamp_swing = 0.0
	_lamp_swing_vel = 0.0
	_kira_pos = _room["kira_start"]
	_kira_target = _kira_pos
	_umbra_pos = _kira_pos + Vector3(0.4, 0.0, -0.8)
	_cam_target_yaw = -0.32 if GameState.room_index == 2 else 0.34

	var stone_a := _mat(Color(0.69, 0.63, 0.56))
	var stone_b := _mat(Color(0.61, 0.56, 0.49))
	var wall_mat := _mat(Color(0.60, 0.54, 0.48))
	var trim_mat := _mat(Color(0.74, 0.66, 0.55), 0.72)
	var brass_mat := _mat(Color(0.78, 0.56, 0.25), 0.34, 0.78)
	var dark_stone := _mat(Color(0.46, 0.42, 0.38))

	# 1. Courtyard plinth + checkerboard sandstone floor
	_add_box(_room_root, Vector3(0.0, -0.5, -0.2), Vector3(9.9, 1.0, 7.9), dark_stone)
	var tw := CourtyardData.FLOOR_W / 8.0
	var td := CourtyardData.FLOOR_D / 6.0
	for rz in range(6):
		for cx in range(8):
			var px := -4.8 + (float(cx) + 0.5) * tw
			var pz := -4.0 + (float(rz) + 0.5) * td
			_add_box(_room_root, Vector3(px, 0.01, pz), Vector3(tw - 0.03, 0.04, td - 0.03), stone_a if (cx + rz) % 2 == 0 else stone_b)

	# 2. Carved back temple wall + pilasters + arched moonlit windows
	_add_box(_room_root, Vector3(0.0, 2.2, -4.38), Vector3(9.9, 4.4, 0.76), wall_mat)
	for px in [-4.35, -1.52, 1.52, 4.35]:
		_add_box(_room_root, Vector3(px, 2.35, -3.9), Vector3(0.56, 4.7, 0.28), trim_mat)
		_add_box(_room_root, Vector3(px, 4.72, -3.95), Vector3(0.74, 0.22, 0.52), trim_mat)
	_add_box(_room_root, Vector3(0.0, 4.48, -4.35), Vector3(10.1, 0.24, 0.92), trim_mat)
	var win_mat := _mat(Color(0.28, 0.40, 0.64), 0.3, 0.1, Color(0.32, 0.48, 0.82), 0.65)
	for wx in [-2.95, 2.95]:
		_add_box(_room_root, Vector3(wx, 2.7, -3.98), Vector3(1.1, 1.7, 0.06), win_mat)

	# Stepped ruined side walls
	_add_box(_room_root, Vector3(-5.05, 1.95, -2.55), Vector3(0.52, 3.9, 2.9), wall_mat)
	_add_box(_room_root, Vector3(-5.05, 1.15, -0.1), Vector3(0.52, 2.3, 2.1), wall_mat)
	_add_box(_room_root, Vector3(-5.05, 0.55, 1.9), Vector3(0.52, 1.1, 2.0), wall_mat)
	_add_box(_room_root, Vector3(5.05, 1.1, -2.95), Vector3(0.48, 2.2, 2.1), wall_mat)
	_add_box(_room_root, Vector3(5.05, 0.36, 0.45), Vector3(0.48, 0.72, 4.75), wall_mat)

	# 3. Sliding Dawn Door
	_add_box(_room_root, Vector3(0.0, 1.42, -3.98), Vector3(2.15, 2.86, 0.14), brass_mat)
	_door_glow_mat = _mat(Color(0.22, 0.26, 0.38), 0.4, 0.0, Color(0.96, 0.74, 0.36), 0.18)
	_add_box(_room_root, Vector3(0.0, 1.34, -3.95), Vector3(1.76, 2.66, 0.08), _door_glow_mat)
	var leaf_mat := _mat(Color(0.28, 0.25, 0.22), 0.72, 0.25)
	_door_left = _add_box(_room_root, Vector3(-0.44, 1.34, -3.90), Vector3(0.86, 2.64, 0.10), leaf_mat)
	_door_right = _add_box(_room_root, Vector3(0.44, 1.34, -3.90), Vector3(0.86, 2.64, 0.10), leaf_mat)

	# 4. Switches (Kira floor plate + Umbra wall seal)
	_sw_body_mat = _mat(Color(0.96, 0.72, 0.34, 0.85), 0.4, 0.2, Color(0.96, 0.72, 0.34), 0.35)
	var sb_pos: Vector3 = _room["sw_body"]
	_add_box(_room_root, Vector3(sb_pos.x, 0.05, sb_pos.z), Vector3(1.3, 0.06, 1.3), _sw_body_mat)

	_sw_shadow_mat = _mat(Color(0.44, 0.50, 0.88), 0.4, 0.2, Color(0.50, 0.56, 0.96), 0.45)
	var ss_pos: Vector3 = _room["sw_shadow"]
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.40
	tm.outer_radius = 0.56
	ring.mesh = tm
	ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	ring.position = Vector3(ss_pos.x, ss_pos.y, CourtyardData.WALL_Z + 0.05)
	ring.material_override = _sw_shadow_mat
	_room_root.add_child(ring)

	# 5. Overhead brass rail & swinging Amber Lantern (single hero shadow caster)
	_add_box(_room_root, Vector3(-4.15, 1.15, CourtyardData.LAMP_Z), Vector3(0.22, 2.3, 0.22), brass_mat)
	_add_box(_room_root, Vector3(4.15, 1.15, CourtyardData.LAMP_Z), Vector3(0.22, 2.3, 0.22), brass_mat)
	_add_box(_room_root, Vector3(0.0, 2.30, CourtyardData.LAMP_Z), Vector3(8.5, 0.08, 0.08), brass_mat)

	_lamp_pivot = Node3D.new()
	_lamp_pivot.position = Vector3(_lamp_x, 2.30, CourtyardData.LAMP_Z)
	_room_root.add_child(_lamp_pivot)

	_add_box(_lamp_pivot, Vector3(0.0, -0.22, 0.0), Vector3(0.04, 0.44, 0.04), brass_mat)
	_lamp_orb = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.24
	sm.height = 0.48
	_lamp_orb.mesh = sm
	_lamp_orb.position = Vector3(0.0, -0.45, 0.0)
	_lamp_orb.material_override = _mat(Color(1.0, 0.92, 0.70), 0.2, 0.0, Color(0.96, 0.72, 0.34), 2.4)
	_lamp_pivot.add_child(_lamp_orb)

	_lamp_light = SpotLight3D.new()
	_lamp_light.light_color = Color(1.0, 0.80, 0.48)
	_lamp_light.light_energy = 10.5
	_lamp_light.spot_range = 18.0
	_lamp_light.spot_angle = 62.0
	_lamp_light.shadow_enabled = true
	_lamp_light.position = Vector3(0.0, -0.45, 0.0)
	_lamp_pivot.add_child(_lamp_light)

	# 6. Optional Chime Lure + Safe Alcove (Chamber 2)
	_lure_node = null
	if bool(_room["has_lure"]):
		var sa: Vector3 = _room["safe_alcove"]
		var sa_mat := _mat(Color(0.18, 0.77, 0.71), 0.5, 0.0, Color(0.18, 0.77, 0.71), 0.38)
		_add_box(_room_root, Vector3(sa.x, 0.04, sa.z), Vector3(1.65, 0.04, 1.55), sa_mat)

		_lure_pos = _room["lure_start"]
		_lure_node = Node3D.new()
		_lure_node.position = _lure_pos
		var lm := MeshInstance3D.new()
		var ls := SphereMesh.new()
		ls.radius = 0.24
		ls.height = 0.48
		lm.mesh = ls
		lm.material_override = _mat(Color(0.45, 0.95, 0.90), 0.2, 0.0, Color(0.18, 0.77, 0.71), 1.8)
		_lure_node.add_child(lm)
		_room_root.add_child(_lure_node)

	# 7. Optional Stone Pillar & Sweeping Moonwell Glare (Chamber 3)
	if bool(_room["has_pillar"]):
		var p_pos: Vector3 = _room["pillar_pos"]
		var p_sz: Vector3 = _room["pillar_size"]
		_add_box(_room_root, p_pos, p_sz, _mat(Color(0.52, 0.50, 0.48)), true)
		_add_box(_room_root, Vector3(p_pos.x, p_sz.y + 0.14, p_pos.z), Vector3(p_sz.x + 0.28, 0.28, p_sz.z + 0.28), trim_mat)

	_glare_node = null
	if bool(_room["has_glare"]):
		_glare_x = -2.8
		_glare_dir = 1.0
		_glare_node = Node3D.new()
		_glare_node.position = Vector3(_glare_x, 0.0, -3.2)
		var g_mat := _mat(Color(0.36, 0.62, 1.0, 0.35), 0.2, 0.0, Color(0.36, 0.62, 1.0), 1.3)
		g_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_add_box(_glare_node, Vector3(0.0, 1.6, -0.72), Vector3(2.2, 3.2, 0.08), g_mat)
		_add_box(_glare_node, Vector3(0.0, 0.05, 0.0), Vector3(2.2, 0.04, 1.5), g_mat)
		_room_root.add_child(_glare_node)

	# 8. Optional Echo Chime
	_echo_node = null
	if bool(_room["has_echo"]):
		_echo_node = MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.22
		es.height = 0.48
		es.radial_segments = 4
		es.rings = 1
		_echo_node.mesh = es
		_echo_node.position = _room["echo_pos"]
		_echo_node.material_override = _mat(Color(0.50, 1.0, 0.96), 0.1, 0.0, Color(0.18, 0.77, 0.71), 2.1)
		_room_root.add_child(_echo_node)

	# 9. Kira (Explorer with warm cloak & hand lantern)
	_build_kira()
	# 10. Umbra (living silhouette with mood eyes, FSM badge & shadow ribbon)
	_build_umbra()

	_hud.set_room_header(str(_room["kicker"]), str(_room["title"]), str(_room["goal"]), _lamp_x)
	_hud.set_trust(GameState.trust)
	_hud.show_whisper(str(_room["enter_speaker"]), str(_room["enter_text"]), 5.2)

func _build_kira() -> void:
	_kira = Node3D.new()
	_kira.position = _kira_pos
	var cloak := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.32
	cm.height = 0.95
	cloak.mesh = cm
	cloak.position = Vector3(0.0, 0.50, 0.0)
	cloak.material_override = _mat(Color(0.85, 0.52, 0.20), 0.8)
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
	hand_lamp.material_override = _mat(Color(1.0, 0.90, 0.60), 0.2, 0.0, Color(0.96, 0.72, 0.34), 2.0)
	_kira.add_child(hand_lamp)
	_room_root.add_child(_kira)

func _build_umbra() -> void:
	_umbra = Node3D.new()
	_umbra.position = _umbra_pos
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
	_umbra_eye_l = MeshInstance3D.new()
	_umbra_eye_l.mesh = es
	_umbra_eye_l.position = Vector3(-0.10, 0.78, 0.11)
	_umbra_eye_l.material_override = eye_mat
	_umbra.add_child(_umbra_eye_l)

	_umbra_eye_r = MeshInstance3D.new()
	_umbra_eye_r.mesh = es
	_umbra_eye_r.position = Vector3(0.10, 0.78, 0.11)
	_umbra_eye_r.material_override = eye_mat
	_umbra.add_child(_umbra_eye_r)

	_umbra_badge = Label3D.new()
	_umbra_badge.position = Vector3(0.0, 1.32, 0.08)
	_umbra_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_umbra_badge.font_size = 38
	_umbra_badge.pixel_size = 0.005
	_umbra_badge.text = "FOLLOW"
	_umbra_badge.modulate = Color(0.92, 0.94, 1.0)
	_umbra.add_child(_umbra_badge)
	_room_root.add_child(_umbra)

	_ribbon_mesh = ImmediateMesh.new()
	_ribbon = MeshInstance3D.new()
	_ribbon.mesh = _ribbon_mesh
	_ribbon.material_override = _mat(Color(0.06, 0.07, 0.16, 0.80), 0.9)
	_room_root.add_child(_ribbon)

func _unhandled_input(event: InputEvent) -> void:
	if not _started:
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

func _hit_plane_y(screen_pos: Vector2, plane_y: float) -> Variant:
	var origin := _camera.project_ray_origin(screen_pos)
	var dir := _camera.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.001:
		return null
	var t := (plane_y - origin.y) / dir.y
	if t <= 0.0:
		return null
	return origin + dir * t

func _handle_pointer_down(pos: Vector2) -> void:
	_last_ptr = pos
	# Check Lantern drag
	if _lamp_orb != null:
		var lscr := _camera.unproject_position(_lamp_orb.global_position)
		if lscr.distance_to(pos) < 54.0:
			_dragging_mode = "lamp"
			return
	# Check Chime Lure drag
	if _lure_node != null and not _lure_safe:
		var cscr := _camera.unproject_position(_lure_node.global_position)
		if cscr.distance_to(pos) < 54.0:
			_dragging_mode = "lure"
			return
	# Floor tap-to-move Kira
	var fhit: Variant = _hit_plane_y(pos, 0.0)
	if fhit is Vector3:
		var hp: Vector3 = fhit
		if hp.x >= -4.8 and hp.x <= 4.8 and hp.z >= -4.0 and hp.z <= 2.6:
			_kira_target = Vector3(clampf(hp.x, -4.3, 4.3), 0.0, clampf(hp.z, -3.35, 1.45))

func _handle_pointer_drag(pos: Vector2) -> void:
	if _dragging_mode == "lamp":
		var p: Variant = _hit_plane_y(pos, CourtyardData.LAMP_Y)
		if p is Vector3:
			_lamp_target_x = clampf(p.x, -4.0, 4.0)
			_hud.set_lamp_slider(_lamp_target_x)
	elif _dragging_mode == "lure" and _lure_node != null:
		var p2: Variant = _hit_plane_y(pos, 0.36)
		if p2 is Vector3:
			_lure_pos = Vector3(clampf(p2.x, -4.2, 4.2), 0.36, clampf(p2.z, -3.4, 1.2))
			_lure_node.position = _lure_pos
	elif _dragging_mode == "orbit":
		_cam_target_yaw = clampf(_cam_target_yaw - (pos.x - _last_ptr.x) * 0.008, -0.78, 0.78)
	_last_ptr = pos

func _process(delta: float) -> void:
	# Smooth orbiting Camera3D
	_cam_yaw = lerpf(_cam_yaw, _cam_target_yaw, 1.0 - exp(-6.0 * delta))
	var cp := cos(_cam_pitch)
	var sp := sin(_cam_pitch)
	_camera.global_position = _cam_pivot.global_position + Vector3(_cam_dist * cp * sin(_cam_yaw), -_cam_dist * sp, _cam_dist * cp * cos(_cam_yaw))
	_camera.look_at(_cam_pivot.global_position, Vector3.UP)
	if _trauma > 0.002:
		var s := _trauma * _trauma * 0.16
		_camera.h_offset = randf_range(-s, s)
		_camera.v_offset = randf_range(-s, s)
		_trauma = maxf(0.0, _trauma - delta * 2.2)
	else:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0

	# Lantern slide + pendulum sway
	var prev_lx := _lamp_x
	_lamp_x = lerpf(_lamp_x, _lamp_target_x, 1.0 - exp(-10.0 * delta))
	var lamp_vel := (_lamp_x - prev_lx) / maxf(delta, 0.001)
	_lamp_swing_vel += (-_lamp_swing * 28.0 - _lamp_swing_vel * 4.2 - lamp_vel * 0.16) * delta
	_lamp_swing = clampf(_lamp_swing + _lamp_swing_vel * delta, -0.45, 0.45)
	if _lamp_pivot != null:
		_lamp_pivot.position = Vector3(_lamp_x, 2.30, CourtyardData.LAMP_Z)
		_lamp_pivot.rotation.z = _lamp_swing
	if _lamp_light != null:
		_lamp_light.look_at(_kira_pos + Vector3(0.0, 0.6, -1.5), Vector3.UP)

	# Kira smooth movement
	var diff := _kira_target - _kira_pos
	diff.y = 0.0
	if diff.length() > 0.06 and not _cleared:
		var step := diff.normalized() * minf(diff.length(), 3.5 * delta)
		_kira_pos += step
		_kira_walking = true
		_kira_phase += delta * 11.0
		_kira.rotation.y = lerp_angle(_kira.rotation.y, atan2(diff.x, diff.z), 1.0 - exp(-10.0 * delta))
		_kira.position = _kira_pos + Vector3(0.0, absf(sin(_kira_phase)) * 0.08, 0.0)
	else:
		_kira_walking = false
		_kira.position = _kira_pos

	# Echo Chime pickup
	if _echo_node != null and not _echo_collected:
		_echo_node.position.y = float(_room["echo_pos"].y) + sin(Time.get_ticks_msec() * 0.004) * 0.10
		if _kira_pos.distance_to(_room["echo_pos"]) < 0.9:
			_echo_collected = true
			_echo_node.visible = false
			GameState.echo_count += 1
			GameState.shift_trust(12)
			AdaptiveMusic.play_sfx("echo")
			_hud.show_whisper("ECHO CHIME", "\"If a shadow will not hurry, wait for it.\" (+12 Trust)", 5.2)

	# Sweeping Moonwell Glare
	if _glare_node != null and not _cleared:
		_glare_x += _glare_dir * float(_room["glare_speed"]) * delta
		if _glare_x > float(_room["glare_max_x"]):
			_glare_x = float(_room["glare_max_x"])
			_glare_dir = -1.0
		elif _glare_x < float(_room["glare_min_x"]):
			_glare_x = float(_room["glare_min_x"])
			_glare_dir = 1.0
		_glare_node.position.x = _glare_x

	# Project Umbra from Lantern through Kira onto the back wall seam
	var lpos := Vector3(_lamp_x, CourtyardData.LAMP_Y, CourtyardData.LAMP_Z)
	var ktop := Vector3(_kira_pos.x, 1.72, _kira_pos.z)
	var dir := ktop - lpos
	var proj := Vector3(_kira_pos.x, 0.0, _kira_pos.z - 1.0)
	var on_wall := false
	if dir.z < -0.25:
		var t_wall := (CourtyardData.WALL_Z - lpos.z) / dir.z
		var wx := lpos.x + dir.x * t_wall
		var wy := lpos.y + dir.y * t_wall
		on_wall = wy > 0.22 and absf(wx) < 4.65
		proj = Vector3(clampf(wx, -4.45, 4.45), clampf(wy, 0.25, 3.6) if on_wall else 0.0, CourtyardData.WALL_Z + 0.06 if on_wall else clampf(_kira_pos.z + dir.z, -3.7, 2.5))

	_umbra_cd = maxf(0.0, _umbra_cd - delta)
	_glare_cd = maxf(0.0, _glare_cd - delta)
	_resist_cd = maxf(0.0, _resist_cd - delta)

	# Chime Lure check
	var lure_pull := false
	if _lure_node != null and not _lure_safe:
		var sa: Vector3 = _room["safe_alcove"]
		if Vector2(_lure_pos.x - sa.x, _lure_pos.z - sa.z).length() < 0.9:
			_lure_safe = true
			_lure_pos = Vector3(sa.x, 0.36, sa.z)
			_lure_node.position = _lure_pos
			_lure_sated = true
			GameState.shift_trust(15)
			AdaptiveMusic.play_sfx("trust")
			_hud.show_whisper("UMBRA", "Warm... thank you. Now I am ready. (+15 Trust)", 4.4)
		elif not _lure_sated and proj.distance_to(_lure_pos) < 3.5:
			lure_pull = true

	var target_pos := proj
	var target_wall := on_wall
	var sw_sh: Vector3 = _room["sw_shadow"]
	var near_sw := on_wall and Vector2(proj.x - sw_sh.x, proj.y - sw_sh.y).length() < 0.95
	var glare_hit := _glare_node != null and not _cleared and absf(_umbra_pos.x - _glare_x) < 0.9 and _umbra_wall and not (bool(_room["has_pillar"]) and absf(_umbra_pos.x - float(_room["pillar_pos"].x)) < 0.95)

	var next_fsm := "FOLLOW"
	if _cleared:
		next_fsm = "COOPERATE"
		target_pos = Vector3(sw_sh.x, sw_sh.y, CourtyardData.WALL_Z + 0.06)
		target_wall = true
	elif glare_hit:
		next_fsm = "HIDE"
		target_pos = Vector3(float(_room["pillar_pos"].x), 0.65, CourtyardData.WALL_Z + 0.06)
		target_wall = true
		if _glare_cd <= 0.0:
			_glare_cd = 2.6
			GameState.shift_trust(-4)
			AdaptiveMusic.play_sfx("glare")
			_trauma = 0.42
			_hud.show_whisper("UMBRA", "Too bright—shade me behind the stone pillar!", 3.2)
	elif lure_pull:
		next_fsm = "INVESTIGATE"
		target_pos = Vector3(_lure_pos.x, 0.1, _lure_pos.z)
		target_wall = false
		if _resist_cd <= 0.0:
			_resist_cd = 6.0
			_hud.show_whisper("UMBRA", "It hums like rain... drag the teal bell to the alcove first.", 4.6)
	elif near_sw and GameState.trust >= 35:
		next_fsm = "COOPERATE"
		target_pos = Vector3(sw_sh.x, sw_sh.y, CourtyardData.WALL_Z + 0.06)
		target_wall = true

	if next_fsm != _umbra_fsm and _umbra_cd <= 0.0:
		_umbra_fsm = next_fsm
		_umbra_cd = 0.35
		_umbra_badge.text = _umbra_fsm

	_umbra_pos = _umbra_pos.lerp(target_pos, 1.0 - exp(-5.8 * delta))
	_umbra_wall = target_wall or _umbra_pos.y > 0.25
	_umbra.position = _umbra_pos
	_rebuild_ribbon()

	# Switches & Dawn Door unlock
	var sw_b: Vector3 = _room["sw_body"]
	var prev_b := _sw_body_active
	var prev_s := _sw_shadow_active
	_sw_body_active = Vector2(_kira_pos.x - sw_b.x, _kira_pos.z - sw_b.z).length() < 0.85
	_sw_shadow_active = _umbra_wall and Vector2(_umbra_pos.x - sw_sh.x, _umbra_pos.y - sw_sh.y).length() < 0.78 and _umbra_fsm == "COOPERATE"

	_sw_body_mat.emission_energy_multiplier = 2.0 if _sw_body_active else 0.35
	_sw_shadow_mat.emission_energy_multiplier = 2.2 if _sw_shadow_active else 0.45
	if (_sw_body_active and not prev_b) or (_sw_shadow_active and not prev_s):
		AdaptiveMusic.play_sfx("switch")

	if not _cleared and _sw_body_active and _sw_shadow_active:
		_hold_door_timer += delta
		if _hold_door_timer >= 0.45:
			_cleared = true
			GameState.shift_trust(10 if GameState.room_index == 0 else 8)
			AdaptiveMusic.play_sfx("door")
			_trauma = 0.52
			_hud.show_whisper(str(_room["clear_speaker"]), str(_room["clear_text"]), 5.0)
			var is_last := GameState.room_index >= _rooms.size() - 1
			var ending_title := "Ending A — Dawn Together" if GameState.trust >= 75 else ("Ending — Cautious Allies" if GameState.trust >= 45 else "Ending B — The Long Light")
			get_tree().create_timer(0.9).timeout.connect(func():
				_hud.show_end_modal(
					"Journey Prototype Complete" if is_last else "Dawn Door Unsealed",
					ending_title if is_last else "%s Cleared!" % str(_room["title"]),
					"%s Final Trust: %d%%" % [str(_room["clear_body"]), GameState.trust] if is_last else str(_room["clear_body"]),
					"Play From Room 01" if is_last else "Next Chamber →"
				)
			)
	elif not _cleared:
		_hold_door_timer = maxf(0.0, _hold_door_timer - delta * 1.5)

	if _cleared:
		_door_open = lerpf(_door_open, 1.0, 1.0 - exp(-3.2 * delta))
		_door_left.position.x = -0.44 - _door_open * 0.78
		_door_right.position.x = 0.44 + _door_open * 0.78
		_door_glow_mat.emission_energy_multiplier = 0.2 + _door_open * 2.2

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
