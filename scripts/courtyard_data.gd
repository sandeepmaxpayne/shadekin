# res://scripts/courtyard_data.gd
# Loads all 50 multi-storey Shifting Sanctum levels from data/levels_50_v4.json
# (8 Worlds including World 7 "The Converging Triad" & World 8 "Apex Gauntlets")
# and provides the deterministic post-L50 Daily Challenge generator.
extends RefCounted
class_name CourtyardData

const JSON_PATH := "res://data/levels_50_v4.json"

const BLOCK_W := 8.8
const BLOCK_D := 6.8
const WALL_Z := -3.4
const WALL_H := 3.85
const LAMP_Y := 2.25
const LAMP_Z := 1.95
const LAYOUT_SCALE := 2.15
const STOREY_Y_SCALE := 2.35

const DAILY_MODIFIERS := [
	{"id": "FRAGILE_TETHER", "label": "Fragile Tether", "rule": "Max shadow stretch -15%", "reward": "+1 Ember Shard"},
	{"id": "RESTLESS_SHAFT", "label": "Restless Shaft", "rule": "Outer floors oscillate 1.25x faster", "reward": "+1 Ember Shard"},
	{"id": "SILENT_COMPANION", "label": "Silent Companion", "rule": "No Whisper hints; read Umbra's eyes", "reward": "Streak Multiplier"},
	{"id": "GLARE_STORM", "label": "Glare Storm", "rule": "Twin narrow Moon-Blue sweeps", "reward": "Lantern Skin Progress"},
]

const DAILY_OBS_POOL := [
	"CRUSH_SEAM", "MOON_SAW_BEAM", "CRUMBLING_TREAD", "PENDULUM_BRAZIER", "FALSE_FLOOR_SHADOW"
]

# Distinct atmospheric palettes per World (1..8) for Infinity Castle progression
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
	7: {
		"sky": Color(0.125, 0.062, 0.125),
		"fog": Color(0.180, 0.088, 0.165),
		"ambient": Color(0.52, 0.28, 0.42),
		"stone_a": Color(0.62, 0.50, 0.56),
		"stone_b": Color(0.51, 0.41, 0.47),
		"wall": Color(0.47, 0.36, 0.43),
		"trim": Color(0.86, 0.56, 0.62),
		"accent": Color(0.92, 0.42, 0.52),
		"moon": Color(1.0, 0.72, 0.78),
	},
	8: {
		"sky": Color(0.075, 0.055, 0.125),
		"fog": Color(0.115, 0.082, 0.185),
		"ambient": Color(0.48, 0.36, 0.60),
		"stone_a": Color(0.58, 0.53, 0.64),
		"stone_b": Color(0.46, 0.42, 0.52),
		"wall": Color(0.42, 0.37, 0.48),
		"trim": Color(0.95, 0.76, 0.40),
		"accent": Color(0.98, 0.76, 0.34),
		"moon": Color(0.92, 0.82, 1.0),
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
	return WORLD_PALETTES.get(clampi(world_num, 1, 8), WORLD_PALETTES[1])

static func _normalize_level(raw: Dictionary) -> Dictionary:
	var lvl_num := int(raw.get("level", 1))
	var world_num := int(raw.get("world", 1))
	var world_name := str(raw.get("worldName", "Sun-Cinder Courtyard"))
	var diff := str(raw.get("difficulty", "EASY"))
	var title := str(raw.get("title", "Courtyard"))
	var gate_block := str(raw.get("gateBlock", "B1"))
	var layout_mode := str(raw.get("layoutMode", "HORIZONTAL_MULTI_STOREY"))
	var camera_flip_on_door := bool(raw.get("cameraFlipOnDoor", false))
	var deadly_obs: Array = raw.get("deadlyObstacles", [])
	var traversal_order: Array = raw.get("traversalOrder", [])
	var raw_blocks: Array = raw.get("blocks", [])
	var blocks: Array[Dictionary] = []

	for i in range(raw_blocks.size()):
		var rb: Dictionary = raw_blocks[i]
		var bid := str(rb.get("id", "B%d" % (i + 1)))
		var bx := float(rb.get("x", 0.0))
		var by := float(rb.get("y", 0.0))
		var bz := float(rb.get("z", 0.0))
		var origin := Vector3(bx * LAYOUT_SCALE, by * STOREY_Y_SCALE, bz * LAYOUT_SCALE)

		var shift_mode := str(rb.get("shiftMode", "ANCHORED"))
		var light_anchored := bool(rb.get("lightAnchored", true))
		var role := str(rb.get("role", "START" if i == 0 else ("GATE" if bid == gate_block else "MID")))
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

		var glare_speed := 0.58 + float(mini(world_num - 1, 7)) * 0.14 + float(i) * 0.07
		blocks.append({
			"id": bid,
			"label": str(rb.get("label", "Block %d" % (i + 1))),
			"role": role,
			"origin": origin,
			"shift_mode": shift_mode,
			"light_anchored": light_anchored,
			"gravity_seam": grav_seam,
			"shoji_portal": has_shoji,
			"has_lure": has_lure,
			"lure_start": Vector3(0.45 * mirror, 0.36, -2.05),
			"safe_alcove": Vector3(-2.85 * mirror, 0.0, -2.05),
			"has_glare": has_glare,
			"has_pillar": has_glare or grav_seam == "WALL_90_FLIP" or not deadly_obs.is_empty(),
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
			"inverted_outer": bool(rc.get("invertedOuter", false)),
			"camera_flip": bool(rc.get("cameraFlip", false)),
			"roll_deg": float(rc.get("rollDeg", 0.0)),
		})

	return {
		"level": lvl_num,
		"code": str(raw.get("code", "L%02d" % lvl_num)),
		"world": world_num,
		"world_name": world_name,
		"title": title,
		"difficulty": diff,
		"layout_mode": layout_mode,
		"camera_flip_on_door": camera_flip_on_door,
		"traversal_order": traversal_order,
		"deadly_obstacles": deadly_obs,
		"block_count": blocks.size(),
		"shifting_blocks": int(raw.get("shiftingBlocks", 0)),
		"par_trust": int(raw.get("parTrust", 55)),
		"target_sec": int(raw.get("targetSec", 95)),
		"gate_block": gate_block,
		"summary": str(raw.get("summary", "")),
		"blocks": blocks,
		"connectors": connectors,
		"is_daily": false,
	}

static func _rng_next(state_arr: Array) -> float:
	# Deterministic LCG matching blueprint's daily date-seeded selection
	var a: int = int(state_arr[0])
	a = (a * 1664525 + 1013904223) & 0x7FFFFFFF
	state_arr[0] = a
	return float(a) / 2147483648.0

static func get_today_utc_str() -> String:
	var dt := Time.get_date_dict_from_system(true)
	return "%04d-%02d-%02d" % [int(dt["year"]), int(dt["month"]), int(dt["day"])]

static func build_daily_challenge(levels: Array[Dictionary], date_str: String = "") -> Dictionary:
	if levels.is_empty():
		return {}
	if date_str.is_empty():
		date_str = get_today_utc_str()
	var parts := date_str.split("-")
	var y := int(parts[0]) if parts.size() >= 1 else 2027
	var m := int(parts[1]) if parts.size() >= 2 else 1
	var d := int(parts[2]) if parts.size() >= 3 else 1
	var seed_val := y * 10000 + m * 100 + d
	var rng := [seed_val ^ 0x5A3C9]

	var dt := Time.get_date_dict_from_system(true)
	var dow := int(dt.get("weekday", 1)) # 0=Sun..6=Sat
	var pool_start := 31
	var pool_end := mini(40, levels.size())
	if dow == 0 and levels.size() >= 45:
		pool_start = 45
		pool_end = levels.size()
	elif dow >= 4 and levels.size() >= 44:
		pool_start = 41
		pool_end = 44

	var span := maxi(1, pool_end - pool_start + 1)
	var base_num := pool_start + int(_rng_next(rng) * float(span))
	base_num = clampi(base_num, 1, levels.size())
	var base_lvl: Dictionary = levels[base_num - 1].duplicate(true)

	var mod_idx := int(_rng_next(rng) * float(DAILY_MODIFIERS.size()))
	mod_idx = clampi(mod_idx, 0, DAILY_MODIFIERS.size() - 1)
	var mod: Dictionary = DAILY_MODIFIERS[mod_idx]

	var mirror_h := _rng_next(rng) > 0.5
	var osc_mult := 1.25 if str(mod["id"]) == "RESTLESS_SHAFT" else (1.0 + _rng_next(rng) * 0.25)

	var obs_count := 3 if str(base_lvl["layout_mode"]) == "CRUCIFORM_CONVERGENCE" else 2
	var chosen_obs: Array[String] = []
	var guard := 0
	while chosen_obs.size() < obs_count and guard < 30:
		guard += 1
		var pick_idx := int(_rng_next(rng) * float(DAILY_OBS_POOL.size()))
		var pick := str(DAILY_OBS_POOL[clampi(pick_idx, 0, DAILY_OBS_POOL.size() - 1)])
		if not chosen_obs.has(pick):
			chosen_obs.append(pick)

	# Mirror blocks horizontally if rolled
	if mirror_h:
		for b in base_lvl["blocks"]:
			var orig: Vector3 = b["origin"]
			b["origin"] = Vector3(-orig.x, orig.y, orig.z)
			var sb: Vector3 = b["sw_body"]
			b["sw_body"] = Vector3(-sb.x, sb.y, sb.z)
			var ss: Vector3 = b["sw_shadow"]
			b["sw_shadow"] = Vector3(-ss.x, ss.y, ss.z)
			var ks: Vector3 = b["kira_start"]
			b["kira_start"] = Vector3(-ks.x, ks.y, ks.z)
			b["lamp_start"] = -float(b["lamp_start"])

	var max_trust := 79
	var par_trust := mini(max_trust, maxi(62, int(base_lvl["par_trust"]) + int((_rng_next(rng) - 0.5) * 6.0)))
	var shard_reward := 2 if (str(mod["id"]) == "FRAGILE_TETHER" or str(mod["id"]) == "RESTLESS_SHAFT") else 1

	base_lvl["is_daily"] = true
	base_lvl["daily_seed"] = seed_val
	base_lvl["daily_date"] = date_str
	base_lvl["code"] = "DAILY #%d" % seed_val
	base_lvl["title"] = "Daily: %s" % str(base_lvl["title"])
	base_lvl["daily_modifier"] = str(mod["id"])
	base_lvl["daily_modifier_label"] = str(mod["label"])
	base_lvl["daily_modifier_rule"] = str(mod["rule"])
	base_lvl["osc_multiplier"] = snappedf(osc_mult, 0.01)
	base_lvl["deadly_obstacles"] = chosen_obs
	base_lvl["par_trust"] = par_trust
	base_lvl["shard_reward"] = shard_reward
	base_lvl["mirror_horizontal"] = mirror_h
	base_lvl["summary"] = "%s · %s · %s" % [str(mod["label"]), str(mod["rule"]), "5F Cross" if str(base_lvl["layout_mode"]) == "CRUCIFORM_CONVERGENCE" else "3F Triad"]
	return base_lvl

static func get_block_goal(level: Dictionary, block_idx: int) -> String:
	var blocks: Array = level.get("blocks", [])
	if block_idx < 0 or block_idx >= blocks.size():
		return "Align Kira and Umbra to unlock the gate."
	var b: Dictionary = blocks[block_idx]
	var parts: Array[String] = []
	if bool(level.get("is_daily", false)):
		parts.append(str(level.get("daily_modifier_label", "Daily")))
	if bool(b["has_lure"]):
		parts.append("drag teal Chime Lure to the alcove")
	if bool(b["has_glare"]):
		parts.append("shield Umbra behind the pillar")
	if bool(b["has_echo"]):
		parts.append("grab the Echo Chime")
	var obs: Array = level.get("deadly_obstacles", [])
	if not obs.is_empty():
		parts.append("dodge %s" % str(obs[block_idx % obs.size()]).replace("_", " ").to_lower())
	var shift := str(b["shift_mode"])
	if shift.begins_with("CONVERGE"):
		parts.append("anchor converging block with lantern")
	elif shift != "ANCHORED":
		parts.append("steady the shifting block")
	var suffix := "to open the Dawn Door" if bool(b["is_gate_block"]) else "to cross to Block %d" % (block_idx + 2)
	if parts.is_empty():
		return "Step on the floor plate & swing the lantern %s." % suffix
	return "%s, then align both seals %s." % [parts[0].capitalize() + (", " + parts[1] if parts.size() > 1 else ""), suffix]

const HINT_MIN_LEVEL := 30
const HINT_DELAY_SEC := 180.0

static func is_hint_eligible(level: Dictionary) -> bool:
	return bool(level.get("is_daily", false)) or int(level.get("level", 1)) >= HINT_MIN_LEVEL

static func compute_target_lamp_x(block: Dictionary) -> float:
	var sb: Vector3 = block.get("sw_body", Vector3(-1.35, 0.0, -0.35))
	var ss: Vector3 = block.get("sw_shadow", Vector3(1.85, 1.38, WALL_Z))
	var dir_z: float = sb.z - LAMP_Z
	if absf(dir_z) < 0.05:
		return clampf(-sb.x, -3.6, 3.6)
	var t_wall: float = (WALL_Z - LAMP_Z) / dir_z
	var denom: float = 1.0 - t_wall
	if absf(denom) < 0.05:
		return clampf(-sb.x, -3.6, 3.6)
	var target_x: float = (ss.x - sb.x * t_wall) / denom
	return clampf(snappedf(target_x, 0.05), -3.6, 3.6)

static func get_block_hint(level: Dictionary, block_idx: int, state: Dictionary = {}) -> Dictionary:
	var blocks: Array = level.get("blocks", [])
	if block_idx < 0 or block_idx >= blocks.size():
		return {
			"title": "Gate Guide",
			"steps": ["1. Stand Kira on the amber floor plate.", "2. Slide the lantern to project Umbra onto the wall seal."],
			"summary": "Stand Kira on the floor plate and slide the lantern to align Umbra with the wall seal.",
			"target_lamp_x": 0.0,
		}

	var b: Dictionary = blocks[block_idx]
	var sb: Vector3 = b["sw_body"]
	var ss: Vector3 = b["sw_shadow"]
	var target_lamp_x: float = compute_target_lamp_x(b)
	var plate_side: String = "LEFT" if sb.x < 0.0 else "RIGHT"
	var seal_side: String = "RIGHT" if ss.x > 0.0 else "LEFT"
	var lamp_dir: String = "LEFT" if target_lamp_x < 0.0 else "RIGHT"
	var is_gate: bool = bool(b.get("is_gate_block", false))

	var lure_safe: bool = bool(state.get("lure_safe", false))
	var on_plate: bool = bool(state.get("sw_body_active", false))
	var trust_val: int = int(state.get("trust", 55))
	var echo_got: bool = bool(state.get("echo_collected", false))

	var next_dest: String = "open the Dawn Door and complete the level"
	if not is_gate:
		var next_label: String = "the next floor"
		if block_idx + 1 < blocks.size():
			next_label = str(blocks[block_idx + 1].get("label", "Block %d" % (block_idx + 2)))
		next_dest = "unlock the exterior stairs to %s" % next_label

	var steps: Array[String] = []
	if bool(b.get("has_lure", false)):
		var sa: Vector3 = b["safe_alcove"]
		var alcove_side: String = "back-LEFT" if sa.x < 0.0 else "back-RIGHT"
		var check_lure: String = "✓ " if lure_safe else ""
		steps.append("%sDrag the glowing teal Chime Lure into the %s Safe Alcove so Umbra stops getting distracted (+15 Trust)." % [check_lure, alcove_side])

	if trust_val < 30:
		var trust_tip: String = "Trust is below 30 — Umbra won't cooperate yet!"
		if bool(b.get("has_echo", false)) and not echo_got:
			trust_tip += " Pick up the teal Echo Chime (+12 Trust) or keep Umbra out of the glare."
		elif bool(b.get("has_lure", false)) and not lure_safe:
			trust_tip += " Shelter the teal Chime Lure in the Safe Alcove (+15 Trust)."
		else:
			trust_tip += " Keep Umbra shaded from the blue glare to rebuild Trust."
		steps.append(trust_tip)

	var plate_check: String = "✓ " if on_plate else ""
	steps.append("%sTap the stone floor on the %s side to move Kira onto the glowing amber Floor Plate." % [plate_check, plate_side])

	steps.append("Slide the overhead Lantern %s to about %.1f (follow the teal guide notch on the slider) so Umbra climbs onto the %s Wall Seal." % [lamp_dir, target_lamp_x, seal_side])

	if bool(b.get("has_glare", false)):
		var p_pos: Vector3 = b.get("pillar_pos", Vector3.ZERO)
		var pillar_side: String = "center-LEFT" if p_pos.x < 0.0 else "center-RIGHT"
		steps.append("Watch the sweeping blue Moonwell Glare: pause Umbra behind the %s stone pillar until the beam passes, then slide back onto the %s Wall Seal." % [pillar_side, seal_side])

	var obs: Array = level.get("deadly_obstacles", [])
	if not obs.is_empty():
		var obs_name: String = str(obs[block_idx % obs.size()]).replace("_", " ").to_lower()
		steps.append("Time Kira's step onto the plate between pulses of the crimson %s seam so Trust stays above 30." % obs_name)

	var shift := str(b.get("shift_mode", "ANCHORED"))
	if shift != "ANCHORED":
		steps.append("This floor uses %s motion — lock your camera with 'Center' if needed; once Kira stays on the plate and Umbra holds the seal for ~0.5s, you %s." % [shift.replace("_", " "), next_dest])
	else:
		steps.append("Hold both seals lit together for half a second to %s." % next_dest)

	if bool(b.get("has_echo", false)) and not echo_got:
		steps.append("Optional bonus: walk Kira to the floating teal Echo Chime first for +12 Trust.")

	var numbered: Array[String] = []
	for i in range(steps.size()):
		numbered.append("%d. %s" % [i + 1, steps[i]])

	var short_summary: String = "Move Kira to the %s plate, then slide Lantern %s to %.1f to %s." % [plate_side, lamp_dir, target_lamp_x, next_dest]
	return {
		"title": "Gate Guide · %s (%s)" % [str(level.get("code", "L30")), str(b.get("label", "Block"))],
		"steps": numbered,
		"summary": short_summary,
		"target_lamp_x": target_lamp_x,
	}

