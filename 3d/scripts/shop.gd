extends Node3D
## 오른쪽 면의 상점: 계산대와 선반에 놓인 물건을 눌러서 산다

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const Deco := preload("res://scripts/deco.gd")
const Money := preload("res://scripts/money.gd")
## 놓는 자리: 앞줄(계산대) 4개, 뒷줄(선반) 5개
const FRONT: Array[String] = ["brush", "band", "kind", "tier"]
const REAR: Array[String] = ["mach", "rat", "crane", "feed", "bot"]

const SIZE := 1.4

var game: RefCounted
var tags := {}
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
	var rust := K.tex("rust", 1.4, 0.5, 0.75)
	var green := K.tex("green", 0.9, 0.3, 0.7)
	K.box(set_, Vector3(3.3, 0.84, 0.5), green, Vector3(0, 0.42, -0.25))
	K.box(set_, Vector3(3.4, 0.06, 0.6), wood, Vector3(0, 0.87, -0.25))
	for i in 6:
		K.box(set_, Vector3(0.05, 0.8, 0.03), rust, Vector3(-1.6 + i * 0.64, 0.42, 0.01))
	K.box(set_, Vector3(3.9, 0.05, 0.4), wood, Vector3(0, 1.47, -0.95))
	K.box(set_, Vector3(3.9, 1.6, 0.04), K.tex("wall", 0.6, 0.0, 0.9, Color(0.75, 0.62, 0.5)), Vector3(0, 1.45, -1.17))
	for x in [-1.92, 1.92]:
		K.box(set_, Vector3(0.09, 2.45, 0.44), rust, Vector3(x, 1.22, -0.95))
	var sign_ := K.box(self, Vector3(4.0, 0.36, 0.12), K.glow(Color(0.55, 0.05, 0.03), 0.55), Vector3(0, 2.36, -0.72))
	sign_.layers = 2 # 가까운 상점 등이 간판을 하얗게 태우지 않게
	lamp.light_cull_mask = 1
	K.box(set_, Vector3(4.0, 0.04, 0.5), rust, Vector3(0, 2.56, -0.9))
	K.bake(set_)
	K.label(self, "상 점", 0.26, Color(1.0, 0.85, 0.45), Vector3(0, 2.36, -0.65), Vector3.ZERO, 1.5)
	for i in FRONT.size():
		_place(FRONT[i], Vector3((i - 1.5) * 0.78, 0.9, -0.3), 0.075, 0.18)
	for i in REAR.size():
		_place(REAR[i], Vector3((i - 2) * 0.74, 1.495, -0.95), 0.085, 0.22)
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
	K.box(f, Vector3(0.68, 0.235, 0.012), K.flat(Color(0.09, 0.065, 0.05)), Vector3.ZERO)
	K.box(f, Vector3(0.7, 0.255, 0.008), K.flat(Color(0.55, 0.36, 0.12), 0.3, 0.5), Vector3(0, 0, -0.004))
	tags[id] = [K.label(f, "", px, Color(1, 0.94, 0.8), Vector3(0, 0.054, 0.012)), K.label(f, "", px * 1.12, Color(1, 0.8, 0.3), Vector3(0, -0.055, 0.012), Vector3.ZERO, 1.3), n]
	K.spot(n, "shop_" + id, Vector3(0.7, 0.62, 0.42), Vector3(0, 0.12, 0.08))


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
		tags[id][1].text = i[1]
		tags[id][1].modulate = Color(1.35, 1.05, 0.38) if i[2] else Color(0.5, 0.42, 0.33)
		var hot: bool = get_parent().over == "shop_" + id
		tags[id][2].scale = tags[id][2].scale.lerp(Vector3.ONE * (1.1 if hot else 1.0), minf(1.0, dt * 12))
