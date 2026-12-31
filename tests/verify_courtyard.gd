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
	print("=== Shadow Soul 3D Courtyard Verification (Godot 4.8-stable) ===")
	var rooms := CourtyardData.get_rooms()
	_assert(rooms.size() == 3, "Has 3 courtyard chambers")
	_assert(rooms[0]["title"] == "The Warm Seam", "Chamber 1 is The Warm Seam")
	_assert(rooms[1]["has_lure"] == true, "Chamber 2 has Chime Lure")
	_assert(rooms[2]["has_glare"] == true and rooms[2]["has_pillar"] == true and rooms[2]["has_echo"] == true, "Chamber 3 has Moonwell Glare, Pillar, and Echo Chime")
	print("=== Results: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
