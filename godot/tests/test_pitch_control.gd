extends SceneTree
## 玩家控球的測試。執行：godot --headless --path godot -s res://tests/test_pitch_control.gd

const PitchControl := preload("res://scripts/sim/pitch_control.gd")
const ZONE := Vector3(0.216, 0.48, 1.07)
const MIDDLE := Vector2(0.0, 0.775)
const CORNER := Vector2(0.216, 0.48)

var failures := 0


func _init() -> void:
	_test_edge()
	_test_spread()
	_test_pull()
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1


func _test_edge() -> void:
	print("瞄準點離中心多遠")
	expect(is_zero_approx(PitchControl.edge(MIDDLE, ZONE)), "正中是 0")
	expect(is_equal_approx(PitchControl.edge(CORNER, ZONE), 1.0), "角落是 1")
	expect(is_equal_approx(PitchControl.edge(Vector2(0.0, 1.07), ZONE), 1.0), "上緣是 1")
	expect(is_equal_approx(PitchControl.edge(Vector2(-0.108, 0.775), ZONE), 0.5), "左右對稱，半路是 0.5")
	expect(is_equal_approx(PitchControl.edge(Vector2(0.6, 0.15), ZONE), PitchControl.EDGE_CAP), "遠在好球帶外不再增加")


func _test_spread() -> void:
	print("散布")
	var middle := PitchControl.spread(1.0, 0.0, true, MIDDLE, ZONE)
	var corner := PitchControl.spread(1.0, 0.0, true, CORNER, ZONE)
	expect(is_equal_approx(middle, PitchControl.BASE), "完美出手瞄正中只有基本誤差")
	expect(is_equal_approx(corner - middle, PitchControl.EDGE_SPREAD), "瞄角落多 EDGE_SPREAD")
	expect(PitchControl.spread(1.0, 0.0, true, (MIDDLE + CORNER) * 0.5, ZONE) - middle < (corner - middle) * 0.3, "靠近中心的一半幾乎不受影響")
	expect(PitchControl.spread(0.5, 0.0, true, MIDDLE, ZONE) > middle, "時機差比較散")
	expect(PitchControl.spread(1.0, 1.0, true, MIDDLE, ZONE) > middle, "累了比較散")
	expect(PitchControl.spread(1.0, 0.0, false, MIDDLE, ZONE) > middle, "變化球比較散")


func _test_pull() -> void:
	print("出手時機帶偏的方向")
	expect(is_zero_approx(PitchControl.pull(0.8, 0.8, 1.0)), "完美出手不偏")
	expect(PitchControl.pull(0.6, 0.8, 0.2) > 0.0, "太早偏高")
	expect(PitchControl.pull(0.95, 0.8, 0.2) < 0.0, "太晚偏低")
	expect(is_equal_approx(PitchControl.pull(0.3, 0.8, 0.0), PitchControl.PULL), "時機最差偏 PULL")
	expect(absf(PitchControl.pull(0.7, 0.8, 0.6)) < absf(PitchControl.pull(0.6, 0.8, 0.2)), "差得越多偏得越多")
