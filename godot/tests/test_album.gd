extends SceneTree
## 球員圖鑑規則的測試。執行：godot --headless --path godot -s res://tests/test_album.gd

const Rules := preload("res://scripts/cards/card_rules.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const Album := preload("res://scripts/cards/album.gd")

var failures := 0


func _init() -> void:
	var cards: Array = Rules.Data.CARDS
	expect(int(Album.RANKS[-1][0]) == cards.size() * 3, "最高級剛好是全部的印章")
	for s: Dictionary in Album.SETS:
		var n := Album.set_cards(s).size()
		expect(n >= 3, "「%s」有 %d 張" % [s["name"], n])
	var r := Roster.new()
	expect(Album.total(r) == r.owned.size() and Album.rank(r) == 0 and Album.claimable(r).is_empty(), "新玩家只有收藏的章（%d 個），沒有獎勵可領" % Album.total(r))
	r.growth.career = {"peng": {"bat": {"game": 5}}, "judge": {"bat": {"game": 9}}}
	r.clubhouse.trust = {"peng": 7}
	expect(Album.stamps(r, "peng") == [true, true, true], "收藏、出賽、麻吉三個章")
	expect(Album.stamps(r, "judge") == [false, false, false], "沒收藏到的卡借來用不算")
	for id: String in Album.set_cards(Album.SETS[3]):
		r.unlock(id)
	expect("set_ssr" in Album.claimable(r), "湊齊一組可以領獎")
	expect(Album.claim(r, "set_ssr") == 400 and Album.claim(r, "set_ssr") == 0, "只能領一次")
	expect(Album.claim(r, "set_tw") == 0 and Album.claim(r, "nope") == 0, "沒湊齊不能領")
	expect(Album.rank(r) == 1 and is_equal_approx(Album.practice_mult(r), 1.05), "%d 個章升到 Lv 1，修煉點 +5%%" % Album.total(r))
	r.save("user://album_test.cfg")
	var b := Roster.new()
	b.load_from("user://album_test.cfg")
	expect(b.album_claimed == ["set_ssr"] and Album.total(b) == Album.total(r), "存檔再讀回來一樣")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://album_test.cfg"))
	for c: Dictionary in cards:
		r.unlock(c["id"])
		r.clubhouse.trust[c["id"]] = 99
		r.growth.career[c["id"]] = {"pit" if c.has("pit") else "bat": {"game": 5}}
	expect(Album.rank(r) == Album.RANKS.size() and Album.claimable(r).size() == Album.RANKS.size() + Album.SETS.size() - 1, "全部收齊，每一級和每一組都能領")
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1
