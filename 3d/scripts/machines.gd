extends Node3D
## 기계의 생김새와 움직임. 규칙은 game.gd가 정하고, 여기서는 보이는 것만 맞춘다.

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const W := 1.6
const WIN := 1.52 ## 유리창 높이
const MID := 1.34 ## 유리창 가운데 높이
## 앉은 사람을 둘러싸는 반원: 양 끝 두 대가 나를 향한다
const SEAT := {push = Vector3(-2.55, 0, -2.745), plinko = Vector3(-0.85, 0, -3.07), wheel = Vector3(0.85, 0, -3.07), slot = Vector3(2.55, 0, -2.745)}
const TURN := {push = 22.0, plinko = 3.0, wheel = -3.0, slot = -22.0}
const COLOR := {push = Color(0.12, 0.5, 1.0), plinko = Color(0.15, 0.9, 0.3), wheel = Color(1.0, 0.55, 0.08), slot = Color(1.0, 0.16, 0.12), gacha = Color(1.0, 0.72, 0.25), seller = Color(0.4, 1.0, 0.6)}
const SIDE := {gacha = Vector3(-2.45, 0, 1.28), seller = Vector3(1.95, 0, -0.95)}

var game: RefCounted
var node := {}
var gauge := {}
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
var coins: MultiMesh
var golds: MultiMesh
var shelf: Node3D
var spout: Node3D
var spout_x := 0.0 ## 동전을 넣을 자리 (-0.68~0.68)
var tags: Array[Label3D] = []
var shown_risk := -1
var pays: Array[StandardMaterial3D] = []
var candle: Array[StandardMaterial3D] = []
var count := {} ## 전광판에서 올라가는 숫자: [얼마까지, 지난 시간]
var deck := Node3D.new() ## 동전 밀기의 기울어진 판
var balls: Array[MeshInstance3D] = []
var bins: Array[MeshInstance3D] = []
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
var tubes: Array[Node3D] = []
var flash := {}
var t := 0.0


func _ready() -> void:
	_push()
	_plinko()
	_wheel()
	_slot()
	_gacha()
	_seller()


## 네 기계의 공통 몸통: 큰 유리창, 위쪽의 얇은 전광판, 아래쪽의 돈 구멍과 투입구, 게이지
func _cab(m: String, paint: String) -> Node3D:
	var n := Node3D.new()
	n.position = SEAT[m]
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
	K.box(set_, Vector3(W, 0.24, 0.72), p, Vector3(0, 2.22, 0.01))
	K.box(set_, Vector3(W + 0.03, 0.04, 0.76), dk, Vector3(0, 0.57, 0.03))
	K.box(set_, Vector3(W + 0.02, 0.09, 0.72), dk, Vector3(0, 0.045, 0.0))
	# 방금 딴 돈이 뜨는 얇은 전광판
	K.box(set_, Vector3(W - 0.16, 0.17, 0.03), K.flat(Color(0.02, 0.015, 0.015), 0.2, 0.3), Vector3(0, 2.22, 0.375))
	board[m] = K.label(n, "", 0.15, Color(1.0, 0.72, 0.25), Vector3(0, 2.215, 0.395), Vector3.ZERO, 1.7)
	board_t[m] = 0.0
	# 돌아갈 때 켜지는 유리창 테두리 불
	var sm := K.glow(COLOR[m], 0.2)
	K.box(n, Vector3(W - 0.18, 0.022, 0.02), sm, Vector3(0, 2.085, 0.35))
	K.box(n, Vector3(W - 0.18, 0.022, 0.02), sm, Vector3(0, 0.6, 0.35))
	K.box(n, Vector3(0.022, WIN - 0.02, 0.02), sm, Vector3(-W / 2 + 0.045, MID, 0.355))
	signs[m] = sm
	# 돈 나오는 곳은 방 가운데 쪽, 넣는 곳은 바깥쪽
	var q := -signf(SEAT[m].x)
	K.box(set_, Vector3(0.66, 0.2, 0.05), K.flat(Color(0.02, 0.02, 0.02)), Vector3(q * 0.3, 0.24, 0.34))
	K.box(set_, Vector3(0.72, 0.04, 0.12), dk, Vector3(q * 0.3, 0.13, 0.38))
	K.box(set_, Vector3(0.2, 0.3, 0.05), dk, Vector3(-q * 0.5, 0.3, 0.355))
	K.box(n, Vector3(0.03, 0.15, 0.02), K.glow(COLOR[m], 2.5), Vector3(-q * 0.5, 0.32, 0.385))
	info[m] = K.label(n, "", 0.12, Color(1, 0.86, 0.55), Vector3(q * 0.3, 0.44, 0.358), Vector3.ZERO, 1.1)
	# 꽝 게이지
	K.box(set_, Vector3(0.06, WIN - 0.04, 0.03), K.flat(Color(0.03, 0.03, 0.03)), Vector3(W / 2 - 0.045, MID, 0.355))
	gauge[m] = K.box(n, Vector3(0.035, WIN - 0.08, 0.02), K.glow(Color(1.0, 0.45, 0.15), 2.0), Vector3(W / 2 - 0.045, MID, 0.375))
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
	# 잠겨 있을 때 덮는 셔터
	var sh := Node3D.new()
	n.add_child(sh)
	for i in 14:
		K.box(sh, Vector3(W - 0.18, 0.11, 0.03), K.tex("gray", 1.2, 0.5, 0.8, Color(0.7, 0.72, 0.7)), Vector3(0, 0.64 + i * 0.109, 0.33), Vector3(-9, 0, 0))
	K.box(sh, Vector3(0.74, 0.34, 0.03), K.tex("amber", 1.0, 0.3), Vector3(0, MID, 0.37), Vector3(0, 0, -3))
	K.bake(sh)
	var lk := K.label(sh, "", 0.13, Color(0.09, 0.05, 0.03), Vector3(0, MID, 0.39), Vector3(0, 0, -3))
	lock[m] = [sh, lk]
	# 투입기 관 (사면 나타난다)
	var tb := Node3D.new()
	n.add_child(tb)
	K.cyl(tb, 0.045, 0.42, K.tex("rust", 2.0, 0.8, 0.5, Color(1.3, 1.1, 0.9)), Vector3(-q * 0.5, 2.55, 0.1))
	K.box(tb, Vector3(0.18, 0.08, 0.18), K.tex("amber", 2.0, 0.6), Vector3(-q * 0.5, 2.37, 0.1))
	tb.visible = false
	tubes.append(tb)
	K.spot(n, m, Vector3(W, 2.35, 0.74), Vector3(0, 1.17, 0.02))
	return n


func _multi(p: Node3D, r: float, h: float, c: Color, count: int) -> MultiMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 10
	cm.rings = 1
	cm.material = K.flat(c, 0.35, 0.35)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cm
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	p.add_child(mi)
	return mm


func _glass(n: Node3D) -> void:
	K.plane(n, Vector2(W - 0.18, WIN - 0.04), K.glass(Color(0.6, 0.8, 0.8, 0.06)), Vector3(0, MID, 0.34))


const DECK := Vector2(0.0085, 0.0162) ## 동전 자리 한 칸의 가로와 깊이
const STEP := 0.085 ## 위층 선반의 높이


## 동전 자리(가로 0~160, 깊이)를 판 위의 점으로
static func on_deck(x: float, z: float, y: float) -> Vector3:
	return Vector3((x - 80.0) * DECK.x, y, (z - D.PUSH_FRONT) * DECK.y + 0.55)


func _push() -> void:
	var n := _cab("push", "blue")
	n.add_child(deck) # 두 층이 다 보이게 앞으로 기울인 판
	deck.position = Vector3(0, 1.2, 0.0)
	deck.rotation_degrees.x = 57
	var steel := K.tex("gray", 1.5, 0.7, 0.45)
	K.box(deck, Vector3(W - 0.2, 0.04, 1.14), steel, Vector3(0, -0.02, 0.0)) # 아래층: 움직이지 않는다
	shelf = Node3D.new() # 위층: 앞뒤로 움직인다
	deck.add_child(shelf)
	K.box(shelf, Vector3(W - 0.24, STEP - 0.01, 0.76), steel, Vector3(0, STEP / 2 - 0.005, -0.38))
	K.box(shelf, Vector3(W - 0.24, STEP - 0.01, 0.02), K.tex("red", 1.2, 0.6, 0.45), Vector3(0, STEP / 2 - 0.005, 0.005))
	var back := on_deck(80, D.PUSH_BACK, 0).z # 위층 동전을 막는 뒤쪽 벽
	K.box(deck, Vector3(W - 0.2, 0.2, 0.05), K.tex("red", 1.2, 0.6, 0.45), Vector3(0, STEP + 0.11, back - 0.03))
	K.box(deck, Vector3(W - 0.26, 0.02, 0.02), K.glow(Color(1.0, 0.8, 0.3), 1.2), Vector3(0, STEP + 0.17, back))
	for x in [-1, 1]: # 옆 구멍: 여기로 떨어진 동전은 기계 몫
		K.box(deck, Vector3(D.GUTTER * DECK.x, 0.05, 0.07), K.flat(Color(0.01, 0.01, 0.01)), Vector3(x * (80.0 - D.GUTTER / 2) * DECK.x, 0.0, 0.55))
	K.box(deck, Vector3((160.0 - D.GUTTER * 2) * DECK.x, 0.03, 0.04), K.glow(Color(1.0, 0.8, 0.3), 1.6), Vector3(0, -0.005, 0.57))
	spout = Node3D.new() # 동전이 나오는 주둥이. 넣는 자리를 따라 좌우로 움직인다
	n.add_child(spout)
	K.box(n, Vector3(W - 0.2, 0.025, 0.025), steel, Vector3(0, 2.03, 0.02))
	K.box(spout, Vector3(0.13, 0.09, 0.1), K.tex("amber", 2.0, 0.5), Vector3(0, 2.02, 0.04))
	K.cyl(spout, 0.03, 0.1, steel, Vector3(0, 1.94, 0.05), Vector3.ZERO, 0.05)
	coins = _multi(deck, 0.043, 0.017, Color(1.0, 0.66, 0.16), 240)
	golds = _multi(deck, 0.058, 0.034, Color(1.0, 0.95, 0.75), 30)
	_glass(n)


const PITCH := 0.153 ## 못과 칸의 간격
const DROP := 0.128 ## 못 한 줄의 높이


func _plinko() -> void:
	var n := _cab("plinko", "green")
	var set_ := Node3D.new()
	n.add_child(set_)
	K.box(set_, Vector3(W - 0.18, WIN, 0.03), K.flat(Color(0.05, 0.10, 0.09)), Vector3(0, MID, 0.0))
	var pin := K.flat(Color(0.95, 0.92, 0.82), 0.6, 0.35)
	for r in D.ROWS:
		for i in r + 1:
			K.cyl(set_, 0.017, 0.13, pin, Vector3((i - r / 2.0) * PITCH, 1.9 - r * DROP, 0.07), Vector3(90, 0, 0), -1, 8)
	var half := D.ROWS / 2.0
	for i in D.ROWS + 2:
		K.box(set_, Vector3(0.012, 0.22, 0.14), pin, Vector3((i - half - 0.5) * PITCH, 0.72, 0.07))
	for x in [-1, 1]: # 구슬이 밖으로 새지 않게 막는 비스듬한 벽
		K.box(set_, Vector3(0.03, 1.3, 0.13), K.tex("green", 1.5, 0.4), Vector3(x * 0.41, 1.41, 0.07), Vector3(0, 0, x * 30.8))
	K.bake(set_)
	for i in D.ROWS + 1:
		bins.append(K.box(n, Vector3(PITCH - 0.012, 0.14, 0.05), K.glow(Color.WHITE, 0.3), Vector3((i - half) * PITCH, 0.67, 0.08)))
		tags.append(K.label(n, "", 0.08, Color(0.04, 0.03, 0.03), Vector3((i - half) * PITCH, 0.67, 0.112)))
	for i in 6:
		var b := K.ball(n, 0.048, K.glow(Color(1.0, 0.95, 0.7), 1.8), Vector3.ZERO)
		b.visible = false
		balls.append(b)
	_glass(n)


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


func _slot() -> void:
	var n := _cab("slot", "red")
	K.box(n, Vector3(W - 0.18, WIN, 0.04), K.tex("dark", 1.4, 0.5), Vector3(0, MID, 0.18))
	K.box(n, Vector3(1.4, 1.16, 0.03), K.flat(Color(0.95, 0.65, 0.2), 0.8, 0.35), Vector3(0, MID, 0.205))
	for i in 3:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/reel.gdshader")
		m.set_shader_parameter("strip", load("res://art/strip.png"))
		m.set_shader_parameter("span", 1.25)
		reels.append(m)
		K.plane(n, Vector2(0.43, 1.08), m, Vector3((i - 1) * 0.45, MID, 0.225))
	K.box(n, Vector3(1.4, 0.012, 0.01), K.glow(Color(1, 0.2, 0.15), 1.8), Vector3(0, MID, 0.238)) # 당첨 줄 하나
	for x in [-1, 1]:
		K.box(n, Vector3(0.05, 0.05, 0.02), K.glow(Color(1, 0.2, 0.15), 1.8), Vector3(x * 0.7, MID, 0.23), Vector3(0, 0, 45))
	for q in [["pays_top", 1.985], ["pays_low", 0.695]]: # 배당 그림판
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://art/%s.png" % q[0])
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		pays.append(m)
		K.plane(n, Vector2(1.38, 0.172), m, Vector3(0, q[1], 0.235))
	# 전광판 옆 경광등: 크게 터지면 깜박인다
	K.box(n, Vector3(0.13, 0.03, 0.08), K.tex("dark", 2.0, 0.5), Vector3(-0.72, 2.12, 0.42))
	for i in 2:
		candle.append(K.glow([Color(1.0, 0.25, 0.1), Color(1.0, 0.95, 0.8)][i], 0.15))
		K.cyl(n, 0.05, 0.08, candle[i], Vector3(-0.72, 2.175 + i * 0.083, 0.42), Vector3.ZERO, -1, 12)
	lever = Node3D.new()
	lever.position = Vector3(-W / 2 - 0.03, 1.1, 0.25)
	n.add_child(lever)
	K.cyl(lever, 0.02, 0.5, K.flat(Color(0.8, 0.8, 0.8), 0.9, 0.3), Vector3(0, 0.25, 0))
	K.ball(lever, 0.065, K.tex("red", 3, 0.3, 0.3), Vector3(0, 0.52, 0))
	_glass(n)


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
	info.gacha = K.label(wall, "", 0.085, Color(0.3, 0.06, 0.12), Vector3(-1.62, 1.45, -0.155))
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
	K.label(top, "뽑기", 0.075, Color(0.55, 0.08, 0.15), Vector3(0.03, 0.9, 0.152))
	for i in 3: # 우리 게임 장신구 그림
		var pic := Sprite3D.new()
		pic.texture = load("res://art/icons.png")
		pic.region_enabled = true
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
	n.scale = Vector3(1.25, 1.02, 1.1)
	add_child(n)
	node.seller = n
	var p := K.tex("green", 1.2, 0.35, 0.7)
	K.box(n, Vector3(0.6, 0.6, 0.46), p, Vector3(0, 0.3, 0))
	# 돈이 쏟아져 나오는 입
	K.box(n, Vector3(0.36, 0.2, 0.03), K.tex("rust", 2.0, 0.5), Vector3(0, 0.27, 0.225))
	K.box(n, Vector3(0.3, 0.14, 0.03), K.flat(Color(0.01, 0.01, 0.01)), Vector3(0, 0.27, 0.23))
	K.box(n, Vector3(0.34, 0.02, 0.12), K.flat(Color(0.6, 0.6, 0.62), 0.7, 0.35), Vector3(0, 0.185, 0.28), Vector3(18, 0, 0))
	var f := Node3D.new() # 앉은 사람 쪽으로 누운 앞판
	f.position = Vector3(0, 0.67, 0.06)
	f.rotation_degrees.x = -42
	n.add_child(f)
	K.box(f, Vector3(0.6, 0.52, 0.14), p, Vector3(0, 0, -0.05))
	K.box(f, Vector3(0.54, 0.13, 0.02), K.flat(Color(0.02, 0.05, 0.03)), Vector3(0, 0.17, 0.025))
	info.seller = K.label(f, "복권 판매", 0.085, Color(0.45, 1.0, 0.6), Vector3(0, 0.17, 0.038), Vector3.ZERO, 1.6)
	var kinds := [["cash", Color(1.0, 0.5, 0.3), "행운"], ["stock", Color(0.35, 0.7, 1.0), "주식"], ["mach", Color(0.75, 0.5, 1.0), "기계"]]
	for i in 3:
		var x := (i - 1) * 0.18
		buys[kinds[i][0]] = K.box(f, Vector3(0.16, 0.13, 0.03), K.glow(kinds[i][1], 0.55), Vector3(x, 0.02, 0.03)).material_override
		K.label(f, kinds[i][2], 0.075, Color(0.05, 0.03, 0.03), Vector3(x, 0.02, 0.048))
		K.spot(f, "buy_" + kinds[i][0], Vector3(0.17, 0.14, 0.3), Vector3(x, 0.02, 0.15))
	K.box(f, Vector3(0.46, 0.09, 0.03), K.tex("dark", 2.0, 0.5), Vector3(0, -0.14, 0.02))
	K.box(f, Vector3(0.4, 0.025, 0.02), K.glow(Color(0.3, 1.0, 0.5), 1.6), Vector3(0, -0.125, 0.035))
	inlet.position = Vector3(0, -0.125, 0.05)
	f.add_child(inlet)
	K.label(f, "긁은 복권 넣는 곳", 0.045, Color(0.8, 1.0, 0.85), Vector3(0, -0.165, 0.038))
	var o := OmniLight3D.new()
	o.position = Vector3(0, 1.1, 0.3)
	o.light_color = Color(0.4, 1.0, 0.6)
	o.light_energy = 0.25
	o.omni_range = 0.9
	n.add_child(o)
	K.spot(n, "seller", Vector3(0.62, 0.84, 0.5), Vector3(0, 0.42, 0))


## 돈이 튀어나오는 자리와 방향 (방 가운데 쪽으로)
func mouth(m: String) -> Array:
	var q := -signf(SEAT[m].x)
	return [node[m].to_global(Vector3(q * 0.3, 0.34, 0.42)), (node[m].global_basis.z + Vector3(q * 0.25, 0, 0)).normalized()]


## 판매기에서 돈이 나오는 자리와 방향
func chute() -> Array:
	return [node.seller.to_global(Vector3(0, 0.27, 0.3)), Vector3(0.25, 0, 0.5)] # 테이블에 가리지 않는 앞쪽으로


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
	return ""


func _busy(m: String) -> bool:
	match m:
		"push": return not game.drops.is_empty() or game.push_wait > 0
		"plinko": return not game.balls.is_empty()
		"wheel": return not game.wheel.is_empty()
	return not game.spin.is_empty()


func play_lever() -> void:
	pull = 1.0


func _process(dt: float) -> void:
	t += dt
	var s: Dictionary = game.s
	for m in D.PLAY:
		var open: bool = s.on.has(m)
		lock[m][0].visible = not open
		if not open:
			lock[m][1].text = D.won(D.M[m].c)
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
		var g: float = clampf(s.gauge[m] / D.GAUGE[m], 0.004, 1.0)
		gauge[m].scale.y = g
		gauge[m].position.y = MID + (WIN - 0.08) * 0.5 * (g - 1.0)
		info[m].text = "" if not open else "상금 x%.2f" % game.bonus(m)
	for tb in tubes:
		tb.visible = s.lv.feed > 0
	var once: String = D.won(game.gacha_cost())
	info.gacha.text = "한 번 " + once if s.on.has("gacha") else "여는 값\n" + D.won(D.M.gacha.c)
	for l in info.lcd:
		l.text = once if s.on.has("gacha") else "잠김"
	buys.mach.emission_energy_multiplier = 0.55 if s.lv.kind > 0 else 0.06
	buys.stock.emission_energy_multiplier = 0.55 if s.lv.kind > 1 else 0.06
	jolt = maxf(0.0, jolt - dt * 2.5)
	node.seller.rotation.z = sin(t * 60.0) * 0.012 * jolt
	sold_t -= dt
	info.seller.text = sold_text if sold_t > 0 else "한 장 " + D.won(game.price())
	face.emission_energy_multiplier = lerpf(0.1, 0.45, run.wheel)
	for m in reels:
		m.set_shader_parameter("power", lerpf(0.3, 1.1, run.slot))
	for m in pays:
		m.emission_energy_multiplier = lerpf(0.12, 0.5, run.slot)
	for i in candle.size(): # 위아래가 번갈아 깜박인다
		candle[i].emission_energy_multiplier = 0.15 + flood.slot * 3.0 * (0.5 + 0.5 * sin(t * 9.0 + i * PI))
	deck.visible = s.on.has("push") # 셔터 밖으로 비치지 않게
	_draw_push(s)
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


func _draw_push(s: Dictionary) -> void:
	if not s.on.has("push"):
		coins.visible_instance_count = 0
		golds.visible_instance_count = 0
		return
	var e: float = game.push_edge()
	shelf.position.z = on_deck(0, e, 0).z
	var aim := spout_x
	for d in game.drops: # 떨어뜨리는 동안에는 그 동전 위에 머문다
		if d.t < 0.25 and not d.extra:
			aim = (d.x - 80.0) * DECK.x
	spout.position.x = lerpf(spout.position.x, aim, 0.35)
	var n := [0, 0]
	var put := func(x: float, z: float, y: float, gold: bool) -> void:
		var tr := Transform3D(Basis(Vector3.RIGHT, 0.12 * sin(x * 7.0)), on_deck(x, z, y + (0.02 if gold else 0.0)))
		if gold and n[1] < 30:
			golds.set_instance_transform(n[1], tr)
			n[1] += 1
		elif n[0] < 240:
			coins.set_instance_transform(n[0], tr)
			n[0] += 1
	for i in s.pc.size():
		var c: Array = s.pc[i]
		put.call(c[0], c[1], 0.011 + (i % 3) * 0.01, c[3])
	for i in s.pu.size():
		var c: Array = s.pu[i]
		put.call(c[0], c[1], STEP + 0.011 + (i % 3) * 0.01, c[3])
	var top := deck.transform.affine_inverse() * Vector3(0, 1.9, 0.05)
	for d in game.drops:
		if d.t > 0:
			var u: float = pow(d.t / 0.4, 2)
			var to := on_deck(d.x, D.PUSH_BACK + 9.0, STEP + 0.02)
			var tr := Transform3D(Basis(Vector3.RIGHT, d.t * 14.0), Vector3(to.x, lerpf(top.y, to.y, u), lerpf(top.z, to.z, u)))
			if n[0] < 240:
				coins.set_instance_transform(n[0], tr)
				n[0] += 1
	coins.visible_instance_count = n[0]
	golds.visible_instance_count = n[1]


func _draw_plinko() -> void:
	if shown_risk != game.s.risk: # 위험도를 바꾸면 칸의 배수도 바뀐다
		shown_risk = game.s.risk
		for i in bins.size():
			var v: float = D.RISK[shown_risk].b[i]
			tags[i].text = str(v).trim_suffix(".0")
			tags[i].pixel_size = (0.085 if v == int(v) else 0.066) / 60.0
			var c := Color(1.0, 0.3, 0.2) if v >= 5 else Color(1.0, 0.7, 0.2) if v >= 2 else Color(0.35, 0.9, 0.5) if v >= 1 else Color(0.3, 0.5, 0.75)
			bins[i].material_override.emission = c
			bins[i].material_override.albedo_color = c * 0.35
	for i in balls.size():
		var b := balls[i]
		b.visible = i < game.balls.size()
		if not b.visible:
			continue
		var q: Dictionary = game.balls[i]
		var f: float = q.t / D.HOP
		var r := int(f)
		var u := f - r
		var x := 0.0
		for j in mini(r, D.ROWS):
			x += q.path[j] - 0.5
		var nx: float = x + (q.path[r] - 0.5 if r < D.ROWS else 0.0)
		b.position = Vector3(lerpf(x, nx, u) * PITCH, 1.965 - r * DROP - DROP * u * u + 0.04 * sin(u * PI), 0.07)
	for i in bins.size():
		var m: StandardMaterial3D = bins[i].material_override
		m.emission_energy_multiplier = lerpf(0.2, 0.7, run.plinko) + (3.5 * maxf(0.0, game.lit.t) if game.lit.k == i else 0.0)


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
	var at: Array = game.reel if game.spin.is_empty() else game.spin.at
	var n := float(D.STRIP.size())
	for i in 3:
		if not game.spin.is_empty() and game.spin.stop <= i:
			reel_pos[i] = fposmod(reel_pos[i] - dt * 24.0, n)
			reels[i].set_shader_parameter("blur", 1.6)
		else: # 멈출 때 살짝 지나쳤다가 제자리로
			var d := fposmod(at[i] - reel_pos[i] + n / 2, n) - n / 2
			if reels[i].get_shader_parameter("blur"):
				reel_pos[i] = fposmod(at[i] + 0.9, n)
				d = -0.9
				reels[i].set_shader_parameter("blur", 0.0)
			reel_pos[i] = fposmod(reel_pos[i] + d * minf(1.0, dt * 14.0), n)
		reels[i].set_shader_parameter("pos", reel_pos[i])
