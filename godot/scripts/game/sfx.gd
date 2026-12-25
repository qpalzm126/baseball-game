extends Node
## 所有音效都是程式即時合成的，不需要外部音檔：
## 擊球聲（依擊球品質從清脆「鏗」到悶悶的「咚」）、捕手手套、揮棒風聲、觀眾背景聲與歡呼。

const RATE := 44100
## 觀眾聲、歡呼與風琴走這條匯流排，可以整組靜音，不影響擊球、手套等音效。
const BACKGROUND_BUS := &"Background"

var _crack_good: AudioStreamWAV
var _crack_ok: AudioStreamWAV
var _crack_bad: AudioStreamWAV
var _mitt: AudioStreamWAV
var _whoosh: AudioStreamWAV
var _thud: AudioStreamWAV
var _crowd: AudioStreamWAV
var _boom: AudioStreamWAV
var _charge: AudioStreamWAV

var _players: Array[AudioStreamPlayer] = []
var _crowd_player: AudioStreamPlayer
var _cheer_player: AudioStreamPlayer
var _cheer_tween: Tween


func _ready() -> void:
	if AudioServer.get_bus_index(BACKGROUND_BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BACKGROUND_BUS)
	_crack_good = _make_crack(1.0)
	_crack_ok = _make_crack(0.5)
	_crack_bad = _make_crack(0.1)
	_mitt = _make_mitt()
	_whoosh = _make_whoosh()
	_thud = _make_thud()
	_crowd = _make_crowd()
	_make_later.call_deferred()
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_crowd_player = AudioStreamPlayer.new()
	_crowd_player.stream = _crowd
	_crowd_player.volume_db = -20.0
	_crowd_player.bus = BACKGROUND_BUS
	add_child(_crowd_player)
	_crowd_player.play()
	_cheer_player = AudioStreamPlayer.new()
	_cheer_player.stream = _crowd
	_cheer_player.pitch_scale = 1.25
	_cheer_player.volume_db = -60.0
	_cheer_player.bus = BACKGROUND_BUS
	add_child(_cheer_player)


## 開場畫面用不到的聲音，等畫面出來以後再合成，開場比較快。
func _make_later() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_boom = _make_boom()
	await get_tree().process_frame
	_charge = _make_charge()


func set_background_enabled(on: bool) -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(BACKGROUND_BUS), not on)


## 觀眾的背景聲。在修煉場裡沒有觀眾。
func set_crowd_enabled(on: bool) -> void:
	_crowd_player.stream_paused = not on


func _play(stream: AudioStream, volume_db := 0.0, pitch := 1.0, bus := &"Master") -> void:
	if stream == null:
		return
	for p in _players:
		if not p.playing:
			p.stream = stream
			p.bus = bus
			p.volume_db = volume_db
			p.pitch_scale = pitch
			p.play()
			return
	_players[0].stream = stream
	_players[0].bus = bus
	_players[0].play()


## quality 0–1：越接近 1 越清脆響亮。
func play_crack(quality: float) -> void:
	var pitch := randf_range(0.96, 1.04)
	if quality > 0.7:
		_play(_crack_good, 0.0, pitch)
	elif quality > 0.35:
		_play(_crack_ok, -2.0, pitch)
	else:
		_play(_crack_bad, -3.0, pitch)


func play_mitt() -> void:
	_play(_mitt, -1.0, randf_range(0.95, 1.05))


func play_whoosh() -> void:
	_play(_whoosh, -8.0, randf_range(0.9, 1.1))


func play_thud() -> void:
	_play(_thud, -10.0, randf_range(0.9, 1.1))


## 球打到打者身體的悶響。
func play_body_hit() -> void:
	_play(_thud, 0.0, randf_range(0.7, 0.8))


## 觀眾歡呼：intensity 0–1。
func cheer(intensity: float, hold := 1.5) -> void:
	if _cheer_tween:
		_cheer_tween.kill()
	if not _cheer_player.playing:
		_cheer_player.play(randf() * 4.0)
	var peak := lerpf(-16.0, -2.0, clampf(intensity, 0.0, 1.0))
	_cheer_tween = create_tween()
	_cheer_tween.tween_property(_cheer_player, "volume_db", peak, 0.35)
	_cheer_tween.tween_interval(hold)
	_cheer_tween.tween_property(_cheer_player, "volume_db", -60.0, 2.0)


## 煙火爆開的聲音，照距離延遲（音速）並變小聲。
func firework(distance: float) -> void:
	get_tree().create_timer(distance / 343.0, true, false, true).timeout.connect(
		func() -> void: _play(_boom, -6.0 - distance * 0.03, randf_range(0.85, 1.15)))


## 球場風琴的「Charge!」，奏完觀眾跟著喊。
func charge() -> void:
	_play(_charge, -7.0, 1.0, BACKGROUND_BUS)
	get_tree().create_timer(1.45).timeout.connect(func() -> void: cheer(0.75, 0.5))


## 歡呼聲現在有多大：0 = 只有背景聲，1 = 最大聲。
func cheer_level() -> float:
	return clampf((_cheer_player.volume_db + 18.0) / 16.0, 0.0, 1.0) if _cheer_player.playing else 0.0


func groan() -> void:
	cheer(0.15, 0.4)


# ---------- 合成 ----------

static func _to_wav(samples: PackedFloat32Array, rate: int, loop := false) -> AudioStreamWAV:
	var peak := 0.0001
	for v in samples:
		peak = maxf(peak, absf(v))
	var gain := 0.9 / peak
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i] * gain, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


## 擊球聲：瞬間的噪音衝擊 + 球棒的金屬/木頭共鳴 + 球場回音。
static func _make_crack(tone: float) -> AudioStreamWAV:
	var n := int(RATE * 0.7)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := randf_range(-1.0, 1.0)
		lp += (noise - lp) * lerpf(0.25, 0.9, tone)
		var click := lp * exp(-t / lerpf(0.010, 0.004, tone)) * 1.2
		var ring := (sin(TAU * 1320.0 * t) * 0.55 + sin(TAU * 2140.0 * t) * 0.35 + sin(TAU * 3470.0 * t) * 0.18) * exp(-t / 0.055) * tone
		var body := sin(TAU * 190.0 * t) * exp(-t / 0.035) * (1.1 - tone) * 0.9
		s[i] = click + ring + body
	# 球場回音
	for echo in [[0.085, 0.22], [0.16, 0.12], [0.27, 0.06]]:
		var d := int(RATE * float(echo[0]))
		var g: float = echo[1]
		for i in range(n - 1, d - 1, -1):
			s[i] += s[i - d] * g
	return _to_wav(s, RATE)


static func _make_mitt() -> AudioStreamWAV:
	var n := int(RATE * 0.25)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * 0.18
		s[i] = lp * exp(-t / 0.012) * 1.6 + sin(TAU * 105.0 * t) * exp(-t / 0.028) * 0.8
	for i in range(n - 1, int(RATE * 0.09) - 1, -1):
		s[i] += s[i - int(RATE * 0.09)] * 0.15
	return _to_wav(s, RATE)


static func _make_whoosh() -> AudioStreamWAV:
	var n := int(RATE * 0.32)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / n
		lp += (randf_range(-1.0, 1.0) - lp) * lerpf(0.08, 0.35, t)
		lp2 += (lp - lp2) * 0.5
		var env := pow(sin(PI * t), 2.0) * (0.4 + 0.6 * t)
		s[i] = (lp - lp2 * 0.6) * env
	return _to_wav(s, RATE)


static func _make_thud() -> AudioStreamWAV:
	var n := int(RATE * 0.18)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * 0.08
		s[i] = lp * exp(-t / 0.02) * 2.0 + sin(TAU * 70.0 * t) * exp(-t / 0.04)
	return _to_wav(s, RATE)


## 球場風琴：每個音由幾個泛音疊成（類似拉桿風琴），加一點旋轉喇叭的顫音與球場回音。
static func _make_charge() -> AudioStreamWAV:
	var notes := [[67, 0.14], [72, 0.14], [76, 0.14], [79, 0.36], [76, 0.17], [79, 0.8]]
	var total := 0.0
	for nt in notes:
		total += float(nt[1])
	var n := int(RATE * (total + 0.6))
	var s := PackedFloat32Array()
	s.resize(n)
	var harmonics := [[1.0, 1.0], [2.0, 0.55], [3.0, 0.5], [4.0, 0.3], [6.0, 0.2], [8.0, 0.12]]
	# 一個週期的波形先算好，之後查表就好
	var wave := PackedFloat32Array()
	wave.resize(2048)
	for i in 2048:
		for h in harmonics:
			wave[i] += sin(TAU * i / 2048.0 * float(h[0])) * float(h[1])
	var start := 0.0
	for nt in notes:
		var f := 440.0 * pow(2.0, (float(nt[0]) - 69.0) / 12.0)
		var dur: float = nt[1]
		var i0 := int(start * RATE)
		var len := int((dur + 0.03) * RATE)
		var phase := 0.0
		for j in len:
			var t := float(j) / RATE
			var env := minf(1.0, t / 0.01) * clampf((dur + 0.03 - t) / 0.03, 0.0, 1.0)
			phase += 2048.0 * f * (1.0 + 0.004 * sin(TAU * 6.5 * (start + t))) / RATE
			if i0 + j < n:
				s[i0 + j] += wave[int(phase) & 2047] * env
		start += dur
	for echo in [[0.11, 0.3], [0.23, 0.16], [0.37, 0.08]]:
		var d := int(RATE * float(echo[0]))
		var g: float = echo[1]
		for i in range(n - 1, d - 1, -1):
			s[i] += s[i - d] * g
	return _to_wav(s, RATE)


## 煙火：低沉的爆炸加上一串劈啪聲。
static func _make_boom() -> AudioStreamWAV:
	var n := int(RATE * 1.4)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * 0.03
		var crackle := 0.0
		if t > 0.25 and randf() < 0.004 * exp(-(t - 0.25) / 0.5):
			crackle = randf_range(-0.6, 0.6)
		s[i] = lp * exp(-t / 0.18) * 3.0 + crackle
	return _to_wav(s, RATE)


## 觀眾背景聲：低通濾波的噪音 + 緩慢的音量起伏，頭尾交叉淡化成無縫循環。
static func _make_crowd() -> AudioStreamWAV:
	var rate := 22050
	var n := rate * 6
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var bands := []
	for k in 5:
		bands.append([randf_range(0.2, 1.4), randf() * TAU])
	var mod := 0.75
	for i in n:
		lp += (randf_range(-1.0, 1.0) - lp) * 0.22
		lp2 += (lp - lp2) * 0.04
		if i % 32 == 0:              # 音量起伏很慢，不用每個取樣都算
			mod = 0.75
			for b in bands:
				mod += sin(TAU * float(b[0]) * i / rate + float(b[1])) * 0.06
		s[i] = (lp - lp2 * 0.8) * mod
	var fade := rate
	for i in fade:
		var f := float(i) / fade
		s[n - fade + i] = s[n - fade + i] * (1.0 - f) + s[i] * f
	var out := s.slice(fade, n)
	return _to_wav(out, rate, true)
