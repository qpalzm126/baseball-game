extends Control
## 故事頁上半部的場景：球隊更衣室，前面站著這則故事的球員（背影）。

const CardRules := preload("res://scripts/cards/card_rules.gd")
const CardView := preload("res://scripts/game/card_view.gd")
const Portraits := preload("res://scripts/game/portraits.gd")
const Look := preload("res://scripts/game/ui_look.gd")

var _cast: Array[TextureRect] = []
var _walk := 1.0:                       # 1 還在場外，0 站定
	set(v):
		_walk = v
		_place()


func _init(ids: Array = [], height := 270.0) -> void:
	custom_minimum_size = Vector2(0, height)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id: String in ids:
		var card := CardRules.card(id)
		if card.is_empty():
			continue
		var p := TextureRect.new()
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p.stretch_mode = TextureRect.STRETCH_SCALE
		p.material = CardView.look_material(CardView.PHOTO, CardRules.rarity_of(card))
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.set_meta("card", card)
		add_child(p)
		_cast.append(p)
	resized.connect(_place)
	_load("")


func _ready() -> void:
	var t := create_tween()                 # 從兩側走進畫面
	t.tween_property(self, "_walk", 0.0, 0.45).from(1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _load(_id: String) -> void:
	for p in _cast:
		p.texture = Portraits.photo(p.get_meta("card"))
		if p.texture == null:
			var s := Portraits.studio()
			if s and not s.ready_for.is_connected(_load):
				s.ready_for.connect(_load)


func _place() -> void:
	for i in _cast.size():
		var h := size.y * (0.96 if i == 0 else 0.84)
		var p := _cast[i]
		p.size = Vector2(h * 114.0 / 105.0, h)
		var x := 0.5 if _cast.size() == 1 else (0.30 if i == 0 else 0.72)
		p.modulate.a = 1.0 - _walk
		p.position = Vector2(size.x * x - p.size.x * 0.5 + _walk * (-60.0 if i == 0 else 60.0), size.y - h + 2.0)


func _shade(rect: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]), PackedColorArray([top, top, bottom, bottom]))


func _draw() -> void:
	var floor_y := size.y * 0.80
	_shade(Rect2(0, 0, size.x, floor_y), Color("33425e"), Color("1c2740"))
	var n := maxi(4, int(size.x / 108.0))
	var w := size.x / n
	for i in n:                             # 一排置物櫃
		var r := Rect2(i * w + 4, size.y * 0.09, w - 8, floor_y - size.y * 0.09)
		_shade(r, Color("4a3524"), Color("2b1d14"))
		_shade(r.grow(-6), Color("17120f"), Color("231913"))
		_shade(Rect2(r.position + Vector2(6, 6), Vector2(r.size.x - 12, 5)), Color("7a5a3c"), Color("5a4029"))
		draw_rect(Rect2(r.position + Vector2(6, r.size.y * 0.24), Vector2(r.size.x - 12, 4)), Color("6b4d32"))
		var team: Color = [Color("b91c1c"), Color("1d4ed8"), Color("15803d")][i % 3]
		var cx := r.get_center().x
		var y := r.position.y + r.size.y * 0.33
		var s := minf(1.0, r.size.x / 96.0) * size.y / 270.0
		draw_line(Vector2(r.position.x + 6, y - 4 * s), Vector2(r.end.x - 6, y - 4 * s), Color("94a3b8"), 2.0)
		var shirt := PackedVector2Array()   # 掛著的球衣
		for q: Vector2 in [Vector2(-9, 0), Vector2(9, 0), Vector2(30, 10), Vector2(25, 26), Vector2(18, 22), Vector2(18, 64), Vector2(-18, 64), Vector2(-18, 22), Vector2(-25, 26), Vector2(-30, 10)]:
			shirt.append(Vector2(cx, y) + q * s)
		draw_colored_polygon(shirt, Color("a9b2c2").darkened(0.12 * (i % 2)))
		draw_line(shirt[2], shirt[3], team, 4 * s, true)
		draw_line(shirt[8], shirt[9], team, 4 * s, true)
		draw_circle(Vector2(cx, r.position.y + r.size.y * 0.24 - 6 * s), 10 * s, team.darkened(0.2), true, -1.0, true)      # 架上的帽子
		draw_rect(Rect2(cx - 12 * s, r.position.y + r.size.y * 0.24 - 5 * s, 24 * s, 5 * s), Color("17120f"))
		draw_rect(Rect2(cx - 13 * s, r.position.y + r.size.y * 0.24 - 6 * s, 26 * s, 3 * s), team.darkened(0.35))
	_shade(Rect2(0, floor_y, size.x, size.y - floor_y), Color("27344d"), Color("0e1524"))
	_shade(Rect2(0, floor_y - 14, size.x, 10), Color("b07f4c"), Color("7d5730"))      # 長椅
	draw_rect(Rect2(0, floor_y - 4, size.x, 3), Color("4a3119"))
	for i in 3:                             # 頂燈
		var x := size.x * (0.2 + 0.3 * i)
		draw_polygon(PackedVector2Array([Vector2(x - 26, 0), Vector2(x + 26, 0), Vector2(x + 120, size.y), Vector2(x - 120, size.y)]),
			PackedColorArray([Color(1, 0.92, 0.72, 0.20), Color(1, 0.92, 0.72, 0.20), Color(1, 0.92, 0.72, 0), Color(1, 0.92, 0.72, 0)]))
		draw_rect(Rect2(x - 26, 0, 52, 4), Color(1, 0.96, 0.84))
	_shade(Rect2(0, size.y * 0.6, size.x, size.y * 0.4), Color(0.02, 0.03, 0.06, 0), Color(0.02, 0.03, 0.06, 0.75))
