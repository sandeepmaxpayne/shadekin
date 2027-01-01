# res://scripts/visual_factory.gd
# Procedural PBR texture, normal map, and rune/glow generator for Shadekin.
# 100% original, zero external asset bloat, cached once for fast mobile performance.
extends RefCounted
class_name VisualFactory

static var _cache: Dictionary = {}

static func _hash(x: int, y: int, seed_v: int) -> float:
	var n := (x * 374761393 + y * 668265263 + seed_v * 1442695041) & 0x7FFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
	return float((n ^ (n >> 16)) & 0xFFFF) / 65535.0

static func _value_noise(u: float, v: float, freq: int, seed_v: int) -> float:
	var x := u * float(freq)
	var y := v * float(freq)
	var ix := int(floor(x)) % freq
	var iy := int(floor(y)) % freq
	var ix1 := (ix + 1) % freq
	var iy1 := (iy + 1) % freq
	var fx: float = x - floor(x)
	var fy: float = y - floor(y)
	var sx: float = fx * fx * (3.0 - 2.0 * fx)
	var sy: float = fy * fy * (3.0 - 2.0 * fy)
	var a := _hash(ix, iy, seed_v)
	var b := _hash(ix1, iy, seed_v)
	var c := _hash(ix, iy1, seed_v)
	var d := _hash(ix1, iy1, seed_v)
	return lerpf(lerpf(a, b, sx), lerpf(c, d, sx), sy)

static func _fbm(u: float, v: float, base_freq: int, seed_v: int) -> float:
	var val := _value_noise(u, v, base_freq, seed_v) * 0.62
	val += _value_noise(u, v, base_freq * 2, seed_v + 17) * 0.26
	val += _value_noise(u, v, base_freq * 4, seed_v + 53) * 0.12
	return val

static func _normal_from_height(heights: PackedFloat32Array, w: int, h: int, strength: float) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		var ym := (y - 1 + h) % h
		var yp := (y + 1) % h
		for x in range(w):
			var xm := (x - 1 + w) % w
			var xp := (x + 1) % w
			var dx := (heights[y * w + xp] - heights[y * w + xm]) * strength
			var dy := (heights[yp * w + x] - heights[ym * w + x]) * strength
			var n := Vector3(-dx, -dy, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	return ImageTexture.create_from_image(img)

static func get_stone_textures(key: String, base_col: Color, seed_v: int = 11, rows: int = 4, cols: int = 2) -> Dictionary:
	var ck := "stone_%s_%d_%d" % [key, rows, cols]
	if _cache.has(ck):
		return _cache[ck]

	var sz := 192
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rgh := Image.create(sz, sz, false, Image.FORMAT_L8)
	var heights := PackedFloat32Array()
	heights.resize(sz * sz)

	for y in range(sz):
		var v := float(y) / float(sz)
		var rf := v * float(rows)
		var row_idx := int(floor(rf))
		var row_f: float = rf - floor(rf)
		var row_off := 0.5 if (row_idx % 2 == 1) else 0.0
		for x in range(sz):
			var u := float(x) / float(sz)
			var cf := fmod(u * float(cols) + row_off, float(cols))
			var col_idx := int(floor(cf))
			var col_f: float = cf - floor(cf)

			var edge_x := minf(col_f, 1.0 - col_f) * 2.0
			var edge_y := minf(row_f, 1.0 - row_f) * 2.0
			var bevel := clampf(minf(edge_x * 9.0, edge_y * 7.5), 0.0, 1.0)
			var mortar := 1.0 if bevel < 0.28 else 0.0

			var block_var := (_hash(col_idx, row_idx, seed_v) - 0.5) * 0.16
			var grain := _fbm(u, v, 8, seed_v)
			var pit := _value_noise(u, v, 24, seed_v + 99)
			var h := bevel * (0.65 + grain * 0.28 + pit * 0.07)
			heights[y * sz + x] = h

			var shade := 0.52 + h * 0.52 + block_var
			var col := Color(
				clampf(base_col.r * shade, 0.04, 1.0),
				clampf(base_col.g * shade, 0.04, 1.0),
				clampf(base_col.b * shade, 0.04, 1.0)
			)
			# Subtle moss/dust darkening inside mortar seams
			if mortar > 0.5:
				col = col.darkened(0.42).lerp(Color(0.20, 0.24, 0.22), 0.22)
			alb.set_pixel(x, y, col)
			var rv := clampf(0.92 if mortar > 0.5 else (0.68 + grain * 0.22), 0.25, 0.98)
			rgh.set_pixel(x, y, Color(rv, rv, rv))

	var res := {
		"albedo": ImageTexture.create_from_image(alb),
		"normal": _normal_from_height(heights, sz, sz, 2.8),
		"roughness": ImageTexture.create_from_image(rgh),
	}
	_cache[ck] = res
	return res

static func get_door_textures(base_col: Color, is_shoji: bool) -> Dictionary:
	var ck := "door_%s_%s" % [base_col.to_html(false), str(is_shoji)]
	if _cache.has(ck):
		return _cache[ck]

	var sz := 192
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var heights := PackedFloat32Array()
	heights.resize(sz * sz)

	for y in range(sz):
		var v := float(y) / float(sz)
		for x in range(sz):
			var u := float(x) / float(sz)
			var frame := 1.0 if (u < 0.09 or u > 0.91 or v < 0.07 or v > 0.93) else 0.0
			var mullion := 0.0
			var h := 0.5
			var col := base_col
			if is_shoji:
				var gx := fmod(u * 4.0, 1.0)
				var gy := fmod(v * 6.0, 1.0)
				if gx < 0.11 or gx > 0.89 or gy < 0.10 or gy > 0.90 or frame > 0.5:
					mullion = 1.0
				var paper := 0.92 + _fbm(u, v, 10, 77) * 0.12
				col = Color(0.24, 0.17, 0.12) if mullion > 0.5 else base_col * paper
				h = 0.85 if mullion > 0.5 else 0.32
			else:
				var plank := absf(sin(u * PI * 6.0))
				var diamond := absf(u - 0.5) + absf(v - 0.5)
				var ring := 1.0 if absf(diamond - 0.28) < 0.04 or absf(diamond - 0.14) < 0.025 else 0.0
				var grain := _fbm(u, v * 0.35, 12, 31)
				h = clampf(0.35 + plank * 0.22 + grain * 0.18 + (0.35 if (frame > 0.5 or ring > 0.5) else 0.0), 0.0, 1.0)
				var shade := 0.65 + h * 0.45
				col = Color(
					clampf(base_col.r * shade, 0.04, 1.0),
					clampf(base_col.g * shade, 0.04, 1.0),
					clampf(base_col.b * shade, 0.04, 1.0)
				)
				if ring > 0.5 or frame > 0.5:
					col = col.lerp(Color(0.76, 0.56, 0.26), 0.55)
			alb.set_pixel(x, y, col)
			heights[y * sz + x] = h

	var res := {
		"albedo": ImageTexture.create_from_image(alb),
		"normal": _normal_from_height(heights, sz, sz, 2.5),
	}
	_cache[ck] = res
	return res

static func get_rune_texture(ring_color: Color) -> ImageTexture:
	var ck := "rune_%s" % ring_color.to_html(false)
	if _cache.has(ck):
		return _cache[ck]

	var sz := 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var cx := float(sz) * 0.5
	var cy := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx := (float(x) - cx) / cx
			var dy := (float(y) - cy) / cy
			var r := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			if r > 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var a := 0.0
			# Outer concentric rings
			a = maxf(a, exp(-pow((r - 0.88) / 0.035, 2.0)) * 0.95)
			a = maxf(a, exp(-pow((r - 0.72) / 0.028, 2.0)) * 0.75)
			a = maxf(a, exp(-pow((r - 0.44) / 0.030, 2.0)) * 0.82)
			# Segmented rune ticks between rings
			if r > 0.73 and r < 0.87:
				if sin(ang * 12.0) > 0.55:
					a = maxf(a, 0.88)
			if r > 0.48 and r < 0.68:
				if sin(ang * 8.0 + 0.4) > 0.72:
					a = maxf(a, 0.78)
			# Soft inner radial glow
			a = maxf(a, exp(-r * r * 5.2) * 0.52)
			# Subtle octagonal star spokes
			if r < 0.45 and absf(sin(ang * 4.0)) < 0.08:
				a = maxf(a, 0.68 * (1.0 - r * 0.7))
			img.set_pixel(x, y, Color(ring_color.r, ring_color.g, ring_color.b, clampf(a, 0.0, 1.0)))

	var tex := ImageTexture.create_from_image(img)
	_cache[ck] = tex
	return tex

static func get_soft_glow_texture() -> ImageTexture:
	if _cache.has("soft_glow"):
		return _cache["soft_glow"]
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx := (float(x) - c) / c
			var dy := (float(y) - c) / c
			var r2 := dx * dx + dy * dy
			var a := exp(-r2 * 4.2) if r2 < 1.0 else 0.0
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	var tex := ImageTexture.create_from_image(img)
	_cache["soft_glow"] = tex
	return tex

static func get_light_cone_texture() -> ImageTexture:
	if _cache.has("light_cone"):
		return _cache["light_cone"]
	var w := 32
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var v := float(y) / float(h - 1) # 0 top (bright), 1 bottom (faded)
		var alpha := pow(1.0 - v, 1.65) * 0.88
		for x in range(w):
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	var tex := ImageTexture.create_from_image(img)
	_cache["light_cone"] = tex
	return tex

static func make_stone_material(key: String, col: Color, seed_v: int = 11, rows: int = 4, cols: int = 2, uv_scale: Vector3 = Vector3.ONE) -> StandardMaterial3D:
	var texs := get_stone_textures(key, col, seed_v, rows, cols)
	var m := StandardMaterial3D.new()
	m.albedo_texture = texs["albedo"]
	m.normal_enabled = true
	m.normal_texture = texs["normal"]
	m.normal_scale = 0.85
	m.roughness_texture = texs["roughness"]
	m.roughness = 0.92
	m.metallic = 0.06
	m.uv1_scale = uv_scale
	return m

static func make_door_material(col: Color, is_shoji: bool) -> StandardMaterial3D:
	var texs := get_door_textures(col, is_shoji)
	var m := StandardMaterial3D.new()
	m.albedo_texture = texs["albedo"]
	m.normal_enabled = true
	m.normal_texture = texs["normal"]
	m.normal_scale = 0.9
	m.roughness = 0.58 if is_shoji else 0.66
	m.metallic = 0.08 if is_shoji else 0.28
	if is_shoji:
		m.emission_enabled = true
		m.emission = Color(0.96, 0.80, 0.54)
		m.emission_energy_multiplier = 0.28
	return m

static func make_rune_material(col: Color, energy: float = 1.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = get_rune_texture(col)
	m.albedo_color = Color(1, 1, 1, 0.95)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

static func make_cone_material(col: Color, alpha: float = 0.24) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = get_light_cone_texture()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m
