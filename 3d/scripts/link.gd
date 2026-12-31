extends Node3D
## 보너스 길: 슬롯에서 따면 위로 동전이 솟아, 기계들 위의 붉은 비탈길을 굴러 내려가 동전 밀기의 깔때기로 떨어진다.
## 돈을 넣는 투명한 관과 헷갈리지 않게 뚜껑이 없고, 붉고, 앞에 가는 쪽을 가리키는 화살표 등이 달렸다.
## 동전 밀기가 열리기 전에는 끝 토막이 내려앉아 끊겨 있다

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const MAX := 200
const R := 0.088 ## 동전 반지름
const ARROWS := 16
const CUT := 0.76 ## 끊어지는 자리 (길의 비율)
const BAND := 0.15 ## 화살표 등이 달린 앞판의 높이

var game: RefCounted
var machines: Node3D
var way: Array[Vector3] = [] ## 동전이 지나는 길
var far: Array[float] = [0.0] ## 길의 시작부터 각 꺾이는 곳까지
var coins := MultiMesh.new()
var lamps: Array[MultiMesh] = [] ## 화살표 등: 이어진 토막, 끊어지는 토막
var tail := Node3D.new() ## 끊어지는 끝 토막
var tail_rest := Vector3.ZERO
var mouths: Array[StandardMaterial3D] = [] ## 슬롯의 나오는 구멍, 동전 밀기의 깔때기 테두리
var lit := [0.0, 0.0]
var chase := 0.0
var glow := 0.0


func _ready() -> void:
	var a: Vector3 = machines.node.slot.to_global(Vector3(-0.3, machines.TOP, 0.14)) # 슬롯 위의 구멍
	var b: Vector3 = machines.node.push.to_global(Vector3(0.2, machines.TOP, 0.14)) # 동전 밀기 위의 깔때기
	var a2 := a + Vector3(-0.2, 0.5, 0.0)
	var b2 := b + Vector3(0.22, 0.31, 0.0)
	way = [a - Vector3(0, 0.1, 0), a + Vector3(0, 0.56, 0), a2, b2, b + Vector3(0, 0.24, 0), b - Vector3(0, 0.1, 0)]
	for i in way.size() - 1:
		far.append(far[i] + way[i].distance_to(way[i + 1]))
	var red := K.flat(Color(0.75, 0.07, 0.04), 0.2, 0.4)
	red.emission_enabled = true
	red.emission = Color(0.8, 0.05, 0.02)
	red.emission_energy_multiplier = 0.3
	var gold := K.tex("amber", 2.0, 0.6, 0.45)
	var dark := K.flat(Color(0.05, 0.015, 0.012), 0.2, 0.5)
	var long := a2.distance_to(b2)
	var rot := Vector3(0, -rad_to_deg(atan2(b2.z - a2.z, b2.x - a2.x)) + 180.0, rad_to_deg(asin((a2.y - b2.y) / long)))
	var ball := PrismMesh.new() # 화살표: 가는 쪽을 가리키는 세모
	ball.size = Vector3(0.1, 0.085, 0.012)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	ball.material = m
	for part in 2:
		var u0: float = [0.0, CUT][part]
		var u1: float = [CUT, 1.0][part]
		var bed := Node3D.new() # 이어지는 쪽 끝이 가운데. -x가 동전이 가는 쪽
		bed.position = a2.lerp(b2, u0)
		bed.rotation_degrees = rot
		if part:
			tail = bed
			tail_rest = rot
		add_child(bed)
		var set_ := Node3D.new()
		bed.add_child(set_)
		var l := long * (u1 - u0) + (0.08 if part == 0 else 0.0)
		var mid := -long * (u1 - u0) / 2.0 + (0.04 if part == 0 else 0.0)
		K.box(set_, Vector3(l, 0.025, 0.24), red, Vector3(mid, -R - 0.015, 0))
		K.box(set_, Vector3(l, BAND, 0.03), dark, Vector3(mid, -R - 0.02 - BAND / 2 + 0.03, 0.125))
		for y in [0.03, 0.03 - BAND]: # 앞판의 위아래 붉은 테두리. 위 테두리는 낮아서 동전이 보인다
			K.box(set_, Vector3(l, 0.022, 0.045), red, Vector3(mid, -R - 0.02 + y, 0.13))
		K.box(set_, Vector3(l, 0.13, 0.02), red, Vector3(mid, -R + 0.05, -0.12))
		for x in ([0.12, 0.5, 0.88] if part == 0 else [0.6]): # 천장에 매단 쇠줄
			K.cyl(set_, 0.01, 0.6, gold, Vector3(-long * (u1 - u0) * x, 0.3, -0.13), Vector3.ZERO, -1, 6)
		K.bake(set_)
		var mm := MultiMesh.new()
		mm.use_colors = true
		var k: int = ceili(ARROWS * CUT)
		var n: int = [k, ARROWS - k][part]
		_many(mm, ball, n, bed)
		mm.visible_instance_count = n
		for i in n:
			var u := (i + (0 if part == 0 else k) + 0.5) / ARROWS
			mm.set_instance_transform(i, Transform3D(Basis(Vector3(0, 0, 1), PI / 2), Vector3(-(u - u0) * long, -R - 0.02 - BAND / 2 + 0.03, 0.146)))
		lamps.append(mm)
	var ends := Node3D.new() # 솟아 나오는 굴뚝과 받는 깔때기
	add_child(ends)
	K.cyl(ends, 0.17, 0.26, red, a + Vector3(0, 0.13, 0), Vector3.ZERO, 0.13, 18)
	K.cyl(ends, 0.115, 0.02, dark, a + Vector3(0, 0.262, 0), Vector3.ZERO, -1, 18)
	K.cyl(ends, 0.1, 0.17, red, b + Vector3(0, 0.085, 0), Vector3.ZERO, 0.24, 18)
	K.cyl(ends, 0.215, 0.01, dark, b + Vector3(0, 0.168, 0), Vector3.ZERO, -1, 18)
	K.bake(ends)
	for q in [[a + Vector3(0, 0.26, 0), 0.135], [b + Vector3(0, 0.17, 0), 0.24]]:
		var ring := TorusMesh.new()
		ring.inner_radius = q[1] - 0.025
		ring.outer_radius = q[1] + 0.015
		ring.rings = 24
		ring.ring_segments = 6
		mouths.append(K.glow(Color(1.0, 0.7, 0.2), 0.3))
		K.mesh(self, ring, mouths[-1], q[0])
	var c := CylinderMesh.new()
	c.top_radius = R
	c.bottom_radius = R
	c.height = 0.03
	c.radial_segments = 16
	c.rings = 1
	c.material = K.glow(Color(1.0, 0.72, 0.2), 0.9)
	_many(coins, c, MAX, self)
	coins.visible_instance_count = 0


func _many(mm: MultiMesh, mesh: Mesh, n: int, p: Node3D) -> void:
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)


func _process(dt: float) -> void:
	var open: bool = game.opened("push")
	# 동전 밀기의 셔터가 올라가는 동안 끝 토막이 들려서 이어진다
	var off: float = machines.roll.push if open else 1.0
	tail.rotation_degrees = tail_rest + Vector3(0, 0, 26.0 * smoothstep(0.0, 1.0, off))
	var n := 0
	var head := [] # 묶음마다 맨 앞 동전의 자리 (비탈길의 비율)
	for e in game.link:
		var big: bool = e.n >= 20
		var u0: float = clampf((e.t / D.LINK_T * far[-1] - far[2]) / (far[3] - far[2]), -0.1, 1.0 + (e.n - 1) * e.gap / D.LINK_T)
		head.append([u0, u0 - (e.n - 1) * e.gap / D.LINK_T])
		for k in range(e.i, e.n):
			var u: float = (e.t - k * e.gap) / D.LINK_T
			if u < 0.0 or n >= MAX:
				break
			if u < 0.12:
				lit[0] = 1.0
			if u > 0.95:
				lit[1] = 1.0
				machines.hit("push", 0.7)
			coins.set_instance_transform(n, _at(minf(u, 1.0), k, big))
			n += 1
	coins.visible_instance_count = n
	for i in 2:
		lit[i] = maxf(0.0, lit[i] - dt * 1.6)
		mouths[i].emission_energy_multiplier = (0.35 if open else 0.05) + 3.0 * lit[i]
	glow = move_toward(glow, 1.0 if n else 0.0, dt * (6.0 if n else 1.5))
	chase += dt * 3.0
	var at := 0
	for mm in lamps:
		for i in mm.instance_count:
			var x := (at + 0.5) / ARROWS
			at += 1
			var idle := clampf(1.0 - fposmod(chase - at, 8.0) / 3.0, 0.0, 1.0) # 쉴 때도 가는 쪽으로 천천히 흐른다
			var k := 0.16 + 0.25 * idle if open else 0.05
			for h in head: # 동전이 지나온 화살표는 환하게 켜져 있다
				if x <= h[0] + 0.03:
					k = maxf(k, lerpf(1.7, 0.75, clampf((h[1] - x) * 2.0, 0.0, 1.0)))
			mm.set_instance_color(i, Color(1.0, 0.72, 0.22) * k)


func _at(u: float, k: int, big: bool) -> Transform3D:
	var s := u * far[-1]
	var i := 0
	while i < way.size() - 2 and s > far[i + 1]:
		i += 1
	var at := way[i].lerp(way[i + 1], (s - far[i]) / (far[i + 1] - far[i]))
	if i == 2: # 비탈길: 굴러가고, 많을 때는 서로 부딪혀 튀어 오른다
		at.z += (k % 3 - 1) * 0.055
		if big:
			at.y += absf(sin(s * 5.0 + k * 1.7)) * 0.1 * (0.4 + 0.6 * float(k * 7 % 5) / 4.0)
		return Transform3D(Basis(Vector3(0, 0, 1), s / R + k) * Basis(Vector3.RIGHT, PI / 2), at)
	return Transform3D(Basis(Vector3(1, 0, 0.3).normalized(), s * 9.0 + k * 1.3), at)
