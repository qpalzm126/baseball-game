extends RefCounted
## 球員羈絆：特定的幾個人同時在陣容裡，彼此的能力就會提升，一起出賽越多場羈絆越深。要加羈絆只動這個檔案。
##
## id（存檔用，不要改）、name、members（卡片 id）、need（湊到幾個人就生效，省略 = 全部）、
## bat／pit：加在哪幾項能力（同 card_data.gd 的順序，1 = 有加），加多少由等級決定（growth.gd 的 BOND_BONUS）、story（一句故事）。

## 結拜：玩家自己讓兩位麻吉結成的羈絆。三種約定決定加哪幾項能力，名號隨機。
const PACTS := {
	"iron": {"name": "一起重訓", "bat": [1, 0, 0, 0, 1], "pit": [1, 0, 0, 0, 1]},
	"eye": {"name": "一起看錄影帶", "bat": [0, 1, 0, 1, 0], "pit": [0, 1, 1, 0, 0]},
	"run": {"name": "一起晨跑", "bat": [0, 1, 1, 0, 0], "pit": [0, 0, 0, 1, 1]},
}
const PACT_NAMES := [
	["雞排兄弟會", "一塊雞排切兩半，大的那半永遠給對方"],
	["失眠二人組", "凌晨三點還在傳訊息討論握棒"],
	["買一送一", "找得到其中一個，另一個一定在旁邊"],
	["共用一支傘", "結果兩個人都淋濕了"],
	["欠錢不還同盟", "互相欠了十年，誰也不敢先提"],
	["上輩子同一隊", "第一次見面就知道對方要投什麼"],
	["同一碗泡麵", "叉子只有一支，默契就是這樣來的"],
	["鬧鐘互相叫", "兩個人都睡過頭的機率比較低"],
]

const LIST := [
	{"id": "pioneer", "name": "旅美開路先鋒", "members": ["chen_cf", "wang_sp", "kuo"], "need": 2, "bat": [1, 1, 0, 0, 0], "pit": [1, 0, 0, 0, 1], "story": "那幾年，全台灣都為了他們早起"},
	{"id": "world_champ", "name": "世界冠軍的那一晚", "members": ["chen_ss", "chiang", "lin_rf"], "need": 2, "bat": [0, 1, 0, 1, 0], "pit": [0, 0, 0, 0, 0], "story": "隊長比出手勢，全台灣跟著一起比"},
	{"id": "lions", "name": "府城吼吼吼", "members": ["chen_ss", "lin_rf", "pan"], "need": 2, "bat": [1, 1, 0, 0, 0], "pit": [0, 1, 0, 0, 1], "story": "賽前一碗牛肉湯，賽後再一碗"},
	{"id": "yellow", "name": "黃衫爪爪團", "members": ["chiang", "wang_3b", "kao", "peng"], "need": 3, "bat": [0, 1, 0, 1, 0], "pit": [0, 0, 0, 0, 0], "story": "看台一片黃，內野一顆都不漏"},
	{"id": "heart", "name": "國際賽心臟", "members": ["chen_cf", "lin_1b", "peng"], "need": 2, "bat": [1, 1, 0, 0, 0], "pit": [0, 0, 0, 0, 0], "story": "關鍵時刻，永遠有人站出來"},
	{"id": "aces", "name": "藍衣三本柱", "members": ["ohtani", "yamamoto", "sasaki"], "need": 2, "bat": [1, 0, 0, 0, 0], "pit": [1, 0, 1, 0, 0], "story": "先發輪值表，看了對手就想請假"},
	{"id": "walkoff", "name": "準決賽再見安打", "members": ["ohtani", "murakami"], "bat": [1, 1, 0, 0, 0], "pit": [0, 1, 0, 0, 0], "story": "瓶子先上二壘，蔥再把比賽結束"},
	{"id": "classic", "name": "經典賽老戰友", "members": ["ichiro", "matsuzaka"], "bat": [0, 1, 1, 0, 0], "pit": [0, 0, 1, 1, 0], "story": "一狼咬住比分，大補撐完全場"},
	{"id": "gold", "name": "金牌班底", "members": ["kai", "genda", "kuribayashi", "murakami", "yamamoto"], "need": 3, "bat": [0, 1, 0, 1, 0], "pit": [0, 1, 0, 0, 1], "story": "五個人湊一湊，金牌就來了"},
	{"id": "hawks", "name": "鷹眼守備網", "members": ["kai", "makihara"], "bat": [0, 0, 0, 1, 1], "pit": [0, 0, 0, 0, 0], "story": "一個蹲著，一個到處跑"},
	{"id": "gotham", "name": "大蘋果雙砲", "members": ["judge", "soto"], "bat": [1, 1, 0, 0, 0], "pit": [0, 0, 0, 0, 0], "story": "保送鎖頭，就要面對假雞"},
	{"id": "sixty", "name": "六十轟俱樂部", "members": ["judge", "raleigh"], "bat": [1, 0, 0, 0, 0], "pit": [0, 0, 0, 0, 0], "story": "入會條件：一年把六十顆球打不見"},
	{"id": "fan", "name": "電風扇三兄弟", "members": ["gallo", "murakami", "raleigh"], "need": 2, "bat": [1, 1, 0, 0, 0], "pit": [0, 0, 0, 0, 0], "story": "夏天有他們，休息室不用開冷氣"},
	{"id": "racing", "name": "疾速接力隊", "members": ["hamilton", "ichiro", "witt"], "need": 2, "bat": [0, 1, 1, 0, 0], "pit": [0, 0, 0, 0, 0], "story": "棒球只是他們的熱身"},
	{"id": "small", "name": "小個子大能量", "members": ["altuve", "genda", "wang_3b"], "need": 2, "bat": [1, 1, 0, 0, 0], "pit": [0, 0, 0, 0, 0], "story": "好球帶比別人小，心臟比別人大"},
	{"id": "door", "name": "關門三人組", "members": ["rivera", "diaz", "kuribayashi"], "need": 2, "bat": [0, 0, 0, 0, 0], "pit": [1, 1, 0, 0, 0], "story": "一個鎖門，一個上閂，一個把鑰匙吞下去"},
	{"id": "slow", "name": "慢慢來比較快", "members": ["wakefield", "pan"], "bat": [0, 0, 0, 0, 0], "pit": [0, 1, 1, 0, 0], "story": "測速槍以為自己壞了"},
	{"id": "heat", "name": "百哩火球社", "members": ["skenes", "sasaki", "kuo"], "need": 2, "bat": [0, 0, 0, 0, 0], "pit": [1, 0, 0, 0, 1], "story": "捕手手套一季要換三個"},
]
