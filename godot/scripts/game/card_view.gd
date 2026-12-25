extends Button
## 一張球員卡（也用來畫空的守備位置）。所有尺寸以 BASE 為準，依實際大小縮放。

const CardRules := preload("res://scripts/cards/card_rules.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const Portraits := preload("res://scripts/game/portraits.gd")
const BASE := Vector2(120, 156)

var card := {}
var slot := ""             # 放在哪個守備位置；空字串 = 卡片清單
var selected := false
var locked := false        # 還沒收藏到
var level := 0             # 特訓等級
var mood := 0              # 調子，-2 到 2
var awake := false         # 已經覺醒
var in_team := false       # 清單裡已經在陣容中的卡
var _clock := 0.0


func _init(p_card := {}, p_size := BASE) -> void:
	card = p_card
	custom_minimum_size = p_size
	size = p_size
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_PASS     # 在清單裡按住拖曳時，讓外層可以捲動
	for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	set_process(not card.is_empty() and CardRules.rarity_of(card) == "SSR")


## 帶入這張卡的養成狀態。
func show_growth(roster: Roster) -> void:
	if card.is_empty():
		return
	level = roster.level(card["id"])
	mood = roster.growth.mood(card["id"])
	awake = roster.growth.awake.has(card["id"])
	queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _text(at: Vector2, text: String, width: float, font_size: float, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var font := get_theme_default_font()
	var fs := maxi(1, int(font_size))
	while fs > 6 and font.get_string_size(text, align, -1, fs).x > width:
		fs -= 1
	draw_string(font, at, text, align, width, fs, color)


func _box(rect: Rect2, color: Color, radius: float, border := Color.TRANSPARENT, width := 0.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(radius))
	if width > 0.0:
		sb.border_color = border
		sb.set_border_width_all(maxi(1, int(width)))
	draw_style_box(sb, rect)


func _draw() -> void:
	var k := size.x / BASE.x
	if card.is_empty():
		_box(Rect2(Vector2.ZERO, size), Color(0.05, 0.09, 0.16, 0.75), 10 * k, Color("fbbf24") if selected else Color(1, 1, 1, 0.35), 2 * k)
		_text(Vector2(0, size.y * 0.5), "＋", size.x, 34 * k, Color(1, 1, 1, 0.6))
		_text(Vector2(4 * k, size.y * 0.5 + 28 * k), CardRules.SLOT_NAMES.get(slot, ""), size.x - 8 * k, 16 * k, Color(1, 1, 1, 0.8))
		return
	var rarity := CardRules.rarity_of(card)
	var tint: Color = CardRules.RARITY_COLORS[rarity]
	var league: Color = CardRules.Data.LEAGUES[card["league"]]["color"]
	_box(Rect2(Vector2.ZERO, size), tint.darkened(0.62), 10 * k, tint, 3 * k)
	# 底色：上亮下暗的光束，越高級越亮
	var rays := {"SSR": 9, "SR": 6, "R": 3, "N": 0}
	var c := Vector2(size.x * 0.5, 74 * k)
	for i in int(rays[rarity]):
		var a := TAU * i / float(rays[rarity]) + _clock * 0.25
		var r := 58.0 * k
		draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a) * r, c + Vector2.from_angle(a + 0.28) * r]), Color(tint.lightened(0.3), 0.22))
	_draw_player(c, k, league)
	# 名字
	_box(Rect2(5 * k, 108 * k, size.x - 10 * k, 24 * k), Color(0.02, 0.04, 0.08, 0.85), 5 * k)
	_text(Vector2(8 * k, 126 * k), card["name"], size.x - 16 * k, 19 * k, Color.WHITE)
	# 位置與最強的兩項能力
	var pitcher := CardRules.is_pitcher(card) and not (CardRules.is_batter(card) and not slot in CardRules.PIT_SLOTS)
	var where: String = "/".join(card["pos"]) if CardRules.is_batter(card) else card["role"]
	if CardRules.is_batter(card) and CardRules.is_pitcher(card):
		where = "DH/先發"
	if slot != "":
		where = CardRules.SLOT_NAMES[slot]
	var off: bool = slot in CardRules.FIELD_SLOTS and not slot in card["pos"]
	_text(Vector2(7 * k, 148 * k), where, 58 * k, 13 * k, Color("f87171") if off else Color(0.82, 0.87, 0.94), HORIZONTAL_ALIGNMENT_LEFT)
	var stats: Array = card["pit"] if pitcher else card["bat"]
	var names: Array = CardRules.Data.PIT_SHORT if pitcher else CardRules.Data.BAT_SHORT
	var rank := range(5)
	rank.sort_custom(func(a: int, b: int) -> bool: return stats[a] > stats[b])
	for i in 2:
		var g := CardRules.grade(stats[rank[i]])
		_text(Vector2((64 + i * 26) * k, 148 * k), names[rank[i]] + g, 25 * k, 13 * k, CardRules.GRADE_COLORS[g], HORIZONTAL_ALIGNMENT_RIGHT)
	# cost 與等級
	draw_circle(Vector2(19, 19) * k, 15 * k, Color(0.02, 0.04, 0.08, 0.95))
	draw_arc(Vector2(19, 19) * k, 15 * k, 0, TAU, 32, tint.lightened(0.25), 2 * k, true)
	_text(Vector2(5 * k, 26 * k), str(CardRules.cost_of(card)), 28 * k, 19 * k, Color.WHITE)
	_text(Vector2(size.x - 48 * k, 22 * k), rarity, 41 * k, 18 * k, tint.lightened(0.45), HORIZONTAL_ALIGNMENT_RIGHT)
	if level > 0:
		_text(Vector2(6 * k, 50 * k), "Lv%d" % level, 30 * k, 14 * k, Color("fde047"), HORIZONTAL_ALIGNMENT_LEFT)
	if mood != 0:              # 調子：箭頭越陡越好（或越差）
		var at := Vector2(16, 70 if level > 0 else 50) * k
		var tip := Vector2.from_angle(-PI * 0.25 * mood) * 9.0 * k
		var mc: Color = Roster.Growth.MOOD_COLORS[mood + 2]
		draw_circle(at, 12 * k, Color(0.02, 0.04, 0.08, 0.85))
		draw_line(at - tip, at + tip * 0.4, mc, 4 * k, true)
		draw_colored_polygon(PackedVector2Array([at + tip, at + tip.rotated(PI * 0.72) * 0.75, at + tip.rotated(-PI * 0.72) * 0.75]), mc)
	if awake:
		_box(Rect2(2 * k, 2 * k, size.x - 4 * k, size.y - 4 * k), Color.TRANSPARENT, 9 * k, Color("fde047"), 2 * k)
		_box(Rect2(size.x - 44 * k, 88 * k, 38 * k, 18 * k), Color("b45309"), 4 * k)
		_text(Vector2(size.x - 44 * k, 102 * k), "覺醒", 38 * k, 13 * k, Color("fef3c7"))
	if in_team:
		_box(Rect2(size.x - 44 * k, 28 * k, 38 * k, 18 * k), Color("16a34a"), 4 * k)
		_text(Vector2(size.x - 44 * k, 42 * k), "上場", 38 * k, 13 * k, Color.WHITE)
	if locked:
		_box(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.06, 0.66), 10 * k)
		_text(Vector2(0, 80 * k), "未收藏", size.x, 20 * k, Color(1, 1, 1, 0.85))
	if selected:
		_box(Rect2(Vector2.ZERO, size), Color.TRANSPARENT, 10 * k, Color("fef08a"), 4 * k)
	elif is_hovered():
		_box(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.06), 10 * k)


func _on_photo(id: String) -> void:
	if not card.is_empty() and card["id"] == id:
		queue_redraw()


## 球員背影：帽子、球衣和背號。只畫背面，不描繪任何真人的長相。
func _draw_player(c: Vector2, k: float, league: Color) -> void:
	var photo := Portraits.photo(card)
	if photo:
		draw_texture_rect(photo, Rect2(3 * k, 3 * k, size.x - 6 * k, 105 * k), false)
		return
	# 3D 照片還沒拍好之前先畫簡單的背影
	var s := Portraits.studio()
	if s and not s.ready_for.is_connected(_on_photo):
		s.ready_for.connect(_on_photo)
	var jersey := Color(0.95, 0.96, 0.98)
	var skin := Color(0.80, 0.62, 0.48)
	draw_rect(Rect2(c + Vector2(-7, -26) * k, Vector2(14, 14) * k), skin.darkened(0.12))
	draw_circle(c + Vector2(0, -32) * k, 14 * k, skin)
	# 帽子（背面）與調整帶的開口
	var cap := PackedVector2Array()
	for i in 17:
		cap.append(c + Vector2(0, -34) * k + Vector2.from_angle(PI + PI * i / 16.0) * 15.5 * k)
	draw_colored_polygon(cap, league.darkened(0.15))
	draw_rect(Rect2(c + Vector2(-15.5, -35) * k, Vector2(31, 5) * k), league.darkened(0.35))
	var body := PackedVector2Array([Vector2(-10, -17), Vector2(10, -17), Vector2(29, -10), Vector2(41, 14), Vector2(29, 21), Vector2(24, 11), Vector2(24, 33),
		Vector2(-24, 33), Vector2(-24, 11), Vector2(-29, 21), Vector2(-41, 14), Vector2(-29, -10)])
	for i in body.size():
		body[i] = c + body[i] * k
	draw_colored_polygon(body, jersey)
	for side: float in [-1.0, 1.0]:      # 袖口
		draw_line(c + Vector2(41 * side, 14) * k, c + Vector2(29 * side, 21) * k, league, 4 * k, true)
	_text(c + Vector2(-24, 23) * k, str(card["no"]), 48 * k, 33 * k, league.darkened(0.25))
