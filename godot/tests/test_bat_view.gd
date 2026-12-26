extends SceneTree
## 打擊視角的計算。執行：godot --headless --path godot -s res://tests/test_bat_view.gd

const BatView := preload("res://scripts/sim/bat_view.gd")
const Menu := preload("res://scripts/game/menu.gd")

const BASE := [Vector3(0.32, 1.78, 4.1), Vector3(0.12, 0.92, -18.44), 40.0]
const ZONE := Vector3(0.0, 0.8, 0.0)
const RELEASE := Vector3(-0.55, 1.8, -16.59)

var failures := 0


func _init() -> void:
	_check(BatView.PRESETS.size() == Menu.VIEW_NAMES.size(), "every preset has a name")
	var standard := BatView.view(BASE, ZONE, 0, Vector3.ZERO)
	_check((standard[0] as Vector3).is_equal_approx(BASE[0]) and is_equal_approx(standard[2], 40.0), "standard keeps the original position and fov")
	_check(_screen(standard, BASE[1]).length() < 0.001, "standard still looks at the original point")
	var zone_home := _screen(standard, ZONE)
	for nudge: Vector3 in [Vector3(0.8, 0, 0), Vector3(0, 1.5, 0), Vector3(0, -0.6, 3.0), Vector3(-1, 2, -2)]:
		var v := BatView.view(BASE, ZONE, 0, nudge)
		var drift := (_screen(v, ZONE) - zone_home).length()
		_check(drift < deg_to_rad(2.0), "nudging %s keeps the zone where it was on screen (moved %.2f°)" % [nudge, rad_to_deg(drift)])
	for i in BatView.PRESETS.size():
		for nudge: Vector3 in [Vector3.ZERO, BatView.NUDGE_MIN, BatView.NUDGE_MAX]:
			var v := BatView.view(BASE, ZONE, i, nudge)
			var half := deg_to_rad(float(v[2]) * 0.5)
			var z := _screen(v, ZONE)
			var r := _screen(v, RELEASE)
			_check(absf(z.y) < half * 0.95, "%s %s: zone is on screen (%.1f° of %.1f°)" % [Menu.VIEW_NAMES[i], nudge, rad_to_deg(z.y), rad_to_deg(half)])
			_check(absf(r.y) < half * 0.95, "%s %s: release point is on screen (%.1f° of %.1f°)" % [Menu.VIEW_NAMES[i], nudge, rad_to_deg(r.y), rad_to_deg(half)])
			_check((v[0] as Vector3).y > BatView.MIN_HEIGHT - 0.001 and (v[0] as Vector3).z > BatView.MIN_BACK - 0.001, "%s %s: camera stays above ground behind the plate (%s)" % [Menu.VIEW_NAMES[i], nudge, v[0]])
	var far := BatView.view(BASE, ZONE, 0, Vector3(50, 50, 50))
	_check((far[0] as Vector3).is_equal_approx((BASE[0] as Vector3) + BatView.NUDGE_MAX), "nudges are clamped")
	print("ALL PASSED (0 failures)" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures > 0 else 0)


## point 在這個視角裡離畫面中心的角度：(往右, 往上)，弧度。
func _screen(v: Array, point: Vector3) -> Vector2:
	var t := Transform3D().looking_at((v[1] as Vector3) - (v[0] as Vector3), Vector3.UP)
	var local: Vector3 = t.basis.inverse() * (point - (v[0] as Vector3))
	return Vector2(atan2(local.x, -local.z), atan2(local.y, -local.z))


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", what)
