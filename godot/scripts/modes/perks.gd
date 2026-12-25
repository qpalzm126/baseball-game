extends RefCounted
## 闖關模式的強化。每過一關從三個裡面挑一個，同一個可以疊加到 max 次。要加強化只動這個檔案。
##
## mul：乘在倍率上（疊加時連乘）；add：加在規則上。key 由 main.gd 的 _rule() 使用：
##   bat_power、bat_contact、run_speed（打擊）；pitch_velo、pitch_miss、pitch_spin、pitch_ev、meter、momentum（投球）；
##   field_range、field_dive（守備）；cpu_velo、cpu_steal（對手）；
##   strikes_bat／strikes_pit（自己／對手幾好球三振的加減）、balls_bat（幾壞球保送的加減）、
##   hr_bonus（全壘打多得幾分）、ghost（自己的半局開始時一壘先有人，2 = 二壘）、head_start（開賽先得幾分）、
##   crit（擊球爆擊的機率）、rally（每支連續安打加多少力量）、behind（落後時的力量與接觸加成）、choices（強化多一個選項）。

const LIST := [
	{"id": "power", "name": "鉛棒訓練", "icon": "力", "tier": 0, "max": 5, "desc": "擊球初速 +2.5%", "mul": {"bat_power": 1.025}},
	{"id": "contact", "name": "大號球棒", "icon": "棒", "tier": 0, "max": 5, "desc": "碰得到球的範圍 +12%", "mul": {"bat_contact": 1.12}},
	{"id": "slow", "name": "看球像西瓜", "icon": "瓜", "tier": 0, "max": 3, "desc": "對手投手的球速 -4%", "mul": {"cpu_velo": 0.96}},
	{"id": "spikes", "name": "噴射釘鞋", "icon": "鞋", "tier": 0, "max": 3, "desc": "全隊跑壘速度 +2%，盜壘也更容易", "mul": {"run_speed": 1.02}},
	{"id": "velo", "name": "火箭手臂", "icon": "速", "tier": 0, "max": 4, "desc": "自己投手的球速 +2.5%", "mul": {"pitch_velo": 1.025}},
	{"id": "control", "name": "雷射導引", "icon": "準", "tier": 0, "max": 3, "desc": "控球誤差 -25%", "mul": {"pitch_miss": 0.75}},
	{"id": "spin", "name": "魔球握法", "icon": "旋", "tier": 0, "max": 3, "desc": "變化球的位移 +18%", "mul": {"pitch_spin": 1.18}},
	{"id": "jam", "name": "軟木塞詛咒", "icon": "咒", "tier": 0, "max": 4, "desc": "對手的擊球初速 -2.5%", "mul": {"pitch_ev": 0.975}},
	{"id": "glove", "name": "磁鐵手套", "icon": "套", "tier": 0, "max": 3, "desc": "野手跑得更快，飛撲接到的機率 +15%", "mul": {"field_range": 1.03}, "add": {"field_dive": 0.15}},
	{"id": "crit", "name": "爆擊", "icon": "爆", "tier": 1, "max": 3, "desc": "打到球時有 20% 機率爆擊：初速 +10%", "add": {"crit": 0.2}},
	{"id": "rally", "name": "連鎖反應", "icon": "鏈", "tier": 1, "max": 2, "desc": "每支連續安打讓力量 +2.5%，出局才歸零", "add": {"rally": 0.025}},
	{"id": "ghost", "name": "幽靈跑者", "icon": "靈", "tier": 1, "max": 2, "desc": "每次輪到你打擊，一壘先站一個人（第二張升級成二壘）", "add": {"ghost": 1.0}},
	{"id": "lead", "name": "先馳得點", "icon": "先", "tier": 1, "max": 2, "desc": "每場比賽開打前先得 1 分", "add": {"head_start": 1.0}},
	{"id": "behind", "name": "背水一戰", "icon": "逆", "tier": 1, "max": 2, "desc": "落後時，力量 +4%、擊球範圍 +15%", "add": {"behind": 1.0}},
	{"id": "meter", "name": "慢動作時機條", "icon": "時", "tier": 1, "max": 1, "desc": "投球時機條的綠色區放寬一半", "mul": {"meter": 1.5}},
	{"id": "aura", "name": "氣勢如虹", "icon": "氣", "tier": 1, "max": 2, "desc": "投手的氣勢累積快一半，更常投必殺球", "mul": {"momentum": 1.5}},
	{"id": "clover", "name": "四葉草", "icon": "草", "tier": 1, "max": 1, "desc": "之後每次多一個強化可以選", "add": {"choices": 1.0}},
	{"id": "heart", "name": "補血針", "icon": "♥", "tier": 1, "max": 9, "desc": "生命 +1（最多 3）"},
	{"id": "homer", "name": "加分全壘打", "icon": "轟", "tier": 2, "max": 2, "desc": "你的每支全壘打多得 1 分", "add": {"hr_bonus": 1.0}},
	{"id": "four", "name": "第四個好球", "icon": "四", "tier": 2, "max": 1, "desc": "你的打者四好球才三振", "add": {"strikes_bat": 1.0}},
	{"id": "walk", "name": "三壞保送", "icon": "保", "tier": 2, "max": 1, "desc": "你的打者三壞球就保送", "add": {"balls_bat": -1.0}},
	{"id": "two", "name": "兩好球三振", "icon": "振", "tier": 2, "max": 1, "desc": "對手的打者兩好球就三振", "add": {"strikes_pit": -1.0}},
]
const TIERS := [
	{"name": "普通", "color": Color("60a5fa"), "weight": 6.0},
	{"name": "稀有", "color": Color("a855f7"), "weight": 3.0},
	{"name": "傳說", "color": Color("f5b82e"), "weight": 1.0},
]


static func perk(id: String) -> Dictionary:
	for p: Dictionary in LIST:
		if p["id"] == id:
			return p
	return {}


## 手上的強化（id → 張數）加總成規則。
static func rules_of(owned: Dictionary) -> Dictionary:
	var out := {}
	for id: String in owned:
		var p := perk(id)
		for _i in int(owned[id]):
			for k: String in p.get("mul", {}):
				out[k] = float(out.get(k, 1.0)) * float(p["mul"][k])
			for k: String in p.get("add", {}):
				out[k] = float(out.get(k, 0.0)) + float(p["add"][k])
	return out


## 抽 n 個還沒疊滿、互不重複的強化。luck 越高越容易出稀有以上。
static func draw(owned: Dictionary, n: int, luck: float, hearts: int, rng: RandomNumberGenerator) -> Array:
	var pool := LIST.filter(func(p: Dictionary) -> bool:
		return int(owned.get(p["id"], 0)) < int(p["max"]) and not (p["id"] == "heart" and hearts >= 3))
	var out := []
	while out.size() < n and not pool.is_empty():
		var weights := pool.map(func(p: Dictionary) -> float: return float(TIERS[p["tier"]]["weight"]) * (1.0 + luck * int(p["tier"])))
		var r: float = rng.randf() * weights.reduce(func(a: float, b: float) -> float: return a + b, 0.0)
		var i := 0
		while i < pool.size() - 1 and r >= weights[i]:
			r -= weights[i]
			i += 1
		out.append(pool[i]["id"])
		pool.remove_at(i)
	return out
