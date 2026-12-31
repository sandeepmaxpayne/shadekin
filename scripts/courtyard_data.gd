# res://scripts/courtyard_data.gd
# Loads all 30 multi-storey Shifting Sanctum levels from data/levels_30_v2.json
# and computes clean playable 3D coordinates for each connected block and connector.
extends RefCounted
class_name CourtyardData

const JSON_PATH := "res://data/levels_30_v2.json"

const BLOCK_W := 8.8
const BLOCK_D := 6.8
const WALL_Z := -3.4
const WALL_H := 3.85
const LAMP_Y := 2.25
const LAMP_Z := 1.95
const LAYOUT_SCALE := 2.25
const STOREY_Y_SCALE := 2.25

# Distinct atmospheric palettes per World (1..6) for Infinity Castle progression
const WORLD_PALETTES := {
	1: {
		"sky": Color(0.082, 0.110, 0.180),
		"fog": Color(0.110, 0.145, 0.235),
		"ambient": Color(0.36, 0.42, 0.62),
		"stone_a": Color(0.70, 0.63, 0.54),
		"stone_b": Color(0.61, 0.55, 0.47),
		"wall": Color(0.58, 0.52, 0.46),
		"trim": Color(0.78, 0.66, 0.52),
		"accent": Color(0.96, 0.72, 0.34),
		"moon": Color(0.72, 0.80, 1.0),
	},
	2: {
		"sky": Color(0.065, 0.095, 0.195),
		"fog": Color(0.090, 0.130, 0.260),
		"ambient": Color(0.30, 0.40, 0.68),
		"stone_a": Color(0.56, 0.60, 0.70),
		"stone_b": Color(0.47, 0.51, 0.62),
		"wall": Color(0.45, 0.49, 0.60),
		"trim": Color(0.66, 0.72, 0.84),
		"accent": Color(0.36, 0.62, 1.0),
		"moon": Color(0.62, 0.78, 1.0),
	},
	3: {
		"sky": Color(0.060, 0.125, 0.165),
		"fog": Color(0.085, 0.165, 0.215),
		"ambient": Color(0.30, 0.48, 0.54),
		"stone_a": Color(0.58, 0.66, 0.64),
		"stone_b": Color(0.48, 0.56, 0.55),
		"wall": Color(0.46, 0.54, 0.53),
		"trim": Color(0.70, 0.76, 0.72),
		"accent": Color(0.18, 0.77, 0.71),
		"moon": Color(0.62, 0.92, 0.92),
	},
	4: {
		"sky": Color(0.085, 0.068, 0.165),
		"fog": Color(0.125, 0.095, 0.225),
		"ambient": Color(0.42, 0.32, 0.62),
		"stone_a": Color(0.54, 0.49, 0.62),
		"stone_b": Color(0.45, 0.40, 0.53),
		"wall": Color(0.41, 0.37, 0.49),
		"trim": Color(0.68, 0.60, 0.80),
		"accent": Color(0.65, 0.55, 0.98),
		"moon": Color(0.78, 0.70, 1.0),
	},
	5: {
		"sky": Color(0.155, 0.105, 0.165),
		"fog": Color(0.215, 0.140, 0.205),
		"ambient": Color(0.52, 0.38, 0.48),
		"stone_a": Color(0.72, 0.60, 0.58),
		"stone_b": Color(0.62, 0.50, 0.49),
		"wall": Color(0.58, 0.47, 0.46),
		"trim": Color(0.84, 0.68, 0.60),
		"accent": Color(0.92, 0.52, 0.58),
		"moon": Color(1.0, 0.82, 0.74),
	},
	6: {
		"sky": Color(0.145, 0.118, 0.175),
		"fog": Color(0.210, 0.165, 0.210),
		"ambient": Color(0.56, 0.46, 0.44),
		"stone_a": Color(0.76, 0.68, 0.55),
		"stone_b": Color(0.66, 0.58, 0.46),
		"wall": Color(0.60, 0.52, 0.44),
		"trim": Color(0.90, 0.76, 0.48),
		"accent": Color(0.98, 0.78, 0.38),
		"moon": Color(1.0, 0.88, 0.66),
	},
}

static var _cached_levels: Array[Dictionary] = []

static func get_levels() -> Array[Dictionary]:
	if not _cached_levels.is_empty():
		return _cached_levels

	var f := FileAccess.open(JSON_PATH, FileAccess.READ)
	if f == null:
		push_error("CourtyardData: missing " + JSON_PATH)
		return []

	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Array):
		push_error("CourtyardData: invalid JSON array in " + JSON_PATH)
		return []

	var out: Array[Dictionary] = []
	for item in parsed:
		if item is Dictionary:
			out.append(_normalize_level(item))
	_cached_levels = out
	return _cached_levels

static func get_rooms() -> Array[Dictionary]:
	return get_levels()

static func get_palette(world_num: int) -> Dictionary:
	return WORLD_PALETTES.get(clampi(world_num, 1, 6), WORLD_PALETTES[1])

static func _normalize_level(raw: Dictionary) -> Dictionary:
	var lvl_num := int(raw.get("level", 1))
	var world_num := int(raw.get("world", 1))
	var world_name := str(raw.get("worldName", "Sun-Cinder Courtyard"))
	var diff := str(raw.get("difficulty", "EASY"))
	var title := str(raw.get("title", "Courtyard"))
	var gate_block := str(raw.get("gateBlock", "B1"))
	var raw_blocks: Array = raw.get("blocks", [])
	var blocks: Array[Dictionary] = []

	for i in range(raw_blocks.size()):
		var rb: Dictionary = raw_blocks[i]
		var bid := str(rb.get("id", "B%d" % (i + 1)))
		var bx := float(rb.get("x", 0.0))
		var by := float(rb.get("y", 0.0))
		var bz := float(rb.get("z", 0.0))
		var origin := Vector3(bx * LAYOUT_SCALE, by * STOREY_Y_SCALE, bz * LAYOUT_SCALE)

		# Convert blueprint coordinates into crisp playable local block coordinates
		var shift_mode := str(rb.get("shiftMode", "ANCHORED"))
		var light_anchored := bool(rb.get("lightAnchored", true))
		var has_lure := bool(rb.get("hasLure", false))
		var has_glare := bool(rb.get("hasGlare", false))
		var has_echo := bool(rb.get("hasEcho", false))
		var has_shoji := bool(rb.get("shojiPortal", false))
		var grav_seam := str(rb.get("gravitySeam", "FLOOR_TO_WALL"))

		var mirror := -1.0 if (i % 2 == 1) else 1.0
		var sw_body := Vector3(-1.35 * mirror, 0.0, -0.35)
		var sw_shadow := Vector3(1.85 * mirror, 1.38, WALL_Z)
		var kira_start := Vector3(-2.45 * mirror, 0.0, 0.85)
		var lamp_start := -1.05 * mirror

		var glare_speed := 0.58 + float(world_num - 1) * 0.14 + float(i) * 0.08
		blocks.append({
			"id": bid,
			"label": str(rb.get("label", "Block %d" % (i + 1))),
			"origin": origin,
			"shift_mode": shift_mode,
			"light_anchored": light_anchored,
			"gravity_seam": grav_seam,
			"shoji_portal": has_shoji,
			"has_lure": has_lure,
			"lure_start": Vector3(0.45 * mirror, 0.36, -2.05),
			"safe_alcove": Vector3(-2.85 * mirror, 0.0, -2.05),
			"has_glare": has_glare,
			"has_pillar": has_glare or grav_seam == "WALL_90_FLIP",
			"pillar_pos": Vector3(-0.20 * mirror, 1.55, -1.45),
			"pillar_size": Vector3(0.92, 3.10, 0.92),
			"glare_min_x": -3.1,
			"glare_max_x": 3.1,
			"glare_speed": glare_speed,
			"has_echo": has_echo,
			"echo_pos": Vector3(-2.75 * mirror, 0.52, -0.35),
			"sw_body": sw_body,
			"sw_shadow": sw_shadow,
			"kira_start": kira_start,
			"lamp_start": lamp_start,
			"is_gate_block": bid == gate_block or i == raw_blocks.size() - 1,
		})

	var connectors: Array[Dictionary] = []
	for rc in raw.get("connectors", []):
		connectors.append({
			"id": str(rc.get("id", "C1")),
			"from_block": str(rc.get("fromBlock", "B1")),
			"to_block": str(rc.get("toBlock", "B2")),
			"type": str(rc.get("type", "STAIR_L")),
			"label": str(rc.get("label", "Connector")),
			"requires_trust": int(rc.get("requiresTrust", 0)),
			"shoji_aligned": bool(rc.get("shojiAligned", false)),
		})

	return {
		"level": lvl_num,
		"code": str(raw.get("code", "L%02d" % lvl_num)),
		"world": world_num,
		"world_name": world_name,
		"title": title,
		"difficulty": diff,
		"block_count": blocks.size(),
		"shifting_blocks": int(raw.get("shiftingBlocks", 0)),
		"par_trust": int(raw.get("parTrust", 55)),
		"target_sec": int(raw.get("targetSec", 95)),
		"gate_block": gate_block,
		"summary": str(raw.get("summary", "")),
		"blocks": blocks,
		"connectors": connectors,
	}

static func get_block_goal(level: Dictionary, block_idx: int) -> String:
	var blocks: Array = level.get("blocks", [])
	if block_idx < 0 or block_idx >= blocks.size():
		return "Align Kira and Umbra to unlock the gate."
	var b: Dictionary = blocks[block_idx]
	var parts: Array[String] = []
	if bool(b["has_lure"]):
		parts.append("drag teal Chime Lure to the alcove")
	if bool(b["has_glare"]):
		parts.append("shield Umbra behind the pillar")
	if bool(b["has_echo"]):
		parts.append("grab the Echo Chime")
	if str(b["shift_mode"]) != "ANCHORED":
		parts.append("steady the shifting block with lantern light")
	var suffix := "to open the Dawn Door" if bool(b["is_gate_block"]) else "to cross to Block %d" % (block_idx + 2)
	if parts.is_empty():
		return "Step on the floor plate & swing the lantern %s." % suffix
	return "%s, then align both seals %s." % [parts[0].capitalize() + (", " + parts[1] if parts.size() > 1 else ""), suffix]
