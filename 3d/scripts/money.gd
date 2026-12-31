extends Node3D
## 바닥에 쏟아진 돈(진짜 물리)과 구석의 돈더미

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const Heap := preload("res://scripts/heap.gd")

var most := 240 ## 바닥에 놓일 수 있는 돈 조각의 최대 개수 ('돈의 양' 설정)

signal got(v: float, k: int) ## 구석에 닿은 돈의 값과 모양
signal clinked(k: float)

var mats := []
var meshes := []
var shapes := []
var bodies: Array[RigidBody3D] = []
var flying := []
var heap := Heap.new()
var line: MeshInstance3D
const TURN := deg_to_rad(76.0) ## 빗자루를 돌린 각도: 솔의 좁은 옆면이 앞에서 보이고 넓은 면이 돈을 왼쪽으로 민다
const BRUSH := 0.46 ## 솔의 길이
var broom: Node3D
var clink_t := 0.0


func _ready() -> void:
	var green := StandardMaterial3D.new()
	mats = [K.flat(Color(1.0, 0.68, 0.18), 0.35, 0.35)]
	for f in ["bill100", "bill1000"]:
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://art/%s.png" % f)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.roughness = 0.85
		m.uv1_scale = Vector3(3, 2, 1)
		mats.append(m)
	mats.append(K.flat(Color(1.0, 0.74, 0.2), 0.45, 0.25))
	var gem := StandardMaterial3D.new()
	gem.albedo_color = Color(0.15, 0.7, 0.9)
	gem.emission_enabled = true
	gem.emission = Color(0.2, 0.7, 1.0)
	gem.emission_energy_multiplier = 0.3
	gem.roughness = 0.08
	mats.append(gem)
	var c := CylinderMesh.new()
	c.top_radius = 0.034
	c.bottom_radius = 0.034
	c.height = 0.013
	c.radial_segments = 10
	c.rings = 1
	meshes = [c]
	for z in [Vector3(0.15, 0.007, 0.075), Vector3(0.15, 0.04, 0.075), Vector3(0.16, 0.055, 0.075)]:
		var b := BoxMesh.new()
		b.size = z
		meshes.append(b)
	var g := SphereMesh.new()
	g.radius = 0.052
	g.height = 0.09
	g.radial_segments = 6
	g.rings = 2
	meshes.append(g)
	for i in 5:
		meshes[i].material = mats[i]
		var s: Shape3D
		if i == 0:
			s = CylinderShape3D.new()
			s.radius = 0.034
			s.height = 0.016
		else:
			s = BoxShape3D.new()
			s.size = (meshes[i].size if i < 4 else Vector3(0.1, 0.09, 0.1)) + Vector3(0, 0.008 if i == 1 else 0.0, 0)
		shapes.append(s)
	add_child(heap)
	heap.setup(meshes, [
		{tint = Vector3(1.0, 0.68, 0.18), metal = 0.3, rough = 0.62},
		{tex = mats[1].albedo_texture, rep = Vector2(3, 2), rough = 0.85},
		{tex = mats[2].albedo_texture, rep = Vector2(3, 2), rough = 0.85},
		{tint = Vector3(1.0, 0.78, 0.25), metal = 0.35, rough = 0.55, glow = 0.03},
		{tint = Vector3(0.07, 0.42, 0.72), rough = 0.3, glow = 0.05},
	])
	# 돈더미 자리: 바닥에 칠한 노란 줄과 나무 턱
	var tape := K.flat(Color(0.75, 0.55, 0.08), 0.0, 0.9)
	line = K.box(self, Vector3(0.05, 0.004, 1.15), tape, Vector3(Heap.EDGE, 0.003, -2.2))
	K.spot(self, "heap", Vector3(1.2, 0.34, 1.0), Vector3(Heap.EDGE - 0.65, 0.12, -2.0))
	K.spot(self, "heap", Heap.Box.SIZE + Vector3(0, 0.12, 0), Vector3(Heap.Box.AT.x, 0.25, Heap.Box.AT.y))
	K.spot(self, "floor", Vector3(9, 0.02, 2.1), Vector3(0, -0.01, -2.2))
	K.spot(self, "floor", Vector3(1.2, 0.02, 1.1), Vector3(2.0, -0.01, -0.85)) # 판매기 앞
	# 빗자루
	broom = Node3D.new()
	broom.rotation.y = TURN
	add_child(broom)
	K.cyl(broom, 0.016, 1.0, K.tex("wood", 3.0), Vector3(0, 0.62, 0.18), Vector3(20, 0, 0), -1, 6)
	K.box(broom, Vector3(BRUSH - 0.02, 0.06, 0.07), K.tex("red", 3.0), Vector3(0, 0.14, 0))
	K.box(broom, Vector3(BRUSH, 0.12, 0.06), K.flat(Color(0.75, 0.6, 0.3)), Vector3(0, 0.06, 0))
	broom.visible = false


## 돈과 빗자루가 있을 수 있는 바닥. 기계 앞면 세 줄과 벽, 판매기 밖으로 p를 밀어낸다. wide(n)은 n 쪽으로 튀어나온 길이
const FRONT: Array[Vector3] = [Vector3(0, 1, -3.1), Vector3(0.3746, 0.9272, -3.544), Vector3(-0.3746, 0.9272, -3.544), Vector3(1, 0, -3.56), Vector3(-1, 0, -3.56)] ## 안쪽을 보는 방향 x, z와 그 줄까지의 거리
const SELLER := Vector2(2.42, -1.36)
const SELLER_TURN := deg_to_rad(-38.0)
const SELLER_HALF := Vector2(0.44, 0.3)

static func keep(p: Vector3, wide: Callable) -> Vector3:
	var q := Vector2(p.x, p.z)
	var axis := Vector2(cos(SELLER_TURN), -sin(SELLER_TURN))
	var d := q - SELLER
	var l := Vector2(d.dot(axis), d.dot(axis.orthogonal() * -1.0))
	var h := SELLER_HALF + Vector2(wide.call(axis), wide.call(axis.orthogonal()))
	if absf(l.x) < h.x and absf(l.y) < h.y: # 판매기 속: 가까운 옆으로. 뒤는 안 보이니 나가지 않는다
		if h.x + l.x < h.y - l.y:
			l.x = -h.x
		else:
			l.y = h.y
		q = SELLER + axis * l.x - axis.orthogonal() * l.y
	for k in 2:
		for f in FRONT:
			var n := Vector2(f.x, f.y)
			q += n * maxf(0.0, f.z + wide.call(n) - q.dot(n))
	return Vector3(q.x, p.y, q.y)


## 돈 조각이 기계나 벽 속으로 들어갔으면 바로 앞으로 되돌리고, 그쪽으로 더 가지 못하게 한다
func _keep(b: RigidBody3D) -> void:
	var to := keep(b.position, func(_n): return 0.0)
	var off := to - b.position
	if off.length_squared() < 1e-6:
		return
	var n := off.normalized()
	b.sleeping = false
	b.position = to + n * 0.02
	b.linear_velocity -= n * minf(0.0, b.linear_velocity.dot(n))


## 빗자루가 있을 수 있는 자리. 솔 끝까지 기계 앞에 머문다
static func broom_at(p: Vector3, size: float) -> Vector3:
	var along := Vector2(cos(TURN), -sin(TURN))
	return keep(p, func(n): return absf(n.dot(along)) * BRUSH / 2 * size + 0.05)


func show_cash(have: Array, sort: bool, dt: float, now := false) -> void:
	heap.draw(have, sort, dt, now)


## v원을 돈 조각으로 나눈다. 되도록 동전이 많이 쏟아지게 작은 돈으로 쪼갠다
static func split(v: float, want := 34) -> Array[int]:
	var n := int(roundf(v))
	var c: Array[int] = [0, 0, 0, 0, 0]
	for k in range(4, -1, -1):
		c[k] = n / D.MONEY[k]
		n %= D.MONEY[k]
	var sum := func() -> int: return c.reduce(func(a, b): return a + b, 0)
	for k in range(4, 0, -1):
		while c[k] > 0 and sum.call() + 9 <= want:
			c[k] -= 1
			c[k - 1] += 10
	return c


## ratio는 판돈의 몇 배인지. 많이 딸수록 더 많은 조각이 쏟아진다
func spill(from: Vector3, v: float, ratio := 3.0, dir := Vector3(0, 0, 1), wide := 0.22) -> void:
	var room := most - bodies.size()
	if room < 40: # 바닥이 가득 차면 작은 돈 열 개를 큰돈 하나로 바꾼다
		_change()
		room = most - bodies.size()
	if room < 12:
		var b: RigidBody3D = bodies.pick_random()
		b.set_meta("v", b.get_meta("v") + v)
		return
	var c := split(v, mini(room - 4, clampi(int((8.0 + 9.0 * log(1.0 + ratio) / log(2.0)) * (1.0 if bodies.size() < 80 else 0.45)), 6, 64)))
	var i := 0
	for k in range(4, -1, -1):
		for j in c[k]:
			_drop(k, from + Vector3(dir.z, 0, -dir.x).normalized() * randf_range(-wide, wide) + Vector3(0, randf() * 0.1, 0.05 if wide > 0.2 else 0.0), i * 0.022, dir)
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
	b.linear_velocity = dir * randf_range(0.6, 1.9) + Vector3(randf_range(-0.6, 0.6), randf_range(0.6, 1.9), 0) * (1.0 if dir.length() > 0.5 else 0.45)
	b.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-6, 6), randf_range(-12, 12))


## 빗자루 솔이 닿는 돈을 민다. size는 빗자루의 배율. 솔 길이만큼 넓고 앞뒤로는 좁다
func sweep(p: Vector3, vel: Vector3, size: float) -> void:
	var along := Vector2(cos(TURN), -sin(TURN))
	var half := BRUSH / 2 * size + 0.07
	var thick := 0.18 * sqrt(size)
	for b in bodies:
		if not b.visible:
			continue
		var d := Vector2(b.position.x - p.x, b.position.z - p.z)
		var a := d.dot(along)
		if absf(a) < half and absf(d.cross(along)) < thick and b.position.y < 0.35:
			var out := (d - along * a) * 0.6 - along * a * 0.5 # 솔 끝으로 새지 않게 가운데로 조금 모은다
			var go := vel * 1.08 + Vector3(out.x, 0, out.y)
			b.sleeping = false
			b.set_meta("pushed", true)
			b.linear_velocity = Vector3(go.x, minf(b.linear_velocity.y, 0.25) + randf() * 0.12, go.z)


## p 가까이에 돈이 놓여 있는지
func near(p: Vector3, r: float) -> bool:
	return bodies.any(func(b): return b.visible and b.position.y < 0.6 and Vector2(b.position.x - p.x, b.position.z - p.z).length() < r)


## 작은 돈 열 개를 그 자리에서 열 배짜리 하나로 바꾼다. 합은 그대로다
func _change() -> void:
	for k in 4:
		while most - bodies.size() < most / 3:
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
	for q in list.slice(0, most):
		if not (q is Array and q.size() == 4 and q[0] is int and q[0] >= 0 and q[0] < 5 and q[1] is float and q[1] > 0 and q[2] is Vector3 and q[3] is Quaternion):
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
	flying.append([b, b.position, heap.box.landing(), 0.0, 0.5]) # 돈통 턱을 넘어 안으로


func _physics_process(dt: float) -> void:
	clink_t -= dt
	for i in range(bodies.size() - 1, -1, -1):
		var b := bodies[i]
		if not b.visible:
			continue
		_keep(b)
		# 판매기 뒤는 안 보이니, 들어간 돈은 보이는 바닥으로 굴러 나온다
		var x := b.position.x
		if b.position.y < 0.3 and x > 1.75 and b.position.z < -1.6:
			b.sleeping = false
			b.linear_velocity.x = minf(b.linear_velocity.x, -0.9)
		elif b.position.y < 0.3 and ((x < 1.5 and x > Heap.EDGE + 0.2 and b.position.z > -1.15) or (x >= 1.5 and b.position.z > -0.55)): # 테이블 밑도 마찬가지
			b.sleeping = false
			b.linear_velocity.z = minf(b.linear_velocity.z, -0.8)
		if b.position.y < -0.5 or absf(b.position.x) > 4.2 or b.position.z > -0.2 or b.position.z < -4.5:
			b.position = Vector3(randf_range(-1, 1), 0.3, -2.3) # 방 밖으로 샌 돈은 되돌린다
			b.linear_velocity = Vector3.ZERO
		if b.position.x > 0.6 and b.position.x > Heap.EDGE:
			_clink(b)
			continue
		if b.position.x < Heap.EDGE and b.position.y < 0.6 and b.has_meta("pushed"):
			_take(b)
		elif b.position.x < Heap.EDGE + 0.05 and b.position.y < 0.12 and not b.has_meta("pushed"): # 저절로 들어가지는 않는다. 선 안쪽에 떨어진 돈은 굴러 나온다
			b.sleeping = false
			b.linear_velocity.x = maxf(b.linear_velocity.x, 0.5)
		else:
			_clink(b)
	for i in range(flying.size() - 1, -1, -1):
		var f: Array = flying[i]
		f[3] += dt * 2.2
		var u := minf(1.0, f[3])
		f[0].position = f[1].lerp(f[2], u) + Vector3(0, sin(u * PI) * f[4], 0)
		if u >= 1.0:
			var v: float = f[0].get_meta("v")
			var k: int = f[0].get_meta("k")
			f[0].queue_free()
			flying.remove_at(i)
			got.emit(v, k)


func _clink(b: RigidBody3D) -> void:
	if clink_t <= 0 and b.linear_velocity.length() > 0.8 and b.position.y < 0.06:
		clink_t = 0.05
		clinked.emit(b.linear_velocity.length())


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
