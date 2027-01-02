extends Node3D
## 바닥의 돈 (진짜 물리)과 빗자루. 조각의 값을 모두 더하면 언제나 game.ground 와 같다

const K := preload("res://scripts/kit.gd")
const MOST := 420
const SIDE := 1.85
const BACK := -1.78 ## 기계 앞
const LINE := 0.62 ## 이 노란 줄을 넘으면 내 돈
const BRUSH := 0.95

signal got(v: int)
signal clinked(k: float)

var bodies: Array[RigidBody3D] = []
var later: Array = [] ## 곧 쏟아질 조각 [시간, 모양, 값, 자리, 힘]
var falling: Array = [] ## 돈통으로 떨어지는 조각 [몸, 속도, 시간]
var meshes: Array[Mesh] = []
var shapes: Array[Shape3D] = []
var grip := PhysicsMaterial.new()
var broom := Node3D.new()
var suck_t := -1.0
var mouth := Vector3.ZERO
var clink_t := 0.0
var sweeping := false


func _ready() -> void:
	grip.bounce = 0.3
	grip.friction = 0.5
	var coin := CylinderMesh.new()
	coin.top_radius = 0.075
	coin.bottom_radius = 0.075
	coin.height = 0.024
	coin.radial_segments = 18
	coin.rings = 1
	var rim := CylinderMesh.new()
	rim.top_radius = 0.055
	rim.bottom_radius = 0.055
	rim.height = 0.028
	rim.radial_segments = 16
	rim.rings = 1
	meshes.append(_join([[coin, K.flat(Color("f5a916"), 0.55, 0.3), Transform3D()], [rim, K.flat(Color("ffd45a"), 0.5, 0.25), Transform3D()]]))
	var bill := BoxMesh.new() # 지폐 묶음
	bill.size = Vector3(0.27, 0.045, 0.14)
	var band := BoxMesh.new()
	band.size = Vector3(0.06, 0.049, 0.144)
	meshes.append(_join([[bill, K.flat(Color("3f9a56"), 0, 0.8), Transform3D()], [band, K.flat(Color("f6efd8"), 0, 0.8), Transform3D()]]))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 금괴
	var a := [Vector3(-0.145, -0.042, -0.07), Vector3(0.145, -0.042, -0.07), Vector3(0.145, -0.042, 0.07), Vector3(-0.145, -0.042, 0.07), Vector3(-0.12, 0.042, -0.05), Vector3(0.12, 0.042, -0.05), Vector3(0.12, 0.042, 0.05), Vector3(-0.12, 0.042, 0.05)]
	st.set_smooth_group(-1) # 모서리가 각지게
	for f in [[4, 5, 6, 7], [3, 2, 1, 0], [7, 6, 2, 3], [6, 5, 1, 2], [5, 4, 0, 1], [4, 7, 3, 0]]:
		for i in [0, 1, 2, 0, 2, 3]: st.add_vertex(a[f[i]])
	st.generate_normals()
	st.set_material(K.flat(Color("ffc21f"), 0.6, 0.22))
	meshes.append(st.commit())
	var c := CylinderShape3D.new()
	c.radius = 0.075
	c.height = 0.028
	shapes = [c]
	for z in [Vector3(0.27, 0.05, 0.14), Vector3(0.28, 0.084, 0.135)]:
		var b := BoxShape3D.new()
		b.size = z
		shapes.append(b)
	add_child(broom)
	K.cyl(broom, 0.02, 1.5, K.tex("wood", 3.0), Vector3(0, 0.78, 0.42), Vector3(32, 0, 0), -1, 10)
	K.box(broom, Vector3(BRUSH - 0.03, 0.07, 0.09), K.flat(Color("2f7fd0"), 0, 0.5), Vector3(0, 0.19, 0.02))
	for i in 24:
		K.box(broom, Vector3(0.034, 0.17, 0.07), K.flat(Color("e8c06a") if i % 2 else Color("d4a850"), 0, 0.9), Vector3((i - 11.5) * BRUSH / 24, 0.085, 0.01), Vector3(0, 0, (i - 11.5) * 0.6))
	broom.visible = false
	broom.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	K.wall(self, Vector3(8, 1, 6), Vector3(0, -0.5, -0.9))
	for x in [-1, 1]: K.wall(self, Vector3(0.5, 4, 6), Vector3(x * (SIDE + 0.25), 1.5, -0.9))


func _join(parts: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	for p in parts:
		var st := SurfaceTool.new()
		st.append_from(p[0], 0, p[2])
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, p[1])
	return out


func total() -> int:
	var n := 0
	for b in bodies: n += b.get_meta("v")
	for l in later: n += l[2]
	return n


func busy() -> bool: return not later.is_empty() or suck_t >= 0.0


## v원을 조각으로 나눠 입에서 쏟아낸다. ratio(거는 돈의 몇 배)가 클수록 많이
func pour(v: int, ratio: float) -> float:
	var n := clampi(int(6.0 + 6.5 * pow(ratio, 0.66)), 10, 220)
	n = mini(n, v / 10) if v >= 80 else 1
	_room(n)
	var each := v / n
	var left := v - each * n
	var gap := clampf(1.9 / n, 0.008, 0.045)
	for i in n:
		var w := each + (left if i == 0 else 0)
		later.append([i * gap, _kind(w), w, mouth + Vector3(randf_range(-0.36, 0.36), randf_range(-0.05, 0.16), 0.02), 1.0 + minf(1.3, ratio / 60.0)])
	return n * gap


static func _kind(v: int) -> int:
	if v >= 4000: return 2 if randf() < 0.55 else 0
	if v >= 350: return 1 if randf() < 0.45 else 0
	return 0


## 자리가 모자라면 아무 조각이나 치우고 그 값을 다른 조각에 얹는다. 합은 그대로
func _room(n: int) -> void:
	while bodies.size() > 40 and bodies.size() + n > MOST:
		var b: RigidBody3D = bodies.pop_at(randi() % bodies.size())
		var o: RigidBody3D = bodies.pick_random()
		o.set_meta("v", o.get_meta("v") + b.get_meta("v"))
		b.queue_free()


func _body(kind: int, v: int, at: Vector3) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.collision_layer = 4
	b.collision_mask = 1 | 4
	b.mass = [0.05, 0.05, 0.12][kind]
	b.continuous_cd = true
	b.linear_damp = 0.5
	b.angular_damp = 1.0
	b.physics_material_override = grip
	var m := MeshInstance3D.new()
	m.mesh = meshes[kind]
	b.add_child(m)
	var s := CollisionShape3D.new()
	s.shape = shapes[kind]
	b.add_child(s)
	b.set_meta("v", v)
	b.position = at
	b.rotation = Vector3(randf() * 3, randf() * 3, randf() * 3)
	add_child(b)
	bodies.append(b)
	return b


## 저장한 게임을 열 때: 이미 바닥에 있던 돈을 깔아 둔다
func lay(v: int, bet: int) -> void:
	if v <= 0: return
	var n := clampi(int(8 + 6.0 * pow(float(v) / bet, 0.66)), 1, 200)
	n = mini(n, maxi(1, v / 10))
	for i in n:
		var w := v / n + (v % n if i == 0 else 0)
		_body(_kind(w), w, Vector3(randf_range(-1.3, 1.3), 0.05 + randf() * 0.5, randf_range(BACK + 0.2, LINE - 0.35)))


## 빗자루가 p에서 vel로 움직일 때 솔에 닿은 돈을 민다
func sweep(p: Vector3, vel: Vector3) -> void:
	for b in bodies:
		var d := b.position - p
		if absf(d.x) < BRUSH / 2 + 0.05 and absf(d.z) < 0.17 and d.y < 0.4:
			b.sleeping = false
			b.set_meta("pushed", true)
			var side := d.z * (4.0 if vel.length() > 0.2 else 0.0)
			b.linear_velocity = Vector3(vel.x * 1.02 - d.x * 0.5, minf(b.linear_velocity.y, 0.3) + randf() * 0.15, vel.z * 1.06 + side)


func suck() -> void: suck_t = 0.0


func clear() -> void:
	for b in bodies: b.queue_free()
	for f in falling: f[0].queue_free()
	bodies.clear()
	later.clear()
	falling.clear()
	suck_t = -1.0


func _physics_process(dt: float) -> void:
	clink_t -= dt
	for i in range(later.size() - 1, -1, -1):
		later[i][0] -= dt
		if later[i][0] <= 0.0:
			var l: Array = later.pop_at(i)
			var b := _body(l[1], l[2], l[3])
			b.linear_velocity = Vector3(randf_range(-1.1, 1.1), randf_range(0.5, 2.2), randf_range(1.3, 3.1)) * Vector3(l[4], l[4], minf(l[4], 1.25))
			b.angular_velocity = Vector3(randf_range(-14, 14), randf_range(-8, 8), randf_range(-14, 14))
	if suck_t >= 0.0:
		_sucking(dt)
		return
	for i in range(bodies.size() - 1, -1, -1):
		var b := bodies[i]
		var p := b.position
		if p.z > LINE:
			if b.has_meta("pushed") and sweeping:
				bodies.remove_at(i)
				b.freeze = true
				b.collision_layer = 0
				b.collision_mask = 0
				falling.append([b, Vector3(b.linear_velocity.x * 0.3, 0.9, clampf(b.linear_velocity.z * 0.4, 0.5, 1.2)), 0.0])
				got.emit(b.get_meta("v"))
				continue
			b.position.z = LINE - 0.01 # 저절로는 넘어가지 않는다
			b.linear_velocity.z = minf(b.linear_velocity.z, 0.0) - 0.15
			b.sleeping = false
		if p.y < -0.3 or absf(p.x) > SIDE + 0.2 or p.z < BACK - 0.45:
			b.position = Vector3(randf_range(-1, 1), 0.4, -1.0) # 샌 돈은 되돌린다
			b.linear_velocity = Vector3.ZERO
		if p.y < 0.35 and p.z < BACK + 0.06 and b.linear_velocity.z < 0.3: # 기계 밑에 끼지 않게
			b.sleeping = false
			b.linear_velocity.z = 0.4
		if clink_t <= 0 and p.y < 0.07 and b.linear_velocity.length() > 1.1:
			clink_t = 0.045
			clinked.emit(b.linear_velocity.length())
	for i in range(falling.size() - 1, -1, -1):
		var f: Array = falling[i]
		f[1].y -= 9.0 * dt
		f[2] += dt
		f[0].position += f[1] * dt
		f[0].rotate_x(dt * 9.0)
		if f[2] > 0.55:
			f[0].queue_free()
			falling.remove_at(i)


## 바닥 돈이 소용돌이치며 입으로 빨려 들어간다. 가까운 것부터
func _sucking(dt: float) -> void:
	suck_t += dt
	var to := mouth + Vector3(0, 0.02, -0.25)
	for i in range(bodies.size() - 1, -1, -1):
		var b := bodies[i]
		if b.freeze == false:
			b.freeze = true
			b.collision_layer = 0
			b.set_meta("go", 0.35 + b.position.distance_to(mouth) * 0.42 + randf() * 0.35)
			b.set_meta("vel", Vector3.ZERO)
		var wait: float = b.get_meta("go") - suck_t
		if wait > 0.0:
			if wait < 0.5: b.position += Vector3(randf_range(-1, 1), randf() * 0.5, randf_range(-1, 1)) * 0.006 # 들썩인다
			continue
		var d := to - b.position
		var v: Vector3 = b.get_meta("vel")
		v += (d.normalized() * 15.0 + Vector3(-d.z, 1.2, d.x) * 2.4) * dt
		v = v.lerp(d.normalized() * v.length(), minf(1.0, dt * 5.0))
		b.set_meta("vel", v)
		b.position += v * dt
		b.rotate(Vector3(0.6, 0.64, 0.48), dt * 13.0)
		if d.length() < 0.28 or -wait > 1.6:
			bodies.remove_at(i)
			b.queue_free()
			if clink_t <= 0:
				clink_t = 0.03
				clinked.emit(3.0)
	if bodies.is_empty() and suck_t > 0.6: suck_t = -1.0
