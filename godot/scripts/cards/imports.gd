extends RefCounted
## 玩家自己捏的或匯入的人物：圖片和 3D 模型存在這台裝置上（user://imports），卡片本身跟自創球員一樣放在 Roster.custom。
## 遊戲不附任何現成的角色，也不會把檔案傳出去。純邏輯，畫面在 scripts/game/import_screen.gd。
##
## 匯入的卡比一般的卡多這些欄位：
## look = {"skin", "hair_color", "eye_color": Color, "hair": Parts.Hair, "face": 0 柔和、1 俐落（可省略，照髮型決定），"tip": 髮尾顏色（可省略），其他見 OPTIONS 和 RANGES}、picture（卡面圖片的路徑，可省略）、model（3D 模型的路徑，可省略）、
## build（TYPES 的 key）、tier（TIERS 的 key）。能力由類型和等級算出來，cost 照一般規則，沒有折扣。

const Rules := preload("res://scripts/cards/card_rules.gd")
const Parts := preload("res://scripts/game/player_parts.gd")

const DIR := "user://imports"
const PREFIX := "import_"
const MAX_CARDS := 12
const NAME_LENGTH := 8
const PICTURE := Vector2i(456, 420)      # 跟卡面的圖框同比例（114 × 105）

const TIERS := {"N": ["新秀", 4], "R": ["主力", 8], "SR": ["明星", 12], "SSR": ["王牌", 16]}      # 名稱、目標 cost
## 能力的形狀（之後整組往上或往下移，直到 cost 符合等級）。
const TYPES := {
	"slugger": {"name": "重砲手", "key": "bat", "shape": [30, 2, -12, -8, 2], "traits": ["perfect", "clutch", "comeback"]},
	"contact": {"name": "安打王", "key": "bat", "shape": [-6, 26, 4, 0, -2], "traits": ["grit", "first", "clutch"]},
	"speed": {"name": "飛毛腿", "key": "bat", "shape": [-18, 8, 36, 12, 0], "traits": ["steal", "bunt", "first"]},
	"glove": {"name": "守備職人", "key": "bat", "shape": [-10, 0, 10, 36, 28], "traits": ["bunt", "grit", "catcher"]},
	"allround": {"name": "全能", "key": "bat", "shape": [4, 4, 4, 4, 4], "traits": ["comeback", "clutch", "steal"]},
	"fire": {"name": "火球投手", "key": "pit", "shape": [28, -12, 6, 0, 10], "traits": ["burst", "whiff", "warmup"], "pitches": ["FF", "SL", "FS"], "role": "先發"},
	"breaking": {"name": "變化球投手", "key": "pit", "shape": [-12, 6, 26, 4, 0], "traits": ["whiff", "calm", "sinker"], "pitches": ["FF", "SL", "CU", "CH", "FS"], "role": "先發"},
	"control": {"name": "控球投手", "key": "pit", "shape": [-8, 28, 2, 14, 0], "traits": ["calm", "sinker", "warmup"], "pitches": ["FF", "SI", "FC", "CH"], "role": "先發"},
	"closer": {"name": "終結者", "key": "pit", "shape": [18, 8, 12, -30, 10], "traits": ["closer", "burst", "whiff"], "pitches": ["FF", "FC", "SL"], "role": "後援"},
}
const EXTRA_POS := {"C": "1B", "1B": "LF", "2B": "SS", "3B": "1B", "SS": "2B", "LF": "RF", "CF": "LF", "RF": "LF"}
const HAIRS := [[Parts.Hair.BOB, "短髮"], [Parts.Hair.SPIKY, "刺蝟頭"], [Parts.Hair.CROP, "俐落短髮"], [Parts.Hair.STRAIGHT, "長直髮"], [Parts.Hair.TWIN, "雙馬尾"], [Parts.Hair.PONY, "馬尾"]]
const SKINS := [Color("fbe3d2"), Color("f3cfb3"), Color("dba67c"), Color("a86f4a"), Color("6d4630")]
const FACES := [[0, "柔和"], [1, "俐落"]]
## 分成幾種的造型選項：look 的欄位 → [[值, 名字], …]，值直接給 skinned_character.gd 用。新人物用 DEFAULTS，舊的卡沒有這些欄位也能用。
const OPTIONS := {
	"gender": [["M", "男生"], ["F", "女生"]],
	"mark": [[0, "沒有"], [1, "雀斑"], [2, "淚痣"], [3, "眼黑"], [4, "鼻貼"]],
	"glasses": [[0, "沒有"], [1, "圓框眼鏡"], [2, "方框眼鏡"], [3, "運動墨鏡"]],
	"sleeves": [[Vector2.ZERO, "沒有"], [Vector2.ONE, "兩手"], [Vector2(1, 0), "左手"], [Vector2(0, 1), "右手"]],
	"long_pants": [[false, "露出長襪"], [true, "長褲"]],
}
## 用滑桿調的造型：look 的欄位 → [最小, 最大, 預設, 名字, 最小那一頭的說明, 最大那一頭的說明]。含兩端。
## 值的意義在 anime_head.gdshader、player_body.gdshaderinc 和 skinned_character.gd。
const RANGES := {
	"eye_size": [-1.0, 1.0, 0.0, "眼睛大小", "細長", "圓大"],
	"eye_tilt": [-1.0, 1.0, 0.0, "眼角", "下垂", "上揚"],
	"eye_gap": [-1.0, 1.0, 0.0, "眼距", "近", "遠"],
	"eye_height": [-1.0, 1.0, 0.0, "眼睛高低", "低", "高"],
	"brow_tilt": [-1.0, 1.0, 0.0, "眉毛角度", "溫和", "英氣"],
	"brow_height": [-1.0, 1.0, 0.0, "眉毛高低", "低", "高"],
	"mouth_size": [-1.0, 1.0, 0.0, "嘴巴大小", "小", "大"],
	"mouth_height": [-1.0, 1.0, 0.0, "嘴巴高低", "低", "高"],
	"jaw": [-1.0, 1.0, 0.0, "下巴", "尖", "圓"],
	"cheek": [-1.0, 1.0, 0.0, "臉頰", "削瘦", "圓潤"],
	"blush": [0.0, 0.9, 0.0, "腮紅", "沒有", "明顯"],
	"head": [0.92, 1.08, 1.0, "頭的大小", "小", "大"],
	"height": [0.94, 1.06, 1.0, "身高", "嬌小", "高大"],
	"bulk": [-0.016, 0.012, -0.010, "胖瘦", "纖細", "壯碩"],
	"shoulders": [-1.0, 1.0, 0.0, "肩膀", "窄", "寬"],
	"hips": [-1.0, 1.0, 0.0, "臀部", "窄", "寬"],
	"arms": [-1.0, 1.0, 0.0, "手臂", "細", "粗"],
	"legs": [-1.0, 1.0, 0.0, "腿", "細", "粗"],
}
const SLIDER_STEPS := 40
const DEFAULTS := {"mark": 0, "glasses": 0, "sleeves": Vector2.ZERO, "long_pants": false}
const LEATHERS := [Color("9c5a2a"), Color("c08a4e"), Color("2a2422"), Color("7a2b1e"), Color("2f4a86"), Color("d8d2c4")]
const HAIR_COLORS := [Color("241c22"), Color("6b3f2a"), Color("e0b04a"), Color("d8dbe6"), Color("c8423b"), Color("e98ab0"), Color("6a55c8"), Color("3f7fd0"), Color("3f9a6c")]
const EYE_COLORS := [Color("5b3a26"), Color("3568c4"), Color("2f9464"), Color("c23b3b"), Color("8650c0"), Color("d09a2c")]


static func is_import(c: Dictionary) -> bool:
	return str(c.get("id", "")).begins_with(PREFIX)


static func cards(custom: Array) -> Array:
	return custom.filter(func(c: Dictionary) -> bool: return is_import(c) and not c.get("retired", false))


## 新卡的 id。退休的卡也留在 custom 裡，所以不會重複。
static func next_id(custom: Array) -> String:
	var n := custom.filter(is_import).size() + 1
	while custom.any(func(c: Dictionary) -> bool: return c["id"] == PREFIX + str(n)):     # 壞掉的卡讀檔時會被丟掉，號碼可能不連續
		n += 1
	return PREFIX + str(n)


## 還沒人用的背號：場上靠背號認人，匯入的人物不能跟別人同號。except 是正在修改的卡。
static func free_numbers(except := "") -> Array:
	var used := {}
	for c: Dictionary in Rules.all_cards():
		if c["id"] != except:
			used[int(c["no"])] = true
	return range(1, 100).filter(func(n: int) -> bool: return not used.has(n))


## 還沒填的新人物。
static func blank(custom: Array, rng: RandomNumberGenerator) -> Dictionary:
	var free := free_numbers()
	var look := {"skin": SKINS[0], "hair": HAIRS[rng.randi() % HAIRS.size()][0], "hair_color": HAIR_COLORS[rng.randi() % HAIR_COLORS.size()], "eye_color": EYE_COLORS[rng.randi() % EYE_COLORS.size()], "leather": LEATHERS[0]}
	look["face"] = 1 if look["hair"] in [Parts.Hair.SPIKY, Parts.Hair.CROP] else 0
	look["gender"] = "M" if look["face"] == 1 else "F"
	look.merge(DEFAULTS)
	for k: String in RANGES:
		look[k] = RANGES[k][2]
	return {"id": next_id(custom), "name": "", "no": free[rng.randi() % free.size()] if not free.is_empty() else 0, "league": "JP", "build": "slugger", "tier": "R", "side": 1, "pos": "CF", "trait": "perfect",
		"look": look}


## 隨機捏一個。
static func random_look(rng: RandomNumberGenerator) -> Dictionary:
	var pick := func(from: Array) -> Variant: return from[rng.randi() % from.size()]
	var look := {"skin": pick.call(SKINS), "hair": pick.call(HAIRS)[0], "face": pick.call(FACES)[0], "hair_color": pick.call(HAIR_COLORS), "eye_color": pick.call(EYE_COLORS), "leather": pick.call(LEATHERS)}
	for k: String in OPTIONS:
		look[k] = pick.call(OPTIONS[k])[0]
	for k: String in RANGES:
		# 兩個亂數平均：大部分落在中間，偶爾才很極端
		look[k] = snap(k, lerpf(RANGES[k][0], RANGES[k][1], (rng.randf() + rng.randf()) * 0.5))
	look["face"] = 1 if look["gender"] == "M" else 0
	# 腮紅、記號、眼鏡、髮尾不要每個人都有
	for k: String in ["blush", "mark", "glasses"]:
		if rng.randf() < 0.6:
			look[k] = DEFAULTS[k] if DEFAULTS.has(k) else RANGES[k][2]
	if rng.randf() < 0.25:
		look["tip"] = pick.call(HAIR_COLORS)
	return look


## 滑桿的值對齊到格子上（預設值一定在格子上），並且不超出範圍。
static func snap(key: String, value: float) -> float:
	var r: Array = RANGES[key]
	var step: float = (r[1] - r[0]) / SLIDER_STEPS
	return clampf(r[2] + roundf((value - r[2]) / step) * step, r[0], r[1])


## 名字只留看得見的字，太長就截斷。
static func clean_name(text: String) -> String:
	return text.strip_edges().strip_escapes().left(NAME_LENGTH)


## 表單填好的內容 → 球員卡。
static func card(def: Dictionary) -> Dictionary:
	var type: Dictionary = TYPES[def["build"]]
	var c := {"id": def["id"], "name": def["name"], "no": int(def["no"]), "league": def["league"], "trait": def["trait"], "look": (def["look"] as Dictionary).duplicate(),
		"build": def["build"], "tier": def["tier"], "note": "從別的世界來打棒球的%s" % type["name"]}
	for k: String in ["picture", "model"]:
		if def.get(k, "") != "":
			c[k] = def[k]
	if type["key"] == "bat":
		c["side"] = int(def["side"])
		c["pos"] = [def["pos"], EXTRA_POS[def["pos"]]]
	else:
		c["hand"] = 1 if int(def["side"]) >= 0 else -1
		c["role"] = type["role"]
		c["pitches"] = type["pitches"].duplicate()
	c[type["key"]] = _stats(c, type, int(TIERS[def["tier"]][1]))
	return c


## 球員卡 → 表單，修改的時候用。
static func form(c: Dictionary) -> Dictionary:
	var def := {"side": 1, "pos": "CF"}
	for k: String in ["id", "name", "no", "league", "trait", "build", "tier", "picture", "model"]:
		if c.has(k):
			def[k] = c[k]
	def["look"] = (c["look"] as Dictionary).duplicate()
	def["side"] = int(c.get("side", c.get("hand", 1)))
	if c.has("pos"):
		def["pos"] = c["pos"][0]
	return def


static func _stats(c: Dictionary, type: Dictionary, target: int) -> Array:
	var best := []
	var gap := INF
	for base in range(20, 100):
		var stats: Array = type["shape"].map(func(v: int) -> int: return clampi(base + v, 1, 99))
		var probe := c.duplicate()
		probe[type["key"]] = stats
		var d := absf(Rules.cost_of(probe) - target)
		if d < gap:
			gap = d
			best = stats
	return best


## 存檔裡的匯入欄位對不對。圖片和模型檔不見了只是拿掉那個欄位，卡片還能用。
static func valid(c: Dictionary) -> bool:
	var look: Variant = c.get("look")
	if not look is Dictionary or not TYPES.has(c.get("build")) or not TIERS.has(c.get("tier")):
		return false
	for k: String in ["skin", "hair_color", "eye_color"]:
		if not look.get(k) is Color:
			return false
	if not HAIRS.any(func(h: Array) -> bool: return h[0] == look.get("hair")):
		return false
	if look.has("face") and not look["face"] in [0, 1]:
		look.erase("face")
	for k: String in OPTIONS:
		if look.has(k) and not OPTIONS[k].any(func(o: Array) -> bool: return typeof(o[0]) == typeof(look[k]) and o[0] == look[k]):
			look.erase(k)
	for k: String in RANGES:
		if look.has(k) and not (typeof(look[k]) in [TYPE_FLOAT, TYPE_INT] and look[k] >= RANGES[k][0] - 0.0001 and look[k] <= RANGES[k][1] + 0.0001):
			look.erase(k)
	for k: String in ["tip", "leather"]:
		if look.has(k) and not look[k] is Color:
			look.erase(k)
	for k: String in ["picture", "model"]:
		if c.has(k) and not (str(c[k]).begins_with(DIR + "/") and FileAccess.file_exists(str(c[k]))):
			c.erase(k)
	return true


# ---------------------------------------------------------------- 檔案

## 圖片檔 → Image，讀不出來回傳 null。看內容判斷格式，不看副檔名。
static func read_picture(bytes: PackedByteArray) -> Image:
	if bytes.size() < 16:
		return null
	var img := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	if bytes[0] == 0x89 and bytes[1] == 0x50:
		err = img.load_png_from_buffer(bytes)
	elif bytes[0] == 0xFF and bytes[1] == 0xD8:
		err = img.load_jpg_from_buffer(bytes)
	elif bytes.slice(8, 12).get_string_from_ascii() == "WEBP":
		err = img.load_webp_from_buffer(bytes)
	if err != OK or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGBA8)
	var big := maxi(img.get_width(), img.get_height())
	if big > 1600:
		img.resize(maxi(1, img.get_width() * 1600 / big), maxi(1, img.get_height() * 1600 / big), Image.INTERPOLATE_BILINEAR)
	return img


## 卡面要從圖片的哪一塊剪：zoom 1 = 剛好填滿，center 是 0–1 的中心位置。
static func crop_rect(size: Vector2, zoom: float, center: Vector2) -> Rect2:
	var ratio := float(PICTURE.x) / PICTURE.y
	var w := minf(size.x, size.y * ratio) / maxf(zoom, 1.0)
	var part := Vector2(w, w / ratio)
	return Rect2((center * size - part * 0.5).clamp(Vector2.ZERO, size - part), part)


static func crop(img: Image, zoom: float, center: Vector2) -> Image:
	var out := img.get_region(Rect2i(crop_rect(img.get_size(), zoom, center)))
	out.resize(PICTURE.x, PICTURE.y, Image.INTERPOLATE_LANCZOS)
	return out


## 圖片裡比較醒目的顏色（最多 count 個），給頭髮和眼睛挑。背景的白、透明和膚色不算。
static func palette(img: Image, count := 6) -> Array:
	var small: Image = img.duplicate()
	small.resize(40, 40, Image.INTERPOLATE_BILINEAR)
	var bins := {}
	for y in 40:
		for x in 40:
			var c := small.get_pixel(x, y)
			if c.a < 0.6 or (c.s < 0.12 and c.v > 0.85) or (c.h > 0.02 and c.h < 0.12 and c.s < 0.5 and c.v > 0.7):
				continue
			var key := Vector3i(int(c.h * 12.0) if c.s > 0.15 else -1, int(c.s * 2.99), int(c.v * 3.99))
			var b: Array = bins.get(key, [0.0, Color(0, 0, 0)])
			# 頭髮通常在中間偏上，那一帶的顏色算比較重
			var weight := (1.0 + c.s) * (0.15 + exp(-Vector2(x / 40.0 - 0.5, y / 40.0 - 0.25).length_squared() / 0.05))
			bins[key] = [b[0] + weight, b[1] + c * weight]
	var all := bins.values()
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out := []
	for b: Array in all:
		var c: Color = b[1] / b[0]
		c.a = 1.0
		if out.all(func(o: Color) -> bool: return Vector3(o.r - c.r, o.g - c.g, o.b - c.b).length() > 0.16):
			out.append(c)
		if out.size() >= count:
			break
	return out


static func path_of(id: String, kind: String) -> String:
	return "%s/%s.%s" % [DIR, id, "png" if kind == "picture" else "glb"]


static func store(id: String, kind: String, data: PackedByteArray) -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	var path := path_of(id, kind)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_buffer(data)
	var err := f.get_error()
	f.close()
	if err != OK:
		DirAccess.remove_absolute(path)
		return ""
	return path


static func erase(id: String, kind: String) -> void:
	if FileAccess.file_exists(path_of(id, kind)):
		DirAccess.remove_absolute(path_of(id, kind))
