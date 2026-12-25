extends RefCounted
## 休息室故事的內容：球員個性、故事、紀念品。要加故事只動這個檔案，規則在 clubhouse.gd。

## 個性：猜中一個人的個性，才知道哪種回應會說到他心裡。hint 在認識他之後才會顯示。
const PERSONALITIES := {
	"hot": {"name": "熱血", "hint": "講道理沒用，陪他一起衝就對了", "color": Color("f87171")},
	"cool": {"name": "冷靜", "hint": "凡事講數據和計畫，最怕吵鬧", "color": Color("60a5fa")},
	"food": {"name": "吃貨", "hint": "沒有什麼事是一頓飯解決不了的", "color": Color("fb923c")},
	"luck": {"name": "迷信", "hint": "相信兆頭、護身符和幸運襪子", "color": Color("c084fc")},
	"joke": {"name": "搞笑", "hint": "氣氛越歡樂，他越有精神", "color": Color("facc15")},
	"shy": {"name": "害羞", "hint": "私下說比當眾說好，別把他推到台前", "color": Color("5eead4")},
}

const PERSONALITY_OF := {
	"ohtani": "cool", "judge": "shy", "skenes": "cool", "soto": "joke", "ichiro": "cool", "witt": "hot", "yamamoto": "shy", "chen_cf": "hot",
	"wang_sp": "shy", "murakami": "food", "altuve": "hot", "raleigh": "joke", "lin_1b": "hot", "chen_ss": "joke", "chiang": "luck", "sasaki": "shy",
	"matsuzaka": "food", "kuo": "hot", "rivera": "cool", "kao": "luck", "kai": "food", "peng": "shy", "makihara": "cool", "wang_3b": "cool",
	"genda": "hot", "gallo": "joke", "hamilton": "food", "lin_rf": "food", "wakefield": "luck", "pan": "shy", "diaz": "food", "kuribayashi": "luck",
}

## 紀念品：故事走到好結局才拿得到，擺在休息室，每一件讓贏球多拿一點球探幣（clubhouse.gd 的 KEEP_COINS）。
const KEEPSAKES := {
	"cat": {"name": "店長的貓碗", "story": "黑貓「店長」正式上班，負責睡在最貴的手套上"},
	"trophy": {"name": "紙箱冠軍盃", "story": "休息室電玩大賽的獎盃，用寬膠帶黏的"},
	"cactus": {"name": "開花的仙人掌", "story": "全隊輪流澆水，差點淹死它，結果開花了"},
	"song": {"name": "隊歌手稿", "story": "只有四個和弦，但全場都會唱"},
	"letter": {"name": "小球迷的信", "story": "錯字很多，每個人都看哭了"},
	"recipe": {"name": "阿嬤的滷肉配方", "story": "最後一行寫著：吃飽才有力氣"},
	"ball": {"name": "迷路的界外球", "story": "二十年前打出去的，昨天才有人送回來"},
	"radio": {"name": "修好的舊收音機", "story": "只收得到一台，剛好在播你們的比賽"},
}

## 每個故事：
## id（存檔用，不要改）、title、text（{a}、{b} 換成球員名字）、
## who：誰會是主角 a，省略 = 陣容裡任何人；"low" 調子差的、"high" 調子好的、"bat" 野手、"pit" 投手。
## two：需要第二個人 b。when："won"／"lost" 只在贏球／輸球後出現。chain：只會由別的故事接出來。
## options：每個選項
##   name、suits（這些個性會很喜歡 → great）、hates（這些個性會踩雷 → bad），其餘是 ok。on："b" 表示看 b 的個性。
##   great／ok／bad：三種結果的文字（沒有 hates 就不用寫 bad）。cost：要花的球探幣。
##   fx：沒有踩雷就有的效果（key 見 clubhouse.gd 的 choose()）。踩雷時只有 keep 和 next 還算數，故事線不會斷。
const STORIES := [
	{"id": "cat", "title": "休息室來了一隻貓", "text": "一隻黑貓大搖大擺走進休息室，跳上{a}的置物櫃，然後睡著了。{a}看著你，等你決定。", "options": [
		{"name": "拿點魚罐頭來", "suits": ["food", "joke", "hot"], "great": "{a}把自己的鮪魚分了一半出去，還幫牠取名叫「店長」。", "ok": "黑貓吃完就走，走之前瞄了你一眼。",
			"fx": {"next": "cat2"}},
		{"name": "黑貓是好兆頭，留下牠", "suits": ["luck", "shy"], "great": "{a}鬆了一口氣，小聲說：「我本來也想這樣講。」", "ok": "{a}聳聳肩，把毛巾鋪成一張小床。", "fx": {"next": "cat2"}},
		{"name": "請保全帶牠出去", "suits": ["cool"], "hates": ["luck", "food", "shy", "joke"], "great": "{a}點頭：「手套上有貓毛，會影響抓球的摩擦力。」", "ok": "{a}對牠喊了一聲：「明天再來單挑！」", "bad": "{a}整晚沒有跟你說話。"}]},
	{"id": "cat2", "chain": true, "title": "店長失蹤了", "text": "黑貓「店長」三天沒出現。{a}連球衣都穿反了，一直往門口看。", "options": [
		{"name": "全隊出去找", "suits": ["hot", "joke", "shy"], "great": "{a}在看台最高的地方找到店長，牠正在看你們練球。全隊抱在一起。", "ok": "找到半夜，店長自己走回來了，好像你們才是走丟的。", "fx": {"keep": "cat", "team": 1}},
		{"name": "放一碗飯在門口等", "suits": ["food", "cool", "luck"], "great": "{a}守在碗旁邊，凌晨兩點，店長帶著一隻小貓回來了。", "ok": "早上碗空了，店長睡在你的椅子上。", "fx": {"keep": "cat"}}]},
	{"id": "lunch", "title": "最後一塊雞排", "two": true, "text": "桌上剩最後一塊雞排，{a}和{b}的筷子同時夾住它。沒有人要放手。", "options": [
		{"name": "再去買一塊", "cost": 20, "suits": ["food", "shy"], "great": "{a}眼眶都紅了：「教練，我會為這塊雞排打球。」", "ok": "兩個人都吃飽了，和平又便宜。", "fx": {"mood_b": 1}},
		{"name": "猜拳，一把定勝負", "suits": ["hot", "luck", "joke"], "hates": ["shy"], "great": "{a}出拳前拜了三下，贏了，然後把一半分給{b}。", "ok": "五十八次平手之後，雞排涼了，兩個人一人一半。", "bad": "{a}默默放下筷子：「給你們吃就好。」", "fx": {"mood_b": 1}},
		{"name": "營養師說不能再吃了", "suits": ["cool"], "hates": ["food", "hot"], "great": "{a}同意：「以今天的運動量，確實已經超標。」", "ok": "雞排被收走了，大家一起看著它離開。", "bad": "{a}看著雞排被收走，像在送別一位老朋友。"}]},
	{"id": "slump", "title": "空蕩蕩的打擊籠", "who": "low", "text": "練習早就結束了，{a}還一個人待在場上，低著頭，球散了一地。", "options": [
		{"name": "撿起球，陪他練到半夜", "suits": ["hot", "shy"], "great": "你餵球，他一句話都沒說。最後一球特別響，{a}笑了。", "ok": "練到燈都關了，他說：「好像抓到一點感覺。」", "fx": {"points": 25, "mood": 1}},
		{"name": "打開影片，一格一格看", "suits": ["cool"], "hates": ["joke", "food"], "great": "{a}看到第十七格就懂了：「重心太早出去。」", "ok": "看到眼睛酸，不過找到一個小毛病。", "bad": "{a}看到自己的慢動作，心情更糟了。", "fx": {"points": 35}},
		{"name": "先別練了，去吃宵夜", "suits": ["food", "joke", "luck"], "great": "三碗麵下肚，{a}說：「其實也沒那麼嚴重嘛。」", "ok": "老闆多送了一顆滷蛋，明天又是新的一天。", "fx": {"mood": 1}}]},
	{"id": "socks", "title": "不洗的幸運襪子", "who": "high", "text": "{a}最近手感火燙，原因是一雙已經三個禮拜沒洗的襪子。休息室開始有人戴口罩。", "options": [
		{"name": "尊重傳統，買個密封盒", "cost": 15, "suits": ["luck", "cool", "shy"], "great": "{a}慎重地把襪子放進盒子，擺在置物櫃正中央，像在供奉什麼。", "ok": "味道關住了，運氣好像還在。", "fx": {"mood": 1}},
		{"name": "舉辦「猜猜是什麼味道」大賽", "suits": ["joke", "food"], "hates": ["shy"], "great": "第一名猜「過期的藍起司」，{a}笑到從椅子上摔下來。", "ok": "沒有人猜對，但是大家都很開心。", "bad": "{a}紅著臉把襪子藏起來，再也不肯說話。", "fx": {"team": 1}},
		{"name": "直接丟進洗衣機", "suits": ["hot"], "hates": ["luck"], "great": "{a}大喊：「我的實力才不靠襪子！」然後真的多揮了兩百下。", "ok": "洗乾淨了，白色的，原來是白色的。", "bad": "{a}看著洗衣機轉動，覺得自己的好運也被沖走了。", "fx": {"points": 20}}]},
	{"id": "game", "title": "休息室電玩大賽", "two": true, "text": "雨天沒辦法練球，{a}和{b}搬來一台舊遊戲機，問你要不要當裁判。", "options": [
		{"name": "來辦正式的淘汰賽", "suits": ["hot", "joke", "cool"], "hates": ["shy"], "great": "{a}和{b}打到最後一回合，全隊圍著一台小電視大叫。", "ok": "賽程表貼滿整面牆，比球季還認真。", "bad": "太多人圍著看，{a}緊張到按錯鍵，第一輪就出局。", "fx": {"next": "game2", "mood_b": 1}},
		{"name": "兩個人組隊合作破關", "suits": ["shy", "food", "luck"], "great": "{a}和{b}很有默契，連零食都是你一口我一口。", "ok": "卡在第三關，但兩個人聊了好多事。", "fx": {"next": "game2", "mood_b": 1}}]},
	{"id": "game2", "chain": true, "two": true, "title": "總決賽之夜", "text": "電玩大賽打到總決賽，{a}對上{b}。{a}壓力很大，問你該怎麼打。", "options": [
		{"name": "正面對決，不要防守", "suits": ["hot", "joke"], "great": "{a}用最帥的一招結束比賽，全隊把紙箱獎盃舉起來遊行。", "ok": "同歸於盡，兩個人一起舉起獎盃。", "fx": {"keep": "trophy", "mood_b": 1}},
		{"name": "他前三場都從左邊進攻", "suits": ["cool", "shy"], "great": "{a}看懂了對手的習慣，一次都沒被打中。", "ok": "{b}突然改從右邊來，不過過程很精彩。", "fx": {"keep": "trophy"}},
		{"name": "先吃個炸雞桶補充能量", "cost": 25, "suits": ["food", "luck"], "great": "油油的手指反而按得更快，{a}奪冠！炸雞的骨頭排成了一個「勝」字。", "ok": "搖桿有點滑，但沒有人在意。", "fx": {"keep": "trophy", "team": 1}}]},
	{"id": "fan", "title": "門口的小球迷", "text": "一個小朋友在門口等了兩個小時，手上的球衣是用奇異筆自己畫的，背號是{a}的。", "options": [
		{"name": "請{a}出去跟他玩傳接球", "suits": ["hot", "joke"], "great": "玩到天黑，小朋友說長大要跟{a}一樣。{a}一路笑著回家。", "ok": "小朋友接到球的時候，叫得比全場還大聲。", "fx": {"next": "fan2"}},
		{"name": "幫{a}安靜地送一顆簽名球", "suits": ["shy", "cool", "luck"], "great": "{a}在球上寫了一行很小的字：「謝謝你來看我。」", "ok": "小朋友抱著球，一直揮手到看不見為止。", "fx": {"next": "fan2"}},
		{"name": "請小朋友一起吃便當", "cost": 15, "suits": ["food"], "great": "{a}把自己的雞腿給了他。這是最高等級的友情。", "ok": "小朋友吃得比捕手還多。", "fx": {"next": "fan2"}}]},
	{"id": "fan2", "chain": true, "title": "一封皺皺的信", "text": "小球迷寄信來了：「我明天要開刀，有一點怕。」{a}看完，很久沒有說話。", "options": [
		{"name": "全隊錄影片幫他加油", "suits": ["hot", "joke", "food"], "great": "{a}帶頭大喊他的名字，喊到沙啞。手術很順利。", "ok": "影片晃得很厲害，但他看了二十遍。", "fx": {"keep": "letter", "team": 1}},
		{"name": "陪{a}去醫院看他", "suits": ["shy", "cool", "luck"], "great": "{a}把自己的護腕戴在他手上。隔天，手術很順利。", "ok": "兩個人都不太會聊天，就一起看完了一場比賽。", "fx": {"keep": "letter", "points": 30}}]},
	{"id": "plant", "title": "快枯掉的仙人掌", "text": "{a}在角落發現一盆仙人掌，已經歪一邊了。「教練，它還有救嗎？」", "options": [
		{"name": "排澆水輪值表", "suits": ["cool", "shy"], "great": "{a}把濕度、日照、水量全部記在小本子上。", "ok": "結果每個人都多澆了一次，仙人掌有點喘不過氣。", "fx": {"next": "plant2"}},
		{"name": "對它說勵志的話", "suits": ["hot", "joke", "luck"], "hates": ["cool"], "great": "{a}每天對它大喊「你可以的！」，仙人掌好像真的站直了一點。", "ok": "仙人掌沒有反應，但路過的隊友被激勵了。", "bad": "{a}看著你：「植物沒有耳朵。」", "fx": {"next": "plant2"}},
		{"name": "查一下能不能吃", "suits": ["food"], "hates": ["shy", "luck"], "great": "{a}眼睛一亮，查完決定先把它養胖。", "ok": "查到一半，大家突然都覺得它很可愛。", "bad": "{a}把盆栽抱得緊緊的，離你遠遠的。", "fx": {"next": "plant2"}}]},
	{"id": "plant2", "chain": true, "title": "仙人掌冒出一顆東西", "text": "仙人掌頂端長出一顆小小的綠點。{a}緊張地問你：「這是花，還是生病了？」", "options": [
		{"name": "是花，相信它", "suits": ["hot", "luck", "shy", "joke"], "great": "三天後，一朵粉紅色的花。{a}請全隊來拍照。", "ok": "真的是花，只開了一個晚上，剛好大家都在。", "fx": {"keep": "cactus", "team": 1}},
		{"name": "拍照問問植物學家", "suits": ["cool", "food"], "great": "是花，而且會結果，可以做成果醬。{a}非常期待。", "ok": "專家回信：恭喜，你們養得比我好。", "fx": {"keep": "cactus", "points": 20}}]},
	{"id": "song", "title": "半夜的吉他聲", "text": "休息室傳來走音的吉他聲，{a}正在寫隊歌，看到你就把譜藏到背後。", "options": [
		{"name": "加入，用球棒打節奏", "suits": ["hot", "joke"], "great": "你們唱到警衛來敲門，警衛聽完也加入合音。", "ok": "節奏有點亂，但很有氣勢。", "fx": {"next": "song2"}},
		{"name": "坐下來安靜聽完", "suits": ["shy", "cool"], "great": "{a}唱完第一次抬起頭：「真的還可以嗎？」", "ok": "副歌很好聽，就是一直唱錯隊名。", "fx": {"next": "song2"}},
		{"name": "建議歌詞加入滷肉飯", "suits": ["food", "luck"], "great": "{a}拍了一下大腿：「我就覺得少了什麼！」", "ok": "第二段變成菜單，意外地押韻。", "fx": {"next": "song2"}}]},
	{"id": "song2", "chain": true, "title": "隊歌首唱", "text": "球團想在開賽前播隊歌，問{a}要不要親自上場唱。", "options": [
		{"name": "上！全場都是你的合音", "suits": ["hot", "joke", "luck"], "hates": ["shy"], "great": "第一句破音，第二句全場接著唱。{a}的麥克風舉向看台，久久不放。", "ok": "唱得普普通通，掌聲轟轟烈烈。", "bad": "{a}忘詞了，站在中線整整一分鐘。後來是觀眾幫他唱完的。", "fx": {"keep": "song", "team": 1}},
		{"name": "放錄音，大家一起對嘴", "suits": ["shy", "cool", "food"], "great": "沒有人知道是誰唱的，只有{a}偷偷笑著。", "ok": "對嘴對得亂七八糟，反而很可愛。", "fx": {"keep": "song", "team": 1}}]},
	{"id": "grandma", "title": "阿嬤來探班", "text": "{a}的阿嬤提著兩大鍋滷肉走進休息室：「你們都太瘦了！」", "options": [
		{"name": "再來三碗", "suits": ["food", "hot", "joke"], "great": "你和{a}一起吃到第五碗，阿嬤宣布你也是她的孫子。", "ok": "你吃到第三碗投降，阿嬤還在添飯。", "fx": {"next": "grandma2", "team": 1}},
		{"name": "請阿嬤說{a}小時候的事", "suits": ["cool", "luck"], "hates": ["shy"], "great": "原來{a}小時候拿掃把當球棒，打破過整條街的窗戶。他自己也聽得津津有味。", "ok": "阿嬤說了兩個小時，還帶了照片。", "bad": "阿嬤拿出包尿布的照片，{a}躲進置物櫃裡不肯出來。", "fx": {"next": "grandma2"}},
		{"name": "幫阿嬤留一個最好的位子", "suits": ["shy", "cool"], "great": "{a}那天每次上場都往那個位子看一眼。", "ok": "阿嬤在看台上睡著了，睡得很香。", "fx": {"next": "grandma2"}}]},
	{"id": "grandma2", "chain": true, "title": "滷肉的祕密", "text": "阿嬤說要把配方傳給{a}，但是要先通過考驗：煮一鍋給全隊吃。", "options": [
		{"name": "陪{a}在廚房試一整晚", "suits": ["hot", "shy", "food"], "great": "第七鍋的時候，{a}嚐了一口就不說話了。就是這個味道。", "ok": "前三鍋可以當輪胎，第四鍋終於像樣了。", "fx": {"keep": "recipe", "team": 1}},
		{"name": "把每一步都量成幾克幾分鐘", "suits": ["cool"], "hates": ["joke"], "great": "{a}做出一份精準到小數點的配方，阿嬤看了說：「差不多啦。」", "ok": "阿嬤的「一點點」原來是四十七克。", "bad": "{a}量到一半打瞌睡，醬油倒了一整瓶。阿嬤嘆口氣，自己示範了一次。", "fx": {"keep": "recipe", "points": 20}},
		{"name": "先拜過灶神再說", "suits": ["luck", "joke"], "great": "{a}拜完，鍋蓋自己跳了一下。滷肉香到隔壁球隊都來敲門。", "ok": "灶神有沒有來不知道，隊友倒是都來了。", "fx": {"keep": "recipe"}}]},
	{"id": "oldman", "title": "拿著舊球的老先生", "text": "一位老先生遞給{a}一顆發黃的球：「這是二十年前這裡打出來的界外球，我想還給球場。」", "options": [
		{"name": "請老先生來開球", "suits": ["hot", "joke", "luck"], "great": "{a}蹲著接球。球在地上彈了四下，全場起立鼓掌。", "ok": "球很慢，掌聲很久。", "fx": {"keep": "ball"}},
		{"name": "聽他說那天的比賽", "suits": ["shy", "cool", "food"], "great": "老先生記得每一局。{a}聽完，把球放在休息室最顯眼的地方。", "ok": "原來那天也下著雨，主場輸了，但他還是記得很清楚。", "fx": {"keep": "ball"}}]},
	{"id": "radio", "title": "壞掉的收音機", "text": "倉庫裡有一台舊收音機，{a}抱著它問你：「修得好嗎？」", "options": [
		{"name": "拆開來一個一個零件檢查", "suits": ["cool", "shy"], "great": "{a}找到一條斷掉的線。接上去的那一秒，傳出了棒球轉播。", "ok": "多出三顆螺絲，但是有聲音了。", "fx": {"keep": "radio"}},
		{"name": "大力拍它一下", "suits": ["hot", "joke"], "hates": ["cool"], "great": "啪！收音機響了，{a}看著自己的手掌：「我果然是天才。」", "ok": "拍到第九下終於響了，手也腫了。", "bad": "天線飛出去，插在天花板上。{a}默默地看著你。", "fx": {"keep": "radio"}},
		{"name": "放在有太陽的地方曬一曬", "suits": ["luck", "food"], "great": "{a}在旁邊放了三顆橘子拜託它。傍晚，它自己響了。", "ok": "曬了一天，真的就好了，誰也不知道為什麼。", "fx": {"keep": "radio"}}]},
	{"id": "won", "when": "won", "title": "贏球之後", "text": "剛贏了一場，{a}在休息室裡走來走去，明顯還想做點什麼。", "options": [
		{"name": "冰桶，開潑！", "suits": ["hot", "joke"], "hates": ["shy", "cool"], "great": "{a}追著全隊跑了三圈，最後被大家一起倒了一桶。", "ok": "地板溼了一個禮拜，值得。", "bad": "{a}剛換好乾淨的衣服。剛換好。", "fx": {"team": 1}},
		{"name": "叫一桌好菜", "cost": 30, "suits": ["food", "luck"], "great": "{a}舉起雞腿致詞，內容全部都是關於雞腿。", "ok": "大家聊到打烊，老闆還送了一盤水果。", "fx": {"team": 1}},
		{"name": "記下今天做對的事", "suits": ["cool", "shy"], "great": "{a}寫滿一整頁，最後一行是「謝謝教練」。", "ok": "寫了三點，第三點是「運氣不錯」。", "fx": {"points": 35}}]},
	{"id": "lost", "when": "lost", "title": "輸球的巴士上", "text": "輸球之後，巴士上一片安靜。{a}坐在最後一排看著窗外。", "options": [
		{"name": "坐到他旁邊，不說話", "suits": ["shy", "cool"], "great": "開了四十分鐘，{a}輕輕說：「下次不會了。」", "ok": "他把耳機分了一邊給你。", "fx": {"mood": 1}},
		{"name": "站起來喊「下一場討回來」", "suits": ["hot"], "hates": ["shy"], "great": "{a}第一個跳起來回應，司機差點踩煞車。", "ok": "稀稀落落的掌聲，慢慢變大聲。", "bad": "所有人都轉頭看{a}，他把帽子拉得更低了。", "fx": {"team": 1}},
		{"name": "叫司機在夜市停一下", "cost": 20, "suits": ["food", "joke", "luck"], "great": "{a}抱著五袋小吃上車，還撈到一隻金魚。整車又吵了起來。", "ok": "雞蛋糕治好了一半的心情。", "fx": {"mood": 1}}]},
	{"id": "nerves", "who": "pit", "title": "牛棚裡的手抖", "text": "下一場是大比賽，{a}在牛棚裡拿著球，手一直在抖。", "options": [
		{"name": "一起看對手的打擊數據", "suits": ["cool"], "hates": ["food", "joke"], "great": "{a}看完就平靜了：「外角低，全部都是外角低。」", "ok": "數字看多了，好像也沒那麼可怕。", "bad": "{a}只看到對手打擊率三成五，抖得更厲害了。", "fx": {"points": 30}},
		{"name": "把好運借給他", "suits": ["luck", "shy"], "great": "你把口袋裡的硬幣放進他手心。{a}握緊它，手不抖了。", "ok": "{a}笑了：「這是十元硬幣吧。」", "fx": {"mood": 1}},
		{"name": "講一個很冷的笑話", "suits": ["joke", "hot", "food"], "great": "「投手最怕什麼水果？芭樂。」{a}笑到蹲在地上，手也不抖了。", "ok": "太冷了，捕手去穿了外套。", "fx": {"mood": 1}}]},
	{"id": "rivalry", "two": true, "who": "bat", "title": "誰比較快", "text": "{a}和{b}吵了三天，到底誰跑得比較快。今天終於要你評評理。", "options": [
		{"name": "現在就到場上比", "suits": ["hot", "joke"], "great": "{a}衝過終點還停不下來，直接跑進了販賣部。", "ok": "同時到，兩個人躺在草地上笑。", "fx": {"points": 30, "mood_b": 1}},
		{"name": "拿碼表測十次取平均", "suits": ["cool"], "hates": ["food"], "great": "{a}贏了零點零二秒，心滿意足地把數字貼在牆上。", "ok": "差距比眨眼還短，兩個人都說自己贏。", "bad": "測到第六次，{a}餓到走不動了。", "fx": {"points": 40}},
		{"name": "輸的請喝飲料，贏的也請", "suits": ["food", "shy", "luck"], "great": "{a}想了一下才發現不對，但飲料已經喝完了。", "ok": "最後是你請的。", "cost": 15, "fx": {"mood_b": 1}}]},
	{"id": "dream", "title": "{a}的怪夢", "text": "{a}說昨晚夢到自己變成一顆球，被打到月球上，還見到了兔子。", "options": [
		{"name": "這是要打全壘打的預兆", "suits": ["luck", "hot"], "hates": ["cool"], "great": "{a}握緊拳頭：「我就知道！」整天的球都往天上飛。", "ok": "{a}半信半疑，還是多練了一組。", "bad": "{a}看著你：「夢只是大腦在整理記憶。」", "fx": {"points": 25}},
		{"name": "兔子有請你吃麻糬嗎", "suits": ["food", "joke"], "great": "「有！」{a}說得口沫橫飛，下午全隊都在吃麻糬。", "ok": "「沒有。」{a}突然覺得有點可惜。", "fx": {"mood": 1}},
		{"name": "壓力太大了，今天早點休息", "suits": ["shy", "cool"], "great": "{a}點點頭，這禮拜第一次睡滿八小時。", "ok": "{a}躺下就睡著了，這次夢到自己是一隻手套。", "fx": {"mood": 1}}]},
	{"id": "tv", "title": "電視台要來採訪", "text": "電視台想拍「{a}的一天」，攝影機已經到門口了。", "options": [
		{"name": "拍！還要有出場音樂", "suits": ["joke", "hot"], "hates": ["shy"], "great": "{a}從煙霧裡走出來，收視率創下新高。", "ok": "煙霧太多，前三分鐘什麼都看不到。", "bad": "{a}對著鏡頭說了一句「你好」，然後愣住了十秒。", "fx": {"coins": 40}},
		{"name": "改成拍他安靜練球就好", "suits": ["shy", "cool"], "great": "沒有旁白，只有球聲。導播說這是他拍過最美的五分鐘。", "ok": "有點無聊，但很真實。", "fx": {"points": 25}},
		{"name": "帶攝影機去吃他最愛的店", "suits": ["food", "luck"], "great": "{a}介紹了十二道菜，隔天店門口排到巷子外。", "ok": "老闆比{a}還會講。", "fx": {"coins": 30}}]},
	{"id": "book", "title": "床頭的一本書", "text": "{a}偷偷在看一本書，封面被報紙包起來了。被你發現的時候，他整個人跳了起來。", "options": [
		{"name": "跟他借來看", "suits": ["shy", "food", "luck"], "great": "是食譜，還有一篇寫給自己的加油信。{a}說：「不要告訴別人喔。」", "ok": "是一本推理小說，兇手被他用螢光筆畫出來了。", "fx": {"mood": 1}},
		{"name": "猜書名，猜錯做十下伏地挺身", "suits": ["joke", "hot"], "great": "你做了八十下還沒猜到。{a}笑著陪你做完。", "ok": "《如何不被教練發現》。你們都笑了。", "fx": {"points": 25}},
		{"name": "推薦他一本運動心理學", "suits": ["cool"], "hates": ["joke"], "great": "{a}三天就看完，還寫了心得要跟你討論。", "ok": "書很厚，拿來墊枕頭也很剛好。", "bad": "{a}翻了兩頁就睡著了，口水滴在第三頁。", "fx": {"points": 35}}]},
	{"id": "umbrella", "two": true, "title": "一把傘", "text": "突然下大雨，{a}和{b}都沒帶傘，你手上只有一把。", "options": [
		{"name": "給他們兩個，自己用跑的", "suits": ["shy", "luck", "food"], "great": "隔天，你的桌上放著一碗薑湯，沒有寫是誰放的，但字條的字是{a}的。", "ok": "兩個人撐一把小傘，一人濕一邊。", "fx": {"mood_b": 1}},
		{"name": "三個人一起淋雨跑回去", "suits": ["hot", "joke"], "hates": ["cool"], "great": "{a}在水坑裡練滑壘，{b}當裁判：「安全上壘！」", "ok": "全身溼透，莫名地開心。", "bad": "{a}淡淡地說：「感冒的機率提高了。」然後打了一個噴嚏。", "fx": {"mood_b": 1, "points": 15}},
		{"name": "看雷達，再等十二分鐘就停", "suits": ["cool"], "great": "十二分鐘整，雨停了。{a}第一次用尊敬的眼神看你。", "ok": "等了四十分鐘，不過聊了很多。", "fx": {"points": 20}}]},
]
