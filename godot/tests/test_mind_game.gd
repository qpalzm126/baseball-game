extends SceneTree
## 投打心理戰的測試。執行：godot --headless --path godot -s res://tests/test_mind_game.gd

const MindGame := preload("res://scripts/sim/mind_game.gd")
const Extras := preload("res://scripts/game/batting_extras.gd")
const G := Extras.Guess

var failures := 0


func _init() -> void:
	_test_odds()
	_test_adapt()
	_test_sit()
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1


func _odds(balls: int, strikes: int, recent := [], wary := {}) -> PackedFloat32Array:
	return MindGame.family_odds(MindGame.cpu_weights(balls, strikes, recent, wary))


func _test_odds() -> void:
	print("投手的配球機率")
	var even := _odds(0, 0)
	expect(is_equal_approx(even[G.FAST] + even[G.BREAKING] + even[G.CHANGE], 1.0) and even[G.NONE] == 0.0, "三類加起來是 100%")
	expect(_odds(3, 0)[G.FAST] > even[G.FAST], "球數落後多投速球")
	expect(_odds(0, 2)[G.FAST] < even[G.FAST], "兩好球少投速球")
	expect(_odds(0, 0, ["FF"])[G.CHANGE] > even[G.CHANGE], "投完速球多配變速球")
	var weights := MindGame.cpu_weights(1, 1, ["SL", "SL"])
	expect(weights["SL"] < MindGame.cpu_weights(1, 1, ["SL"])["SL"] * 0.2, "同一種球不太會連投三顆")
	var counts := {G.FAST: 0, G.BREAKING: 0, G.CHANGE: 0}
	var w := MindGame.cpu_weights(0, 2, [])
	for i in 4000:
		counts[Extras.GROUPS[MindGame.pick(w, (i + 0.5) / 4000.0)]] += 1
	var shown := MindGame.family_odds(w)
	var honest := true
	for f: int in counts:
		honest = honest and absf(counts[f] / 4000.0 - shown[f]) < 0.01
	expect(honest, "實際投出來的比例跟顯示的機率一樣")
	expect(MindGame.pick({"a": 0.0, "b": 1.0}, 0.0) == "b" and MindGame.pick({"a": 1.0, "b": 0.0}, 0.9999) == "a", "比重是 0 的不會被抽到")


func _test_adapt() -> void:
	print("投手會調整")
	var wary := {}
	MindGame.adapt(wary, G.NONE, G.FAST)
	expect(wary.is_empty(), "沒猜，投手不變")
	var before := _odds(0, 0)
	MindGame.adapt(wary, G.FAST, G.FAST)
	var after := _odds(0, 0, [], wary)
	expect(after[G.FAST] < before[G.FAST] and after[G.BREAKING] > before[G.BREAKING], "速球被猜中，下一球少投速球")
	for i in 20:
		MindGame.adapt(wary, G.FAST, G.FAST)
	expect(is_equal_approx(wary[G.FAST], MindGame.WARY_MIN) and _odds(0, 0, [], wary)[G.FAST] > 0.1, "一直被猜中也不會完全不投")
	wary = {}
	MindGame.adapt(wary, G.FAST, G.BREAKING)
	expect(_odds(0, 0, [], wary)[G.BREAKING] > before[G.BREAKING], "用變化球騙到人，下一球多投變化球")
	for i in 20:
		MindGame.adapt(wary, G.FAST, G.BREAKING)
	expect(is_equal_approx(wary[G.BREAKING], MindGame.WARY_MAX), "多投有上限")
	expect(Extras.reward(0.15)[0] > Extras.reward(0.4)[0] and Extras.reward(0.4)[0] > Extras.reward(0.7)[0], "越少見的球路猜中獎勵越大")
	expect(Extras.reward(0.0) == Extras.reward(0.1) and Extras.reward(0.9) == Extras.reward(1.0), "獎勵有上下限")


func _test_sit() -> void:
	print("電腦打者等球的機率")
	var all := MindGame.families_of(["FF", "SL", "CH", "SI"])
	expect(all == [G.FAST, G.BREAKING, G.CHANGE], "投手有哪幾類球")
	var fresh := MindGame.sit_odds(-1, all, [], G.NONE, 0, 0.6)
	expect(is_equal_approx(fresh[0] + fresh[1] + fresh[2] + fresh[3], 1.0) and is_equal_approx(fresh[G.NONE], MindGame.SIT_NONE), "機率加起來是 100%，其中一部分是不等球")
	expect(is_equal_approx(fresh[G.FAST], fresh[G.CHANGE]), "還沒看過球時每一類一樣可能")
	expect(MindGame.sit_odds(-1, MindGame.families_of(["FF", "SI"]), ["FF"], G.NONE, 0, 0.6)[G.NONE] == 1.0, "投手只有一類球就沒得等")
	var heavy := MindGame.sit_odds(-1, all, ["FF", "FF", "SI", "FF", "SL"], G.NONE, 0, 0.6)
	expect(heavy[G.FAST] > heavy[G.BREAKING] and heavy[G.BREAKING] > heavy[G.CHANGE], "常投的那一類他比較會等")
	expect(MindGame.sit_odds(-1, [G.FAST, G.BREAKING], ["CH"], G.CHANGE, 0, 0.6)[G.CHANGE] == 0.0, "不會等投手沒有的球")
	expect(MindGame.sit_odds(G.FAST, all, [], G.NONE, 2, 0.6)[G.NONE] > fresh[G.NONE], "兩好球比較常不等，改成護好球帶")

	print("固執與調整")
	var stay := MindGame.sit_odds(G.FAST, all, [], G.CHANGE, 1, MindGame.STUBBORN_MAX)
	var move := MindGame.sit_odds(G.FAST, all, [], G.CHANGE, 1, MindGame.STUBBORN_MIN)
	expect(stay[G.FAST] > stay[G.CHANGE] and move[G.CHANGE] > move[G.FAST], "固執的人被騙了還是偏向原本的，不固執的人偏向剛剛騙到他的")
	var surest := 0.0
	for prev: int in [G.FAST, G.BREAKING, G.CHANGE]:
		for fooled: int in [G.NONE, G.FAST, G.BREAKING, G.CHANGE]:
			for st: float in [MindGame.STUBBORN_MIN, MindGame.STUBBORN_MAX]:
				var o := MindGame.sit_odds(prev, all, ["FF", "FF", "FF", "FF", "FF", "FF", "FF", "FF"], fooled, 0, st)
				surest = maxf(surest, maxf(o[1], maxf(o[2], o[3])))
	expect(surest < 0.7, "再怎麼明顯也不會有把握（最高 %d%%）" % roundi(surest * 100.0))
	var a := MindGame.stubborn("鯨魚/3")
	expect(a == MindGame.stubborn("鯨魚/3") and a >= MindGame.STUBBORN_MIN and a <= MindGame.STUBBORN_MAX, "同一位打者的固執程度每次都一樣")

	print("照機率抽")
	var odds := MindGame.sit_odds(G.FAST, all, ["FF", "SL"], G.BREAKING, 1, 0.5)
	var n := [0.0, 0.0, 0.0, 0.0]
	for i in 4000:
		n[MindGame.sit(odds, (i + 0.5) / 4000.0)] += 1.0 / 4000.0
	var honest := true
	for i in 4:
		honest = honest and absf(n[i] - odds[i]) < 0.01
	expect(honest, "實際等的比例跟顯示的機率一樣")

	print("線索：出棒時機")
	expect(MindGame.off_timing(G.FAST, G.CHANGE) > 0.0 and MindGame.off_timing(G.FAST, G.BREAKING) > 0.0, "等速球遇到慢的球會太早")
	expect(MindGame.off_timing(G.CHANGE, G.FAST) < 0.0 and MindGame.off_timing(G.BREAKING, G.FAST) < 0.0, "等慢的球遇到速球會太晚")
	expect(MindGame.off_timing(G.FAST, G.FAST) == 0.0 and MindGame.off_timing(G.NONE, G.FAST) == 0.0 and MindGame.off_timing(G.BREAKING, G.CHANGE) == 0.0, "等對、沒在等、兩種慢球之間不偏")
