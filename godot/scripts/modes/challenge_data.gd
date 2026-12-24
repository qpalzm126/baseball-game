extends RefCounted
## 挑戰關卡的資料。要加關卡只動這個檔案，判定在 challenge.gd。
##
## bat：true 你打擊、false 你投球。start：從第幾棒開始（0 起算）。bases：[一壘, 二壘, 三壘] 有沒有人。
## goal：全部達到就過關。fail：任何一項達到就失敗。limit：達到還沒過關就失敗（三出局也算）。
## stars：第二、第三顆星的條件 [統計名稱, "<=" 或 ">=", 數字, 說明]，過關就有第一顆星。
## guests：借用的球員卡，依打序往下排；pit：借用的投手。沒寫就用自己的球隊。

const LIST := [
	{"id": "first_hit", "name": "第一支安打", "desc": "三個出局之前，打出一支安打。", "bat": true, "opp": 2, "start": 0,
		"goal": {"hits": 1}, "stars": [["pa", "<=", 1, "第一個打席就打出安打"], ["xbh", ">=", 1, "那支安打是長打"]]},
	{"id": "bring_home", "name": "送他回家", "desc": "無人出局、三壘有人。想辦法讓他跑回來得分。", "bat": true, "opp": 0, "start": 2, "bases": [0, 0, 1],
		"goal": {"runs": 1}, "stars": [["outs", "<=", 0, "沒有出局數就得分"], ["pitches", "<=", 3, "3 球以內完成"]]},
	{"id": "one_two_three", "name": "三上三下", "desc": "面對三位打者，不讓任何人上壘。", "bat": false, "opp": 1, "start": 5,
		"goal": {"outs": 3}, "fail": {"reach": 1}, "stars": [["pitches", "<=", 12, "用球數 12 球以內"], ["k", ">=", 2, "至少 2 次三振"]]},
	{"id": "speed_show", "name": "一狼的腳", "desc": "鈴木一狼站上一壘。連續盜壘成功兩次，一路跑上三壘！", "bat": true, "opp": 0, "start": 3, "bases": [1, 0, 0], "runner": "ichiro",
		"goal": {"sb": 2}, "fail": {"outs": 2}, "stars": [["outs", "<=", 0, "沒有人出局"], ["pitches", "<=", 3, "3 球以內完成"]]},
	{"id": "k_show", "name": "史金獅的火球", "desc": "借你史金獅。三個出局都要用三振拿下！", "bat": false, "opp": 2, "start": 3, "pit": "skenes",
		"goal": {"k": 3}, "limit": {"outs": 3}, "stars": [["pitches", "<=", 15, "用球數 15 球以內"], ["reach", "<=", 0, "沒有人上壘"]]},
	{"id": "walkoff", "name": "再見時刻", "desc": "九局下、兩出局、落後 1 分，二三壘有人。把比賽結束掉！", "bat": true, "opp": 0, "start": 2, "inning": 9, "innings": 9,
		"score": [3, 2], "bases": [0, 1, 1], "outs": 2, "goal": {"runs": 2}, "stars": [["pa", "<=", 1, "第一個打席就結束"], ["hr", ">=", 1, "再見全壘打"]]},
	{"id": "save", "name": "拉拉關門", "desc": "九局上、領先 1 分，無人出局一壘有人。交給李維拉拉守住！", "bat": false, "opp": 0, "start": 1, "inning": 9, "innings": 9,
		"score": [2, 3], "bases": [1, 0, 0], "pit": "rivera", "goal": {"outs": 3}, "fail": {"runs": 1}, "stars": [["pitches", "<=", 10, "用球數 10 球以內"], ["dp", ">=", 1, "製造一次雙殺"]]},
	{"id": "small_ball", "name": "小球藝術", "desc": "無人出局一壘有人。用觸擊把跑者往前推，或點成安打。", "bat": true, "opp": 1, "start": 7, "bases": [1, 0, 0], "guests": ["makihara"],
		"goal": {"bunts": 1}, "limit": {"pa": 1}, "stars": [["pitches", "<=", 1, "第一球就點成功"], ["hits", ">=", 1, "點成安打"]]},
	{"id": "double_play", "name": "見民的滾地球", "desc": "一出局、一三壘有人。讓打者打成雙殺，一球解決！", "bat": false, "opp": 1, "start": 3, "bases": [1, 0, 1], "outs": 1, "pit": "wang_sp",
		"goal": {"outs": 2}, "fail": {"runs": 1}, "stars": [["dp", ">=", 1, "真的打成雙殺"], ["pitches", "<=", 4, "用球數 4 球以內"]]},
	{"id": "hit_parade", "name": "連環車禍", "desc": "兩個出局之前，打出三支安打。", "bat": true, "opp": 2, "start": 0,
		"goal": {"hits": 3}, "fail": {"outs": 2}, "stars": [["outs", "<=", 0, "三支連續安打"], ["xbh", ">=", 2, "至少 2 支長打"]]},
	{"id": "grand_slam", "name": "滿貫的瞬間", "desc": "滿壘、落後 3 分、兩出局。站上打擊區的是雅輪假雞。", "bat": true, "opp": 0, "start": 3, "inning": 9, "innings": 9,
		"score": [6, 3], "bases": [1, 1, 1], "outs": 2, "guests": ["judge", "ohtani", "soto"], "goal": {"hr": 1}, "stars": [["pa", "<=", 1, "就在這個打席"], ["perfect", ">=", 1, "用完美時機轟出去"]]},
	{"id": "butterfly", "name": "蝴蝶效應", "desc": "威客菲的蝴蝶球慢得像在散步。用它守住一局，最多失 1 分。", "bat": false, "opp": 1, "start": 2, "pit": "wakefield",
		"goal": {"outs": 3}, "fail": {"runs": 2}, "stars": [["runs", "<=", 0, "沒有失分"], ["k", ">=", 2, "至少 2 次三振"]]},
	{"id": "thrifty", "name": "省球大師", "desc": "潘威龍只剩 10 球的力氣。10 球之內拿下三個出局。", "bat": false, "opp": 2, "start": 5, "pit": "pan",
		"goal": {"outs": 3}, "fail": {"runs": 1, "pitches": 11}, "stars": [["pitches", "<=", 7, "只用 7 球以內"], ["reach", "<=", 0, "沒有人上壘"]]},
	{"id": "dream_trio", "name": "夢幻中軸", "desc": "大骨祥瓶、雅輪假雞、胡安鎖頭，一人一個打席，要轟出 2 支全壘打。", "bat": true, "opp": 1, "start": 2, "guests": ["ohtani", "judge", "soto"],
		"goal": {"hr": 2}, "limit": {"pa": 3}, "stars": [["pa", "<=", 2, "背靠背全壘打"], ["perfect", ">=", 1, "至少一次完美時機"]]},
	{"id": "bases_loaded", "name": "滿壘無人出局", "desc": "領先 1 分、滿壘、無人出局。一分都不能給！", "bat": false, "opp": 0, "start": 6, "inning": 9, "innings": 9,
		"score": [4, 5], "bases": [1, 1, 1], "pit": "sasaki", "goal": {"outs": 3}, "fail": {"runs": 1}, "stars": [["k", ">=", 2, "至少 2 次三振"], ["pitches", "<=", 12, "用球數 12 球以內"]]},
	{"id": "dragon", "name": "屠龍", "desc": "面對紫龍王牌的快速球，三個出局之前得 2 分。", "bat": true, "opp": 3, "start": 0,
		"goal": {"runs": 2}, "stars": [["k", "<=", 0, "沒有被三振"], ["hr", ">=", 1, "至少一支全壘打"]]},
	{"id": "bear_heart", "name": "熊心臟", "desc": "領先 2 分、一出局、二三壘有人，輪到黑熊的第三、四、五棒。別讓他們追平！", "bat": false, "opp": 1, "start": 2, "inning": 9, "innings": 9,
		"score": [3, 5], "bases": [0, 1, 1], "outs": 1, "pit": "yamamoto", "goal": {"outs": 2}, "fail": {"runs": 2}, "stars": [["k", ">=", 2, "兩個出局都是三振"], ["pitches", "<=", 7, "用球數 7 球以內"]]},
	{"id": "miracle", "name": "九局下的奇蹟", "desc": "九局下、無人出局、落後 4 分。沒有人相信你，除了你自己。", "bat": true, "opp": 3, "start": 0, "inning": 9, "innings": 9,
		"score": [7, 3], "goal": {"runs": 5}, "stars": [["outs", "<=", 1, "最多 1 個出局"], ["hr", ">=", 2, "至少 2 支全壘打"]]},
]

## 累積這麼多顆星就能挑一張新的球員卡。
const MILESTONES := [4, 9, 15, 22, 30, 40, 54]


static func find(id: String) -> int:
	for i in LIST.size():
		if LIST[i]["id"] == id:
			return i
	return -1
