extends Node
## 修煉場的背景音樂：一邊播一邊編的古箏小曲。旋律只用五聲音階，怎麼走都不會難聽。
## 每一段是「主題、主題、變化、主題」，每八段換一個新主題。走背景音效的匯流排，跟著主選單的開關靜音。

const DojoSfx := preload("res://scripts/dojo/dojo_sfx.gd")
const Sfx := preload("res://scripts/game/sfx.gd")
const STEPS := 8                       # 一段有幾拍
const SCALE := [0, 2, 4, 7, 9]         # 宮商角徵羽（半音）
## beat：一拍幾秒；rest：旋律休息的機率；shift：移調（半音）；drum：每一拍敲的木魚或鼓（. 是不敲）
const MOODS := {
	"calm": {"beat": 0.46, "rest": 0.42, "shift": 0, "drum": "........"},
	"pond": {"beat": 0.62, "rest": 0.55, "shift": -3, "drum": "........"},
	"drill": {"beat": 0.27, "rest": 0.3, "shift": 2, "drum": "w..ww.w."},
	"storm": {"beat": 0.31, "rest": 0.35, "shift": -5, "drum": "t..t.tw."},
}

var mood := ""                         # 空字串是停止
var rng := RandomNumberGenerator.new()

var _players: Array[AudioStreamPlayer] = []
var _turn := 0
var _strings: AudioStreamWAV
var _drums := {}
var _theme: Array[int] = []            # 每一拍的音（音階上的第幾個），-1 是休息
var _turned: Array[int] = []           # 變化的那一段
var _step := 0
var _wait := 0.0


func _ready() -> void:
	rng.randomize()
	set_process(false)
	for _i in 8:
		var p := AudioStreamPlayer.new()
		if AudioServer.get_bus_index(Sfx.BACKGROUND_BUS) >= 0:
			p.bus = Sfx.BACKGROUND_BUS
		add_child(p)
		_players.append(p)


func play(p_mood: String) -> void:
	if p_mood == mood:
		return
	mood = p_mood
	_step = 0
	_wait = 0.5
	set_process(mood != "")
	if mood == "":
		return
	if _strings == null:
		_strings = Sfx._to_wav(DojoSfx._pluck(196.0, 2.2), DojoSfx.RATE)
		_drums = {"w": Sfx._to_wav(DojoSfx.make("wood"), DojoSfx.RATE), "t": Sfx._to_wav(DojoSfx.make("thud"), DojoSfx.RATE)}
	_compose()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = maxf(_wait + float(MOODS[mood]["beat"]), 0.05)     # 畫面卡住時不要一口氣補好幾拍
	for n in notes(_step):
		_sound(n)
	_step += 1
	if _step >= STEPS * 32:
		_step = 0
		_compose()


## 第 step 拍要出的聲音：{"drum"} 或 {"semi", "db"}。
func notes(step: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var info: Dictionary = MOODS[mood]
	var at := step % STEPS
	var bar := step / STEPS
	var line := _turned if bar % 4 == 2 else _theme
	if line[at] >= 0:
		out.append({"semi": pitch_of(line[at]) + int(info["shift"]), "db": -17.0 if at % 4 == 0 else -20.0})
	if at == 0:      # 每一段開頭一個低音，根音和五音輪流
		out.append({"semi": (-12 if bar % 2 == 0 else -5) + int(info["shift"]), "db": -18.0})
	var drum: String = info["drum"][at]
	if drum != "." and bar >= 2:
		out.append({"drum": drum, "db": -25.0})
	return out


static func pitch_of(degree: int) -> int:
	return SCALE[degree % SCALE.size()] + 12 * (degree / SCALE.size())


## 編一段新主題：大多走一兩步，偶爾跳一下，最後回到主音。
func _compose() -> void:
	_theme = _line(rng.randi_range(4, 7))
	_turned = _theme.duplicate()
	var tail := _line(rng.randi_range(6, 9))
	for i in range(STEPS / 2, STEPS):
		_turned[i] = tail[i]


func _line(from: int) -> Array[int]:
	var out: Array[int] = []
	var now := from
	for i in STEPS:
		if i > 0 and i < STEPS - 2 and rng.randf() < float(MOODS[mood]["rest"]):
			out.append(-1)
			continue
		out.append(now)
		now = clampi(now + [-2, -1, -1, 1, 1, 2, 3][rng.randi_range(0, 6)], 1, 11)
	out[STEPS - 2] = 5
	out[STEPS - 1] = -1
	return out


func _sound(n: Dictionary) -> void:
	var p := _players[_turn]
	_turn = (_turn + 1) % _players.size()
	p.stream = _drums[n["drum"]] if n.has("drum") else _strings
	p.pitch_scale = 1.0 if n.has("drum") else pow(2.0, int(n["semi"]) / 12.0)
	p.volume_db = n["db"]
	p.play()
