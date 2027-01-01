extends Node3D
## 대박 카드 네 장의 입체 모형. 카드에서 튀어나오고, 카드첩 위에도 선다

const K := preload("res://scripts/kit.gd")
var kind := 0
var parts := {}
var t := 0.0


func _init(k: int) -> void:
	kind = k
	[_crane, _whale, _lion, _butterfly][k].call()


func _eye(at: Vector3, r := 0.012) -> void:
	K.ball(self, r, K.flat(Color("15204a"), 0.0, 0.2), at)
	K.ball(self, r * 0.35, K.glow(Color.WHITE, 0.6), at + Vector3(r * 0.35, r * 0.4, r * 0.8))


func _tri(p: Node3D, pts: Array, c: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size() / 3:
		for q in [0, 1, 2]: st.add_vertex(pts[i * 3 + q])
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.7
	m.emission_enabled = true # 종이는 얇아서 뒤에서 온 빛도 비친다
	m.emission = c
	m.emission_energy_multiplier = 0.16
	return K.mesh(p, st.commit(), m, Vector3.ZERO)


func _crane() -> void: # 종이접기 학
	var red := Color("e5382b")
	var dark := Color("b82519")
	var a := Vector3(-0.075, 0.01, 0)
	var b := Vector3(0.075, 0.01, 0)
	var low := Vector3(0, -0.06, 0)
	var top := Vector3(0, 0.05, 0)
	for z in [-1, 1]:
		var m := Vector3(0, 0.005, z * 0.045)
		_tri(self, [a, low, m, top, a, m], red)
		_tri(self, [b, low, m, top, b, m], dark)
		var n := Vector3(-0.045, -0.005, z * 0.016) # 목과 꼬리는 가늘게 접은 뿔
		_tri(self, [n, Vector3(-0.06, 0.03, 0), Vector3(-0.15, 0.125, 0), n, Vector3(-0.072, -0.008, 0), Vector3(-0.15, 0.125, 0)], Color("ff8a75") if z > 0 else red)
		var h := Vector3(-0.145, 0.108, z * 0.009)
		_tri(self, [Vector3(-0.15, 0.127, 0), h, Vector3(-0.2, 0.092, 0)], Color("ffc928"))
		var q := Vector3(0.045, -0.005, z * 0.016)
		_tri(self, [q, Vector3(0.06, 0.03, 0), Vector3(0.175, 0.115, 0), q, Vector3(0.075, -0.012, 0), Vector3(0.175, 0.115, 0)], dark if z > 0 else red)
	for z in [-1, 1]:
		var w := Node3D.new()
		w.position = Vector3(0, 0.01, z * 0.01)
		add_child(w)
		_tri(w, [Vector3(-0.055, 0, 0), Vector3(0.055, 0, 0), Vector3(-0.01, 0.03, z * 0.19)], Color("fff3e6"))
		_tri(w, [Vector3(0.0, 0.002, 0), Vector3(0.055, 0.002, 0), Vector3(-0.01, 0.032, z * 0.19)], Color("ffd0c4"))
		parts["w%d" % z] = w
	_eye(Vector3(-0.147, 0.113, 0.006), 0.006)


func _whale() -> void: # 태엽 감는 양철 고래
	var gold := K.flat(Color("eeb33a"), 0.35, 0.35)
	K.ball(self, 0.1, gold, Vector3.ZERO, Vector3(1.35, 0.9, 0.95), 18)
	K.ball(self, 0.098, K.flat(Color("fff0b8"), 0.3, 0.4), Vector3(-0.008, -0.018, 0), Vector3(1.3, 0.78, 0.97), 18)
	for x in [-0.03, 0.045]:
		for i in 7: # 대갈못
			var a := i * PI / 6
			K.ball(self, 0.005, K.flat(Color("a87208"), 0.8, 0.3), Vector3(x, sin(a) * 0.088 + 0.002, cos(a) * 0.094), Vector3.ONE, 6)
	var tail := Node3D.new()
	tail.position = Vector3(0.11, 0.02, 0)
	add_child(tail)
	K.cyl(tail, 0.045, 0.1, gold, Vector3(0.03, 0.025, 0), Vector3(0, 0, -55), 0.016, 12)
	for z in [-1, 1]: K.ball(tail, 0.045, gold, Vector3(0.085, 0.062, z * 0.035), Vector3(0.7, 0.22, 1.0), 10)
	parts.tail = tail
	for z in [-1, 1]:
		_eye(Vector3(-0.095, 0.012, z * 0.06), 0.011)
		K.ball(self, 0.04, gold, Vector3(-0.02, -0.055, z * 0.1), Vector3(0.9, 0.25, 1.1), 10)
	var key := Node3D.new()
	key.position = Vector3(0, 0.09, 0)
	add_child(key)
	K.cyl(key, 0.006, 0.05, K.flat(Color("8a5a00"), 0.7, 0.3), Vector3(0, 0.02, 0))
	for x in [-1, 1]:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.01
		tm.outer_radius = 0.022
		K.mesh(key, tm, K.flat(Color("f0a500"), 0.8, 0.3), Vector3(x * 0.02, 0.055, 0), Vector3(90, 0, 0))
	parts.key = key


func _lion() -> void: # 솜 넣은 봉제 사자
	var fur := K.flat(Color("ffd27a"), 0, 0.95)
	var mane := K.flat(Color("c8641a"), 0, 1.0)
	K.ball(self, 0.075, fur, Vector3(0, -0.07, -0.01), Vector3(1, 1.05, 0.85), 14)
	var head := Node3D.new()
	head.position = Vector3(0, 0.045, 0.01)
	add_child(head)
	for i in 14:
		var a := i * TAU / 14
		K.ball(head, 0.03, mane if i % 2 else K.flat(Color("a84e10"), 0, 1.0), Vector3(cos(a) * 0.078, sin(a) * 0.078, -0.005), Vector3(1, 1, 0.9), 9)
	K.ball(head, 0.072, fur, Vector3(0, 0, 0.005), Vector3(1, 0.96, 0.8), 16)
	for x in [-1, 1]:
		K.ball(head, 0.02, fur, Vector3(x * 0.058, 0.064, 0.02), Vector3(1, 1, 0.6))
		K.ball(head, 0.02, K.flat(Color("fff0cf"), 0, 1), Vector3(x * 0.014, -0.02, 0.058), Vector3(1, 0.8, 0.7))
		_eye(Vector3(x * 0.028, 0.06, 0.07), 0.01)
		K.ball(self, 0.026, fur, Vector3(x * 0.045, -0.135, 0.035), Vector3(1, 0.7, 1.3))
		K.ball(self, 0.022, fur, Vector3(x * 0.07, -0.055, 0.03), Vector3(0.8, 1.3, 0.9))
	K.ball(head, 0.011, K.flat(Color("8f3f0a"), 0, 0.5), Vector3(0, -0.005, 0.068), Vector3(1.3, 0.9, 0.8))
	K.box(self, Vector3(0.004, 0.08, 0.003), K.flat(Color("8f3f0a")), Vector3(0, -0.06, 0.055)) # 배의 실밥
	for i in 4: K.box(self, Vector3(0.018, 0.003, 0.003), K.flat(Color("8f3f0a")), Vector3(0, -0.035 - i * 0.017, 0.057))
	var tail := Node3D.new()
	tail.position = Vector3(0.06, -0.1, -0.05)
	add_child(tail)
	K.cyl(tail, 0.008, 0.09, fur, Vector3(0.03, 0.03, 0), Vector3(0, 0, -45))
	K.ball(tail, 0.02, mane, Vector3(0.066, 0.066, 0))
	parts.tail = tail
	parts.head = head


func _butterfly() -> void: # 색유리 나비
	K.cyl(self, 0.011, 0.15, K.flat(Color("15204a"), 0.3, 0.3), Vector3(0, 0, 0))
	K.ball(self, 0.017, K.flat(Color("15204a"), 0.3, 0.3), Vector3(0, 0.085, 0))
	for x in [-1, 1]:
		K.ball(self, 0.005, K.glow(Color.WHITE, 0.8), Vector3(x * 0.008, 0.09, 0.014))
		K.cyl(self, 0.002, 0.07, K.flat(Color("15204a")), Vector3(x * 0.018, 0.125, 0), Vector3(0, 0, -x * 28), -1, 5)
		K.ball(self, 0.006, K.flat(Color("15204a")), Vector3(x * 0.034, 0.157, 0))
		var w := Node3D.new()
		w.position.x = x * 0.008
		add_child(w)
		for q in [[[0, 0.03, 0.05, 0.15, 0.17, 0.17], Color("8d4fe0")], [[0, 0.03, 0.17, 0.17, 0.15, 0.05], Color("ffc928")], [[0, 0.03, 0.15, 0.05, 0.06, 0.0], Color("3fe0c8")],
			[[0, 0.0, 0.11, -0.01, 0.13, -0.07], Color("8d4fe0")], [[0, 0.0, 0.13, -0.07, 0.07, -0.14], Color("ff6aa5")], [[0, 0.0, 0.07, -0.14, 0.02, -0.08], Color("5a7bff")]]:
			var g := _tri(w, [Vector3(q[0][0], q[0][1], 0), Vector3(x * q[0][2], q[0][3], 0), Vector3(x * q[0][4], q[0][5], 0)], q[1])
			var m: StandardMaterial3D = g.material_override
			m.emission_enabled = true
			m.emission = q[1]
			m.emission_energy_multiplier = 0.45
			m.roughness = 0.1
			m.metallic_specular = 0.9
			var e := ImmediateMesh.new() # 납 테두리
			e.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
			for i in [0, 1, 2, 0]: e.surface_add_vertex(Vector3((x if i else 1) * q[0][i * 2], q[0][i * 2 + 1], 0.001))
			e.surface_end()
			K.mesh(w, e, K.flat(Color("15204a")), Vector3.ZERO)
		parts["w%d" % x] = w


func _process(dt: float) -> void:
	t += dt
	match kind:
		0:
			for z in [-1, 1]: parts["w%d" % z].rotation.x = -z * (0.75 + sin(t * 4.0) * 0.4)
		1:
			parts.key.rotation.y = t * 3.0
			parts.tail.rotation.y = sin(t * 5.0) * 0.35
		2:
			parts.head.rotation.z = sin(t * 2.4) * 0.14
			parts.tail.rotation.z = sin(t * 5.0) * 0.3
		3:
			for x in [-1, 1]: parts["w%d" % x].rotation.y = -x * (0.45 + sin(t * 5.0) * 0.5)
