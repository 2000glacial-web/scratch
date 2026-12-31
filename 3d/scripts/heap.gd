extends Node3D
## 돈통(moneybox.gd)에서 넘친 돈더미. 돈이 통에 다 들어가면 언덕은 없다. 속은 언덕 하나로 채우고 겉에만 진짜 돈을 덮는다. 겉의 돈은 움직이지 않는 그림이라 수천 개를 얹어도 가볍다.
## 넘친 돈이 많을수록 언덕이 벽을 타고 올라가고 바닥을 덮는다. 크게 보이는 돈을 끌어다 기계에 넣는다

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const SPOTS: Array[int] = [4200, 1500, 1400, 1400, 1700] ## 모양마다 겉에 얹을 자리 수
const EACH := 5 ## 모양마다 크게 보여 주는 돈의 수
const Box := preload("res://scripts/moneybox.gd")
const LAST := 4000.0 ## 이만큼 넘치면 가장 큰 언덕 (돈의 개수)
const EDGE := -2.35 ## 돈이 적을 때 모으는 선

var box := Box.new()
var over: Array[int] = [0, 0, 0, 0, 0] ## 통에서 넘친 돈
var meshes := [] ## 모양마다의 그물 (money.gd와 같은 것)
var skins: Array[ShaderMaterial] = []
var hill_mat := ShaderMaterial.new()
var hill: MeshInstance3D
var layers_: Array[MultiMesh] = []
var picks: Array[MeshInstance3D] = [] ## 집을 수 있는 큰 돈: 모양 k의 i번째는 k * EACH + i
var order: Array[int] = []
var a := 0.0 ## 언덕의 크기 0~1
var few := 1.0
var c := Box.AT
var r := Vector2(0.78, 0.66)
var h := 0.1
var slump := 0.0
var shake := 0.0
var sorted := 0.0
var bands: Array[float] = [0, 1, 1, 1, 1, 1]
var movers: Array[Dictionary] = [] ## 무너지거나 문으로 빨려 가는 돈: {k, way, t, T}
var moving: Array[MultiMesh] = []
var shelf: Array[MultiMeshInstance3D] = []
var drip := 0.0
var amount := 1.0 ## 돈의 양 설정


func setup(list: Array, looks: Array) -> void:
	meshes = list
	add_child(box)
	box.setup(list)
	var g := RandomNumberGenerator.new()
	g.seed = 11
	for k in 5:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/heap.gdshader")
		for q in looks[k]:
			m.set_shader_parameter(q, looks[k][q])
		skins.append(m)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = meshes[k]
		mm.instance_count = SPOTS[k]
		for i in SPOTS[k]:
			# 가장 큰 언덕의 타원 안에 고르게. 카메라에서 안 보이는 벽 속은 뺀다
			var p := Vector2.ZERO
			while true:
				p = Vector2(g.randf_range(-3.72, 0.35), g.randf_range(-3.35, -0.25))
				if ((p - Vector2(-3.6, -2.1)) / Vector2(3.95, 1.85)).length() < 1.0:
					break
			var tilt := 0.38 if k == 0 else 0.22 if k == 1 else 0.3
			var b := Basis.from_euler(Vector3(g.randf_range(-tilt, tilt), g.randf() * TAU, g.randf_range(-tilt, tilt)))
			mm.set_instance_transform(i, Transform3D(b, Vector3(p.x, 0, p.y)))
			mm.set_instance_custom_data(i, Color(g.randf(), g.randf(), g.randf(), 0))
		layers_.append(mm)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-4, -0.1, -4), Vector3(5, 2, 4.2))
		add_child(mi)
		var fly := MultiMesh.new()
		fly.transform_format = MultiMesh.TRANSFORM_3D
		fly.mesh = meshes[k]
		fly.instance_count = 160
		fly.visible_instance_count = 0
		moving.append(fly)
		var fi := MultiMeshInstance3D.new()
		fi.multimesh = fly
		fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fi.custom_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 5, 11))
		add_child(fi)
	hill_mat.shader = preload("res://shaders/hill.gdshader")
	var pm := PlaneMesh.new()
	pm.size = Vector2(4.2, 3.4)
	pm.subdivide_width = 52
	pm.subdivide_depth = 42
	hill = K.mesh(self, pm, hill_mat, Vector3(-1.65, 0, -1.85))
	hill.custom_aabb = AABB(Vector3(-2.2, -0.2, -1.8), Vector3(4.4, 2, 3.6))
	for k in 5:
		for i in EACH:
			var p := MeshInstance3D.new()
			p.mesh = meshes[k]
			p.scale = Vector3.ONE * [1.7, 1.35, 1.4, 1.4, 1.5][k]
			add_child(p)
			picks.append(p)
	for i in 25: # 분류하기 전에 섞여 있는 차례
		order.append(i)
	for i in range(24, 0, -1):
		var j := g.randi() % (i + 1)
		var o := order[i]
		order[i] = order[j]
		order[j] = o
	# 돈이 넘치면 왼쪽 선반에도 쌓인다
	for y in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[0]
		mm.instance_count = 90
		for i in 90:
			var u := g.randf_range(-0.33, 0.33)
			var v := g.randf_range(-0.1, 0.1)
			var up := 0.1 * (1.0 - absf(u) * 2.6) * (1.0 - absf(v) * 6.0)
			mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(g.randf_range(-0.4, 0.4), g.randf() * 3, g.randf_range(-0.4, 0.4))), Vector3(u, 0.022 + maxf(0.0, up) * g.randf(), v)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = Vector3(-2.33, 0.78 + y * 0.42, -0.42)
		mi.rotation_degrees.y = 66
		mi.visible = false
		add_child(mi)
		shelf.append(mi)


## 언덕이 돈통을 덮었는지
func buried() -> bool:
	return height(Box.AT.x, Box.AT.y) > Box.FLOOR + Box.SIZE.y


## 언덕의 높이. shaders/heap.gdshaderinc와 같은 식
func height(x: float, z: float) -> float:
	var q := (Vector2(x, z) - c) / (r * (1.0 + 0.1 * slump))
	var s := 1.0 - q.length_squared()
	if s <= 0.0:
		return s * 0.4
	return h * (1.0 - 0.28 * slump) * s * (0.6 + 0.4 * s) * (1.0 + 0.16 * sin(x * 7.0 + z * 3.0) * sin(z * 6.0 - x * 2.0))


## 빗자루나 크레인이 이 선 너머로 밀면 모은 돈. 언덕이 커지면 오른쪽으로 넓어진다
func edge(z := -2.1) -> float:
	var q := (z - c.y) / r.y
	return maxf(EDGE, c.x + r.x * sqrt(maxf(0.0, 1.0 - q * q)) - 0.06)


static func size_of(n: int) -> float:
	return clampf(log(maxf(n, 1.0) / 60.0) / log(LAST / 60.0), 0.0, 1.0)


func set_amount(q: float) -> void:
	amount = q
	for k in 5:
		layers_[k].visible_instance_count = int(SPOTS[k] * q)


## have에 맞춰 언덕을 부드럽게 바꾼다. now면 바로
func draw(have: Array, sort: bool, dt: float, now := false) -> void:
	over = box.fill(have, sort)
	var n: int = over.reduce(func(q, v): return q + v, 0)
	var to := size_of(n)
	if not buried(): # 통이 묻히기 전에는 넘친 돈만 언덕에 보인다
		have = over
	var u := 1.0 if now else 1.0 - pow(0.08 if to < a else 0.25, dt)
	a = lerpf(a, to, u)
	if absf(a - to) < 0.0005:
		a = to
	var little := clampf(n / 60.0, 0.0, 1.0) if to <= 0.0 else 1.0 # 돈이 몇 개 없을 때는 바닥에 흩어진 만큼만
	few = lerpf(few, little, u)
	c = Box.AT.lerp(Vector2(-3.6, -2.1), minf(1.0, a * 2.5))
	r = Vector2(0.78 + 3.12 * pow(a, 1.25), 0.66 + 1.14 * a)
	h = (0.02 + 0.12 * few if a < 0.02 else 0.14 + 0.94 * pow(a, 0.85))
	slump = move_toward(slump, 0.0, dt * 0.55)
	shake = move_toward(shake, 0.0, dt * 1.4)
	sorted = 1.0 if sort else 0.0
	# 모양마다 차지하는 몫: 많을수록 넓게, 하나라도 있으면 조금은 보이게
	var w := have.map(func(v): return pow(v, 0.12 if sort else 0.35) if v > 0 else 0.0)
	var sum: float = w.reduce(func(q, v): return q + v, 0.0)
	var at := 0.0
	for k in 5:
		at += w[k] / sum if sum > 0 else 0.0
		bands[k + 1] = lerpf(bands[k + 1], at, u)
	hill.visible = few >= 0.95
	for m in skins + [hill_mat]:
		m.set_shader_parameter("hill", Vector4(c.x, c.y, r.x, r.y))
		m.set_shader_parameter("top", h)
		m.set_shader_parameter("slump", slump)
	for k in 5:
		skins[k].set_shader_parameter("band", Vector2(bands[k], bands[k + 1]))
		skins[k].set_shader_parameter("sorted", sorted)
		skins[k].set_shader_parameter("few", few)
		skins[k].set_shader_parameter("jitter", shake)
	for k in 5:
		for i in EACH:
			var p := picks[k * EACH + i]
			p.visible = i < have[k]
			if not p.visible:
				continue
			# 카메라 쪽 비탈에 늘어놓는다. 분류하면 모양끼리 한 줄로 모인다
			var j: int = k * EACH + i if sort else order[k * EACH + i]
			var ang := deg_to_rad(lerpf(-38.0, 78.0, (j / EACH + (0.5 if sort else 0.2 + 0.15 * (j % EACH))) / 5.0))
			var far := lerpf(0.42 if buried() else 0.74, 0.9, ((j % EACH) + 0.5) / EACH)
			var x := c.x + cos(ang) * far * r.x * (1.15 if few < 0.95 else 1.0)
			var z := c.y + sin(ang) * far * r.y * (1.15 if few < 0.95 else 1.0)
			p.position = Vector3(x, maxf(0.0, height(x, z)) + [0.018, 0.012, 0.03, 0.04, 0.06][k], z)
			var e := 0.03
			var nrm := Vector3(height(x - e, z) - height(x + e, z), 2 * e, height(x, z - e) - height(x, z + e)).normalized()
			p.quaternion = Quaternion(Vector3.UP, nrm) * Quaternion(Vector3.UP, 0.5 + sin(j * 7.0) * 0.5)
	for i in 4:
		shelf[i].visible = a > 0.86 + i * 0.03
	drip -= dt
	if a > 0.92 and drip <= 0: # 선반에서 흘러내린다
		drip = randf_range(0.12, 0.5)
		var s := shelf[randi() % 3]
		var from := s.to_global(Vector3(randf_range(-0.3, 0.3), 0.06, 0.12))
		var x := from.x - randf_range(0.1, 0.3)
		var z := from.z - randf_range(0.2, 0.5)
		_move(0 if randf() < 0.8 else 3, [from, from + Vector3(-0.08, -0.02, -0.12), Vector3(x, maxf(0.0, height(x, z)) + 0.03, z)], 0.6, 0.0)
	_step_movers(dt)


func _move(k: int, way: Array, time: float, wait: float) -> void:
	if movers.size() < 420:
		movers.append({k = k, way = way, t = -wait, T = time, s = randf() * 9.0})


func _step_movers(dt: float) -> void:
	var n: Array[int] = [0, 0, 0, 0, 0]
	for i in range(movers.size() - 1, -1, -1):
		var q := movers[i]
		q.t += dt
		if q.t >= q.T:
			movers.remove_at(i)
			continue
		if q.t < 0 or n[q.k] >= 160:
			continue
		var w: Array = q.way
		var u: float = q.t / q.T * (w.size() - 1)
		var j := mini(int(u), w.size() - 2)
		var p: Vector3
		if w.size() > 3: # 매끄럽게 굽은 길
			p = w[j].cubic_interpolate(w[j + 1], w[maxi(j - 1, 0)], w[mini(j + 2, w.size() - 1)], u - j)
		else:
			p = w[j].lerp(w[j + 1], pow(u - j, 1.6))
		moving[q.k].set_instance_transform(n[q.k], Transform3D(Basis.from_euler(Vector3(q.t * 9.0 + q.s, q.s, q.t * 7.0)), p))
		n[q.k] += 1
	for k in 5:
		moving[k].visible_instance_count = n[k]


## 지금 많이 보이는 모양 하나
func _some() -> int:
	var u := randf()
	for k in 5:
		if u < bands[k + 1]:
			return k
	return 0


## 언덕이 와르르 무너졌다가 다시 쌓인다. p는 0~1
func slide(p: float) -> void:
	if a < 0.05:
		return
	slump = maxf(slump, p)
	shake = maxf(shake, p)
	for i in int((14 + 70 * p) * sqrt(a) * amount) + 4:
		var ang := randf_range(-0.9, 1.4)
		var way := []
		for f in [0.15, 0.45, 0.7, 1.0]:
			var x: float = c.x + cos(ang) * f * r.x
			var z: float = c.y + sin(ang) * f * r.y
			way.append(Vector3(x, maxf(0.0, height(x, z)) + randf_range(0.03, 0.12), z))
		_move(_some(), way, randf_range(0.7, 1.3), randf() * 0.5)


## 자물쇠 값을 낼 때: 쌓인 돈이 강물처럼 탈출문으로 빨려 들어간다
func river(size: float) -> void:
	for i in int((60 + 340 * size) * maxf(0.35, amount)):
		var ang := randf_range(-1.0, 1.5)
		var f := randf_range(0.0, 0.9)
		var from := Vector3(c.x + cos(ang) * f * r.x, 0.05, c.y + sin(ang) * f * r.y)
		from.y += maxf(0.0, height(from.x, from.z))
		var o := Vector3(randf_range(-0.16, 0.16), randf_range(-0.14, 0.14), randf_range(-0.16, 0.16))
		_move(_some(), [from, Vector3(-1.1, 1.0, -1.9) + o * 1.6, Vector3(0.9, 1.35, -1.6) + o, Vector3(2.7, 1.5, -0.1) + o, Vector3(2.9, 1.35, 2.4) + o, Vector3(3.62, 1.1, 4.3) + o * 0.7], randf_range(2.3, 2.8), randf() * 1.5)


## 빛줄기(o에서 d로)가 언덕에 닿는 거리. 안 닿으면 -1
func hit(o: Vector3, d: Vector3) -> float:
	if few < 0.95:
		return -1.0
	var t := 1.2
	while t < 7.0:
		var p := o + d * t
		if p.y < 0.0:
			return -1.0
		if p.x < 0.5 and p.y < height(p.x, p.z):
			return t
		t += 0.04
	return -1.0


## 빛줄기에 가장 가까운 큰 돈의 모양. far보다 멀면 -1
func kind_at(o: Vector3, d: Vector3, far := 0.09) -> int:
	var best := -1
	for i in picks.size():
		if picks[i].visible:
			var v := picks[i].global_position - o
			var q := (v - d * v.dot(d)).length()
			if q < far:
				far = q
				best = i / EACH
	if not buried():
		var q := box.kind_at(o, d, far)
		if q[0] >= 0:
			return q[0]
	return best
