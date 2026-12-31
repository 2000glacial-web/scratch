extends Node3D
## 시험 장면: 움직이는 관 -> 구슬 배수 7칸 -> 코인푸셔. 새로 만든 부분은 상자뿐이다.
## 본 게임의 저장을 읽거나 쓰지 않는다. 규칙은 rules.gd, 코인푸셔는 본 게임의 물리 그대로

const D := preload("res://scripts/data.gd")
const K := preload("res://scripts/kit.gd")
const Rules := preload("res://marble/rules.gd")
const Pile := preload("res://marble/pile.gd")
const Deck := preload("res://chain/deck.gd")
const Panel_ := preload("res://marble/panel.gd")
const Sound := preload("res://scripts/sound.gd")

const Z := -1.2
const CELL_Y := 3.3
const ROW_H := 0.25
const PEG_Y := CELL_Y + 0.62 + ROW_H * (Rules.ROWS - 1)
const TUBE_Y := PEG_Y + 0.42

var game := Rules.new()
var deck := Deck.new()
var sound := Sound.new()
var panel := Panel_.new()
var speed := 1
var t := 0.0
var pegs := {} ## [줄, 반 칸 자리] -> 재질
var cells: Array[StandardMaterial3D] = []
var nums: Array[Label3D] = []
var flash: Array[float] = [0, 0, 0, 0, 0, 0, 0]
var tube: Node3D
var balls: Array[MeshInstance3D] = []
var ball_mat := K.glow(Color(1.0, 0.62, 0.12), 0.6)
var board: Label3D
var burst: OmniLight3D
var cam := Camera3D.new()
var cam_at: Vector3
var sparks: Array = [] ## 큰 당첨 때 튀는 반짝이 {n, v, t}
var shake := 0.0
var shown := 0
var shown_t := 0.0


func _ready() -> void:
	randomize()
	add_child(sound)
	game.sfx.connect(func(id): sound.play(id))
	deck.game = game
	deck.rng_token = 0.0
	deck.coin_won.connect(func(n):
		game.coins_fell(n)
		sound.play("clink", minf(3.0 + game.run, 12.0)))
	deck.coin_lost.connect(func(n): game.log.lost += n)
	game.pour.connect(deck.pour)
	game.landed.connect(func(k, _n): flash[k] = 1.0)
	game.won.connect(_party)
	add_child(deck)
	deck.load_state(Marshalls.base64_to_variant(Pile.S))
	_light()
	_board()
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


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT or e.is_action_pressed("ui_select") and not e.is_echo():
		game.drop()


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
	l.look_at_from_position(Vector3(-1.5, 8.5, 7.0), Vector3(0, 4.6, -1.0))
	burst = OmniLight3D.new()
	burst.position = Vector3(0, 3.0, 1.6)
	burst.omni_range = 6.0
	burst.light_energy = 0.0
	add_child(burst)
	cam.fov = 41.0
	add_child(cam)
	cam_at = Vector3(0, 7.2, 8.6)
	cam.look_at_from_position(cam_at, Vector3(0, 3.78, -0.35))
	cam.make_current()


func _board() -> void:
	var dark := K.flat(Color(0.09, 0.08, 0.12))
	var side := K.flat(Color(0.3, 0.16, 0.14))
	var w := Rules.CELL_W * 7
	var h := TUBE_Y - CELL_Y + 0.3
	K.box(self, Vector3(w + 0.1, h, 0.06), dark, Vector3(0, CELL_Y + h / 2, Z - 0.12))
	for x in [-1, 1]:
		K.box(self, Vector3(0.12, h, 0.34), side, Vector3(x * (w / 2 + 0.08), CELL_Y + h / 2, Z))
	for r in Rules.ROWS:
		for at in range(r % 2, 13, 2):
			var m := K.glow(Color(0.9, 0.85, 0.75), 0.25)
			pegs[[r, at]] = m
			K.cyl(self, 0.028, 0.18, m, Vector3((at - 6) * Rules.CELL_W / 2, PEG_Y - r * ROW_H, Z), Vector3(90, 0, 0))
	for i in 8:
		K.box(self, Vector3(0.025, 0.42, 0.24), side, Vector3((i - 3.5) * Rules.CELL_W, CELL_Y + 0.21, Z))
	for i in 7:
		var m := K.glow(Color.WHITE, 0.3)
		cells.append(m)
		var x := (i - 3) * Rules.CELL_W
		K.box(self, Vector3(Rules.CELL_W - 0.03, 0.38, 0.02), m, Vector3(x, CELL_Y + 0.2, Z - 0.08))
		nums.append(K.label(self, "", 0.28, Color.WHITE, Vector3(x, CELL_Y + 0.18, Z + 0.13)))
	# 관: 위 레일을 따라 좌우로 움직인다. 2차에서 이 위에 룰렛이 올 자리다
	var steel := K.flat(Color(0.35, 0.37, 0.42), 0.3)
	K.box(self, Vector3(w + 0.2, 0.06, 0.1), steel, Vector3(0, TUBE_Y + 0.3, Z))
	tube = Node3D.new()
	add_child(tube)
	K.cyl(tube, 0.13, 0.4, K.flat(Color(0.75, 0.2, 0.12)), Vector3(0, 0.18, 0), Vector3.ZERO, -1, 12)
	K.cyl(tube, 0.15, 0.05, K.glow(Color(1.0, 0.7, 0.25), 1.2), Vector3(0, -0.02, 0), Vector3.ZERO, -1, 12)
	# 얇은 전광판: 이어서 떨어진 돈
	K.box(self, Vector3(1.3, 0.3, 0.05), K.flat(Color(0.05, 0.04, 0.06)), Vector3(0, 1.62, 1.95))
	board = K.label(self, "", 0.22, Color(1.0, 0.7, 0.25), Vector3(0, 1.62, 1.99), Vector3.ZERO, 1.6)


func _physics_process(dt: float) -> void:
	game.step(dt)


static func ball_at(b: Dictionary) -> Vector3:
	var f: float = (b.t - Rules.T_IN) / Rules.T_ROW
	var x0: float = (b.path[0] - 6) * Rules.CELL_W / 2
	if f < 0.0:
		var u: float = b.t / Rules.T_IN
		return Vector3(lerpf(b.x, x0, u * u), lerpf(TUBE_Y, PEG_Y + 0.11, u * u), Z)
	var r := mini(int(f), Rules.ROWS - 1)
	var u := f - r
	var x: float = lerpf(b.path[r], b.path[r + 1], minf(u, 1.0)) - 6.0
	return Vector3(x * Rules.CELL_W / 2, PEG_Y + 0.11 - r * ROW_H - ROW_H * (u * u * 1.9 - u * 0.9), Z)


## 이어서 많이 떨어질수록 커지는 효과 네 단계
func _party(k: int) -> void:
	sound.play(["coin", "hit", "big", "jack"][k], [0.0, 2.0, 4.0, 5.0][k])
	if k > 0:
		sound.play("pour%d" % (k - 1), 2.0 * k)
	burst.light_color = [Color(1, 0.75, 0.4), Color(1, 0.7, 0.3), Color(1, 0.45, 0.2), Color(1, 0.3, 0.6)][k]
	burst.light_energy = [0.6, 2.0, 5.0, 9.0][k]
	shake = [0.0, 0.0, 0.02, 0.045][k]
	if k >= 2:
		deck.flash = [0, 0, 1.2, 2.6][k]
	deck.party = 0.0 if k == 3 else -1.0
	for i in [0, 6, 18, 44][k]:
		var n := K.box(self, Vector3(0.05, 0.05, 0.01), K.glow(Color.from_hsv(0.08 + (randf() if k == 3 else randf() * 0.07), 0.8, 1.0), 1.8), Vector3(randf_range(-1, 1), 1.9, 1.5))
		sparks.append({n = n, v = Vector3(randf_range(-1.4, 1.4), randf_range(2.0, 3.0 + k), randf_range(-0.3, 0.6)), t = 1.3})


func _process(dt: float) -> void:
	t += dt
	tube.position = Vector3(game.tube_x(), TUBE_Y, Z)
	while balls.size() < game.balls.size():
		balls.append(K.ball(self, 0.095, ball_mat, Vector3.ZERO))
	var lit := {}
	for i in balls.size():
		balls[i].visible = i < game.balls.size()
		if balls[i].visible:
			var b: Dictionary = game.balls[i]
			balls[i].position = ball_at(b)
			var f: float = (b.t - Rules.T_IN) / Rules.T_ROW
			if f >= 0 and f < Rules.ROWS and f - int(f) < 0.5:
				lit[[int(f), b.path[int(f)]]] = true
	for k in pegs:
		pegs[k].emission_energy_multiplier = 3.0 if lit.has(k) else maxf(0.25, pegs[k].emission_energy_multiplier - dt * 9.0)
	for i in 7:
		var n: int = game.order[i]
		if game.mix > 0.12: # 섞는 동안은 숫자가 휙휙 바뀐다
			n = Rules.CELLS[(i * 3 + int(t * 18.0)) % 7]
		nums[i].text = str(n)
		flash[i] = maxf(0.0, flash[i] - dt * 1.6)
		cells[i].emission = Color(1.0, 0.25, 0.1) if n >= 4 else Color(1.0, 0.65, 0.15) if n == 2 else Color(0.25, 0.45, 0.6)
		cells[i].albedo_color = cells[i].emission
		cells[i].emission_energy_multiplier = 0.35 + flash[i] * (3.5 if n >= 4 else 1.8)
	burst.light_energy = maxf(0.0, burst.light_energy - dt * burst.light_energy * 2.2)
	shake = maxf(0.0, shake - dt * 0.05)
	cam.position = cam_at + Vector3(sin(t * 31.0), cos(t * 27.0), 0) * shake
	if deck.party >= 0.0:
		deck.party = fposmod(deck.party + dt * 0.5, 1.0) if deck.flash > 0 else -1.0
	if game.run > 0:
		shown = game.run
		shown_t = 1.5
	shown_t -= dt
	board.text = D.comma(shown * Rules.COIN) + "원" if shown_t > 0 else ""
	for i in range(sparks.size() - 1, -1, -1):
		var s: Dictionary = sparks[i]
		s.t -= dt
		s.v.y -= 7.0 * dt
		s.n.position += s.v * dt
		s.n.rotation += Vector3(9, 7, 0) * dt
		if s.t <= 0.0:
			s.n.queue_free()
			sparks.remove_at(i)
