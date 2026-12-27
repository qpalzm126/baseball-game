extends RefCounted
## 投打心理戰，只做計算。
## 打擊：電腦投手照球數和前幾球配球，各球路的機率顯示給玩家猜；猜中或猜錯之後，投手這個打席會改變配球（wary）。
## 投球：電腦打者每一球鎖定一種球路（sit）。投到他等的球，他看得準、打得遠；投別的，他的時機和瞄準都變差。
## 他等每一類的機率會顯示給玩家（sit_odds），實際等哪一類照這個機率抽，所以看得到傾向、看不到答案。
## 等錯的時候看得出來：等速球的人遇到慢的球會太早出棒，等慢球的人遇到速球會太晚，好球也比較會站著看。
## 球路的分類用 BattingExtras.Guess 和 GROUPS。

const Extras := preload("res://scripts/game/batting_extras.gd")
const Library := preload("res://scripts/physics/pitch_library.gd")

## 被猜中之後，投手這個打席那一類球的比重乘 CAUGHT（最低到 WARY_MIN）；
## 騙到打者之後，騙到人的那一類乘 REPEAT（最高到 WARY_MAX）。
const CAUGHT := 0.55
const WARY_MIN := 0.3
const REPEAT := 1.25
const WARY_MAX := 1.6

## 電腦打者有這個機率什麼都不等，單純看球打；兩好球時要護好球帶，更常不等。
const SIT_NONE := 0.25
const SIT_NONE_TWO_STRIKES := 0.5
## 等哪一類的比重：每一類基本 1，最近投過的每一球加 SIT_RECENT；
## 上一球等的那一類加 固執 × SIT_KEEP，上一球騙到他的那一類加 (1 − 固執) × SIT_ADJUST。
const SIT_RECENT := 0.6
const SIT_KEEP := 2.5
const SIT_ADJUST := 3.0
## 每位打者有多固執（0–1），見 stubborn()。
const STUBBORN_MIN := 0.35
const STUBBORN_MAX := 0.85
## 被他等到：至少看穿這麼多（見 PitchPlan.read）、出棒機率加多少、力量乘多少。
const SIT_RIGHT_READ := 0.7
const SIT_RIGHT_SWING := 0.08
const SIT_RIGHT_POWER := 1.06
## 騙到他：時機誤差、瞄準誤差乘多少；好球帶內的出棒機率減多少（兩好球除外）；
## 等速球卻來慢的會早 SIT_OFF_TIMING 秒，等慢的卻來速球會晚這麼多。
const SIT_WRONG_TIMING := 1.15
const SIT_WRONG_AIM := 1.25
const SIT_WRONG_TAKE := 0.15
const SIT_OFF_TIMING := 0.030


## 電腦投手這一球各球種的比重：落後時多投速球搶好球，兩好球時多用變化球誘打，同一種球不連投三顆。
## recent：這位投手前幾球的球種，舊的在前。wary：Guess → 倍率，沒有的當 1。
static func cpu_weights(balls: int, strikes: int, recent: Array, wary := {}) -> Dictionary:
	var w := {}
	for k: String in Library.PITCHES:
		w[k] = float(Library.PITCHES[k]["weight"])
	if balls > strikes:
		w["FF"] *= 1.6
		w["SI"] *= 1.4
		w["CU"] *= 0.5
	elif strikes == 2:
		w["SL"] *= 1.7
		w["CU"] *= 1.6
		w["CH"] *= 1.4
		w["FF"] *= 0.8
	var n := recent.size()
	if n >= 2 and recent[n - 1] == recent[n - 2]:
		w[recent[n - 1]] *= 0.1
	if n >= 1 and recent[n - 1] in ["FF", "SI"]:
		w["CH"] *= 1.5
	for k: String in w:
		w[k] *= float(wary.get(Extras.GROUPS[k], 1.0))
	return w


## 各類球路的機率，索引是 Extras.Guess（NONE 那一格是 0）。
static func family_odds(weights: Dictionary) -> PackedFloat32Array:
	var odds := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var total := 0.0
	for k: String in weights:
		odds[Extras.GROUPS[k]] += float(weights[k])
		total += float(weights[k])
	for i in odds.size():
		odds[i] /= maxf(total, 0.0001)
	return odds


## 照比重抽一個。r：0–1 的亂數。
static func pick(weights: Dictionary, r: float) -> Variant:
	var total := 0.0
	for k: Variant in weights:
		total += float(weights[k])
	var left := r * total
	var last: Variant = null
	for k: Variant in weights:
		if float(weights[k]) <= 0.0:
			continue
		last = k
		left -= float(weights[k])
		if left < 0.0:
			return k
	return last


## 這一球投完，投手調整配球。guess：玩家猜的（NONE 不動），thrown：實際投的那一類。
static func adapt(wary: Dictionary, guess: int, thrown: int) -> void:
	if guess == Extras.Guess.NONE:
		return
	var now := float(wary.get(thrown, 1.0))
	wary[thrown] = maxf(WARY_MIN, now * CAUGHT) if guess == thrown else minf(WARY_MAX, now * REPEAT)


## 打者有多固執，同一個 key 永遠一樣。
static func stubborn(key: String) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key + "/sit")
	return rng.randf_range(STUBBORN_MIN, STUBBORN_MAX)


## 電腦打者這一球等各類球路的機率，索引是 Extras.Guess（NONE 那一格是不等球的機率）。
## 投手只有一類球的時候沒得猜，NONE 是 1。
## prev：上一球等的，打席第一球傳 -1。fooled_by：上一球騙到他的類別（沒有傳 NONE）。recent：玩家最近投的球種。
static func sit_odds(prev: int, families: Array, recent: Array, fooled_by: int, strikes: int, stubbornness: float) -> PackedFloat32Array:
	var odds := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
	if families.size() < 2:
		return odds
	var w := {}
	for f: int in families:
		w[f] = 1.0
	for k: String in recent:
		var f: int = Extras.GROUPS[k]
		if w.has(f):
			w[f] += SIT_RECENT
	if w.has(prev):
		w[prev] += stubbornness * SIT_KEEP
	if w.has(fooled_by):
		w[fooled_by] += (1.0 - stubbornness) * SIT_ADJUST
	var total := 0.0
	for f: int in w:
		total += float(w[f])
	odds[Extras.Guess.NONE] = SIT_NONE_TWO_STRIKES if strikes >= 2 else SIT_NONE
	for f: int in w:
		odds[f] = float(w[f]) / total * (1.0 - odds[Extras.Guess.NONE])
	return odds


## 照機率抽這一球等什麼。r：0–1 的亂數。
static func sit(odds: PackedFloat32Array, r: float) -> int:
	var left := r
	for i in odds.size():
		left -= odds[i]
		if left < 0.0:
			return i
	return Extras.Guess.NONE


## 等錯球路時出棒會早幾秒（負的是晚）。等對或沒在等是 0。
static func off_timing(sitting: int, thrown: int) -> float:
	if sitting == Extras.Guess.NONE or sitting == thrown:
		return 0.0
	if sitting == Extras.Guess.FAST:
		return SIT_OFF_TIMING
	return -SIT_OFF_TIMING if thrown == Extras.Guess.FAST else 0.0


## 這位投手有哪幾類球，照 Guess 的順序。
static func families_of(keys: Array) -> Array:
	var out := []
	for k: String in keys:
		if not out.has(Extras.GROUPS[k]):
			out.append(Extras.GROUPS[k])
	out.sort()
	return out
