extends Button
## 一張球員卡（也用來畫空的守備位置）。所有尺寸以 BASE 為準，依實際大小縮放。

signal revealed            # 從卡背翻到正面的那一刻

const CardRules := preload("res://scripts/cards/card_rules.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const Portraits := preload("res://scripts/game/portraits.gd")
const Look := preload("res://scripts/game/ui_look.gd")
const FACE := preload("res://shaders/card_face.gdshader")
const PHOTO := preload("res://shaders/card_photo.gdshader")
const DARK := Color(0.015, 0.025, 0.05)
const BASE := Vector2(120, 156)

var card := {}
var slot := ""             # 放在哪個守備位置；空字串 = 卡片清單
var selected := false
var locked := false        # 還沒收藏到
var level := 0             # 特訓等級
var mood := 0              # 調子，-2 到 2
var awake := false         # 已經覺醒
var in_team := false       # 清單裡已經在陣容中的卡
var face_down := false     # 蓋著，還沒翻開
var _flash := 0.0:         # 翻開時的閃光
	set(v):
		_flash = v
		queue_redraw()
var _face: ColorRect
var _photo: TextureRect

static var _materials := {}


func _init(p_card := {}, p_size := BASE) -> void:
	card = p_card
	custom_minimum_size = p_size
	size = p_size
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_PASS     # 在清單裡按住拖曳時，讓外層可以捲動
	for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	if not card.is_empty():
		_build_layers()


## 帶入這張卡的養成狀態。
func show_growth(roster: Roster) -> void:
	if card.is_empty():
		return
	level = roster.level(card["id"])
	mood = roster.growth.mood(card["id"])
	awake = roster.growth.awake.has(card["id"])
	queue_redraw()


## 蓋著或翻開（獎勵畫面）。蓋著時只看得到卡背。
func set_face_down(down: bool) -> void:
	face_down = down
	_refresh()


## 從卡背翻到正面。
func flip(delay := 0.0) -> void:
	set_face_down(true)
	var strong := CardRules.rarity_of(card) in ["SSR", "SR"]
	var t := create_tween()
	t.tween_interval(maxf(delay, 0.05))      # 等容器排好位置
	t.tween_callback(func() -> void: pivot_offset = size * 0.5)
	if strong:                       # 好卡翻開前先晃一下
		for i in 3:
			t.tween_property(self, "rotation", 0.05 if i % 2 == 0 else -0.05, 0.06)
		t.tween_property(self, "rotation", 0.0, 0.05)
	t.tween_property(self, "scale", Vector2(0.02, 1.08), 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		set_face_down(false)
		revealed.emit())
	t.tween_property(self, "scale", Vector2(1.06, 1.06), 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "scale", Vector2.ONE, 0.12)
	t.parallel().tween_property(self, "_flash", 0.0, 0.5 if strong else 0.3).from(1.0)


## 同等級共用的材質。
static func look_material(shader: Shader, rarity: String, back := false) -> ShaderMaterial:
	var key := "%s%s%s" % [shader.resource_path, rarity, back]
	if not _materials.has(key):
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("tint", CardRules.RARITY_COLORS[rarity])
		m.set_shader_parameter("level", ["N", "R", "SR", "SSR"].find(rarity))
		if shader == FACE:
			m.set_shader_parameter("back", back)
		_materials[key] = m
	return _materials[key]


## 底和照片是墊在後面的兩個子節點，文字和圖示由 _draw 畫在上面。
func _build_layers() -> void:
	_face = ColorRect.new()
	_photo = TextureRect.new()
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_SCALE
	for c: Control in [_face, _photo]:
		c.show_behind_parent = true
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	resized.connect(_refresh)
	_refresh()


func _refresh() -> void:
	queue_redraw()
	_sync()


## 讓底和照片跟上現在的 card。每次重畫前也會做，外面改了 card 或照片只要 queue_redraw() 就好。
func _sync() -> void:
	if _face == null:
		return
	var k := size.x / BASE.x
	var rarity := CardRules.rarity_of(card)
	_face.size = size
	_face.color = CardRules.Data.LEAGUES[card["league"]]["color"]
	_face.material = look_material(FACE, "SSR" if face_down else rarity, face_down)
	_photo.position = Vector2(3, 6) * k
	_photo.size = Vector2(114, 105) * k
	_photo.material = look_material(PHOTO, rarity)
	_photo.visible = not face_down
	_photo.texture = Portraits.photo(card)
	if _photo.texture == null:         # 還沒拍好：拍好會通知
		var s := Portraits.studio()
		if s and not s.ready_for.is_connected(_on_photo):
			s.ready_for.connect(_on_photo)


func _text(at: Vector2, text: String, width: float, font_size: float, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER, outline := 0.0) -> void:
	var font := get_theme_default_font()
	var fs := maxi(1, int(font_size))
	while fs > 6 and font.get_string_size(text, align, -1, fs).x > width:
		fs -= 1
	if outline > 0.0:
		draw_string_outline(font, at, text, align, width, fs, maxi(1, roundi(outline)), DARK)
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
	if k <= 0.0:              # 版面還沒排好
		return
	if card.is_empty():
		_draw_empty(k)
		return
	_sync()
	if face_down:
		_draw_state(k)
		return
	var rarity := CardRules.rarity_of(card)
	var tint: Color = CardRules.RARITY_COLORS[rarity]
	if _photo.texture == null:         # 照片拍好之前先放背號
		_text(Vector2(0, 88 * k), str(card["no"]), size.x, 62 * k, Color(1, 1, 1, 0.16))
	# 名字
	_text(Vector2(8 * k, 129 * k), card["name"], size.x - 16 * k, 19 * k, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4 * k)
	# 位置與最強的兩項能力
	var pitcher := CardRules.is_pitcher(card) and not (CardRules.is_batter(card) and not slot in CardRules.PIT_SLOTS)
	var where: String = "/".join(card["pos"]) if CardRules.is_batter(card) else card["role"]
	if CardRules.is_batter(card) and CardRules.is_pitcher(card):
		where = "DH/先發"
	if slot != "":
		where = CardRules.SLOT_NAMES[slot]
	var off: bool = slot in CardRules.FIELD_SLOTS and not slot in card["pos"]
	_text(Vector2(9 * k, 146 * k), where, 44 * k, 13 * k, Color("f87171") if off else Color(0.80, 0.86, 0.94), HORIZONTAL_ALIGNMENT_LEFT)
	var stats: Array = card["pit"] if pitcher else card["bat"]
	var names: Array = CardRules.Data.PIT_SHORT if pitcher else CardRules.Data.BAT_SHORT
	var rank := range(5)
	rank.sort_custom(func(a: int, b: int) -> bool: return stats[a] > stats[b])
	for i in 2:
		var g := CardRules.grade(stats[rank[i]])
		var gc: Color = CardRules.GRADE_COLORS[g]
		var chip := Rect2((56 + i * 29) * k, 134.5 * k, 27 * k, 15 * k)
		_box(chip, Color(gc, 0.20), 4 * k, Color(gc, 0.55), k)
		_text(Vector2(chip.position.x + k, 146 * k), names[rank[i]] + g, 25 * k, 12 * k, gc.lightened(0.3))
	_draw_cost(k, tint)
	_draw_rarity(k, rarity, tint)
	var y := 47.0
	if level > 0:
		_box(Rect2(5 * k, 38 * k, 29 * k, 15 * k), Color(DARK, 0.82), 4 * k, Color("fde047", 0.5), k)
		_text(Vector2(6 * k, 49.5 * k), "Lv%d" % level, 27 * k, 12 * k, Color("fde047"))
		y = 66.0
	if mood != 0:              # 調子：箭頭越陡越好（或越差）
		var at := Vector2(16, y) * k
		var tip := Vector2.from_angle(-PI * 0.25 * mood) * 7.0 * k
		var mc: Color = Roster.Growth.MOOD_COLORS[mood + 2]
		draw_circle(at, 9.5 * k, Color(DARK, 0.85), true, -1.0, true)
		draw_arc(at, 9.5 * k, 0, TAU, 32, Color(mc, 0.6), k, true)
		draw_line(at - tip, at + tip * 0.4, mc, 3 * k, true)
		draw_colored_polygon(PackedVector2Array([at + tip, at + tip.rotated(PI * 0.72) * 0.8, at + tip.rotated(-PI * 0.72) * 0.8]), mc)
	y = 38.0
	if in_team:                # 在陣容裡：綠色勾勾
		var at := Vector2(size.x - 15 * k, y * k)
		draw_circle(at, 9 * k, DARK, true, -1.0, true)
		draw_circle(at, 7.6 * k, Color("16a34a"), true, -1.0, true)
		draw_polyline(PackedVector2Array([at + Vector2(-3.6, 0.2) * k, at + Vector2(-1.0, 3.0) * k, at + Vector2(3.8, -2.8) * k]), Color.WHITE, 2 * k, true)
	if awake:
		_box(Rect2(size.x - 41 * k, 90 * k, 35 * k, 16 * k), Color("b45309"), 5 * k, Color("fde68a"), k)
		_text(Vector2(size.x - 40 * k, 102 * k), "覺醒", 33 * k, 12 * k, Color("fef3c7"))
		_box(Rect2(Vector2.ZERO, size).grow(-1.5 * k), Color.TRANSPARENT, 9 * k, Color("fde047"), 1.6 * k)
	if locked:
		_box(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.06, 0.70), 10 * k)
		_draw_lock(Vector2(size.x * 0.5, 62 * k), k)
		_text(Vector2(0, 92 * k), "未收藏", size.x, 15 * k, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 3 * k)
	_draw_state(k)


## 選中、滑鼠移過、翻開的閃光。
func _draw_state(k: float) -> void:
	var full := Rect2(Vector2.ZERO, size)
	if selected:
		_box(full.grow(3 * k), Color.TRANSPARENT, 13 * k, Color("fef08a", 0.35), 3 * k)
		_box(full, Color.TRANSPARENT, 10 * k, Color("fef08a"), 3 * k)
	elif is_hovered():
		_box(full, Color(1, 1, 1, 0.08), 10 * k)
	if _flash > 0.0 and not face_down and not card.is_empty():
		var c: Color = (CardRules.RARITY_COLORS[CardRules.rarity_of(card)] as Color).lightened(0.5)
		_box(full, Color(c, _flash * 0.8), 10 * k)
		_box(full.grow((1.0 - _flash) * 26 * k), Color.TRANSPARENT, 16 * k, Color(c, _flash), 4 * k)


## 空位：虛線框加上圓圈裡的加號。
func _draw_empty(k: float) -> void:
	var line := Color("fbbf24") if selected else Color(0.75, 0.86, 1.0, 0.45)
	_box(Rect2(Vector2.ZERO, size), Color(0.03, 0.06, 0.12, 0.72), 10 * k)
	var pts := Look.rounded(Rect2(Vector2.ZERO, size).grow(-3 * k), 8 * k)
	pts.append(pts[0])
	for i in pts.size() - 1:
		draw_dashed_line(pts[i], pts[i + 1], line, 1.6 * k, 6 * k, true, true)
	var at := Vector2(size.x * 0.5, size.y * 0.42)
	draw_circle(at, 17 * k, Color(line, 0.14), true, -1.0, true)
	draw_line(at - Vector2(8 * k, 0), at + Vector2(8 * k, 0), line, 2.6 * k, true)
	draw_line(at - Vector2(0, 8 * k), at + Vector2(0, 8 * k), line, 2.6 * k, true)
	_text(Vector2(4 * k, size.y * 0.42 + 42 * k), CardRules.SLOT_NAMES.get(slot, ""), size.x - 8 * k, 16 * k, Color(1, 1, 1, 0.85))


## 左上角的 cost：本壘板形狀的金屬牌。
func _draw_cost(k: float, tint: Color) -> void:
	var shape := [Vector2(4, 4), Vector2(34, 4), Vector2(34, 24), Vector2(19, 36), Vector2(4, 24)]
	for ring: Array in [[1.0, DARK, DARK], [0.90, tint.lightened(0.55), tint.darkened(0.25)], [0.76, Color(0.10, 0.13, 0.20), DARK]]:
		var pts := PackedVector2Array()
		var colors := PackedColorArray()
		for p: Vector2 in shape:
			pts.append((Vector2(19, 18) + (p - Vector2(19, 18)) * float(ring[0])) * k)
			colors.append((ring[1] as Color).lerp(ring[2], (p.y - 4.0) / 32.0))
		draw_polygon(pts, colors)
		pts.append(pts[0])
		colors.append(colors[0])
		draw_polyline_colors(pts, colors, k * 0.8, true)
	_text(Vector2(5 * k, 24 * k), str(CardRules.cost_of(card)), 28 * k, 18 * k, Color.WHITE)


## 右上角的等級：斜體字加描邊。
func _draw_rarity(k: float, rarity: String, tint: Color) -> void:
	var fs := maxi(1, int(17 * k))
	var font := get_theme_default_font()
	var w := font.get_string_size(rarity, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-0.22, 1), Vector2(size.x - 9 * k - w, 22 * k)))
	draw_string_outline(font, Vector2.ZERO, rarity, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(1, roundi(6 * k)), DARK)
	draw_string(font, Vector2(0, k), rarity, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tint.darkened(0.1))
	draw_string(font, Vector2.ZERO, rarity, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tint.lightened(0.62))
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_lock(at: Vector2, k: float) -> void:
	var c := Color(0.85, 0.90, 1.0, 0.85)
	draw_arc(at + Vector2(0, -6) * k, 6.5 * k, PI, TAU, 20, c, 3 * k, true)
	_box(Rect2(at + Vector2(-10, -5) * k, Vector2(20, 16) * k), c, 3 * k)
	draw_circle(at + Vector2(0, 2) * k, 2.2 * k, DARK, true, -1.0, true)
	draw_line(at + Vector2(0, 2) * k, at + Vector2(0, 6.5) * k, DARK, 1.8 * k)


func _on_photo(id: String) -> void:
	if not card.is_empty() and card["id"] == id:
		_refresh()
		if face_down or not is_inside_tree():
			return
		_photo.modulate.a = 0.0
		create_tween().tween_property(_photo, "modulate:a", 1.0, 0.25)
