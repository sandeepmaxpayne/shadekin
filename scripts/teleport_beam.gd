extends Node3D
## Reusable 3D teleport beam & runic arrival/exit effect for Shadekin.
## Contains BeamCylinder, RuneRings (3 counter-rotating bands), FloorRipple, and ArrivalParticles.

signal finished()

@onready var _beam: MeshInstance3D = $BeamCylinder
@onready var _rings_root: Node3D = $RuneRings
@onready var _ring_low: MeshInstance3D = $RuneRings/RingLow
@onready var _ring_mid: MeshInstance3D = $RuneRings/RingMid
@onready var _ring_high: MeshInstance3D = $RuneRings/RingHigh
@onready var _floor_ripple: MeshInstance3D = $FloorRipple
@onready var _particles: GPUParticles3D = $ArrivalParticles

var _beam_mat: StandardMaterial3D
var _ripple_mat: StandardMaterial3D
var _ring_mats: Array[StandardMaterial3D] = []
var _active_tween: Tween = null
var _is_playing: bool = false
var _uv_scroll: float = 0.0

func _ready() -> void:
	_setup_materials()
	visible = false

func _setup_materials() -> void:
	# 1. BeamCylinder: Unshaded additive vertical cyan-to-gold gradient scrolling upward
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.78)
	var grad := Gradient.new()
	grad.set_color(0, Color(0.18, 0.88, 0.92, 0.0))
	grad.add_point(0.18, Color(0.20, 0.92, 0.92, 0.82))
	grad.add_point(0.55, Color(0.96, 0.78, 0.36, 0.65))
	grad.set_color(1, Color(1.0, 0.88, 0.56, 0.0))
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_LINEAR
	gtex.fill_from = Vector2(0.0, 1.0)
	gtex.fill_to = Vector2(0.0, 0.0)
	gtex.width = 64
	gtex.height = 256
	_beam_mat.albedo_texture = gtex
	if _beam != null:
		_beam.material_override = _beam_mat

	# 2. RuneRings: 3 counter-rotating glowing cyan/amber bands stacked at y=0.2, 1.2, 2.4
	var ring_colors: Array[Color] = [
		Color(0.24, 0.94, 0.90, 0.88),
		Color(0.98, 0.78, 0.38, 0.82),
		Color(0.32, 0.90, 1.0, 0.76),
	]
	var ring_nodes: Array[MeshInstance3D] = [_ring_low, _ring_mid, _ring_high]
	_ring_mats.clear()
	for i in range(ring_nodes.size()):
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.albedo_color = ring_colors[i]
		_ring_mats.append(rm)
		if ring_nodes[i] != null:
			ring_nodes[i].material_override = rm

	# 3. FloorRipple: Expanding circular cyan runic seal on the floor (y=0.02)
	_ripple_mat = VisualFactory.make_rune_material(Color(0.26, 0.96, 0.92), 2.2)
	_ripple_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ripple_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ripple_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if _floor_ripple != null:
		_floor_ripple.material_override = _ripple_mat

	# 4. ArrivalParticles: Upward-drifting amber and cyan sparks (lifetime=0.6s, one_shot=true)
	if _particles != null:
		var pmat := ParticleProcessMaterial.new()
		pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pmat.emission_ring_radius = 0.72
		pmat.emission_ring_inner_radius = 0.25
		pmat.emission_ring_height = 0.2
		pmat.emission_ring_axis = Vector3.UP
		pmat.direction = Vector3.UP
		pmat.spread = 14.0
		pmat.gravity = Vector3(0.0, 0.8, 0.0)
		pmat.initial_velocity_min = 2.4
		pmat.initial_velocity_max = 4.6
		pmat.scale_min = 0.65
		pmat.scale_max = 1.35
		var pgrad := Gradient.new()
		pgrad.set_color(0, Color(0.28, 0.96, 0.92, 1.0))
		pgrad.add_point(0.45, Color(1.0, 0.82, 0.42, 0.95))
		pgrad.set_color(1, Color(1.0, 0.86, 0.50, 0.0))
		var pgr := GradientTexture1D.new()
		pgr.gradient = pgrad
		pmat.color_ramp = pgr
		_particles.process_material = pmat

		var qm := QuadMesh.new()
		qm.size = Vector2(0.14, 0.14)
		var qmat := StandardMaterial3D.new()
		qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		qmat.vertex_color_use_as_albedo = true
		qmat.albedo_texture = VisualFactory.get_soft_glow_texture()
		qm.material = qmat
		_particles.draw_pass_1 = qm

func _process(delta: float) -> void:
	if not visible:
		return
	if _beam_mat != null:
		_uv_scroll = fposmod(_uv_scroll + delta * 1.85, 1.0)
		_beam_mat.uv1_offset.y = -_uv_scroll
	if _ring_low != null:
		_ring_low.rotation.y += delta * 2.1
	if _ring_mid != null:
		_ring_mid.rotation.y -= delta * 2.6
	if _ring_high != null:
		_ring_high.rotation.y += delta * 1.9

func _kill_active_tween() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null

func is_playing() -> bool:
	return _is_playing

func play_teleport_in(traveler: Node3D, umbra: Node3D, fast: bool = false, on_complete: Callable = Callable()) -> void:
	_kill_active_tween()
	_is_playing = true
	visible = true

	var s: float = 0.42 if fast else 1.0
	if traveler != null:
		traveler.scale = Vector3.ZERO
	if umbra != null:
		umbra.scale = Vector3.ZERO

	_beam.scale = Vector3(0.0, 1.0, 0.0)
	_beam_mat.albedo_color.a = 0.0
	_floor_ripple.scale = Vector3(0.35, 0.35, 1.0)
	_ripple_mat.albedo_color.a = 0.0
	for i in range(_ring_mats.size()):
		_ring_mats[i].albedo_color.a = 0.0
	_ring_low.scale = Vector3(0.45, 1.0, 0.45)
	_ring_mid.scale = Vector3(0.40, 1.0, 0.40)
	_ring_high.scale = Vector3(0.35, 1.0, 0.35)

	var tw := create_tween()
	_active_tween = tw

	# Phase 1: 0.00s - 0.20s (Lock & Flare)
	tw.set_parallel(true)
	tw.tween_property(_floor_ripple, "scale", Vector3(1.15, 1.15, 1.0), 0.20 * s).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_ripple_mat, "albedo_color:a", 0.95, 0.16 * s)
	tw.chain()

	# Phase 2: 0.20s - 0.55s (Beam Drop + rising sparks + soft chime)
	tw.tween_callback(func():
		if _particles != null:
			_particles.restart()
			_particles.emitting = true
		AdaptiveMusic.play_sfx("echo")
	)
	tw.set_parallel(true)
	tw.tween_property(_beam, "scale", Vector3(1.0, 1.0, 1.0), 0.30 * s).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_beam_mat, "albedo_color:a", 0.80, 0.22 * s)
	tw.tween_property(_ring_low, "scale", Vector3(1.12, 1.0, 1.12), 0.35 * s).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(_ring_mid, "scale", Vector3(1.05, 1.0, 1.05), 0.35 * s).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(_ring_high, "scale", Vector3(0.95, 1.0, 0.95), 0.35 * s).set_trans(Tween.TRANS_CUBIC)
	for rm in _ring_mats:
		tw.tween_property(rm, "albedo_color:a", 0.86, 0.20 * s)
	tw.tween_property(_floor_ripple, "scale", Vector3(1.65, 1.65, 1.0), 0.35 * s)
	tw.chain()

	# Phase 3: 0.55s - 0.85s (Materialize traveler)
	if traveler != null:
		tw.tween_property(traveler, "scale", Vector3.ONE, 0.30 * s).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		tw.tween_interval(0.30 * s)
	tw.chain()

	# Phase 4: 0.85s - 1.20s (Dissolve beam/rings & Umbra emerges)
	tw.set_parallel(true)
	tw.tween_property(_beam, "scale", Vector3(0.0, 1.0, 0.0), 0.35 * s).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_beam_mat, "albedo_color:a", 0.0, 0.30 * s)
	tw.tween_property(_ripple_mat, "albedo_color:a", 0.0, 0.35 * s)
	tw.tween_property(_floor_ripple, "scale", Vector3(2.15, 2.15, 1.0), 0.35 * s)
	for i in range(_ring_mats.size()):
		tw.tween_property(_ring_mats[i], "albedo_color:a", 0.0, 0.32 * s)
	tw.tween_property(_ring_low, "scale", Vector3(1.45, 1.0, 1.45), 0.35 * s)
	tw.tween_property(_ring_mid, "scale", Vector3(1.38, 1.0, 1.38), 0.35 * s)
	tw.tween_property(_ring_high, "scale", Vector3(1.30, 1.0, 1.30), 0.35 * s)
	if umbra != null:
		tw.tween_property(umbra, "scale", Vector3.ONE, 0.32 * s).set_delay(0.06 * s).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain()

	tw.tween_callback(func():
		visible = false
		_is_playing = false
		finished.emit()
		if on_complete.is_valid():
			on_complete.call()
	)

func play_teleport_out(traveler: Node3D, umbra: Node3D, on_complete: Callable = Callable()) -> void:
	_kill_active_tween()
	_is_playing = true
	visible = true

	_beam.scale = Vector3(0.0, 1.0, 0.0)
	_beam_mat.albedo_color.a = 0.0
	_floor_ripple.scale = Vector3(1.8, 1.8, 1.0)
	_ripple_mat.albedo_color.a = 0.0
	for rm in _ring_mats:
		rm.albedo_color.a = 0.0
	_ring_low.scale = Vector3(1.35, 1.0, 1.35)
	_ring_mid.scale = Vector3(1.25, 1.0, 1.25)
	_ring_high.scale = Vector3(1.15, 1.0, 1.15)

	if _particles != null:
		_particles.restart()
		_particles.emitting = true

	var tw := create_tween()
	_active_tween = tw

	# Reverse beam opens around the doorway
	tw.set_parallel(true)
	tw.tween_property(_beam, "scale", Vector3(1.0, 1.0, 1.0), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_beam_mat, "albedo_color:a", 0.78, 0.20)
	tw.tween_property(_ripple_mat, "albedo_color:a", 0.90, 0.20)
	tw.tween_property(_floor_ripple, "scale", Vector3(1.0, 1.0, 1.0), 0.26)
	for rm in _ring_mats:
		tw.tween_property(rm, "albedo_color:a", 0.85, 0.20)
	if umbra != null:
		tw.tween_property(umbra, "scale", Vector3.ZERO, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain()

	# Traveler dissolves into the beam
	if traveler != null:
		tw.tween_property(traveler, "scale", Vector3.ZERO, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	else:
		tw.tween_interval(0.28)
	tw.chain()

	# Beam snaps shut
	tw.set_parallel(true)
	tw.tween_property(_beam, "scale", Vector3(0.0, 1.0, 0.0), 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_beam_mat, "albedo_color:a", 0.0, 0.22)
	tw.tween_property(_ripple_mat, "albedo_color:a", 0.0, 0.24)
	for rm in _ring_mats:
		tw.tween_property(rm, "albedo_color:a", 0.0, 0.22)
	tw.chain()

	tw.tween_callback(func():
		visible = false
		_is_playing = false
		finished.emit()
		if on_complete.is_valid():
			on_complete.call()
	)
