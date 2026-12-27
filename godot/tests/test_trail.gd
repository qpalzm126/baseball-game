extends SceneTree
## 球的軌跡測試。執行：godot --headless --path godot -s res://tests/test_trail.gd

const Trail := preload("res://scripts/game/ball_trail.gd")

var failures := 0


func _init() -> void:
	_test_slow_arc()
	_test_fast_ball()
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1


## 拋物線上每一幀的位置。speed：水平速度（m/s），up：往上的初速。
func _arc(speed: float, up: float, frames: int, fps: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in frames:
		var t := i / fps
		out.append(Vector3(0.0, 1.0 + up * t - 4.9 * t * t, -speed * t))
	return out


## 軌跡的折線離真正的路徑最遠多少。
func _worst_gap(trail: Trail, path: Array[Vector3]) -> float:
	var worst := 0.0
	for p: Vector3 in path:
		var near := INF
		for i in trail._points.size() - 1:
			near = minf(near, Geometry3D.get_closest_point_to_segment(p, trail._points[i], trail._points[i + 1]).distance_to(p))
		worst = maxf(worst, near)
	return worst


func _test_slow_arc() -> void:
	print("慢的球")
	# 內野高飛球：最高點附近每一幀只移動幾公分
	for fps: float in [60.0, 144.0]:
		var trail := Trail.new()
		var path := _arc(2.0, 14.0, int(2.8 * fps), fps)
		for p: Vector3 in path:
			trail.add_point(p)
		expect(_worst_gap(trail, path.slice(maxi(0, path.size() - int(1.4 * fps)))) < 0.05, "%d fps：過最高點的弧線照著畫，沒有被拉成直線" % int(fps))
		expect(trail._points[-1] == path[-1], "%d fps：最後一點是球現在的位置" % int(fps))
		var even := true
		for i in range(1, trail._points.size() - 1):
			even = even and trail._points[i].distance_to(trail._points[i - 1]) >= Trail.MIN_SPACING - 0.001
		expect(even, "%d fps：固定下來的點之間至少隔 %.2f 公尺" % [int(fps), Trail.MIN_SPACING])
		trail.free()


func _test_fast_ball() -> void:
	print("快的球")
	var trail := Trail.new()
	var path := _arc(40.0, 0.0, 30, 60.0)
	for p: Vector3 in path:
		trail.add_point(p)
	expect(_worst_gap(trail, path) < 0.01 and trail._points[-1] == path[-1], "每一幀都留一點")
	for i in 400:
		trail.add_point(Vector3(0.0, 1.0, -30.0 - i * 0.5))
	expect(trail._points.size() <= Trail.MAX_POINTS + 1 and trail._shown.size() == trail._points.size(), "太長會從尾巴丟掉")
	var far := Vector3(5.0, 1.0, -18.0)
	trail.add_point(far)
	expect(trail._points == [far], "球被放到別的地方時不連線，從那裡重新開始")
	# 最快的擊球（120 mph）在 20 fps、三倍快轉下一幀也不到 TELEPORT
	expect(120.0 * 0.447 / 20.0 * 3.0 < Trail.TELEPORT * 1.02, "快轉中的強勁擊球不會被當成瞬間移動")
	trail.free()
