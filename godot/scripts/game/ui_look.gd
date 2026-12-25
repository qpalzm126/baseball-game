extends StyleBox
## 頁面共用的外觀：有漸層、亮邊和厚度的按鈕與面板，以及球場燈光的背景。
## 直接用多邊形畫，不靠圖片，任何解析度都清楚。

const Look := preload("res://scripts/game/ui_look.gd")
const BACK := preload("res://shaders/page_back.gdshader")
const NEUTRAL := Color(0.17, 0.225, 0.325)
const ACCENT := Color("f59e0b")
const INK := Color(0.16, 0.09, 0.01)

static var _back: ShaderMaterial

var top := Color.WHITE
var bottom := Color.WHITE
var radius := 10.0
var lip := 0.0                      # 下緣的厚度，按鈕才有
var _edge := StyleBoxFlat.new()     # 亮邊
var _base := StyleBoxFlat.new()     # 厚度和陰影


static func _make(p_top: Color, p_bottom: Color, border: Color, p_radius: float, margin: float, p_lip := 0.0, width := 1) -> StyleBox:
	var s := Look.new()
	s.top = p_top
	s.bottom = p_bottom
	s.radius = p_radius
	s.lip = p_lip
	s._edge.draw_center = false
	s._edge.border_color = border
	s._edge.set_border_width_all(width)
	s._edge.set_corner_radius_all(int(p_radius))
	s._base.bg_color = p_bottom.darkened(0.45)
	s._base.set_corner_radius_all(int(p_radius))
	s._base.shadow_color = Color(0, 0, 0, 0.28)
	s._base.shadow_size = 4
	s._base.shadow_offset = Vector2(0, 2)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = 8
	s.content_margin_bottom = 8 + p_lip
	return s


## 按鈕：state 是 normal、hover、pressed、disabled。
static func button(color: Color, state := "normal", p_radius := 11.0, margin := 14.0) -> StyleBox:
	var c := color
	match state:
		"hover":
			c = color.lightened(0.12)
		"pressed":
			c = color.darkened(0.18)
		"disabled":
			c = Color(color.darkened(0.25), color.a * 0.45)
	var flat := state == "disabled"
	return _make(c.lightened(0.10 if flat else 0.16), c.darkened(0.10 if flat else 0.16), Color(1, 1, 1, 0.07 if flat else 0.24), p_radius, margin, 0.0 if flat else 3.0)


## 面板：半透明，上亮下暗，一圈細亮邊。
static func panel(color: Color, p_radius := 12.0, margin := 18.0, border := Color.TRANSPARENT) -> StyleBox:
	var own := border.a > 0.0
	return _make(Color(color.lightened(0.15), minf(1.0, color.a * 1.7)), Color(color, color.a * 0.75), border if own else Color(0.75, 0.86, 1.0, 0.13), p_radius, margin, 0.0, 2 if own else 1)


## 比賽畫面上的深色玻璃底，後面是球場也看得清楚字。
static func glass(p_radius := 12.0, margin := 14.0) -> StyleBox:
	return _make(Color(0.10, 0.15, 0.25, 0.84), Color(0.025, 0.045, 0.09, 0.80), Color(0.75, 0.86, 1.0, 0.20), p_radius, margin)


## 量表：深色溝槽加上有光澤的填色。
static func bar(to: RID, rect: Rect2, value: float, color: Color) -> void:
	var r := rect.size.y * 0.5
	gradient(to, rect.grow(1.5), r + 1.5, Color(0, 0, 0, 0.75), Color(0.30, 0.38, 0.52, 0.75))
	gradient(to, rect, r, Color(0.02, 0.03, 0.06, 0.95), Color(0.07, 0.10, 0.16, 0.95))
	if value > 0.0:
		var full := Rect2(rect.position, Vector2(maxf(rect.size.y, rect.size.x * minf(value, 1.0)), rect.size.y))
		gradient(to, full, r, color.lightened(0.35), color.darkened(0.22))


## 上下漸層的圓角矩形。
static func gradient(to: RID, rect: Rect2, r: float, from: Color, until: Color) -> void:
	if rect.size.x < 1.0 or rect.size.y < 1.0:      # 版面還沒排好
		return
	var pts := rounded(rect, r)
	var colors := PackedColorArray()
	for p in pts:
		colors.append(from.lerp(until, (p.y - rect.position.y) / rect.size.y))
	RenderingServer.canvas_item_add_polygon(to, pts, colors)


## 把一顆按鈕換成這個顏色。
static func dress(b: Button, color: Color, ink := Color.WHITE, margin := 14.0) -> void:
	for st: String in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, button(color, st, 11.0, margin))
	for c: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, ink)


static func theme(font: Font) -> Theme:
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 20
	for st: String in ["normal", "hover", "pressed", "disabled"]:
		t.set_stylebox(st, "Button", button(NEUTRAL, st))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for part: Array in [["scroll", 0.05], ["grabber", 0.22], ["grabber_highlight", 0.35], ["grabber_pressed", 0.45]]:      # 細的捲軸
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.8, 0.88, 1.0, part[1])
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 3
		sb.content_margin_right = 3
		t.set_stylebox(part[0], "VScrollBar", sb)
	return t


## 滿版背景。alpha 小於 1 時看得到後面。
static func backdrop(alpha := 1.0) -> ColorRect:
	if _back == null:
		_back = ShaderMaterial.new()
		_back.shader = BACK
	var bg := ColorRect.new()
	bg.color = Color(1, 1, 1, alpha)
	bg.material = _back
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	return bg


## 剛打開頁面時，內容淡入並往上滑一點。
static func enter(content: Control) -> void:
	content.modulate.a = 0.0
	content.position.y += 18.0
	var t := content.create_tween().set_parallel()
	t.tween_property(content, "modulate:a", 1.0, 0.18)
	t.tween_property(content, "position:y", -18.0, 0.24).as_relative().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## 圓角矩形的頂點。
static func rounded(rect: Rect2, r: float) -> PackedVector2Array:
	r = minf(r, minf(rect.size.x, rect.size.y) * 0.48)      # 剛好一半時相鄰的角會重疊，多邊形畫不出來
	var pts := PackedVector2Array()
	var corners := [rect.position + Vector2(r, r), Vector2(rect.end.x - r, rect.position.y + r), rect.end - Vector2(r, r), Vector2(rect.position.x + r, rect.end.y - r)]
	for i in 4:
		for j in 7:
			pts.append(corners[i] + Vector2.from_angle(PI + PI * 0.5 * i + PI * 0.5 * j / 6.0) * r)
	return pts


func _draw(to: RID, rect: Rect2) -> void:
	if rect.size.x < 2.0 or rect.size.y < 2.0:
		return
	var face := rect
	if lip > 0.0:
		_base.draw(to, rect)
		face.size.y -= lip
	gradient(to, face.grow(-0.5), radius, top, bottom)
	_edge.draw(to, face)
