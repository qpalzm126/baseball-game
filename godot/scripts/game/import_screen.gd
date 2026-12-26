extends "res://scripts/game/overlay_screen.gd"
## 捏角色的畫面：挑臉、頭髮、身材，或用自己的圖片、3D 模型，設定名字和類型，變成一張球員卡。規則在 cards/imports.gd。

signal imported(id: String)           # 新增或修改了一位人物

const CardRules := preload("res://scripts/cards/card_rules.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const Imports := preload("res://scripts/cards/imports.gd")
const CardView := preload("res://scripts/game/card_view.gd")
const Preview := preload("res://scripts/game/look_preview.gd")
const Portraits := preload("res://scripts/game/portraits.gd")
const PlayerLook := preload("res://scripts/game/player_look.gd")
const Avatar := preload("res://scripts/game/avatar.gd")
const Device := preload("res://scripts/game/device.gd")
const Radar := preload("res://scripts/game/radar.gd")

const PICTURE_BYTES := 20 * 1024 * 1024
const DRAFT := "draft"                # 還沒按儲存的模型只放在記憶體裡（Avatar 的快取），用這個代號
## 編輯頁的分頁：[代號, 名字, 預覽看哪裡]。
const TABS := [["hair", "頭髮", "head"], ["face", "臉", "head"], ["body", "身材裝備", "body"], ["skill", "能力", "body"], ["file", "圖片模型", "body"]]

const FACE_SLIDERS := ["cheek", "jaw", "head", "eye_size", "eye_tilt", "eye_gap", "eye_height", "brow_tilt", "brow_height", "mouth_size", "mouth_height", "blush"]
const BODY_SLIDERS := ["height", "bulk", "shoulders", "hips", "arms", "legs"]

var roster: Roster
var device := Device.new()
var rng := RandomNumberGenerator.new()
var _page := "home"
var _def := {}
var _model := PackedByteArray()        # 這次選的模型檔
var _image: Image                      # 這次選的圖片（還沒剪）
var _zoom := 1.0
var _center := Vector2(0.5, 0.35)
var _colors: Array = []                # 從圖片取的顏色
var _message := ""
var _bad := false
var _waiting := ""                     # 正在等 picture 還是 model
var _removing := ""
var _scroll: ScrollContainer
var _scroll_y := 0
var _card_view: CardView
var _preview: Preview
var _tab := "hair"


## 會動的人物，左右拖曳可以轉身。
class Turntable extends TextureRect:
	var preview: Preview

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			preview.turn(event.relative.x * 0.012)
			accept_event()


## 剪裁預覽：拖曳移動圖片。
class CropBox extends Control:
	signal moved(center: Vector2)
	signal released
	var texture: Texture2D
	var zoom := 1.0
	var center := Vector2(0.5, 0.5)

	func _draw() -> void:
		draw_texture_rect_region(texture, Rect2(Vector2.ZERO, size), Imports.crop_rect(texture.get_size(), zoom, center))
		draw_rect(Rect2(Vector2.ZERO, size), ACCENT, false, 2.0)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			var part := Imports.crop_rect(texture.get_size(), zoom, center)
			var to: Vector2 = part.get_center() - event.relative / size * part.size
			center = to / texture.get_size()
			center = Imports.crop_rect(texture.get_size(), zoom, center).get_center() / texture.get_size()
			moved.emit(center)
			queue_redraw()
			accept_event()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if not event.pressed:
				released.emit()
			accept_event()


func setup(p_roster: Roster) -> void:
	roster = p_roster
	rng.randomize()


func _ready() -> void:
	super()
	add_child(device)
	_preview = Preview.new()
	add_child(_preview)
	closed.connect(_preview.rest)
	device.file_chosen.connect(_on_file)
	device.text_entered.connect(_on_name)


## id：直接打開這位人物的修改頁，空字串是清單。
func open(id := "") -> void:
	_message = ""
	_removing = ""
	_page = "home"
	if id != "":
		_edit(id)
	open_page()


func _back() -> void:
	if _page == "home":
		close()
	else:
		_leave()


func _build(page: VBoxContainer) -> void:
	if _page == "home":
		_build_home(page)
	else:
		_build_edit(page)
	if _scroll:
		_scroll.set_deferred("scroll_vertical", _scroll_y)


## 重畫但留在原本捲到的地方。
func _again() -> void:
	if is_instance_valid(_scroll):
		_scroll_y = _scroll.scroll_vertical
	rebuild()


func _say(text: String, bad := false) -> void:
	_message = text
	_bad = bad


func _head(page: VBoxContainer, back: String, title: String) -> HBoxContainer:
	var head := hbox(14)
	head.add_child(button(back, _back))
	head.add_child(label(title, 26 if _portrait else 34))
	var gap := spacer()
	gap.size_flags_vertical = Control.SIZE_FILL
	head.add_child(gap)
	page.add_child(head)
	if _message != "":
		page.add_child(label(_message, 18, BAD if _bad else GOOD, true))
	return head


func _body(page: Container) -> VBoxContainer:
	_scroll = scroller()
	page.add_child(_scroll)
	var col := vbox(12)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(col)
	return col


## 自動測試用：step 是按鈕的名字，或「圖片:路徑」「模型:路徑」「名字:文字」「造型:滑桿=值;滑桿=值」「上場:守位」（剛存好的人物，排第一棒）。
func demo(step: String) -> void:
	var part := step.split(":", true, 1)
	match part[0]:
		"圖片":
			take_picture(FileAccess.get_file_as_bytes(part[1]))
		"模型":
			take_model(FileAccess.get_file_as_bytes(part[1]))
		"名字":
			_def["name"] = Imports.clean_name(part[1])
		"造型":
			for pair: String in part[1].split(";", false):
				var kv := pair.split("=")
				_def["look"][kv[0]] = Imports.snap(kv[0], float(kv[1]))
			_refresh_photos()
		"上場":
			roster.place(part[1], _def["id"])
			if part[1] in roster.order:
				roster.order.erase(part[1])
				roster.order.push_front(part[1])
			roster.save()
			return
		_:
			(find_child(step, true, false) as Button).pressed.emit()
			return
	_again()


# ---------------------------------------------------------------- 清單

func _build_home(page: VBoxContainer) -> void:
	_head(page, "← 返回", "捏角色")
	var col := _body(page)
	col.add_child(label("捏一個自己的球員：挑臉、髮型、顏色、身材和能力，排進陣容就能上場。也可以用喜歡的圖片當卡面，或直接用 3D 模型（VRM、GLB）打球。", 18, DIM, true))
	col.add_child(label("資料只存在這台裝置，不會上傳，別人也看不到。清除瀏覽器資料會一起刪掉，圖片和模型的原始檔請自己留著。", 16, DIM, true))
	var mine := Imports.cards(roster.custom)
	var full := mine.size() >= Imports.MAX_CARDS or Imports.free_numbers().is_empty()
	var adds := HFlowContainer.new()
	adds.add_theme_constant_override("h_separation", 12)
	adds.add_theme_constant_override("v_separation", 10)
	col.add_child(adds)
	for a: Array in [["New", "名額滿了，先移除一位" if full else "＋ 捏一個新角色", "hair", true], ["Import", "＋ 用圖片或 3D 模型", "file", false]]:
		var add := button(a[1], _create.bind(a[2]), a[3] and not full, 24)
		add.name = a[0]
		add.disabled = full
		add.visible = a[3] or not full
		add.custom_minimum_size = Vector2(280, 64)
		add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		adds.add_child(add)
	col.add_child(label("我的角色　%d / %d" % [mine.size(), Imports.MAX_CARDS], 22, ACCENT))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 14)
	flow.add_theme_constant_override("v_separation", 14)
	col.add_child(flow)
	for c: Dictionary in mine:
		var id: String = c["id"]
		var box := vbox(6)
		var v := CardView.new(c, CardView.BASE * 1.3)
		v.name = "Card_" + id
		v.show_growth(roster)
		v.in_team = not roster.slots_of(id).is_empty()
		v.pressed.connect(func() -> void:
			_edit(id)
			rebuild())
		box.add_child(v)
		var edit := button("修改", func() -> void:
			_edit(id)
			rebuild(), false, 16)
		edit.name = "Edit_" + id
		edit.custom_minimum_size.y = 40
		box.add_child(edit)
		var out := button("真的要移除？" if _removing == id else "移除", _remove.bind(id), false, 16)
		out.name = "Remove_" + id
		out.custom_minimum_size.y = 40
		if _removing == id:
			out.add_theme_color_override("font_color", BAD)
		box.add_child(out)
		flow.add_child(box)


func _create(tab: String) -> void:
	_def = Imports.blank(roster.custom, rng)
	_start_edit()
	_tab = tab
	rebuild()


func _remove(id: String) -> void:
	if _removing != id:
		_removing = id
		_again()
		return
	_removing = ""
	roster.retire(id)
	for kind: String in ["picture", "model"]:
		Avatar.forget(Imports.path_of(id, kind))
		Imports.erase(id, kind)
	for c: Dictionary in roster.custom:
		if c["id"] == id:
			c.erase("picture")
			c.erase("model")
	Portraits.forget(id)
	roster.save()
	device.keep_files()
	_say("已經移除")
	imported.emit(id)
	_again()


# ---------------------------------------------------------------- 編輯

func _edit(id: String) -> void:
	_def = Imports.form(CardRules.card(id))
	_start_edit()


func _start_edit() -> void:
	_page = "edit"
	_tab = "file" if _def.has("model") else "hair"
	_message = ""
	_image = null
	_model = PackedByteArray()
	_colors = []
	_scroll_y = 0
	_refresh_photos()


## 不儲存就離開。
func _leave() -> void:
	_drop_draft()
	Portraits.forget(_def["id"])
	_preview.rest()
	_page = "home"
	_message = ""
	_scroll_y = 0
	rebuild()


func _drop_draft() -> void:
	Avatar.forget(DRAFT)
	_model = PackedByteArray()


## 造型或圖片改了：卡面重拍，旁邊的人物跟著換。
func _refresh_photos() -> void:
	Portraits.forget(_def["id"])
	_preview.show_card(Imports.card(_def))
	if _image:
		var art := Imports.crop(_image, _zoom, _center)
		art.generate_mipmaps()
		Portraits.put(_def["id"], ImageTexture.create_from_image(art))


func _draft_card() -> Dictionary:
	var c := Imports.card(_def)
	if c["name"] == "":
		c["name"] = "取個名字"
	if _image:
		c["picture"] = "?"          # 卡面用 _refresh_photos 放好的預覽
	return c


func _build_edit(page: VBoxContainer) -> void:
	var head := _head(page, "← 不儲存", "捏角色")
	var ok := button("儲存", _save, true, 22)
	ok.name = "Save"
	ok.custom_minimum_size.x = 120
	head.add_child(ok)
	if _portrait:
		_build_preview(page)
		_build_tabs(page)
		_build_form(_body(page))
	else:
		var row := hbox(28)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		page.add_child(row)
		var left := vbox(12)
		left.custom_minimum_size.x = 470
		row.add_child(left)
		_build_preview(left)
		var right := vbox(12)
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(right)
		_build_tabs(right)
		_build_form(_body(right))


func _build_preview(col: VBoxContainer) -> void:
	var c := _draft_card()
	var row := hbox(12)
	var side := vbox(8)
	row.add_child(side)
	_card_view = CardView.new(c, CardView.BASE * (1.25 if _portrait else 1.5))
	_card_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(_card_view)
	if not _def.has("model"):
		var dice := button("隨機捏一個", _roll, false, 18)
		dice.name = "Random"
		side.add_child(dice)
	var who := Turntable.new()
	who.preview = _preview
	who.texture = _preview.get_texture()
	who.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	who.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	who.custom_minimum_size = Vector2(240, 250)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.tooltip_text = "左右拖曳可以轉身"
	if _portrait:
		row.add_child(who)
	else:                              # 橫式：人物放大在上面，卡片在下面
		who.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(who)
	col.add_child(row)
	_preview.frame(TABS[_tab_index()][2])
	var bat: bool = c.has("bat")
	var stats: Array = c["bat" if bat else "pit"]
	var names: Array = CardRules.Data.BAT_STATS if bat else CardRules.Data.PIT_STATS
	var about := label("%s　cost %d　　%s" % [CardRules.rarity_of(c), CardRules.cost_of(c), "　".join(range(5).map(func(i: int) -> String: return "%s %d" % [names[i], stats[i]]))], 16, DIM, true)
	about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(col if _portrait else row).add_child(about)


func _tab_index() -> int:
	return TABS.find_custom(func(t: Array) -> bool: return t[0] == _tab)


func _build_tabs(col: VBoxContainer) -> void:
	_build_name(col)
	var row := hbox(6)
	for t: Array in TABS:
		var b := button(t[1], _show_tab.bind(t[0]), t[0] == _tab, 17)
		b.name = "Tab_" + t[0]
		b.custom_minimum_size.y = 46
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	col.add_child(row)


func _show_tab(tab: String) -> void:
	_tab = tab
	_scroll = null
	_scroll_y = 0
	rebuild()


func _roll() -> void:
	_def["look"] = Imports.random_look(rng)
	_refresh_photos()
	_again()


func _build_form(col: VBoxContainer) -> void:
	match _tab:
		"file":
			_build_files(col)
		"skill":
			_build_skill(col)
		_:
			if _def.has("model"):        # 用自己的模型上場，造型選項沒有作用
				col.add_child(label("上場會直接用你的 3D 模型。到「圖片模型」拿掉模型，就能改用這裡的造型。", 18, DIM, true))
			else:
				call("_build_" + _tab, col)


func _build_hair(col: VBoxContainer) -> void:
	_section(col, "髮型", _choices("hair", Imports.HAIRS, true))
	_section(col, "髮色" + ("（前面幾個是從圖片取的）" if not _colors.is_empty() else ""), _swatches("hair_color", _colors + Imports.HAIR_COLORS))
	_section(col, "髮尾顏色", _swatches("tip", _colors + Imports.HAIR_COLORS, true))


func _build_face(col: VBoxContainer) -> void:
	_section(col, "臉型", _choices("face", Imports.FACES, true))
	_sliders(col, FACE_SLIDERS.slice(0, 3))
	_section(col, "眼睛顏色", _swatches("eye_color", _colors + Imports.EYE_COLORS))
	_sliders(col, FACE_SLIDERS.slice(3, 10))
	_section(col, "膚色", _swatches("skin", Imports.SKINS))
	_sliders(col, FACE_SLIDERS.slice(10))
	_look_choices(col, [["mark", "臉上的記號"], ["glasses", "眼鏡"]])
	_reset_button(col, FACE_SLIDERS)


func _build_body(col: VBoxContainer) -> void:
	_look_choices(col, [["gender", "性別"]])
	_sliders(col, BODY_SLIDERS)
	_look_choices(col, [["sleeves", "袖套"], ["long_pants", "褲子"]])
	_section(col, "手套顏色", _swatches("leather", Imports.LEATHERS))
	_reset_button(col, BODY_SLIDERS)
	col.add_child(label("性別和身材只影響外觀，不影響能力。", 15, DIM, true))


## 一組滑桿，橫式排兩欄。拖的時候旁邊的人物馬上跟著變，放開才重拍卡面。
func _sliders(col: VBoxContainer, keys: Array) -> void:
	var grid := GridContainer.new()
	grid.columns = 1 if _portrait else 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 10)
	for key: String in keys:
		var r: Array = Imports.RANGES[key]
		var cell := vbox(2)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(label(r[3], 18, ACCENT))
		var row := hbox(8)
		var slider := HSlider.new()
		slider.name = "Slider_" + key
		slider.min_value = r[0]
		slider.max_value = r[1]
		slider.step = (r[1] - r[0]) / Imports.SLIDER_STEPS
		slider.value = _def["look"].get(key, PlayerLook.imported(_def).get(key, r[2]))
		slider.custom_minimum_size = Vector2(150, 40)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.scrollable = false          # 滾輪留給捲動頁面
		slider.add_theme_stylebox_override("slider", flat(Color(1, 1, 1, 0.16), 4, 4))
		slider.add_theme_stylebox_override("grabber_area", flat(ACCENT.darkened(0.15), 4, 4))
		slider.add_theme_stylebox_override("grabber_area_highlight", flat(ACCENT, 4, 4))
		slider.value_changed.connect(_slide.bind(key))
		slider.drag_ended.connect(func(_changed: bool) -> void:
			_refresh_photos()
			_again())
		for side: Array in [[r[4], HORIZONTAL_ALIGNMENT_RIGHT], [r[5], HORIZONTAL_ALIGNMENT_LEFT]]:
			var end := label(side[0], 15, DIM)
			end.custom_minimum_size.x = 34
			end.horizontal_alignment = side[1]
			row.add_child(end)
		row.add_child(slider)
		row.move_child(slider, 1)
		cell.add_child(row)
		grid.add_child(cell)
	col.add_child(grid)


func _slide(value: float, key: String) -> void:
	_def["look"][key] = Imports.snap(key, value)
	_preview.show_card(Imports.card(_def))


func _reset_button(col: VBoxContainer, keys: Array) -> void:
	var b := button("滑桿全部回到預設", func() -> void:
		for key: String in keys:
			_def["look"][key] = Imports.RANGES[key][2]
		_refresh_photos()
		_again(), false, 17)
	b.name = "ResetSliders"
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(b)


func _look_choices(col: VBoxContainer, keys: Array) -> void:
	for k: Array in keys:
		_section(col, k[1], _choices(k[0], Imports.OPTIONS[k[0]], true))


func _build_files(col: VBoxContainer) -> void:
	var files := hbox(10)
	for f: Array in [["picture", "選圖片", "換一張圖片", _image != null or _def.has("picture")], ["model", "選 3D 模型", "換 3D 模型", _def.has("model")]]:
		var kind: String = f[0]
		var b := button(f[2] if f[3] else f[1], _choose.bind(kind), not f[3] and kind == "picture", 20)
		b.name = "Pick_" + kind
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		files.add_child(b)
		if f[3]:
			var x := button("拿掉", _clear.bind(kind), false, 16)
			x.name = "Clear_" + kind
			files.add_child(x)
	col.add_child(files)
	col.add_child(label("圖片：PNG、JPG、WebP。模型：VRM，或有人形骨架的 GLB，%d MB 以內。兩種都可以不選。" % (Avatar.MAX_BYTES / 1048576), 15, DIM, true))
	if _image:
		var crop := CropBox.new()
		crop.texture = ImageTexture.create_from_image(_image)
		crop.zoom = _zoom
		crop.center = _center
		crop.custom_minimum_size = Vector2(260, 260.0 * Imports.PICTURE.y / Imports.PICTURE.x)
		crop.moved.connect(func(to: Vector2) -> void: _center = to)
		crop.released.connect(func() -> void:
			_refresh_photos()
			_card_view.queue_redraw())
		var tools := vbox(8)
		tools.add_child(label("拖曳圖片調整位置", 16, DIM))
		for z: Array in [["放大", 1.2], ["縮小", 1.0 / 1.2]]:
			var b := button(z[0], func() -> void:
				_zoom = clampf(_zoom * z[1], 1.0, 6.0)
				_refresh_photos()
				_again(), false, 18)
			tools.add_child(b)
		var line := hbox(12)
		line.add_child(crop)
		line.add_child(tools)
		col.add_child(line)


func _build_name(col: VBoxContainer) -> void:
	var who := hbox(10)
	if Device.on_web():
		var b := button(_def["name"] if _def["name"] != "" else "點這裡取名字", func() -> void: device.ask_text("人物的名字（最多 %d 個字）" % Imports.NAME_LENGTH, _def["name"]), _def["name"] == "", 22)
		b.name = "Name"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who.add_child(b)
	else:
		var edit := LineEdit.new()
		edit.name = "Name"
		edit.text = _def["name"]
		edit.max_length = Imports.NAME_LENGTH
		edit.placeholder_text = "人物的名字"
		edit.custom_minimum_size.y = 50
		edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		edit.text_changed.connect(func(t: String) -> void:
			_def["name"] = Imports.clean_name(t)
			_card_view.card = _draft_card()
			_card_view.queue_redraw())
		who.add_child(edit)
	who.add_child(button("−", _step_number.bind(-1)))
	who.add_child(label("#%d" % _def["no"], 24))
	who.add_child(button("＋", _step_number.bind(1)))
	col.add_child(who)


func _build_skill(col: VBoxContainer) -> void:
	var bat: bool = Imports.TYPES[_def["build"]]["key"] == "bat"
	_section(col, "類型", _choices("build", Imports.TYPES.keys().map(func(k: String) -> Array: return [k, Imports.TYPES[k]["name"]])))
	_section(col, "強度（越強 cost 越高）", _choices("tier", Imports.TIERS.keys().map(func(k: String) -> Array: return [k, "%s %s" % [k, Imports.TIERS[k][0]]])))
	_section(col, "特殊能力", _choices("trait", Imports.TYPES[_def["build"]]["traits"].map(func(k: String) -> Array: return [k, CardRules.Data.TRAITS[k]["name"]])))
	col.add_child(label(CardRules.Data.TRAITS[_def["trait"]]["desc"], 15, DIM, true))
	_section(col, "慣用手", _choices("side", [[1, "右打" if bat else "右投"], [-1, "左打" if bat else "左投"]]))
	if bat:
		_section(col, "守備位置", _choices("pos", CardRules.FIELD_SLOTS.map(func(s: String) -> Array: return [s, CardRules.SLOT_NAMES[s]])))
	_section(col, "聯盟（湊球隊加成用）", _choices("league", CardRules.Data.LEAGUES.keys().map(func(k: String) -> Array: return [k, CardRules.Data.LEAGUES[k]["name"]])))


func _section(col: VBoxContainer, title: String, content: Control) -> void:
	col.add_child(label(title, 18, ACCENT))
	col.add_child(content)


static func _flow() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	return row


## 一排選項，options：[[值, 文字], …]。look 為 true 時改的是造型。
func _choices(key: String, options: Array, look := false) -> HFlowContainer:
	var row := _flow()
	var now: Variant = _def["look"].get(key, PlayerLook.imported(_def).get(key, Imports.DEFAULTS.get(key))) if look else _def[key]
	for o: Array in options:
		var b := button(o[1], _pick.bind(key, o[0], look), now == o[0], 18)
		b.name = "%s_%s" % [key, o[0]]
		b.custom_minimum_size = Vector2(76, 46)
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(b)
	return row


## optional：可以不選顏色。
func _swatches(key: String, colors: Array, optional := false) -> HFlowContainer:
	var row := _flow()
	var now: Variant = _def["look"].get(key, PlayerLook.imported(_def).get(key))
	if optional:
		var none := button("沒有", _pick.bind(key, null, true), now == null, 18)
		none.name = key + "_none"
		none.custom_minimum_size = Vector2(76, 46)
		none.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(none)
	for i in colors.size():
		var c: Color = colors[i]
		var on: bool = now is Color and c.is_equal_approx(now)
		var b := button("", _pick.bind(key, c, true))
		b.name = "%s_%d" % [key, i]
		b.custom_minimum_size = Vector2(50, 46)
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		for st: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, flat(c, 10, 14, Color.WHITE if on else Color(1, 1, 1, 0.15)))
		row.add_child(b)
	return row


func _pick(key: String, value: Variant, look: bool) -> void:
	if look and value == null:
		_def["look"].erase(key)
	elif look:
		_def["look"][key] = value
	else:
		_def[key] = value
	if key == "build" and not _def["trait"] in Imports.TYPES[value]["traits"]:
		_def["trait"] = Imports.TYPES[value]["traits"][0]
	_refresh_photos()
	_again()


func _step_number(dir: int) -> void:
	var free := Imports.free_numbers(_def["id"])
	if free.is_empty():
		return
	var at := free.find(int(_def["no"]))
	_def["no"] = free[posmod(at + dir, free.size())]
	_refresh_photos()
	_again()


func _on_name(text: String) -> void:
	_def["name"] = Imports.clean_name(text)
	Device.patch_font(_def["name"])
	_again()


# ---------------------------------------------------------------- 檔案

func _choose(kind: String) -> void:
	_waiting = kind
	if kind == "picture":
		device.pick_file(["png", "jpg", "jpeg", "webp"], PICTURE_BYTES)
	else:
		device.pick_file(["vrm", "glb"], Avatar.MAX_BYTES, true)


func _clear(kind: String) -> void:
	_def.erase(kind)
	if kind == "picture":
		_image = null
		_colors = []
	else:
		_drop_draft()
	_refresh_photos()
	_again()


func _on_file(bytes: PackedByteArray) -> void:
	if not visible or _page != "edit":
		return
	if bytes.is_empty():
		_say("檔案太大或讀不到。圖片 %d MB、模型 %d MB 以內" % [PICTURE_BYTES / 1048576, Avatar.MAX_BYTES / 1048576], true)
	elif _waiting == "picture":
		take_picture(bytes)
	else:
		take_model(bytes)
	_again()


func take_picture(bytes: PackedByteArray) -> void:
	var img := Imports.read_picture(bytes)
	if img == null:
		_say("這張圖片讀不出來，請用 PNG、JPG 或 WebP", true)
		return
	_image = img
	_zoom = 1.0
	_center = Vector2(0.5, 0.3)          # 直式的圖臉通常在上面
	_colors = Imports.palette(Imports.crop(img, _zoom, _center))
	if not _colors.is_empty():
		_def["look"]["hair_color"] = _colors[0]
	_say("圖片放好了。拖曳可以調整位置，髮色和眼睛可以挑圖片裡的顏色")
	_refresh_photos()


func take_model(bytes: PackedByteArray) -> void:
	_drop_draft()
	var got := Avatar.parse(bytes)
	if got.has("error"):
		_say(got["error"], true)
		return
	_model = bytes
	Avatar.keep(DRAFT, got)
	_def["model"] = DRAFT
	_say("模型可以用，會直接上場打球")
	_refresh_photos()


func _save() -> void:
	if _def["name"] == "":
		_say("先幫他取個名字", true)
		_again()
		return
	var id: String = _def["id"]
	var old := CardRules.card(id)
	if _image:
		_def["picture"] = Imports.store(id, "picture", Imports.crop(_image, _zoom, _center).save_png_to_buffer())
		if _def["picture"] == "":
			_def.erase("picture")
			_say("圖片存不進這台裝置，空間可能不夠", true)
			_again()
			return
	if _def.get("model", "") == DRAFT:
		var path := Imports.store(id, "model", _model)
		if path == "":
			_say("模型存不進這台裝置，空間可能不夠", true)
			_again()
			return
		Avatar.keep(path, Avatar.load_file(DRAFT))
		_drop_draft()
		_def["model"] = path
	for kind: String in ["picture", "model"]:
		if not _def.has(kind) and old.has(kind):
			Avatar.forget(old[kind])
			Imports.erase(id, kind)
	roster.put_import(Imports.card(_def))
	roster.save()
	device.keep_files()
	Portraits.forget(id)
	_page = "home"
	_image = null
	_scroll_y = 0
	_say("%s加入球隊了！到「我的球隊」把他排進陣容" % _def["name"] if old.is_empty() else "改好了")
	imported.emit(id)
	rebuild()
