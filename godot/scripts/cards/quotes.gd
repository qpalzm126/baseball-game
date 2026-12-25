extends RefCounted
## 球員在比賽中說的話，依個性而定。聽他說話就猜得到個性，休息室的故事會用到。純資料，什麼時候說由 main.gd 決定。

const Clubhouse := preload("res://scripts/cards/clubhouse.gd")

## 每種時機開口的機率。hr：打出全壘打、k：被三振、whiff：投手三振對手、clutch：最後一局沒有領先、得點圈有人時上場。
const CHANCE := {"hr": 1.0, "k": 0.4, "whiff": 0.35, "clutch": 1.0}

const LINES := {
	"hot": {"hr": ["燃燒吧！這就是我！", "再飛遠一點啊——！"], "k": ["可惡！下次一定打爆它！", "我不服！再來一次！"],
		"whiff": ["下一個！通通放馬過來！", "這就是我的全力！"], "clutch": ["這一刻我等很久了！", "交給我，不要眨眼！"]},
	"cool": {"hr": ["仰角二十八度，剛好。", "跟計畫一樣。"], "k": ["記下來了，下次不會。", "球路比預測低了五公分。"],
		"whiff": ["數據說他打不到那裡。", "三球，不多不少。"], "clutch": ["深呼吸。看球，揮棒。", "他會投外角，我知道。"]},
	"food": {"hr": ["今晚吃火鍋慶祝！", "打完肚子好餓！"], "k": ["早餐沒吃飽……", "剛剛在想便當……"],
		"whiff": ["再三振一個就加菜！", "這球比滷蛋還入味！"], "clutch": ["打出去就有宵夜吃！", "為了炸雞，拚了！"]},
	"luck": {"hr": ["就說今天要穿紅襪子！", "神明有在看！"], "k": ["出門忘了先踏左腳……", "剛剛有黑貓走過去嗎？"],
		"whiff": ["護身符發光了！", "今天的籤是大吉！"], "clutch": ["幸運硬幣，拜託了！", "我夢到過這個畫面！"]},
	"joke": {"hr": ["球呢？有人看到球嗎？", "不好意思，手滑了！"], "k": ["幫大家吹吹風，不客氣！", "我在測試空氣阻力啦！"],
		"whiff": ["涼不涼？要不要外套？", "他揮得很好，球沒有配合！"], "clutch": ["現在才叫我，好戲都在後面！", "先說好，打出去要請客！"]},
	"shy": {"hr": ["啊……真的飛出去了。", "不要一直看我啦……"], "k": ["對不起，我再多練一點。", "……下次會打到的。"],
		"whiff": ["呼……還好有投進去。", "謝謝捕手……"], "clutch": ["我會怕，但是我想打。", "請、請交給我！"]},
}
## 交情到死忠的球員打出全壘打時改說這些。
const LOYAL_HR := ["教練，這支是給你的！", "教練你有看到嗎！"]


## 挑一句話；這次不開口就回傳空字串。
static func pick(id: String, event: String, loyal: bool, rng: RandomNumberGenerator) -> String:
	if rng.randf() >= float(CHANCE[event]):
		return ""
	var pool: Array = LOYAL_HR if loyal and event == "hr" else LINES[Clubhouse.personality(id)][event]
	return pool[rng.randi() % pool.size()]
