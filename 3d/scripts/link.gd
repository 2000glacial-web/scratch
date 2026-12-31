extends Node3D
## 보너스 길: 슬롯에서 따면 위로 동전이 솟아, 기계들 위에 걸린 붉은 홈통을 타고 동전 밀기로 굴러 들어간다.
## 돈을 넣는 투명한 관과 헷갈리지 않게 뚜껑이 없고, 붉고, 전구가 달렸다

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const MAX := 200
const R := 0.066 ## 동전 반지름
const BULBS := 30

var game: RefCounted
var machines: Node3D
var way: Array[Vector3] = [] ## 동전이 지나는 길
var far: Array[float] = [0.0] ## 길의 시작부터 각 꺾이는 곳까지
var coins := MultiMesh.new()
var bulbs := MultiMesh.new()
var chase := 0.0
var glow := 0.0


func _ready() -> void:
	var a: Vector3 = machines.node.slot.to_global(Vector3(-0.35, 2.34, 0.12)) # 슬롯 위의 구멍
	var b: Vector3 = machines.node.push.to_global(Vector3(0.35, 2.34, 0.12)) # 동전 밀기 위의 깔때기
	var a2 := a + Vector3(-0.12, 0.3, 0.02)
	var b2 := b + Vector3(0.1, 0.17, 0.02)
	way = [a - Vector3(0, 0.12, 0), a + Vector3(0, 0.3, 0.01), a2, b2, b + Vector3(0, 0.12, 0), b - Vector3(0, 0.12, 0)]
	for i in way.size() - 1:
		far.append(far[i] + way[i].distance_to(way[i + 1]))
	var set_ := Node3D.new()
	add_child(set_)
	var red := K.flat(Color(0.75, 0.07, 0.04), 0.2, 0.4)
	red.emission_enabled = true
	red.emission = Color(0.8, 0.05, 0.02)
	red.emission_energy_multiplier = 0.35
	var gold := K.tex("amber", 2.0, 0.6, 0.45)
	var mid := (a2 + b2) / 2
	var yaw := -rad_to_deg(atan2(b2.z - a2.z, b2.x - a2.x)) + 180.0
	var tilt := rad_to_deg(asin((a2.y - b2.y) / a2.distance_to(b2)))
	var bed := Node3D.new()
	bed.position = mid
	bed.rotation_degrees = Vector3(0, yaw, tilt)
	set_.add_child(bed)
	var l := a2.distance_to(b2) + 0.1
	K.box(bed, Vector3(l, 0.02, 0.17), red, Vector3(0, -R - 0.012, 0))
	K.box(bed, Vector3(l, 0.055, 0.02), red, Vector3(0, -R + 0.012, 0.09)) # 앞쪽 턱은 낮아서 동전이 보인다
	K.box(bed, Vector3(l, 0.12, 0.02), red, Vector3(0, -R + 0.045, -0.09))
	K.box(bed, Vector3(l, 0.014, 0.026), gold, Vector3(0, -R + 0.112, -0.09))
	for i in 5: # 천장에 매단 쇠줄
		var x := lerpf(-l / 2 + 0.25, l / 2 - 0.25, i / 4.0)
		K.cyl(bed, 0.009, 0.5, gold, Vector3(x, 0.24, -0.1), Vector3.ZERO, -1, 6)
	for q in [a, b]: # 솟는 구멍과 받는 깔때기
		K.cyl(set_, 0.11, 0.1, gold, q + Vector3(0, 0.05, 0), Vector3.ZERO, 0.15, 14)
	K.bake(set_)
	var c := CylinderMesh.new()
	c.top_radius = R
	c.bottom_radius = R
	c.height = 0.022
	c.radial_segments = 14
	c.rings = 1
	c.material = K.glow(Color(1.0, 0.72, 0.2), 0.9)
	_many(coins, c, MAX)
	var ball := SphereMesh.new()
	ball.radius = 0.017
	ball.height = 0.034
	ball.radial_segments = 8
	ball.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	ball.material = m
	bulbs.use_colors = true
	_many(bulbs, ball, BULBS)
	bulbs.visible_instance_count = BULBS
	for i in BULBS:
		bulbs.set_instance_transform(i, Transform3D(Basis(), a2.lerp(b2, (i + 0.5) / BULBS) + Vector3(0, -R + 0.012, 0.108)))


func _many(mm: MultiMesh, mesh: Mesh, n: int) -> void:
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _process(dt: float) -> void:
	visible = game.opened("push")
	if not visible:
		return
	var n := 0
	for e in game.link:
		var big: bool = e.n >= 20
		for k in range(e.i, e.n):
			var u: float = (e.t - k * e.gap) / D.LINK_T
			if u < 0.0 or n >= MAX:
				break
			coins.set_instance_transform(n, _at(minf(u, 1.0), k, big))
			n += 1
	coins.visible_instance_count = n
	glow = move_toward(glow, 1.0 if n else 0.0, dt * (6.0 if n else 1.5))
	chase += dt * (4.0 + 22.0 * glow)
	for i in BULBS: # 동전이 가는 쪽으로 불빛이 달린다
		var on := clampf(1.0 - fposmod(chase - i, 6.0) / 3.0, 0.0, 1.0)
		bulbs.set_instance_color(i, Color(1.0, 0.75, 0.3) * lerpf(0.22 + 0.2 * on, 0.5 + 2.2 * on, glow))


func _at(u: float, k: int, big: bool) -> Transform3D:
	var s := u * far[-1]
	var i := 0
	while i < way.size() - 2 and s > far[i + 1]:
		i += 1
	var at := way[i].lerp(way[i + 1], (s - far[i]) / (far[i + 1] - far[i]))
	if i == 2: # 홈통 위: 굴러가고, 많을 때는 서로 부딪혀 튀어 오른다
		at.z += (k % 3 - 1) * 0.04
		if big:
			at.y += absf(sin(s * 5.0 + k * 1.7)) * 0.09 * (0.4 + 0.6 * float(k * 7 % 5) / 4.0)
		return Transform3D(Basis(Vector3(0, 0, 1), s / R + k) * Basis(Vector3.RIGHT, PI / 2), at)
	return Transform3D(Basis(Vector3(1, 0, 0.3).normalized(), s * 14.0 + k * 1.3), at)
