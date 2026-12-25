extends SceneTree
## 牌桌的測試：規則、九種規矩、對手的出牌、難度、獎金和存檔。執行：godot --headless --path godot -s res://tests/test_duel.gd

const Duel := preload("res://scripts/modes/duel.gd")
const DuelLog := preload("res://scripts/modes/duel_log.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const Staff := preload("res://scripts/cards/staff.gd")

var failures := 0
var rng := RandomNumberGenerator.new()


func expect(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		failures += 1


func _hold(v: float, league := "TW") -> Dictionary:
	return {"card": {"id": "x%d" % rng.randi(), "name": "測試", "league": league, "pos": ["C"], "bat": [v, v, v, v, v]}, "stats": [v, v, v, v, v]}


## 手牌固定的一局。
func _fixed(rival: String, mine: Array, theirs: Array) -> Duel:
	var d := Duel.new(rival, _pool(), rng)
	d.mine = mine
	d.theirs = theirs
	d.luck = [0, 0, 0, 0, 0]
	d.shown = {}
	return d


func _pool() -> Array:
	return Duel.Data.CARDS.map(func(c: Dictionary) -> Dictionary: return Duel.hold(c))


## 會想一下的玩家：贏得了就用最不可惜的一張，不然看哪張現在最值得出。
func _smart(d: Duel) -> Array:
	var best := [0, false]
	var top := -INF
	for i in d.mine.size():
		for cheer: bool in [false, true] if d.cheers > 0 else [false]:
			var v := 0.0
			if d.shown.is_empty():
				var x := d.value(d.mine[i], 1) + (Duel.CHEER if cheer else 0)
				v = (100.0 - x if d.reverse() else float(x)) * (0.8 + 0.2 * d.stake()) - d._later(d.mine[i]) * 0.6 - (14.0 if cheer else 0.0)
			else:
				v = d.compare(d.mine[i], d.shown, cheer)[2] * d.stake() * 40.0 - d._later(d.mine[i]) * 0.5 - (22.0 if cheer else 0.0)
			if v > top:
				top = v
				best = [i, cheer]
	return best


func _rate(id: String, pool: Array, smart: bool, games := 400) -> float:
	var won := 0
	for g in games:
		var d := Duel.new(id, pool, rng)
		while not d.over():
			var m: Array = _smart(d) if smart else [rng.randi() % d.mine.size(), rng.randf() < 0.3]
			d.play(m[0], m[1])
		won += int(d.result() > 0)
	return float(won) / games


func _init() -> void:
	rng.seed = 21
	var ladder := Duel.ladder()
	expect(ladder.size() == Staff.COACHES.size() and ladder.all(func(id: String) -> bool: return Duel.TABLES.has(id)), "每位教練都有牌桌規矩")
	var odd := []
	for id: String in ladder:
		for g in 60:
			var d := Duel.new(id, _pool(), rng)
			if d.mine.size() != 5 or d.theirs.size() != 5 or d.topics.size() != 5 or not d.topics.all(func(t: int) -> bool: return t in range(5)):
				odd.append(id)
			while not d.over():
				if d.i_lead() != d.shown.is_empty() or (not d.shown.is_empty() and not d.shown in d.theirs):
					odd.append(id + " 先後")
				d.play(rng.randi() % d.mine.size())
			var total := 0
			for i in 5:
				total += d.points_of(i)
			if d.score[0] + d.score[1] + d.carry != total or d.mine.size() + d.theirs.size() > 0:
				odd.append(id + " 分數")
			if not d.play(0).is_empty():
				odd.append(id + " 打完還能出")
			if (d.mvp().is_empty()) != (d.score[0] == 0):
				odd.append(id + " 立功")
	expect(odd.is_empty(), "每一局都打得完，分數對得起來 %s" % [odd])

	var d := _fixed("trucker", [_hold(60, "TW"), _hold(50, "TW"), _hold(70, "JP")], [_hold(60, "US"), _hold(52, "JP"), _hold(10, "JP")])
	d.round_no = 1
	d.played = [{"me": _hold(1, "JP"), "foe": _hold(1, "TW")}]
	expect(d.value(d.mine[2], 1) == 75 and d.value(d.mine[0], 1) == 60, "跟上一張同聯盟：默契 +5")
	expect(d.play(0)["winner"] == 0 and d.carry == 1 and d.stake() == 2, "平手：分數留到下一題")
	d = _fixed("math", [_hold(30), _hold(80)], [_hold(50, "US"), _hold(50, "US")])
	d.round_no = 2
	expect(d.compare(d.mine[0], d.theirs[0], false)[2] == 1 and d.compare(d.mine[1], d.theirs[0], false)[2] == -1, "數學老師：第三題數字小的贏")
	expect(d.compare(d.mine[1], d.theirs[0], true)[0] == 65, "比小的時候，加油是減")
	expect(Duel.new("chicken", _pool(), rng).cheers == 2 and Duel.new("gym", _pool(), rng).cheers == 1, "雞排店老闆：加油兩次")
	d = Duel.new("chicken", _pool(), rng)
	for i in 4:
		d.play(0, true)
	expect(d.cheers == 0 and d.played.filter(func(p: Dictionary) -> bool: return p["cheer"]).size() == 2, "加油用完就沒有了")
	expect(Duel.new("gym", _pool(), rng).topics.count(0) == 3, "健身房老闆：三題比力量")
	d = Duel.new("listener", _pool(), rng)
	expect(d.peeked in d.theirs and d.theirs.all(func(h: Dictionary) -> bool: return Duel._sum(h) <= Duel._sum(d.peeked)), "便利商店店員：最強的一張看得到")
	expect(range(5).all(func(i: int) -> bool: return Duel.new("gamer", _pool(), rng).i_lead(i)), "電競選手：每題都要先出")
	var t := Duel.new("temple", _pool(), rng)
	expect(t.luck.all(func(n: int) -> bool: return absi(n) == 1) and t.value(t.mine[0], t.luck[0]) == t.value(t.mine[0], -t.luck[0]) + 12, "廟公：抽中的一邊 +12")
	var cheap := {"card": Duel.Rules.card("genda"), "stats": [50, 50, 50, 50, 50]}
	var dear := {"card": Duel.Rules.card("judge"), "stats": [50, 50, 50, 50, 50]}
	d = Duel.new("actuary", _pool(), rng)
	expect(d.compare(cheap, dear, false)[0] == 50 + 2 * (Duel.Rules.cost_of(dear["card"]) - Duel.Rules.cost_of(cheap["card"])), "精算師：便宜的牌加分")

	# 難度：動腦有用，後面的對手比較難
	var r := Roster.new()
	r.auto_build()
	var starter := Duel.Rules.all_cards().filter(func(c: Dictionary) -> bool: return r.usable(c["id"])).map(func(c: Dictionary) -> Dictionary: return Duel.hold(c))
	var first := _rate("chicken", starter, true)
	var late := _rate("temple", starter, true)
	var blind := _rate("temple", starter, false)
	expect(first > 0.68 and first < 0.9, "一開始的球員對第一位：會想的玩家贏 %d%%" % roundi(first * 100))
	expect(late > 0.35 and late < 0.62 and late < first, "對廟公：會想的玩家贏 %d%%" % roundi(late * 100))
	expect(blind < late - 0.2, "亂出牌只贏 %d%%" % roundi(blind * 100))

	# 戰績、獎金、折扣
	var record := DuelLog.new()
	expect(ladder.filter(record.open).size() == 3, "一開始有三位可以挑戰")
	expect(record.price("chicken") == 150, "沒贏過：原價")
	var out := record.settle("chicken", 1, "A")
	expect(out["first"] and out["coins"] == 55 and record.price("chicken") == 105 and ladder.filter(record.open).size() == 4, "第一次贏：獎金、七折、多一位對手")
	expect(record.settle("chicken", 1, "A")["coins"] == 15 and record.settle("math", -1, "A")["coins"] == 0 and record.settle("math", 0, "A")["coins"] == 0, "輸和平手沒有獎金")
	record.settle("listener", 1, "A")
	expect(record.paid_left("A") == 0 and record.settle("chicken", 1, "A")["coins"] == 0, "一天三勝有獎金")
	expect(record.settle("math", 1, "A")["coins"] == 40, "獎金領完，第一次贏過的 40 幣還是有")
	expect(record.paid_left("B") == 3 and record.settle("chicken", 1, "B")["coins"] == 15 and record.paid_left("B") == 2, "隔天重新計算")
	r.duels = record
	r.save("user://duel_test.cfg")
	var again := Roster.new()
	again.load_from("user://duel_test.cfg")
	expect(again.duels.wins == record.wins and again.duels.losses == record.losses and again.duels.paid_left("B") == 2, "存檔再讀回來")
	var f := ConfigFile.new()
	f.load("user://duel_test.cfg")
	f.set_value("duel", "wins", {"math": 2, "x": 3, 4: 1, "gym": "a", "dance": -1})
	f.set_value("duel", "losses", 3)
	f.set_value("duel", "day", 7)
	f.set_value("duel", "paid", "no")
	f.save("user://duel_test.cfg")
	again = Roster.new()
	again.load_from("user://duel_test.cfg")
	expect(again.duels.wins == {"math": 2} and again.duels.losses.is_empty() and again.duels.paid_left("B") == 3, "壞掉的資料會被丟掉")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://duel_test.cfg"))
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)
