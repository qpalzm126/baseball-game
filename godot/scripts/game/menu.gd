extends CanvasLayer
## 標題選單與暫停選單。選單只負責畫面和選項，實際設定由 main.gd 透過 signal 套用。

signal start_requested
signal resume_requested
signal restart_requested
signal main_menu_requested
signal team_requested
signal tutorial_requested
signal dojo_requested
signal career_requested
signal legend_requested
signal setting_changed(key: String, value: Variant)

const ACCENT := Color("f59e0b")
const DIFFICULTY_NAMES := ["輕鬆", "標準", "職業"]
const MODE_NAMES := ["比賽", "打擊練習", "投球練習", "全壘打大賽", "挑戰模式", "闖關模式", "球季模式"]
const STYLE_NAMES := ["抓時機", "輔助瞄準", "手動"]
const WindowSize := preload("res://scripts/game/window_size.gd")
const AID_NAMES := ["關", "時機圈", "進壘點", "都開"]
## 跟 main.gd 的 TEMPO_EXTRA 同順序。
const TEMPO_NAMES := ["標準", "慢", "很慢"]
## 跟 bat_view.gd 的 PRESETS 同順序。
const VIEW_NAMES := ["標準", "捕手後方", "拉近", "高處"]
const OptionPicker := preload("res://scripts/game/option_picker.gd")
const INNINGS := [3, 6, 9]
## 跟 main.gd 的 OPPONENTS 同順序。
const OPPONENT_NAMES := ["赤狐 均衡", "黑熊 強打", "綠隼 速度", "紫龍 王牌"]
const Hud := preload("res://scripts/game/hud.gd")
const UiFont := preload("res://scripts/game/ui_font.gd")
const Parks := preload("res://scripts/modes/parks.gd")
const Roster := preload("res://scripts/cards/roster.gd")

var settings := {"mode": 0, "innings": 3, "opponent": 0, "rival": 0, "park": 0, "difficulty": 1, "batter_side": 0, "pitcher_hand": 0, "aids": 1, "bat_style": 1, "background_sound": true, "window": WindowSize.DEFAULT, "tempo": 0, "view": 0, "path": true}

var _root: Control
var _title_page: Control
var _pause_page: Control
var _pause_info: Label
var _more_open := false          # 暫停選單的「更多設定」有沒有展開
var _over_page: Control
var _over_kicker: Label
var _records_label: Label
var _records_text := ""
var _beaten: Array = [false, false, false, false]
var _over_title: Label
var _over_sub: Label
var _over_detail: Label
var _over_text := ""             # show_game_over 的 sub 原文，換直橫式時重建用
var _over_table: Control
var _innings_rows: Array[Control] = []
var _help_panel: PanelContainer
var _value_buttons := {}
var _picker: OptionPicker
var _mouse_pick := false         # 這次按下是滑鼠／手指開清單，放開時按鈕自己的 pressed 不算
var _font: Font
var _start_button: Button
var _sound_buttons: Array[Button] = []
var _window_buttons: Array[Button] = []
var _team_button: Button
var _team: Roster
var _reward_pending := false
var _reward_gift := false
var _kicker: Label
var _sub: Label
var _help_text: Label
var _tutorial_button: Button
var _hint_rows: Array[Control] = []
var _portrait := false
var _touch := false

const HELP_BAT := "打擊模式\n\n外圈縮到內圈的瞬間就是揮棒的時機。\n打擊方式（主選單或暫停可換）：\n　抓時機　準星自動跟球，只要按對時間\n　輔助瞄準　自己瞄準，準星會往球靠\n　手動　完全自己來\n\n滑鼠移動　瞄準擊球點\n左鍵／空白鍵　揮棒\nQ　強力揮棒開關（飛得遠、但難碰到）\nF　專注：選球和打到球會集氣，滿了讓下一球變慢\nV　猜球（也可以直接點右邊的按鈕）：按鈕上是投手這一球投各類球的機率\n　　猜中更好打、打得更遠，越少見的球路獎勵越大；猜錯較難打\n　　被猜中之後投手會少投那一類。選了之後投手會等你一下再投\nWASD／方向鍵　在打擊區內移動（兩球之間）\nX　回到預設站位\nI K／J L／U O　打擊視角的高低／左右／近遠，Y 還原\nM　背景音效開關\nEsc　暫停\n\n1 / 2 / 3　切換難度\nB　換左右打　P　換左右投\nT　換打擊方式　H　換提示　Z　好球帶\nR　重置統計\n\n小技巧：太早出棒會拉打、太晚會推打；\n打到球的下緣會飛得高，打到上半部是滾地球。\n站近本壘板好打外角、內角容易被塞；\n站前面能在變化球還沒變完前打到，但反應時間變短。"
const HELP_BAT_TOUCH := "打擊模式\n\n外圈縮到內圈的瞬間就是揮棒的時機。\n打擊方式（主選單或暫停可換）：\n　抓時機　準星自動跟球，只要按對時間\n　輔助瞄準　自己瞄準，準星會往球靠\n　手動　完全自己來\n抓時機：點一下就揮棒\n其他兩種：按住拖曳瞄準，手指放開揮棒\n右上「暫停」　換難度、左右打、投手\n\n小技巧：太早出棒會拉打、太晚會推打；\n打到球的下緣會飛得高，打到上半部是滾地球。\n橫拿手機畫面更寬，比較好瞄準。"
const HELP_PITCH_TOUCH := "投球模式\n\n點左下的球種清單　選球種\n點畫面　瞄準進壘點並開始投球\n再點一下　在時機條的綠色區出手\n右上「暫停」　換設定\n\n出手越準，球越快、控球越精準；太早出手球偏高，太晚偏低。\n瞄得越靠好球帶邊緣越難控，瞄準圈會跟著變大。\n小技巧：速球之後接變速球、\n把變化球投到好球帶邊緣最容易騙到揮空。"
const Look := preload("res://scripts/game/ui_look.gd")
const ModeIcon := preload("res://scripts/game/mode_icon.gd")
const LOGO := preload("res://shaders/logo.gdshader")
const HELP_GAME := "比賽模式\n\n你是藍鯨隊（主隊），先到「我的球隊」用球員卡組隊：\n上半局換你投球，下半局換你打擊。\n野手會自己跑位，跑者會自己判斷跑壘，關鍵時刻交給你。\n\n打擊：滑鼠瞄準、左鍵／空白鍵揮棒\n　　　有跑者時按 G 盜壘\n　　　球打到外野、出現「衝三壘／衝本壘」時按 G 多搶一個壘\n　　　Q 強力揮棒　F 專注（集滿讓下一球變慢）　V 猜球\n　　　E 或右鍵擺出觸擊：準星上下對準球、左右決定點的方向\n投球：1–5 選球種、滑鼠瞄準、\n　　　點一下開始投球，時機條綠色區再點一下\n　　　有跑者時按 F 牽制，投手累了按 C 換投\n　　　好球帶紅色是打者愛打的位置，藍色是他打不好的\n　　　球種旁的 ▲ 和 ▼ 是配球效果：有速差、位置拉開對你有利\n　　　球種後面的「等 33%」：打者這一球等那一類球的機率\n　　　投到他等的球他打得好，投別的他容易被騙；常投的、剛騙到他的會升高\n　　　三振、好球會累積氣勢，集滿後按 V 投必殺球\n守備：野手身上出現提示圈時，外圈縮到內圈的瞬間點一下\n　　　（飛撲接球、驚險傳球、雙殺轉傳）\nM　背景音效開關\nEsc　暫停\n\n三出局換局，局數打完分數高的贏；\n平手就延長賽。\n守備動畫進行中連點兩下（或按 Tab）可以快轉。"
const HELP_GAME_TOUCH := "比賽模式\n\n你是藍鯨隊（主隊），先到「我的球隊」用球員卡組隊：\n上半局換你投球，下半局換你打擊。\n野手會自己跑位，跑者會自己判斷跑壘，關鍵時刻交給你。\n\n打擊：外圈縮到內圈的瞬間點一下揮棒\n　　　（「暫停」可換成自己拖曳瞄準、放開揮棒）\n　　　有跑者時點「盜壘」\n　　　球打到外野、出現「衝三壘／衝本壘」按鈕時點它多搶一個壘\n　　　「專注」集滿讓下一球變慢\n　　　「戰術」裡有強打（飛得遠但難碰到）、觸擊和猜球\n投球：左下選球種、點畫面瞄準並開始投球，\n　　　時機條跑到綠色區再點一下，\n　　　氣勢集滿時點右邊的「必殺」\n守備：野手身上出現提示圈時，外圈縮到內圈的瞬間點一下\n\n三出局換局，局數打完分數高的贏。"
const HELP_DERBY := "全壘打大賽\n\n投手會餵比較好打的球，\n每一次揮棒沒打成全壘打就是一個出局，\n10 個出局之前能拿幾分？\n不揮棒不算出局，挑好球再打！\n\n全壘打 1 分，連續三支以上每支再加 1 分\n黃金球（每五球一顆）轟出去算 3 分\n打中熱氣球 +2，打下飛碟 +4\n\n滑鼠　瞄準擊球點\n左鍵／空白鍵　揮棒\nWASD／方向鍵　移動站位\nM　背景音效開關\nEsc　暫停\n\n小技巧：稍微提早出棒拉打，\n打到球心略下的位置最容易飛出去。"
const HELP_DERBY_TOUCH := "全壘打大賽\n\n投手會餵比較好打的球，\n每一次揮棒沒打成全壘打就是一個出局，\n10 個出局之前能拿幾分？\n不揮棒不算出局，挑好球再打！\n\n全壘打 1 分，連續三支以上每支再加 1 分\n黃金球（每五球一顆）轟出去算 3 分\n打中熱氣球 +2，打下飛碟 +4\n\n外圈縮到內圈的瞬間點一下　揮棒\n「暫停」可換成自己拖曳瞄準"
const HELP_SEASON := "球季模式\n\n五隊爭冠，自己打 8 場三局的例行賽，前兩名進總冠軍賽（三戰兩勝）。\n後半季到對手的主場比賽，每隊還會補一位明星。\n奪冠送一張球員卡，球季 MVP 免費特訓一級，下一季對手更強。\n中途離開可以之後接著打，落後時離開算輸。\n\n"
const HELP_TOUR := "闖關模式\n\n六關短比賽、兩條命，球場和對手的花招每次都不一樣。\n每贏一關挑一個強化，會一直疊到這趟結束。\n贏了第三關和魔王各送一張球員卡，通關後開放更高難度。\n平手重打、不扣命。中途離開可以之後接著打。\n\n"
const HELP_CHALLENGE := "挑戰模式\n\n每一關是一個關鍵時刻，達成目標就過關，\n再完成兩個額外條件可以拿滿三顆星（可以分次拿）。\n星星累積到一定數量，就能挑一張新的球員卡。\n\n"
const HELP_PITCH := "投球模式\n\n1–5／滾輪　選球種\n滑鼠移動　瞄準進壘點\n左鍵／空白鍵　開始投球\n再按一次　在時機條的綠色區出手\nM　背景音效開關\nEsc　暫停\n\n出手越準，球越快、控球越精準；太早出手球偏高，太晚偏低。\n瞄得越靠好球帶邊緣越難控，瞄準圈會跟著變大。\n小技巧：AI 打者會用速球的軌跡和上一球的速度去等球，\n速球之後接變速球、把變化球投到好球帶邊緣最容易騙到揮空。"


func _ready() -> void:
	layer = 10
	_font = _make_font()
	var theme := Theme.new()
	theme.default_font = _font
	theme.default_font_size = 24
	_style_buttons(theme)

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = theme
	add_child(_root)
	_picker = OptionPicker.new()
	_root.add_child(_picker)

	_build_pages()


func _build_pages() -> void:
	_value_buttons.clear()
	_picker.close()
	_hint_rows.clear()
	_sound_buttons.clear()
	_window_buttons.clear()
	_innings_rows.clear()
	_title_page = _build_title_page()
	_root.add_child(_title_page)
	_pause_page = _build_pause_page()
	_root.add_child(_pause_page)
	_pause_page.visible = false
	_over_page = _build_over_page()
	_root.add_child(_over_page)
	_over_page.visible = false
	_root.move_child(_picker, -1)
	_refresh_values()


## 直式（手機）與橫式切換時重建選單頁面，保留目前顯示的那一頁。
func apply_layout(portrait: bool, touch: bool) -> void:
	if portrait == _portrait and touch == _touch:
		return
	_portrait = portrait
	_touch = touch
	var title_shown := _title_page.visible
	var pause_shown := _pause_page.visible
	var info := _pause_info.text
	var over_shown := _over_page.visible
	var over := [_over_title.text, _over_text, _over_table.get_meta("data", {}), _over_table.get_meta("result", 0), _over_kicker.text]
	for page: Control in [_title_page, _pause_page, _over_page]:
		_root.remove_child(page)
		page.queue_free()
	_build_pages()
	_title_page.visible = title_shown
	_pause_page.visible = pause_shown
	_pause_info.text = info
	_pause_info.visible = info != ""
	if over_shown:
		show_game_over(over[0], over[1], over[2], over[3], over[4])


static func _make_font() -> Font:
	return UiFont.make(700)


func _style_buttons(theme: Theme) -> void:
	for st: String in ["normal", "hover", "pressed", "disabled"]:
		theme.set_stylebox(st, "Button", _slim(Look.button(Look.NEUTRAL, st, 11.0, 20.0)))
	theme.set_stylebox("focus", "Button", _focus())
	theme.set_color("font_color", "Button", Color(0.95, 0.96, 0.98))
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_focus_color", "Button", Color.WHITE)


## 主選單一列要放得下，上下留白比其他頁面少。
static func _slim(sb: StyleBox) -> StyleBox:
	sb.content_margin_top = 4
	sb.content_margin_bottom = 6
	return sb


## 鍵盤選到的按鈕：外面一圈亮框。
static func _focus() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color("fde68a")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(13)
	sb.set_expand_margin_all(2)
	return sb


func _panel_style(alpha := 0.78) -> StyleBox:
	var sb := Look.panel(Color(0.055, 0.09, 0.16, alpha), 18.0, 40.0)
	sb.content_margin_top = 32
	sb.content_margin_bottom = 32
	return sb


func _button(text: String, cb: Callable, big := false) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(380, 62 if big else 52)
	if big:
		b.add_theme_font_size_override("font_size", 30)
		Look.dress(b, ACCENT, Look.INK, 22.0)
		b.add_theme_color_override("font_focus_color", Look.INK)
	b.pressed.connect(cb)
	return b


func _window_button() -> Button:
	var b := _button("", func() -> void: pass)
	_pickable(b, "window")
	_window_buttons.append(b)
	return b


## 按下展開選項清單，拖到選項放開就套用；鍵盤按下則換下一個。
func _pickable(b: Button, key: String) -> void:
	b.gui_input.connect(func(e: InputEvent) -> void:
		if not e is InputEventMouse:
			return
		# 畫面有縮放時 global_position 是視窗的像素，不是選單的座標，所以從按鈕自己的座標換算
		var at: Vector2 = b.get_global_transform() * (e as InputEventMouse).position
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				var opts := _options(key)
				if opts.is_empty():
					return
				_mouse_pick = true
				_picker.open(b, opts.map(func(o: Array) -> String: return o[1]), _index(key, opts), func(i: int) -> void: _apply(key, opts[i][0]), at)
			else:
				if _picker.is_open():
					_picker.release(at)
				(func() -> void: _mouse_pick = false).call_deferred()
		elif e is InputEventMouseMotion and _picker.is_open():
			_picker.drag(at))
	b.pressed.connect(func() -> void:
		if not _mouse_pick:
			_cycle(key, 1))


func _sound_button() -> Button:
	var b := _button("", _cycle.bind("background_sound", 1))
	_sound_buttons.append(b)
	return b


## 一列可切換的設定：名稱　◀ 值 ▶，值本身按下會展開清單。
func _selector(label: String, key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(380, 46)
	var name_label := Label.new()
	name_label.text = label
	name_label.custom_minimum_size = Vector2(150, 0)
	name_label.add_theme_color_override("font_color", Color(0.75, 0.8, 0.88))
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_label)
	var prev := Button.new()
	prev.text = "◀"
	prev.custom_minimum_size = Vector2(52, 46)
	prev.pressed.connect(_cycle.bind(key, -1))
	row.add_child(prev)
	var value := Button.new()
	value.custom_minimum_size = Vector2(124, 46)
	for st: String in ["normal", "hover", "pressed", "disabled"]:
		value.add_theme_stylebox_override(st, _slim(Look.button(Look.NEUTRAL, st, 11.0, 8.0)))
	_pickable(value, key)
	row.add_child(value)
	if not _value_buttons.has(key):
		_value_buttons[key] = []
	_value_buttons[key].append(value)
	var next := Button.new()
	next.text = "▶"
	next.custom_minimum_size = Vector2(52, 46)
	next.pressed.connect(_cycle.bind(key, 1))
	row.add_child(next)
	return row


## 難度、打擊方式、提示、左右打與左右投。wide：橫式主選單高度有限，兩個一列。
func _add_batting_rows(col: VBoxContainer, wide: bool, title: bool) -> Dictionary:
	var rows := {}
	for item: Array in [["難度", "difficulty"], ["打擊方式", "bat_style"], ["投球節奏", "tempo"], ["打擊視角", "view"], ["球路軌跡", "path"], ["打擊提示", "aids"], ["打者", "batter_side"], ["投手", "pitcher_hand"]]:
		if _portrait and title and item[1] in ["tempo", "view", "path", "aids", "batter_side", "pitcher_hand"]:
			continue    # 直式主選單放不下，這幾項在暫停選單裡
		rows[item[1]] = _selector(item[0], item[1])
		if item[1] in ["bat_style", "aids", "tempo", "view"]:
			_hint_rows.append(rows[item[1]])
	if not wide:
		for key: String in rows:
			col.add_child(rows[key])
		return rows
	for pair: Array in [["difficulty"], ["bat_style", "aids"], ["batter_side", "pitcher_hand"], ["tempo", "view"], ["path"]]:
		var line: Array = pair.map(func(key: String) -> Control: return rows[key])
		if pair == ["difficulty"]:
			line.append(_rival_row)
		_pair(col, line)
	return rows


func _pair(col: VBoxContainer, rows: Array) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 32)
	for r: Control in rows:
		line.add_child(r)
	col.add_child(line)


func _build_title_page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	# 左側漸層壓暗，讓文字在球場背景上清楚
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.02, 0.04, 0.08, 0.85))
	grad.set_color(1, Color(0.02, 0.04, 0.08, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_to = Vector2(1, 0)
	gt.width = 256
	gt.height = 4
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	if _portrait:
		# 直式：整個畫面壓暗，選單置中
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		shade.modulate.a = 0.85
		grad.set_color(1, Color(0.02, 0.04, 0.08, 0.55))
	else:
		shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
		shade.custom_minimum_size = Vector2(900, 0)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(shade)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	if _portrait:
		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		page.add_child(center)
		center.add_child(col)
	else:
		col.position = Vector2(90, 44)
		page.add_child(col)

	var kicker := Label.new()
	_kicker = kicker
	kicker.text = "BASEBALL  ·  打擊練習"
	kicker.add_theme_font_size_override("font_size", 22)
	kicker.add_theme_color_override("font_color", ACCENT)
	col.add_child(kicker)
	var title := Label.new()
	title.text = "全壘打大挑戰"
	title.add_theme_font_size_override("font_size", 62 if _portrait else 76)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	title.add_theme_constant_override("shadow_offset_y", 5)
	var logo := ShaderMaterial.new()
	logo.shader = LOGO
	logo.set_shader_parameter("height", 88.0 if _portrait else 108.0)
	title.material = logo
	col.add_child(title)
	var sub := Label.new()
	_sub = sub
	sub.text = "真實物理的打擊手感：抓準時機，把球轟出全壘打牆！"
	sub.add_theme_font_size_override("font_size", 20)
	if _portrait:
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.custom_minimum_size = Vector2(400, 0)
	sub.add_theme_color_override("font_color", Color(0.82, 0.86, 0.92))
	col.add_child(sub)
	_records_label = Label.new()
	_records_label.add_theme_font_size_override("font_size", 17)
	_records_label.add_theme_color_override("font_color", ACCENT.lightened(0.3))
	_records_label.text = _records_text
	if _portrait:
		_records_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_records_label.custom_minimum_size = Vector2(400, 0)
	col.add_child(_records_label)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	col.add_child(gap)

	var start := _button("▶  開始比賽", func() -> void: start_requested.emit(), true)
	start.name = "Start"
	_start_button = start
	_team_button = _button("", func() -> void: team_requested.emit())
	_team_button.name = "Team"
	_innings_rows.append(_team_button)
	if _portrait:
		col.add_child(start)
		col.add_child(_team_button)
	else:
		# 橫式高度有限，兩顆並排
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 12)
		start.custom_minimum_size.x = 260
		_team_button.custom_minimum_size.x = 300
		top.add_child(start)
		top.add_child(_team_button)
		col.add_child(top)
	set_team(_team)
	_build_featured(page, col)
	var bottom_col := col
	var box := PanelContainer.new()        # 設定放在一塊面板上，後面有人物也看得清楚
	var glass := Look.glass(14.0, 14.0)
	glass.content_margin_top = 6
	glass.content_margin_bottom = 6
	box.add_theme_stylebox_override("panel", glass)
	# 平常只看到一行摘要，點開才是全部的設定
	_setup_button = _button("", func() -> void:
		_setup_open = not _setup_open
		_refresh_values())
	_setup_button.name = "Setup"
	if not _portrait:
		_setup_button.custom_minimum_size.x = 572
		_setup_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(_setup_button)
	_setup_box = box
	col.add_child(box)
	col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	box.add_child(col)
	var mode_row := _selector("模式", "mode")
	var innings_row := _selector("局數", "innings")
	var opp_row := _selector("對手", "opponent")
	var park_row := _selector("球場", "park")
	_innings_rows.append_array([innings_row, opp_row, park_row])
	_rival_row = _selector("強敵", "rival")
	if _portrait:
		for row: Control in [mode_row, innings_row, opp_row, park_row, _rival_row]:
			col.add_child(row)
	else:                                  # 橫式高度有限，兩個一列；強敵跟難度排在一起
		_pair(col, [mode_row, innings_row])
		_pair(col, [opp_row, park_row])
	_add_batting_rows(col, not _portrait, true)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	bottom.add_child(_button("操作說明", func() -> void: _help_panel.visible = not _help_panel.visible))
	bottom.add_child(_sound_button())
	if WindowSize.adjustable():
		bottom.add_child(_window_button())
	if not OS.has_feature("web"):
		bottom.add_child(_button("離開遊戲", func() -> void: get_tree().quit()))
	for b: Button in bottom.get_children():
		b.custom_minimum_size.x = 140 if _portrait else 200
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_col.add_child(bottom)

	_help_panel = PanelContainer.new()
	_help_panel.add_theme_stylebox_override("panel", _panel_style(0.85))
	if _portrait:
		# 直式：說明蓋在選單上，點一下關掉
		_help_panel.set_anchors_preset(Control.PRESET_CENTER)
		_help_panel.anchor_left = 0.0
		_help_panel.anchor_right = 1.0
		_help_panel.offset_left = 16
		_help_panel.offset_right = -16
		_help_panel.offset_top = -300
		_help_panel.offset_bottom = 300
		_help_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		_help_panel.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed:
				_help_panel.visible = false)
	else:
		_help_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		_help_panel.anchor_left = 1.0
		_help_panel.anchor_right = 1.0
		_help_panel.anchor_top = 0.5
		_help_panel.anchor_bottom = 0.5
		_help_panel.offset_left = -620
		_help_panel.offset_right = -80
		_help_panel.offset_top = -240
		_help_panel.offset_bottom = 240
		_help_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var help := Label.new()
	help.add_theme_font_size_override("font_size", 19 if _portrait else 20)
	if _portrait:
		help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help_text = help
	var help_col := VBoxContainer.new()
	help_col.add_theme_constant_override("separation", 14)
	_tutorial_button = _button("打擊教學（約一分鐘）", func() -> void: tutorial_requested.emit())
	help_col.add_child(_tutorial_button)    # 放最上面：橫式的說明很長，下面會超出畫面
	help_col.add_child(help)
	_help_panel.add_child(help_col)
	_help_panel.visible = false
	page.add_child(_help_panel)
	_refresh_values()
	return page


const FEATURED := [
	[6, "球季模式", "八場例行賽、前兩名爭總冠軍", Color("1d4ed8")],
	[5, "闖關模式", "六關、兩條命，每關挑一個強化", Color("7c3aed")],
	[4, "挑戰模式", "一分鐘一關的關鍵時刻", Color("b91c1c")],
	[3, "全壘打大賽", "打中熱氣球和飛碟加分", Color("b45309")],
	[-2, "修煉場", "劈柴、打坐、夾蒼蠅，練強你的球員", Color("a16207")],
	[-3, "草根傳奇", "創造球員，從無名小卒練成自己的卡", Color("be185d")],
	[-1, "任務與成就", "", Color("0f766e")],
]
var _career_button: Button
var _rival_row: Control
var _setup_button: Button
var _setup_box: Control
var _setup_open := false
var _rival_max := 0              # 解鎖到第幾級強敵；0 = 還沒解鎖，選項不顯示
var _career_info := [0, 0]


## 任務按鈕上的球探幣和可以領的獎勵數。
func set_career(coins: int, ready: int) -> void:
	_career_info = [coins, ready]
	set_team(_team)          # 球隊按鈕的提示數字也看球探幣
	if _career_button == null:
		return
	if _portrait:
		_career_button.text = "任務" + (" ●%d" % ready if ready > 0 else "")
	else:
		_career_button.text = "任務與成就\n球探幣 %d%s" % [coins, "　● %d 個獎勵可以領" % ready if ready > 0 else ""]


## 直接進入特色模式的捷徑：橫式排在右側，直式排成兩列。
func _build_featured(page: Control, col: VBoxContainer) -> void:
	var box := GridContainer.new()
	var gap := 8 if _portrait else 12
	box.columns = ceili(FEATURED.size() / 2.0) if _portrait else 1
	box.add_theme_constant_override("h_separation", gap)
	box.add_theme_constant_override("v_separation", gap)
	var tall := minf(88.0, (650.0 + gap) / FEATURED.size() - gap)    # 橫式高度 720，全部要放得下
	if _portrait:
		col.add_child(box)
	else:
		box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		box.grow_vertical = Control.GROW_DIRECTION_BOTH
		box.offset_left = -470
		box.offset_right = -70
		page.add_child(box)
	for f: Array in FEATURED:
		var b := Button.new()
		b.text = str(f[1]).trim_suffix("模式").trim_prefix("全壘打") if _portrait else "%s\n%s" % [f[1], f[2]]
		b.name = "Mode%d" % int(f[0])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 56) if _portrait else Vector2(400, tall)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 20)
		Look.dress(b, f[3], Color.WHITE, 38.0 if _portrait else 68.0)
		if _portrait:
			for st: String in ["normal", "hover", "pressed"]:
				b.get_theme_stylebox(st).content_margin_right = 6
		var icon := ModeIcon.new(f[0], 24.0 if _portrait else 36.0)
		b.add_child(icon)
		b.resized.connect(func() -> void: icon.position = Vector2(10 if _portrait else 17, (b.size.y - 3.0 - icon.size.y) * 0.5))
		if int(f[0]) == -2:
			b.name = "Dojo"
			b.pressed.connect(func() -> void: dojo_requested.emit())
			box.add_child(b)
			continue
		if int(f[0]) == -3:
			b.name = "Legend"
			b.pressed.connect(func() -> void: legend_requested.emit())
			box.add_child(b)
			continue
		if int(f[0]) < 0:
			b.name = "Career"
			_career_button = b
			b.pressed.connect(func() -> void: career_requested.emit())
			box.add_child(b)
			set_career(_career_info[0], _career_info[1])
			continue
		b.pressed.connect(func() -> void:
			settings["mode"] = f[0]
			_refresh_values()
			setting_changed.emit("mode", f[0])
			start_requested.emit())
		box.add_child(b)


func _build_pause_page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	var title := Label.new()
	title.text = "暫停"
	title.add_theme_font_size_override("font_size", 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	_pause_info = Label.new()      # 暫停時場上的字都收起來，比分寫在這裡
	_pause_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_info.add_theme_color_override("font_color", Color(0.75, 0.8, 0.88))
	col.add_child(_pause_info)
	var resume := _button("▶  繼續", func() -> void: resume_requested.emit(), true)
	resume.name = "Resume"
	col.add_child(resume)
	# 手機沒有鍵盤快捷鍵，常用設定也放在暫停選單
	var rows := _add_batting_rows(col, false, false)
	# 比賽中很少改的收在「更多設定」裡
	var more := _button("", func() -> void: pass)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	for key: String in ["path", "aids", "batter_side", "pitcher_hand"]:
		var row: Control = rows[key]
		col.remove_child(row)
		box.add_child(row)
	col.add_child(more)
	col.add_child(box)
	var fold := func() -> void:
		box.visible = _more_open
		more.text = "更多設定　%s" % ("▲" if _more_open else "▼")
	more.pressed.connect(func() -> void:
		_more_open = not _more_open
		fold.call())
	fold.call()
	col.add_child(_sound_button())
	if WindowSize.adjustable():
		col.add_child(_window_button())
	var restart := _button("重新開始（清除統計）", func() -> void: restart_requested.emit())
	restart.name = "Restart"
	col.add_child(restart)
	col.add_child(_button("回到主選單", func() -> void: main_menu_requested.emit()))
	return page


## 比賽結束畫面：結果、比分與逐局比分表。result：1 贏、-1 輸、0 和局。
func _build_over_page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style(0.88))
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	var kicker := Label.new()
	_over_kicker = kicker
	kicker.text = "比賽結束"
	kicker.add_theme_color_override("font_color", ACCENT)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(kicker)
	_over_title = Label.new()
	_over_title.add_theme_font_size_override("font_size", 56 if _portrait else 72)
	_over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_over_title)
	_over_sub = Label.new()
	_over_sub.add_theme_font_size_override("font_size", 32)
	_over_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_over_sub)
	_over_detail = Label.new()
	_over_detail.add_theme_font_size_override("font_size", 20)
	_over_detail.add_theme_color_override("font_color", Color(0.75, 0.8, 0.88))
	_over_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var table_box := CenterContainer.new()
	_over_table = table_box
	col.add_child(table_box)
	col.add_child(_over_detail)
	var again := _button("▶  再來一場", func() -> void: restart_requested.emit(), true)
	again.name = "Again"
	col.add_child(again)
	col.add_child(_button("回到主選單", func() -> void: main_menu_requested.emit()))
	return page


## 有新卡可以挑時，主按鈕改成去挑卡；挑完再改回「再來一場」。
## gift：卡片都收藏完了，挑的是禮物。
func set_reward_pending(pending: bool, gift := false) -> void:
	_reward_pending = pending
	_reward_gift = gift
	(_over_page.find_child("Again", true, false) as Button).text = ("▶  挑一份禮物" if gift else "▶  挑一張新球員卡") if pending else "▶  再來一場"


## 組隊畫面蓋在上面時整個藏起來，鍵盤才不會按到後面的按鈕；回來時焦點放回主要按鈕。
func set_covered(covered: bool) -> void:
	visible = not covered
	if not covered:
		(_over_page.find_child("Again", true, false) if _over_page.visible else _title_page.find_child("Start", true, false)).grab_focus.call_deferred()


func show_game_over(title: String, sub: String, data: Dictionary, result: int, kicker := "比賽結束") -> void:
	set_reward_pending(_reward_pending, _reward_gift)
	_over_kicker.text = kicker
	_over_title.text = title
	_over_title.add_theme_color_override("font_color", Color("fbbf24") if result > 0 else (Color("93c5fd") if result < 0 else Color.WHITE))
	_over_text = sub
	_over_sub.text = sub.get_slice("\n", 0)          # 第一行是比分，其他的寫小一點放在表格下面
	_over_detail.text = sub.substr(_over_sub.text.length() + 1)
	_over_detail.visible = _over_detail.text != ""
	for c in _over_table.get_children():
		c.queue_free()
	_over_table.set_meta("data", data)
	_over_table.set_meta("result", result)
	if not data.is_empty():
		_over_table.add_child(Hud.line_score_grid(data, 16 if _portrait else 20))
	_title_page.visible = false
	_pause_page.visible = false
	_over_page.visible = true
	visible = true
	_over_page.modulate.a = 0.0
	create_tween().set_ignore_time_scale().tween_property(_over_page, "modulate:a", 1.0, 0.5)
	(_over_page.find_child("Again", true, false) as Button).grab_focus.call_deferred()


## 一項設定可以選的值：[[值, 顯示文字], ...]。現在不能改的設定回傳空陣列。
func _options(key: String) -> Array:
	var carded := int(settings["mode"]) in [0, 4, 5, 6]     # 練習模式沒有球員卡，左右只有兩種
	match key:
		"difficulty":
			return _numbered(DIFFICULTY_NAMES)
		"mode":
			return _numbered(MODE_NAMES)
		"innings":
			return INNINGS.map(func(n: int) -> Array: return [n, "%d 局" % n])
		"opponent":
			return range(OPPONENT_NAMES.size()).map(func(i: int) -> Array: return [i, OPPONENT_NAMES[i] + ("　已擊敗" if _beaten[i] else "")])
		"rival":
			return range(_rival_max + 1).map(func(i: int) -> Array: return [i, "普通" if i == 0 else "Lv %d" % i])
		"park":
			return range(Parks.LIST.size() + 1).map(func(i: int) -> Array: return [i, Parks.LIST[i]["name"] if i < Parks.LIST.size() else "隨機"])
		"batter_side":
			return [[-1, "左打"], [0, "依球員"], [1, "右打"]] if carded else [[-1, "左打"], [1, "右打"]]
		"pitcher_hand":
			return [[-1, "左投"], [0, "依球員"], [1, "右投"]] if carded else [[-1, "左投"], [1, "右投"]]
		"bat_style":
			return _numbered(STYLE_NAMES)
		"aids":
			return _numbered(AID_NAMES) if int(settings["difficulty"]) < 2 else []
		"tempo":
			return _numbered(TEMPO_NAMES)
		"view":
			return _numbered(VIEW_NAMES)
		"path":
			return [[false, "關"], [true, "開"]]
		"background_sound":
			return [[false, "關"], [true, "開"]]
		"window":
			return _numbered(WindowSize.NAMES)
	return []


static func _numbered(names: Array) -> Array:
	return range(names.size()).map(func(i: int) -> Array: return [i, names[i]])


## 目前的值是第幾個選項；不在選項裡（練習模式留著「依球員」）算最後一個。
func _index(key: String, opts: Array) -> int:
	for i in opts.size():
		if opts[i][0] == settings[key]:
			return i
	return opts.size() - 1


func _cycle(key: String, dir: int) -> void:
	var opts := _options(key)
	if not opts.is_empty():
		_apply(key, opts[wrapi(_index(key, opts) + dir, 0, opts.size())][0])


func _apply(key: String, value: Variant) -> void:
	settings[key] = value
	_refresh_values()
	setting_changed.emit(key, value)


func _set_value(key: String, text: String) -> void:
	for b: Button in _value_buttons.get(key, []):
		b.text = text


func _refresh_values() -> void:
	if _value_buttons.is_empty():
		return
	var m := int(settings["mode"])
	var pitching := m == 2
	for key: String in _value_buttons:
		var opts := _options(key)
		_set_value(key, "職業不提供" if opts.is_empty() else opts[_index(key, opts)][1])
	var o := int(settings["opponent"])
	var p := int(settings["park"])
	_rival_row.visible = m == 0 and _rival_max > 0
	_start_button.text = ["▶  開始比賽", "▶  開始打擊", "▶  開始投球", "▶  開始大賽", "▶  選擇關卡", "▶  開始闖關", "▶  進入球季"][m]
	_kicker.text = ["BASEBALL  ·  一場比賽", "BASEBALL  ·  打擊練習", "BASEBALL  ·  投球對決", "BASEBALL  ·  全壘打大賽", "BASEBALL  ·  挑戰模式", "BASEBALL  ·  闖關模式", "BASEBALL  ·  球季模式"][m]
	_sub.text = [
		"用球員卡組你的藍鯨隊：上半局投球、下半局打擊！",
		"從慢球開始練：打得好球速就加快，揮空會告訴你怎麼改！",
		"換你站上投手丘：配好球種、投準位置，三振 AI 打者！",
		"10 個出局之前，能把幾顆球轟出全壘打牆？",
		"一分鐘一關：再見打點、滿壘危機、三振秀，收集星星換球員卡！",
		"連闖六關、兩條命，每過一關挑一個強化，最後挑戰全明星魔王隊！",
		"五隊爭冠：八場例行賽，前兩名打總冠軍賽，選手成績整季累積。",
	][m]
	if _touch:
		_help_text.text = [HELP_GAME_TOUCH, HELP_BAT_TOUCH, HELP_PITCH_TOUCH, HELP_DERBY_TOUCH, HELP_CHALLENGE + HELP_GAME_TOUCH.get_slice("\n\n", 2), HELP_TOUR + HELP_GAME_TOUCH.get_slice("\n\n", 2), HELP_SEASON + HELP_GAME_TOUCH.get_slice("\n\n", 2)][m]
	else:
		_help_text.text = [HELP_GAME, HELP_BAT, HELP_PITCH, HELP_DERBY, HELP_CHALLENGE + HELP_GAME.get_slice("\n\n", 2), HELP_TOUR + HELP_GAME.get_slice("\n\n", 2), HELP_SEASON + HELP_GAME.get_slice("\n\n", 2)][m]
	_tutorial_button.visible = not pitching
	_setup_box.visible = _setup_open
	var brief: Array[String] = [MODE_NAMES[m]]
	if m == 0:
		brief = ["%d 局" % int(settings["innings"]), OPPONENT_NAMES[o].get_slice(" ", 0), Parks.LIST[p]["name"] if p < Parks.LIST.size() else "隨機球場"]
	brief.append(DIFFICULTY_NAMES[int(settings["difficulty"])])
	_setup_button.text = "模式與設定　%s　%s" % ["・".join(brief), "▲" if _setup_open else "▼"]
	for b in _sound_buttons:
		b.text = "背景音效：%s" % ("開" if bool(settings["background_sound"]) else "關")
	for b in _window_buttons:
		b.text = "視窗：%s" % WindowSize.NAMES[int(settings["window"])]
	for row in _hint_rows:
		row.visible = not pitching   # 打擊方式和提示只用在打擊
	for row in _innings_rows:
		row.visible = m == 0 or (m >= 4 and row == _team_button)


## 解鎖到第幾級強敵。
func set_rival_max(level: int) -> void:
	_rival_max = level
	if not _value_buttons.is_empty():
		_refresh_values()


## beaten：依 OPPONENT_NAMES 順序，擊敗過的對手在選單上打勾。
func set_beaten(beaten: Array) -> void:
	_beaten = beaten
	if not _value_buttons.is_empty():
		_refresh_values()


## 主選單的球隊按鈕：顯示 cost，不能出賽時提醒。
func set_team(roster: Roster) -> void:
	_team = roster
	if _team == null or _team_button == null:
		return
	var problem := _team.problem()
	var tips := _team.tips(_career_info[0]).size()
	_team_button.text = "我的球隊　cost %d / %d" % [_team.cost(), Roster.Rules.COST_CAP] + ("　●%d" % tips if tips > 0 else "") if problem == "" else "我的球隊　⚠ " + problem


func set_records(text: String) -> void:
	_records_text = text
	if _records_label:
		_records_label.text = text
		_records_label.visible = text != ""


func sync(new_settings: Dictionary) -> void:
	settings.merge(new_settings, true)
	_refresh_values()


func show_title() -> void:
	_title_page.visible = true
	_pause_page.visible = false
	_over_page.visible = false
	_help_panel.visible = false
	visible = true
	_title_page.modulate.a = 0.0
	create_tween().set_ignore_time_scale().tween_property(_title_page, "modulate:a", 1.0, 0.4)
	(_title_page.find_child("Start", true, false) as Button).grab_focus.call_deferred()


## info：局數和比分，練習模式是空字串。
func show_pause(info := "") -> void:
	_pause_info.text = info
	_pause_info.visible = info != ""
	_title_page.visible = false
	_pause_page.visible = true
	_over_page.visible = false
	var restart := _pause_page.find_child("Restart", true, false) as Button
	if restart:
		restart.text = "重新開始這場比賽" if int(settings["mode"]) == 0 else "重新開始（清除統計）"
	visible = true
	(_pause_page.find_child("Resume", true, false) as Button).grab_focus.call_deferred()


## 暫停選單的重新開始按鈕換成別的說明，空字串 = 不改。
func set_restart_text(text: String) -> void:
	if text != "":
		(_pause_page.find_child("Restart", true, false) as Button).text = text


func hide_menu() -> void:
	_picker.close()
	visible = false
