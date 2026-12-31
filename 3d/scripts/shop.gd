extends Node3D
## 오른쪽 면의 상점: 점원 없는 가게 카운터. 물건을 누르면 돈이 유리의 구멍으로 들어가고 물건이 나온다.

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const Deco := preload("res://scripts/deco.gd")
const Money := preload("res://scripts/money.gd")
const Helpers := preload("res://scripts/helpers.gd")
## 파는 물건. 칸과 칸막이, 이름표의 너비는 이 목록의 길이에서 계산하므로 물건을 더하면 칸도 함께 늘어난다
## FRONT는 계산대 아래 진열장(왼쪽부터 한 칸씩), REAR는 유리 너머 선반(왼쪽 선반 두 단을 채우고 마지막 둘은 오른쪽 선반)
const FRONT: Array[String] = ["band", "brush", "size", "rat", "broom", "sorter"]
const REAR: Array[String] = ["scratch", "crane", "feed", "reel", "bot", "pins"]

const SIZE := 1.02
const WIDE := 3.9 ## 진열장 너비
const SHELF: Array[Vector2] = [Vector2(-1.275, 1.4), Vector2(0.92, 0.72)] ## 뒤쪽 선반장의 가운데와 너비
const ROW: Array[float] = [1.68, 1.14] ## 선반의 높이
const HOLE := Vector3(0, 0.99, -0.3) ## 돈 구멍

var game: RefCounted
var tags := {}
var boxes := {}
var gone := {} ## 다 팔린 자리의 "품절" 종이
var tubes: Array[StandardMaterial3D] = []
var inner := OmniLight3D.new()
var goods := {}
var fits := {} ## 물건마다 칸에 들어가는 가장 큰 크기
var lamp := SpotLight3D.new()
var t := 0.0
var shown_brush := -1
const TOP: Array[String] = [] ## 유리 앞 상판: 빵, 생수, 장신구 매입


func _ready() -> void:
	position = Vector3(2.5, 0, 1.28)
	rotation_degrees.y = -90
	var set_ := Node3D.new()
	add_child(set_)
	var white := K.tex("gray", 0.7, 0.05, 0.6, Color(1.6, 1.5, 1.3))
	var rust := K.tex("rust", 1.4, 0.5, 0.75)
	var steel := K.tex("gray", 1.2, 0.7, 0.4, Color(1.1, 1.12, 1.12))
	var dark := K.tex("dark", 1.0, 0.2)
	var tile := K.tex("gray", 0.5, 0.0, 0.7, Color(0.8, 0.72, 0.56))
	# 계산대: 긴 흰 상판 아래에 불 켜진 유리 진열장
	K.box(set_, Vector3(4.0, 0.07, 0.72), white, Vector3(0, 0.885, -0.24))
	K.box(set_, Vector3(4.02, 0.03, 0.02), steel, Vector3(0, 0.885, 0.125))
	K.box(set_, Vector3(3.9, 0.3, 0.6), white, Vector3(0, 0.15, -0.25))
	K.box(set_, Vector3(3.9, 0.1, 0.61), dark, Vector3(0, 0.05, -0.24))
	K.box(set_, Vector3(3.9, 0.56, 0.03), K.tex("gray", 0.6, 0.0, 0.8, Color(0.85, 0.75, 0.6)), Vector3(0, 0.58, -0.5))
	for i in FRONT.size() + 1: # 물건마다 한 칸
		K.box(set_, Vector3(0.035, 0.56, 0.6), steel, Vector3(-WIDE / 2 + i * front_cell(), 0.58, -0.22))
	K.box(set_, Vector3(3.9, 0.03, 0.03), steel, Vector3(0, 0.31, 0.06))
	# 뒤쪽: 선반장 둘, 음료 냉장고, 가운데는 안쪽으로 난 어두운 문
	K.box(set_, Vector3(3.95, 2.3, 0.02), tile, Vector3(0, 1.15, -1.235))
	for q in SHELF:
		K.box(set_, Vector3(q[1], 1.5, 0.02), K.tex("wood", 1.0, 0.0, 0.9, Color(0.6, 0.62, 0.55)), Vector3(q[0], 1.55, -1.22))
		for y in [1.125, 1.665, 2.06]:
			K.box(set_, Vector3(q[1], 0.03, 0.34 if y < 2 else 0.22), white, Vector3(q[0], y, -1.06 if y < 2 else -1.12))
		for x in [-1, 1]:
			K.box(set_, Vector3(0.03, 2.3, 0.34), white, Vector3(q[0] + x * q[1] / 2, 1.15, -1.06))
	for i in range(1, rear_cols()): # 왼쪽 선반의 칸막이
		K.box(set_, Vector3(0.02, 0.92, 0.3), white, Vector3(SHELF[0].x - SHELF[0].y / 2 + i * SHELF[0].y / rear_cols(), 1.6, -1.07))
	K.box(set_, Vector3(0.94, 2.14, 0.012), K.flat(Color(0.004, 0.006, 0.007), 0.0, 1.0), Vector3(0, 1.07, -1.222))
	for x in [-0.5, 0.5]:
		K.box(set_, Vector3(0.07, 2.2, 0.08), steel, Vector3(x, 1.1, -1.2))
	K.box(set_, Vector3(1.07, 0.07, 0.08), steel, Vector3(0, 2.17, -1.2))
	for i in 7: # 문에 늘어뜨린 비닐 발. 몇 가닥은 젖혀 있다
		var bent: float = [0, 2, -3, 9, 14, 0, -2][i]
		K.box(set_, Vector3(0.13, 2.0, 0.006), K.flat(Color(0.018, 0.034, 0.032) * (0.8 + 0.25 * (i % 3)), 0.0, 0.7), Vector3((i - 3) * 0.135 + bent * 0.012, 1.13, -1.19 + (i % 2) * 0.012), Vector3(0, 0, bent * 0.7))
	_stock(set_)
	# 유리 칸막이와 기둥, 돈 구멍
	for x in [-1.97, -0.5, 0.5, 1.97]:
		K.box(set_, Vector3(0.045, 1.35, 0.045), steel, Vector3(x, 1.59, -0.3))
	K.box(set_, Vector3(4.0, 0.05, 0.06), steel, Vector3(0, 2.25, -0.3))
	for x in [-1, 1]:
		K.box(set_, Vector3(1.45, 0.03, 0.03), steel, Vector3(x * 1.235, 0.935, -0.3))
	K.box(set_, Vector3(0.5, 0.012, 0.3), steel, Vector3(0, 0.928, -0.12)) # 물건 받침
	for x in [-1, 1]:
		K.box(set_, Vector3(0.015, 0.03, 0.3), steel, Vector3(x * 0.25, 0.94, -0.12))
		K.box(set_, Vector3(0.02, 0.15, 0.03), steel, Vector3(x * 0.2, 0.995, -0.3))
	K.box(set_, Vector3(0.42, 0.02, 0.03), steel, Vector3(0, 1.075, -0.3))
	K.box(set_, Vector3(4.05, 0.4, 0.08), rust, Vector3(0, 2.47, -0.36))
	K.bake(set_)
	var pane := K.glass(Color(0.5, 0.8, 0.75, 0.035))
	for q in [[Vector2(1.43, 1.3), Vector3(-1.235, 1.6, -0.3)], [Vector2(1.43, 1.3), Vector3(1.235, 1.6, -0.3)], [Vector2(0.96, 1.14), Vector3(0, 1.66, -0.3)], [Vector2(3.86, 0.52), Vector3(0, 0.58, 0.075)]]:
		K.plane(self, q[0], pane, q[1]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 종이: 유리에 테이프로 붙였다
	_paper("외상 사절", Vector2(0.44, 0.19), Vector3(-0.23, 2.1, -0.285), 3.0, Color(0.7, 0.08, 0.05))
	_paper("돈은 여기에", Vector2(0.42, 0.13), Vector3(0, 1.17, -0.28), -1.5, Color(0.1, 0.1, 0.1))
	_paper("현금만", Vector2(0.3, 0.16), Vector3(0.29, 2.09, -0.285), -5.0, Color(0.1, 0.2, 0.45))
	# 간판: 불 켜진 크림색 상자에 빨간 띠
	for q in [[Vector3(3.9, 0.32, 0.06), Color(0.86, 0.74, 0.5), 0.0, 0.42], [Vector3(3.9, 0.04, 0.062), Color(0.75, 0.1, 0.06), 0.14, 0.6], [Vector3(3.9, 0.04, 0.062), Color(0.75, 0.1, 0.06), -0.14, 0.6]]:
		K.box(self, q[0], K.glow(q[1], q[3]), Vector3(0, 2.47 + q[2], -0.32)).layers = 2 # 가까운 상점 등이 간판을 하얗게 태우지 않게
	K.label(self, "도깨비 상점", 0.24, Color(0.5, 0.04, 0.03), Vector3(0, 2.47, -0.28))
	K.label(self, "음료 과자", 0.13, Color(0.2, 0.13, 0.08), Vector3(-1.4, 2.47, -0.28))
	K.label(self, "복권 잡화", 0.13, Color(0.2, 0.13, 0.08), Vector3(1.4, 2.47, -0.28))
	for q in [[Vector3(-1.275, 2.2, -0.95), 1.2], [Vector3(1.25, 2.2, -0.95), 1.2], [Vector3(-0.98, 0.835, 0.02), 1.7], [Vector3(0.98, 0.835, 0.02), 1.7]]: # 형광등
		var m := K.glow(Color(1.0, 0.97, 0.85), 2.0)
		tubes.append(m)
		K.cyl(self, 0.014, q[1], m, q[0], Vector3(0, 0, 90), -1, 8)
	for i in FRONT.size():
		var x := -WIDE / 2 + (i + 0.5) * front_cell()
		_place(FRONT[i], Vector3(x, 0.31, -0.2), front_cell())
		goods[FRONT[i]].position += Vector3(x * 0.04, 0, 0.05) # 비스듬히 보이는 칸막이에 가리지 않게 바깥쪽 앞으로
		fits[FRONT[i]] *= 1.0 - absf(x) * 0.08 / front_cell()
	for i in REAR.size():
		var left := i < REAR.size() - 2
		var cell: float = SHELF[0].y / rear_cols() if left else SHELF[1].y
		var row := i / rear_cols() if left else i - REAR.size() + 2
		_place(REAR[i], Vector3(SHELF[0].x - SHELF[0].y / 2 + (i % rear_cols() + 0.5) * cell if left else SHELF[1].x, ROW[row], -1.03), cell)
	for i in TOP.size():
		_place(TOP[i], Vector3([0.62, 0.95, 1.4][i], 0.92, -0.1), 0.65)
	lamp.position = Vector3(0, 2.62, 1.5)
	lamp.rotation_degrees = Vector3(-42, 0, 0)
	lamp.light_color = Color(1.0, 0.93, 0.76)
	lamp.light_specular = 0.15
	lamp.light_energy = 3.2
	lamp.light_cull_mask = 1
	lamp.spot_range = 5.5
	lamp.spot_angle = 62
	lamp.shadow_enabled = true
	lamp.shadow_blur = 1.4
	lamp.light_volumetric_fog_energy = 0.3
	add_child(lamp)
	inner.position = Vector3(0, 1.95, -0.62) # 유리 안쪽
	inner.light_color = Color(1.0, 0.94, 0.78)
	inner.omni_range = 2.6
	inner.light_energy = 1.5
	inner.light_cull_mask = 1
	inner.light_specular = 0.1
	add_child(inner)
	for x in [-1.2, 1.2]: # 진열장 안
		var o := OmniLight3D.new()
		o.position = Vector3(x, 0.76, -0.02)
		o.light_color = Color(1.0, 0.9, 0.7)
		o.omni_range = 1.4
		o.light_energy = 0.55
		add_child(o)


func _paper(text: String, size: Vector2, at: Vector3, tilt: float, c: Color) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation_degrees.z = tilt
	add_child(n)
	K.box(n, Vector3(size.x, size.y, 0.003), K.flat(Color(0.8, 0.76, 0.64), 0.0, 0.95), Vector3.ZERO)
	K.box(n, Vector3(0.07, 0.025, 0.002), K.flat(Color(0.6, 0.52, 0.3), 0.0, 0.4), Vector3(0, size.y / 2, 0.003))
	K.label(n, text, minf(size.y * 0.62, size.x * 0.9 / text.length()), c, Vector3(0, -0.005, 0.004))
	return n


## 과자 봉지. k는 snacks.png의 칸 번호
func _bag(p: Node3D, k: int, at: Vector3, tilt := 0.0) -> void:
	if not boxes.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://art/snacks.png")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.uv1_scale = Vector3(1 / 8.0, 1, 1)
		m.uv1_offset = Vector3(k / 8.0, 0, 0)
		m.roughness = 0.4
		boxes[k] = m
	K.plane(p, Vector2(0.15, 0.2), boxes[k], at + Vector3(0, 0.1, 0.03), Vector3(-6, 0, tilt))


## 캔, 컵라면, 사탕 통
func _can(p: Node3D, k: int, at: Vector3) -> void:
	K.cyl(p, 0.036, 0.11, K.flat([Color(0.62, 0.1, 0.07), Color(0.12, 0.3, 0.5), Color(0.75, 0.5, 0.1), Color(0.15, 0.4, 0.22)][k % 4], 0.3, 0.35), at + Vector3(0, 0.058, 0), Vector3.ZERO, -1, 9)
	K.cyl(p, 0.0365, 0.035, K.flat(Color(0.8, 0.75, 0.62), 0.0, 0.7), at + Vector3(0, 0.055, 0), Vector3.ZERO, -1, 9)
	K.cyl(p, 0.032, 0.008, K.flat(Color(0.7, 0.72, 0.72), 0.7, 0.3), at + Vector3(0, 0.116, 0), Vector3.ZERO, -1, 9)


func _cup(p: Node3D, k: int, at: Vector3) -> void:
	K.cyl(p, 0.038, 0.1, K.flat(Color(0.82, 0.78, 0.68), 0.0, 0.8), at + Vector3(0, 0.05, 0), Vector3.ZERO, 0.054, 10)
	K.cyl(p, 0.044, 0.045, K.flat([Color(0.7, 0.12, 0.06), Color(0.8, 0.42, 0.08), Color(0.2, 0.42, 0.24)][k % 3], 0.0, 0.8), at + Vector3(0, 0.05, 0), Vector3.ZERO, 0.0515, 10)
	K.cyl(p, 0.056, 0.008, K.flat(Color(0.86, 0.7, 0.4), 0.2, 0.5), at + Vector3(0, 0.104, 0), Vector3.ZERO, -1, 10)


func _jar(p: Node3D, at: Vector3, colors: Array) -> void:
	K.cyl(p, 0.075, 0.015, K.flat(Color(0.5, 0.52, 0.5), 0.3, 0.3), at + Vector3(0, 0.008, 0), Vector3.ZERO, -1, 12)
	for i in 30:
		K.ball(p, 0.02, K.flat(colors[i % colors.size()], 0.0, 0.35), at + Vector3(cos(i * 2.4) * 0.045, 0.03 + i / 6 * 0.028, sin(i * 2.4) * 0.045), Vector3.ONE, 6)
	K.cyl(self, 0.074, 0.18, K.glass(Color(0.75, 0.9, 0.9, 0.12)), at + Vector3(0, 0.1, 0), Vector3.ZERO, -1, 14).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	K.cyl(p, 0.078, 0.03, K.flat(Color(0.65, 0.1, 0.07), 0.0, 0.4), at + Vector3(0, 0.205, 0), Vector3.ZERO, -1, 12)


## 가게 살림: 파는 물건이 아니라 분위기를 내는 것들
func _stock(p: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for q in [[-1.93, 11], [0.605, 6]]: # 선반마다 빽빽하게. 몇 군데는 비었다
		for row in 3:
			var y: float = [2.075, 1.68, 1.14][row]
			var kind := rng.randi() % 8
			var x: float = q[0]
			var end: float = q[0] + q[1] * 0.12
			var way := rng.randi() % 3
			while x < end - 0.1:
				if row: # 아래 두 단은 파는 물건 자리
					break
				var run := rng.randi_range(2, 4) # 같은 물건이 몇 개씩 나란히
				kind = (kind + rng.randi_range(1, 5)) % 8
				way = (way + 1) % 3
				var w: float = [0.155, 0.082, 0.118][way]
				for i in run:
					if x + w > end:
						break
					var at := Vector3(x + w / 2, y, -1.15 if row else -1.1)
					x += w
					if rng.randf() < 0.1:
						continue
					match way:
						0:
							_bag(p, kind, at, rng.randf_range(-5, 5))
						1:
							_can(p, kind, at)
							if row:
								_can(p, kind, at + Vector3(0, 0.12, 0))
						2:
							_cup(p, kind, at)
							if row:
								_cup(p, kind, at + Vector3(0, 0.11, 0))
	# 음료 냉장고
	var fx := 1.62
	var ice := K.flat(Color(0.66, 0.72, 0.72), 0.1, 0.45)
	K.box(p, Vector3(0.64, 0.95, 0.3), ice, Vector3(fx, 0.475, -1.07))
	K.box(p, Vector3(0.64, 1.12, 0.02), K.flat(Color(0.5, 0.62, 0.64)), Vector3(fx, 1.51, -1.21))
	for x in [-0.3, 0.3]:
		K.box(p, Vector3(0.04, 1.12, 0.3), ice, Vector3(fx + x, 1.51, -1.07))
	K.box(p, Vector3(0.64, 0.17, 0.32), K.flat(Color(0.1, 0.34, 0.5), 0.0, 0.5), Vector3(fx, 2.12, -1.06))
	K.label(self, "음료", 0.13, Color(0.8, 0.92, 0.95), Vector3(fx, 2.12, -0.895))
	for r in 4:
		var y := 0.98 + r * 0.275
		K.box(p, Vector3(0.58, 0.012, 0.26), ice, Vector3(fx, y, -1.08))
		for i in 7:
			if (i * 3 + r * 5) % 11 == 0:
				continue
			var c: Color = [Color(0.1, 0.35, 0.16), Color(0.5, 0.2, 0.06), Color(0.62, 0.1, 0.08), Color(0.7, 0.55, 0.14)][r]
			var at := Vector3(fx - 0.234 + i * 0.078, y, -1.03)
			K.cyl(p, 0.031, 0.14, K.flat(c, 0.1, 0.25), at + Vector3(0, 0.075, 0), Vector3.ZERO, -1, 8)
			K.cyl(p, 0.029, 0.05, K.flat(c, 0.1, 0.25), at + Vector3(0, 0.17, 0), Vector3.ZERO, 0.013, 8)
			K.cyl(p, 0.015, 0.018, K.flat(Color(0.8, 0.78, 0.7), 0.3, 0.4), at + Vector3(0, 0.203, 0), Vector3.ZERO, -1, 8)
			K.cyl(p, 0.0315, 0.05, K.flat(Color(0.8, 0.76, 0.62), 0.0, 0.8), at + Vector3(0, 0.08, 0), Vector3.ZERO, -1, 8)
	K.plane(self, Vector2(0.58, 1.1), K.glass(Color(0.7, 0.9, 1.0, 0.09)), Vector3(fx, 1.5, -0.915)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	K.box(p, Vector3(0.02, 0.3, 0.03), K.flat(Color(0.7, 0.72, 0.74), 0.7, 0.3), Vector3(fx - 0.26, 1.45, -0.9))
	# 계산대 위: 멈춘 금전 등록기와 볼펜 통
	var old := K.flat(Color(0.5, 0.49, 0.42), 0.0, 0.6)
	K.box(p, Vector3(0.34, 0.1, 0.26), old, Vector3(1.6, 0.975, -0.62))
	K.box(p, Vector3(0.3, 0.12, 0.1), old, Vector3(1.6, 1.08, -0.68), Vector3(-15, 0, 0))
	K.box(p, Vector3(0.2, 0.05, 0.004), K.flat(Color(0.02, 0.05, 0.03)), Vector3(1.6, 1.09, -0.627), Vector3(-15, 0, 0))
	_jar(p, Vector3(-1.72, 0.92, -0.08), [Color(0.8, 0.15, 0.1), Color(0.9, 0.7, 0.2), Color(0.3, 0.6, 0.3)])
	_jar(p, Vector3(-1.52, 0.92, -0.1), [Color(0.85, 0.45, 0.6), Color(0.9, 0.85, 0.75)])
	for i in 5: # 오른쪽 기둥에 매단 과자
		_bag(p, [1, 4, 2, 5, 3][i], Vector3(1.87, 1.86 - i * 0.2, -0.34), 3 - i)
	# 빛바랜 광고
	for q in [["ad", Vector2(0.3, 0.42), Vector3(2.18, 1.72, -1.2), 2.0]]:
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://art/%s.png" % q[0])
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		K.plane(p, q[1], m, q[2], Vector3(0, 0, q[3]))


## 산 물건: 돈이 구멍으로 들어가고, 물건이 받침에 툭 떨어졌다가 내 쪽으로 온다
func sold(id: String) -> void:
	if id.begins_with("s_"):
		id = "reel"
	if not goods.has(id) or not visible:
		return
	for i in 3:
		var b := Node3D.new()
		add_child(b)
		K.box(b, Vector3(0.17, 0.004, 0.085), K.flat(Color(0.36, 0.55, 0.38), 0.0, 0.8), Vector3.ZERO)
		K.box(b, Vector3(0.05, 0.005, 0.05), K.flat(Color(0.75, 0.78, 0.6), 0.0, 0.8), Vector3.ZERO)
		b.position = Vector3(0.1 * (i - 1), 0.95, 1.0)
		b.rotation_degrees = Vector3(18, 20 * (i - 1), 0)
		var w := create_tween()
		w.tween_interval(i * 0.09)
		w.tween_property(b, "position", HOLE + Vector3(0, 0.02, 0.12), 0.24).set_trans(Tween.TRANS_SINE)
		w.parallel().tween_property(b, "rotation_degrees", Vector3.ZERO, 0.24)
		w.tween_property(b, "position", HOLE + Vector3(0, 0, -0.16), 0.12)
		w.tween_callback(b.queue_free)
	var g := Node3D.new()
	add_child(g)
	_model(id, g)
	g.scale = Vector3.ONE * 0.85
	g.position = Vector3(randf_range(-0.03, 0.03), 1.5, -0.13)
	g.visible = false
	var w := create_tween()
	w.tween_interval(0.55)
	w.tween_callback(func(): g.visible = true)
	w.tween_property(g, "position:y", 0.94, 0.42).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	w.tween_interval(0.65)
	w.tween_property(g, "position", Vector3(0, 0.95, 1.7), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	w.parallel().tween_property(g, "scale", Vector3.ONE * 0.3, 0.35)
	w.tween_callback(g.queue_free)


## 진열장 한 칸의 너비
static func front_cell() -> float:
	return WIDE / FRONT.size()


## 왼쪽 선반 한 단에 놓는 물건 수
static func rear_cols() -> int:
	return maxi(1, ceili((REAR.size() - 2) / 2.0))


## 모형이 칸막이에 걸치지 않는 가장 큰 크기
func _fit(n: Node3D, cell: float) -> float:
	var half := 0.01
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = m.get_aabb()
		var x := Transform3D.IDENTITY
		var p: Node = m
		while p != n:
			x = p.transform * x
			p = p.get_parent()
		for i in 8:
			half = maxf(half, absf((n.basis.orthonormalized() * (x * b.get_endpoint(i))).x))
	return (cell / 2 - 0.035) / half


## 물건 하나와 이름표. cell은 놓을 칸의 너비
func _place(id: String, at: Vector3, cell: float) -> void:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	var front := id in FRONT
	var top := id in TOP
	goods[id] = Node3D.new()
	n.add_child(goods[id])
	_model(id, goods[id])
	fits[id] = _fit(goods[id], cell)
	goods[id].scale = Vector3.ONE * minf(size_of(id), fits[id])
	var f := Node3D.new()
	f.position = Vector3(0, 0.055, 0.155) if top else Vector3(0, -0.13, 0.285) if front else Vector3(0, -0.085, 0.145)
	f.rotation_degrees.x = -28 if top else -12 if front else 0
	f.scale = Vector3.ONE * (0.52 if top else minf(0.98, (cell - 0.03) / 0.63))
	n.add_child(f)
	K.box(f, Vector3(0.61, 0.2, 0.012), K.flat(Color(0.84, 0.76, 0.56), 0.0, 0.9), Vector3.ZERO)
	K.box(f, Vector3(0.63, 0.22, 0.008), K.flat(Color(0.62, 0.1, 0.06), 0.0, 0.7), Vector3(0, 0, -0.004))
	tags[id] = [K.label(f, "", 0.078, Color(0.04, 0.07, 0.06), Vector3(0, 0.047, 0.012)), K.label(f, "", 0.086, Color(0.7, 0.06, 0.04), Vector3(0, -0.047, 0.012)), goods[id]]
	gone[id] = _paper("품절", Vector2(0.26, 0.15), at + Vector3(0, 0.16, 0.02), -6.0, Color(0.7, 0.08, 0.05))
	if top:
		K.spot(n, "shop_" + id, Vector3(0.32 if id != "pawn" else 0.44, 0.34, 0.34), Vector3(0, 0.14, 0.05))
		return
	K.spot(n, "shop_" + id, Vector3(cell - 0.01, 0.56, 0.3) if front else Vector3(cell - 0.01, 0.52, 0.34), Vector3(0, 0.13, 0.14) if front else Vector3(0, 0.1, 0.0))


func size_of(id: String) -> float:
	return 1.35 if id in ["bread", "water"] else 1.0 if id == "pawn" else SIZE if id in REAR else 1.35 if id == "brush" and shown_brush > 0 else 1.15


func _coins(p: Node3D, n: int, at: Vector3) -> void:
	for i in n:
		K.cyl(p, 0.045, 0.014, K.flat(Color(1.0, 0.68, 0.18), 0.35, 0.35), at + Vector3(sin(i * 5.0) * 0.005, 0.007 + i * 0.0145, cos(i * 3.0) * 0.005), Vector3.ZERO, -1, 12)


func _model(id: String, n: Node3D) -> void:
	var steel := K.flat(Color(0.75, 0.77, 0.8), 0.7, 0.3)
	var dark := K.tex("dark", 2.0, 0.5)
	match id:
		"bread", "water":
			Deco.make(n, id)
			n.rotation_degrees.y = -14
		"pawn": # 물건을 달아 보는 저울
			K.cyl(n, 0.12, 0.012, K.tex("amber", 2.0, 0.6, 0.4), Vector3(0, 0.17, 0), Vector3.ZERO, 0.15, 18)
			K.cyl(n, 0.02, 0.06, steel, Vector3(0, 0.135, 0))
			K.box(n, Vector3(0.24, 0.1, 0.17), K.tex("red", 2.0, 0.3), Vector3(0, 0.055, 0))
			K.cyl(n, 0.04, 0.006, K.flat(Color(0.9, 0.86, 0.74)), Vector3(0, 0.06, 0.087), Vector3(90, 0, 0), -1, 14)
			K.box(n, Vector3(0.004, 0.032, 0.003), K.flat(Color(0.7, 0.05, 0.03)), Vector3(0.006, 0.07, 0.092), Vector3(0, 0, -25))
		"brush":
			scraper(n, 0.2)
			n.rotation_degrees = Vector3(-112, 0, 14)
			n.position = Vector3(0.05, 0.0, 0.05)
		"band":
			for i in 7:
				K.box(n, Vector3(0.3, 0.012, 0.19), K.flat([Color(0.9, 0.82, 0.66), Color(0.85, 0.5, 0.42)][i % 2]), Vector3(sin(i * 4.0) * 0.006, 0.008 + i * 0.013, 0), Vector3(0, sin(i * 3.0) * 3, 0))
			K.box(n, Vector3(0.025, 0.104, 0.202), K.flat(Color(0.85, 0.12, 0.1), 0.0, 0.5), Vector3(-0.05, 0.05, 0))
			K.box(n, Vector3(0.312, 0.104, 0.022), K.flat(Color(0.85, 0.12, 0.1), 0.0, 0.5), Vector3(0, 0.05, 0.01))
		"broom":
			K.cyl(n, 0.011, 0.36, K.tex("wood", 3.0), Vector3(-0.05, 0.26, 0.0), Vector3(0, 0, 24), -1, 8)
			K.box(n, Vector3(0.2, 0.045, 0.06), K.tex("red", 3.0), Vector3(0.035, 0.115, 0), Vector3(0, 0, 24))
			for i in 7:
				K.box(n, Vector3(0.026, 0.11, 0.05), K.flat(Color(0.75, 0.6, 0.3) * (0.85 + 0.08 * (i % 3))), Vector3(-0.025 + i * 0.026, 0.035 + i * 0.011, 0), Vector3(0, 0, 24 + (i - 3) * 4))
		"size": # 보통 복권 앞에 세운 큰 복권
			for i in 2:
				var m := StandardMaterial3D.new()
				m.albedo_texture = load("res://art/ticket_%s.png" % ["slot", "cash"][i])
				m.albedo_color = Color(0.75, 0.75, 0.75)
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				var big: float = [0.62, 1.0][i]
				K.plane(n, Vector2(0.38, 0.24) * big, m, Vector3([0.16, -0.03][i], 0.045 + 0.12 * big, [-0.03, 0.02][i]), Vector3(-14, 0, [-9, 3][i]))
			K.box(n, Vector3(0.5, 0.05, 0.12), K.tex("wood", 2.0), Vector3(0, 0.025, 0))
		"scratch": # 관절 팔에 스크래퍼가 달린 기계
			var arm: Node3D = Helpers.make_arm()
			n.add_child(arm)
			arm.scale = Vector3.ONE * 0.72
			arm.position = Vector3(-0.14, 0, -0.02)
			Helpers.bend(arm, Vector2(0.5, 0.12), 0.0)
		"pins": # 못과 구슬이 달린 작은 판
			K.box(n, Vector3(0.3, 0.3, 0.03), K.tex("green", 2.0, 0.3), Vector3(0, 0.16, 0), Vector3(-10, 0, 0))
			for r in 4:
				for i in r + 1:
					K.cyl(n, 0.009, 0.03, steel, Vector3((i - r / 2.0) * 0.062, 0.27 - r * 0.05, 0.005 + r * 0.009), Vector3(80, 0, 0), -1, 6)
			for i in 5:
				K.box(n, Vector3(0.05, 0.035, 0.02), K.glow([Color(1.0, 0.3, 0.2), Color(1.0, 0.7, 0.2), Color(0.3, 0.5, 0.75)][2 - absi(i - 2)], 0.6), Vector3((i - 2) * 0.057, 0.04, 0.045))
			K.ball(n, 0.022, K.glow(Color(1.0, 0.95, 0.7), 1.0), Vector3(0.035, 0.29, 0.03))
		"reel": # 그림이 감긴 릴
			K.cyl(n, 0.11, 0.13, K.flat(Color(0.86, 0.8, 0.76)), Vector3(0, 0.12, 0), Vector3(0, 0, 90), -1, 18)
			for x in [-0.075, 0.075]:
				K.cyl(n, 0.12, 0.02, dark, Vector3(x, 0.12, 0), Vector3(0, 0, 90), -1, 18)
			for i in 3:
				var a := deg_to_rad(12 + i * 48)
				var m := StandardMaterial3D.new()
				m.albedo_texture = load("res://art/symbols.png")
				m.uv1_scale = Vector3(1 / 7.0, 1, 1)
				m.uv1_offset = Vector3([1, 6, 2][i] / 7.0, 0, 0)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				K.plane(n, Vector2(0.09, 0.09), m, Vector3(0, 0.12 + sin(a) * 0.112, cos(a) * 0.112), Vector3(-rad_to_deg(a), 0, 0))
		"rat":
			var r := Deco.dress(preload("res://art/models/rat.glb").instantiate())
			r.rotation_degrees.y = 125
			r.scale = Vector3.ONE * 0.95
			r.position.y = 0.02
			n.add_child(r)
			K.box(n, Vector3(0.42, 0.02, 0.26), K.tex("wood", 2.0), Vector3(0, 0.01, 0))
			for i in 9:
				K.cyl(n, 0.004, 0.24, steel, Vector3(-0.2 + i * 0.05, 0.14, -0.12), Vector3.ZERO, -1, 5)
				if i in [0, 8]:
					for z in [-0.06, 0.0, 0.06, 0.12]:
						K.cyl(n, 0.004, 0.24, steel, Vector3(-0.2 + i * 0.05, 0.14, z), Vector3.ZERO, -1, 5)
			K.box(n, Vector3(0.42, 0.012, 0.26), steel, Vector3(0, 0.262, 0))
		"crane":
			var y := K.tex("amber", 2.0, 0.4, 0.6)
			K.box(n, Vector3(0.26, 0.07, 0.17), y, Vector3(-0.02, 0.08, 0))
			K.box(n, Vector3(0.13, 0.12, 0.13), y, Vector3(-0.07, 0.17, 0))
			K.box(n, Vector3(0.1, 0.07, 0.004), K.glow(Color(0.5, 0.9, 1.0), 0.6), Vector3(-0.07, 0.18, 0.067))
			for x in [-0.1, 0.07]:
				for z in [-0.09, 0.09]:
					K.cyl(n, 0.045, 0.035, dark, Vector3(x, 0.045, z), Vector3(90, 0, 0), -1, 10)
			K.box(n, Vector3(0.1, 0.02, 0.02), dark, Vector3(0.14, 0.09, 0.05))
			K.box(n, Vector3(0.02, 0.12, 0.26), K.tex("red", 2.0, 0.5), Vector3(0.19, 0.065, 0))
			n.rotation_degrees.y = -6
		"sorter": # 위로 돈을 부으면 종류별 칸으로 나뉘어 떨어진다
			K.box(n, Vector3(0.4, 0.13, 0.17), K.tex("green", 2.0, 0.3), Vector3(0, 0.19, 0))
			K.cyl(n, 0.045, 0.08, steel, Vector3(0, 0.29, 0), Vector3.ZERO, 0.11, 12)
			K.box(n, Vector3(0.42, 0.014, 0.2), dark, Vector3(0, 0.007, 0.01))
			for i in 6:
				K.box(n, Vector3(0.01, 0.12, 0.17), dark, Vector3((i - 2.5) * 0.08, 0.065, 0.01))
			var c := K.flat(Color(1.0, 0.68, 0.18), 0.35, 0.35)
			for i in 4:
				K.cyl(n, 0.028, 0.012, c, Vector3(-0.16, 0.022 + i * 0.013, 0.03), Vector3.ZERO, -1, 10)
			K.box(n, Vector3(0.06, 0.04, 0.09), K.flat(Color(0.37, 0.61, 0.42)), Vector3(-0.08, 0.035, 0.03))
			K.box(n, Vector3(0.06, 0.05, 0.09), K.flat(Color(0.42, 0.56, 0.77)), Vector3(0, 0.04, 0.03))
			K.box(n, Vector3(0.05, 0.05, 0.09), K.flat(Color(1.0, 0.78, 0.25), 0.5, 0.22), Vector3(0.08, 0.04, 0.03))
			K.ball(n, 0.028, K.glow(Color(0.4, 0.95, 1.0), 0.8), Vector3(0.16, 0.045, 0.03), Vector3.ONE, 6)
			for i in 3:
				K.cyl(n, 0.009, 0.01, K.glow([Color(1, 0.4, 0.2), Color(1, 0.8, 0.2), Color(0.3, 1, 0.5)][i], 1.6), Vector3(-0.06 + i * 0.06, 0.2, 0.088), Vector3(90, 0, 0), -1, 8)
		"feed":
			K.cyl(n, 0.05, 0.14, K.tex("amber", 2.0, 0.4), Vector3(0, 0.2, 0), Vector3.ZERO, 0.13, 12) # 깔때기
			K.cyl(n, 0.03, 0.1, steel, Vector3(0, 0.09, 0))
			K.box(n, Vector3(0.2, 0.05, 0.16), dark, Vector3(0, 0.025, 0))
			for i in 7:
				K.cyl(n, 0.034, 0.012, K.flat(Color(1.0, 0.68, 0.18), 0.35, 0.35), Vector3(cos(i * 2.4) * 0.06, 0.272 + i * 0.004, sin(i * 2.4) * 0.06), Vector3(20 * sin(i * 2.0), 0, 20 * cos(i * 3.0)), -1, 10)
		"bot":
			var g := K.tex("gray", 2.0, 0.2, 0.6, Color(1.3, 1.3, 1.25))
			K.box(n, Vector3(0.2, 0.12, 0.13), g, Vector3(0, 0.08, 0))
			K.box(n, Vector3(0.24, 0.14, 0.14), g, Vector3(0, 0.22, 0))
			K.box(n, Vector3(0.19, 0.09, 0.006), K.flat(Color(0.02, 0.05, 0.08)), Vector3(0, 0.22, 0.071))
			for x in [-0.045, 0.045]:
				K.box(n, Vector3(0.025, 0.035, 0.004), K.glow(Color(0.3, 0.9, 1.0), 2.0), Vector3(x, 0.225, 0.076))
				K.cyl(n, 0.018, 0.1, dark, Vector3(x * 2.8, 0.08, 0.0), Vector3(0, 0, 14 * signf(x)))
			K.cyl(n, 0.004, 0.06, steel, Vector3(0, 0.32, 0))
			K.ball(n, 0.012, K.glow(Color(1.0, 0.4, 0.2), 1.5), Vector3(0, 0.355, 0))


## 껌 떼는 스크래퍼. 날은 x 방향으로 w만큼 넓고, 손잡이는 +z 쪽으로 뻗는다
static func scraper(n: Node3D, w: float) -> void:
	var steel := K.flat(Color(0.78, 0.8, 0.83), 0.75, 0.28)
	var red := K.flat(Color(0.75, 0.08, 0.06), 0.0, 0.4)
	K.box(n, Vector3(w, 0.004, 0.045), steel, Vector3(0, 0.008, 0.02))
	K.box(n, Vector3(w * 1.02, 0.018, 0.035), K.flat(Color(0.12, 0.12, 0.13), 0.4, 0.4), Vector3(0, 0.012, 0.055))
	K.box(n, Vector3(w * 0.5, 0.013, 0.03), steel, Vector3(0, 0.014, 0.083))
	K.cyl(n, 0.013, 0.07, steel, Vector3(0, 0.016, 0.12), Vector3(90, 0, 0), -1, 8)
	K.cyl(n, 0.022, 0.15, red, Vector3(0, 0.018, 0.22), Vector3(90, 0, 0), 0.018, 10)
	K.cyl(n, 0.0235, 0.014, K.flat(Color(0.12, 0.12, 0.13), 0.0, 0.5), Vector3(0, 0.018, 0.29), Vector3(90, 0, 0), -1, 10)


## [이름, 값 글씨, 살 수 있는지, 설명]
func info(id: String) -> Array:
	var s: Dictionary = game.s
	if id == "pawn":
		return ["장신구 삽니다", "눌러서 팔기", true, "선반의 장신구를 팔아요. 급할 때 비상금이 돼요"]
	if id in TOP:
		var f := D.food(id)
		return [f.n, D.won(game.food_price(id)), s.cash >= game.food_price(id), "배를 %d 채워요. 음식 칸 %d/%d" % [f.full, s.bag.size(), D.BAG]]
	if id == "reel":
		if s.locks < 1:
			return ["슬롯 부품", "1번 자물쇠 뒤", false, "탈출문의 1번 자물쇠를 풀면 살 수 있어요"]
		return ["슬롯 부품", "눌러서 보기", true, "그림, 만능 그림, 붙잡기, 겹줄, 도깨비 게이지"]
	var u: Dictionary = D.UP.filter(func(q): return q.id == id)[0]
	var lv: int = s.lv[id]
	var c: int = game.cost(u)
	var name_: String = u.n
	var note: String = u.d
	match id:
		"brush":
			name_ = D.BRUSH_NAME[mini(lv + 1, D.BRUSH.size() - 1)]
			note = D.BRUSH_NOTE[mini(lv + 1, D.BRUSH.size() - 1)]
		"pins":
			var i := step(id, lv)
			name_ = i[0]
			note = i[1]
		"size":
			if c > 0:
				name_ = "%s 복권" % D.won(D.SIZE[lv + 1])
		"rat":
			if lv and c > 0:
				name_ += " %d단계" % (lv + 1)
				note = "더 빨리, 한 번에 %d장씩 물어 가요" % D.RAT_CARRY[lv + 1]
		"feed":
			var i := step(id, lv)
			name_ = i[0]
			note = i[1]
		"crane":
			name_ = "꼬마 크레인 %d대째" % mini(lv + 1, 3) if lv else name_
			note = ["초록 기계 앞과 앞줄을 맡아요. 한 대로는 다 못 치워요", "바닥의 가운데 줄을 맡아요", "마지막 뒷줄을 맡아요. 세 대면 쓸지 않아도 돼요"][mini(lv, 2)]
		"scratch":
			if lv and c > 0:
				name_ += " %d단계" % (lv + 1)
				note = "더 빨라져요"
	if c < 0:
		return [u.n, "다 샀어요", false, "더 살 것이 없어요"]
	if game.need(u) > s.locks:
		return [name_, "%d번 자물쇠 뒤" % game.need(u), false, "탈출문의 %d번 자물쇠를 풀면 살 수 있어요 (%s)" % [game.need(u), D.won(c)]]
	return [name_, D.won(c), s.cash >= c, note]


## 단계마다 이름과 하는 일이 다른 물건: [이름, 설명]
static func step(id: String, lv: int) -> Array:
	match id:
		"feed":
			if lv < D.FEED_ORDER.size():
				var m: String = D.M[D.FEED_ORDER[lv]].n
				return ["%s 관" % m, "모은 돈이 관을 타고 저절로 %s에 들어가요" % m]
			return ["빠른 관", "모든 관의 동전이 더 빨리 굴러가요"]
		"pins":
			return [["구슬 판 5칸", "양 끝에 3배 칸이 붙어요"], ["구슬 판 7칸", "양 끝에 7배 칸이 붙어요"], ["구슬 판 9칸", "양 끝에 13배 칸이 붙어요"], ["위험도 조절기", "낮음, 보통, 높음을 고를 수 있어요"], ["구슬 판", ""]][lv]
		"s_swap":
			if lv < D.SWAP.size():
				return ["그림 바꾸기", "릴마다 체리 한 칸을 빼고 %s 넣어요" % ["", "7을", "돼지를", "클로버를"][D.SWAP[lv]]]
			return ["그림 바꾸기", "모두 바꿨어요"]
		"s_wild":
			return ["만능 그림", ["가운데 릴에 만능 그림을 넣어요. 어떤 그림과도 맞아요", "왼쪽 릴에도 만능 그림을 넣어요", "오른쪽 릴에도 만능 그림을 넣어요", "세 릴에 모두 들어 있어요"][lv]]
		"s_hold":
			return ["릴 붙잡기", "아깝게 꽝이면 릴 하나만 다시 돌려요. %d판마다 한 번" % D.HOLD[mini(lv + 1, 3)]]
		"s_combo":
			return ["겹줄 보너스", ["두 줄 이상 함께 맞으면 당첨금이 2배예요", "세 줄 이상 함께 맞으면 3배예요", "두 줄은 2배, 세 줄은 3배예요"][lv]]
	return ["도깨비 게이지", "꽝 게이지가 가득 차면 다음 %d판의 당첨금이 2배예요" % D.DEVIL[mini(lv + 1, 3)]]


func _process(dt: float) -> void:
	t += dt
	if not visible:
		return
	if shown_brush != game.s.lv.brush: # 큰 스크래퍼가 다음 물건이면 크게 보인다
		shown_brush = game.s.lv.brush
	var dip := 0.55 if fmod(t, 7.3) < 0.06 or absf(fmod(t, 7.3) - 0.17) < 0.03 else 1.0 # 형광등이 가끔 깜박인다
	inner.light_energy = 1.5 * (0.6 + 0.4 * dip)
	lamp.light_energy = 3.2
	for m in tubes:
		m.emission_energy_multiplier = 2.0 * (dip if m == tubes[1] else 1.0)
	for id in tags:
		var i := info(id)
		tags[id][0].text = i[0]
		tags[id][0].scale = Vector3.ONE * minf(1.0, 6.6 / maxf(1.0, i[0].length()))
		tags[id][1].text = i[1]
		tags[id][1].modulate = Color(0.72, 0.05, 0.03) if i[2] else Color(0.27, 0.26, 0.22)
		var out: bool = i[1] == "다 샀어요"
		gone[id].visible = out
		goods[id].visible = not out
		var size := minf(size_of(id), fits[id])
		if get_parent().over == "shop_" + id:
			size = minf(size * 1.14, fits[id] * 1.06)
		goods[id].scale = goods[id].scale.lerp(Vector3.ONE * size, minf(1.0, dt * 12))


