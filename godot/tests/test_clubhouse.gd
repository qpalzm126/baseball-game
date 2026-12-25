extends SceneTree
## 休息室故事規則的測試。執行：godot --headless --path godot -s res://tests/test_clubhouse.gd

const Rules := preload("res://scripts/cards/card_rules.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const Clubhouse := preload("res://scripts/cards/clubhouse.gd")
const Quotes := preload("res://scripts/cards/quotes.gd")
const Data := preload("res://scripts/cards/clubhouse_data.gd")

var failures := 0
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 7
	_test_data()
	_test_quotes()
	_test_choose()
	_test_partner()
	_test_loyal()
	_test_flow()
	_test_tips()
	_test_guide()
	_test_save()
	_test_broken_saves()
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1


func _team() -> Roster:
	var r := Roster.new()
	r.auto_build()
	return r


func _test_data() -> void:
	print("故事資料")
	var bad := []
	var ids := []
	var kept := []
	for s: Dictionary in Data.STORIES:
		if s["id"] in ids or not s.has_all(["title", "text", "options"]) or s["options"].size() < 2:
			bad.append(s["id"])
		ids.append(s["id"])
		if s.get("two", false) != ("{b}" in s["text"]):
			bad.append(s["id"] + " 的 {b} 和 two 不一致")
		for o: Dictionary in s["options"]:
			for p: String in o["suits"] + o.get("hates", []):
				if not Data.PERSONALITIES.has(p) or (p in o["suits"] and p in o.get("hates", [])):
					bad.append(s["id"] + " 的個性寫錯 " + p)
			if not o.has_all(["name", "great", "ok"]) or o.has("bad") != o.has("hates"):
				bad.append("%s 的選項「%s」少了文字" % [s["id"], o.get("name", "")])
			if not s.get("two", false) and ("{b}" in str(o) or "mood_b" in str(o)):
				bad.append(s["id"] + " 沒有第二個人卻用到 b")
			for k: String in o.keys():
				if not k in ["name", "suits", "hates", "great", "ok", "bad", "cost", "fx"]:
					bad.append(s["id"] + " 不認得 " + k)
			var fx: Dictionary = o.get("fx", {})
			for k: String in fx:
				if not k in ["mood", "mood_b", "team", "points", "coins", "keep", "next"]:
					bad.append(s["id"] + " 不認得 " + k)
			if fx.has("keep") and not fx["keep"] in kept:
				kept.append(fx["keep"])
			if fx.has("next") and not Clubhouse.story_of(fx["next"]).get("chain", false):
				bad.append(s["id"] + " 接不到 " + fx["next"])
		for p: String in Data.PERSONALITIES:      # 每種個性都有喜歡的選項，而且不花錢也有不踩雷的選項
			if not s["options"].any(func(o: Dictionary) -> bool: return p in o["suits"]):
				bad.append("%s 沒有 %s 喜歡的選項" % [s["id"], p])
			if not s["options"].any(func(o: Dictionary) -> bool: return not p in o.get("hates", []) and not o.has("cost")):
				bad.append("%s 會讓 %s 無路可走" % [s["id"], p])
	expect(bad.is_empty(), "%d 個故事都寫對 %s" % [ids.size(), "\n         ".join(bad)])
	kept.sort()
	var want := Data.KEEPSAKES.keys()
	want.sort()
	expect(kept == want, "每件紀念品都有故事拿得到")
	expect(Rules.Data.CARDS.all(func(c: Dictionary) -> bool: return Data.PERSONALITIES.has(Data.PERSONALITY_OF.get(c["id"], ""))), "每張卡都有個性")


func _test_quotes() -> void:
	print("比賽中的台詞")
	var bad := []
	for p: String in Data.PERSONALITIES:
		for e: String in Quotes.CHANCE:
			for l: String in Quotes.LINES.get(p, {}).get(e, [""]):
				if l == "" or l.length() > 16:      # 特寫放得下兩行
					bad.append("%s %s %s" % [p, e, l])
	expect(bad.is_empty(), "每種個性、每種時機都有放得下的台詞 %s" % [bad])
	expect(Quotes.pick("peng", "hr", false, rng) in Quotes.LINES["shy"]["hr"] and Quotes.pick("peng", "hr", true, rng) in Quotes.LOYAL_HR, "死忠的全壘打台詞不一樣")


func _test_choose() -> void:
	print("選擇")
	var r := _team()
	var c := r.clubhouse
	c.story = {"id": "lunch", "a": "murakami", "b": "peng"}
	var out := c.choose(0, r.members(), rng)       # 吃貨：再買一塊
	expect(out["grade"] == "great" and out["trust"] == [0, 3] and out["level"] == 1 and out["learned"], "投其所好：交情 +3，升到點頭之交 %s" % [out])
	expect(r.growth.mood("murakami") == 1 and r.growth.mood("peng") == 1 and c.trust["peng"] == 1, "兩個人的調子都上升")
	expect(out["points"].size() == 1 and out["points"][0]["gained"] == 40, "交情升級送修煉點")
	expect("村上蔥隆" in out["text"] and not "{" in out["text"], "文字換成名字")
	expect(c.story.is_empty(), "故事結束了")
	c.story = {"id": "lunch", "a": "murakami", "b": "peng"}
	out = c.choose(2, r.members(), rng)
	expect(out["grade"] == "bad" and r.growth.mood("murakami") == 0 and not out["learned"] and out["trust"] == [3, 3], "踩雷：調子下滑，交情不變")
	c.story = {"id": "song2", "a": "peng", "b": ""}
	out = c.choose(0, r.members(), rng)
	expect(out["grade"] == "bad" and out["keep"] == "song" and c.win_coins() == Clubhouse.KEEP_COINS, "踩雷也拿得到紀念品")


func _test_partner() -> void:
	print("故事裡的另一位")
	var r := _team()
	var team := r.members()
	r.clubhouse.trust[team[1]] = 2
	r.clubhouse.story = {"id": "lunch", "a": team[0], "b": team[1]}
	var i := range(3).filter(func(n: int) -> bool: return n < Clubhouse.story_of("lunch")["options"].size() and Clubhouse.grade(Clubhouse.story_of("lunch")["options"][n], team[0]) != "bad")[0] as int
	var out := r.clubhouse.choose(i, team, rng)
	expect(out["level_b"] == 1 and out["points"].any(func(p: Dictionary) -> bool: return p["id"] == team[1] and p["gained"] > 0), "另一位升級也拿到修煉點")


func _test_loyal() -> void:
	print("死忠")
	var r := _team()
	r.growth.set_mood("peng", -2)
	r.clubhouse.trust = {"peng": 12}
	r.clubhouse.story = {"id": "umbrella", "a": "peng", "b": "kao"}
	expect(r.clubhouse.choose(0, r.members(), rng)["level"] == 3 and r.growth.mood("peng") == 0, "死忠的調子馬上回到普通")
	r.growth.set_mood("peng", -2)
	expect(r.growth.mood("peng") == 0, "之後也不會低於普通")
	r.growth.set_mood("kao", -2)
	expect(r.growth.mood("kao") == -2, "其他人照舊")


func _test_flow() -> void:
	print("故事的節奏")
	var r := _team()
	var c := r.clubhouse
	expect(not c.invite("peng", r.members(), rng), "沒打過比賽不能邀約")
	var told := 0
	var gap := 0
	var worst := 0
	var twice := false
	var games_all := 0
	for g in 400:
		c.after_match(r.members(), g % 2 == 0, rng)
		if c.story.is_empty():
			gap += 1
			worst = maxi(worst, gap)
			continue
		gap = 0
		told += 1
		var s := Clubhouse.story_of(c.story["id"])
		if s.has("when") and s["when"] != ("won" if g % 2 == 0 else "lost"):
			failures += 1
		if s.get("two", false) and (c.story["b"] == "" or c.story["b"] == c.story["a"]):
			failures += 1
		var out := c.choose(rng.randi() % s["options"].size(), r.members(), rng)
		twice = twice or (out["keep"] != "" and c.keepsakes.count(out["keep"]) > 1)
		if c.keepsakes.size() == Data.KEEPSAKES.size() and games_all == 0:
			games_all = g + 1
	expect(worst <= Clubhouse.QUIET_MAX and told < 180, "不會每場都有故事，也不會太久沒有（400 場 %d 則，最久隔 %d 場）" % [told, worst])
	expect(games_all > 0 and not twice and c.pending.is_empty(), "紀念品 %d 場收齊，不會重複" % games_all)
	expect(c.invites == Clubhouse.MAX_INVITES, "邀約最多存 %d 次" % Clubhouse.MAX_INVITES)
	var lead: String = r.members()[0]
	expect(c.invite(lead, r.members(), rng) and c.story["a"] == lead and c.invites == Clubhouse.MAX_INVITES - 1, "約出去的人就是主角")
	expect(not c.invite(lead, r.members(), rng), "故事還沒說完不能再約")
	c.after_match([], true, rng)
	expect(true, "沒有陣容也不會壞")


func _test_tips() -> void:
	print("下一步提示")
	var r := _team()
	r.played = Roster.Guide.VETERAN
	expect(r.tips(9999).is_empty(), "剛開始沒有提示")
	r.clubhouse.invites = 2
	r.growth.set_mood("peng", -2)
	for i in 5:
		r.growth.practice("kao", "bat", i, 99999)
	var kinds := func(coins: int) -> Array: return r.tips(coins).map(func(t: Dictionary) -> String: return t["kind"])
	expect(kinds.call(9999) == ["awaken", "invite", "treat"], "覺醒最重要，再來是邀約和雞排 %s" % [kinds.call(9999)])
	expect(kinds.call(0) == ["invite"], "沒錢就不提要花錢的")
	r.clubhouse.story = {"id": "cat", "a": "peng", "b": ""}
	expect(kinds.call(0) == ["story"], "有故事在等時先聽故事")


func _test_guide() -> void:
	print("逐步開放")
	var r := _team()
	expect(["growth", "clubhouse", "bond", "album", "staff"].all(func(k: String) -> bool: return not r.unlocked(k)), "新玩家一開始都還沒開放")
	r.growth.set_mood("peng", -2)
	expect(r.tips(9999).is_empty(), "還沒開放的系統不提示")
	var got := []
	for i in 8:
		got.append(r.finish_match(true, rng).get("key", ""))
		if i == 0:
			expect(r.clubhouse.story.is_empty() and r.clubhouse.invites == 0, "休息室開放前沒有故事")
		if i == 1:
			expect(not r.clubhouse.story.is_empty(), "開放的那一場一定有故事")
	expect(got == ["growth", "clubhouse", "bond", "album", "", "staff", "", ""], "一場最多介紹一個 %s" % [got])
	r.save("user://guide_test.cfg")
	var b := Roster.new()
	b.load_from("user://guide_test.cfg")
	expect(b.played == 8, "場數有存檔")
	var f := ConfigFile.new()
	f.load("user://guide_test.cfg")
	f.erase_section_key("team", "played")
	f.save("user://guide_test.cfg")
	b = Roster.new()
	b.load_from("user://guide_test.cfg")
	expect(b.unlocked("staff"), "舊存檔全部開放")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://guide_test.cfg"))


func _test_save() -> void:
	print("存檔")
	var r := _team()
	r.clubhouse.trust = {"peng": 13}
	r.clubhouse.met = {"peng": true}
	r.clubhouse.keepsakes = ["cat"]
	r.clubhouse.story = {"id": "rivalry", "a": "peng", "b": "kao"}
	r.clubhouse.pending = [{"id": "fan2", "a": "kao", "wait": 1}]
	r.clubhouse.invites = 2
	r.save("user://club_test.cfg")
	var b := Roster.new()
	b.load_from("user://club_test.cfg")
	expect(["trust", "met", "keepsakes", "story", "pending", "invites"].all(func(k: String) -> bool: return b.clubhouse.get(k) == r.clubhouse.get(k)), "存檔再讀回來一樣")
	expect(b.growth.loyal.has("peng"), "死忠的效果也還在")
	var f := ConfigFile.new()
	f.load("user://club_test.cfg")
	f.set_value("clubhouse", "story", {"id": "rivalry", "a": "peng", "b": "nobody"})
	f.set_value("clubhouse", "pending", ["x", {"id": "nope", "a": "peng", "wait": 0}])
	f.set_value("clubhouse", "trust", {"nobody": 5, "peng": "x"})
	f.set_value("clubhouse", "keepsakes", "cat")
	f.set_value("clubhouse", "invites", 99)
	f.save("user://club_test.cfg")
	b = Roster.new()
	b.load_from("user://club_test.cfg")
	expect(b.clubhouse.story.is_empty() and b.clubhouse.pending.is_empty() and b.clubhouse.trust.is_empty() and b.clubhouse.keepsakes.is_empty() and b.clubhouse.invites == 3, "壞掉的資料會被丟掉")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://club_test.cfg"))


## 每一格資料輪流換成格式不對的東西，讀檔後還是要能正常排出陣容。
func _test_broken_saves() -> void:
	print("壞掉的存檔")
	var path := "user://broken_test.cfg"
	var r := _team()
	r.add_custom({"id": "my_2", "name": "測試", "no": 1, "league": "TW", "note": "", "bat": [50, 50, 50, 50, 50], "pos": ["LF"], "side": 1})
	expect(r.next_custom_id() == "my_3" and not Rules.is_custom("my_1"), "新的自創球員不會用到別人的號碼")
	for i in 9:
		r.finish_match(true, rng)
	r.staff.hire("chicken")
	r.save(path)
	var clean := ConfigFile.new()
	clean.load(path)
	var id: String = r.members()[0]
	var bad := []
	for section: String in clean.get_sections():
		for key: String in clean.get_section_keys(section):
			for junk: Variant in [null, 7, -3, 1.5, "x", [], [null, 3, "x", {}], {}, {id: "x", "nobody": 3, 5: []}, {id: {"bat": "x", "pit": [1]}}, true]:
				var f := ConfigFile.new()
				f.load(path)
				f.set_value(section, key, junk)
				f.save("user://broken_one.cfg")
				var b := Roster.new()
				b.load_from("user://broken_one.cfg")
				b.tips(9999)
				b.finish_match(false, rng)
				if b.owned.size() < Roster.new().owned.size() or (not key in ["slots", "custom"] and b.slots != r.slots):
					bad.append("%s/%s = %s" % [section, key, junk])
	expect(bad.is_empty(), "都讀得進來 %s" % [bad])
	Rules.set_custom([])
	for p: String in [path, "user://broken_one.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
