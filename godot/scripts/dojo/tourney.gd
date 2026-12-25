extends RefCounted
## 武林大會：十位對手，一位一位往上挑戰。每次比三個小遊戲，先贏兩個的獲勝。不碰場景。
## 對手的分數是固定的水準（target，跟小遊戲的評價同一把尺，1.0 = 滿分），比賽中照時間慢慢往上跳。

const Progress := preload("res://scripts/modes/progress.gd")
const Career := preload("res://scripts/modes/career.gd")

## best：擅長的小遊戲（一定會比到，而且水準高一點）。
const RIVALS := [
	{"name": "掃地小師弟", "title": "山門", "target": 0.22, "best": "chop", "reward": 30, "color": Color("a3a36b"), "say": "我只會掃地⋯⋯請手下留情！", "lose": "師兄好厲害，我去掃地了。"},
	{"name": "豆漿阿伯", "title": "早餐店", "target": 0.30, "best": "flies", "reward": 40, "color": Color("d6b98c"), "say": "店裡的蒼蠅都是我夾的。", "lose": "明天早餐算我的，加蛋。"},
	{"name": "赤狐快腿", "title": "赤狐隊", "target": 0.38, "best": "run", "reward": 50, "color": Color("ef4444"), "say": "跑山路？我每天跑三趟。", "lose": "一定是鞋帶鬆了。"},
	{"name": "閉眼禪師", "title": "瀑布寺", "target": 0.45, "best": "breath", "reward": 60, "color": Color("0e7490"), "say": "心靜，則球慢。", "lose": "善哉。我剛剛其實睡著了。"},
	{"name": "黑熊樵夫", "title": "黑熊隊", "target": 0.52, "best": "chop", "reward": 75, "color": Color("57534e"), "say": "樹看到我都自己倒下。", "lose": "你這斧頭哪裡買的？"},
	{"name": "綠隼飛鏢客", "title": "綠隼隊", "target": 0.60, "best": "shuriken", "reward": 90, "color": Color("16a34a"), "say": "百步之內，沒有我射不中的燈籠。", "lose": "風，是風的問題。"},
	{"name": "鼓王阿敲", "title": "應援團", "target": 0.67, "best": "dummy", "reward": 110, "color": Color("db2777"), "say": "全場的節奏都聽我的！", "lose": "你比我還準，來當鼓手吧。"},
	{"name": "影子忍者", "title": "無所屬", "target": 0.74, "best": "shuriken", "reward": 130, "color": Color("475569"), "say": "⋯⋯", "lose": "⋯⋯！"},
	{"name": "紫龍王牌", "title": "紫龍隊", "target": 0.81, "best": "breath", "reward": 160, "color": Color("7c3aed"), "say": "能站到我面前，算你有本事。", "lose": "下次球場上見，我會認真投。"},
	{"name": "武林盟主", "title": "你的師父", "target": 0.88, "best": "flies", "reward": 400, "color": Color("fbbf24"), "say": "徒兒，讓為師看看你學了多少。", "lose": "很好，從今天起換你掃地⋯⋯啊不，當盟主。"},
]
const BEST_EDGE := 0.05          # 擅長的項目多這麼多
const WINS := 2
const REMATCH := 15              # 打贏已經贏過的對手

var progress: Progress
var career: Career


func _init(p_progress: Progress, p_career: Career) -> void:
	progress = p_progress
	career = p_career


## 贏過幾位，也就是下一位對手的索引。
func beaten() -> int:
	return clampi(int(progress.file.get_value("dojo", "tourney", 0)), 0, RIVALS.size())


func can_face(i: int) -> bool:
	return i <= beaten() and i < RIVALS.size()


## 開始一場：{"rival"（索引）, "drills"（三個小遊戲 id）, "round", "score": [自己, 對手]}。
static func start(i: int, ids: Array, rng: RandomNumberGenerator) -> Dictionary:
	var pool := ids.filter(func(id: String) -> bool: return id != RIVALS[i]["best"])
	var drills: Array = [RIVALS[i]["best"]]
	for _n in 2:
		drills.append(pool.pop_at(rng.randi() % pool.size()))
	# 擅長的放第二場，前面先暖身
	drills = [drills[1], drills[0], drills[2]]
	return {"rival": i, "drills": drills, "round": 0, "score": [0, 0]}


static func target(run: Dictionary) -> float:
	var r: Dictionary = RIVALS[run["rival"]]
	return r["target"] + (BEST_EDGE if run["drills"][run["round"]] == r["best"] else 0.0)


static func over(run: Dictionary) -> bool:
	return run["score"].max() >= WINS


## 記一局的結果，同分算自己贏。回傳這局有沒有贏；打完就換下一局。
static func record(run: Dictionary, mine: float) -> bool:
	var won := mine >= target(run)
	run["score"][0 if won else 1] += 1
	run["round"] += 1
	return won


## 整場打完的獎勵。回傳 {"won", "first"（第一次贏這位）, "coins"}。
func finish(run: Dictionary) -> Dictionary:
	var won: bool = run["score"][0] >= WINS
	var first: bool = won and run["rival"] == beaten()
	var coins: int = 0 if not won else (int(RIVALS[run["rival"]]["reward"]) if first else REMATCH)
	if first:
		progress.file.set_value("dojo", "tourney", beaten() + 1)
	if won:
		career.add("duel")
	career.earn(coins)
	return {"won": won, "first": first, "coins": coins}
