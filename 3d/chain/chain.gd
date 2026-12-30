extends Node3D
## 기계 쌓기 시험 장면: 위에서부터 슬롯머신, 구슬 배수, 동전 밀기. 겉모습은 상자뿐이다.
## 본 게임의 저장을 읽거나 쓰지 않는다. 규칙은 rules.gd, 동전 밀기는 deck.gd

const D := preload("res://scripts/data.gd")
const K := preload("res://scripts/kit.gd")
const Rules := preload("res://chain/rules.gd")
const Deck := preload("res://chain/deck.gd")
const Panel_ := preload("res://chain/panel.gd")
const Sound := preload("res://scripts/sound.gd")

const Z := -1.2 ## 구슬 판과 동전이 떨어지는 앞뒤 자리
const CELL_Y := 3.3 ## 칸 바닥
const PEG_Y := 5.35 ## 맨 윗줄 못
const ROW_H := 0.29
const SLOT_Y := 6.85
const REEL_W := 0.56
const REEL_H := 1.45
const LIFT_AT := Vector3(1.95, 1.75, 1.5)

var game := Rules.new()
var deck := Deck.new()
var sound := Sound.new()
var panel := Panel_.new()
var speed := 1
var t := 0.0
var reels: Array[ShaderMaterial] = []
var reel_pos: Array[float] = [0.0, 0.0, 0.0]
var lines: Array[MeshInstance3D] = []
var pegs: Array[StandardMaterial3D] = []
var cells: Array[StandardMaterial3D] = []
var flash: Array[float] = [0, 0, 0, 0, 0, 0, 0]
var board: Label3D
var rim: StandardMaterial3D
var balls: Array[MeshInstance3D] = []
var tokens: Array[MeshInstance3D] = []
var car: Node3D
var ball_mat := [K.glow(Color(1.0, 0.62, 0.12), 0.6), K.glow(Color(0.25, 0.6, 1.0), 0.9)]
var token_mat := K.glow(Color(0.1, 0.9, 0.75), 1.3)


func _ready() -> void:
	randomize()
	add_child(sound)
	game.sfx.connect(func(id): sound.play(id))
	deck.game = game
	deck.coin_won.connect(func(n):
		game.coins_fell(n)
		sound.play("clink", 6.0))
	deck.coin_lost.connect(func(n): game.log.lost += n)
	deck.token_won.connect(game.token_won)
	deck.token_lost.connect(func(): game.log.lost_token += 1)
	game.pour.connect(deck.pour)
	game.landed.connect(func(k, _n): flash[k] = 1.0)
	add_child(deck)
	_light()
	_plinko()
	_slot()
	_lift()
	var layer := CanvasLayer.new()
	add_child(layer)
	panel.main = self
	panel.game = game
	layer.add_child(panel)


func set_speed(k: int) -> void:
	speed = k
	Engine.time_scale = k
	Engine.physics_ticks_per_second = 60 * k
	Engine.max_physics_steps_per_frame = 8 * k


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_select") and not e.is_echo():
		game.pull()


func _light() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.03, 0.03, 0.04)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.8, 1.0)
	e.ambient_light_energy = 0.4
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.5
	e.glow_hdr_threshold = 1.1
	var w := WorldEnvironment.new()
	w.environment = e
	add_child(w)
	var l := SpotLight3D.new()
	l.spot_range = 14.0
	l.spot_angle = 38.0
	l.light_color = Color(1.0, 0.88, 0.7)
	l.light_energy = 9.0
	add_child(l)
	l.look_at_from_position(Vector3(-1.5, 8.5, 7.0), Vector3(0, 5.0, -1.0))
	var c := Camera3D.new()
	c.fov = 41.0
	add_child(c)
	c.look_at_from_position(Vector3(0, 8.0, 9.5), Vector3(0, 4.62, -0.35))
	c.make_current()


func _plinko() -> void:
	var dark := K.flat(Color(0.09, 0.08, 0.12))
	var side := K.flat(Color(0.3, 0.16, 0.14))
	var w := Rules.CELL_W * 7
	K.box(self, Vector3(w + 0.1, 2.6, 0.06), dark, Vector3(0, CELL_Y + 1.25, Z - 0.12))
	for x in [-1, 1]:
		K.box(self, Vector3(0.12, 2.6, 0.34), side, Vector3(x * (w / 2 + 0.08), CELL_Y + 1.25, Z))
	for r in Rules.ROWS:
		for i in r + 1:
			var m := K.glow(Color(0.9, 0.85, 0.75), 0.25)
			pegs.append(m)
			K.cyl(self, 0.03, 0.18, m, Vector3((i - r / 2.0) * Rules.CELL_W, PEG_Y - r * ROW_H, Z), Vector3(90, 0, 0))
	for i in 8:
		K.box(self, Vector3(0.025, 0.4, 0.24), side, Vector3((i - 3.5) * Rules.CELL_W, CELL_Y + 0.2, Z))
	for i in 7:
		var n: int = Rules.CELLS[i]
		var m := K.glow(Color(1.0, 0.3, 0.12) if n >= 7 else Color(1.0, 0.7, 0.2) if n else Color(0.35, 0.35, 0.4), 0.3)
		cells.append(m)
		var x := (i - 3) * Rules.CELL_W
		K.box(self, Vector3(Rules.CELL_W - 0.03, 0.36, 0.02), m, Vector3(x, CELL_Y + 0.2, Z - 0.08))
		K.label(self, str(n), 0.24, Color.WHITE, Vector3(x, CELL_Y + 0.17, Z + 0.13))


func _slot() -> void:
	var red := K.flat(Color(0.42, 0.1, 0.1))
	var dark := K.flat(Color(0.06, 0.05, 0.07))
	K.box(self, Vector3(2.44, 2.1, 0.6), red, Vector3(0, SLOT_Y + 0.08, Z - 0.25))
	K.box(self, Vector3(REEL_W * 3 + 0.1, REEL_H + 0.1, 0.04), dark, Vector3(0, SLOT_Y - 0.08, Z + 0.06))
	K.box(self, Vector3(0.34, 0.24, 0.34), dark, Vector3(0, SLOT_Y - 1.05, Z)) # 구슬 나오는 곳
	for i in 3:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/reel.gdshader")
		m.set_shader_parameter("pics", load("res://art/symbols.png"))
		m.set_shader_parameter("cells", PackedInt32Array(game.strips[i]))
		reels.append(m)
		K.plane(self, Vector2(REEL_W - 0.03, REEL_H), m, Vector3((i - 1) * REEL_W, SLOT_Y - 0.08, Z + 0.09))
	for q in D.LINES:
		var dy: float = (q[0] - q[2]) * REEL_H / 3
		lines.append(K.box(self, Vector3(Vector2(REEL_W * 2, dy).length() + 0.4, 0.03, 0.01), K.glow(Color(1.0, 0.25, 0.12), 2.4), Vector3(0, SLOT_Y - 0.08 + (1 - q[1]) * REEL_H / 3, Z + 0.12), Vector3(0, 0, rad_to_deg(atan2(dy, REEL_W * 2)))))
	rim = K.glow(Color(1.0, 0.6, 0.2), 0.3)
	K.box(self, Vector3(1.7, 0.3, 0.05), dark, Vector3(0, SLOT_Y + 0.92, Z + 0.07))
	K.box(self, Vector3(2.44, 0.05, 0.05), rim, Vector3(0, SLOT_Y + 1.12, Z + 0.07))
	board = K.label(self, "", 0.22, Color(1.0, 0.7, 0.25), Vector3(0, SLOT_Y + 0.92, Z + 0.11), Vector3.ZERO, 1.6)


func _lift() -> void:
	var post := K.flat(Color(0.25, 0.27, 0.32), 0.3)
	var h := SLOT_Y - LIFT_AT.y
	for x in [-1, 1]:
		K.box(self, Vector3(0.04, h + 0.3, 0.04), post, LIFT_AT + Vector3(x * 0.19, h / 2, -0.1))
	car = Node3D.new()
	add_child(car)
	K.box(car, Vector3(0.36, 0.05, 0.3), K.glow(Color(0.1, 0.9, 0.75), 0.5), Vector3.ZERO)


func _physics_process(dt: float) -> void:
	game.step(dt)


## 구슬 자리: 못 하나마다 통 튀어 옆으로 반 칸 간다
static func ball_at(b: Dictionary) -> Vector3:
	var top := SLOT_Y - 1.1
	if b.t < Rules.T_IN:
		var u: float = maxf(b.t, 0.0) / Rules.T_IN
		return Vector3(0, lerpf(top, PEG_Y + 0.1, u * u), Z)
	var f: float = (b.t - Rules.T_IN) / Rules.T_ROW
	var r := mini(int(f), Rules.ROWS - 1)
	var x := 0.0
	for i in r:
		x += (b.path[i] - 0.5) * Rules.CELL_W
	var u := f - r
	var y := PEG_Y + 0.1 - r * ROW_H
	var step := minf(u, 1.0)
	x += (b.path[r] - 0.5) * Rules.CELL_W * step
	return Vector3(x, y - ROW_H * (u * u * 1.9 - u * 0.9), Z)


func _process(dt: float) -> void:
	t += dt
	_reels(dt)
	var lit := {}
	_pool(balls, game.balls.size(), 0.1)
	for i in game.balls.size():
		var b: Dictionary = game.balls[i]
		balls[i].visible = b.t >= 0
		balls[i].position = ball_at(b)
		balls[i].material_override = ball_mat[1 if b.free else 0]
		var f: float = (b.t - Rules.T_IN) / Rules.T_ROW
		if f >= 0 and f < Rules.ROWS and f - int(f) < 0.5:
			var r := int(f)
			lit[r * (r + 1) / 2 + b.path.slice(0, r).count(1)] = true
	for i in pegs.size():
		pegs[i].emission_energy_multiplier = 3.0 if lit.has(i) else maxf(0.25, pegs[i].emission_energy_multiplier - dt * 9.0)
	for i in 7:
		flash[i] = maxf(0.0, flash[i] - dt * 1.6)
		cells[i].emission_energy_multiplier = 0.3 + flash[i] * (3.5 if Rules.CELLS[i] >= 7 else 1.6)
	var free: bool = game.spin.get("free", false)
	rim.emission = Color(0.1, 0.9, 0.75) if free else Color(1.0, 0.6, 0.2)
	rim.emission_energy_multiplier = 2.2 if free else 0.4 + minf(game.last_t, 1.0) * 1.8
	board.text = "공짜 판" if free else D.comma(game.last) + "원" if game.last_t > 0 else ""
	_pool(tokens, game.lifts.size(), 0.0)
	car.position = LIFT_AT
	for i in game.lifts.size():
		var l: Dictionary = game.lifts[i]
		var from := Vector3(l.x, 1.62, 1.35)
		var foot := LIFT_AT + Vector3(0, 0.08, 0)
		var head := Vector3(LIFT_AT.x, SLOT_Y, LIFT_AT.z)
		var p := foot
		if l.t < 0.5:
			p = from.lerp(foot, l.t / 0.5) + Vector3(0, sin(l.t / 0.5 * PI) * 0.5, 0)
		elif l.t < 2.1:
			p = foot.lerp(head, smoothstep(0.5, 2.1, l.t))
			if i == 0:
				car.position = p - Vector3(0, 0.08, 0)
		else:
			p = head.lerp(Vector3(1.1, SLOT_Y + 0.2, Z + 0.1), (l.t - 2.1) / 0.5) + Vector3(0, sin((l.t - 2.1) / 0.5 * PI) * 0.4, 0)
			if i == 0:
				car.position = head
		tokens[i].position = p
		tokens[i].rotation = Vector3(PI / 2, t * 4.0, 0)


func _pool(list: Array[MeshInstance3D], n: int, r: float) -> void:
	while list.size() < n:
		list.append(K.ball(self, r, ball_mat[0], Vector3.ZERO) if r > 0 else K.cyl(self, 0.13, 0.05, token_mat, Vector3.ZERO, Vector3.ZERO, -1, 16))
	for i in list.size():
		list[i].visible = i < n


func _reels(dt: float) -> void:
	var sp: Dictionary = game.spin
	var n := float(D.REEL_LEN)
	var blink := 0.6 + 0.4 * sin(t * 9.0)
	for i in 3:
		if not sp.is_empty() and sp.t < sp.ends[i]:
			reel_pos[i] = fposmod(reel_pos[i] - dt * 26.0, n)
			reels[i].set_shader_parameter("blur", 1.0)
		else:
			var d := fposmod(game.at[i] - reel_pos[i] + n / 2, n) - n / 2
			if reels[i].get_shader_parameter("blur"):
				reel_pos[i] = fposmod(game.at[i] + 0.9, n)
				d = -0.9
				reels[i].set_shader_parameter("blur", 0.0)
			reel_pos[i] = fposmod(reel_pos[i] + d * minf(1.0, dt * 14.0), n)
		reels[i].set_shader_parameter("pos", reel_pos[i])
		var on := [0.0, 0.0, 0.0]
		for k in game.won_lines:
			on[D.LINES[k][i]] = blink
		reels[i].set_shader_parameter("lit", Vector3(on[0], on[1], on[2]))
		reels[i].set_shader_parameter("dim", 1.0 if game.won_lines.size() else 0.0)
	for i in lines.size():
		lines[i].visible = i in game.won_lines
