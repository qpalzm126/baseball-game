extends RefCounted
## 新玩家的節奏：養成相關的系統不是一次全部出現，打過幾場完整的比賽才開放下一個，開放時用一頁說明。純資料與規則。
## 還沒開放的系統照樣在背後累積（調子、羈絆、修煉點），只是先不顯示入口。

const STEPS := [
	{"key": "growth", "at": 1, "face": "養", "color": Color("fbbf24"), "name": "球員養成", "text": "球員會從比賽中學到東西：安打練接觸，長打練力量，三振練球速和變化。", "where": "在「我的球隊」點一位球員，再按「養成」。"},
	{"key": "clubhouse", "at": 2, "face": "休", "color": Color("fb7185"), "name": "休息室", "text": "每位球員都有自己的個性。聊天時說到他心坎裡，交情會變好，調子也會上升。", "where": "現在就有一位球員想找你。之後從「我的球隊」的「休息室」進去。"},
	{"key": "bond", "at": 3, "face": "羈", "color": Color("4ade80"), "name": "羈絆", "text": "特定的球員排在一起會變強，一起出賽越多場越強。兩位麻吉還能結拜，變成你自己的羈絆。", "where": "在「我的球隊」的「加成」分頁。"},
	{"key": "album", "at": 4, "face": "鑑", "color": Color("60a5fa"), "name": "球員圖鑑", "text": "收藏、一起出賽、變成麻吉，各蓋一個印章。印章越多，球員成長越快，湊齊一組還有獎金。", "where": "在「我的球隊」的卡片清單上方。"},
	{"key": "staff", "at": 6, "face": "教", "color": Color("a78bfa"), "name": "教練團", "text": "用球探幣請教練。每位都有好處和代價，最多兩位同時上工，隨時可以換。", "where": "從「休息室」進去。"},
]
## 舊存檔沒有場數紀錄：當作已經全部開放。
const VETERAN := 99


static func unlocked(key: String, played: int) -> bool:
	for s: Dictionary in STEPS:
		if s["key"] == key:
			return played >= int(s["at"])
	return true


## 剛打完第 played 場時開放的系統，沒有就是空的。
static func opened_at(played: int) -> Dictionary:
	for s: Dictionary in STEPS:
		if int(s["at"]) == played:
			return s
	return {}
