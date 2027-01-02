extends Node3D
## 슬롯 머신: 릴 세 개, 손잡이, 돈 나오는 입, 위쪽 전광판과 전구

const K := preload("res://scripts/kit.gd")
const Game := preload("res://scripts/game.gd")
const ROW := 0.4
const WIDE := 0.56 ## 릴 사이 간격
const MID := 1.62 ## 릴 가운데 높이
const FACE := 0.0 ## 기계 앞면의 z
const MOUTH := Vector3(0, 0.34, 0.02)
const STEP_COLOR: Array[Color] = [Color("fff0c8"), Color("ffd23c"), Color("ff9a1f"), Color("ff4b2b"), Color("ff3fd0")]

signal stopped(reel: int)

var pos: Array[float] = [0, 0, 0]
var mats: Array[ShaderMaterial] = []
var drums: Array[MeshInstance3D] = []
var spin_t := -1.0
var stop_at: Array[float] = [0, 0, 0]
var goal: Array[int] = [0, 0, 0]
var tense := "" ## "bad" 청소기 둘, "good" 비싼 그림 둘
var hope := 0 ## 둘 맞은 그림의 상금 배수
var bars: Array[MeshInstance3D] = []
var lever: Node3D
var pull := 0.0
var board: Label3D
var board2: Label3D
var bulbs: Array[StandardMaterial3D] = []
var inside := OmniLight3D.new()
var glow: StandardMaterial3D
var step := 0
var mood := "" ## "win", "bad"
var level := 0
var power := 0.0
var calm := false
var t := 0.0


func _ready() -> void:
	var red := K.flat(Color("c01822"), 0.25, 0.32)
	var deep := K.flat(Color("7a0c16"), 0.2, 0.45)
	var gold := K.flat(Color("e0a02c"), 0.75, 0.28)
	var dark := K.flat(Color("120c10"), 0, 0.9)
	var iron := K.flat(Color("b9b3ac"), 0.7, 0.3)
	# 몸통: 입과 창을 비워 두고 둘러싼다
	for x in [-1, 1]:
		K.box(self, Vector3(0.24, 2.7, 1.0), red, Vector3(x * 1.06, 1.35, -0.5))
		K.cyl(self, 0.045, 2.6, gold, Vector3(x * 1.17, 1.33, 0.02), Vector3.ZERO, -1, 16)
		K.cyl(self, 0.03, 1.3, iron, Vector3(x * 0.915, MID, 0.04), Vector3.ZERO, -1, 12)
	K.box(self, Vector3(1.9, 0.3, 1.0), red, Vector3(0, 0.85, -0.5))
	K.box(self, Vector3(1.9, 0.1, 1.0), red, Vector3(0, 2.28, -0.5))
	K.box(self, Vector3(2.36, 0.1, 1.05), deep, Vector3(0, 0.05, -0.5))
	for x in [-1, 1]: K.box(self, Vector3(0.44, 0.62, 1.0), red, Vector3(x * 0.73, 0.4, -0.5))
	K.box(self, Vector3(1.9, 0.05, 0.1), gold, Vector3(0, 1.0, 0.02))
	K.box(self, Vector3(1.9, 0.05, 0.1), gold, Vector3(0, 2.25, 0.02))
	# 입
	K.box(self, Vector3(1.0, 0.62, 0.02), dark, Vector3(0, 0.4, -0.75))
	K.box(self, Vector3(1.0, 0.02, 0.8), dark, Vector3(0, 0.11, -0.4))
	for x in [-1, 1]: K.box(self, Vector3(0.05, 0.62, 0.1), gold, Vector3(x * 0.52, 0.4, 0.02))
	K.box(self, Vector3(1.09, 0.05, 0.1), gold, Vector3(0, 0.71, 0.02))
	K.box(self, Vector3(1.09, 0.05, 0.12), gold, Vector3(0, 0.1, 0.03))
	glow = K.glow(Color("ffb545"), 0.6)
	K.box(self, Vector3(0.96, 0.03, 0.03), glow, Vector3(0, 0.675, 0.0))
	inside.position = MOUTH + Vector3(0, 0.05, -0.3)
	inside.omni_range = 1.8
	inside.light_color = Color("ffb04a")
	inside.light_energy = 0.5
	add_child(inside)
	# 릴
	K.box(self, Vector3(1.86, 1.3, 0.02), dark, Vector3(0, MID, -0.46))
	for r in 3: _drum(r)
	for x in [-1, 1]: K.box(self, Vector3(0.05, 1.24, 0.05), gold, Vector3(x * WIDE / 2, MID, -0.005))
	for l in Game.LINES:
		var dy: float = (l[0] - l[2]) * ROW
		var a := K.glow(Color("fff2a0"), 3.0)
		var b := K.box(self, Vector3(Vector2(WIDE * 2, dy).length() + 0.5, 0.026, 0.01), a, Vector3(0, MID + (1 - l[1]) * ROW, 0.045), Vector3(0, 0, rad_to_deg(atan2(dy, WIDE * 2))))
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.visible = false
		bars.append(b)
	# 위 전광판
	K.box(self, Vector3(2.36, 0.72, 0.8), deep, Vector3(0, 2.7, -0.42))
	K.box(self, Vector3(2.16, 0.56, 0.04), dark, Vector3(0, 2.7, 0.0))
	board = K.label(self, "1배", 0.42, Color("fff0c8"), Vector3(0, 2.765, 0.03), Vector3.ZERO, 1.3)
	board2 = K.label(self, "다음 당첨금", 0.13, Color("e9d9b8"), Vector3(0, 2.51, 0.03))
	for i in 34: # 둘레를 도는 전구
		var u := i / 34.0 * 5.68
		var p: Vector2
		if u < 2.24: p = Vector2(-1.12 + u, 0.32)
		elif u < 2.84: p = Vector2(1.12, 0.32 - (u - 2.24))
		elif u < 5.08: p = Vector2(1.12 - (u - 2.84), -0.28)
		else: p = Vector2(-1.12, -0.28 + (u - 5.08))
		var m := K.glow(Color("ffc860"), 1.0)
		bulbs.append(m)
		K.ball(self, 0.035, m, Vector3(p.x, 2.68 + p.y, 0.03), Vector3.ONE, 12)
	# 손잡이
	lever = Node3D.new()
	lever.position = Vector3(1.28, 1.25, -0.1)
	add_child(lever)
	K.cyl(self, 0.11, 0.14, gold, Vector3(1.24, 1.25, -0.1), Vector3(0, 0, 90), -1, 18)
	K.cyl(lever, 0.028, 0.62, iron, Vector3(0.06, 0.31, 0), Vector3.ZERO, -1, 12)
	K.ball(lever, 0.1, K.flat(Color("e01b24"), 0.1, 0.2), Vector3(0.06, 0.66, 0), Vector3.ONE, 20)
	K.spot(self, "spin", Vector3(0.36, 1.1, 0.5), Vector3(1.38, 1.55, 0.0))
	K.spot(self, "spin", Vector3(1.9, 1.3, 0.1), Vector3(0, MID, 0.0))
	K.wall(self, Vector3(6, 3, 0.9), Vector3(0, 2.25, -0.47))
	for x in [-1, 1]: K.wall(self, Vector3(3, 1.0, 0.9), Vector3(x * 2.02, 0.4, -0.47))
	K.wall(self, Vector3(1.2, 1, 0.3), Vector3(0, 0.4, -0.6))


func _drum(r: int) -> void:
	var n := Game.LEN
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rad := ROW * n / TAU
	for i in n:
		var s := Game.symbol(r, i)
		for q in 3:
			var c: Array[Array] = []
			for k in [[0, q], [1, q], [1, q + 1], [0, q + 1]]:
				var a: float = (i - 0.5 + k[1] / 3.0) * TAU / n
				c.append([Vector3((k[0] - 0.5) * (WIDE - 0.05), -rad * sin(a), rad * cos(a)), Vector2(k[0], k[1] / 3.0), Vector3(0, -sin(a), cos(a))])
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_normal(c[k][2])
				st.set_uv(c[k][1])
				st.set_uv2(Vector2(s, i))
				st.add_vertex(c[k][0])
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/drum.gdshader")
	m.set_shader_parameter("art", preload("res://art/symbols.png"))
	mats.append(m)
	var d := K.mesh(self, st.commit(), m, Vector3((r - 1) * WIDE, MID, -rad - 0.02))
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	drums.append(d)


func show_at(at: Array[int]) -> void:
	for r in 3: pos[r] = at[r]


## 결과는 이미 정해져 있다. 여기서는 보여 주는 시간만 정한다
func start(at: Array[int], scared: bool) -> void:
	clear_marks()
	goal = at.duplicate()
	spin_t = 0.0
	pull = 0.001
	tense = ""
	stop_at = [0.65, 1.0, 1.35]
	if scared and Game.has_vacuum(0, at[0]) and Game.has_vacuum(1, at[1]): tense = "bad"
	else:
		for l in Game.LINES:
			var s := Game.symbol(0, at[0] + l[0])
			if s >= 2 and s < 5 and s == Game.symbol(1, at[1] + l[1]):
				tense = "good"
				hope = Game.PAY[s]
	if tense: stop_at[2] += 1.5


func spinning() -> bool: return spin_t >= 0.0


func waiting() -> bool: return spin_t > 1.0 and tense != ""


func mark(lines: Array[int], bad: bool) -> void:
	var on := [0, 0, 0]
	for i in lines:
		bars[i].visible = true
		for r in 3: on[r] |= 1 << posmod(goal[r] + Game.LINES[i][r], Game.LEN)
	for r in 3:
		mats[r].set_shader_parameter("lit", on[r])
		var v := 0
		if bad:
			for k in 3:
				if Game.symbol(r, goal[r] + k) == Game.VACUUM: v |= 1 << posmod(goal[r] + k, Game.LEN)
		mats[r].set_shader_parameter("red", v)
		mats[r].set_shader_parameter("dim", 1.0 if bad or lines else 0.0)


func clear_marks() -> void:
	for b in bars: b.visible = false
	for m in mats:
		m.set_shader_parameter("lit", 0)
		m.set_shader_parameter("red", 0)
		m.set_shader_parameter("dim", 0.0)


func say(big: String, small: String, c := Color("fff0c8")) -> void:
	board.text = big
	board2.text = small
	board.modulate = Color(c.r * 1.4, c.g * 1.4, c.b * 1.4)
	board.scale = Vector3.ONE * minf(1.0, 4.6 / maxf(1.0, big.length() * 0.72))


func set_mood(m: String, lv := 0) -> void:
	mood = m
	level = lv


func _process(dt: float) -> void:
	t += dt
	if pull > 0.0:
		pull += dt * 2.2
		if pull >= 1.0: pull = 0.0
	lever.rotation.x = sin(pull * PI) * 1.25
	if spin_t >= 0.0:
		spin_t += dt
		for r in 3:
			if spin_t < stop_at[r]:
				var slow := 1.0
				if r == 2 and waiting(): slow = lerpf(1.0, 0.26, clampf((spin_t - 1.3) / 1.2, 0, 1))
				pos[r] = fposmod(pos[r] - dt * 30.0 * slow * minf(1.0, spin_t * 7.0), Game.LEN)
				mats[r].set_shader_parameter("blur", clampf(spin_t * 5.0, 0, 1) * slow)
			elif spin_t - dt < stop_at[r]:
				pos[r] = goal[r] + 1.3
				mats[r].set_shader_parameter("blur", 0.0)
				stopped.emit(r)
		if spin_t > stop_at[2] + 0.22: spin_t = -1.0
	for r in 3:
		if spin_t < 0.0 or spin_t >= stop_at[r]:
			var since := 9.0 if spin_t < 0.0 else spin_t - stop_at[r]
			pos[r] = goal[r] + 1.3 * exp(-since * 20.0) * cos(since * 26.0)
		drums[r].rotation.x = -(pos[r] + 1.0) * TAU / Game.LEN
		mats[r].set_shader_parameter("pulse", 0.5 + 0.5 * sin(t * TAU * 1.5))
	# 전구: 바닥 돈이 많을수록 더 많이, 더 뜨거운 색으로
	var base := STEP_COLOR[step]
	var full := [0.25, 0.45, 0.65, 0.85, 1.0][step] as float
	for i in bulbs.size():
		var c := base
		var e := 1.6 if float(i % 20) / 20.0 < full else 0.12
		if mood == "bad" or (waiting() and tense == "bad"):
			c = Color("ff1a10")
			e = 1.2 + 1.4 * sin(t * TAU * 1.5)
		elif mood == "win" or waiting():
			if level >= 2: c = Color.from_hsv(fposmod(t * 0.5 + i / 34.0, 1.0), 0.75, 1.0)
			else: c = Color("ffd23c")
			e = 0.5 + 2.6 * pow(0.5 + 0.5 * sin(t * (4.0 if calm else 9.0) - i * 0.74), 2.0)
		bulbs[i].emission = c
		bulbs[i].emission_energy_multiplier = maxf(0.05, e)
	power = move_toward(power, 1.0 if mood != "" else 0.0, dt * 3.0)
	var hot := Color("ff2a18") if mood == "bad" else Color("ffb04a")
	inside.light_color = hot
	inside.light_energy = 0.5 + power * (5.0 if mood == "bad" else 2.0)
	glow.emission = hot
	glow.emission_energy_multiplier = 0.6 + power * 3.0
