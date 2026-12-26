extends SceneTree
## 匯入人物的測試：卡片、存檔、圖片，以及 VRM／GLB 骨架套上動作。執行：godot --headless --path godot -s res://tests/test_imports.gd

const Rules := preload("res://scripts/cards/card_rules.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const Imports := preload("res://scripts/cards/imports.gd")
const Avatar := preload("res://scripts/game/avatar.gd")
const Character := preload("res://scripts/game/skinned_character.gd")
const BatterMotion := preload("res://scripts/game/batter_motion.gd")
const Look := preload("res://scripts/game/player_look.gd")
const Poses := preload("res://scripts/game/poses.gd")
const Motion := preload("res://scripts/game/secondary_motion.gd")
const Device := preload("res://scripts/game/device.gd")
const MakeVrm := preload("res://tests/make_vrm.gd")
const PitchLibrary := preload("res://scripts/physics/pitch_library.gd")

const SAVE := "user://test_imports.cfg"
const COLORS := {"word": 0, "jersey": Color.WHITE, "pants": Color.WHITE, "socks": Color.RED, "trim": Color.RED, "shoe": Color.BLACK, "hat": Color.RED, "gloves": Color.RED}
var failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_cards()
	_test_look()
	_test_save()
	_test_picture()
	_test_bad_files()
	_test_models()
	_test_motion()
	_test_gender()
	_test_anime()
	_test_font()
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1


func _def(build: String, tier: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var d := Imports.blank([], rng)
	d.merge({"name": "測試員", "build": build, "tier": tier, "trait": Imports.TYPES[build]["traits"][0]}, true)
	return d


func _test_cards() -> void:
	print("能力與 cost")
	var fair := true
	var known := true
	for b: String in Imports.TYPES:
		for t: String in Imports.TIERS:
			var c := Imports.card(_def(b, t))
			if Rules.rarity_of(c) != t or absi(Rules.cost_of(c) - int(Imports.TIERS[t][1])) > 1:
				print("    ", b, " ", t, " → ", Rules.rarity_of(c), " ", Rules.cost_of(c))
				fair = false
			known = known and Roster._valid_custom(c) and c.get("pitches", []).all(func(p: String) -> bool: return PitchLibrary.PITCHES.has(p))
			var back := Imports.card(Imports.form(c))
			known = known and back == c
		for t: String in Imports.TYPES[b]["traits"]:
			known = known and Rules.Data.TRAITS.has(t)
	expect(fair, "每種類型、每個強度的 cost 都落在該等級")
	expect(known, "卡片格式正確，改回表單再存一次不會變")
	expect(not Imports.free_numbers().has(17) and Imports.free_numbers().has(12), "背號避開已經有人用的")


## 捏的造型：隨機的都合法、存檔讀回來一樣、壞掉的欄位只丟掉那一個。
func _test_look() -> void:
	print("捏角色")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var fine := true
	for i in 200:
		var d := _def("contact", "R")
		d["look"] = Imports.random_look(rng)
		var c := Imports.card(d)
		var before: Dictionary = c["look"].duplicate()
		fine = fine and Imports.valid(c) and c["look"] == before and Imports.form(c)["look"] == before
	expect(fine, "隨機 200 個造型都合法，修改時讀回來一樣")
	var c := Imports.card(_def("contact", "R"))
	c["look"].merge({"eye_size": 99.0, "height": "高", "tip": 3, "glasses": 2, "jaw": 0.37, "bulk": -0.016}, true)
	expect(Imports.valid(c) and not c["look"].has("eye_size") and not c["look"].has("height") and not c["look"].has("tip") and c["look"]["glasses"] == 2, "看不懂的造型欄位拿掉，其他留著")
	expect(c["look"]["jaw"] == 0.37 and c["look"]["bulk"] == -0.016, "滑桿範圍內的值都收，以前選的固定選項也還在")
	var on_grid := true
	for k: String in Imports.RANGES:
		var r: Array = Imports.RANGES[k]
		on_grid = on_grid and is_equal_approx(Imports.snap(k, r[2]), r[2]) and Imports.snap(k, r[1] + 5.0) == r[1] and Imports.snap(k, r[0] - 5.0) == r[0]
	expect(on_grid, "滑桿對齊後預設值不變，超出範圍的拉回兩端")
	c["look"] = {"skin": Color.WHITE, "hair_color": Color.RED, "eye_color": Color.BLUE, "hair": Imports.HAIRS[0][0]}
	expect(Imports.valid(c) and Look.imported(c).has("height") and Look.imported(c)["face"] == 0, "以前匯入的人物沒有新欄位也能用")


## 這個滑桿的值最後落在模型的哪裡。
func _slider_effect(c: Character, key: String) -> Variant:
	match key:
		"height":
			return c.scale.y
		"head":
			return c._head_holder.transform
		"shoulders":
			return c._rest[c._bone["upperarm_l"]].origin
		"hips":
			return c._rest[c._bone["thigh_l"]].origin
		"bulk":
			return c._body_mat.get_shader_parameter("bulk")
		"arms", "legs":
			return c._body_mat.get_shader_parameter(key.trim_suffix("s") + "_bulk")
	return c._anime_mat.get_shader_parameter(key)


func _test_save() -> void:
	print("存檔")
	var r := Roster.new()
	r.all_open = true
	r.auto_build()
	var d := _def("slugger", "SR")
	r.put_import(Imports.card(d))
	var id: String = d["id"]
	expect(id == "import_1" and r.usable(id) and r.my_cards().is_empty() and r.next_custom_id() == "my_1", "不佔草根傳奇的名額和編號")
	r.place("CF", id)
	r.practice(id, "bat", 0, 100)
	r.save(SAVE)
	var b := Roster.new()
	b.load_from(SAVE)
	expect(b.slots["CF"] == id and Rules.card(id) == Imports.card(d) and b.trained(Rules.card(id), "bat") == r.trained(Rules.card(id), "bat"), "讀檔回來卡片、位置和養成都在")
	d["build"] = "fire"
	d["trait"] = "burst"
	b.put_import(Imports.card(d))
	expect(b.slots["CF"] == "" and Imports.cards(b.custom).size() == 1, "改成投手就離開守備位置，不會多一張")
	var broken := Imports.card(_def("slugger", "R"))
	broken["look"] = {"skin": "red"}
	var gone := Imports.card(_def("slugger", "R"))
	gone["picture"] = "user://imports/nothing.png"
	expect(not Roster._valid_custom(broken) and Roster._valid_custom(gone) and not gone.has("picture"), "壞掉的資料丟掉，圖片不見了卡片還在")
	b.retire(id)
	expect(Imports.next_id(b.custom) == "import_2", "移除之後編號不會重複")
	expect(Imports.next_id([{"id": "import_2"}]) == "import_3", "中間缺號也不會重複")
	Rules.set_custom([])
	DirAccess.remove_absolute(SAVE)


func _test_picture() -> void:
	print("圖片")
	var img := Image.create(300, 600, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	img.fill_rect(Rect2i(80, 60, 140, 160), Color(0.2, 0.5, 0.3))
	img.fill_rect(Rect2i(80, 400, 140, 200), Color(0.7, 0.2, 0.2))
	for pair: Array in [["PNG", img.save_png_to_buffer()], ["JPG", img.save_jpg_to_buffer()], ["WebP", img.save_webp_to_buffer()]]:
		var got := Imports.read_picture(pair[1])
		expect(got != null and got.get_size() == Vector2i(300, 600), "讀得到 " + pair[0])
	expect(Imports.read_picture("<html>not a picture</html>".to_utf8_buffer()) == null, "不是圖片就回報")
	expect(Imports.crop(img, 1.0, Vector2(0.5, 0.0)).get_size() == Imports.PICTURE and Imports.crop(img, 6.0, Vector2(9, 9)).get_size() == Imports.PICTURE, "剪裁不會超出圖片")
	var colors := Imports.palette(img)
	expect(not colors.is_empty() and colors[0].g > colors[0].r, "第一個取到的是上方頭髮的顏色")


func _test_bad_files() -> void:
	print("讀不了的模型")
	expect(Avatar.parse(PackedByteArray()).has("error") and Avatar.parse("hello world, this is not a model".to_utf8_buffer()).has("error"), "不是模型檔")
	var good := MakeVrm.make("vrm1")
	expect(Avatar.parse(good.slice(0, 400)).has("error"), "檔案不完整")
	expect(Avatar.parse(MakeVrm.make("vrm1", true, 0.0, 1.0, ["leftHand"])).has("error"), "少了左手")
	expect(Avatar.parse(MakeVrm.make("glb", true)).has("error"), "骨頭名字認不得又沒有骨架表")


func _test_models() -> void:
	print("模型套上動作")
	var plain := _character("batter", "")
	var kinds := {
		"VRM 0.x（面向另一邊）": MakeVrm.make("vrm0", true, PI),
		"VRM 1.0（放大 1.7 倍，沒有胸口、肩膀的骨頭）": MakeVrm.make("vrm1", true, 0.0, 1.7, ["chest", "upperChest", "leftShoulder", "rightShoulder"]),
		"一般 GLB（公分、轉 90 度）": MakeVrm.make("glb", false, PI * 0.5, 100.0),
	}
	for name: String in kinds:
		var got := Avatar.parse(kinds[name])
		if got.has("error"):
			expect(false, name + "：" + str(got["error"]))
			continue
		Avatar.keep("test:" + name, got)
		var c := _character("batter", "test:" + name)
		var pose := BatterMotion.pose(1.0, 0.25, [0.0, 0.0], BatterMotion.ready(1.0, 0.25, 0.0), 0.0)
		c.apply_pose(pose)
		plain.apply_pose(pose)
		var off := maxf(c.hand_pos["l"].distance_to(pose["hand_l"]), c.hand_pos["r"].distance_to(pose["hand_r"]))
		var usual := maxf(plain.hand_pos["l"].distance_to(pose["hand_l"]), plain.hand_pos["r"].distance_to(pose["hand_r"]))
		expect(off < usual + 0.02, "%s：雙手握在球棒上（差 %.1f 公分，內建球員差 %.1f）" % [name, off * 100, usual * 100])
		var worst := 0.0
		for b: String in ["Head", "pelvis", "calf_l", "foot_r", "foot_l"]:
			worst = maxf(worst, _joint(c, b).distance_to(_joint(plain, b)))
		expect(worst < 0.12, "%s：頭、骨盆和腳的位置跟內建球員一致（最多差 %.0f 公分）" % [name, worst * 100])
		Look.cast = {[0, 12]: c.card}
		c.card = {}
		c.set_number("30")
		c.apply_pose(pose)
		var back: bool = c._rig == "" and _joint(c, "Head").distance_to(_joint(plain, "Head")) < 0.15
		c.set_number("12")
		expect(back and c._rig == "test:" + name, name + "：同一個角色可以在一般球員和匯入人物之間換來換去")
		Look.cast = {}
		c.queue_free()
	plain.queue_free()


func _character(kind: String, model: String) -> Character:
	var c := Character.new()
	root.add_child(c)
	c.card = Imports.card(_def("slugger", "R"))
	c.card["no"] = 12
	if model != "":
		c.card["model"] = model
	c.setup(kind, COLORS, "12")
	if model == "":
		c.scale = Vector3.ONE
	return c


## 頭髮和裙子：靜止時不動、突然移動會落後、停下來會回到原位、不會鑽進碰撞球、長度不變。
func _test_motion() -> void:
	print("匯入模型的頭髮擺動")
	var sk := Skeleton3D.new()
	var rest := []
	for n: Array in [["Head", -1, Vector3(0, 1.5, 0)], ["hair", 0, Vector3(0, 0, 0.1)], ["hair_tip", 1, Vector3(0, -0.2, 0)], ["arm", 0, Vector3(0.2, 0, 0)], ["sleeve", 0, Vector3(0.2, 0, 0)], ["hand", 3, Vector3(0.3, 0, 0)], ["bust", 0, Vector3.ZERO]]:
		sk.add_bone(n[0])
		sk.set_bone_parent(sk.get_bone_count() - 1, n[1])
		rest.append(Transform3D(Basis(), n[2]))
	var out := {"joints": [], "balls": [["Head", Vector3(0, -0.2, -0.05), 0.1, null]], "links": [{"bone": "sleeve", "source": "hand", "kind": "aim", "weight": 1.0, "axis": Vector3.RIGHT}]}
	Motion._add_joint(out, "hair", "hair_tip", 1.0, Vector3.ZERO, 0.4, 0.02, [0])
	Motion._add_joint(out, "bust", "", 1.0, Vector3.ZERO, 0.4, 0.02, [])
	expect(out["joints"].size() == 1, "只有頭髮和衣服會擺動")
	var m := Motion.new()
	m.setup(out, sk, rest, PackedInt32Array([-1, 0, 1, 0, 0, 3, 0]), [0, 3, 5], 1.0)
	var low := 0.0
	var long := 0.0
	var deep := 9.0
	var still := 0.0
	var last := 0.0
	for k in 240:
		var x := 0.0 if k < 30 else minf((k - 30) * 0.03, 0.45)
		var g := [Transform3D(Basis(), Vector3(x, 1.5, 0)), null, null, Transform3D(Basis(), Vector3(x + 0.2, 1.5, 0)), null, Transform3D(Basis(), Vector3(x + 0.2, 1.2, 0)), null]
		m.begin(Transform3D(), g, null, 1.0 / 60.0)
		var h: Transform3D = m.settle(1, g[0] * rest[1], g)
		m.finish()
		var tip: Vector3 = h * (rest[2] as Transform3D).origin
		long = maxf(long, absf(tip.distance_to(h.origin) - 0.2))
		deep = minf(deep, tip.distance_to(g[0] * Vector3(0, -0.2, -0.05)))
		last = tip.x - x
		if k < 30:
			still = maxf(still, absf(last))
		low = minf(low, last)
		if k == 239:
			var cuff := m.settle(4, g[0] * rest[4], g)
			expect((cuff.basis * Vector3.RIGHT).distance_to(Vector3.DOWN) < 0.01, "袖子指著手的方向")
	expect(still < 0.002 and low < -0.02 and absf(last) < 0.005, "頭髮靜止時不動，移動時落後 %.0f 公分，停下來回到原位" % (-low * 100.0))
	expect(long < 0.001 and deep > 0.119, "頭髮長度不變，也不會鑽進頭裡")
	sk.free()


## 男女的體格：同一個模型換人時肩寬、身高和著色器都跟著換，以前捏的人物不變。
func _test_gender() -> void:
	print("男女體格")
	var women: Array = Rules.Data.CARDS.filter(func(d: Dictionary) -> bool: return Look.of_card(d)["gender"] == "F")
	expect(women.size() == 12 and women.all(func(d: Dictionary) -> bool: return d.get("gender") == "F"), "內建的卡有 %d 位女生，都寫在資料裡" % women.size())
	var tall := {"M": INF, "F": 0.0}
	var count := {"M": 0, "F": 0}
	for t in 5:
		for n in range(1, 100):
			var l := Look.of(str(t), n)
			count[l["gender"]] += 1
			tall[l["gender"]] = minf(tall["M"], l["height"]) if l["gender"] == "M" else maxf(tall["F"], l["height"])
	expect(tall["F"] <= tall["M"], "女生都不比男生高")
	expect(count["F"] > 145 and count["F"] < 250, "對手球隊大約四成是女生（%d / 495）" % count["F"])
	var c := _character("pitcher", "")
	var wide := {}
	for g: String in ["", "M", "F", "M", ""]:
		c.card = Imports.card(_def("contact", "SR"))
		c.card["look"].erase("gender")
		if g != "":
			c.card["look"]["gender"] = g
		c.set_number("7")
		c.scale = Vector3.ONE
		c.apply_pose(Poses.waiting(2, 0.5))
		var w := _joint(c, "upperarm_l").distance_to(_joint(c, "upperarm_r"))
		expect(is_equal_approx(w, wide.get(g, w)), "換來換去之後「%s」的肩寬不變（%.1f 公分）" % [g, w * 100.0])
		wide[g] = w
		expect(c._body_mat.get_shader_parameter("gender") == {"": 0.0, "M": 1.0, "F": -1.0}[g], "球衣的輪廓跟著換")
	expect(wide["F"] < wide[""] - 0.02 and wide["M"] > wide[""], "男生肩膀比較寬、女生比較窄")
	c.free()


## 每種帽子、髮型、臉型都有網格，內建的球員也是。
func _test_anime() -> void:
	for kind: String in ["batter", "pitcher", "catcher"]:
		var c := Character.new()
		root.add_child(c)
		for h: Array in Imports.HAIRS:
			for f: Array in Imports.FACES:
				c.card = Imports.card(_def("contact", "SR"))
				c.card["look"]["hair"] = h[0]
				c.card["look"]["face"] = f[0]
				if c._face == null:
					c.setup(kind, COLORS, "7")
				else:
					c.set_number("7")
				expect(c._face.visible and c._face.mesh != null and c._face.mesh.get_blend_shape_count() == 5, "%s 的臉 %s 讀得到" % [kind, f[1]])
				expect(c._hair.visible and c._hair.mesh != null, "%s 的髮型 %s 讀得到" % [kind, h[1]])
		for mood: int in Character.Mood.values():
			c.set_mood(mood)
			expect(is_equal_approx(c._face.get_blend_shape_value(2), 1.0 if mood == Character.Mood.HAPPY else 0.0), "表情 %d 正確" % mood)
		for k: String in Imports.OPTIONS:
			for o: Array in Imports.OPTIONS[k]:
				c.card = Imports.card(_def("contact", "SR"))
				c.card["look"][k] = o[0]
				c.set_number("7")
				var got: Variant = c._look[k]
				if k == "mark":
					got = c._anime_mat.get_shader_parameter(k)
				expect(got == o[0], "%s：%s「%s」有套上去" % [kind, k, o[1]])
				if k == "glasses":
					expect((c._glasses.mesh == null) == (o[0] == 0), "眼鏡「%s」的網格正確" % o[1])
		for k: String in Imports.RANGES:
			var r: Array = Imports.RANGES[k]
			var seen := []
			for v: float in [r[0], r[1]]:
				c.card = Imports.card(_def("contact", "SR"))
				c.card["look"][k] = v
				c.set_number("7")
				seen.append(_slider_effect(c, k))
			expect(seen[0] != seen[1], "%s：滑桿「%s」兩端的樣子不一樣" % [kind, r[3]])
		c.card = {}
		c.set_number("8")
		expect(c._face.visible and c._face.mesh != null and c._hair.mesh != null, "一般球員也有自己的臉和頭髮")
		var built := Look.of_card({"id": "judge", "no": 99, "league": "US"})
		expect(built == Look.of_card({"id": "judge", "no": 99, "league": "US"}), "同一張卡每次都是同一張臉")
		c.free()


func _joint(c: Character, bone: String) -> Vector3:
	return c._sk.global_transform * c._sk.get_bone_global_pose(c._bone[bone]).origin


func _test_font() -> void:
	print("補字")
	var sheet := Image.create(Device.GLYPH * Device.GLYPH_COLUMNS, Device.GLYPH, false, Image.FORMAT_RGBA8)
	var font := Device.build_font(sheet, [0x7434, 0x3042])
	expect(font.has_char(0x7434) and font.has_char(0x3042) and not font.has_char(0x4E00), "做出來的字型只有要補的字")
	expect(font.get_string_size("琴あ", HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x > 30.0, "字寬正常")
