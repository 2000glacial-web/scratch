extends RefCounted
## 도구 여섯 개의 모형. 손에 쥔 모습과 상점의 그림에 같이 쓴다

const K := preload("res://scripts/kit.gd")
const YEL := Color("e8a91c")
const RED := Color("c9281d")
const DARK := Color(0.05, 0.055, 0.07)


static func ring(p: Node3D, r: float, w: float, mat: Material, at := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = r - w
	t.outer_radius = r + w
	t.rings = 40
	t.ring_segments = 10
	return K.mesh(p, t, mat, at, rot)


static func make(tool: int) -> Node3D:
	var n := Node3D.new()
	match tool:
		0: # 큰 손: 집게손
			var glove := K.flat(Color("f4ead2"), 0, 0.8)
			K.ball(n, 0.16, glove, Vector3.ZERO, Vector3(1.0, 0.5, 1.05), 18)
			for i in 4:
				var x := -0.115 + i * 0.077
				var c := CapsuleMesh.new()
				c.radius = 0.042
				c.height = [0.25, 0.3, 0.3, 0.24][i]
				K.mesh(n, c, glove, Vector3(x * 1.1, 0.01, -0.22 - [0.0, 0.03, 0.03, 0.0][i]), Vector3(-78, 0, 0)).rotation.y = -x * 1.6
			var th := CapsuleMesh.new()
			th.radius = 0.046
			th.height = 0.24
			K.mesh(n, th, glove, Vector3(-0.19, 0, -0.02), Vector3(-80, 0, 0)).rotation.y = 0.9
			K.cyl(n, 0.12, 0.1, K.flat(RED, 0, 0.6), Vector3(0, 0, 0.2), Vector3(90, 0, 0), -1, 20)
		1: # 돋보기: 알의 반지름이 1인 크기로 만들어 늘린다
			ring(n, 1.0, 0.045, K.flat(YEL, 0.7, 0.3))
			K.cyl(n, 0.05, 0.3, K.flat(YEL, 0.7, 0.3), Vector3(0.82, 0, 0.82), Vector3(90, 45, 0), -1, 14)
			K.cyl(n, 0.09, 0.85, K.flat(RED, 0, 0.5), Vector3(1.18, 0, 1.18), Vector3(90, 45, 0), 0.07, 14)
		2: # 금속 탐지기
			ring(n, 1.0, 0.1, K.flat(Color(0.12, 0.13, 0.15), 0.3, 0.4))
			K.cyl(n, 0.055, 2.2, K.flat(Color(0.75, 0.77, 0.8), 0.8, 0.3), Vector3(-1.4, 0.5, 1.4), Vector3(63, -45, 0), -1, 12)
			var lamp := K.ball(n, 0.13, K.glow(Color(1, 0.1, 0.05), 0.2), Vector3(-0.71, 0.14, 0.71), Vector3.ONE, 14)
			lamp.name = "Lamp"
		3: machine(n)
		4: # 컨베이어
			K.box(n, Vector3(1.0, 0.07, 0.34), K.flat(DARK, 0, 0.9), Vector3(0, 0.3, 0))
			for z in [-0.18, 0.18]: K.box(n, Vector3(1.02, 0.1, 0.03), K.flat(YEL, 0.3, 0.5), Vector3(0, 0.3, z))
			for x in [-0.4, 0.4]: for z in [-0.15, 0.15]: K.box(n, Vector3(0.05, 0.28, 0.05), K.flat(Color(0.3, 0.32, 0.36), 0.6, 0.4), Vector3(x, 0.14, z))
			for i in 3: K.box(n, Vector3(0.17, 0.03, 0.25), K.flat(Color("2b93c8"), 0.2, 0.4), Vector3(-0.32 + i * 0.3, 0.355, 0))
		5: # 트럭
			K.box(n, Vector3(0.62, 0.36, 0.38), K.flat(Color("2b6fb0"), 0.1, 0.6), Vector3(-0.14, 0.34, 0))
			K.box(n, Vector3(0.24, 0.28, 0.36), K.flat(YEL, 0.2, 0.4), Vector3(0.32, 0.27, 0))
			K.box(n, Vector3(0.02, 0.11, 0.3), K.flat(Color(0.5, 0.75, 0.9), 0.3, 0.2), Vector3(0.442, 0.33, 0))
			for x in [-0.32, 0.3]: K.cyl(n, 0.085, 0.42, K.flat(DARK, 0, 0.9), Vector3(x, 0.09, 0), Vector3(90, 0, 0), -1, 18)
	return n


## 자동 개봉기: 위로 팩이 들어가고 앞으로 카드와 동전이 나온다
static func machine(n: Node3D) -> void:
	var body := K.flat(Color("2c7d6b"), 0.3, 0.5)
	var steel := K.flat(Color(0.62, 0.65, 0.7), 0.85, 0.35)
	K.box(n, Vector3(0.78, 0.62, 0.6), body, Vector3(0, 0.42, 0))
	K.box(n, Vector3(0.84, 0.08, 0.66), K.flat(YEL, 0.3, 0.5), Vector3(0, 0.1, 0))
	K.box(n, Vector3(0.84, 0.05, 0.66), K.flat(YEL, 0.3, 0.5), Vector3(0, 0.74, 0))
	for s in [[Vector3(0, 0.95, -0.24), Vector3(0.74, 0.4, 0.02), Vector3(-20, 0, 0)], [Vector3(0, 0.95, 0.24), Vector3(0.74, 0.4, 0.02), Vector3(20, 0, 0)], [Vector3(-0.33, 0.95, 0), Vector3(0.02, 0.4, 0.5), Vector3(0, 0, 18)], [Vector3(0.33, 0.95, 0), Vector3(0.02, 0.4, 0.5), Vector3(0, 0, -18)]]:
		K.box(n, s[1], steel, s[0], s[2])
	K.box(n, Vector3(0.52, 0.2, 0.02), K.flat(Color(0.01, 0.01, 0.015)), Vector3(0, 0.3, 0.302))
	K.box(n, Vector3(0.56, 0.02, 0.26), steel, Vector3(0, 0.17, 0.4), Vector3(28, 0, 0))
	var drum := Node3D.new()
	drum.name = "Drum"
	drum.position = Vector3(0, 0.56, 0.31)
	n.add_child(drum)
	K.cyl(drum, 0.1, 0.03, steel, Vector3.ZERO, Vector3(90, 0, 0), -1, 24)
	for i in 3: K.box(drum, Vector3(0.18, 0.025, 0.02), K.flat(RED, 0.2, 0.4), Vector3(0, 0, 0.02), Vector3(0, 0, i * 60))
	var l := K.ball(n, 0.04, K.glow(Color(0.2, 1, 0.3), 1.5), Vector3(0.31, 0.62, 0.3), Vector3.ONE, 14)
	l.name = "Lamp"


## 상점에 붙일 그림을 모형에서 바로 찍는다
static func icon(parent: Node, tool: int) -> SubViewport:
	var v := SubViewport.new()
	v.size = Vector2i(160, 160)
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	parent.add_child(v)
	var n := make(tool)
	v.add_child(n)
	var at: Vector3 = [Vector3(0, 0, -0.06), Vector3(0.35, 0, 0.35), Vector3(-0.7, 0.3, 0.7), Vector3(0, 0.55, 0), Vector3(0, 0.2, 0), Vector3(0.03, 0.24, 0)][tool]
	var size: float = [0.72, 3.3, 4.2, 1.5, 1.15, 1.0][tool]
	if tool == 2: n.get_node("Lamp").material_override.emission_energy_multiplier = 2.0
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = size
	v.add_child(c)
	c.look_at_from_position(at + Vector3(0.25, 0.9 if tool < 3 else 0.5, 0.75).normalized() * 6.0, at)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.88, 1.0)
	e.ambient_light_energy = 0.8
	c.environment = e
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-50, 30, 0)
	l.light_energy = 1.6
	v.add_child(l)
	return v
