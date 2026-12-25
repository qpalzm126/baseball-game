extends Node
## 3D 畫質。手機螢幕的像素很多，先限制球場實際要畫的像素；
## 還是跑不順時自動降一級（少畫一點像素、關抗鋸齒、最後關影子），介面文字不受影響。
## 降過的等級會記住，下次開遊戲直接用。

signal changed

const LEVELS := [
	{"scale": 1.0, "msaa": Viewport.MSAA_4X, "shadow": true},
	{"scale": 0.85, "msaa": Viewport.MSAA_2X, "shadow": true},
	{"scale": 0.7, "msaa": Viewport.MSAA_2X, "shadow": true},
	{"scale": 0.6, "msaa": Viewport.MSAA_DISABLED, "shadow": false},
]
const TOUCH_PIXELS := 1.5e6      # 手機上球場最多畫這麼多像素（大約 820×1820）
const SLOW_FPS := 40.0           # 低於這個就算跑不順
const WINDOW := 2.0              # 每次量幾秒
const SLOW_WINDOWS := 3          # 連續幾次跑不順才降級，避免因為一時卡頓就降
const HICCUP := 0.5              # 單一畫面超過幾秒：切到別的分頁或載入中，這次不算

var level := 0
var calm := func() -> bool: return true   # 現在適不適合換畫質（換的瞬間會頓一下，不要在揮棒時換）

var _prefs: ConfigFile
var _touch := false
var _auto := true
var _frames := 0
var _since := 0.0
var _last := 0.0
var _slow := 0


## auto：要不要自動降級（截圖與沒有畫面的測試不要）。
func setup(prefs: ConfigFile, touch: bool, auto: bool) -> void:
	_prefs = prefs
	_touch = touch
	_auto = auto
	process_mode = Node.PROCESS_MODE_ALWAYS
	if auto:
		level = clampi(int(prefs.get_value("video", "level", 0)), 0, LEVELS.size() - 1)


func _ready() -> void:
	get_tree().root.size_changed.connect(apply)
	apply()


## 在 px 個像素的螢幕上，球場要用幾倍的解析度畫。
static func scale_for(px: float, p_level: int, touch: bool) -> float:
	var s: float = LEVELS[p_level]["scale"]
	return s * minf(1.0, sqrt(TOUCH_PIXELS / maxf(px, 1.0))) if touch else s


func apply() -> void:
	var root := get_tree().root
	var l: Dictionary = LEVELS[level]
	root.scaling_3d_scale = scale_for(float(root.size.x) * root.size.y, level, _touch)
	root.msaa_3d = mini(l["msaa"], Viewport.MSAA_2X) if _touch else l["msaa"]   # 手機像素很密，2 倍就夠
	if get_parent().has_meta("sun"):
		(get_parent().get_meta("sun") as DirectionalLight3D).shadow_enabled = l["shadow"]


func _process(_delta: float) -> void:
	if not _auto or level >= LEVELS.size() - 1:
		return
	var now := Time.get_ticks_msec() / 1000.0      # 不用 delta：慢動作會改變它
	if get_viewport().disable_3d or now - _last > HICCUP:
		_restart(now)
	_last = now
	_frames += 1
	_try_lower()
	if level < LEVELS.size() - 1 and now - _since >= WINDOW:
		_measure(_frames / (now - _since))
		_restart(now)


func _restart(now: float) -> void:
	_frames = 0
	_since = now


func _measure(fps: float) -> void:
	_slow = _slow + 1 if fps < SLOW_FPS else 0
	_try_lower()


func _try_lower() -> void:
	if _slow < SLOW_WINDOWS or not calm.call():
		return
	_slow = 0
	level += 1
	_prefs.set_value("video", "level", level)
	apply()
	changed.emit()
