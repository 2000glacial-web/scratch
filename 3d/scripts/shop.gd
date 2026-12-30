extends Node3D
## 오른쪽 면의 상점: 계산대와 선반에 놓인 물건을 눌러서 산다

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const Deco := preload("res://scripts/deco.gd")
const Money := preload("res://scripts/money.gd")
## 놓는 자리: 앞줄(계산대) 5개, 뒷줄(선반) 6개
const FRONT: Array[String] = ["brush", "band", "kind", "tier", "reel"]
const REAR: Array[String] = ["mach", "pins", "rat", "crane", "feed", "bot"]

const SIZE := 1.25

var game: RefCounted
var tags := {}
var packs := {}
var goods := {}
var lamp := SpotLight3D.new()
var t := 0.0
var shown_brush := -1


func _ready() -> void:
	position = Vector3(2.5, 0, 1.28)
	rotation_degrees.y = -90
	var set_ := Node3D.new()
	add_child(set_)
	var wood := K.tex("wood", 1.2, 0.0, 0.65)
	var ply := K.tex("wood", 0.8, 0.0, 0.8, Color(1.5, 1.35, 1.1))
	var rust := K.tex("rust", 1.4, 0.5, 0.75)
	var mint := K.tex("gray", 0.9, 0.1, 0.75, Color(0.75, 1.25, 1.15))
	# 계산대: 판자를 댄 앞면에 노란 장판을 깔았다
	K.box(set_, Vector3(3.3, 0.84, 0.5), mint, Vector3(0, 0.42, -0.25))
	K.box(set_, Vector3(3.4, 0.05, 0.6), wood, Vector3(0, 0.865, -0.25))
	K.box(set_, Vector3(3.36, 0.012, 0.56), K.flat(Color(0.72, 0.54, 0.2), 0.0, 0.45), Vector3(0, 0.894, -0.25))
	for i in 12:
		K.box(set_, Vector3(0.015, 0.8, 0.012), rust, Vector3(-1.6 + i * 0.29, 0.42, 0.002))
	# 선반 두 단과 낡은 벽지
	K.box(set_, Vector3(3.9, 0.05, 0.4), ply, Vector3(0, 1.47, -0.95))
	K.box(set_, Vector3(3.9, 0.03, 0.2), ply, Vector3(0, 1.925, -1.03))
	K.box(set_, Vector3(3.9, 1.6, 0.04), K.tex("wall", 0.6, 0.0, 0.9, Color(1.25, 1.05, 0.72)), Vector3(0, 1.45, -1.17))
	for x in [-1.92, 1.92]:
		K.box(set_, Vector3(0.09, 2.45, 0.44), ply, Vector3(x, 1.22, -0.95))
	_stock(set_)
	# 줄무늬 천막과 손으로 쓴 간판
	for i in 16:
		var c := Color(0.42, 0.07, 0.06) if i % 2 == 0 else Color(0.55, 0.5, 0.4)
		K.box(set_, Vector3(0.25, 0.015, 0.26), K.flat(c, 0.0, 0.9), Vector3((i - 7.5) * 0.25, 2.27, -0.62), Vector3(24, 0, 0))
		K.box(set_, Vector3(0.25, 0.05, 0.012), K.flat(c, 0.0, 0.9), Vector3((i - 7.5) * 0.25, 2.2, -0.5))
		K.cyl(set_, 0.06, 0.012, K.flat(c, 0.0, 0.9), Vector3((i - 7.5) * 0.25, 2.175, -0.5), Vector3(90, 0, 0), -1, 10)
	K.box(set_, Vector3(4.0, 0.04, 0.5), rust, Vector3(0, 2.62, -0.9))
	var board := K.box(self, Vector3(3.3, 0.33, 0.06), K.flat(Color(0.16, 0.42, 0.66), 0.0, 0.8), Vector3(-0.3, 2.45, -0.66))
	board.layers = 2 # 가까운 상점 등이 간판을 하얗게 태우지 않게
	K.box(self, Vector3(3.38, 0.4, 0.04), K.flat(Color(0.5, 0.42, 0.3), 0.0, 0.8), Vector3(-0.3, 2.45, -0.68)).layers = 2
	K.label(self, "도깨비 슈퍼", 0.27, Color(1.0, 0.93, 0.72), Vector3(-0.3, 2.45, -0.62), Vector3(0, 0, -0.8), 1.15)
	K.cyl(self, 0.21, 0.07, K.glow(Color(0.75, 0.12, 0.08), 0.7), Vector3(1.66, 2.45, -0.62), Vector3(90, 0, 0), -1, 20).layers = 2 # 둥근 돌출 간판
	K.label(self, "복권", 0.16, Color(1.0, 0.95, 0.8), Vector3(1.66, 2.45, -0.57), Vector3.ZERO, 1.3)
	K.bake(set_)
	lamp.light_cull_mask = 1
	for x in [-0.95, 0.95]: # 형광등
		K.cyl(self, 0.018, 1.0, K.glow(Color(0.95, 1.0, 0.9), 2.2), Vector3(x, 2.19, -0.66), Vector3(0, 0, 90), -1, 8)
	for i in FRONT.size():
		_place(FRONT[i], Vector3((i - 2) * 0.66, 0.9, -0.3), 0.075, 0.18)
	for i in REAR.size():
		_place(REAR[i], Vector3((i - 2.5) * 0.645, 1.495, -0.95), 0.085, 0.22)
	lamp.position = Vector3(0, 2.62, 1.5)
	lamp.rotation_degrees = Vector3(-38, 0, 0)
	lamp.light_color = Color(1.0, 0.86, 0.6)
	lamp.light_energy = 7.0
	lamp.spot_range = 5.5
	lamp.spot_angle = 62
	lamp.shadow_enabled = true
	lamp.shadow_blur = 1.4
	lamp.light_volumetric_fog_energy = 0.4
	add_child(lamp)


## 과자 봉지 그림이 붙은 판. k는 packs.png의 칸 번호
func _pack(p: Node3D, k: int, size: Vector2, at: Vector3, rot := Vector3.ZERO) -> void:
	if not packs.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://art/packs.png")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.uv1_scale = Vector3(1 / 8.0, 1, 1)
		m.uv1_offset = Vector3(k / 8.0, 0, 0)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.45
		packs[k] = m
	K.plane(p, size, packs[k], at, rot)


## 구멍가게 살림: 파는 물건이 아니라 분위기를 내는 것들
func _stock(p: Node3D) -> void:
	for i in 22: # 맨 위 선반의 봉지 과자
		_pack(p, [0, 0, 1, 1, 2, 2, 3, 3, 3, 6, 6][i % 11], Vector2(0.15, 0.19), Vector3(-1.78 + i * 0.17, 2.035, -0.97 + (i % 2) * 0.012), Vector3(-6, 0, sin(i * 5.0) * 4))
	for x in [-1, 1]: # 기둥에 줄줄이 매단 과자
		for k in 5:
			_pack(p, [4, 7, 5, 4, 1][k], Vector2(0.13, 0.17), Vector3(x * 1.86, 1.9 - k * 0.17, -0.71), Vector3(-5, 0, x * (4 - k * 2)))
	# 계산대 앞: 병 상자, 아이스크림 냉동고, 플라스틱 의자
	var crate := K.flat(Color(0.7, 0.12, 0.08), 0.0, 0.6)
	var glass_ := K.flat(Color(0.06, 0.3, 0.14), 0.1, 0.2)
	for k in 2:
		var o := Vector3(0.55 + k * 0.5, 0, 0.22)
		K.box(p, Vector3(0.44, 0.22, 0.03), crate, o + Vector3(0, 0.11, 0.15))
		K.box(p, Vector3(0.44, 0.22, 0.03), crate, o + Vector3(0, 0.11, -0.15))
		for x in [-1, 1]:
			K.box(p, Vector3(0.03, 0.22, 0.3), crate, o + Vector3(x * 0.205, 0.11, 0))
		for i in 8:
			var b := o + Vector3((i % 4 - 1.5) * 0.095, 0, (i / 4 - 0.5) * 0.13)
			K.cyl(p, 0.035, 0.22, glass_, b + Vector3(0, 0.12, 0), Vector3.ZERO, -1, 8)
			K.cyl(p, 0.033, 0.08, glass_, b + Vector3(0, 0.27, 0), Vector3.ZERO, 0.013, 8)
			K.cyl(p, 0.015, 0.02, K.flat(Color(0.85, 0.7, 0.3), 0.5, 0.4), b + Vector3(0, 0.32, 0), Vector3.ZERO, -1, 8)
	var ice := K.flat(Color(0.78, 0.84, 0.86), 0.0, 0.4)
	K.box(p, Vector3(1.1, 0.46, 0.42), ice, Vector3(-0.98, 0.25, 0.24))
	K.box(p, Vector3(1.12, 0.05, 0.44), K.flat(Color(0.15, 0.35, 0.6), 0.0, 0.5), Vector3(-0.98, 0.5, 0.24))
	for x in [-1, 1]:
		K.box(p, Vector3(0.48, 0.012, 0.34), K.flat(Color(0.55, 0.75, 0.82), 0.3, 0.15), Vector3(-0.98 + x * 0.255, 0.53, 0.24))
	K.box(p, Vector3(1.1, 0.07, 0.005), K.flat(Color(0.15, 0.35, 0.6), 0.0, 0.5), Vector3(-0.98, 0.12, 0.452))
	K.label(self, "아이스크림", 0.15, Color(0.15, 0.4, 0.7), Vector3(-0.98, 0.3, 0.455))
	var stool := K.flat(Color(0.12, 0.35, 0.62), 0.0, 0.5)
	K.cyl(p, 0.17, 0.03, stool, Vector3(-0.1, 0.36, 0.42), Vector3.ZERO, -1, 14)
	for i in 4:
		K.cyl(p, 0.018, 0.36, stool, Vector3(-0.1 + [-1, 1, 1, -1][i] * 0.12, 0.18, 0.42 + [-1, -1, 1, 1][i] * 0.12), Vector3([-1, -1, 1, 1][i] * -6, 0, [-1, 1, 1, -1][i] * 6), -1, 6)
	# 벽에 건 달력
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://art/calendar.png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	K.plane(p, Vector2(0.3, 0.4), m, Vector3(-2.18, 1.6, -1.1))


## 물건 하나와 이름표
func _place(id: String, at: Vector3, px: float, drop: float) -> void:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	goods[id] = Node3D.new()
	n.add_child(goods[id])
	_model(id, goods[id])
	goods[id].scale = Vector3.ONE * (SIZE if id in REAR else 1.2)
	var f := Node3D.new()
	f.position = Vector3(0, -drop * 0.5 - 0.09, 0.44 if id in FRONT else 0.32)
	f.rotation_degrees.x = -24
	n.add_child(f)
	K.box(f, Vector3(0.61, 0.235, 0.012), K.flat(Color(0.86, 0.78, 0.58), 0.0, 0.95), Vector3.ZERO)
	K.box(f, Vector3(0.63, 0.255, 0.008), K.flat(Color(0.75, 0.14, 0.09), 0.0, 0.8), Vector3(0, 0, -0.004))
	tags[id] = [K.label(f, "", px, Color(0.1, 0.07, 0.06), Vector3(0, 0.054, 0.012)), K.label(f, "", px * 1.12, Color(0.7, 0.06, 0.04), Vector3(0, -0.055, 0.012)), n]
	K.spot(n, "shop_" + id, Vector3(0.64, 0.62, 0.42), Vector3(0, 0.12, 0.08))


func _coins(p: Node3D, n: int, at: Vector3) -> void:
	for i in n:
		K.cyl(p, 0.045, 0.014, K.flat(Color(1.0, 0.68, 0.18), 0.35, 0.35), at + Vector3(sin(i * 5.0) * 0.005, 0.007 + i * 0.0145, cos(i * 3.0) * 0.005), Vector3.ZERO, -1, 12)


func _model(id: String, n: Node3D) -> void:
	var steel := K.flat(Color(0.75, 0.77, 0.8), 0.7, 0.3)
	var dark := K.tex("dark", 2.0, 0.5)
	match id:
		"brush":
			scraper(n, 0.2)
			n.rotation_degrees = Vector3(-112, 0, 14)
			n.position = Vector3(0.05, 0.0, 0.05)
		"band":
			for i in 7:
				K.box(n, Vector3(0.3, 0.012, 0.19), K.flat([Color(0.9, 0.82, 0.66), Color(0.85, 0.5, 0.42)][i % 2]), Vector3(sin(i * 4.0) * 0.006, 0.008 + i * 0.013, 0), Vector3(0, sin(i * 3.0) * 3, 0))
			K.box(n, Vector3(0.025, 0.104, 0.202), K.flat(Color(0.85, 0.12, 0.1), 0.0, 0.5), Vector3(-0.05, 0.05, 0))
			K.box(n, Vector3(0.312, 0.104, 0.022), K.flat(Color(0.85, 0.12, 0.1), 0.0, 0.5), Vector3(0, 0.05, 0.01))
		"kind":
			for i in 3:
				var m := StandardMaterial3D.new()
				m.albedo_texture = load("res://art/ticket_%s.png" % ["cash", "stock", "mach"][i])
				m.albedo_color = Color(0.75, 0.75, 0.75)
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				K.plane(n, Vector2(0.3, 0.19), m, Vector3((i - 1) * 0.11, 0.13 + absf(i - 1) * -0.015, -0.02 + i * 0.012), Vector3(-14, 0, (1 - i) * 14))
			K.box(n, Vector3(0.4, 0.05, 0.12), K.tex("wood", 2.0), Vector3(0, 0.025, 0))
		"tier":
			for i in 3:
				_coins(n, 4 + i * 5, Vector3((i - 1) * 0.105, 0, 0))
		"mach":
			K.box(n, Vector3(0.32, 0.15, 0.17), K.tex("red", 1.5, 0.4), Vector3(0, 0.075, 0)) # 공구함과 렌치
			K.box(n, Vector3(0.33, 0.03, 0.18), dark, Vector3(0, 0.15, 0))
			K.box(n, Vector3(0.16, 0.02, 0.02), steel, Vector3(0, 0.215, 0))
			for x in [-0.075, 0.075]:
				K.box(n, Vector3(0.018, 0.06, 0.018), steel, Vector3(x, 0.19, 0))
			K.cyl(n, 0.035, 0.02, steel, Vector3(0, 0.08, 0.09), Vector3(90, 0, 0), -1, 6)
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
			n.rotation_degrees.y = -28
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
	if id == "mach":
		var o: Array = game.open_machines()
		return ["기계 강화", "눌러서 보기" if not o.is_empty() else "잠김", not o.is_empty(), "기계 상금을 1.1배, 1.25배로 키워요" if not o.is_empty() else "기계를 하나 열면 쓸 수 있어요"]
	if id == "reel":
		var ok: bool = s.on.has("slot")
		return ["슬롯 부품", "눌러서 보기" if ok else "잠김", ok, "그림, 만능 그림, 붙잡기, 겹줄, 도깨비 게이지" if ok else game.locked("s_swap")]
	var u: Dictionary = D.UP.filter(func(q): return q.id == id)[0]
	var lv: int = s.lv[id]
	var c: int = game.cost(u)
	var name_: String = u.n
	var note: String = u.d
	match id:
		"brush":
			name_ = D.BRUSH_NAME[mini(lv + 1, D.BRUSH.size() - 1)]
			note = D.BRUSH_NOTE[mini(lv + 1, D.BRUSH.size() - 1)]
		"kind":
			name_ = ["기계 복권", "주식 복권"][mini(lv, 1)]
			note = ["당첨되면 기계 상금이 커지는 복권", "당첨되면 주가가 오르는 복권"][mini(lv, 1)]
		"pins":
			var i := step(id, lv)
			name_ = i[0]
			note = i[1]
		"tier":
			if c > 0:
				name_ = "판돈 " + D.won(D.PRICE[lv + 1])
		"rat", "crane", "feed":
			if lv and c > 0:
				name_ += " %d단계" % (lv + 1)
				note = "더 빨라져요"
	if c < 0:
		return [u.n, "다 샀어요", false, "더 살 것이 없어요"]
	var why: String = game.locked(id)
	if why != "":
		return [name_, "잠김", false, why]
	return [name_, D.won(c), s.cash >= c, note]


## 단계마다 이름과 하는 일이 다른 물건: [이름, 설명]
static func step(id: String, lv: int) -> Array:
	match id:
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
		goods.brush.scale = Vector3.ONE * (1.25 if shown_brush == 0 else 1.6)
	for id in tags:
		var i := info(id)
		tags[id][0].text = i[0]
		tags[id][0].scale = Vector3.ONE * minf(1.0, 6.6 / maxf(1.0, i[0].length()))
		tags[id][1].text = i[1]
		tags[id][1].modulate = Color(0.72, 0.05, 0.03) if i[2] else Color(0.5, 0.42, 0.33)
		var hot: bool = get_parent().over == "shop_" + id
		tags[id][2].scale = tags[id][2].scale.lerp(Vector3.ONE * (1.1 if hot else 1.0), minf(1.0, dt * 12))
