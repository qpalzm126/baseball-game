extends SceneTree
## 冷熱區與配球的自動測試。執行：godot --headless --path godot -s res://tests/test_pitch_plan.gd

const PitchPlan := preload("res://scripts/sim/pitch_plan.gd")

const ZONE := Vector3(0.216, 0.48, 1.07)

var failures := 0


func _init() -> void:
	_test_zones()
	_test_cells()
	_test_read()
	_test_location()
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		failures += 1


func _test_zones() -> void:
	var shapes := {}
	var ok := true
	for i in 200:
		var z := PitchPlan.zones("team/%d" % i)
		shapes[z] = true
		ok = ok and z.size() == 9 and z.count(PitchPlan.HOT) == 2 and z.count(PitchPlan.COLD) == 2
		# 冷區不會貼著熱區，不然瞄準差一點就從最好投變成最危險
		for c in 9:
			for o in 9:
				if z[c] == PitchPlan.HOT and z[o] == PitchPlan.COLD and absi(c / 3 - o / 3) + absi(c % 3 - o % 3) < 2 and c != 4:
					ok = false
	_check(ok, "每位打者兩格熱、兩格冷，冷熱不相鄰（熱區在正中間除外）")
	_check(shapes.size() > 20, "不同打者的冷熱區不一樣（200 人有 %d 種）" % shapes.size())
	_check(PitchPlan.zones("赤狐/3") == PitchPlan.zones("赤狐/3"), "同一位打者每次都一樣")


func _test_cells() -> void:
	_check(PitchPlan.cell_at(Vector2(-0.2, 1.05), ZONE) == 0, "x 最小、最高的是第 0 格")
	_check(PitchPlan.cell_at(Vector2(0.2, 0.5), ZONE) == 8, "x 最大、最低的是第 8 格")
	_check(PitchPlan.cell_at(Vector2(0.0, 0.78), ZONE) == 4, "正中間是第 4 格")
	_check(PitchPlan.cell_at(Vector2(0.3, 0.78), ZONE) == -1, "好球帶外不屬於任何一格")
	var z := PackedInt32Array([1, 0, 0, 0, 0, 0, 0, 0, -1])
	_check(PitchPlan.heat_at(z, Vector2(-0.2, 1.05), ZONE) == 1 and PitchPlan.heat_at(z, Vector2(0.2, 0.5), ZONE) == -1 and PitchPlan.heat_at(z, Vector2(0.4, 0.5), ZONE) == 0, "進壘點對到那一格的冷熱")


func _test_read() -> void:
	_check(PitchPlan.read([], "FF", 8) == 0.0, "第一球不會被看穿")
	_check(PitchPlan.read(["FF", "SL"], "FF", 8) == 0.0, "偶爾重複不會被看穿")
	var four := PitchPlan.read(["FF", "FF", "FF", "FF"], "FF", 8)
	var eight := PitchPlan.read(["FF", "FF", "FF", "FF", "FF", "FF", "FF", "FF"], "FF", 8)
	_check(four > PitchPlan.READ_SHOWN and eight > four and is_equal_approx(eight, PitchPlan.READ_MAX), "同一種球投越多看得越穿（%.2f → %.2f）" % [four, eight])
	_check(PitchPlan.pitch_note(["FF", "FF", "FF", "FF"], "FF", 8, 95.0, 95.0) == -1, "被看穿的球種有警告")
	_check(PitchPlan.pitch_note(["FF"], "CH", 8, 84.0, 95.0) == 1, "跟上一球差 11 mph 標示速差")
	_check(PitchPlan.pitch_note(["FF"], "SI", 8, 93.0, 95.0) == 0, "差 2 mph 不標示")
	_check(PitchPlan.pitch_note([], "CH", 8, 84.0, 0.0) == 0, "沒有上一球就沒有速差")


func _test_location() -> void:
	var prev := Vector2(-0.18, 1.0)
	_check(PitchPlan.location_miss(Vector2.INF, prev) == 1.0 and PitchPlan.location_note(Vector2.INF, prev) == 0, "第一球沒有位置效果")
	_check(PitchPlan.location_miss(prev, prev + Vector2(0.05, 0.0)) < 1.0 and PitchPlan.location_note(prev, prev + Vector2(0.05, 0.0)) == -1, "同一個位置連投，打者更準")
	_check(PitchPlan.location_miss(prev, prev + Vector2(0.15, 0.0)) == 1.0, "差一點點沒有效果")
	var far := Vector2(0.18, 0.55)
	_check(is_equal_approx(PitchPlan.location_miss(prev, far), PitchPlan.SHIFT_MISS) and PitchPlan.location_note(prev, far) == 1, "高內角之後投低外角，誤差放到最大")
