extends Node3D
## 기계의 생김새와 움직임. 규칙은 game.gd가 정하고, 여기서는 보이는 것만 맞춘다.

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const W := 1.34
const SEAT := {push = Vector3(-2.72, 0, -3.35), plinko = Vector3(-1.32, 0, -3.35), wheel = Vector3(1.32, 0, -3.35), slot = Vector3(2.72, 0, -3.35)}
const COLOR := {push = Color(0.12, 0.5, 1.0), plinko = Color(0.15, 0.9, 0.3), wheel = Color(1.0, 0.55, 0.08), slot = Color(1.0, 0.16, 0.12), gacha = Color(1.0, 0.72, 0.25), seller = Color(0.4, 1.0, 0.6)}
const SIDE := {gacha = Vector3(-2.45, 0, 1.28), seller = Vector3(1.6, 0, -1.02)}

var game: RefCounted
var node := {}
var gauge := {}
var signs := {}
var lights := {}
var info := {}
var lock := {}
var coins: MultiMesh
var golds: MultiMesh
var shelf: MeshInstance3D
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


## 네 기계의 공통 몸통: 가운데가 뚫린 상자, 간판, 투입구, 게이지
func _cab(m: String, paint: String, title: String) -> Node3D:
	var n := Node3D.new()
	n.position = SEAT[m]
	n.rotation_degrees.y = -SEAT[m].x * 4.0
	add_child(n)
	node[m] = n
	var p := K.tex(paint, 0.8, 0.35, 0.75)
	var dk := K.tex("dark", 1.0, 0.4, 0.8)
	K.box(n, Vector3(W, 0.82, 0.7), p, Vector3(0, 0.41, 0))
	K.box(n, Vector3(0.09, 1.0, 0.7), p, Vector3(-W / 2 + 0.045, 1.32, 0))
	K.box(n, Vector3(0.09, 1.0, 0.7), p, Vector3(W / 2 - 0.045, 1.32, 0))
	K.box(n, Vector3(W, 1.0, 0.05), dk, Vector3(0, 1.32, -0.32))
	K.box(n, Vector3(W, 0.36, 0.76), p, Vector3(0, 2.0, 0.03))
	K.box(n, Vector3(W + 0.04, 0.05, 0.76), dk, Vector3(0, 0.83, 0.03))
	K.box(n, Vector3(W + 0.02, 0.09, 0.72), dk, Vector3(0, 0.045, 0.0))
	var sm := K.glow(COLOR[m], 1.4) # 불 들어오는 간판
	K.box(n, Vector3(W - 0.14, 0.27, 0.03), sm, Vector3(0, 2.0, 0.415))
	K.label(n, title, 0.2, Color(0.05, 0.02, 0.02), Vector3(0, 1.995, 0.435))
	signs[m] = sm
	# 돈 나오는 곳과 넣는 곳
	K.box(n, Vector3(0.62, 0.2, 0.05), K.flat(Color(0.02, 0.02, 0.02)), Vector3(-0.22, 0.32, 0.34))
	K.box(n, Vector3(0.68, 0.04, 0.12), dk, Vector3(-0.22, 0.21, 0.38))
	K.box(n, Vector3(0.2, 0.3, 0.05), dk, Vector3(0.42, 0.44, 0.355))
	K.box(n, Vector3(0.03, 0.15, 0.02), K.glow(COLOR[m], 2.5), Vector3(0.42, 0.46, 0.385))
	info[m] = K.label(n, "", 0.14, Color(1, 0.86, 0.55), Vector3(-0.22, 0.6, 0.358), Vector3.ZERO, 1.1)
	# 꽝 게이지
	K.box(n, Vector3(0.06, 0.96, 0.03), K.flat(Color(0.03, 0.03, 0.03)), Vector3(W / 2 - 0.045, 1.32, 0.355))
	gauge[m] = K.box(n, Vector3(0.035, 0.92, 0.02), K.glow(Color(1.0, 0.45, 0.15), 2.6), Vector3(W / 2 - 0.045, 1.32, 0.375))
	var o := OmniLight3D.new()
	o.position = Vector3(0, 1.45, 0.62)
	o.light_color = COLOR[m]
	o.omni_range = 1.7
	o.light_energy = 0.6
	o.light_volumetric_fog_energy = 0.35
	o.light_specular = 0.1
	n.add_child(o)
	lights[m] = o
	flash[m] = 0.0
	# 잠겨 있을 때 덮는 셔터
	var sh := Node3D.new()
	n.add_child(sh)
	for i in 9:
		K.box(sh, Vector3(W - 0.18, 0.1, 0.03), K.tex("gray", 1.2, 0.5, 0.8, Color(0.7, 0.72, 0.7)), Vector3(0, 0.9 + i * 0.105, 0.33), Vector3(-9, 0, 0))
	K.box(sh, Vector3(0.62, 0.3, 0.03), K.tex("amber", 1.0, 0.3), Vector3(0, 1.34, 0.37), Vector3(0, 0, -3))
	var lk := K.label(sh, "", 0.1, Color(0.09, 0.05, 0.03), Vector3(0, 1.34, 0.39), Vector3(0, 0, -3))
	lock[m] = [sh, lk]
	# 투입기 관 (사면 나타난다)
	var tb := Node3D.new()
	n.add_child(tb)
	K.cyl(tb, 0.045, 0.7, K.tex("rust", 2.0, 0.8, 0.5, Color(1.3, 1.1, 0.9)), Vector3(0.42, 2.45, 0.1))
	K.box(tb, Vector3(0.18, 0.1, 0.18), K.tex("amber", 2.0, 0.6), Vector3(0.42, 2.2, 0.1))
	tb.visible = false
	tubes.append(tb)
	K.spot(n, m, Vector3(W, 2.2, 0.74), Vector3(0, 1.1, 0.02))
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


func _push() -> void:
	var n := _cab("push", "blue", "동전 밀기")
	var deck := Node3D.new() # 안이 보이게 앞으로 기울인 판
	deck.position = Vector3(0, 1.12, 0.0)
	deck.rotation_degrees.x = 24
	n.add_child(deck)
	K.box(deck, Vector3(W - 0.2, 0.04, 0.62), K.tex("gray", 1.5, 0.7, 0.45), Vector3(0, -0.02, 0.0))
	shelf = K.box(deck, Vector3(W - 0.2, 0.07, 0.4), K.tex("red", 1.2, 0.6, 0.45), Vector3(0, 0.035, -0.2))
	for x in [-1, 1]: # 옆 구멍: 여기로 떨어진 동전은 기계 몫
		K.box(deck, Vector3(D.GUTTER / 160.0 * 1.12, 0.05, 0.05), K.flat(Color(0.01, 0.01, 0.01)), Vector3(x * (0.56 - D.GUTTER / 320.0 * 1.12), 0.0, 0.3))
	K.box(deck, Vector3(1.12 - D.GUTTER / 80.0 * 1.12, 0.03, 0.03), K.glow(Color(1.0, 0.8, 0.3), 2.0), Vector3(0, -0.005, 0.325))
	coins = _multi(deck, 0.032, 0.013, Color(1.0, 0.66, 0.16), 160)
	golds = _multi(deck, 0.045, 0.024, Color(1.0, 0.95, 0.75), 30)
	K.box(n, Vector3(W - 0.2, 0.03, 0.05), K.glow(Color(0.6, 0.85, 1.0), 2.4), Vector3(0, 1.78, 0.2))
	K.plane(n, Vector2(W - 0.18, 0.96), K.glass(), Vector3(0, 1.32, 0.345))


func _plinko() -> void:
	var n := _cab("plinko", "green", "구슬 배수")
	K.box(n, Vector3(W - 0.18, 0.98, 0.03), K.flat(Color(0.05, 0.10, 0.09)), Vector3(0, 1.32, 0.0))
	var pin := K.flat(Color(0.9, 0.88, 0.8), 0.8, 0.3)
	for r in D.ROWS:
		for i in r + 1:
			K.cyl(n, 0.012, 0.1, pin, Vector3((i - r / 2.0) * 0.122, 1.74 - r * 0.082, 0.05), Vector3(90, 0, 0), -1, 6)
	for i in D.BINS.size():
		var m: float = D.BINS[i]
		var c := Color(1.0, 0.3, 0.2) if m >= 13 else Color(1.0, 0.7, 0.2) if m >= 3 else Color(0.35, 0.9, 0.5) if m >= 1 else Color(0.3, 0.5, 0.75)
		bins.append(K.box(n, Vector3(0.112, 0.1, 0.04), K.glow(c, 0.7), Vector3((i - 4) * 0.122, 0.93, 0.06)))
		K.box(n, Vector3(0.008, 0.16, 0.1), pin, Vector3((i - 4.5) * 0.122, 0.96, 0.05))
		K.label(n, str(m).trim_suffix(".0"), 0.07, Color(0.04, 0.03, 0.03), Vector3((i - 4) * 0.122, 0.93, 0.086))
	K.box(n, Vector3(0.008, 0.16, 0.1), pin, Vector3(4.5 * 0.122, 0.96, 0.05))
	for i in 6:
		var b := K.ball(n, 0.03, K.glow(Color(1.0, 0.95, 0.7), 1.6), Vector3.ZERO)
		b.visible = false
		balls.append(b)
	K.plane(n, Vector2(W - 0.18, 0.96), K.glass(), Vector3(0, 1.32, 0.345))


func _wheel() -> void:
	var n := _cab("wheel", "amber", "룰렛")
	var tilt := Node3D.new()
	tilt.position = Vector3(0, 1.33, 0.04)
	tilt.rotation_degrees.x = -12
	n.add_child(tilt)
	K.cyl(tilt, 0.5, 0.08, K.tex("wood", 1.5, 0.0, 0.5), Vector3(0, 0, -0.03), Vector3(90, 0, 0), -1, 28)
	disc = Node3D.new()
	tilt.add_child(disc)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://art/wheel.png")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = 0.35
	m.emission_enabled = true
	m.emission_texture = m.albedo_texture
	m.emission_energy_multiplier = 0.35
	K.plane(disc, Vector2(0.94, 0.94), m, Vector3(0, 0, 0.02))
	K.cyl(disc, 0.05, 0.08, K.flat(Color(1.0, 0.75, 0.3), 0.8, 0.3), Vector3(0, 0, 0.05), Vector3(90, 0, 0), 0.03)
	pip = K.ball(tilt, 0.028, K.glow(Color(1, 1, 1), 1.6), Vector3(0, 0.3, 0.05))
	K.plane(n, Vector2(W - 0.18, 0.96), K.glass(), Vector3(0, 1.32, 0.345))


func _slot() -> void:
	var n := _cab("slot", "red", "슬롯머신")
	K.box(n, Vector3(W - 0.18, 0.98, 0.04), K.tex("dark", 1.4, 0.5), Vector3(0, 1.32, 0.18))
	K.box(n, Vector3(1.06, 0.56, 0.03), K.flat(Color(0.95, 0.65, 0.2), 0.8, 0.35), Vector3(0, 1.36, 0.205))
	for i in 3:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/reel.gdshader")
		m.set_shader_parameter("strip", load("res://art/strip.png"))
		reels.append(m)
		K.plane(n, Vector2(0.31, 0.49), m, Vector3((i - 1) * 0.335, 1.36, 0.225))
	K.box(n, Vector3(1.04, 0.012, 0.01), K.glow(Color(1, 0.25, 0.2), 1.6), Vector3(0, 1.36, 0.232))
	lever = Node3D.new()
	lever.position = Vector3(W / 2 + 0.03, 1.1, 0.1)
	n.add_child(lever)
	K.cyl(lever, 0.018, 0.5, K.flat(Color(0.8, 0.8, 0.8), 0.9, 0.3), Vector3(0, 0.25, 0))
	K.ball(lever, 0.055, K.tex("red", 3, 0.3, 0.3), Vector3(0, 0.52, 0))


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
	n.rotation_degrees.y = -26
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


## 돈이 튀어나오는 자리
func mouth(m: String) -> Vector3:
	return node[m].to_global(Vector3(-0.22, 0.42, 0.42))


## 판매기에서 돈이 나오는 자리와 방향
func chute() -> Array:
	return [node.seller.to_global(Vector3(0, 0.27, 0.3)), Vector3(0.75, 0, 0.62)] # 테이블에 가리지 않는 오른쪽 앞으로


func hit(m: String, k := 1.0) -> void:
	if flash.has(m):
		flash[m] = maxf(flash[m], k)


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
		var pulse: float = 0.5 + 0.5 * sin(t * 26.0)
		lights[m].light_energy = (0.5 if open else 0.1) + flash[m] * (0.5 + 1.0 * pulse)
		signs[m].emission_energy_multiplier = (0.75 if open else 0.1) + flash[m] * 1.4 * pulse
		var g: float = clampf(s.gauge[m] / D.GAUGE[m], 0.004, 1.0)
		gauge[m].scale.y = g
		gauge[m].position.y = 0.86 + 0.46 * g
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
	info.seller.text = "한 장 " + D.won(game.price())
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
	shelf.position.z = (e - 105.0) / 35.0 * 0.6 + 0.3 - 0.2
	var n := [0, 0]
	var put := func(x: float, z: float, y: float, gold: bool) -> void:
		var tr := Transform3D(Basis(Vector3.RIGHT, 0.12 * sin(x * 7.0)), Vector3((x - 80.0) / 160.0 * 1.12, y, (z - 105.0) / 35.0 * 0.6 + 0.3))
		if gold and n[1] < 30:
			golds.set_instance_transform(n[1], tr)
			n[1] += 1
		elif n[0] < 160:
			coins.set_instance_transform(n[0], tr)
			n[0] += 1
	for i in s.pc.size():
		var c: Array = s.pc[i]
		put.call(c[0], c[1], 0.008 + (i % 3) * 0.007, c[3])
	for d in game.drops:
		if d.t > 0:
			put.call(d.x, e - 6.0, 0.08 + 0.5 * (1.0 - pow(d.t / 0.4, 2)), d.g)
	coins.visible_instance_count = n[0]
	golds.visible_instance_count = n[1]


func _draw_plinko() -> void:
	for i in balls.size():
		var b := balls[i]
		b.visible = i < game.balls.size()
		if not b.visible:
			continue
		var q: Dictionary = game.balls[i]
		var f: float = q.t / 0.2
		var r := int(f)
		var u := f - r
		var x := 0.0
		for j in mini(r, D.ROWS):
			x += q.path[j] - 0.5
		var nx: float = x + (q.path[r] - 0.5 if r < D.ROWS else 0.0)
		b.position = Vector3(lerpf(x, nx, u) * 0.122, 1.80 - r * 0.082 - 0.082 * u * u + 0.03 * sin(u * PI), 0.06)
	for i in bins.size():
		var m: StandardMaterial3D = bins[i].material_override
		m.emission_energy_multiplier = 0.7 + (3.5 * maxf(0.0, game.lit.t) if game.lit.k == i else 0.0)


func _draw_wheel() -> void:
	disc.rotation.z = -game.wheel_a
	var a: float = PI / 2 - game.ball_a
	var r := 0.3
	if not game.wheel.is_empty():
		r = 0.3 + 0.14 * pow(maxf(0.0, 1.0 - game.wheel.t / 3.0), 0.6)
	pip.position = Vector3(cos(a) * r, sin(a) * r, 0.05)
	pip.visible = game.last_num >= 0 or not game.wheel.is_empty()


const STRIP := {D.JP: 0, D.B1: 2, D.R7: 4, D.B2: 6, D.CH: 8, D.B3: 10}


func _draw_slot(dt: float) -> void:
	pull = maxf(0.0, pull - dt * 1.8)
	lever.rotation.x = sin(pull * PI) * 1.1
	var k: Array = game.reel if game.spin.is_empty() else game.spin.k
	for i in 3:
		var aim: float = STRIP[k[i]] if k[i] != D.BL else i * 4 + 1
		if not game.spin.is_empty() and game.spin.stop <= i:
			reel_pos[i] = fposmod(reel_pos[i] - dt * 22.0, 12.0)
			reels[i].set_shader_parameter("blur", 1.6)
		else:
			var d := fposmod(aim - reel_pos[i] + 6.0, 12.0) - 6.0
			reel_pos[i] = fposmod(reel_pos[i] + d * minf(1.0, dt * 16.0), 12.0)
			reels[i].set_shader_parameter("blur", 0.0)
		reels[i].set_shader_parameter("pos", reel_pos[i])
