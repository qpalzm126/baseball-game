extends RefCounted
## 奇遇：練完功偶爾在路上碰到的事，選一個做法，結果有好有壞。
## 機率和代價都寫在選項上。壞結果只會少一點球探幣或修為，不會扣球員的能力。不碰場景。

const Progress := preload("res://scripts/modes/progress.gd")

const CHANCE := 0.3              # 每練完一次遇到的機率
const PITY := 4                  # 最多連續幾次沒遇到
const PER_DAY := 4               # 一天最多幾次，免得變成刷獎勵的方法
const ALL_COINS := 400           # 每一種都遇過的獎勵

## seal：圖章上的字。options：最後一個一定是沒有代價的穩當選擇。
## odds：成功的機率。win、lose：{"coins", "power", "points"（弟子最弱一項的修煉點）}。
const LIST := [
	{"id": "beggar", "name": "破廟裡的老乞丐", "seal": "丐", "color": Color("b45309"),
		"text": "老乞丐盯著你的手看了很久：「骨骼精奇，是打第四棒的料。這本秘笈算你便宜。」",
		"options": [
			{"text": "買下秘笈", "odds": 0.6, "win": {"points": 30}, "lose": {"coins": -20}, "cost": 20,
				"good": "翻開一看，竟然是真的。每一頁都在講怎麼轉腰。", "bad": "裡面是一本食譜。蔥花蛋倒是寫得很詳細。"},
			{"text": "分他半顆饅頭", "odds": 1.0, "win": {"power": 8}, "good": "他吃完抹抹嘴，教了你一口氣怎麼吐得更長。"}]},
	{"id": "cat", "name": "擋路的貓", "seal": "貓", "color": Color("ca8a04"),
		"text": "劈柴場那隻貓躺在路中間，嘴裡叼著一個發亮的東西，完全沒有要讓開的意思。",
		"options": [
			{"text": "伸手去拿", "odds": 0.5, "win": {"coins": 60}, "lose": {"power": -6},
				"good": "是一枚舊銀幣。貓假裝沒看到你拿走。", "bad": "你被抓了三道，心也亂了。"},
			{"text": "陪牠坐一下", "odds": 1.0, "win": {"power": 10}, "good": "貓呼嚕了半個時辰。你覺得自己也通了一點什麼。"}]},
	{"id": "chess", "name": "松樹下的殘局", "seal": "棋", "color": Color("4d7c0f"),
		"text": "兩個老人對著一盤棋發呆。九局下半，兩出局滿壘。原來他們下的是棒球棋。",
		"options": [
			{"text": "替落後的一方下強迫取分", "odds": 0.4, "win": {"points": 40, "power": 10}, "lose": {"power": -8},
				"good": "棋盤上的跑者滑進本壘。兩個老人同時站起來鼓掌。", "bad": "觸擊變成小飛球，雙殺。老人嘆氣，你也跟著嘆氣。"},
			{"text": "在旁邊安靜地看", "odds": 1.0, "win": {"points": 10}, "good": "看懂了一步棋，回去揮棒時忽然用上了。"}]},
	{"id": "ghost", "name": "半夜的揮棒聲", "seal": "影", "color": Color("6d28d9"),
		"text": "練武場明明沒有人，卻一直有揮棒的聲音。月光下有個影子，正在做你白天做錯的動作。",
		"options": [
			{"text": "站到影子旁邊一起揮", "odds": 0.65, "win": {"points": 28}, "lose": {"power": -6},
				"good": "天亮時影子不見了，你的手腕記住了那個角度。", "bad": "揮著揮著發現影子是左打，你把自己練亂了。"},
			{"text": "鞠個躬，回去睡覺", "odds": 1.0, "win": {"power": 10}, "good": "睡得很好。睡覺也是修煉。"}]},
	{"id": "peddler", "name": "賣丹藥的小販", "seal": "丹", "color": Color("be123c"),
		"text": "「大力丸！吃了球速快五英里！」小販的攤子上擺滿紅色藥丸，聞起來有點像仙楂。",
		"options": [
			{"text": "買一顆吞下去", "odds": 0.55, "win": {"power": 40, "points": 10}, "lose": {"coins": -15}, "cost": 15,
				"good": "丹田發熱，頭髮都豎起來了。這顆是真的。", "bad": "真的是仙楂。很好吃，但只是仙楂。"},
			{"text": "問他生意好不好", "odds": 1.0, "win": {"coins": 12}, "good": "他聊得太開心，把找錯的零錢塞給你。"}]},
	{"id": "bridge", "name": "獨木橋上的對手", "seal": "橋", "color": Color("0f766e"),
		"text": "橋中間站著一個扛著球棒的人：「一次只能過一個。猜拳還是比腳力？」",
		"options": [
			{"text": "比腳力，看誰先跑到對岸", "odds": 0.5, "win": {"points": 26, "coins": 20}, "lose": {"coins": -20},
				"good": "你頭部滑壘先碰到對岸。他把盤纏輸給你。", "bad": "你跑得比較快，可是踩空了。換洗的衣服花了一點錢。"},
			{"text": "側身讓他先過", "odds": 1.0, "win": {"power": 10}, "good": "他愣了一下，抱拳說：「好肚量。」"}]},
	{"id": "well", "name": "會回話的古井", "seal": "井", "color": Color("0369a1"),
		"text": "你對著井喊了一聲「好球」，井底傳來一句：「壞球吧？」",
		"options": [
			{"text": "跟它爭到底", "odds": 0.45, "win": {"power": 38}, "lose": {"power": -10},
				"good": "吵了一個時辰，井終於說：「好啦，擦到邊。」你贏了。", "bad": "你吵輸了一口井。這件事先不要告訴別人。"},
			{"text": "丟一枚銅板許願", "odds": 1.0, "win": {"points": 8}, "good": "撲通一聲。你覺得手感好像真的變好了。"}]},
	{"id": "scroll", "name": "被風吹來的紙", "seal": "紙", "color": Color("a16207"),
		"text": "一張紙貼到你臉上。上面畫著奇怪的握球法，旁邊寫著：「練錯會打結，後果自負。」",
		"options": [
			{"text": "照著練", "odds": 0.5, "win": {"points": 36}, "lose": {"power": -8},
				"good": "手指一轉，球自己拐了個彎。你把紙小心收好。", "bad": "手指真的打結了。師父花了一炷香才解開。"},
			{"text": "拿去請師父看", "odds": 1.0, "win": {"points": 10}, "good": "師父看了一眼：「我年輕時畫的。這裡要改一下。」"}]},
	{"id": "monkey", "name": "偷棒子的猴子", "seal": "猴", "color": Color("92400e"),
		"text": "猴子搶走你的球棒爬上樹，還學你揮了兩下。老實說，姿勢比你好。",
		"options": [
			{"text": "追上樹去", "odds": 0.6, "win": {"points": 24}, "lose": {"coins": -15},
				"good": "追了三棵樹才拿回來。腰和腿都練到了。", "bad": "棒子拿回來了，褲子破了，得花錢補。"},
			{"text": "請牠再揮一次", "odds": 1.0, "win": {"power": 10}, "good": "你認真看完，把那個動作記了下來。"}]},
	{"id": "tea", "name": "山腰的茶棚", "seal": "茶", "color": Color("15803d"),
		"text": "茶棚老闆娘說，今天要是能接住她丟的茶碗，茶錢全免，還送茶葉。",
		"options": [
			{"text": "接！", "odds": 0.6, "win": {"coins": 50, "power": 6}, "lose": {"coins": -20},
				"good": "反手接住，一滴都沒灑出來。整個茶棚都在叫好。", "bad": "哐啷。那個碗聽說是古董。"},
			{"text": "坐下來好好喝茶", "odds": 1.0, "win": {"power": 10}, "good": "茶很普通，風很好。心靜了下來。"}]},
	{"id": "umpire", "name": "退隱的主審", "seal": "判", "color": Color("475569"),
		"text": "路邊的老人喊住你：「我當了四十年主審，有一球到現在還睡不著。你說，那球是好球還是壞球？」",
		"options": [
			{"text": "「好球。」", "odds": 0.5, "win": {"power": 28}, "lose": {"power": -5},
				"good": "老人長長吐了一口氣：「我就知道。」今晚他可以睡了。", "bad": "老人搖搖頭：「你也沒看清楚啊。」"},
			{"text": "「您當時判的，就是對的。」", "odds": 1.0, "win": {"power": 10}, "good": "他笑了，拍拍你的肩膀繼續走。"}]},
	{"id": "waterfall", "name": "瀑布後面的山洞", "seal": "洞", "color": Color("0e7490"),
		"text": "瀑布後面有個洞，裡面隱約有光，也隱約有打呼聲。",
		"options": [
			{"text": "進去看看", "odds": 0.5, "win": {"points": 30, "coins": 25}, "lose": {"power": -8},
				"good": "洞裡有前輩留下的手套，裡面塞著心得和一點盤纏。", "bad": "打呼的是熊。你今天跑出了生涯最快的一壘。"},
			{"text": "在洞口做個記號就走", "odds": 1.0, "win": {"coins": 15}, "good": "轉身時踩到幾枚銅錢，大概是別人逃跑時掉的。"}]},
	{"id": "kid", "name": "想學投球的小孩", "seal": "童", "color": Color("db2777"),
		"text": "一個小孩抱著比他的頭還大的手套：「可以教我投球嗎？我以後要當王牌。」",
		"options": [
			{"text": "教他最難的變化球", "odds": 0.45, "win": {"points": 34}, "lose": {"power": -4},
				"good": "教別人的時候，你自己也終於弄懂了。", "bad": "球飛進別人家的窗戶。你們兩個一起道歉。"},
			{"text": "陪他傳接球到天黑", "odds": 1.0, "win": {"power": 12}, "good": "他說這是今年最棒的一天。你也這麼覺得。"}]},
	{"id": "mirror", "name": "湖面上的自己", "seal": "鏡", "color": Color("1d4ed8"),
		"text": "湖面沒有風。水裡的你慢了半拍才抬頭，然後開口：「要不要換你下來練？」",
		"options": [
			{"text": "跟水裡的自己過招", "odds": 0.4, "win": {"points": 30, "power": 20}, "lose": {"power": -10},
				"good": "你們同時出棒，水花濺得比樹還高。這次是你快了一點。", "bad": "他什麼都比你快半拍。你全身濕透地走回來。"},
			{"text": "丟顆石頭打水漂", "odds": 1.0, "win": {"points": 9}, "good": "七下。放球點抓得不錯。"}]},
]

var progress: Progress


func _init(p_progress: Progress) -> void:
	progress = p_progress


static func find(id: String) -> Dictionary:
	for e: Dictionary in LIST:
		if e["id"] == id:
			return e
	return {}


func _int(key: String) -> int:
	return maxi(0, int(progress.file.get_value("dojo_event", key, 0)))


func seen(id: String) -> bool:
	return bool(progress.file.get_value("dojo_event_seen", id, false))


func kinds() -> int:
	return LIST.filter(func(e: Dictionary) -> bool: return seen(e["id"])).size()


## 練完一次：有沒有遇到什麼事。沒有就回傳空的。沒遇過的優先出現，不會連續兩次一樣。
func roll(rng: RandomNumberGenerator, date: String) -> Dictionary:
	var today := _int("count") if str(progress.file.get_value("dojo_event", "day", "")) == date else 0
	if today >= PER_DAY:
		return {}
	var dry := _int("dry")
	if dry < PITY - 1 and rng.randf() >= CHANCE:
		progress.file.set_value("dojo_event", "dry", dry + 1)
		progress.save()
		return {}
	var last := str(progress.file.get_value("dojo_event", "last", ""))
	var pool := LIST.filter(func(e: Dictionary) -> bool: return not seen(e["id"]))
	if pool.is_empty():
		pool = LIST.filter(func(e: Dictionary) -> bool: return e["id"] != last)
	var e: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
	for v: Array in [["dry", 0], ["day", date], ["count", today + 1], ["last", e["id"]]]:
		progress.file.set_value("dojo_event", v[0], v[1])
	progress.save()
	return e


## 記下遇過了。回傳集滿全部的獎勵，沒有就是 0。
func mark(id: String) -> int:
	var before := kinds()
	progress.file.set_value("dojo_event_seen", id, true)
	return ALL_COINS if before < LIST.size() and kinds() == LIST.size() else 0
