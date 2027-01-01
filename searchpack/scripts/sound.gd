extends Node
## 효과음. 녹음 파일 없이 시작할 때 코드로 만들어 둔다.

const RATE := 44100
## 소리마다 음을 이어 붙인다: [높이, 시작(초), 길이(초), 크기, 파형, 끝 높이(0이면 그대로)]
const NOTES := {
	hit = [[880, 0.0, 0.07, 0.08, "square", 0], [1320, 0.06, 0.12, 0.08, "square", 0]],
	big = [[660, 0.0, 0.14, 0.08, "square", 0], [880, 0.06, 0.14, 0.08, "square", 0], [1100, 0.12, 0.14, 0.08, "square", 0], [1320, 0.18, 0.14, 0.08, "square", 0]],
	blank = [[190, 0.0, 0.12, 0.05, "triangle", 120]],
	up = [[420, 0.0, 0.2, 0.07, "square", 1000]],
	down = [[500, 0.0, 0.35, 0.08, "saw", 90]],
	coin = [[1500, 0.0, 0.04, 0.05, "square", 0], [2000, 0.04, 0.1, 0.05, "square", 0]],
	cash = [[1200, 0.0, 0.09, 0.05, "square", 0], [1500, 0.045, 0.09, 0.05, "square", 0], [1800, 0.09, 0.09, 0.05, "square", 0]],
	buy = [[330, 0.0, 0.06, 0.05, "triangle", 440]],
	no = [[150, 0.0, 0.14, 0.06, "square", 0]],
	stop = [[240, 0.0, 0.04, 0.05, "square", 0]],
	peg = [[850, 0.0, 0.03, 0.03, "triangle", 0]],
	clink = [[3000, 0.0, 0.05, 0.018, "triangle", 0]],
	swish = [[1500, 0.0, 0.07, 0.03, "saw", 500], [700, 0.02, 0.05, 0.03, "saw", 250]],
	paper = [[700, 0.0, 0.05, 0.03, "saw", 300]],
	beep = [[1400, 0.0, 0.09, 0.07, "square", 0], [1400, 0.13, 0.14, 0.07, "square", 0]],
	none = [[170, 0.0, 0.14, 0.09, "triangle", 150]],
	weigh = [[620, 0.0, 0.03, 0.05, "square", 0], [820, 0.22, 0.05, 0.05, "square", 0]],
	click = [[900, 0.0, 0.025, 0.07, "square", 500]],
	lens = [[1100, 0.0, 0.1, 0.04, "triangle", 1700]],
	pop = [[260, 0.0, 0.08, 0.12, "triangle", 620]],
	thunk = [[110, 0.0, 0.12, 0.3, "triangle", 55], [600, 0.0, 0.03, 0.06, "saw", 200]],
	shutter = [[70, 0.0, 0.3, 0.12, "saw", 95], [85, 0.28, 0.3, 0.12, "saw", 105], [95, 0.56, 0.3, 0.12, "saw", 120], [110, 0.84, 0.3, 0.12, "saw", 140], [125, 1.12, 0.3, 0.12, "saw", 160], [60, 1.75, 0.22, 0.25, "triangle", 40]],
	latch = [[900, 0.0, 0.04, 0.12, "square", 300], [70, 0.62, 0.16, 0.3, "triangle", 45]],
	spin = [[180, 0.0, 0.25, 0.03, "saw", 420]],
	fan3 = [[784, 0.72, 0.16, 0.07, "square", 0], [988, 0.86, 0.16, 0.07, "square", 0], [1175, 1.0, 0.16, 0.07, "square", 0], [1568, 1.14, 0.5, 0.07, "square", 0], [392, 1.14, 0.5, 0.08, "triangle", 0]],
	fan4 = [[523, 0.72, 0.14, 0.07, "square", 0], [659, 0.84, 0.14, 0.07, "square", 0], [784, 0.96, 0.14, 0.07, "square", 0], [1047, 1.08, 0.34, 0.07, "square", 0], [262, 1.08, 0.34, 0.1, "triangle", 0],
		[587, 1.48, 0.14, 0.07, "square", 0], [740, 1.6, 0.14, 0.07, "square", 0], [880, 1.72, 0.14, 0.07, "square", 0], [1175, 1.84, 0.34, 0.07, "square", 0], [294, 1.84, 0.34, 0.1, "triangle", 0],
		[1047, 2.26, 0.9, 0.06, "square", 0], [1319, 2.26, 0.9, 0.05, "square", 0], [1568, 2.26, 0.9, 0.05, "square", 0], [262, 2.26, 0.9, 0.11, "triangle", 0]],
	jack = [[523, 0.0, 0.2, 0.09, "square", 0], [659, 0.09, 0.2, 0.09, "square", 0], [784, 0.18, 0.2, 0.09, "square", 0], [1047, 0.27, 0.2, 0.09, "square", 0],
		[784, 0.36, 0.2, 0.09, "square", 0], [1047, 0.45, 0.2, 0.09, "square", 0], [1319, 0.54, 0.2, 0.09, "square", 0]],
}
const JITTER := {peg = 0.18, clink = 0.23, big = 0.0, jack = 0.0, up = 0.0, down = 0.0, shutter = 0.0, latch = 0.0, knock = 0.0, no = 0.0, fan3 = 0.0, fan4 = 0.0} ## 매번 조금씩 다른 높이

## 소리 크기를 종류별로: 0~1
const KIND := {scratch = "뜯기", machine = "도구", money = "돈", win = "당첨", button = "단추와 안내"}
const OF := {coin = "money", clink = "money", cash = "money", pour0 = "money", pour1 = "money", pour2 = "money", hit = "win", big = "win", jack = "win", fan3 = "win", fan4 = "win",
	beep = "machine", none = "machine", weigh = "machine", click = "machine", lens = "machine", tear = "scratch", stop = "machine", peg = "machine", spin = "machine", shutter = "machine", latch = "machine", blank = "machine"}
var vol := {all = 1.0, scratch = 0.5, machine = 0.8, money = 0.8, win = 0.8, button = 0.8}
var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _scratch := AudioStreamPlayer.new()


func _ready() -> void:
	for k in NOTES:
		_streams[k] = _wav(_render(NOTES[k]))
	var r := RandomNumberGenerator.new()
	r.seed = 4
	for k in 3: # 돈이 쏟아지는 소리: 많이 딸수록 길고 촘촘하다
		var list := []
		for i in [7, 18, 40][k]:
			list.append([r.randf_range(2100, 4300), r.randf() * [0.3, 0.7, 1.4][k], r.randf_range(0.05, 0.12), r.randf_range(0.012, 0.03), "triangle", 0])
		_streams["pour%d" % k] = _wav(_render(list))
	var rip := _scratch_noise() # 은박이 찢어지는 소리
	rip.resize(int(RATE * 0.38))
	for i in rip.size(): rip[i] *= 1.7 * pow(1.0 - float(i) / rip.size(), 0.7) * (0.55 + 0.45 * signf(sin(i * 0.011)))
	_streams["tear"] = _wav(rip)
	for i in 20:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	var w := _wav(_scratch_noise())
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = RATE
	_scratch.stream = w
	_scratch.volume_db = -80.0
	add_child(_scratch)
	_scratch.play()


## 이 종류의 소리가 지금 얼마나 큰지. 0.8이면 원래 크기
func gain(kind: String) -> float:
	return vol.all * vol[kind] / 0.8


func play(k: String, db := 0.0, pitch := 1.0) -> void:
	var g := gain(OF.get(k, "button"))
	if g <= 0.0:
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	var j: float = JITTER.get(k, 0.04)
	p.stream = _streams[k]
	p.volume_db = db + linear_to_db(g)
	p.pitch_scale = pitch * (1.0 + randf_range(-j, j))
	p.play()


## 긁는 소리: 손이 빠를수록(speed 0~1) 크고 높게
func scratch(speed: float) -> void:
	var v := minf(0.16, speed * 0.18) * gain("scratch") * 1.6
	_scratch.volume_db = linear_to_db(v) if v > 0.002 else -80.0
	_scratch.pitch_scale = 1.0 + speed * 1.7


func _render(notes: Array) -> PackedFloat32Array:
	var end := 0.0
	for n in notes:
		end = maxf(end, n[1] + n[2])
	var out := PackedFloat32Array()
	out.resize(int(end * RATE) + 1)
	for n in notes:
		var f: float = n[0]
		var count := int(n[2] * RATE)
		var glide: float = pow(n[5] / f, 1.0 / count) if n[5] else 1.0
		var amp: float = n[3]
		var fade: float = pow(0.001 / amp, 1.0 / count)
		var start := int(n[1] * RATE)
		var phase := 0.0
		for i in count:
			var u := phase - floorf(phase)
			var y := 0.0
			match n[4]:
				"square": y = 1.0 if u < 0.5 else -1.0
				"triangle": y = 1.0 - 4.0 * absf(u - 0.5)
				"saw": y = 2.0 * u - 1.0
			out[start + i] += y * amp
			phase += f / RATE
			f *= glide
			amp *= fade
	return out


## 거친 알갱이 소음 1초를 1500Hz 근처만 남겨 만든다
func _scratch_noise() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(RATE)
	var w := TAU * 1500.0 / RATE
	var al := sin(w) / (2.0 * 0.9)
	var a0 := 1.0 + al
	var b := al / a0
	var a1 := -2.0 * cos(w) / a0
	var a2 := (1.0 - al) / a0
	var h := 0.0
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for i in RATE:
		if i % 90 == 0:
			h = 0.35 + randf() * 0.65
		var x := (randf() * 2.0 - 1.0) * h
		var y := b * x - b * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		out[i] = y
	return out


func _wav(data: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	return w
