extends MultiMeshInstance3D
## 팩 여러 개를 한 번에 그린다. 날마다 begin, put, done 순서로 채운다

const W := 0.26
const H := 0.4
const CUT := 0.125 ## 뜯는 선 (위에서부터)
const S := preload("res://scripts/settings.gd")
static var _mat: ShaderMaterial
var n := 0


static func _sheet(st: SurfaceTool, v0: float, v1: float, rows: int, cols: int, front: bool, strip: float, base: int) -> int:
	var sg := 1.0 if front else -1.0
	for j in rows + 1:
		for i in cols + 1:
			var u := float(i) / cols
			var v := lerpf(v0, v1, float(j) / rows)
			var k := clampf((v - 0.1) / 0.8, 0.0, 1.0)
			var z := 0.02 * pow(maxf(0.0, 1.0 - pow(absf(2 * u - 1), 3.0)), 0.6) * pow(maxf(0.0, sin(k * PI)), 0.5) + 0.0012
			var y := H / 2 - v * H
			if (v < 0.001 or v > 0.999) and i % 2: y += -0.006 if v < 0.5 else 0.006 # 톱니 끝
			st.set_uv(Vector2(u if front else 3 - u, v))
			st.set_uv2(Vector2(strip, 0))
			st.add_vertex(Vector3((u - 0.5) * W, y, z * sg))
	for j in rows:
		for i in cols:
			var a := base + j * (cols + 1) + i
			var q := [a, a + 1, a + cols + 1, a + 1, a + cols + 2, a + cols + 1]
			if not front: q.reverse()
			for x in q: st.add_index(x)
	return base + (rows + 1) * (cols + 1)


static func shape(cols: int, rows: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b := 0
	for front in [true, false]:
		b = _sheet(st, 0, CUT, 2, cols, front, 1.0, b)
		b = _sheet(st, CUT, 1, rows, cols, front, 0.0, b)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func setup(most: int, cols: int, rows: int, shadow := true) -> void:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/pack.gdshader")
		_mat.set_shader_parameter("front", preload("res://art/pack.png"))
		_mat.set_shader_parameter("back", preload("res://art/pack_back.png"))
		_mat.set_shader_parameter("logo", preload("res://art/logo.png"))
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = shape(cols, rows)
	m.instance_count = most
	m.visible_instance_count = 0
	multimesh = m
	material_override = _mat
	custom_aabb = AABB(Vector3(-8, -3, -8), Vector3(16, 12, 16))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func begin() -> void: n = 0


func put(t: Transform3D, look: int, fold: float, hot := 0.0, tear := 0.0, ring := 0.0) -> void:
	if n >= multimesh.instance_count: return
	multimesh.set_instance_transform(n, t)
	multimesh.set_instance_custom_data(n, Color(look, fold, hot, tear))
	multimesh.set_instance_color(n, Color(ring, 0, 0))
	n += 1


func done() -> void: multimesh.visible_instance_count = n


## 장식으로 쓰는 팩의 겉모습도 진짜와 같은 비율로 섞는다
static func any_look() -> int:
	var sum := 0.0
	for l in S.LOOKS: sum += S.all(l)[0]
	var r := randf() * sum
	for i in 5:
		r -= S.all(S.LOOKS[i])[0]
		if r < 0: return i
	return 0
