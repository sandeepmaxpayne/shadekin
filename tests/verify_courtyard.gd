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
	print("=== Shadekin 50-Level Shifting Sanctum Verification (Godot 4.8-stable) ===")
	var levels := CourtyardData.get_levels()
	_assert(levels.size() == 50, "Loads all 50 levels from levels_50_v4.json")
	_assert(str(levels[0]["title"]) == "The Warm Seam", "Level 1 is The Warm Seam")
	_assert(str(levels[30]["layout_mode"]) == "VERTICAL_CONVERGENCE", "Level 31 uses VERTICAL_CONVERGENCE")
	_assert(str(levels[44]["layout_mode"]) == "CRUCIFORM_CONVERGENCE" and int(levels[44]["block_count"]) == 5, "Level 45 is 5-block CRUCIFORM_CONVERGENCE")
	_assert(str(levels[49]["title"]) == "Final Equilibrium" and int(levels[49]["block_count"]) == 5, "Level 50 is Final Equilibrium (5 blocks)")

	var worlds := {}
	var multi_block := 0
	var inverted_conns := 0
	var converge_blocks := 0
	var all_goals_ok := true
	for lvl in levels:
		worlds[int(lvl["world"])] = true
		var bc := int(lvl["block_count"])
		if bc >= 2:
			multi_block += 1
		for b in lvl["blocks"]:
			if str(b["shift_mode"]).begins_with("CONVERGE"):
				converge_blocks += 1
		for c in lvl["connectors"]:
			if bool(c.get("inverted_outer", false)) or str(c["type"]) == "OUTER_INVERTED_STAIR":
				inverted_conns += 1
		for bi in range(bc):
			if CourtyardData.get_block_goal(lvl, bi).is_empty():
				all_goals_ok = false

	_assert(worlds.size() == 8, "Covers all 8 worlds")
	_assert(multi_block == 47, "47 multi-storey connected levels (L04..L50)")
	_assert(converge_blocks > 0, "Contains converging blocks (%d total)" % converge_blocks)
	_assert(inverted_conns > 0, "Contains outer inverted stair connectors (%d total)" % inverted_conns)
	_assert(all_goals_ok, "Every block across all 50 levels has a goal string")

	# Daily Challenge deterministic generation
	var d1 := CourtyardData.build_daily_challenge(levels, "2027-01-01")
	var d2 := CourtyardData.build_daily_challenge(levels, "2027-01-01")
	_assert(bool(d1.get("is_daily", false)) and int(d1["daily_seed"]) == 20270101, "Daily Challenge generates valid seed #20270101")
	_assert(str(d1["daily_modifier"]) == str(d2["daily_modifier"]) and str(d1["title"]) == str(d2["title"]), "Daily Challenge is deterministic per date")

	# Test Daily Challenge unlock gating (locked before L50, unlocked after L50)
	var gs: Node = (load("res://scripts/game_state.gd") as GDScript).new()
	gs.cleared_levels = {}
	gs.level_50_completed = false
	_assert(not gs.is_level_50_completed(), "Daily Challenge is LOCKED before Level 50 completion")
	gs.cleared_levels["49"] = true
	_assert(not gs.is_level_50_completed(), "Daily Challenge stays LOCKED after Level 49")
	gs.cleared_levels["50"] = true
	_assert(gs.is_level_50_completed(), "Daily Challenge UNLOCKS once Level 50 is completed")
	gs.free()

	print("=== Results: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
