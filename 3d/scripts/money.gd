extends Node3D
## 바닥에 쏟아진 돈(진짜 물리)과 구석의 돈더미

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const MAX := 240 ## 바닥에 놓일 수 있는 돈 조각의 최대 개수
const PILE := Vector3(-2.95, 0.0, -1.95) ## 돈더미가 있는 구석
const ZONE_X := -2.35 ## 빗자루나 크레인이 이 선 너머로 밀면 모은 돈

signal got(v: float, k: int) ## 구석에 닿은 돈의 값과 모양
signal clinked(k: float)

var mats := []
var meshes := []
var shapes := []
var bodies: Array[RigidBody3D] = []
var flying := []
var heap: Array[MultiMesh] = []
var spots := [[], [], [], [], [], [], []]
var shown := -1
var broom: Node3D
var clink_t := 0.0


func _ready() -> void:
	var green := StandardMaterial3D.new()
	mats = [K.flat(Color(1.0, 0.68, 0.18), 0.35, 0.35)]
	for f in ["bill10", "bill100", "bill1000"]:
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://art/%s.png" % f)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.roughness = 0.85
		m.uv1_scale = Vector3(3, 2, 1)
		mats.append(m)
	mats.append(K.flat(Color(1.0, 0.74, 0.2), 0.45, 0.25))
	mats.append(K.flat(Color(1.0, 0.86, 0.45), 0.5, 0.2))
	var gem := StandardMaterial3D.new()
	gem.albedo_color = Color(0.4, 0.95, 1.0)
	gem.emission_enabled = true
	gem.emission = Color(0.2, 0.7, 1.0)
	gem.emission_energy_multiplier = 0.7
	gem.roughness = 0.08
	mats.append(gem)
	var c := CylinderMesh.new()
	c.top_radius = 0.034
	c.bottom_radius = 0.034
	c.height = 0.013
	c.radial_segments = 10
	c.rings = 1
	meshes = [c]
	for z in [Vector3(0.15, 0.007, 0.075), Vector3(0.15, 0.035, 0.075), Vector3(0.16, 0.06, 0.08), Vector3(0.15, 0.05, 0.07), Vector3(0.21, 0.075, 0.1)]:
		var b := BoxMesh.new()
		b.size = z
		meshes.append(b)
	var g := SphereMesh.new()
	g.radius = 0.06
	g.height = 0.1
	g.radial_segments = 6
	g.rings = 2
	meshes.append(g)
	for i in 7:
		meshes[i].material = mats[i]
		var s: Shape3D
		if i == 0:
			s = CylinderShape3D.new()
			s.radius = 0.034
			s.height = 0.016
		else:
			s = BoxShape3D.new()
			s.size = (meshes[i].size if i < 6 else Vector3(0.1, 0.09, 0.1)) + Vector3(0, 0.008 if i == 1 else 0.0, 0)
		shapes.append(s)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[i]
		mm.instance_count = 320 if i == 0 else 40
		mm.visible_instance_count = 0
		heap.append(mm)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = PILE
		add_child(mi)
	_plan_heap()
	# 돈더미 자리: 바닥에 칠한 노란 줄과 나무 턱
	var tape := K.flat(Color(0.75, 0.55, 0.08), 0.0, 0.9)
	K.box(self, Vector3(0.05, 0.004, 1.15), tape, Vector3(ZONE_X, 0.003, -2.2))
	K.spot(self, "heap", Vector3(1.2, 0.5, 1.0), Vector3(ZONE_X - 0.65, 0.2, -2.0))
	K.spot(self, "floor", Vector3(9, 0.02, 1.9), Vector3(0, -0.01, -2.3))
	# 빗자루
	broom = Node3D.new()
	add_child(broom)
	K.cyl(broom, 0.016, 1.0, K.tex("wood", 3.0), Vector3(0, 0.62, 0.18), Vector3(20, 0, 0), -1, 6)
	K.box(broom, Vector3(0.34, 0.06, 0.07), K.tex("red", 3.0), Vector3(0, 0.14, 0))
	K.box(broom, Vector3(0.36, 0.12, 0.06), K.flat(Color(0.75, 0.6, 0.3)), Vector3(0, 0.06, 0))
	broom.visible = false


func _plan_heap() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var y := 0.008
	var rad := 0.36
	while spots[0].size() < 320: # 동전: 둥글게 쌓인 더미
		var n := int(rad * rad / (0.034 * 0.034) * 0.6) + 1
		for i in n:
			var a := i * 2.399
			var d := rad * sqrt((i + 0.5) / n)
			var tilt := Basis.from_euler(Vector3(r.randf_range(-0.3, 0.3), r.randf() * 3, r.randf_range(-0.3, 0.3)))
			spots[0].append(Transform3D(tilt, Vector3(cos(a) * d * 0.95 - 0.05, y + r.randf() * 0.012, sin(a) * d + 0.18)))
		y += 0.017
		rad = maxf(0.05, rad - 0.027)
	# 지폐와 금괴: 줄 맞춰 쌓은 탑
	var at := [null, Vector3(-0.32, 0, -0.38), Vector3(-0.1, 0, -0.44), Vector3(0.14, 0, -0.44), Vector3(0.42, 0, -0.42), Vector3(0.46, 0, -0.12), Vector3(0.42, 0, 0.22)]
	for k in range(1, 7):
		var h: float = [0, 0.008, 0.037, 0.062, 0.052, 0.077, 0.09][k]
		for i in 40:
			var col := i % 2
			var yy: float = (i / 2 + 0.5) * h
			var b := Basis(Vector3.UP, r.randf_range(-0.09, 0.09) + (0.0 if k < 4 else 0.0))
			if k == 6: # 가장 큰돈은 네 줄로 낮게
				spots[k].append(Transform3D(b, at[k] + Vector3((i % 4 / 2) * 0.12, (i / 4 + 0.5) * h, (col - 0.5) * 0.12)))
				continue
			spots[k].append(Transform3D(b, at[k] + Vector3((col - 0.5) * 0.02 if k < 4 else 0.0, yy, (col - 0.5) * (0.085 if k < 5 else 0.11))))


const HEAP_MAX: Array[int] = [300, 40, 40, 40, 40, 40, 1000000] ## 모양마다 돈더미에 쌓아 두는 개수. 넘치면 열 개를 큰돈 하나로


## 돈더미에 k 모양 한 개를 얹는다. 합은 show_cash가 가진 돈에 맞춘다
func stack(have: Array, k: int) -> void:
	have[k] += 1
	shown = -1


static func total(have: Array) -> int:
	var n := 0
	for k in 7:
		n += have[k] * D.MONEY[k]
	return n


## have의 합을 n원에 맞춘다. 가진 모양은 되도록 그대로 두고, 모자란 만큼만 얹거나 덜어 낸다
static func fit(have: Array, n: int) -> void:
	var d := n - total(have)
	if d > 0 and d == n: # 빈 자리에 처음 쌓을 때는 동전부터
		var c := d if d <= 300 else 100 + d % 100
		have[0] += c
		d -= c
	for k in range(6, 0, -1):
		if d >= D.MONEY[k] and (k > 1 or d >= 60):
			have[k] += d / D.MONEY[k]
			d %= D.MONEY[k]
	if d > 0:
		have[0] += d
	while d < 0:
		var k := 6
		while k >= 0 and (have[k] == 0 or D.MONEY[k] > -d):
			k -= 1
		if k >= 0:
			var c := mini(have[k], -d / D.MONEY[k])
			have[k] -= c
			d += c * D.MONEY[k]
		else: # 거스름돈: 가장 작은 큰돈 하나를 헐어 작은 돈 열 개로
			k = 1
			while have[k] == 0:
				k += 1
			have[k] -= 1
			have[k - 1] += 10
	for k in 6:
		while have[k] > HEAP_MAX[k]:
			have[k] -= 10
			have[k + 1] += 1


## 돈더미 그리기: 쓸어 온 모양 그대로 쌓인다
func show_cash(v: float, have: Array) -> void:
	var n := int(v)
	if n == shown:
		return
	shown = n
	fit(have, n)
	for k in 7:
		var use := mini(have[k], heap[k].instance_count)
		for i in use:
			heap[k].set_instance_transform(i, spots[k][i])
		heap[k].visible_instance_count = use


## v원을 돈 조각으로 나눈다. 되도록 동전이 많이 쏟아지게 작은 돈으로 쪼갠다
static func split(v: float, want := 34) -> Array[int]:
	var n := int(roundf(v))
	var c: Array[int] = [0, 0, 0, 0, 0, 0, 0]
	for k in range(6, -1, -1):
		c[k] = n / D.MONEY[k]
		n %= D.MONEY[k]
	var sum := func() -> int: return c.reduce(func(a, b): return a + b, 0)
	for k in range(6, 0, -1):
		while c[k] > 0 and sum.call() + 9 <= want:
			c[k] -= 1
			c[k - 1] += 10
	return c


## ratio는 판돈의 몇 배인지. 많이 딸수록 더 많은 조각이 쏟아진다
func spill(from: Vector3, v: float, ratio := 3.0, dir := Vector3(0, 0, 1)) -> void:
	var room := MAX - bodies.size()
	if room < 40: # 바닥이 가득 차면 작은 돈 열 개를 큰돈 하나로 바꾼다
		_change()
		room = MAX - bodies.size()
	if room < 12:
		var b: RigidBody3D = bodies.pick_random()
		b.set_meta("v", b.get_meta("v") + v)
		return
	var c := split(v, mini(room - 4, clampi(int((8.0 + 9.0 * log(1.0 + ratio) / log(2.0)) * (1.0 if bodies.size() < 80 else 0.45)), 6, 64)))
	var i := 0
	for k in range(6, -1, -1):
		for j in c[k]:
			_drop(k, from + Vector3(randf_range(-0.22, 0.22), randf() * 0.1, 0.05), i * 0.022, dir)
			i += 1


func _body(k: int) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.collision_layer = 4
	b.collision_mask = 1 | 4
	b.mass = 0.05
	b.continuous_cd = true
	b.linear_damp = 0.4
	b.angular_damp = 0.8
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.35 if k == 0 else 0.05
	pm.friction = 0.45
	b.physics_material_override = pm
	var m := MeshInstance3D.new()
	m.mesh = meshes[k]
	b.add_child(m)
	var s := CollisionShape3D.new()
	s.shape = shapes[k]
	b.add_child(s)
	b.rotation = Vector3(randf() * 3, randf() * 3, randf() * 3)
	b.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-6, 6), randf_range(-12, 12))
	return b


func _drop(k: int, at: Vector3, wait: float, dir: Vector3) -> void:
	var b := _body(k)
	b.position = at
	b.set_meta("v", float(D.MONEY[k]))
	b.set_meta("k", k)
	bodies.append(b)
	if wait > 0:
		b.process_mode = Node.PROCESS_MODE_DISABLED
		b.visible = false
		var id := b.get_instance_id() # 그사이 치워진 돈이면 건너뛴다
		get_tree().create_timer(wait).timeout.connect(func():
			var o := instance_from_id(id) as RigidBody3D
			if o:
				o.process_mode = Node.PROCESS_MODE_INHERIT
				o.visible = true)
	add_child(b)
	b.linear_velocity = dir * randf_range(0.6, 1.9) + Vector3(randf_range(-0.6, 0.6), randf_range(0.6, 1.9), 0)
	b.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-6, 6), randf_range(-12, 12))


## 빗자루로 쓸기: 둘레의 돈이 손을 따라 함께 밀려간다
func sweep(p: Vector3, vel: Vector3, r: float) -> void:
	for b in bodies:
		if not b.visible:
			continue
		var d := Vector2(b.position.x - p.x, b.position.z - p.z)
		if d.length() < r and b.position.y < 0.35:
			var go := vel * 1.08 + Vector3(d.x, 0, d.y) * 0.6
			b.sleeping = false
			b.set_meta("pushed", true)
			b.linear_velocity = Vector3(go.x, minf(b.linear_velocity.y, 0.25) + randf() * 0.12, go.z)


## p 가까이에 돈이 놓여 있는지
func near(p: Vector3, r: float) -> bool:
	return bodies.any(func(b): return b.visible and b.position.y < 0.6 and Vector2(b.position.x - p.x, b.position.z - p.z).length() < r)


## 작은 돈 열 개를 그 자리에서 열 배짜리 하나로 바꾼다. 합은 그대로다
func _change() -> void:
	for k in 6:
		while MAX - bodies.size() < 80:
			var ten := []
			for b in bodies:
				if b.visible and b.get_meta("k") == k and b.get_meta("v") == D.MONEY[k]:
					ten.append(b)
					if ten.size() == 10:
						break
			if ten.size() < 10:
				break
			var at: Vector3 = ten[9].position
			for b in ten:
				bodies.erase(b)
				b.queue_free()
			_drop(k + 1, at + Vector3(0, 0.05, 0), 0.0, Vector3.ZERO)


## 저장: 떨어진 자리 그대로. [모양, 값, 자리, 돌아간 각도]
func save() -> Array:
	var out := []
	for b in bodies:
		out.append([b.get_meta("k"), b.get_meta("v"), b.position if b.visible else Vector3(b.position.x, 0.1, b.position.z), b.quaternion])
	for f in flying:
		out.append([f[0].get_meta("k"), f[0].get_meta("v"), f[1], f[0].quaternion])
	return out


## 저장한 자리에 다시 놓고, 놓은 돈의 합을 돌려준다
func put(list: Array) -> float:
	var sum := 0.0
	for q in list.slice(0, MAX):
		if not (q is Array and q.size() == 4 and q[0] is int and q[0] >= 0 and q[0] < 7 and q[1] is float and q[1] > 0 and q[2] is Vector3 and q[3] is Quaternion):
			continue
		var b := _body(q[0])
		b.position = q[2]
		b.quaternion = q[3]
		b.angular_velocity = Vector3.ZERO
		b.set_meta("k", q[0])
		b.set_meta("v", q[1])
		add_child(b)
		bodies.append(b)
		sum += q[1]
	return sum


func _take(b: RigidBody3D) -> void:
	bodies.erase(b)
	b.freeze = true
	b.collision_layer = 0
	b.collision_mask = 0
	flying.append([b, b.position, PILE + Vector3(randf_range(-0.2, 0.2), 0.12, randf_range(-0.1, 0.35)), 0.0])


func _physics_process(dt: float) -> void:
	clink_t -= dt
	for i in range(bodies.size() - 1, -1, -1):
		var b := bodies[i]
		if not b.visible:
			continue
		# 모니터와 판매기 뒤는 안 보이니, 들어간 돈은 보이는 바닥으로 굴러 나온다
		var x := b.position.x
		if b.position.y < 0.3 and x > 1.75:
			b.sleeping = false
			b.linear_velocity.x = minf(b.linear_velocity.x, -0.9)
		if b.position.y < -0.5 or absf(b.position.x) > 4.2 or b.position.z > 0.0 or b.position.z < -4.5:
			b.position = Vector3(randf_range(-1, 1), 0.3, -2.3) # 방 밖으로 샌 돈은 되돌린다
			b.linear_velocity = Vector3.ZERO
		if b.position.x < ZONE_X and b.position.y < 0.6 and b.has_meta("pushed"):
			_take(b)
		elif b.position.x < ZONE_X + 0.05 and b.position.y < 0.3 and not b.has_meta("pushed"): # 저절로 굴러 들어가지는 않는다
			b.sleeping = false
			b.linear_velocity.x = maxf(b.linear_velocity.x, 0.5)
		elif clink_t <= 0 and b.linear_velocity.length() > 0.8 and b.position.y < 0.06:
			clink_t = 0.05
			clinked.emit(b.linear_velocity.length())
	for i in range(flying.size() - 1, -1, -1):
		var f: Array = flying[i]
		f[3] += dt * 3.2
		var u := minf(1.0, f[3])
		f[0].position = f[1].lerp(f[2], u) + Vector3(0, sin(u * PI) * 0.05, 0)
		if u >= 1.0:
			var v: float = f[0].get_meta("v")
			var k: int = f[0].get_meta("k")
			f[0].queue_free()
			flying.remove_at(i)
			got.emit(v, k)


## 바닥의 돈을 모두 구석으로 보낸다 (시험 모드의 손 대신 하기)
func sweep_all() -> void:
	for b in bodies.duplicate():
		if b.visible and b.position.y < 0.6:
			_take(b)


## 바닥 돈이 v만큼 없어진다 (기절)
func lose(v: float) -> void:
	for i in range(bodies.size() - 1, -1, -1):
		var w: float = bodies[i].get_meta("v")
		if w <= v:
			v -= w
			bodies[i].queue_free()
			bodies.remove_at(i)


func clear() -> void:
	for b in bodies:
		b.queue_free()
	for f in flying:
		f[0].queue_free()
	bodies = []
	flying = []
