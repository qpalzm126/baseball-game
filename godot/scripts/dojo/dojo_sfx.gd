extends Node
## 修煉場的音效：撥弦、銅鑼、劈柴、雷聲，全部用程式合成。第一次用到才產生，之後重複使用。

const Sfx := preload("res://scripts/game/sfx.gd")
const RATE := 22050
const VOLUME := {"pluck": -9.0, "tick": -14.0, "gong": -8.0, "chop": -5.0, "thud": -7.0, "wood": -11.0, "thunder": -6.0, "splash": -10.0, "jump": -14.0, "meow": -8.0}

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _turn := 0


func _ready() -> void:
	for _i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


## 先把這些音效做好，遊戲中第一次播放才不會卡一下。
func prepare() -> void:
	for n: String in VOLUME:
		_stream(n)


func play(sound: String, pitch := 1.0) -> void:
	var p := _players[_turn]
	_turn = (_turn + 1) % _players.size()
	p.stream = _stream(sound)
	p.volume_db = VOLUME.get(sound, -8.0)
	p.pitch_scale = clampf(pitch, 0.3, 3.0)
	p.play()


func _stream(sound: String) -> AudioStreamWAV:
	if not _streams.has(sound):
		_streams[sound] = Sfx._to_wav(make(sound), RATE)
	return _streams[sound]


static func make(sound: String) -> PackedFloat32Array:
	match sound:
		"pluck":
			return _pluck(392.0, 0.7)
		"gong":
			return _tones([[196, 1.0], [293, 0.6], [411, 0.45], [587, 0.25]], 1.1, 3.6)
		"tick":
			return _tones([[880, 1.0]], 0.09, 40.0)
		"chop":
			return _noise(0.16, 34.0, 0.55, 180.0)
		"thud":
			return _noise(0.22, 20.0, 0.12, 95.0)
		"wood":
			return _tones([[520, 1.0], [1130, 0.5]], 0.1, 42.0)
		"splash":
			return _noise(0.5, 7.0, 0.35, 0.0)
		"thunder":
			return _noise(0.7, 5.5, 0.16, 62.0)
		"jump":
			return _sweep(300.0, 720.0, 0.16)
	return _sweep(760.0, 520.0, 0.32)      # meow


## Karplus–Strong 撥弦。
static func _pluck(freq: float, length: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(RATE * length))
	var n := int(RATE / freq)
	for i in s.size():
		s[i] = randf_range(-1.0, 1.0) if i < n else (s[i - n] + s[maxi(0, i - n - 1)]) * 0.497
	return s


static func _tones(parts: Array, length: float, decay: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(RATE * length))
	for i in s.size():
		var at := float(i) / RATE
		for p: Array in parts:
			s[i] += sin(TAU * float(p[0]) * at) * float(p[1]) * exp(-at * decay)
	return s


static func _noise(length: float, decay: float, bright: float, body: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(RATE * length))
	var lp := 0.0
	for i in s.size():
		var at := float(i) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * bright
		s[i] = (lp + sin(TAU * body * at) * 0.7) * exp(-at * decay)
	return s


static func _sweep(from: float, to: float, length: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(RATE * length))
	var phase := 0.0
	for i in s.size():
		var f := float(i) / s.size()
		phase += lerpf(from, to, f) / RATE
		s[i] = (sin(TAU * phase) + sin(TAU * phase * 2.0) * 0.4) * sin(PI * f)
	return s
