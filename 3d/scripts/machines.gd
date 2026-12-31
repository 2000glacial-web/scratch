extends Node3D
## 기계의 생김새와 움직임. 규칙은 game.gd가 정하고, 여기서는 보이는 것만 맞춘다.

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const Pusher := preload("res://scripts/pusher.gd")
const Deco := preload("res://scripts/deco.gd")
const W := 1.6
const WIN := 1.52 ## 유리창 높이
const SINK := 0.27 ## 몸통 아래를 이만큼 줄여서 기계를 낮춘다. 비운 위쪽으로 보너스 길이 지나간다
const TOP := 2.28 ## 몸통 맨 위 (기계 안의 높이)
const MID := 1.34 ## 유리창 가운데 높이
## 앉은 사람을 둘러싸는 반원: 양 끝 두 대가 나를 향한다
const SEAT := {push = Vector3(-2.55, 0, -3.245), plinko = Vector3(-0.85, 0, -3.57), wheel = Vector3(0.85, 0, -3.57), slot = Vector3(2.55, 0, -3.245)}
const TURN := {push = 22.0, plinko = 3.0, wheel = -3.0, slot = -22.0}
const BUY_KEY := Vector2(0.53, 0.118) ## 판매기에서 누르는 칸의 크기
const PICK_KEY := Vector2(0.53, 0.082)
const CELLS := 12 ## 꽝 게이지의 칸
const COLOR := {push = Color(0.12, 0.5, 1.0), plinko = Color(0.15, 0.9, 0.3), wheel = Color(1.0, 0.55, 0.08), slot = Color(1.0, 0.16, 0.12), gacha = Color(1.0, 0.72, 0.25), seller = Color(0.4, 1.0, 0.6)}
const SIDE := {gacha = Vector3(-2.45, 0, 1.28), seller = Vector3(2.42, 0, -1.36)}

var game: RefCounted
var node := {}
var gauge := {} ## 꽝 게이지: 전구 칸 {mm, on, left, tag, cap, pop, burst, was}
var signs := {}
var board := {} ## 방금 딴 돈이 뜨는 전광판
var board_t := {}
var run := {} ## 돌아가는 정도 0~1: 돌아가는 기계만 환하다
var floods := {}
var flood := {}
var face := StandardMaterial3D.new()
var sold_text := ""
var sold_t := 0.0
var lights := {}
var info := {}
var lock := {}
var roll := {} ## 셔터가 내려온 정도: 1 닫힘, 0 다 올라감
var pusher := Pusher.new() ## 동전 밀기의 속. 따로 찍어서 유리창에 비춘다
var pane := SubViewport.new()
var pane_mat := StandardMaterial3D.new()
var press: MeshInstance3D ## 빨간 단추
var boards: Array[Dictionary] = [] ## 구슬 판 네 가지 (3, 5, 7, 9칸): {n, bins, tags}
var shown_bins := []
var eyes: StandardMaterial3D ## 도깨비의 눈: 꽝 게이지가 찰수록 붉어진다
var candle: OmniLight3D
var flame: MeshInstance3D
var mask: Node3D ## 슬롯 위의 도깨비 가면
var lines: Array[MeshInstance3D] = []
var holds: Array[StandardMaterial3D] = []
var shown_strips := []
var count := {} ## 전광판에서 올라가는 숫자: [얼마까지, 지난 시간]
var balls: Array[MeshInstance3D] = []
var disc: Node3D
var pip: MeshInstance3D
var reels: Array[ShaderMaterial] = []
var reel_pos: Array[float] = [0.0, 0.0, 0.0]
var lever: Node3D
var pull := 0.0
var knobs: Array[Node3D] = []
var capsules: Array[MeshInstance3D] = []
var gacha_lamp := SpotLight3D.new()
var inlet := Node3D.new() ## 판매기의 복권 넣는 틈. +z가 바깥
var jolt := 0.0
var last_draw := 0
var buys := {}
var slits := {} ## 돈 넣는 틈의 불빛
var shut := 0 ## 게임 오버 장면에서 닫힌 기계 수
var calling := false ## 돈을 끌고 있어서 틈이 깜박인다
var coins: Array[Node3D] = []
var flash := {}
signal jingle(k: String)
var t := 0.0
var seen := true ## 정면을 보고 있는지


func _ready() -> void:
	_push()
	_plinko()
	_wheel()
	_slot()
	if D.EXTRA:
		_gacha()
	else:
		info.lcd = []
	_seller()


## 네 기계의 공통 몸통: 큰 유리창, 위쪽의 얇은 전광판, 아래쪽의 돈 구멍과 투입구, 게이지
func _cab(m: String, paint: String) -> Node3D:
	var n := Node3D.new()
	n.position = SEAT[m] - Vector3(0, SINK, 0)
	n.rotation_degrees.y = TURN[m]
	add_child(n)
	node[m] = n
	var p := K.tex(paint, 0.8, 0.35, 0.75)
	var dk := K.tex("dark", 1.0, 0.4, 0.8)
	var set_ := Node3D.new()
	n.add_child(set_)
	K.box(set_, Vector3(W, 0.56, 0.7), p, Vector3(0, 0.28, 0))
	for x in [-1, 1]:
		K.box(set_, Vector3(0.09, WIN, 0.7), p, Vector3(x * (W / 2 - 0.045), MID, 0))
	K.box(set_, Vector3(W, WIN, 0.05), dk, Vector3(0, MID, -0.32))
	K.box(set_, Vector3(W, 0.18, 0.72), p, Vector3(0, 2.19, 0.01))
	K.box(set_, Vector3(W + 0.03, 0.04, 0.76), dk, Vector3(0, 0.57, 0.03))
	K.box(set_, Vector3(W + 0.02, 0.05, 0.72), dk, Vector3(0, SINK + 0.025, 0.0))
	# 방금 딴 돈이 뜨는 얇은 전광판
	K.box(set_, Vector3(W - 0.16, 0.15, 0.03), K.flat(Color(0.02, 0.015, 0.015), 0.2, 0.3), Vector3(0, 2.19, 0.375))
	board[m] = K.label(n, "", 0.14, Color(1.0, 0.72, 0.25), Vector3(0, 2.187, 0.395), Vector3.ZERO, 1.7)
	board_t[m] = 0.0
	# 돌아갈 때 켜지는 유리창 테두리 불
	var sm := K.glow(COLOR[m], 0.2)
	K.box(n, Vector3(W - 0.18, 0.022, 0.02), sm, Vector3(0, 2.085, 0.35))
	K.box(n, Vector3(W - 0.18, 0.022, 0.02), sm, Vector3(0, 0.6, 0.35))
	K.box(n, Vector3(0.022, WIN - 0.02, 0.02), sm, Vector3(-W / 2 + 0.045, MID, 0.355))
	signs[m] = sm
	# 돈 나오는 곳은 방 가운데 쪽, 넣는 곳은 바깥쪽
	var q := -signf(SEAT[m].x)
	K.box(set_, Vector3(0.6, 0.15, 0.05), K.flat(Color(0.02, 0.02, 0.02)), Vector3(q * 0.4, 0.445, 0.34))
	K.box(set_, Vector3(0.66, 0.03, 0.12), dk, Vector3(q * 0.4, 0.355, 0.38))
	K.box(set_, Vector3(0.2, 0.2, 0.05), dk, Vector3(-q * 0.5, 0.43, 0.355))
	slits[m] = K.glow(COLOR[m], 2.5)
	K.box(n, Vector3(0.035, 0.15, 0.02), slits[m], Vector3(-q * 0.5, 0.43, 0.385))
	info[m] = K.label(n, "", 0.115, Color(1, 0.86, 0.55), Vector3(0.27 if m == "slot" else -q * 0.15, 0.43, 0.358), Vector3.ZERO, 1.1)
	# 꽝 게이지
	K.box(set_, Vector3(0.15, WIN + 0.02, 0.04), K.flat(Color(0.03, 0.025, 0.025), 0.2, 0.5), Vector3(q * (W / 2 - 0.075), MID, 0.36))
	gauge[m] = _gauge(m, n, set_, q)
	K.bake(set_)
	var o := OmniLight3D.new() # 유리창 안을 비추는 불
	o.position = Vector3(0, 1.55, 0.5)
	o.light_color = COLOR[m].lerp(Color(1.0, 0.95, 0.85), 0.45)
	o.omni_range = 1.9
	o.light_energy = 0.1
	o.light_volumetric_fog_energy = 0.25
	o.light_specular = 0.1
	n.add_child(o)
	lights[m] = o
	var w := OmniLight3D.new() # 크게 터지면 방 전체를 물들이는 불
	w.position = Vector3(0, 1.7, 1.1)
	w.light_color = COLOR[m]
	w.omni_range = 6.0
	w.omni_attenuation = 0.8
	w.light_specular = 0.2
	w.light_volumetric_fog_energy = 0.6
	w.visible = false
	n.add_child(w)
	floods[m] = w
	flood[m] = 0.0
	run[m] = 0.0
	flash[m] = 0.0
	# 셔터: 탈출문의 자물쇠를 풀기 전에는 유리창을 덮고 있다
	var sh := Node3D.new()
	sh.position = Vector3(0, MID + WIN / 2, 0.4)
	n.add_child(sh)
	var slat := K.tex("gray", 0.9, 0.15, 0.6, Color(1.05, 1.08, 1.05))
	var part := Node3D.new()
	sh.add_child(part)
	K.box(part, Vector3(W - 0.12, WIN, 0.01), dk, Vector3(0, -WIN / 2, -0.012))
	for i in 15:
		K.box(part, Vector3(W - 0.12, WIN / 15 * 0.93, 0.02), slat, Vector3(0, -(i + 0.5) * WIN / 15, 0), Vector3(-9, 0, 0))
	K.box(part, Vector3(W - 0.08, 0.07, 0.05), dk, Vector3(0, -WIN + 0.02, 0.01))
	K.bake(part)
	if D.OPEN_AT[m] > 0:
		padlock(sh, D.OPEN_AT[m], 0.62, Vector3(0, -0.72, 0.06))
	lock[m] = sh
	roll[m] = 1.0 if D.OPEN_AT[m] > 0 else 0.0
	K.spot(n, m, Vector3(W, TOP - SINK, 0.74), Vector3(0, (TOP + SINK) / 2, 0.02))
	return n


## 번호가 적힌 자물쇠. 기계의 셔터와 탈출문이 함께 쓴다. 고리까지 높이가 size
static func padlock(p: Node3D, no: int, size: float, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.scale = Vector3.ONE * size
	p.add_child(n)
	var steel := K.flat(Color(0.72, 0.74, 0.76), 0.8, 0.3)
	var brass := K.tex("amber", 2.0, 0.5, 0.45)
	for x in [-1, 1]:
		K.cyl(n, 0.05, 0.3, steel, Vector3(x * 0.19, 0.2, 0), Vector3.ZERO, -1, 8)
	for i in 6: # 둥근 고리
		var a := PI * (i + 0.5) / 6.0
		K.cyl(n, 0.05, 0.13, steel, Vector3(cos(a) * 0.19, 0.34 + sin(a) * 0.19, 0), Vector3(0, 0, rad_to_deg(a)), -1, 8)
	K.box(n, Vector3(0.66, 0.52, 0.2), brass, Vector3(0, -0.12, 0))
	K.box(n, Vector3(0.7, 0.06, 0.22), K.tex("dark", 2.0, 0.5), Vector3(0, 0.12, 0))
	K.box(n, Vector3(0.4, 0.4, 0.01), K.flat(Color(0.05, 0.03, 0.02)), Vector3(0, -0.14, 0.102))
	K.label(n, str(no), 0.42, Color(1.0, 0.86, 0.5), Vector3(0, -0.13, 0.112), Vector3.ZERO, 1.3)
	return n


## 자물쇠를 푼 기계의 셔터를 올린다. now면 움직임 없이 바로
var wait_ := false ## 자물쇠 값을 내는 돈이 날아가는 동안은 셔터를 열지 않는다

func set_open(now := false) -> void:
	if now:
		for m in D.PLAY:
			roll[m] = 0.0 if game.opened(m) else 1.0


func _glass(n: Node3D) -> void:
	K.plane(n, Vector2(W - 0.18, WIN - 0.04), K.glass(Color(0.6, 0.8, 0.8, 0.06)), Vector3(0, MID, 0.34))


## 동전 밀기: 속은 깊어서 몸통에 다 안 들어간다. 따로 찍은 모습을 유리창에 비춘다
func _push() -> void:
	var n := _cab("push", "blue")
	pane.own_world_3d = true
	pane.size = Vector2i(420, 440)
	pane.msaa_3d = Viewport.MSAA_2X
	pane.positional_shadow_atlas_size = 1024
	add_child(pane)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.01, 0.012, 0.018)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.68, 1.0)
	e.ambient_light_energy = 0.28
	e.glow_enabled = true
	e.glow_intensity = 0.5
	e.glow_hdr_threshold = 1.1
	var we := WorldEnvironment.new()
	we.environment = e
	pane.add_child(we)
	pusher.game = game
	pusher.coin_won.connect(func(k): game.coins_fell(k))
	pane.add_child(pusher)
	var c := Camera3D.new()
	c.keep_aspect = Camera3D.KEEP_WIDTH
	c.fov = 37.0
	pane.add_child(c)
	c.look_at_from_position(Vector3(0, 4.5, 4.1), Vector3(0, 2.3, 0.05))
	c.make_current()
	pane_mat.albedo_color = Color.BLACK
	pane_mat.metallic_specular = 0.0
	pane_mat.emission_enabled = true
	pane_mat.emission_texture = pane.get_texture()
	pane_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	K.plane(n, Vector2(W - 0.18, WIN - 0.04), pane_mat, Vector3(0, MID, 0.31))
	K.cyl(n, 0.075, 0.03, K.tex("dark", 2.0, 0.5), Vector3(0.5, 0.6, 0.42), Vector3.ZERO, 0.07, 14) # 동전 떨어뜨리는 단추
	press = K.cyl(n, 0.055, 0.05, K.glow(Color(1.0, 0.12, 0.08), 0.6), Vector3(0.5, 0.63, 0.42), Vector3.ZERO, 0.05, 14)
	K.spot(n, "press", Vector3(0.2, 0.17, 0.2), Vector3(0.5, 0.63, 0.46))
	_glass(n)


const FALL := 1.024 ## 첫 못에서 칸까지의 높이


## 구슬 배수: 칸이 늘 때마다 못과 칸이 더 촘촘한 판으로 바꿔 끼운다
func _plinko() -> void:
	var n := _cab("plinko", "green")
	K.box(n, Vector3(W - 0.18, WIN, 0.03), K.flat(Color(0.05, 0.10, 0.09)), Vector3(0, MID, 0.0))
	var pin := K.flat(Color(0.95, 0.92, 0.82), 0.6, 0.35)
	for rows in [2, 4, 6, 8]:
		var b := Node3D.new()
		n.add_child(b)
		var set_ := Node3D.new()
		b.add_child(set_)
		var w := pitch(rows)
		var d: float = FALL / rows
		var big: float = [0.034, 0.027, 0.021, 0.017][rows / 2 - 1]
		for r in rows:
			for i in r + 1:
				K.cyl(set_, big, 0.13, pin, Vector3((i - r / 2.0) * w, 1.9 - r * d, 0.07), Vector3(90, 0, 0), -1, 10)
		for i in rows + 2:
			K.box(set_, Vector3(0.012, 0.22, 0.14), pin, Vector3((i - rows / 2.0 - 0.5) * w, 0.72, 0.07))
		# 구슬이 밖으로 새지 않게 막는 비스듬한 벽
		var top := Vector2(0.1, 1.97)
		var low := Vector2((rows + 1) * w / 2, 0.86)
		for x in [-1, 1]:
			var mid := (top + low) / 2
			K.box(set_, Vector3(0.03, top.distance_to(low), 0.13), K.tex("green", 1.5, 0.4), Vector3(x * mid.x, mid.y, 0.07), Vector3(0, 0, x * rad_to_deg(atan2(low.x - top.x, top.y - low.y))))
		K.bake(set_)
		var bins := []
		var tags := []
		for i in rows + 1:
			var at := Vector3((i - rows / 2.0) * w, 0.67, 0.08)
			bins.append(K.box(b, Vector3(w - 0.012, 0.14, 0.05), K.glow(Color.WHITE, 0.3), at).material_override)
			tags.append(K.label(b, "", 0.08, Color(0.04, 0.03, 0.03), at + Vector3(0, 0, 0.032)))
		boards.append({n = b, bins = bins, tags = tags})
	for i in 6:
		var b := K.ball(n, 0.048, K.glow(Color(1.0, 0.95, 0.7), 1.8), Vector3.ZERO)
		b.visible = false
		balls.append(b)
	_glass(n)


static func pitch(rows: int) -> float:
	return minf(0.36, 1.377 / (rows + 1))


func _wheel() -> void:
	var n := _cab("wheel", "amber")
	var tilt := Node3D.new()
	tilt.position = Vector3(0, MID, 0.04)
	tilt.rotation_degrees.x = -8
	tilt.scale = Vector3(1.38, 1.38, 1.0)
	n.add_child(tilt)
	# 움직이지 않는 나무 그릇: 바깥 테두리, 공이 도는 길, 공을 튕기는 마름모 8개
	var bowl := Node3D.new()
	tilt.add_child(bowl)
	var wood := K.tex("wood", 1.5, 0.0, 0.35, Color(0.9, 0.62, 0.45))
	K.cyl(bowl, 0.505, 0.08, wood, Vector3(0, 0, -0.03), Vector3(90, 0, 0), -1, 40)
	for q in [[0.475, 0.51, wood, 0.05], [0.392, 0.408, K.flat(Color(0.85, 0.65, 0.3), 0.8, 0.3), 0.022]]:
		var tm := TorusMesh.new()
		tm.inner_radius = q[0]
		tm.outer_radius = q[1]
		tm.rings = 40
		tm.ring_segments = 6
		K.mesh(bowl, tm, q[2], Vector3(0, 0, q[3] - 0.01), Vector3(90, 0, 0))
	for i in 8:
		var a := (i + 0.5) * TAU / 8
		var long := i % 2 == 0
		K.box(bowl, Vector3(0.018, 0.018, 0.012), K.flat(Color(0.9, 0.88, 0.8), 0.8, 0.25), Vector3(cos(a), sin(a), 0) * 0.432 + Vector3(0, 0, 0.018), Vector3(0, 0, rad_to_deg(a) + 45)).scale = Vector3(1.6 if long else 1.0, 1.0 if long else 1.6, 1)
	K.bake(bowl)
	disc = Node3D.new() # 도는 판
	tilt.add_child(disc)
	face.albedo_texture = load("res://art/wheel.png")
	face.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	face.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	face.roughness = 0.35
	face.emission_enabled = true
	face.emission_texture = face.albedo_texture
	K.plane(disc, Vector2(0.79, 0.79), face, Vector3(0, 0, 0.014))
	var rotor := Node3D.new()
	disc.add_child(rotor)
	var brass := K.flat(Color(1.0, 0.78, 0.35), 0.8, 0.28)
	for i in 37: # 칸막이
		var a := (i + 0.5) * TAU / 37
		K.box(rotor, Vector3(0.096, 0.004, 0.028), brass, Vector3(cos(a), sin(a), 0) * 0.231 + Vector3(0, 0, 0.026), Vector3(0, 0, rad_to_deg(a)))
	K.cyl(rotor, 0.175, 0.03, wood, Vector3(0, 0, 0.028), Vector3(90, 0, 0), 0.06, 24) # 가운데 원뿔과 손잡이
	K.cyl(rotor, 0.045, 0.07, brass, Vector3(0, 0, 0.07), Vector3(90, 0, 0), 0.03, 14)
	for a in [0, 90]:
		K.box(rotor, Vector3(0.2, 0.018, 0.018), brass, Vector3(0, 0, 0.09), Vector3(0, 0, a))
	for a in 4:
		K.ball(rotor, 0.018, brass, Vector3(cos(a * PI / 2), sin(a * PI / 2), 0) * 0.1 + Vector3(0, 0, 0.09))
	K.ball(rotor, 0.03, brass, Vector3(0, 0, 0.115))
	K.bake(rotor)
	pip = K.ball(tilt, 0.021, K.glow(Color(1, 1, 1), 2.0), Vector3(0, 0.23, 0.05))
	_glass(n)


const ROW := 0.388 ## 릴에서 줄 사이의 높이
const REEL_Y := 1.225
const REEL_W := 0.425


func _slot() -> void:
	var n := _cab("slot", "red")
	var set_ := Node3D.new()
	n.add_child(set_)
	var plum := K.tex("dark", 1.2, 0.4, 0.7, Color(1.5, 0.95, 1.25))
	var iron := K.tex("dark", 2.0, 0.6, 0.5, Color(1.7, 1.6, 1.7))
	var skin := K.tex("red", 1.3, 0.1, 0.6, Color(0.8, 0.45, 0.5))
	K.box(set_, Vector3(W - 0.18, WIN, 0.04), plum, Vector3(0, MID, 0.18))
	K.box(set_, Vector3(1.32, 1.17, 0.03), K.flat(Color(0.03, 0.02, 0.03)), Vector3(0, REEL_Y, 0.2))
	for y in [-0.6, 0.6]:
		K.box(set_, Vector3(1.36, 0.035, 0.07), iron, Vector3(0, REEL_Y + y, 0.225))
	for x in [-1.5, -0.5, 0.5, 1.5]:
		K.box(set_, Vector3(0.022, 1.17, 0.05), iron, Vector3(x * REEL_W, REEL_Y, 0.225))
	# 붉은 가죽 띠와 무쇠 조임쇠
	for q in [[1.965, 0.2, 0.24], [0.535, 0.1, 0.36]]:
		K.cyl(set_, q[1] / 2, W - 0.12, skin, Vector3(0, q[0], q[2]), Vector3(0, 0, 90), -1, 10)
		for x in [-0.55, 0.55]:
			K.cyl(set_, q[1] / 2 + 0.014, 0.07, iron, Vector3(x, q[0], q[2]), Vector3(0, 0, 90), -1, 10)
	K.box(set_, Vector3(0.26, 0.17, 0.05), iron, Vector3(0, 0.535, 0.4)) # 가운데 자물쇠
	K.cyl(set_, 0.045, 0.02, K.flat(Color(1.0, 0.68, 0.18), 0.5, 0.35), Vector3(0, 0.535, 0.43), Vector3(90, 0, 0), -1, 14)
	_goblin(n)
	K.bake(set_)
	for i in 3:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/reel.gdshader")
		m.set_shader_parameter("pics", load("res://art/symbols.png"))
		reels.append(m)
		K.plane(n, Vector2(REEL_W - 0.02, 1.165), m, Vector3((i - 1) * REEL_W, REEL_Y, 0.225))
		holds.append(K.glow(Color(1.0, 0.7, 0.2), 0.1)) # 붙잡은 릴 밑에 켜지는 불
		K.box(n, Vector3(0.3, 0.02, 0.02), holds[i], Vector3((i - 1) * REEL_W, 0.622, 0.27))
	for q in D.LINES: # 맞은 줄에 켜지는 불
		var dy: float = (q[0] - q[2]) * ROW
		lines.append(K.box(n, Vector3(Vector2(REEL_W * 2, dy).length() + 0.36, 0.02, 0.008), K.glow(Color(1.0, 0.25, 0.12), 2.4), Vector3(0, REEL_Y + (1 - q[1]) * ROW, 0.262), Vector3(0, 0, rad_to_deg(atan2(dy, REEL_W * 2)))))
	lever = Node3D.new() # 오른쪽 손잡이
	lever.position = Vector3(W / 2 + 0.05, 1.0, 0.27)
	n.add_child(lever)
	K.box(n, Vector3(0.1, 0.12, 0.1), iron, Vector3(W / 2 + 0.03, 1.0, 0.27))
	var arm := K.flat(Color(0.85, 0.83, 0.82), 0.6, 0.35)
	K.cyl(lever, 0.02, 0.46, arm, Vector3(0.03, 0.23, 0.03))
	K.ball(lever, 0.065, K.flat(Color(0.7, 0.06, 0.05), 0.1, 0.25), Vector3(0.03, 0.49, 0.03))
	_glass(n)


## 도깨비 얼굴: 긴 뿔 두 개가 난 붉은 가면. 옆에 도깨비불이 있다.
## 눈은 꽝 게이지를 보여 준다
func _goblin(n: Node3D) -> void:
	var at := Vector3(0, 1.735, 0.36)
	var face_ := Deco.model("dokkaebi")
	face_.position = at
	face_.rotation_degrees.x = 4
	face_.scale = Vector3.ONE * 1.2
	n.add_child(face_)
	mask = face_
	eyes = K.glow(Color(1.0, 0.45, 0.1), 0.6)
	for x in [-1, 1]: # 움푹한 눈구멍 안의 눈빛
		K.ball(face_, 0.0125, eyes, Vector3(x * 0.028, 0.1375, 0.036), Vector3(1.25, 0.62, 0.6), 10).rotation_degrees.z = x * 16
	flame = K.ball(n, 0.022, K.glow(Color(0.1, 0.5, 1.0), 1.5), at + Vector3(0.3, 0.23, 0.09), Vector3(1, 1.7, 1), 10) # 도깨비불
	candle = OmniLight3D.new()
	candle.light_color = Color(0.35, 0.8, 1.0)
	candle.omni_range = 0.7
	candle.light_energy = 0.4
	candle.position = at + Vector3(0.3, 0.27, 0.36)
	n.add_child(candle)


## 모서리가 둥근 기둥 (캡슐 통, 뚜껑)
func _round(p: Node3D, size: Vector3, r: float, mat: Material, at: Vector3) -> void:
	K.box(p, Vector3(size.x - r * 2, size.y, size.z), mat, at)
	for sx in [-1, 1]:
		K.box(p, Vector3(r, size.y, size.z - r * 2), mat, at + Vector3(sx * (size.x - r) / 2, 0, 0))
		for sz in [-1, 1]:
			K.cyl(p, r, size.y, mat, at + Vector3(sx * (size.x / 2 - r), 0, sz * (size.z / 2 - r)), Vector3.ZERO, -1, 16)


## 왼쪽 면: 뽑기 기계를 3대씩 3줄로 쌓는다
func _gacha() -> void:
	var wall := Node3D.new()
	wall.position = SIDE.gacha
	wall.rotation_degrees.y = 90
	add_child(wall)
	node.gacha = wall
	var rack := Node3D.new()
	wall.add_child(rack)
	var rust := K.tex("rust", 1.4, 0.5, 0.75)
	for x in [-1.12, 1.12]:
		K.box(rack, Vector3(0.07, 2.62, 0.4), rust, Vector3(x, 1.31, -0.08))
	for y in [0.03, 0.89, 1.75]:
		K.box(rack, Vector3(2.24, 0.04, 0.42), rust, Vector3(0, y - 0.02, -0.08))
	K.box(rack, Vector3(2.3, 2.62, 0.03), K.tex("dark", 0.8, 0.3), Vector3(0, 1.31, -0.3))
	# 빈 캡슐을 버리는 통과 안내판
	K.cyl(rack, 0.2, 0.5, K.tex("blue", 1.5, 0.3), Vector3(-1.62, 0.25, 0.05), Vector3.ZERO, 0.24, 14)
	seed(8)
	for i in 12:
		K.ball(rack, 0.062, K.flat([Color(0.9, 0.2, 0.25), Color(0.95, 0.93, 0.88), Color(0.2, 0.55, 0.9), Color(1.0, 0.75, 0.15)][i % 4], 0.0, 0.3), Vector3(-1.62 + cos(i * 2.4) * 0.12, 0.5 + 0.02 * (i % 4), 0.05 + sin(i * 2.4) * 0.12), Vector3(1, 0.6, 1), 8)
	randomize()
	K.box(rack, Vector3(0.62, 0.86, 0.04), K.tex("wood", 1.5), Vector3(-1.62, 1.55, -0.2))
	K.box(rack, Vector3(0.55, 0.79, 0.02), K.flat(Color(0.98, 0.6, 0.68), 0.0, 0.7), Vector3(-1.62, 1.55, -0.175))
	K.bake(rack)
	K.label(wall, "뽑기", 0.2, Color(0.55, 0.08, 0.15), Vector3(-1.62, 1.78, -0.155))
	K.label(wall, "윗줄 음식\n가운데 음료\n아랫줄 장신구", 0.075, Color(0.3, 0.06, 0.12), Vector3(-1.62, 1.5, -0.155))
	K.label(wall, "오른쪽일수록 비싸고\n좋은 것이 나와요", 0.05, Color(0.55, 0.08, 0.15), Vector3(-1.62, 1.26, -0.155))
	info.lcd = []
	var made := [null, null]
	for i in D.GACHAS:
		var n := Node3D.new()
		n.position = Vector3((i % 3 - 1) * 0.72, 0.03 + (2 - i / 3) * 0.86, 0.0)
		n.scale = Vector3(1.12, 0.8, 0.88)
		wall.add_child(n)
		made[i % 2] = _capsule_machine(n, i, made[i % 2])
	gacha_lamp.position = Vector3(0, 2.6, 1.5)
	gacha_lamp.rotation_degrees = Vector3(-42, 0, 0)
	gacha_lamp.light_color = Color(1.0, 0.9, 0.72)
	gacha_lamp.light_energy = 4.0
	gacha_lamp.spot_range = 4.5
	gacha_lamp.spot_angle = 58
	gacha_lamp.shadow_enabled = true
	gacha_lamp.light_volumetric_fog_energy = 0.4
	wall.add_child(gacha_lamp)


## 캡슐 뽑기 한 대: 위는 투명한 캡슐 통, 아래는 큰 둥근 손잡이와 검은 배출구.
## 움직이지 않는 부분은 한 번만 만들어(body) 같은 색 기계끼리 나눠 쓴다
func _capsule_machine(top: Node3D, id: int, body: Variant) -> ArrayMesh:
	var n := Node3D.new()
	var white := K.tex("gray", 1.2, 0.0, 0.45, Color(1.75, 1.7, 1.6)) if id % 2 == 0 else K.tex("red", 1.2, 0.0, 0.45)
	var navy := K.flat(Color(0.05, 0.09, 0.26), 0.1, 0.4)
	var black := K.flat(Color(0.025, 0.025, 0.035), 0.2, 0.25)
	var steel := K.flat(Color(0.75, 0.75, 0.75), 0.85, 0.3)
	K.box(n, Vector3(0.46, 0.28, 0.36), K.tex("dark", 1.0, 0.4), Vector3(0, 0.14, -0.06))
	K.box(n, Vector3(0.52, 0.42, 0.34), white, Vector3(0, 0.45, -0.08))
	# 캡슐 통: 바닥, 캡슐, 투명한 벽, 뚜껑
	_round(n, Vector3(0.52, 0.03, 0.4), 0.09, white, Vector3(0, 0.675, -0.05))
	var cs := [Color(0.9, 0.2, 0.25), Color(0.2, 0.55, 0.9), Color(0.3, 0.75, 0.4), Color(1.0, 0.75, 0.15), Color(0.65, 0.35, 0.85)]
	seed(5)
	for i in 30:
		var at := Vector3(-0.18 + (i % 5) * 0.09 + randf_range(-0.012, 0.012), 0.735 + (i / 15) * 0.075, -0.17 + (i / 5 % 3) * 0.09 + randf_range(-0.012, 0.012))
		K.ball(n, 0.044, K.flat(cs[randi() % 5], 0.0, 0.25), at, Vector3.ONE, 8)
		K.cyl(n, 0.0455, 0.008, K.flat(Color(0.95, 0.95, 0.92), 0.0, 0.3), at, Vector3(randf_range(-50, 50), 0, randf_range(-50, 50)), -1, 8)
	randomize()
	var clear := K.glass(Color(0.75, 0.9, 0.95, 0.13))
	for w in [[Vector3(0.36, 0.27, 0.006), Vector3(0, 0.825, 0.147)], [Vector3(0.006, 0.27, 0.24), Vector3(-0.257, 0.825, -0.05)], [Vector3(0.006, 0.27, 0.24), Vector3(0.257, 0.825, -0.05)]]:
		K.box(n, w[0], clear, w[1]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sx in [-1, 1]:
		K.box(n, Vector3(0.115, 0.27, 0.006), clear, Vector3(sx * 0.218, 0.825, 0.108), Vector3(0, sx * 45, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_round(n, Vector3(0.54, 0.045, 0.42), 0.1, white, Vector3(0, 0.98, -0.05))
	# 통 앞에 끼운 안내 종이
	K.box(n, Vector3(0.27, 0.225, 0.004), K.flat(Color(0.98, 0.6, 0.68), 0.0, 0.6), Vector3(0.03, 0.825, 0.14))
	K.box(n, Vector3(0.27, 0.075, 0.003), K.flat(Color(1.0, 0.85, 0.3), 0.0, 0.6), Vector3(0.03, 0.9, 0.142))
	K.label(top, D.ROW_NAME[id / 3], 0.075, Color(0.55, 0.08, 0.15), Vector3(0.03, 0.9, 0.152))
	for i in 3: # 나오는 것 그림
		var pic := Sprite3D.new()
		pic.region_enabled = true
		if id < 6: # 비싼 기계일수록 효과 있는 음식 그림이 많다
			pic.texture = load("res://art/food.png")
			pic.region_rect = Rect2([[0, 1, 2], [0, 3, 2], [3, 0, 3], [4, 5, 6], [4, 8, 6], [6, 7, 8]][id][i] * 64, 0, 64, 64)
		else:
			pic.texture = load("res://art/icons.png")
			pic.region_rect = [Rect2(64, 64, 64, 64), Rect2(192, 0, 64, 64), Rect2(384, 0, 64, 64)][i]
		pic.pixel_size = 0.0013
		pic.position = Vector3(-0.052 + i * 0.082, 0.785, 0.152)
		top.add_child(pic)
	# 앞판: 앉은 자리에서 잘 보이게 조금 뒤로 누웠다
	var f := Node3D.new()
	f.position = Vector3(0, 0.46, 0.13)
	f.rotation_degrees.x = -14
	top.add_child(f)
	var g := Node3D.new() # 앞판에서 움직이지 않는 것
	f.add_child(g)
	K.box(g, Vector3(0.52, 0.42, 0.06), white, Vector3.ZERO)
	var c := Vector3(0.03, 0.075, 0.032)
	K.cyl(g, 0.128, 0.008, navy, c, Vector3(90, 0, 0), -1, 24)
	for i in 5: # 남색 고리 오른쪽 아래의 노란 줄무늬
		var a := deg_to_rad(-75 + i * 24)
		K.box(g, Vector3(0.03, 0.016, 0.004), K.flat(Color(1.0, 0.85, 0.35), 0.0, 0.5), c + Vector3(cos(a) * 0.111, sin(a) * 0.111, 0.005), Vector3(0, 0, -75 + i * 24))
	var knob := Node3D.new()
	knobs.append(knob)
	knob.position = c + Vector3(0, 0, 0.018)
	f.add_child(knob)
	var cream := K.flat(Color(0.95, 0.93, 0.86), 0.0, 0.35)
	K.cyl(knob, 0.09, 0.03, cream, Vector3.ZERO, Vector3(90, 0, 0), -1, 24)
	K.box(knob, Vector3(0.165, 0.046, 0.05), K.flat(Color(0.8, 0.78, 0.72), 0.0, 0.35), Vector3(0, 0, 0.03))
	K.box(knob, Vector3(0.13, 0.007, 0.004), K.flat(Color(0.25, 0.55, 0.85), 0.0, 0.5), Vector3(0, 0, 0.0565))
	# 값이 뜨는 초록 창과 동전 구멍
	K.box(g, Vector3(0.15, 0.062, 0.012), black, Vector3(-0.175, 0.165, 0.032))
	info.lcd.append(K.label(f, "", 0.031, Color(0.5, 1.0, 0.55), Vector3(-0.175, 0.165, 0.041), Vector3.ZERO, 1.5))
	K.cyl(g, 0.03, 0.012, steel, Vector3(0.21, 0.16, 0.032), Vector3(90, 0, 0), -1, 14)
	K.box(g, Vector3(0.007, 0.036, 0.004), black, Vector3(0.21, 0.16, 0.04))
	# 왼쪽 아래 검은 배출구, 오른쪽 아래 거스름돈 구멍, 앞으로 나온 받침
	K.box(g, Vector3(0.21, 0.155, 0.02), navy, Vector3(-0.13, -0.115, 0.03))
	K.box(g, Vector3(0.18, 0.125, 0.02), black, Vector3(-0.13, -0.115, 0.036))
	K.box(g, Vector3(0.18, 0.012, 0.03), K.flat(Color(0.12, 0.12, 0.15), 0.3, 0.3), Vector3(-0.13, -0.06, 0.045))
	K.box(g, Vector3(0.085, 0.075, 0.012), steel, Vector3(0.14, -0.12, 0.032))
	K.box(g, Vector3(0.055, 0.045, 0.012), black, Vector3(0.14, -0.115, 0.036))
	_round(n, Vector3(0.54, 0.04, 0.24), 0.06, white, Vector3(0, 0.255, 0.18))
	for q in g.get_children(): # 앞판을 몸통에 합친다
		g.remove_child(q)
		q.transform = f.transform * q.transform
		n.add_child(q)
	if body == null:
		body = K.bake(n)
	else:
		for q in n.get_children():
			if q.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				q.free()
		var i := MeshInstance3D.new()
		i.mesh = body
		n.add_child(i)
	top.add_child(n)
	K.bake(knob)
	var capsule := K.ball(top, 0.055, K.glow(Color(1, 0.75, 0.3), 1.0), Vector3(-0.13, 0.33, 0.2))
	capsule.visible = false
	capsules.append(capsule)
	K.spot(top, "gacha%d" % id, Vector3(0.54, 1.0, 0.56), Vector3(0, 0.5, 0.03))
	return body


func _seller() -> void:
	var n := Node3D.new()
	n.position = SIDE.seller
	n.rotation_degrees.y = -38
	n.scale = Vector3(1.38, 1.08, 1.2)
	add_child(n)
	node.seller = n
	var p := K.tex("green", 1.2, 0.35, 0.7)
	K.box(n, Vector3(0.6, 0.6, 0.46), p, Vector3(0, 0.3, 0))
	# 앞면 아래의 돈 나오는 구멍: 앉은 사람을 보고 있고, 돈은 바로 앞 바닥으로 떨어진다
	var tin := K.flat(Color(0.6, 0.6, 0.62), 0.7, 0.35)
	K.box(n, Vector3(0.38, 0.2, 0.012), K.flat(Color(0.01, 0.015, 0.012)), Vector3(0, 0.25, 0.232))
	for q in [[Vector3(0.42, 0.025, 0.05), Vector3(0, 0.36, 0.245)], [Vector3(0.025, 0.24, 0.05), Vector3(-0.2, 0.25, 0.245)], [Vector3(0.025, 0.24, 0.05), Vector3(0.2, 0.25, 0.245)]]:
		K.box(n, q[0], tin, q[1])
	K.box(n, Vector3(0.4, 0.015, 0.13), tin, Vector3(0, 0.135, 0.28), Vector3(24, 0, 0))
	K.label(n, "돈 나오는 곳", 0.062, Color(0.8, 1.0, 0.85), Vector3(0, 0.415, 0.236))
	var f := Node3D.new() # 앉은 사람 쪽으로 누운 앞판
	f.position = Vector3(0, 0.78, 0.07)
	f.rotation_degrees.x = -26
	n.add_child(f)
	K.box(f, Vector3(0.6, 0.62, 0.14), p, Vector3(0, 0, -0.05))
	K.box(f, Vector3(0.54, 0.13, 0.02), K.flat(Color(0.02, 0.05, 0.03)), Vector3(0, 0.23, 0.025))
	info.seller = K.label(f, "복권 판매", 0.085, Color(0.45, 1.0, 0.6), Vector3(0, 0.23, 0.038), Vector3.ZERO, 1.6)
	info.total = K.label(f, "", 0.05, Color(0.45, 1.0, 0.6), Vector3(0, 0.196, 0.038), Vector3.ZERO, 1.4)
	# 누르는 칸: 사기와 고르기. [이름, 색, 글, 자리, 크기]
	for q in [["ticket", Color(1.0, 0.5, 0.3), "복권 사기", Vector2(0, 0.088), BUY_KEY], ["pick", Color(0.85, 0.85, 0.7), "종류, 장수 고르기", Vector2(0, -0.042), PICK_KEY]]:
		var at := Vector3(q[3].x, q[3].y, 0.03)
		buys[q[0]] = K.box(f, Vector3(q[4].x, q[4].y, 0.03), K.glow(q[1], 0.55), at).material_override
		K.label(f, q[2], 0.095 if q[0] != "pick" else 0.058, Color(0.05, 0.03, 0.03), at + Vector3(0, 0, 0.018))
		K.spot(f, "size" if q[0] == "pick" else "buy_" + q[0], Vector3(q[4].x + 0.01, q[4].y + 0.01, 0.03), at) # 앞으로 튀어나오면 위 칸을 가린다
	K.spot(f, "size", Vector3(0.54, 0.12, 0.02), Vector3(0, 0.23, 0.026))
	K.box(f, Vector3(0.54, 0.15, 0.03), K.tex("dark", 2.0, 0.5), Vector3(0, -0.18, 0.02))
	K.box(f, Vector3(0.4, 0.025, 0.02), K.glow(Color(0.3, 1.0, 0.5), 1.6), Vector3(0, -0.135, 0.035))
	inlet.position = Vector3(0, -0.135, 0.05)
	f.add_child(inlet)
	K.label(f, "긁은 복권 넣는 곳", 0.054, Color(0.8, 1.0, 0.85), Vector3(0, -0.205, 0.038))
	var o := OmniLight3D.new()
	o.position = Vector3(0, 1.1, 0.3)
	o.light_color = Color(0.4, 1.0, 0.6)
	o.light_energy = 0.25
	o.omni_range = 0.9
	n.add_child(o)
	var pay_ := OmniLight3D.new() # 구멍 앞 바닥을 밝혀 나온 돈이 잘 보이게
	pay_.position = Vector3(0, 0.5, 0.6)
	pay_.light_color = Color(1.0, 0.85, 0.55)
	pay_.light_energy = 0.7
	pay_.light_specular = 0.2
	pay_.omni_range = 1.1
	n.add_child(pay_)
	K.spot(n, "seller", Vector3(0.6, 0.6, 0.46), Vector3(0, 0.3, 0))
	K.spot(f, "seller", Vector3(0.6, 0.52, 0.1), Vector3(0, 0, -0.05)) # 단추보다 뒤에 있어야 단추가 눌린다


## 꽝 게이지: 방 가운데 쪽 기둥에 굵은 전구 칸 CELLS개. 남은 횟수를 아는 기계는 그 위에 숫자판이 붙는다
func _gauge(m: String, n: Node3D, set_: Node3D, q: float) -> Dictionary:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var b := BoxMesh.new()
	b.size = Vector3(0.1, 0.098, 0.03)
	var p := StandardMaterial3D.new()
	p.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.vertex_color_use_as_albedo = true
	b.material = p
	mm.mesh = b
	mm.instance_count = CELLS
	for i in CELLS:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(q * (W / 2 - 0.075), MID + (i - (CELLS - 1) / 2.0) * 0.124, 0.385)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	var g := {mm = mm, mi = mi, pop = 0.0, burst = 0.0, was = 0.0, left = -1}
	if game.gauge_left(m) >= 0:
		var plate := Node3D.new()
		plate.position = Vector3(q * 0.42, 1.93, 0.41)
		n.add_child(plate)
		K.box(plate, Vector3(0.53, 0.31, 0.03), K.flat(Color(0.55, 0.42, 0.2), 0.5, 0.4), Vector3(0, 0, -0.02))
		K.box(plate, Vector3(0.5, 0.28, 0.03), K.flat(Color(0.02, 0.015, 0.015), 0.2, 0.4), Vector3(0, 0, -0.012))
		g.plate = plate
		g.cap = K.label(plate, "폭발까지 꽝" if m == "slot" else "보상까지 동전", 0.072, Color(1.0, 0.86, 0.6), Vector3(0, 0.09, 0.008), Vector3.ZERO, 1.2)
		g.tag = K.label(plate, "", 0.185, Color.WHITE, Vector3(0, -0.045, 0.008))
	return g


func _draw_gauge(m: String, open: bool, dt: float) -> void:
	var g: Dictionary = gauge[m]
	var v: float = game.s.gauge[m]
	g.mi.visible = open
	if v < g.was - 1.0 and g.was >= D.GAUGE[m] - 1.5 and open: # 가득 차서 터졌다
		g.burst = 2.4
	g.was = v
	g.burst = maxf(0.0, g.burst - dt)
	g.pop = maxf(0.0, g.pop - dt * 3.5)
	var part: float = v / D.GAUGE[m]
	var hot := clampf((part - 0.75) / 0.09, 0.0, 1.0) # 끝이 가까우면 붉게 두근거린다
	var beat := 0.5 + 0.5 * sin(t * TAU * 1.4) # 1초에 한두 번만 부드럽게
	var on := int(part * CELLS + 0.001)
	for i in CELLS:
		var c := Color(0.13, 0.07, 0.045)
		if g.burst > 0.0: # 아래에서 위로 한꺼번에 켜졌다가 천천히 꺼진다
			c = Color(1.0, 0.85, 0.4) * (2.6 * clampf(g.burst / 0.8, 0.05, 1.0) if (2.4 - g.burst) * 50.0 > i else 0.3)
		elif i < on:
			c = Color(1.0, 0.5, 0.06).lerp(Color(1.0, 0.07, 0.03), hot) * (0.95 + hot * 0.35 * beat)
		g.mm.set_instance_color(i, c)
	if not g.has("tag"):
		return
	g.plate.visible = open
	var left: int = 0 if g.burst > 0.0 else game.gauge_left(m)
	if left != g.left:
		if left < g.left:
			g.pop = 1.0
		g.left = left
		g.tag.text = str(left)
	var k: float = 1.0 + 0.32 * g.pop + (0.08 * beat * hot if g.burst <= 0.0 else 0.25)
	g.tag.scale = Vector3.ONE * k
	g.tag.modulate = Color(1.0, 0.8, 0.35).lerp(Color(1.0, 0.2, 0.1), hot) * (1.5 + 0.5 * g.pop + hot * beat * 0.5)


## 돈이 튀어나오는 자리와 방향 (방 가운데 쪽으로)
func mouth(m: String) -> Array:
	var q := -signf(SEAT[m].x)
	var side := 0.9 if m == "slot" else 0.25 # 슬롯의 돈은 판매기에 가리지 않게 가운데 쪽으로
	return [node[m].to_global(Vector3(q * 0.4, 0.5, 0.42)), (node[m].global_basis.z + Vector3(q * side, 0, 0)).normalized()]


## 판매기에서 돈이 나오는 자리와 방향: 앉은 사람을 보는 앞면의 구멍에서 바로 앞 바닥으로
func chute() -> Array:
	return [node.seller.to_global(Vector3(0, 0.24, 0.28)), node.seller.global_basis.z.normalized() * 0.4]


## 손에서 놓은 돈이 기계의 틈으로 빨려 들어간다
func coin_in(m: String, from: Vector3) -> void:
	var q := -signf(SEAT[m].x)
	var to: Vector3 = node[m].to_global(Vector3(-q * 0.5, 0.43, 0.4))
	for i in 3:
		var c := Node3D.new()
		add_child(c)
		K.cyl(c, 0.05, 0.016, K.glow(Color(1.0, 0.68, 0.18), 0.6), Vector3.ZERO, Vector3(0, 0, 90), -1, 12)
		c.global_position = from
		c.visible = false
		var w := create_tween()
		w.tween_interval(i * 0.06)
		w.tween_callback(func(): c.visible = true)
		w.tween_property(c, "global_position", to + node[m].global_basis.z * 0.12, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		w.tween_property(c, "global_position", to - node[m].global_basis.z * 0.12, 0.1)
		w.tween_callback(c.queue_free)
	hit(m, 0.35)


func hit(m: String, k := 1.0) -> void:
	if flash.has(m):
		flash[m] = maxf(flash[m], k)


## 크게 터졌다: 그 기계의 불빛이 방을 물들인다
func blaze(m: String, k: float) -> void:
	flood[m] = maxf(flood[m], k)


## 전광판에 잠깐 띄운다
func show_board(m: String, text: String) -> void:
	count.erase(m)
	board[m].text = text
	board_t[m] = 2.6


## 딴 돈은 0부터 빠르게 올라간다
func show_win(m: String, v: float) -> void:
	var from: float = count[m][0] if count.has(m) and count[m][1] < 0.9 else 0.0 # 잇달아 따면 더해서 센다
	count[m] = [from + v, 0.0]
	board_t[m] = 3.4


func show_sold(text: String) -> void:
	sold_text = text
	sold_t = 2.2


## 새 게임이나 저장본을 부를 때 전광판과 불을 끈다
func calm() -> void:
	sold_t = 0.0
	for m in D.PLAY:
		board_t[m] = 0.0
		flash[m] = 0.0
		flood[m] = 0.0


## 딴 돈이 없을 때 전광판: 룰렛은 건 곳과 나온 숫자, 구슬은 위험도
func _idle_board(m: String) -> String:
	if m == "wheel":
		if not game.wheel.is_empty():
			return D.bet_name(game.wheel.bet) if game.wheel.t < 1.6 else "베팅 끝"
		if game.last_num >= 0:
			return "%d %s" % [game.last_num, "" if game.last_num == 0 else "빨강" if game.last_num in D.RED else "검정"]
	if m == "slot":
		if game.spin.has("wait"):
			return "다시 돌릴 릴은?"
		if game.s.devil > 0:
			return "상금 2배 %d판" % game.s.devil
	return ""


func _busy(m: String) -> bool:
	match m:
		"push": return game.pusher.live or game.push_wait > 0
		"plinko": return not game.balls.is_empty()
		"wheel": return not game.wheel.is_empty()
	return not game.spin.is_empty()


func play_lever() -> void:
	pull = 1.0


func _process(dt: float) -> void:
	t += dt
	var s: Dictionary = game.s
	for m in D.PLAY:
		var open: bool = game.opened(m)
		if D.PLAY.find(m) < shut: # 게임 오버: 셔터가 떨어진다
			open = false
			roll[m] = minf(1.0, roll[m] + dt * 5.0)
			lock[m].scale.y = maxf(0.03, roll[m])
		elif open and roll[m] > 0.0 and seen and not wait_: # 정면을 볼 때 드르륵 올라간다
			if roll[m] == 1.0:
				jingle.emit("shutter")
			roll[m] = maxf(0.0, roll[m] - dt * 0.55)
			lock[m].scale.y = maxf(0.03, roll[m])
			hit(m, 1.0)
		elif not open:
			lock[m].scale.y = 1.0
		lock[m].visible = roll[m] > 0.0
		flash[m] = maxf(0.0, flash[m] - dt * 0.8)
		flood[m] = maxf(0.0, flood[m] - dt * 0.45)
		var on: bool = open and (_busy(m) or flash[m] > 0.0)
		run[m] = move_toward(run[m], 1.0 if on else 0.0, dt * (5.0 if on else 1.2))
		var beat: float = 0.5 + 0.5 * sin(t * 12.0)
		lights[m].light_energy = (0.14 if open else 0.3) + run[m] * 1.1 + flash[m] * 0.8 * beat
		signs[m].emission_energy_multiplier = (0.12 if open else 0.03) + run[m] * 1.3 + flash[m] * beat
		floods[m].visible = flood[m] > 0.01
		floods[m].light_energy = minf(flood[m], 1.0) * (1.6 + 1.0 * beat)
		board_t[m] -= dt
		if board_t[m] <= 0 or not open:
			count.erase(m)
			board[m].text = _idle_board(m) if open else ""
		elif count.has(m):
			count[m][1] += dt
			board[m].text = D.won(count[m][0] * minf(1.0, 0.1 + count[m][1] / 0.9))
		_draw_gauge(m, open, dt)
		slits[m].emission_energy_multiplier = (2.2 if not calling else 4.0 + 3.0 * beat) if open else 0.1
		info[m].text = "" if not open else "+%d%%" % s.boost[m]
	for i in info.lcd.size():
		info.lcd[i].text = D.won(game.gacha_cost(i))
	buys.ticket.emission_energy_multiplier = 0.55 if s.cash >= game.size() * game.many() else 0.12
	jolt = maxf(0.0, jolt - dt * 2.5)
	node.seller.rotation.z = sin(t * 60.0) * 0.012 * jolt
	sold_t -= dt
	var many: int = game.many()
	info.seller.text = sold_text if sold_t > 0 else "한 장 " + D.won(game.size()) if many == 1 else D.won(game.size()) + " x " + D.comma(many)
	info.total.text = "" if sold_t > 0 or many == 1 else "모두 " + D.won(game.size() * many)
	info.seller.position.y = 0.23 if info.total.text == "" else 0.25
	info.seller.pixel_size = (0.085 if info.total.text == "" else 0.064) / 60.0
	face.emission_energy_multiplier = lerpf(0.1, 0.45, run.wheel)
	for m in reels:
		m.set_shader_parameter("power", lerpf(0.3, 1.1, run.slot))
	var full: float = s.gauge.slot / D.GAUGE.slot # 도깨비의 눈
	var mad: bool = s.devil > 0
	eyes.emission = Color(1.0, 0.55, 0.15).lerp(Color(1.0, 0.06, 0.03), 1.0 if mad else full)
	eyes.emission_energy_multiplier = (0.4 + full * 2.4) if not mad else 3.4 + 1.6 * sin(t * 9.0)
	flame.scale = Vector3(1, 1.9 + 0.25 * sin(t * 11.0) + 0.15 * sin(t * 23.0), 1)
	candle.light_energy = 0.22 + 0.04 * sin(t * 13.0) + flood.slot * 0.4
	var show: bool = seen
	pane.render_target_update_mode = SubViewport.UPDATE_ALWAYS if show else SubViewport.UPDATE_DISABLED
	pane_mat.emission_energy_multiplier = lerpf(0.55, 1.15, run.push)
	press.position.y = 0.61 if game.pusher.q > 0 else 0.63
	press.material_override.emission_energy_multiplier = 0.5 + run.push * (0.7 + 0.5 * sin(t * 5.0))
	_draw_plinko()
	_draw_wheel()
	_draw_slot(dt)
	for i in capsules.size():
		var mine: bool = not game.cap.is_empty() and game.cap.at == i
		if mine:
			last_draw = i
			knobs[i].rotation.z = -game.cap.t * 5.0
			capsules[i].position = Vector3(-0.13, 0.33, 0.2 + maxf(0.0, game.cap.t - 0.7) * 0.1)
		capsules[i].visible = (mine and game.cap.t > 0.7) or (last_draw == i and not s.item.is_empty())


func _draw_plinko() -> void:
	var w: Array = game.way().b
	var rows := w.size() - 1
	var bd: Dictionary = boards[rows / 2 - 1]
	var up: float = game.bonus("plinko")
	var now := [w, snappedf(up, 0.01)]
	if shown_bins != now: # 판을 바꾸거나 배수를 올리면 칸의 숫자도 바뀐다
		shown_bins = now
		for b in boards:
			b.n.visible = b == bd
		for i in rows + 1:
			var v := w[i] * up as float
			bd.tags[i].text = D.short(v)
			bd.tags[i].pixel_size = [0.13, 0.12, 0.1, 0.085][rows / 2 - 1] * (0.78 if bd.tags[i].text.length() > 2 and rows > 4 else 1.0) / 60.0
			var c := Color(1.0, 0.3, 0.2) if i in [0, rows] else Color(1.0, 0.7, 0.2) if v >= 2 else Color(0.35, 0.9, 0.5) if v >= 1 else Color(0.3, 0.5, 0.75)
			bd.bins[i].emission = c
			bd.bins[i].albedo_color = c * 0.35
	for i in balls.size():
		var b := balls[i]
		b.visible = i < game.balls.size()
		if not b.visible:
			continue
		var q: Dictionary = game.balls[i]
		var n: int = q.path.size()
		var d: float = FALL / n
		var f: float = q.t / D.HOP[n]
		var r := int(f)
		var u := f - r
		var x := 0.0
		for j in mini(r, n):
			x += q.path[j] - 0.5
		var nx: float = x + (q.path[r] - 0.5 if r < n else 0.0)
		if r >= n: # 마지막은 칸으로
			d = 0.16
		b.position = Vector3(lerpf(x, nx, u) * pitch(n), 1.975 - mini(r, n) * FALL / n - d * u * u + 0.05 * sin(u * PI), 0.07)
	for i in rows + 1:
		bd.bins[i].emission_energy_multiplier = lerpf(0.2, 0.7, run.plinko) + (3.5 * maxf(0.0, game.lit.t) if game.lit.k == i else 0.0)


func _draw_wheel() -> void:
	disc.rotation.z = -game.wheel_a
	var a: float = PI / 2 - game.ball_a
	var r := 0.231
	if not game.wheel.is_empty(): # 바깥 길을 돌다가, 느려지면 마름모에 튕기고 칸 위를 통통 튄 뒤 멈춘다
		var u: float = minf(1.0, game.wheel.t / D.WHEEL_T)
		if u < 0.5:
			r = 0.455
		elif u < 0.7:
			var k := (u - 0.5) / 0.2
			r = lerpf(0.455, 0.27, k * k) + 0.03 * absf(sin(k * PI * 2.0)) * k
		else:
			var k := minf(1.0, (u - 0.7) / 0.3)
			r = lerpf(0.27, 0.231, minf(1.0, k * 1.6)) + 0.05 * absf(sin(k * PI * 3.5)) * pow(1.0 - k, 1.5)
	pip.position = Vector3(cos(a) * r, sin(a) * r, 0.045)
	pip.visible = game.last_num >= 0 or not game.wheel.is_empty()


func _draw_slot(dt: float) -> void:
	pull = maxf(0.0, pull - dt * 1.8)
	lever.rotation.x = sin(pull * PI) * 1.1
	var sp: Dictionary = game.spin
	var st: Array = sp.st if not sp.is_empty() else game.strips()
	if shown_strips != st:
		shown_strips = st
		for i in 3:
			reels[i].set_shader_parameter("cells", PackedInt32Array(st[i]))
	var at: Array = game.reel if sp.is_empty() else sp.at
	var n := float(D.REEL_LEN)
	var blink := 0.6 + 0.4 * sin(t * 14.0)
	for i in 3:
		if not sp.is_empty() and sp.t < sp.ends[i]:
			reel_pos[i] = fposmod(reel_pos[i] - dt * 26.0, n)
			reels[i].set_shader_parameter("blur", 1.0)
		else: # 멈출 때 살짝 지나쳤다가 제자리로
			var d := fposmod(at[i] - reel_pos[i] + n / 2, n) - n / 2
			if reels[i].get_shader_parameter("blur"):
				reel_pos[i] = fposmod(at[i] + 0.9, n)
				d = -0.9
				reels[i].set_shader_parameter("blur", 0.0)
			reel_pos[i] = fposmod(reel_pos[i] + d * minf(1.0, dt * 14.0), n)
		reels[i].set_shader_parameter("pos", reel_pos[i])
		var on := [0.0, 0.0, 0.0]
		for k in game.won_lines:
			on[D.LINES[k][i]] = blink
		reels[i].set_shader_parameter("lit", Vector3(on[0], on[1], on[2]))
		reels[i].set_shader_parameter("dim", 1.0 if game.won_lines.size() and sp.is_empty() else 0.0)
		holds[i].emission_energy_multiplier = 3.0 * blink if sp.has("wait") else 3.0 if sp.has("held") and sp.held != i else 0.1
	for i in lines.size():
		lines[i].visible = sp.is_empty() and i in game.won_lines
		lines[i].material_override.emission_energy_multiplier = 1.4 + 1.6 * blink
