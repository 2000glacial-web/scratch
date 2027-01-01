extends Node3D
## 유리 돈통에 쏟아지고 쌓이는 진짜 돈 (물리). 조각의 합은 언제나 내 돈과 같다

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const Card := preload("res://scripts/card.gd")
const UNIT: Array[int] = [5, 10, 50, 100, 500, 1000, 10000, 100000]
const SIZE := Vector3(0.8, 0.36, 0.4)
const AT := Vector3(1.13, 0.57, -1.05) ## 돈통 바닥 가운데

signal clinked
var most := 300
var meshes: Array[Mesh] = []
var shapes: Array[Shape3D] = []
var bits: Array[RigidBody3D] = []
var flying := []
var sum := 0
var wait := 0.0
var from := Vector3.ZERO ## 돈이 나오는 곳
var clink_t := 0.0


func _ready() -> void:
	for q in [[0.028, Color("d98a5a")], [0.033, Color("e0a060")], [0.036, Color("c8ccd4")], [0.039, Color("dfe3ea")], [0.042, Color("ffcf4a")]]:
		var c := CylinderMesh.new()
		c.top_radius = q[0]
		c.bottom_radius = q[0]
		c.height = 0.013
		c.radial_segments = 12
		c.rings = 1
		c.material = K.flat(q[1], 0.45, 0.35)
		meshes.append(c)
		var s := CylinderShape3D.new()
		s.radius = q[0]
		s.height = 0.016
		shapes.append(s)
	for q in [["bill1000", 0.007], ["bill10000", 0.007], ["bill10000", 0.045]]:
		var b := BoxMesh.new()
		b.size = Vector3(0.19, q[1], 0.09)
		var m := Card.paint(q[0], 0.0, 0.5)
		m.shader = preload("res://shaders/bill.gdshader")
		b.material = m
		meshes.append(b)
		var s := BoxShape3D.new()
		s.size = Vector3(0.19, maxf(0.016, q[1]), 0.09)
		shapes.append(s)
	# 돈통: 유리 네 벽과 나무 바닥, 받침대
	var h := SIZE / 2
	K.box(self, Vector3(SIZE.x + 0.08, 0.05, SIZE.z + 0.06), K.tex("yellow", 1.5, 0, 0.6), AT - Vector3(0, 0.033, 0))
	K.box(self, Vector3(SIZE.x, 0.45, SIZE.z), K.tex("wood", 1.0), AT - Vector3(0, 0.275, 0))
	var g := K.glass(Color(0.6, 0.8, 1.0, 0.07))
	K.box(self, Vector3(SIZE.x, SIZE.y, 0.008), g, AT + Vector3(0, h.y, h.z))
	K.box(self, Vector3(SIZE.x, SIZE.y, 0.008), g, AT + Vector3(0, h.y, -h.z))
	var steel := K.flat(Color(0.75, 0.78, 0.82), 0.8, 0.3)
	for x in [-1, 1]:
		K.box(self, Vector3(0.008, SIZE.y, SIZE.z), g, AT + Vector3(x * h.x, h.y, 0))
		K.box(self, Vector3(0.014, 0.014, SIZE.z), steel, AT + Vector3(x * h.x, SIZE.y, 0))
		K.wall(self, Vector3(0.3, 2.0, SIZE.z + 0.6), AT + Vector3(x * (h.x + 0.15), 1.0, 0))
		for z in [-1, 1]: K.box(self, Vector3(0.014, SIZE.y, 0.014), steel, AT + Vector3(x * h.x, h.y, z * h.z))
	for z in [-1, 1]: K.box(self, Vector3(SIZE.x, 0.014, 0.014), steel, AT + Vector3(0, SIZE.y, z * h.z))
	K.wall(self, Vector3(SIZE.x + 0.6, 2.0, 0.3), AT + Vector3(0, 1.0, h.z + 0.15))
	K.wall(self, Vector3(SIZE.x + 0.6, 0.36, 0.1), AT + Vector3(0, 0.18, -h.z - 0.05))
	K.wall(self, Vector3(SIZE.x + 0.6, 0.3, 0.9), AT - Vector3(0, 0.15, 0))
	K.spot(self, "money", SIZE, AT + Vector3(0, h.y, 0))


## v원을 조각 수가 want에 가깝도록 작은 돈으로 나눈다
static func split(v: int, want: int) -> Array[int]:
	var c: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
	var n := 0
	for k in range(7, -1, -1):
		c[k] = v / UNIT[k]
		v %= UNIT[k]
		n += c[k]
	for k in range(7, 2, -1): # 50원 밑으로는 일부러 쪼개지 않는다
		var r := UNIT[k] / UNIT[k - 1]
		var keep := c[k] * (2 if k == 4 else 1) / (2 if k == 5 else 3) # 큰돈도 조금은 남겨 섞여 보이게
		while c[k] > keep and n + r - 1 <= want:
			c[k] -= 1
			c[k - 1] += r
			n += r - 1
	return c


func _bit(k: int, at: Vector3, delay := 0.0, vel := Vector3.ZERO) -> void:
	var b := RigidBody3D.new()
	b.collision_layer = 4
	b.collision_mask = 5
	b.mass = 0.05
	b.continuous_cd = true
	b.linear_damp = 0.3
	b.angular_damp = 1.0
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.25 if k < 5 else 0.0
	pm.friction = 0.5
	b.physics_material_override = pm
	var m := MeshInstance3D.new()
	m.mesh = meshes[k]
	b.add_child(m)
	var s := CollisionShape3D.new()
	s.shape = shapes[k]
	b.add_child(s)
	b.position = at
	b.rotation = Vector3(randf() * 6, randf() * 6, randf() * 6) if vel != Vector3.ZERO else Vector3(randf() * 0.5, randf() * 6, randf() * 0.5)
	b.set_meta("k", k)
	bits.append(b)
	if delay > 0:
		b.process_mode = Node.PROCESS_MODE_DISABLED
		b.visible = false
		var id := b.get_instance_id()
		get_tree().create_timer(delay).timeout.connect(func():
			var o := instance_from_id(id) as RigidBody3D
			if o:
				o.process_mode = Node.PROCESS_MODE_INHERIT
				o.visible = true)
	add_child(b)
	b.linear_velocity = vel


## 작은 돈 여러 개를 큰돈 하나로 바꿔 자리를 만든다
func _merge(room: int) -> void:
	for k in 7:
		var r := UNIT[k + 1] / UNIT[k]
		while most - bits.size() < room:
			var few := bits.filter(func(b): return b.get_meta("k") == k and b.visible)
			if few.size() < r: break
			var at: Vector3 = few[0].position
			for i in r: _drop(few[i])
			_bit(k + 1, at + Vector3(0, 0.03, 0))


func _drop(b: RigidBody3D) -> void:
	bits.erase(b)
	b.queue_free()


## 돈통의 돈을 지금 가진 돈에 맞춘다. now면 쏟아지는 모습 없이
func sync(v: int, now := false) -> int:
	if now:
		for b in bits.duplicate(): _drop(b)
		sum = 0
	var d := v - sum
	if d == 0: return 0
	sum = v
	if d > 0:
		var want := clampi(int(7 + 8.0 * log(1.0 + d / 100.0) / log(2.0)), 4, 90)
		if now: want = mini(230, int(want * 2.6))
		_merge(want + 10)
		var c := split(d, want)
		var i := 0
		for k in 8:
			for j in c[k]:
				if now: _bit(k, AT + Vector3(randf_range(-0.3, 0.3), 0.05 + i * 0.004, randf_range(-0.12, 0.12)))
				else: _bit(k, from + Vector3(randf_range(-0.2, 0.2), randf() * 0.04, 0.02), i * 0.02, Vector3(randf_range(-0.35, 0.35), randf_range(0.1, 0.5), randf_range(0.7, 1.35)))
				i += 1
	else:
		_pay(-d)
	return d


func _pay(v: int) -> void:
	var list := bits.duplicate()
	list.sort_custom(func(a, b): return a.get_meta("k") > b.get_meta("k"))
	for b in list:
		if UNIT[b.get_meta("k")] <= v:
			v -= UNIT[b.get_meta("k")]
			_fly(b)
	if v > 0: # 남은 돈 중 가장 작은 것을 깨고 거스름돈을 받는다
		list = bits.duplicate()
		list.sort_custom(func(a, b): return a.get_meta("k") < b.get_meta("k"))
		for b in list:
			if UNIT[b.get_meta("k")] > v:
				var c := split(UNIT[b.get_meta("k")] - v, 12)
				_fly(b)
				for k in 8: for j in c[k]: _bit(k, from + Vector3(randf_range(-0.15, 0.15), 0, 0.02), 0.5 + randf() * 0.2, Vector3(0, 0.2, 1.0))
				break


## 낸 돈은 구멍으로 날아간다
func _fly(b: RigidBody3D) -> void:
	bits.erase(b)
	b.visible = true
	b.freeze = true
	b.process_mode = Node.PROCESS_MODE_INHERIT
	b.collision_layer = 0
	b.collision_mask = 0
	flying.append([b, b.position, randf() * -0.35])


func total() -> int: return bits.reduce(func(a, b): return a + UNIT[b.get_meta("k")], 0)


func _physics_process(dt: float) -> void:
	clink_t -= dt
	for b in bits:
		if not b.visible: continue
		var p := b.position - AT
		if p.y < -0.06 or absf(p.x) > 0.55 or absf(p.z) > 0.75:
			b.position = AT + Vector3(randf_range(-0.3, 0.3), 0.3, 0)
			b.linear_velocity = Vector3.ZERO
		elif clink_t < 0 and b.linear_velocity.length() > 0.9 and p.y < 0.25:
			clink_t = 0.045
			clinked.emit()
	for i in range(flying.size() - 1, -1, -1):
		var f: Array = flying[i]
		f[2] += dt * 2.6
		var u := clampf(f[2], 0.0, 1.0)
		f[0].position = f[1].lerp(from + Vector3(0, 0.15, -0.1), u) + Vector3(0, sin(u * PI) * 0.35, 0)
		if u >= 1.0:
			f[0].queue_free()
			flying.remove_at(i)
