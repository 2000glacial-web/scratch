extends Node3D
## 왼쪽의 돈 창고. 돈통에서 넘친 돈이 산처럼 쌓인다. 돈이 적을 때는 개수 그대로 놓고, 많아지면 속은 언덕으로 채우고 겉에만 진짜 돈을 덮는다
## 안 보는 동안 늘어난 만큼은 창고를 볼 때 위에서 쏟아지며 자란다

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const CAM := Vector3(-4.55, 1.05, 1.0) ## 창고를 볼 때의 눈 자리
const PITCH := 15.0
const NEAR := Vector2(-7.4, 0.5) ## 처음 쌓이는 곳
const FAR := Vector2(-11.6, -1.5) ## 가장 큰 산의 가운데
const SPOTS := 17000 ## 겉에 얹을 자리 수
const EXACT := 200 ## 이만큼까지는 개수 그대로 보인다
const SCALE: Array[float] = [2.2, 1.55, 1.5, 1.6, 1.9]
const THICK: Array[float] = [0.03, 0.013, 0.06, 0.088, 0.15]
const TOP := 10.0
## 넘친 돈의 값어치와 산의 크기
const GROW := [[2e3, 0.16], [2e4, 0.24], [1e5, 0.34], [1e6, 0.44], [1e7, 0.6], [1e8, 0.82], [4e8, 1.0], [2e9, 1.12]]

var on := false ## 지금 보고 있는지
var size := 0.0
var goal := 0.0
var n := 0 ## 창고에 있는 돈의 개수
var count: Array = [0, 0, 0, 0, 0]
var c := NEAR
var slump := 0.0
var shake := 0.0
var amount := 1.0
var bands: Array[float] = [0, 0, 0, 0, 0, 0]
var drawn := []
var mixed := PackedFloat32Array()
var ranked := PackedFloat32Array() ## 분류했을 때: 왼쪽부터 모양끼리
var skins: Array[ShaderMaterial] = []
var hill_mat := ShaderMaterial.new()
var hill: MeshInstance3D
var layers_: Array[MultiMesh] = []
var loose: Array[MultiMesh] = [] ## 적을 때의 돈
var moving: Array[MultiMesh] = []
var movers: Array[Dictionary] = []
var pour := 0.0 ## 앞으로 쏟을 돈


func setup(meshes: Array, looks: Array) -> void:
	_spots()
	var all := AABB(Vector3(-22, -1, -10), Vector3(20, 13, 20))
	for k in 5:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/heap.gdshader")
		for q in looks[k]:
			m.set_shader_parameter(q, looks[k][q])
		skins.append(m)
		for list in [layers_, loose, moving]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = list == layers_
			mm.mesh = meshes[k]
			if list != layers_:
				mm.instance_count = EXACT if list == loose else 220
				mm.visible_instance_count = 0
			list.append(mm)
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.custom_aabb = all
			if list == layers_:
				mi.material_override = m
			if list != loose:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
	hill_mat.shader = preload("res://shaders/hill.gdshader")
	var pm := PlaneMesh.new()
	pm.size = Vector2(14, 15)
	pm.subdivide_width = 90
	pm.subdivide_depth = 96
	hill = K.mesh(self, pm, hill_mat, Vector3(-11.5, 0, -1.2))
	hill.custom_aabb = AABB(Vector3(-7, -0.5, -7.5), Vector3(14, 9, 15))
	_place()
	visible = false


## 겉에 얹을 자리. 카메라에서 안 보이는 산 뒤쪽은 뺀다. 섞인 차례와 왼쪽부터의 차례를 미리 만들어 두고 잘라 쓴다
func _spots() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 11
	var rows := []
	while rows.size() < SPOTS:
		var x := g.randf_range(-13.2, -5.4)
		var z := g.randf_range(-9.0, 4.6)
		c = FAR
		size = 1.12
		if height(x, z) < 0.0 and Vector2(x, z).distance_to(NEAR) > 1.9:
			continue
		var b := Basis.from_euler(Vector3(g.randf_range(-0.42, 0.42), g.randf() * TAU, g.randf_range(-0.42, 0.42)))
		rows.append([z + g.randf_range(-0.25, 0.25), PackedFloat32Array([b.x.x, b.y.x, b.z.x, x, b.x.y, b.y.y, b.z.y, 0, b.x.z, b.y.z, b.z.z, z, g.randf(), g.randf(), g.randf(), 0])])
	size = 0.0
	for r in rows:
		mixed.append_array(r[1])
	rows.sort_custom(func(p, q): return p[0] > q[0])
	for r in rows:
		ranked.append_array(r[1])


func _cone(q: Vector2, at: Vector2, r: float, h: float) -> float:
	var s := 1.0 - (sqrt(q.distance_squared_to(at) + 0.12) - 0.2) / r
	return h * (s * (0.8 + 0.2 * s) if s > 0.0 else s * 0.8)


## 산의 높이. shaders/mount.gdshaderinc와 같은 식
func height(x: float, z: float) -> float:
	var s := maxf(size, 0.01)
	var q := (Vector2(x, z) - c) / s
	var h := maxf(maxf(_cone(q, Vector2.ZERO, 5.4 + 0.5 * slump, 6.9 - 0.9 * slump), _cone(q, Vector2(0.3, -3.1), 4.3, 4.7)), maxf(_cone(q, Vector2(1.0, 2.6), 3.4, 2.7), _cone(q, Vector2(2.4, -0.9), 3.2, 3.1)))
	var bump := sin(x * 2.3 + z * 1.1) * sin(z * 2.9 - x * 0.7) * 0.6 + sin(x * 6.1 + z * 3.0) * sin(z * 5.3 - x * 2.0) * 0.25
	return h * s + bump * 0.2 * minf(1.0, s * 1.6)


static func size_of(have: Array) -> float:
	var m := 0
	var v := 0.0
	for k in 5:
		m += have[k]
		v += have[k] * D.MONEY[k]
	if m <= EXACT:
		return 0.0
	var s: float = GROW[-1][1]
	if v <= GROW[0][0]:
		s = GROW[0][1]
	else:
		for i in GROW.size() - 1:
			if v < GROW[i + 1][0]:
				s = lerpf(GROW[i][1], GROW[i + 1][1], log(v / GROW[i][0]) / log(GROW[i + 1][0] / GROW[i][0]))
				break
	return lerpf(GROW[0][1], s, smoothstep(EXACT, 1000, m))


func fill(have: Array, sort: bool, dt: float, now: bool) -> void:
	goal = size_of(have)
	var m: int = have.reduce(func(q, v): return q + v, 0)
	if on and not now and m > n:
		pour = minf(pour + (m - n) * (1.0 if m < 400 else 0.35), 260.0)
	n = m
	if not on and not now: # 보러 올 때까지 마지막 본 모습으로 둔다
		return
	if have != count or now:
		count = have.duplicate()
		_scatter()
	var was := size
	if goal <= 0.0:
		size = 0.0 if now or size <= 0.17 else lerpf(size, 0.16, 1.0 - pow(0.1, dt))
	else:
		size = goal if now else lerpf(maxf(size, 0.15), goal, 1.0 - pow(0.42 if goal > size else 0.12, dt))
	if absf(size - goal) < 0.001:
		size = goal
	if size > was + 0.0002 and not now:
		pour = minf(pour + (size - was) * 900.0, 260.0)
	var w := count.map(func(v): return pow(v, 0.12 if sort else 0.4) if v > 0 else 0.0)
	var sum: float = w.reduce(func(q, v): return q + v, 0.0)
	var at := 0.0
	for k in 5:
		at += w[k] / sum if sum > 0 else 0.0
		bands[k + 1] = at if now or was <= 0.0 else lerpf(bands[k + 1], at, 1.0 - pow(0.2, dt))
	_deal(sort)
	slump = move_toward(slump, 0.0, dt * 0.55)
	shake = move_toward(shake, 0.0, dt * 1.4)
	_place()
	if now:
		pour = 0.0
	_rain(dt)
	_step(dt)


func _place() -> void:
	c = NEAR.lerp(FAR, clampf((size - 0.12) / 0.88, 0.0, 1.0))
	hill.visible = size > 0.0
	for m in skins + [hill_mat]:
		m.set_shader_parameter("mount", Vector3(c.x, c.y, maxf(size, 0.01)))
		m.set_shader_parameter("slump", slump)
	for m in skins:
		m.set_shader_parameter("jitter", shake)
	for k in 5:
		layers_[k].visible_instance_count = -1 if size > 0.0 else 0
		if size > 0.0:
			loose[k].visible_instance_count = 0


## 모양마다 몫만큼 자리를 잘라 준다
func _deal(sort: bool) -> void:
	var all := int(SPOTS * amount)
	var want := [sort, all]
	for k in 6:
		want.append(int(bands[k] * 160.0 + 0.5))
	if want == drawn or size <= 0.0:
		return
	drawn = want
	for k in 5:
		var from := int(want[k + 2] / 160.0 * all)
		var to := int(want[k + 3] / 160.0 * all)
		if count[k] > 0 and to == from:
			to = mini(from + 20, all)
		var rows := PackedFloat32Array()
		if sort and amount < 1.0: # 왼쪽부터의 차례에서는 고르게 솎아 낸다
			for i in range(from, to):
				var j := int(i / amount)
				rows.append_array(ranked.slice(j * 16, j * 16 + 16))
		else:
			rows = (ranked if sort else mixed).slice(from * 16, to * 16)
		layers_[k].instance_count = to - from
		if to > from:
			for i in range(to - from): # 모양마다 다른 크기
				for q in [0, 1, 2, 4, 5, 6, 8, 9, 10]:
					rows[i * 16 + q] *= SCALE[k]
			layers_[k].buffer = rows


## 돈이 적을 때: 바닥에 개수 그대로 쌓는다
func _scatter() -> void:
	for k in 5:
		loose[k].visible_instance_count = 0
	if n > EXACT or n == 0:
		return
	var level := {}
	var used: Array[int] = [0, 0, 0, 0, 0]
	var i := 0
	var wide := 0.085 * sqrt(n)
	for step in 200: # 모양을 골고루 섞는다
		for k in 5:
			if used[k] >= count[k]:
				continue
			var u := fposmod(i * 0.754877, 1.0)
			var a := i * 2.39996
			var p := NEAR + Vector2(cos(a), sin(a)) * wide * sqrt(u)
			var cell := Vector2i((p * 9.0).round())
			var y: float = level.get(cell, 0.0)
			level[cell] = y + THICK[k]
			var tilt := 0.0 if y == 0.0 else 0.25
			loose[k].set_instance_transform(used[k], Transform3D(Basis.from_euler(Vector3(sin(i * 3.1) * tilt, i * 1.7, cos(i * 2.3) * tilt)).scaled_local(Vector3.ONE * SCALE[k]), Vector3(p.x, y + THICK[k] / 2, p.y)))
			used[k] += 1
			i += 1
	for k in 5:
		loose[k].visible_instance_count = used[k]


func _some() -> int:
	if size <= 0.0:
		var have := []
		for k in 5:
			if count[k] > 0:
				have.append(k)
		return have.pick_random() if have else 0
	var u := randf()
	for k in 5:
		if u < bands[k + 1]:
			return k
	return 0


## 천장의 관에서 산꼭대기로 쏟아져 비탈을 굴러 내려온다
func _rain(dt: float) -> void:
	if pour <= 0.0:
		return
	var go := minf(pour, dt * (12.0 + pour * 0.9))
	pour -= go
	for i in int(go) + (1 if randf() < fposmod(go, 1.0) else 0):
		var from := Vector3(c.x + randf_range(-0.16, 0.16), TOP - 1.35, c.y + randf_range(-0.16, 0.16))
		var a := randf_range(-1.3, 1.5)
		var way := [from]
		var far := size * randf_range(1.2, 4.6) if size > 0.0 else 0.4
		for f in [0.05, 0.4, 0.75, 1.0]:
			var x: float = c.x + cos(a) * f * far
			var z: float = c.y + sin(a) * f * far
			way.append(Vector3(x, maxf(0.0, height(x, z) if size > 0.0 else 0.0) + randf_range(0.05, 0.16), z))
		_move(_some(), way, 1.3 + 0.7 * size + randf() * 0.4)


## 크게 터졌을 때: 산이 와르르 흘러내린다
func slide(p: float) -> void:
	if not on or size <= 0.0:
		return
	slump = maxf(slump, p)
	shake = maxf(shake, p)
	pour = minf(pour + 60.0 * p, 260.0)
	for i in int(70 * p * amount) + 10:
		var a := randf_range(-1.3, 1.5)
		var way := []
		for f in [0.6, 1.8, 3.0, 4.6]:
			var x: float = c.x + cos(a) * f * size
			var z: float = c.y + sin(a) * f * size
			way.append(Vector3(x, maxf(0.0, height(x, z)) + randf_range(0.06, 0.2), z))
		_move(_some(), way, randf_range(1.0, 1.9))


func _move(k: int, way: Array, time: float) -> void:
	if movers.size() < 260:
		movers.append({k = k, way = way, t = 0.0, T = time, s = randf() * 9.0})


func _step(dt: float) -> void:
	var m: Array[int] = [0, 0, 0, 0, 0]
	for i in range(movers.size() - 1, -1, -1):
		var q := movers[i]
		q.t += dt
		if q.t >= q.T:
			movers.remove_at(i)
			continue
		if m[q.k] >= 220:
			continue
		var w: Array = q.way
		var p: Vector3
		var u: float = q.t / q.T
		if w.size() == 5 and u < 0.45: # 곧게 떨어진다
			p = w[0].lerp(w[1], pow(u / 0.45, 1.8))
		else:
			var from := 1 if w.size() == 5 else 0
			var v := (u - 0.45) / 0.55 * 3.0 if from else u * 3.0
			var j := mini(int(v), 2)
			p = w[from + j].lerp(w[from + j + 1], v - j) + Vector3(0, absf(sin(v * PI)) * 0.12, 0)
		moving[q.k].set_instance_transform(m[q.k], Transform3D(Basis.from_euler(Vector3(q.t * 8.0 + q.s, q.s, q.t * 6.0)).scaled_local(Vector3.ONE * SCALE[q.k]), p))
		m[q.k] += 1
	for k in 5:
		moving[k].visible_instance_count = m[k]


# ───────── 창고 건물 ─────────
## 벽, 높은 창, 관, 그리고 크기를 견줄 물건들
func build() -> void:
	var s := Node3D.new()
	add_child(s)
	var gray := K.tex("gray", 0.35, 0.1, 0.9, Color(0.75, 0.78, 0.76))
	var rust := K.tex("rust", 0.6, 0.5, 0.8)
	var dark := K.tex("dark", 0.8, 0.5, 0.7)
	var wood := K.tex("wood", 1.0, 0.0, 0.8)
	var x0 := -3.8
	var x1 := -18.5
	var mid := (x0 + x1) / 2.0
	K.box(s, Vector3(x0 - x1, 0.2, 21), K.tex("gray", 0.25, 0.0, 0.8, Color(0.6, 0.58, 0.52)), Vector3(mid, -0.105, -1))
	K.box(s, Vector3(0.3, TOP, 21), gray, Vector3(x1, TOP / 2, -1))
	for z in [-11.5, 9.5]:
		K.box(s, Vector3(x0 - x1, TOP, 0.3), gray, Vector3(mid, TOP / 2, z))
	K.box(s, Vector3(x0 - x1, 0.2, 21), dark, Vector3(mid, TOP + 0.1, -1))
	for i in 5: # 기둥과 천장 들보
		var z := -10.0 + i * 4.6
		K.box(s, Vector3(0.35, TOP, 0.35), rust, Vector3(x1 + 0.3, TOP / 2, z))
		K.box(s, Vector3(x0 - x1, 0.35, 0.25), rust, Vector3(mid, TOP - 0.3, z))
	K.box(s, Vector3(0.1, 0.5, 21), K.tex("amber", 0.5, 0.2, 0.8, Color(0.7, 0.6, 0.4)), Vector3(x1 + 0.2, 0.25, -1)) # 벽 아래 노란 띠
	# 높은 창: 찬 바깥 빛
	var sky := K.glow(Color(0.62, 0.8, 0.95), 1.5)
	for z in [-7.7, -3.1, 1.5, 6.1]:
		K.box(s, Vector3(0.05, 1.5, 2.6), sky, Vector3(x1 + 0.18, 8.0, z))
		for q in 4:
			K.box(s, Vector3(0.08, 1.6, 0.06), dark, Vector3(x1 + 0.2, 8.0, z - 1.3 + q * 0.87))
		K.box(s, Vector3(0.08, 0.06, 2.7), dark, Vector3(x1 + 0.2, 8.0, z))
	# 사람 문과 벽 사다리, 난간 길
	K.box(s, Vector3(0.1, 2.1, 1.0), K.tex("green", 1.0, 0.3, 0.8), Vector3(x1 + 0.22, 1.05, 6.2))
	K.box(s, Vector3(0.06, 0.05, 0.14), dark, Vector3(x1 + 0.3, 1.0, 5.85))
	K.box(s, Vector3(0.9, 0.08, 20), dark, Vector3(x1 + 0.6, 5.8, -1))
	for i in 11:
		K.box(s, Vector3(0.05, 1.0, 0.05), dark, Vector3(x1 + 1.0, 6.3, -10.5 + i * 1.95))
	for y in [6.4, 6.8]:
		K.box(s, Vector3(0.05, 0.05, 20), dark, Vector3(x1 + 1.0, y, -1))
	for z in [4.1, 4.6]:
		K.box(s, Vector3(0.06, 6.8, 0.06), rust, Vector3(x1 + 1.1, 3.4, z))
	for i in 19:
		K.box(s, Vector3(0.05, 0.05, 0.5), rust, Vector3(x1 + 1.1, 0.3 + i * 0.34, 4.35))
	# 돈을 나르는 관: 벽의 투입구에서 올라가 산꼭대기 위로
	var pipe := K.tex("amber", 1.2, 0.5, 0.6)
	K.cyl(s, 0.26, 7.6, pipe, Vector3((x0 - FAR.x) / 2.0 + FAR.x, TOP - 0.85, FAR.y), Vector3(0, 0, 90), -1, 14)
	# 손수레: 허리 높이
	var cart := Node3D.new()
	cart.position = Vector3(-10.0, 0, 4.9)
	cart.rotation_degrees.y = 28
	s.add_child(cart)
	var red := K.tex("red", 1.2, 0.2, 0.7)
	K.box(cart, Vector3(1.5, 0.05, 0.85), red, Vector3(0, 0.42, 0))
	for z in [-0.42, 0.42]:
		K.box(cart, Vector3(1.5, 0.38, 0.04), red, Vector3(0, 0.62, z))
		for x in [-0.5, 0.5]:
			K.cyl(cart, 0.2, 0.08, K.flat(Color(0.05, 0.05, 0.05)), Vector3(x, 0.2, z * 1.1), Vector3(90, 0, 0), -1, 14)
			K.cyl(cart, 0.09, 0.1, K.flat(Color(0.6, 0.6, 0.6), 0.6, 0.4), Vector3(x, 0.2, z * 1.1), Vector3(90, 0, 0), -1, 10)
	for x in [-0.75, 0.75]:
		K.box(cart, Vector3(0.04, 0.38, 0.85), red, Vector3(x, 0.62, 0))
	K.cyl(cart, 0.018, 0.9, dark, Vector3(1.05, 0.72, 0), Vector3(0, 0, -50), -1, 6)
	K.cyl(cart, 0.018, 0.4, dark, Vector3(1.4, 1.0, 0), Vector3(90, 0, 0), -1, 6)
	# 나무 상자와 삽, 접는 사다리
	for q in [[Vector3(-12.9, 0.45, 6.6), 0.9, 12], [Vector3(-14.0, 0.45, 7.2), 0.9, -8], [Vector3(-13.4, 1.25, 6.9), 0.7, 33]]:
		K.box(s, Vector3.ONE * q[1], wood, q[0], Vector3(0, q[2], 0))
		for y in [-0.42, 0.42]:
			K.box(s, Vector3(q[1] + 0.03, 0.07, q[1] + 0.03), K.tex("wood", 2.0, 0.0, 0.8, Color(0.6, 0.55, 0.5)), q[0] + Vector3(0, y * q[1], 0), Vector3(0, q[2], 0))
	var lad := Node3D.new()
	lad.position = Vector3(-12.6, 0, 4.9)
	lad.rotation_degrees.y = 60
	s.add_child(lad)
	for side in [-1, 1]:
		for z in [-0.25, 0.25]:
			K.box(lad, Vector3(0.05, 2.2, 0.05), K.tex("amber", 1.0, 0.2, 0.7), Vector3(side * 0.32, 1.05, z), Vector3(0, 0, side * 16))
	for i in 6:
		K.box(lad, Vector3(0.09, 0.03, 0.5), dark, Vector3(0.58 - i * 0.1, 0.25 + i * 0.34, 0))
	K.bake(s)
	var key := SpotLight3D.new() # 산을 비추는 등
	key.position = Vector3(-6.2, 8.6, 5.6)
	key.light_color = Color(1.0, 0.86, 0.62)
	key.light_energy = 9.0
	key.light_specular = 0.35
	key.spot_range = 17.0
	key.spot_angle = 48
	key.spot_attenuation = 0.6
	key.shadow_enabled = true
	key.shadow_blur = 1.5
	key.light_volumetric_fog_energy = 0.5
	add_child(key)
	key.look_at_from_position(key.position, Vector3(-10.5, 1.5, -1.2))
	for f in [[Vector3(-15.5, 7.6, -1), Color(0.55, 0.75, 1.0), 2.4, 11.0], [Vector3(-6.0, 2.6, -2.5), Color(1.0, 0.72, 0.42), 0.6, 7.0], [Vector3(-8.0, 2.0, 5.0), Color(0.6, 0.8, 0.85), 0.8, 7.0]]:
		var o := OmniLight3D.new()
		o.position = f[0]
		o.light_color = f[1]
		o.light_energy = f[2]
		o.omni_range = f[3]
		o.light_specular = 0.2
		o.light_volumetric_fog_energy = 0.0
		add_child(o)
