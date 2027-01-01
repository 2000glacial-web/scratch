extends Node3D
## 밤의 작은 카드 가게: 방, 고리마다 팩이 줄줄이 걸린 타공판, 내 테이블, 왼쪽 카드첩 벽, 오른쪽 도구 진열장, 그리고 빛

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const Card := preload("res://scripts/card.gd")
const Pack := preload("res://scripts/pack.gd")
const TOP := 2.75
const HALF := 2.75
const BACK := -2.1
const FRONT := -1.52 ## 진열대 앞면
const TABLE := 0.75
const DROP := -0.27 ## 진열대 전체를 테이블에 가리지 않는 만큼 낮춘다
const CHUTE := Vector3(1.13, 1.17 + DROP, -1.38) ## 돈이 나오는 곳
const SLOT := Vector3(1.13, 1.33 + DROP, -1.45) ## 팩과 카드를 사 가는 구멍
const BOX_AT := Vector3(1.13, 1.655 + DROP, -1.62)
const WAIT := Vector3(1.05, TABLE + 0.08, 0.17) ## 테이블에 못 올린 팩이 기다리는 상자
const HUNG := 0.92 ## 벽에 걸린 팩의 크기
const DUPS := Vector3(0.99, TABLE + 0.004, -0.27)

var env := Environment.new()
var lamp := Node3D.new()
var lamp_light := SpotLight3D.new()
var lamp_glow := OmniLight3D.new()
var bulb: MeshInstance3D
var inner: Array[Light3D] = []
var dim := 0.0
var kick := 0.0
var t := 0.0
var shutter: MeshInstance3D
var shut := 0.0
var hot_text: Label3D
var new_box := Node3D.new()
var box_name: Label3D
var bus_text: Label3D
var bus_lose: Label3D
var stock: Array[MultiMeshInstance3D] = [] ## 줄마다 뒤에 걸린 팩과 걸이 종이
var row_mult: Array[Label3D] = []
var row_plate: Array[MeshInstance3D] = []
var nums: Array[Label3D] = []
var pockets := []
var pocket_text: Label3D
var fever := 0.0
var fever_on := false
var wait_box := Node3D.new()
var wait_text: Label3D
var dup_node := Node3D.new()
var dup_text: Label3D
var album: Array[Node3D] = []
var counts: Array[Label3D] = []
var posters := [] ## 족보 한 줄씩
var tool_slots := {}
var notes := {}
var owe_note := Node3D.new()
var owe_text: Label3D
var sold_out: Label3D
var wall_lights: Array[SpotLight3D] = []


func _ready() -> void:
	_shell()
	_stall()
	_table()
	_album()
	_tools()
	_lights()


func _shell() -> void:
	K.box(self, Vector3(HALF * 2 + 0.6, 0.2, 8), K.tex("floor", 0.5, 0.0, 0.5, Color(0.75, 0.85, 1.25)), Vector3(0, -0.1, 1.5))
	K.box(self, Vector3(HALF * 2 + 0.6, 0.1, 8), K.tex("rust", 0.5, 0.0, 0.95, Color(0.4, 0.45, 0.6)), Vector3(0, TOP + 0.05, 1.5))
	for w in [[Vector2(HALF * 2, TOP), Vector3(0, TOP / 2, BACK), 0.0], [Vector2(8, TOP), Vector3(-HALF, TOP / 2, 1.5), 90.0], [Vector2(8, TOP), Vector3(HALF, TOP / 2, 1.5), -90.0], [Vector2(HALF * 2, TOP), Vector3(0, TOP / 2, 5), 180.0]]:
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://art/wall.png")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.roughness = 0.85
		m.uv1_scale = Vector3(w[0].x / TOP, 1, 1)
		K.plane(self, w[0], m, w[1], Vector3(0, w[2], 0))


## 줄무늬 천막. 너비 w, 앞으로 d만큼 나온다
func _awning(p: Node3D, w: float, at: Vector3, d := 0.42) -> void:
	var n := int(w / 0.18) | 1
	for i in n:
		var x := (i + 0.5) / n * w - w / 2
		var m := K.flat(Color("c9281d") if i % 2 == 0 else Color("f2ead8"), 0.0, 0.85)
		K.box(p, Vector3(w / n, 0.014, d), m, at + Vector3(x, 0, d / 2 - 0.02), Vector3(24, 0, 0))
		K.cyl(p, w / n / 2, 0.014, m, at + Vector3(x, -0.17 * d / 0.42, d * 0.92), Vector3(90, 0, 0), -1, 14)


func _plate(p: Node3D, text: String, size: Vector2, at: Vector3, px := 0.07, bg := Color("fffdf4"), ink := Color("15204a")) -> Label3D:
	K.box(p, Vector3(size.x, size.y, 0.015), K.flat(Color("15204a")), at - Vector3(0, 0, 0.006))
	K.box(p, Vector3(size.x - 0.02, size.y - 0.02, 0.015), K.flat(bg * 0.8, 0, 0.9), at)
	return K.label(p, text, px, ink, at + Vector3(0, 0, 0.011))


## i번째 고리의 앞에서 k번째 팩이 걸리는 자리
static func hang(i: int, k: float) -> Transform3D:
	var yaw: float = [-0.1, -0.14, -0.19, -0.24, -0.3][i % D.ROW]
	var far := 0.40 - k * 0.062
	var at := Vector3(-0.87 + (i % D.ROW) * 0.332 + 0.4 * sin(-yaw), 0.925 + (i / D.ROW) * 0.455, FRONT - 0.46)
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * HUNG), at + Vector3(sin(yaw) * far, far * 0.03 - Pack.HOLE * HUNG, cos(yaw) * far))


func _stall() -> void:
	var yel := K.tex("yellow", 1.2, 0.0, 0.6)
	var wood := K.tex("wood", 1.0, 0.0, 0.7)
	var n := Node3D.new()
	n.position.y = DROP
	add_child(n)
	# 받침. 왼쪽은 타공판이 아래까지 내려온다
	K.box(n, Vector3(2.16, 0.72, 0.5), yel, Vector3(-0.43, 0.36, FRONT - 0.25))
	K.box(n, Vector3(2.16, 0.04, 0.54), wood, Vector3(-0.43, 0.74, FRONT - 0.25))
	K.box(n, Vector3(1.0, 0.86, 0.5), yel, Vector3(1.14, 0.43, FRONT - 0.25))
	K.box(n, Vector3(1.0, 0.05, 0.56), wood, Vector3(1.14, 0.865, FRONT - 0.25))
	K.box(n, Vector3(1.0, 1.5, 0.04), K.tex("blue", 1.0, 0.0, 0.8, Color(0.8, 0.95, 1.5)), Vector3(1.14, 1.6, FRONT - 0.48))
	for x in [-1.5, 0.66, 1.62]:
		K.box(n, Vector3(0.05, 1.66, 0.5), yel, Vector3(x, 1.56, FRONT - 0.25))
	K.box(n, Vector3(0.94, 0.035, 0.44), yel, Vector3(1.14, 1.47, FRONT - 0.22)) # 상자 선반
	K.box(n, Vector3(3.2, 0.05, 0.56), yel, Vector3(0.06, 2.39, FRONT - 0.24))
	_awning(n, 3.3, Vector3(0.06, 2.45, FRONT - 0.14))
	# 검은 타공판과 고리
	var peg := StandardMaterial3D.new()
	peg.albedo_texture = load("res://art/peg.png")
	peg.albedo_color = Color(0.9, 0.95, 1.1)
	peg.roughness = 0.45
	peg.metallic = 0.3
	peg.uv1_scale = Vector3(2.11 / 0.38, 1.64 / 0.38, 1)
	K.plane(n, Vector2(2.11, 1.64), peg, Vector3(-0.42, 1.57, FRONT - 0.46))
	var hook := Pack.model("hook")
	var iron := K.flat(Color(0.03, 0.03, 0.035), 0.7, 0.35)
	for i in D.LINES.size() * D.ROW:
		var t := hang(i, 0)
		var q := K.mesh(self, hook, iron, Vector3.ZERO)
		var far := 0.40
		q.rotation.y = t.basis.get_euler().y
		q.position = t.origin + Vector3(-sin(q.rotation.y) * far, Pack.HOLE * HUNG - far * 0.03, -cos(q.rotation.y) * far)
	for l in D.LINES.size():
		for part in ["pack", "header"]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = Pack.model(part)
			mm.instance_count = D.ROW * D.DEEP
			mm.visible_instance_count = 0
			var v := MultiMeshInstance3D.new()
			v.multimesh = mm
			if part == "header": v.material_override = Pack.header_mat(l)
			else:
				var m := ShaderMaterial.new()
				m.shader = preload("res://shaders/foil.gdshader")
				m.set_shader_parameter("tex", load("res://art/pack_%d00.png" % l))
				m.set_shader_parameter("seed", 5.0 + l)
				v.material_override = m
			add_child(v)
			stock.append(v)
		# 줄마다 이름표: 팩 이름, 값, 지금 배수
		var y := 0.925 + l * 0.455 - 0.2 - DROP
		var d: Dictionary = D.LINES[l]
		row_plate.append(K.box(n, Vector3(0.37, 0.36, 0.015), K.flat(D.PC[l] * 0.9, 0, 0.8), Vector3(-1.265, y, FRONT - 0.42)))
		K.box(n, Vector3(0.345, 0.2, 0.016), K.flat(Color("fffdf4") * 0.8, 0, 0.9), Vector3(-1.265, y + 0.067, FRONT - 0.419))
		K.label(n, d.n, 0.088, Color("15204a"), Vector3(-1.265, y + 0.115, FRONT - 0.408))
		K.label(n, D.won(d.cost), 0.078, Color("d3281c"), Vector3(-1.265, y + 0.022, FRONT - 0.408))
		row_mult.append(K.label(n, "", 0.085, Color("ffe08a"), Vector3(-1.265, y - 0.103, FRONT - 0.408)))
	# 간판
	K.box(n, Vector3(1.1, 0.2, 0.06), K.flat(Color("15204a")), Vector3(-0.42, 2.455, FRONT + 0.12))
	K.box(n, Vector3(1.06, 0.16, 0.07), K.flat(Color("fffdf4") * 0.85), Vector3(-0.42, 2.455, FRONT + 0.12))
	K.label(n, "카드 가게", 0.15, Color("d3281c"), Vector3(-0.42, 2.472, FRONT + 0.16))
	sold_out = K.label(n, "다 팔렸어요", 0.12, Color("fff2c0"), Vector3(0.0, 1.6, FRONT - 0.2))
	# 셔터: 다른 가게로 갈 때 내려온다
	shutter = K.box(n, Vector3(2.1, 1.6, 0.03), K.tex("gray", 1.2, 0.5, 0.6), Vector3(-0.42, 1.57, FRONT + 0.05))
	for i in 9: K.box(shutter, Vector3(2.1, 0.012, 0.012), K.flat(Color(0.12, 0.13, 0.16)), Vector3(0, -0.6 + i * 0.15, 0.018))
	shutter.visible = false
	# 새 상자
	new_box.position = BOX_AT
	add_child(new_box)
	var pb := Node3D.new()
	pb.position = Vector3(0, -0.15, 0)
	pb.scale = Vector3.ONE * 1.12
	new_box.add_child(pb)
	K.mesh(pb, Pack.model("box"), K.flat(D.PC[0] * 0.55, 0, 0.7), Vector3.ZERO)
	K.plane(pb, Vector2(0.49, 0.168), Card.paint("box_front", 0, 0.55), Vector3(0, 0.087, 0.1355))
	K.plane(pb, Vector2(0.49, 0.196), Card.paint("box_lid", 0, 0.55), Vector3(0, 0.34, -0.1365), Vector3(-12, 0, 0))
	for i in 8:
		var q := K.mesh(pb, Pack.model("pack"), stock[0].material_override, Vector3(-0.117 if i % 2 else 0.117, 0.09, 0.08 - i / 2 * 0.05), Vector3(-9, 0, 0))
		q.scale = Vector3.ONE * 0.8
	box_name = _plate(n, "", Vector2(0.84, 0.11), Vector3(1.14, 1.475, FRONT + 0.02), 0.085, Color("ffc928"))
	K.spot(self, "box", Vector3(0.9, 0.6, 0.4), BOX_AT + Vector3(0, 0.04, 0.05))
	# 사 가는 구멍과 돈 나오는 곳
	K.box(n, Vector3(0.92, 0.56, 0.4), K.tex("green", 1.4, 0.2, 0.6), Vector3(1.14, 1.17, FRONT - 0.2))
	K.box(n, Vector3(0.62, 0.07, 0.02), K.flat(Color(0.01, 0.01, 0.015)), SLOT + Vector3(0, -DROP + -0.01, -0.06))
	K.box(n, Vector3(0.66, 0.02, 0.05), K.flat(Color(0.7, 0.72, 0.75), 0.8, 0.3), SLOT + Vector3(0, -DROP + -0.055, -0.05))
	K.label(n, "팩과 카드 삽니다", 0.07, Color("d8ffe2"), SLOT + Vector3(0, -DROP + 0.055, -0.065))
	K.box(n, Vector3(0.5, 0.17, 0.02), K.flat(Color(0.01, 0.01, 0.015)), CHUTE + Vector3(0, -DROP + -0.01, -0.13))
	K.box(n, Vector3(0.5, 0.02, 0.22), K.flat(Color(0.7, 0.72, 0.75), 0.8, 0.3), CHUTE + Vector3(0, -DROP + -0.1, -0.05), Vector3(22, 0, 0))
	K.spot(self, "slot", Vector3(0.9, 0.34, 0.1), SLOT + Vector3(0, -0.08, -0.02))
	# 왼쪽: 오늘 유행과 다른 가게 가기
	var x := -2.04
	_plate(n, "", Vector2(0.6, 0.62), Vector3(x, 1.86, FRONT - 0.3), 0.07)
	K.label(n, "오늘 유행", 0.095, Color("d3281c"), Vector3(x, 2.09, FRONT - 0.285))
	K.label(n, "끝자리", 0.07, Color("15204a"), Vector3(x, 1.975, FRONT - 0.285))
	hot_text = K.label(n, "", 0.2, Color("d3281c"), Vector3(x, 1.82, FRONT - 0.285))
	K.label(n, "카드 값 1.5배", 0.072, Color("15204a"), Vector3(x, 1.63, FRONT - 0.285))
	K.box(n, Vector3(0.6, 0.38, 0.05), K.tex("red", 1.5, 0.0, 0.6), Vector3(x, 1.3, FRONT - 0.3))
	K.label(n, "다른 가게 가기", 0.084, Color("fffdf4"), Vector3(x, 1.41, FRONT - 0.27))
	bus_text = K.label(n, "", 0.08, Color("ffe08a"), Vector3(x, 1.3, FRONT - 0.27))
	bus_lose = K.label(n, "", 0.056, Color("ffd0c8"), Vector3(x, 1.19, FRONT - 0.27))
	K.spot(self, "bus", Vector3(0.6, 0.4, 0.1), Vector3(x, 1.3 + DROP, FRONT - 0.28))


func _table() -> void:
	var top := StandardMaterial3D.new()
	top.albedo_texture = load("res://art/wood.png")
	top.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	top.roughness = 0.6
	top.uv1_scale = Vector3(1.2, 0.9, 1)
	K.plane(self, Vector2(2.5, 1.2), top, Vector3(0, TABLE + 0.0005, 0.1), Vector3(-90, 0, 0))
	K.box(self, Vector3(2.5, 0.06, 1.2), K.tex("wood", 1.0, 0, 0.62), Vector3(0, TABLE - 0.03, 0.1))
	K.box(self, Vector3(2.52, 0.05, 0.03), K.tex("yellow", 2.0, 0.0, 0.5), Vector3(0, TABLE - 0.026, -0.51))
	for x in [-1.18, 1.18]: K.box(self, Vector3(0.08, 0.72, 0.08), K.tex("wood"), Vector3(x, 0.36, -0.42))
	K.spot(self, "table", Vector3(2.5, 0.02, 1.2), Vector3(0, TABLE - 0.01, 0.1))
	# 파란 고무판 (팩을 늘어놓는 곳)
	K.box(self, Vector3(1.84, 0.006, 0.62), K.flat(Color("1f4f9a") * 0.55, 0, 0.85), Vector3(-0.14, TABLE + 0.003, 0.06))
	for i in 10: K.box(self, Vector3(0.002, 0.001, 0.62), K.flat(Color("5f8fd8") * 0.5), Vector3(-0.95 + i * 0.18, TABLE + 0.0068, 0.06))
	# 남은 팩 상자
	wait_box.position = WAIT
	wait_box.scale = Vector3.ONE * 0.78
	wait_box.rotation_degrees.y = -8
	add_child(wait_box)
	var cb := K.flat(Color(0.34, 0.22, 0.12), 0, 0.95)
	K.box(wait_box, Vector3(0.34, 0.2, 0.01), cb, Vector3(0, 0, 0.11))
	K.box(wait_box, Vector3(0.34, 0.2, 0.01), cb, Vector3(0, 0, -0.11))
	for x in [-1, 1]: K.box(wait_box, Vector3(0.01, 0.2, 0.23), cb, Vector3(x * 0.17, 0, 0))
	for i in 7: K.box(wait_box, Vector3(0.29, 0.2, 0.014), K.flat(D.PC[i % 3] * 0.5, 0.4, 0.4), Vector3(0, 0.03, -0.08 + i * 0.027), Vector3(-8, 0, 0))
	wait_text = K.label(wait_box, "", 0.055, Color("ffe08a"), Vector3(0, 0, 0.118))
	K.spot(wait_box, "wait", Vector3(0.36, 0.26, 0.26), Vector3.ZERO)
	# 겹친 카드 더미
	dup_node.position = DUPS
	add_child(dup_node)
	dup_text = K.label(self, "", 0.05, Color("ffe08a"), DUPS + Vector3(0, 0.1, 0.17))
	dup_text.outline_size = 16
	dup_text.outline_modulate = Color("0c1330")
	K.spot(self, "dups", Vector3(0.3, 0.14, 0.34), DUPS + Vector3(0, 0.06, 0))


func set_dups(list: Array, v: int) -> void:
	for c in dup_node.get_children(): c.queue_free()
	var n := list.size()
	dup_text.visible = n > 0
	dup_text.text = "겹친 %d장 %s" % [n, D.won(v)]
	for i in mini(n, 26):
		var c := Card.new(list[n - 1 - (mini(n, 26) - 1 - i)])
		c.scale = Vector3.ONE * 0.66
		c.position = Vector3(sin(i * 7.0) * 0.012, 0.004 + i * 0.0035, cos(i * 5.0) * 0.01)
		c.rotation_degrees = Vector3(-90, 0, sin(i * 3.7) * 12)
		dup_node.add_child(c)


func _album() -> void:
	var n := Node3D.new()
	n.position = Vector3(-HALF + 0.05, 0, 1.45)
	n.rotation_degrees.y = 90
	add_child(n)
	var yel := K.tex("yellow", 1.2, 0.0, 0.6)
	var cx := -0.98
	K.box(n, Vector3(1.66, 2.06, 0.04), K.flat(Color("101a44"), 0, 0.8), Vector3(cx, 1.4, 0))
	for x in [-1, 1]: K.box(n, Vector3(0.05, 2.14, 0.1), yel, Vector3(cx + x * 0.84, 1.4, 0.03))
	for y in [0.36, 2.45]: K.box(n, Vector3(1.73, 0.05, 0.16), yel, Vector3(cx, y, 0.05))
	var y := 2.395
	for g in 4:
		var hd := K.label(n, "%s %d~%d" % [D.GR[g], D.FIRST[g] + 1, D.FIRST[g + 1]], 0.05, D.GC[g].lightened(0.3), Vector3(cx - 0.77, y, 0.03))
		hd.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		y -= 0.1
		for c in range(D.FIRST[g], D.FIRST[g + 1]):
			var k: int = c - D.FIRST[g]
			var at := Vector3(cx - 0.6975 + (k % 10) * 0.155, y - (k / 10) * 0.145, 0.028)
			var m := Card.paint("tile_%d" % g, 0.0, 0.52, g)
			m.set_shader_parameter("size", Vector2(0.25, 0.25))
			var q := K.plane(n, Vector2(0.136, 0.136), m, at)
			q.set_meta("c", c)
			album.append(q)
			nums.append(K.label(n, str(c + 1), 0.07, [Color("3a3c46"), Color.WHITE, Color.WHITE, Color("ffe98a")][g], at + Vector3(0, 0.006, 0.004)))
			if g:
				nums[c].outline_size = 14
				nums[c].outline_modulate = [Color.BLACK, Color("0b2f78"), Color("4a007e"), Color("2a1400")][g]
			var l := K.label(n, "", 0.045, Color("fff7d0"), at + Vector3(0.042, -0.046, 0.006))
			l.outline_size = 22
			l.outline_modulate = Color("15204a")
			counts.append(l)
			K.spot(n, "card", Vector3(0.15, 0.142, 0.04), at).set_meta("i", c)
		y -= ((D.FIRST[g + 1] - D.FIRST[g]) / 10 - 1) * 0.145 + 0.1
	# 족보
	var hx := 0.98
	K.box(n, Vector3(1.86, 1.42, 0.04), K.tex("yellow", 0.8, 0.0, 0.7), Vector3(hx, 1.75, 0))
	K.box(n, Vector3(1.8, 1.36, 0.05), K.tex("paper", 1.0, 0.0, 0.95, Color(0.62, 0.62, 0.62)), Vector3(hx, 1.75, 0))
	K.label(n, "족보", 0.12, Color("b81f14"), Vector3(hx - 0.7, 2.345, 0.03))
	K.label(n, "카드를 내면 상금! 낸 카드는 사라져요", 0.06, Color("15204a"), Vector3(hx + 0.2, 2.34, 0.03))
	for i in D.HANDS.size():
		var h: Dictionary = D.HANDS[i]
		var hy := 2.175 - i * 0.174
		K.box(n, Vector3(1.74, 0.006, 0.004), K.flat(Color(0.35, 0.3, 0.2)), Vector3(hx, hy + 0.087, 0.027))
		var nm := K.label(n, h.n, 0.075, Color("15204a"), Vector3(hx - 0.86, hy, 0.03))
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var icons := []
		for k in 3 if h.has("same") else 4:
			icons.append(K.plane(n, Vector2(0.107, 0.15), Card.face(0), Vector3(hx - 0.06 + k * 0.125, hy, 0.03)))
		var b := K.box(n, Vector3(0.36, 0.13, 0.03), K.flat(Color("15204a")), Vector3(hx + 0.69, hy, 0.03))
		var pay := K.label(n, "", 0.072, Color.WHITE, Vector3(hx + 0.69, hy, 0.05))
		K.spot(n, "hand", Vector3(1.78, 0.168, 0.06), Vector3(hx, hy, 0.02)).set_meta("i", i)
		posters.append({icons = icons, button = b, pay = pay})
	# 주머니: 꽂은 카드 다섯 칸
	K.box(n, Vector3(1.86, 0.62, 0.04), yel, Vector3(hx, 0.68, 0))
	K.box(n, Vector3(1.8, 0.56, 0.05), K.flat(Color("7c1f16"), 0, 0.85), Vector3(hx, 0.68, 0))
	pocket_text = K.label(n, "", 0.058, Color("fff2c0"), Vector3(hx, 0.915, 0.03))
	for i in D.SLOTS:
		var at := Vector3(hx - 0.7 + i * 0.35, 0.635, 0.032)
		K.box(n, Vector3(0.3, 0.44, 0.01), K.flat(Color("3a0c08"), 0, 0.9), at - Vector3(0, 0, 0.005))
		var q := K.plane(n, Vector2(0.29, 0.406), Card.face(0), at + Vector3(0, 0, 0.006))
		pockets.append([q, K.label(n, "빈칸", 0.06, Color("a8695c"), at + Vector3(0, 0, 0.006))])
		K.spot(n, "pin", Vector3(0.33, 0.46, 0.05), at).set_meta("i", i)


func _tools() -> void:
	var n := Node3D.new()
	n.position = Vector3(HALF - 0.05, 0, 1.45)
	n.rotation_degrees.y = -90
	add_child(n)
	var yel := K.tex("yellow", 1.2, 0.0, 0.6)
	var cx := -0.92
	K.box(n, Vector3(1.86, 1.72, 0.04), K.tex("blue", 1.0, 0, 0.8, Color(0.8, 0.95, 1.5)), Vector3(cx, 1.22, 0.0))
	for x in [-0.93, 0.0, 0.93]: K.box(n, Vector3(0.05, 1.74, 0.36), yel, Vector3(cx + x, 1.22, 0.17))
	for y in [0.38, 1.21, 2.07]: K.box(n, Vector3(1.9, 0.05, 0.38), yel, Vector3(cx, y, 0.18))
	_awning(n, 1.95, Vector3(cx, 2.17, 0.12), 0.32)
	_plate(n, "써치 도구", Vector2(0.9, 0.22), Vector3(cx, 2.38, 0.2), 0.15, Color("fffdf4"), Color("d3281c"))
	for i in 4:
		var d: Dictionary = D.TOOLS[i]
		var at := Vector3(cx - 0.465 + (i % 2) * 0.93, 1.66 - (i / 2) * 0.83, 0.17)
		var tag := _plate(n, d.n, Vector2(0.84, 0.19), Vector3(at.x, at.y - 0.34, 0.37), 0.075)
		tag.position.y += 0.042
		var price := K.label(n, "", 0.078, Color("c9281d"), Vector3(at.x, at.y - 0.383, 0.382))
		var m := Node3D.new()
		m.position = at + Vector3(0, -0.02, 0.05)
		m.scale = Vector3.ONE * 1.7
		n.add_child(m)
		gadget(m, d.id)
		if d.id != "scale": m.rotation_degrees = Vector3(18, 0, -24)
		else: m.position.y -= 0.12
		K.spot(n, "shop", Vector3(0.88, 0.82, 0.3), at + Vector3(0, -0.06, 0.1)).set_meta("i", d.id)
		tool_slots[d.id] = {model = m, price = price}
	# 써치 수첩
	var hx := 0.98
	K.box(n, Vector3(1.74, 1.5, 0.05), K.flat(Color("7c1f16"), 0, 0.8), Vector3(hx, 1.35, 0))
	K.box(n, Vector3(1.66, 1.42, 0.07), K.tex("paper", 1.0, 0.0, 0.95, Color(0.66, 0.66, 0.66)), Vector3(hx, 1.35, 0))
	for i in 12: # 수첩 고리
		K.cyl(n, 0.018, 0.12, K.flat(Color(0.7, 0.72, 0.75), 0.8, 0.3), Vector3(hx - 0.72 + i * 0.131, 2.07, 0.03), Vector3(20, 0, 0))
	K.label(n, "써치 수첩", 0.13, Color("15204a"), Vector3(hx - 0.5, 1.93, 0.04))
	K.label(n, "뜯은 팩 중 초레어, 대박이 나온 수", 0.058, Color("4b5170"), Vector3(hx + 0.32, 1.92, 0.04))
	for i in 4:
		K.label(n, ["띠 위", "띠 아래", "별 왼쪽", "별 오른쪽"][i], 0.068, Color("15204a"), Vector3(hx - 0.42 + i * 0.37, 1.74, 0.04))
	for l in 3:
		var y := 1.5 - l * 0.28
		K.box(n, Vector3(1.56, 0.006, 0.004), K.flat(Color(0.3, 0.3, 0.45)), Vector3(hx, y + 0.145, 0.037))
		K.box(n, Vector3(0.24, 0.2, 0.01), K.flat(D.PC[l] * 0.75), Vector3(hx - 0.68, y, 0.037))
		K.label(n, "%d장" % D.LINES[l].cards, 0.072, Color.WHITE, Vector3(hx - 0.68, y, 0.045))
		for f in 2: for v in 2:
			var x := hx - 0.42 + (f * 2 + v) * 0.37
			var a := K.label(n, "", 0.085, Color("15204a"), Vector3(x, y + 0.035, 0.04))
			var b := K.label(n, "", 0.056, Color("4b5170"), Vector3(x, y - 0.055, 0.04))
			notes["%d%d%d" % [l, f, v]] = [a, b]
	K.label(n, "팩 종류마다 좋은 팩에 잘 나타나는 인쇄 버릇이 하나씩 있어요", 0.056, Color("b81f14"), Vector3(hx, 0.72, 0.04))
	# 외상 쪽지
	owe_note.position = Vector3(hx, 0.42, 0.05)
	n.add_child(owe_note)
	owe_text = _plate(owe_note, "", Vector2(1.2, 0.2), Vector3.ZERO, 0.1, Color("ffc928"), Color("b81f14"))
	K.spot(owe_note, "owe", Vector3(1.2, 0.2, 0.05), Vector3.ZERO)


## 손에 쥐는 도구의 모양. 상점과 테이블이 함께 쓴다
static func gadget(p: Node3D, id: String) -> void:
	var steel := K.flat(Color(0.72, 0.74, 0.78), 0.8, 0.3)
	var dark := K.flat(Color(0.05, 0.06, 0.09), 0.2, 0.5)
	match id:
		"loupe":
			var tm := TorusMesh.new()
			tm.inner_radius = 0.085
			tm.outer_radius = 0.102
			tm.rings = 28
			K.mesh(p, tm, K.flat(Color("c9281d"), 0.3, 0.3), Vector3(0, 0.05, 0), Vector3(90, 0, 0))
			K.cyl(p, 0.014, 0.16, K.tex("wood", 4.0), Vector3(0, -0.13, 0))
			K.cyl(p, 0.017, 0.03, steel, Vector3(0, -0.055, 0))
			K.cyl(p, 0.086, 0.004, K.glass(Color(0.7, 0.9, 1.0, 0.16)), Vector3(0, 0.05, 0), Vector3(90, 0, 0), -1, 28).name = "Glass"
		"scale":
			K.box(p, Vector3(0.26, 0.045, 0.22), dark, Vector3(0, 0.0225, 0))
			K.box(p, Vector3(0.22, 0.01, 0.13), steel, Vector3(0, 0.052, -0.035))
			K.box(p, Vector3(0.13, 0.008, 0.045), K.flat(Color(0.02, 0.07, 0.04)), Vector3(-0.03, 0.046, 0.075), Vector3(25, 0, 0))
			var l := K.label(p, "0.00", 0.045, Color(0.4, 1.0, 0.55), Vector3(-0.03, 0.053, 0.078), Vector3(-65, 0, 0), 1.6)
			l.name = "Read"
			for x in [0.065, 0.095]: K.cyl(p, 0.009, 0.008, K.flat(Color("ffc928")), Vector3(x, 0.048, 0.075))
		"metal":
			K.cyl(p, 0.085, 0.022, K.flat(Color("ffc928") * 0.8, 0.1, 0.5), Vector3(0, 0.08, 0), Vector3(90, 0, 0), -1, 22)
			K.cyl(p, 0.055, 0.026, dark, Vector3(0, 0.08, 0), Vector3(90, 0, 0), -1, 22)
			K.box(p, Vector3(0.035, 0.17, 0.028), dark, Vector3(0, -0.08, 0))
			K.ball(p, 0.016, K.glow(Color(1, 0.1, 0.05), 0.15), Vector3(0, -0.035, 0.018)).name = "Led"
		"light":
			K.cyl(p, 0.024, 0.15, dark, Vector3(0, -0.07, 0), Vector3.ZERO, -1, 14)
			K.cyl(p, 0.026, 0.055, dark, Vector3(0, 0.03, 0), Vector3.ZERO, 0.046, 16)
			K.cyl(p, 0.048, 0.02, steel, Vector3(0, 0.065, 0), Vector3.ZERO, -1, 16)
			K.cyl(p, 0.04, 0.004, K.glow(Color(0.85, 0.95, 1.0), 1.1), Vector3(0, 0.077, 0), Vector3.ZERO, -1, 16)
			K.box(p, Vector3(0.014, 0.025, 0.01), K.flat(Color("c9281d")), Vector3(0, -0.02, 0.026))
		"stamp":
			K.cyl(p, 0.03, 0.09, K.tex("wood", 4.0), Vector3(0, 0.04, 0), Vector3.ZERO, 0.02, 14)
			K.ball(p, 0.035, K.tex("wood", 4.0), Vector3(0, 0.1, 0), Vector3.ONE, 14)
			K.box(p, Vector3(0.13, 0.03, 0.08), K.flat(Color("c9281d"), 0, 0.6), Vector3(0, -0.015, 0))


func _lights() -> void:
	lamp.position = Vector3(0, TOP, 0.05)
	add_child(lamp)
	K.cyl(lamp, 0.012, 0.3, K.flat(Color(0.05, 0.05, 0.05)), Vector3(0, -0.15, 0), Vector3.ZERO, -1, 5)
	K.cyl(lamp, 0.27, 0.17, K.tex("red", 2.0, 0.2, 0.6), Vector3(0, -0.33, 0), Vector3.ZERO, 0.06, 18)
	bulb = K.ball(lamp, 0.06, K.glow(Color(1.0, 0.85, 0.6), 8.0), Vector3(0, -0.41, 0))
	lamp_light.position = Vector3(0, -0.4, 0)
	lamp_light.rotation_degrees.x = -90
	lamp_light.spot_range = 5.0
	lamp_light.spot_angle = 60
	lamp_light.spot_angle_attenuation = 0.7
	lamp_light.light_color = Color(1.0, 0.86, 0.66)
	lamp_light.light_specular = 0.1
	lamp_light.shadow_enabled = true
	lamp_light.shadow_bias = 0.03
	lamp_light.shadow_blur = 1.5
	lamp_light.light_volumetric_fog_energy = 1.2
	lamp.add_child(lamp_light)
	lamp_glow.position = Vector3(0, -0.7, 0)
	lamp_glow.omni_range = 3.4
	lamp_glow.light_energy = 0.25
	lamp_glow.light_specular = 0.1
	lamp_glow.light_color = lamp_light.light_color
	lamp.add_child(lamp_glow)
	# 진열대 안의 등
	for q in [[Vector3(-1.0, 2.2, FRONT + 0.58), 2.5], [Vector3(0.1, 2.2, FRONT + 0.58), 2.5], [Vector3(1.15, 2.15, FRONT + 0.5), 1.9]]:
		var l := OmniLight3D.new()
		l.position = q[0] + Vector3(0, -0.42 + DROP, 0)
		l.light_specular = 0.35
		l.light_color = Color(1.0, 0.9, 0.74)
		l.light_energy = q[1] * 0.32
		l.omni_range = 1.9
		l.light_volumetric_fog_energy = 0.3
		add_child(l)
		inner.append(l)
	# 양옆 벽을 비추는 등
	for x in [-1, 1]:
		for z in [0.5, 2.4]:
			var s := SpotLight3D.new()
			s.position = Vector3(x * 0.9, 2.65, z)
			s.look_at_from_position(s.position, Vector3(x * HALF, 1.25, z))
			s.light_color = Color(1.0, 0.91, 0.76)
			s.light_energy = 3.4
			s.spot_range = 4.0
			s.spot_angle = 44
			s.shadow_enabled = true
			s.shadow_blur = 1.4
			s.light_volumetric_fog_energy = 0.3
			add_child(s)
			wall_lights.append(s)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.012, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.62, 1.0)
	env.ambient_light_energy = 0.34
	env.ssao_enabled = true
	env.ssao_radius = 0.35
	env.ssao_intensity = 2.2
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.018
	env.volumetric_fog_length = 7.0
	env.volumetric_fog_ambient_inject = 0.0
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.15
	env.glow_intensity = 0.5
	env.glow_bloom = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.tonemap_exposure = 1.2
	var w := WorldEnvironment.new()
	w.environment = env
	add_child(w)


func _process(dt: float) -> void:
	t += dt
	kick = maxf(0.0, kick - dt * 0.6)
	var sw := sin(t * 1.1) * 0.012 + sin(t * 5.0) * 0.14 * kick
	lamp.rotation = Vector3(sw * 0.5, 0, sw)
	lamp_light.light_energy = 2.3 * (1.0 - dim)
	lamp_glow.light_energy = 0.25 * (1.0 - dim)
	for i in inner.size(): inner[i].light_energy = [0.8, 0.8, 0.6][i] * (1.0 - dim * 0.85)
	env.ambient_light_energy = lerpf(0.34, 0.62, fever) * (1.0 - dim * 0.7)
	fever = move_toward(fever, 1.0 if fever_on else 0.0, dt * 2.0)
	var beat := 0.5 + 0.5 * sin(t * 3.0) # 피버: 방이 천천히 붉은빛과 보랏빛으로 물든다
	env.ambient_light_color = Color(0.5, 0.62, 1.0).lerp(Color(1.0, 0.16, 0.42).lerp(Color(0.85, 0.2, 1.0), beat), fever)
	for l in inner: l.light_color = Color(1.0, 0.9, 0.74).lerp(Color(1.0, 0.5, 0.25), fever)
	for i in row_mult.size(): row_mult[i].scale = Vector3.ONE * (1.0 + (0.08 * sin(t * 6.0) if row_plate[i].get_meta("hot", false) else 0.0))
	shutter.visible = shut > 0.01
	shutter.scale.y = maxf(0.02, shut)
	shutter.position.y = 2.37 - 0.8 * shut


## 상태에 맞춰 글씨와 카드첩, 족보, 수첩을 다시 그린다
func refresh(game: RefCounted) -> void:
	var s: Dictionary = game.s
	hot_text.text = "%d, %d" % [s.hot, s.hot + 5]
	box_name.text = "새 상자 %s" % D.won(game.box_cost())
	var lose := []
	for l in 3:
		var hot: bool = s.fever[l] > 0
		row_mult[l].text = "피버 %d팩" % s.fever[l] if hot else D.times(s.mult[l])
		row_mult[l].modulate = Color("ffffff") if hot else Color("ffe08a") if s.mult[l] > 1 else Color(1, 0.95, 0.85, 1) * 0.75
		row_plate[l].set_meta("hot", hot)
		row_plate[l].material_override = K.glow(Color(1.0, 0.2, 0.45), 0.9) if hot else K.flat(D.PC[l] * 0.9, 0, 0.8)
		if s.mult[l] > 1 and (hot or not game.has(D.KEEP)): lose.append(D.times(s.mult[l]))
	bus_text.text = D.won(game.bus_cost()) if game.bus_cost() else "무료"
	bus_lose.text = "%s 잃어요" % ", ".join(lose) if lose else ""
	for l in 3:
		var n := 0
		for j in D.ROW:
			var i: int = l * D.ROW + j
			for k in range(1, s.wall[i].left):
				var at := hang(i, k)
				stock[l * 2].multimesh.set_instance_transform(n, at)
				stock[l * 2 + 1].multimesh.set_instance_transform(n, at * Transform3D(Basis(), Vector3(0, Pack.HOLE, 0)))
				n += 1
		for q in 2: stock[l * 2 + q].multimesh.visible_instance_count = n
	sold_out.visible = game.shelf().is_empty()
	for c in D.N:
		var yes: bool = s.inv[c] > 0
		album[c].material_override.set_shader_parameter("off", 0.0 if yes else 1.0)
		nums[c].modulate = [Color("3a3c46"), Color.WHITE, Color.WHITE, Color("ffe98a")][D.gr(c)] if yes else Color("5a6590")
		nums[c].outline_size = 14 if yes and D.gr(c) else 0
		counts[c].text = "꽂음" if c in s.pin else "x%d" % s.inv[c] if s.inv[c] > 1 else ""
	pocket_text.text = "주머니 %d / %d   효과가 적힌 카드를 꽂아 두세요%s" % [s.pin.size(), D.SLOTS, " (안 뜯은 팩이 없을 때)" if s.packs.size() else ""]
	for i in D.SLOTS:
		var on: bool = i < s.pin.size()
		pockets[i][0].visible = on
		pockets[i][1].visible = not on
		if on: pockets[i][0].material_override = Card.face(s.pin[i])
	for i in posters.size():
		var h: Dictionary = D.HANDS[i]
		var p: Dictionary = posters[i]
		var any: bool = game.hand_take(i).size() > 0
		var spare := D.hand_cards(h, s.inv, true).size() > 0
		var see := D.hand_show(h, game.spare_inv())
		for k in p.icons.size():
			p.icons[k].material_override = Card.paint("card_%d" % see[k][0], 0.0, 0.5 if see[k][1] else 0.12, D.gr(see[k][0]) if see[k][1] else 0)
		p.button.material_override = K.flat(Color("c9281d") if spare else Color("d99a10") if any else Color("8a8574") * 0.6)
		p.pay.text = D.won(game.hand_pay(i))
		p.pay.modulate = Color.WHITE if any else Color("d8d2bd")
	for id in tool_slots:
		var q: Dictionary = tool_slots[id]
		q.model.visible = not s.tools.has(id)
		q.price.text = "샀어요" if s.tools.has(id) else D.won(D.tool(id).cost)
		q.price.modulate = Color("6b6a60") if s.tools.has(id) or s.m < D.tool(id).cost else Color("c9281d")
	for k in notes:
		var v: Array = s.note.get(k, [0, 0])
		notes[k][0].text = "%d%%" % roundi(v[1] * 100.0 / v[0]) if v[0] else "-"
		notes[k][1].text = "%d팩 중 %d" % v if v[0] else ""
	owe_note.visible = s.owe > 0
	owe_text.text = "외상 %s 갚기" % D.won(s.owe)
