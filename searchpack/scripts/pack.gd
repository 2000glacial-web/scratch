extends Node3D
## 카드팩 한 개. 은박 봉투의 몸통과 윗부분이 따로 있어서 뜯으면 벌어진다

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const W := 0.26
const H := 0.4
const CUT := 0.125 ## 뜯는 선 (위에서부터)
const HOLE := H / 2 + 0.045 ## 팩 가운데에서 걸이 구멍까지
static var _mesh := []
static var _model := {}


## 블렌더로 만든 모형 (tools/models.py)
static func model(n: String) -> Mesh:
	if not _model.has(n):
		var root: Node = load("res://art/models/%s.glb" % n).instantiate()
		_model[n] = root.find_children("*", "MeshInstance3D", true, false)[0].mesh
		root.free()
	return _model[n]


static func header_mat(line: int) -> StandardMaterial3D:
	var k := "head%d" % line
	if not K._mat.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://art/head_%d.png" % line)
		m.albedo_color = Color(0.8, 0.8, 0.8)
		m.roughness = 0.3
		K._mat[k] = m
	return K._mat[k]


var p := {}
var to := Transform3D() ## 가야 할 자리. 날마다 부드럽게 따라간다
var wait := 0.0
var quick := 9.0
var spin := Vector2.ZERO
var mats: Array[ShaderMaterial] = []
var body := Node3D.new()
var strip := Node3D.new()
var tags: Array[Label3D] = []
var head: MeshInstance3D ## 걸이 종이. 사면 떼어 낸다
var spot: StaticBody3D
var jig := 0.0 ## 흔들림


static func _half(v0: float, v1: float, rows: int, front: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 26
	var sg := 1.0 if front else -1.0
	for j in rows + 1:
		for i in cols + 1:
			var u := float(i) / cols
			var v := lerpf(v0, v1, float(j) / rows)
			var k := clampf((v - 0.1) / 0.8, 0.0, 1.0)
			var z := 0.021 * pow(maxf(0.0, 1.0 - pow(absf(2 * u - 1), 3.0)), 0.6) * pow(maxf(0.0, sin(k * PI)), 0.5) + 0.0012
			var y := H / 2 - v * H
			if (v < 0.001 or v > 0.999) and i % 2: y += -0.007 if v < 0.5 else 0.007 # 톱니 끝
			st.set_uv(Vector2(u if front else 1 - u, v))
			st.add_vertex(Vector3((u - 0.5) * W, y, z * sg))
	for j in rows:
		for i in cols:
			var a := j * (cols + 1) + i
			var q := [a, a + 1, a + cols + 1, a + 1, a + cols + 2, a + cols + 1]
			if not front: q.reverse()
			for x in q: st.add_index(x)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _init(pack: Dictionary) -> void:
	p = pack
	if _mesh.is_empty():
		_mesh = [_half(CUT, 1, 14, true), _half(CUT, 1, 14, false), _half(0, CUT, 2, true), _half(0, CUT, 2, false)]
	add_child(body)
	add_child(strip)
	for i in 4:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/foil.gdshader")
		m.set_shader_parameter("tex", load("res://art/pack_%d%s.png" % [p.line, "%d%d" % p.f if i % 2 == 0 else "_back"]))
		m.set_shader_parameter("strip", 1.0 if i > 1 else 0.0)
		m.set_shader_parameter("seed", float(p.id % 977))
		mats.append(m)
		K.mesh(body if i < 2 else strip, _mesh[i], m, Vector3.ZERO)
	head = K.mesh(self, model("header"), header_mat(p.line), Vector3(0, HOLE, 0))
	spot = K.spot(self, "pack", Vector3(W, H, 0.05), Vector3.ZERO)
	spot.set_meta("pack", self)
	for i in 3:
		var l := K.label(self, "", 0.05, Color.WHITE, Vector3(0, -H / 2 - 0.035 - i * 0.055, 0.03))
		l.outline_size = 16
		l.outline_modulate = Color("0c1330")
		tags.append(l)


func setp(k: String, v: Variant) -> void:
	for m in mats: m.set_shader_parameter(k, v)


## 검사한 결과와 파는 값을 밑에 적는다
func refresh(own: bool, near: bool, price: int) -> void:
	var t := []
	head.visible = not own
	if own and not near: t.append([D.won(price), Color("ffe08a")])
	var a := ""
	if p.seen.has("loupe"): a = "띠 %s · 별 %s" % ["아래" if p.f[0] else "위", "오른쪽" if p.f[1] else "왼쪽"]
	if p.mark: a = "★ 당첨" if p.mark == 1 else "꽝"
	var b := "%.2fg" % D.weight(p) if p.seen.has("scale") else ""
	if a and not own: t.append([a, Color.WHITE])
	elif a: t.append([a.replace(" ", "").replace("·", " "), Color.WHITE])
	if p.seen.has("metal"): b += ("  " if b else "") + ("삑!" if D.beeps(p) else "조용")
	if p.seen.has("light"): b += ("  " if b else "") + D.GR[D.gr(p.cards[-1])]
	if b and a == "" and own: t.append(["", Color.WHITE])
	if b: t.append([b, Color("ff8a78") if p.seen.has("metal") and D.beeps(p) else Color("cfe0ff")])
	for i in 3:
		tags[i].text = t[i][0] if i < t.size() and not near else ""
		if i < t.size(): tags[i].modulate = t[i][1]
	setp("inside", D.GC[D.gr(p.cards[-1])] * 0.55 if p.seen.has("light") else Color.BLACK)


func go(dt: float) -> void:
	if wait > 0.0:
		wait -= dt
		return
	visible = true
	var k := 1.0 - exp(-dt * quick)
	var t := to
	jig = maxf(0.0, jig - dt * 3.0)
	if jig > 0: t.basis = t.basis * Basis(Vector3.BACK, sin(jig * 22.0) * 0.12 * jig)
	if spin != Vector2.ZERO: t.basis = t.basis * Basis(Vector3.UP, spin.x) * Basis(Vector3.RIGHT, spin.y)
	global_transform = global_transform.interpolate_with(t, k)


func jump() -> void:
	global_transform = to
