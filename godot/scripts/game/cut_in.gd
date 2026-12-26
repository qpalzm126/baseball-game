extends Control
## 球員特寫：特殊能力觸發或球員開口說話時，球員卡從左邊衝進來，停一下再衝出去。不擋操作；打擊時投手等它收掉才投（main.gd）。

const CardView := preload("res://scripts/game/card_view.gd")
const CardRules := preload("res://scripts/cards/card_rules.gd")
const HOLD := 1.1
const QUOTE_HOLD := 1.7
const SIZE := Vector2(400, 128)

var _tween: Tween
var _box: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 斜切的底色，加上往後拉的速度線。
class Slash:
	extends Control
	var tint := Color.WHITE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_colored_polygon(PackedVector2Array([Vector2(0, 14), Vector2(w, 14), Vector2(w - 44, h - 14), Vector2(0, h - 14)]), Color(0.03, 0.05, 0.1, 0.9))
		draw_colored_polygon(PackedVector2Array([Vector2(w, 14), Vector2(w + 14, 14), Vector2(w - 30, h - 14), Vector2(w - 44, h - 14)]), tint)
		draw_rect(Rect2(0, 14, w, 3), tint)
		draw_rect(Rect2(0, h - 17, w - 42, 3), tint)
		for i in 5:
			var y := 30.0 + i * 17.0
			draw_line(Vector2(110 + i * 23, y), Vector2(w - 70 - i * 9, y), Color(tint, 0.13), 2.0)


## y：畫面上的高度。delay：等幾秒才進來。
func show_trait(roster: CardView.Roster, card: Dictionary, trait_id: String, y: float, delay := 0.0) -> void:
	var t: Dictionary = CardRules.Data.TRAITS[trait_id]
	var tint: Color = Color("fbbf24") if roster.growth.awake.get(card["id"], "") == trait_id else (CardRules.RARITY_COLORS[CardRules.rarity_of(card)] as Color).lightened(0.3)
	_slide(roster, card, tint, [[card["name"], 18, Color.WHITE, 22.0], ["★ %s" % t["name"], 30, tint, 42.0], [t["desc"], 14, Color(0.85, 0.9, 0.96), 84.0]], y, delay, HOLD)


## 球員說一句話。
func show_quote(roster: CardView.Roster, card: Dictionary, text: String, y: float, delay := 0.0) -> void:
	var tint := (CardRules.RARITY_COLORS[CardRules.rarity_of(card)] as Color).lightened(0.3)
	_slide(roster, card, tint, [[card["name"], 16, tint, 20.0], ["「%s」" % text, 21, Color.WHITE, 42.0]], y, delay, QUOTE_HOLD)


## lines：[文字, 字級, 顏色, 高度]。只有兩行時（名字和一句話），第二行太長會折行。
func _slide(roster: CardView.Roster, card: Dictionary, tint: Color, lines: Array, y: float, delay: float, hold: float) -> void:
	clear()
	_box = Slash.new()
	_box.tint = tint
	_box.size = SIZE
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	var view := CardView.new(card, Vector2(94, 122))
	view.show_growth(roster)
	view.position = Vector2(10, 3)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(view)
	for l: Array in lines:
		var label := Label.new()
		label.text = l[0]
		label.add_theme_font_size_override("font_size", l[1])
		label.add_theme_color_override("font_color", l[2])
		label.position = Vector2(116, l[3])
		label.size = Vector2(240, 20)
		if lines.size() == 2 and l == lines[-1]:
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		else:
			label.clip_text = true
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.add_child(label)
	_box.position = Vector2(-SIZE.x - 30, y)
	_tween = create_tween().set_ignore_time_scale()
	if delay > 0.0:
		_tween.tween_interval(delay)
	_tween.tween_property(_box, "position:x", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_box, "position:x", 10.0, hold)
	_tween.tween_property(_box, "position:x", -SIZE.x - 30, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(clear)


## 特寫還在畫面上，或排好了等著進來。
func busy() -> bool:
	return _tween != null


func clear() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	if is_instance_valid(_box):
		_box.queue_free()
	_box = null
