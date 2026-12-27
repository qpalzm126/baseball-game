extends RefCounted
## 投打心理戰，只做計算。
## 打擊：電腦投手照球數和前幾球配球，各球路的機率顯示給玩家猜；猜中或猜錯之後，投手這個打席會改變配球（wary）。
## 投球：電腦打者每一球鎖定一種球路（sit）。投到他等的球，他看得準、打得遠；投別的，他的時機和瞄準都變差。
## 球路的分類用 BattingExtras.Guess 和 GROUPS。

const Extras := preload("res://scripts/game/batting_extras.gd")
const Library := preload("res://scripts/physics/pitch_library.gd")

## 被猜中之後，投手這個打席那一類球的比重乘 CAUGHT（最低到 WARY_MIN）；
## 騙到打者之後，騙到人的那一類乘 REPEAT（最高到 WARY_MAX）。
const CAUGHT := 0.55
const WARY_MIN := 0.3
const REPEAT := 1.25
const WARY_MAX := 1.6

## 電腦打者有這個機率什麼都不等，單純看球打。
const SIT_NONE := 0.25
## 鎖定哪一類的比重：每一類基本 1，最近投過的每一球加 SIT_RECENT，上一球騙到他的那一類再加 SIT_FOOLED。
const SIT_RECENT := 0.6
const SIT_FOOLED := 2.0
## 被他等到：至少看穿這麼多（見 PitchPlan.read）、出棒機率加多少、力量乘多少。
const SIT_RIGHT_READ := 0.7
const SIT_RIGHT_SWING := 0.08
const SIT_RIGHT_POWER := 1.06
## 騙到他：時機誤差、瞄準誤差乘多少。
const SIT_WRONG_TIMING := 1.35
const SIT_WRONG_AIM := 1.25
## 各難度看得出打者在等什麼的機率。
const TELL := [1.0, 0.75, 0.5]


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


## 電腦打者鎖定哪一類的比重。families：這位投手有的類別，recent：玩家最近投的球種，fooled_by：上一球騙到他的類別（沒有傳 NONE）。
static func sit_weights(families: Array, recent: Array, fooled_by: int) -> Dictionary:
	var w := {}
	for f: int in families:
		w[f] = 1.0
	for k: String in recent:
		var f: int = Extras.GROUPS[k]
		if w.has(f):
			w[f] += SIT_RECENT
	if w.has(fooled_by):
		w[fooled_by] += SIT_FOOLED
	return w


## 電腦打者這一球等什麼。投手只有一類球的時候沒得猜，回傳 NONE。r_none、r：0–1 的亂數。
static func sit(families: Array, recent: Array, fooled_by: int, r_none: float, r: float) -> int:
	if families.size() < 2 or r_none < SIT_NONE:
		return Extras.Guess.NONE
	return pick(sit_weights(families, recent, fooled_by), r)


## 這位投手有哪幾類球，照 Guess 的順序。
static func families_of(keys: Array) -> Array:
	var out := []
	for k: String in keys:
		if not out.has(Extras.GROUPS[k]):
			out.append(Extras.GROUPS[k])
	out.sort()
	return out
