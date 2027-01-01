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

	# Test 3-minute struggle hint system (Level 30 onwards + Daily Challenge)
	_assert(is_equal_approx(CourtyardData.HINT_DELAY_SEC, 180.0), "Hint delay is exactly 180 seconds (3 mins)")
	_assert(not CourtyardData.is_hint_eligible(levels[28]), "Level 29 is NOT hint-eligible")
	_assert(CourtyardData.is_hint_eligible(levels[29]), "Level 30 IS hint-eligible")
	_assert(CourtyardData.is_hint_eligible(levels[49]), "Level 50 IS hint-eligible")
	_assert(CourtyardData.is_hint_eligible(d1), "Daily Challenge IS hint-eligible")
	var all_hints_ok := true
	for li in range(29, levels.size()):
		var lv: Dictionary = levels[li]
		for bi in range(int(lv["block_count"])):
			var hd := CourtyardData.get_block_hint(lv, bi)
			var lx := float(hd.get("target_lamp_x", 99.0))
			if (hd.get("steps", []) as Array).is_empty() or lx < -3.6 or lx > 3.6:
				all_hints_ok = false
	_assert(all_hints_ok, "Every block in Levels 30–50 generates valid steps and clamped lantern target")
	var h_low := CourtyardData.get_block_hint(levels[29], 0, {"trust": 20, "sw_body_active": true, "lure_safe": true})
	var h_joined := "\n".join(h_low["steps"])
	_assert(h_joined.contains("below 30") and h_joined.contains("✓ "), "Hint updates live for low trust and completed steps")

	# Test 5-level batch unlocking + 10-minute Play Store trial
	var gbt: Node = (load("res://scripts/game_state.gd") as GDScript).new()
	gbt.cleared_levels = {}
	gbt.level_50_completed = false
	gbt.full_game_unlocked = false
	gbt.trial_elapsed_sec = 0.0
	gbt.trial_expired_emitted = false
	_assert(gbt.is_level_unlocked(1) and gbt.is_level_unlocked(5) and not gbt.is_level_unlocked(6), "Batch 1 (L01–L05) open by default, L06 locked")
	_assert(is_equal_approx(gbt.get_trial_remaining_sec(), 600.0) and gbt.get_trial_time_text() == "10:00", "Fresh download starts with 10:00 trial")
	_assert(gbt.get_batch_label(1) == "Free Slice" and gbt.get_batch_label(7) == "Triad" and gbt.get_batch_label(10) == "Apex & Cruciform", "Batch labels match blueprint tiers")
	gbt.cleared_levels["5"] = true
	_assert(gbt.is_level_unlocked(6) and gbt.is_level_unlocked(10) and not gbt.is_level_unlocked(11), "Clearing L05 unlocks L06–L10, keeps L11 locked")
	gbt.cleared_levels["30"] = true
	_assert(gbt.is_level_unlocked(31) and gbt.is_level_unlocked(35) and not gbt.is_level_unlocked(36), "Clearing L30 unlocks Triad L31–L35")
	gbt.cleared_levels["45"] = true
	_assert(gbt.is_level_unlocked(46) and gbt.is_level_unlocked(50), "Clearing L45 unlocks Apex L46–L50")
	gbt.advance_trial_time(600.0)
	_assert(gbt.is_trial_expired() and gbt.is_level_unlocked(5) and not gbt.is_level_unlocked(6), "Trial expiry keeps L01–L05 open and locks L06–L50")
	_assert(gbt.get_lock_reason(6) == "Full Unlock", "Expired trial shows Full Unlock reason")
	gbt.unlock_full_game()
	_assert(gbt.is_level_unlocked(6) and gbt.is_level_unlocked(50), "Full unlock restores gate-unlocked batches")
	gbt.free()

	print("=== Results: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
