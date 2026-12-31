# res://tests/verify_courtyard.gd
extends SceneTree

var _passed := 0
var _failed := 0

func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", msg)
	else:
		_failed += 1
		push_error("  [FAIL] " + msg)

func _init() -> void:
	print("=== Shadekin 30-Level Shifting Sanctum Verification (Godot 4.8-stable) ===")
	var levels := CourtyardData.get_levels()
	_assert(levels.size() == 30, "Loads all 30 levels from levels_30_v2.json")
	_assert(str(levels[0]["title"]) == "The Warm Seam", "Level 1 is The Warm Seam")
	_assert(str(levels[29]["title"]) == "Dawn Together", "Level 30 is Dawn Together")

	var worlds := {}
	var multi_block := 0
	var shifting_total := 0
	var conn_total := 0
	var all_goals_ok := true
	for lvl in levels:
		worlds[int(lvl["world"])] = true
		var bc := int(lvl["block_count"])
		if bc >= 2:
			multi_block += 1
		shifting_total += int(lvl["shifting_blocks"])
		conn_total += (lvl["connectors"] as Array).size()
		for bi in range(bc):
			if CourtyardData.get_block_goal(lvl, bi).is_empty():
				all_goals_ok = false

	_assert(worlds.size() == 6, "Covers all 6 worlds")
	_assert(multi_block == 27, "27 multi-storey connected levels (L04..L30)")
	_assert(shifting_total > 0, "Contains shifting blocks (%d total)" % shifting_total)
	_assert(conn_total > 0, "Contains stair/lift connectors (%d total)" % conn_total)
	_assert(all_goals_ok, "Every block across all 30 levels has a goal string")

	print("=== Results: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
