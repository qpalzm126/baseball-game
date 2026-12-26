extends RefCounted
## 球員卡資料。要加卡或改能力只動這個檔案，規則在 card_rules.gd。
## 球員都是虛構的：名字是諧音，能力和風格參考真實球員的類型。
##
## 共同欄位：id（存檔用，不要改）、name、no（背號）、league（LEAGUES 的 key）、trait（TRAITS 的 key，可省略）、note（一句介紹）、
## gender（"F" 女、"M" 男，省略的話照 player_look.gd 抽到的髮型決定）：只影響長相和體格，不影響能力。
## 野手：bat = [力量, 接觸, 腳程, 守備, 傳球]（0–99，55 是平均）、side（1 右打、-1 左打、0 左右開弓）、pos（會守的位置，第一個是主要位置）。
## 投手：pit = [球速, 控球, 變化, 體力, 球質]、hand（1 右投、-1 左投）、pitches（球種，最多五種）、role（先發／後援）。
## 兩種都有就是二刀流。cost 和等級由能力算出來（card_rules.gd 的 cost_of）。

const BAT_STATS := ["力量", "接觸", "腳程", "守備", "傳球"]
const PIT_STATS := ["球速", "控球", "變化", "體力", "球質"]
## 卡片上空間小時用的一個字。
const BAT_SHORT := ["力", "接", "腳", "守", "傳"]
const PIT_SHORT := ["速", "控", "變", "體", "質"]

const LEAGUES := {
	"US": {"name": "美洲", "color": Color("3b82f6")},
	"JP": {"name": "東瀛", "color": Color("ef4444")},
	"TW": {"name": "寶島", "color": Color("22c55e")},
}

## 特殊能力，效果在 card_rules.gd 的 hitter_boost / pitcher_boost，標「main」的在 main.gd。
const TRAITS := {
	"two_way": {"name": "二刀流", "desc": "可以同時當先發投手和指定打擊，cost 只算一次"},
	"clutch": {"name": "關鍵一擊", "desc": "得點圈有人時，力量和接觸 +12"},
	"first": {"name": "首球狙擊", "desc": "每個打席的第一球，力量和接觸 +12"},
	"grit": {"name": "纏鬥", "desc": "兩好球之後，接觸 +18"},
	"perfect": {"name": "完美重擊", "desc": "打出完美時機時，擊球初速多 10%（一般是 5%）"},
	"steal": {"name": "盜壘大師", "desc": "盜壘時起跑比較快"},
	"bunt": {"name": "觸擊職人", "desc": "觸擊比較不會點成界外或小飛球"},
	"catcher": {"name": "鐵捕", "desc": "蹲捕時，對手很少敢盜壘"},
	"comeback": {"name": "逆轉之魂", "desc": "球隊落後時，力量和接觸 +10"},
	"whiff": {"name": "三振秀", "desc": "兩好球之後，變化 +20（最高 99）"},
	"calm": {"name": "強心臟", "desc": "壘上有人時，控球 +15"},
	"sinker": {"name": "滾地球工廠", "desc": "對手比較容易打成滾地球"},
	"warmup": {"name": "越投越猛", "desc": "投滿 15 球之後，球速和球質 +10"},
	"closer": {"name": "守護神", "desc": "最後一局（含延長賽）球速和控球 +12"},
	"burst": {"name": "火力全開", "desc": "上場後的前 15 球，球速 +12"},
	# 只有覺醒才拿得到（growth.gd 的 AWAKE_BAT／AWAKE_PIT）
	"loaded": {"name": "滿壘狂熱", "desc": "滿壘時，力量和接觸 +20"},
	"opener": {"name": "開局爆衝", "desc": "第一局，力量和接觸 +10"},
	"finale": {"name": "最後一搏", "desc": "最後一局（含延長賽），力量和接觸 +12"},
	"patient": {"name": "選球達人", "desc": "壞球比好球多時，力量 +12"},
	"ambush": {"name": "先聲奪人", "desc": "每個打席的第一球，球速和控球 +12"},
	"wall": {"name": "絕境之壁", "desc": "得點圈有人時，球速和球質 +12"},
	"guard": {"name": "領先護航", "desc": "球隊領先時，控球和變化 +10"},
}

const CARDS := [
	# SSR
	{"id": "ohtani", "name": "大骨祥瓶", "gender": "M", "no": 17, "league": "JP", "trait": "two_way", "side": -1, "pos": ["DH"], "bat": [95, 80, 78, 45, 70],
		"hand": 1, "role": "先發", "pit": [90, 72, 84, 68, 82], "pitches": ["FF", "SL", "FS", "SI"], "note": "投球打擊都要，連瓶子都裝不下的天賦"},
	{"id": "judge", "name": "雅輪假雞", "no": 99, "league": "US", "trait": "perfect", "side": 1, "pos": ["RF", "CF"], "bat": [99, 80, 58, 72, 86], "note": "雞是假的，全壘打是真的"},
	{"id": "skenes", "name": "史金獅", "no": 30, "league": "US", "trait": "whiff", "hand": 1, "role": "先發", "pit": [98, 84, 88, 80, 88], "pitches": ["FF", "SI", "FS", "SL", "CH"], "note": "留著鬍子的獅子，一開口就是火球"},
	# SR
	{"id": "soto", "name": "胡安鎖頭", "no": 22, "league": "US", "trait": "grit", "side": -1, "pos": ["LF", "RF"], "bat": [86, 86, 45, 45, 55], "note": "好球帶被他鎖得死死的"},
	{"id": "ichiro", "name": "鈴木一狼", "no": 51, "league": "JP", "trait": "steal", "side": -1, "pos": ["RF", "CF"], "bat": [42, 95, 92, 86, 95], "note": "雷射傳球，全壘打請在練習時欣賞"},
	{"id": "witt", "name": "鮑比餵特", "no": 7, "league": "US", "side": 1, "pos": ["SS", "3B"], "bat": [74, 78, 95, 82, 74], "note": "跑得比外送還快"},
	{"id": "yamamoto", "name": "山本由深", "gender": "F", "no": 18, "league": "JP", "trait": "calm", "hand": 1, "role": "先發", "pit": [74, 92, 88, 78, 72], "pitches": ["FF", "FS", "CU", "FC", "SI"], "note": "指叉球深不可測"},
	{"id": "chen_cf", "name": "陳金蜂", "gender": "F", "no": 52, "league": "TW", "trait": "clutch", "side": 1, "pos": ["CF", "LF"], "bat": [90, 70, 66, 66, 74], "note": "球來就叮，國際賽專屬的那一針"},
	{"id": "wang_sp", "name": "王見民", "no": 40, "league": "TW", "trait": "sinker", "hand": 1, "role": "先發", "pit": [78, 82, 68, 86, 92], "pitches": ["SI", "FF", "SL", "CH"], "note": "伸卡球沉得像早起看轉播的眼皮"},
	# R
	{"id": "murakami", "name": "村上蔥隆", "no": 55, "league": "JP", "trait": "comeback", "side": -1, "pos": ["3B", "1B"], "bat": [90, 52, 45, 45, 58], "note": "一根蔥，也能轟到看台上"},
	{"id": "altuve", "name": "阿土伯", "no": 27, "league": "US", "trait": "first", "side": 1, "pos": ["2B", "LF"], "bat": [62, 80, 66, 55, 48], "note": "個子不高，第一球就出手"},
	{"id": "raleigh", "name": "凱爾囉哩", "no": 29, "league": "US", "side": 0, "pos": ["C"], "bat": [86, 45, 30, 74, 72], "note": "左右開弓的重砲捕手"},
	{"id": "lin_1b", "name": "林一拳", "no": 9, "league": "TW", "trait": "clutch", "side": -1, "pos": ["1B", "3B"], "bat": [76, 74, 35, 50, 55], "note": "一拳就是一分打點"},
	{"id": "chen_ss", "name": "陳捷現", "gender": "F", "no": 24, "league": "TW", "side": -1, "pos": ["CF", "SS", "2B"], "bat": [42, 84, 72, 70, 62], "note": "隊長的安打，隨時兌現"},
	{"id": "chiang", "name": "江昆魚", "no": 90, "league": "TW", "side": 1, "pos": ["SS", "2B"], "bat": [44, 66, 62, 92, 80], "note": "滾地球游不過他的守備範圍"},
	{"id": "sasaki", "name": "佐佐木狼嚎", "no": 11, "league": "JP", "trait": "whiff", "hand": 1, "role": "先發", "pit": [94, 50, 82, 42, 70], "pitches": ["FF", "FS", "SL"], "note": "球速快到只聽得見狼嚎"},
	{"id": "matsuzaka", "name": "松阪大補", "no": 18, "league": "JP", "trait": "warmup", "hand": 1, "role": "先發", "pit": [70, 56, 78, 92, 66], "pitches": ["FF", "SL", "CU", "CH", "FC"], "note": "投越多球越補，體力是和牛等級"},
	{"id": "kuo", "name": "郭轟志", "gender": "F", "no": 56, "league": "TW", "trait": "burst", "hand": -1, "role": "後援", "pit": [90, 58, 66, 25, 82], "pitches": ["FF", "SL", "CH"], "note": "左投火球，上場就全力轟"},
	{"id": "rivera", "name": "李維拉拉", "gender": "F", "no": 42, "league": "US", "trait": "closer", "hand": 1, "role": "後援", "pit": [72, 92, 74, 25, 84], "pitches": ["FC", "SI", "FF"], "note": "只靠一顆卡特球就能關門"},
	# N
	{"id": "kao", "name": "高雨傑", "gender": "F", "no": 65, "league": "TW", "side": 1, "pos": ["C"], "bat": [58, 48, 32, 60, 62], "note": "雨天也不漏接"},
	{"id": "kai", "name": "甲斐拓野", "no": 19, "league": "JP", "trait": "catcher", "side": 1, "pos": ["C"], "bat": [40, 36, 40, 82, 97], "note": "肩膀像大砲，球棒像紙棒"},
	{"id": "peng", "name": "彭正悶", "no": 23, "league": "TW", "trait": "grit", "side": 1, "pos": ["1B", "LF"], "bat": [54, 78, 36, 48, 46], "note": "不聲不響，又是一支安打"},
	{"id": "makihara", "name": "牧原大乘", "gender": "F", "no": 8, "league": "JP", "trait": "bunt", "side": -1, "pos": ["2B", "CF", "SS"], "bat": [36, 62, 72, 66, 54], "note": "哪裡缺人就守哪裡"},
	{"id": "wang_3b", "name": "王威沉", "gender": "F", "no": 9, "league": "TW", "trait": "bunt", "side": -1, "pos": ["3B", "2B"], "bat": [36, 72, 64, 58, 52], "note": "沉得住氣，專心上壘"},
	{"id": "genda", "name": "元氣壯亮", "gender": "F", "no": 6, "league": "JP", "side": -1, "pos": ["SS"], "bat": [24, 50, 70, 95, 78], "note": "元氣全部用在守備上"},
	{"id": "gallo", "name": "啾伊加囉", "gender": "F", "no": 13, "league": "US", "side": -1, "pos": ["LF", "1B", "RF"], "bat": [94, 18, 46, 58, 66], "note": "不是全壘打，就是電風扇"},
	{"id": "hamilton", "name": "比利漢堡頓", "no": 6, "league": "US", "trait": "steal", "side": 0, "pos": ["CF", "LF"], "bat": [15, 36, 99, 86, 68], "note": "只要能上壘，得來速都追不上"},
	{"id": "lin_rf", "name": "林安渴", "gender": "F", "no": 77, "league": "TW", "side": -1, "pos": ["RF", "LF"], "bat": [80, 44, 46, 48, 62], "note": "渴望每一顆偏高的速球"},
	{"id": "wakefield", "name": "威客菲", "no": 49, "league": "US", "hand": 1, "role": "先發", "pit": [28, 44, 62, 95, 60], "pitches": ["KN", "FF", "SL"], "note": "蝴蝶球要飛去哪，他也不知道"},
	{"id": "pan", "name": "潘威龍", "no": 18, "league": "TW", "trait": "calm", "hand": 1, "role": "先發", "pit": [42, 80, 52, 76, 48], "pitches": ["FF", "SL", "CH", "SI"], "note": "球不快，但每顆都投在該去的地方"},
	{"id": "diaz", "name": "迪亞滋滋", "gender": "F", "no": 39, "league": "US", "trait": "closer", "hand": 1, "role": "後援", "pit": [92, 44, 70, 20, 64], "pitches": ["FF", "SL"], "note": "進場音樂一響，牛排就熟了"},
	{"id": "kuribayashi", "name": "栗子良吏", "no": 20, "league": "JP", "hand": 1, "role": "後援", "pit": [66, 60, 74, 28, 56], "pitches": ["FF", "FS", "FC"], "note": "殼很硬，剝不開的那種"},
]
