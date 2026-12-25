extends Control
## 主選單各模式按鈕上的白色小圖。座標以 32×32 為準。

var id := 0


func _init(p_id := 0, side := 32.0) -> void:
	id = p_id
	size = Vector2(side, side)
	custom_minimum_size = size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _line(points: Array, w := 2.6, close := false) -> void:
	var p := PackedVector2Array(points)
	if close:
		p.append(p[0])
	draw_polyline(p, Color.WHITE, w, true)


func _fill(points: Array) -> void:
	draw_colored_polygon(PackedVector2Array(points), Color.WHITE)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, size / 32.0)
	match id:
		6:      # 球季：獎盃
			_fill([Vector2(9, 5), Vector2(23, 5), Vector2(22, 14), Vector2(18, 19), Vector2(14, 19), Vector2(10, 14)])
			draw_arc(Vector2(9, 10), 4, PI * 0.5, PI * 1.5, 14, Color.WHITE, 2.2, true)
			draw_arc(Vector2(23, 10), 4, -PI * 0.5, PI * 0.5, 14, Color.WHITE, 2.2, true)
			_fill([Vector2(14.5, 19), Vector2(17.5, 19), Vector2(17.5, 24), Vector2(14.5, 24)])
			_fill([Vector2(10, 24), Vector2(22, 24), Vector2(22, 27.5), Vector2(10, 27.5)])
		5:      # 闖關：山頂的旗子
			_line([Vector2(3, 27), Vector2(12, 13), Vector2(17, 20), Vector2(20, 16), Vector2(29, 27)], 2.6, true)
			_line([Vector2(12, 13), Vector2(12, 3)], 2.2)
			_fill([Vector2(12, 3), Vector2(21, 6), Vector2(12, 9)])
		4:      # 挑戰：碼表
			draw_arc(Vector2(16, 18), 10, 0, TAU, 40, Color.WHITE, 2.6, true)
			_line([Vector2(16, 18), Vector2(16, 11.5)])
			_line([Vector2(16, 18), Vector2(20.5, 20)])
			_line([Vector2(16, 8), Vector2(16, 4)])
			_line([Vector2(12.5, 4), Vector2(19.5, 4)])
		3:      # 全壘打大賽：飛出去的球
			draw_circle(Vector2(21, 10), 6.5, Color.WHITE, true, -1.0, true)
			for i in 3:
				var o := Vector2(-4.5 + i * 4.5, -4.5 + i * 4.5)
				_line([Vector2(14, 17) + o * 0.8, Vector2(5, 26) + o * 0.8], 2.2)
		-2:     # 修煉場：山門
			_fill([Vector2(2, 6), Vector2(16, 7.5), Vector2(30, 6), Vector2(28.5, 10.5), Vector2(3.5, 10.5)])
			_line([Vector2(6, 15.5), Vector2(26, 15.5)], 2.4)
			_line([Vector2(9.5, 10), Vector2(8.5, 28)], 3.0)
			_line([Vector2(22.5, 10), Vector2(23.5, 28)], 3.0)
		-3:     # 草根傳奇：嫩芽
			_line([Vector2(16, 28), Vector2(16, 14)], 2.8)
			_fill([Vector2(16, 16), Vector2(8, 15), Vector2(4, 7), Vector2(12, 8)])
			_fill([Vector2(16, 14), Vector2(24, 12), Vector2(28, 4), Vector2(19, 6)])
			_line([Vector2(8, 28), Vector2(24, 28)], 2.4)
		-1:     # 任務：勾選清單
			_line([Vector2(6, 5), Vector2(26, 5), Vector2(26, 28), Vector2(6, 28)], 2.4, true)
			for y: float in [12.0, 20.0]:
				_line([Vector2(10, y), Vector2(12, y + 2), Vector2(15, y - 2)], 2.0)
				_line([Vector2(18, y), Vector2(23, y)], 2.0)
	draw_set_transform(Vector2.ZERO)
