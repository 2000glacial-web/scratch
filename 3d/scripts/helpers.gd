extends Node3D
## 자동화 친구들: 복권을 물어 가는 생쥐와 바닥 돈을 미는 꼬마 크레인

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const Deco := preload("res://scripts/deco.gd")

var game: RefCounted
var money: Node3D
var rat := Node3D.new()
var tail: Array[Node3D] = []
var legs: Array[Node3D] = []
var card: MeshInstance3D
var crane := Node3D.new()
var arm: Node3D
var wheels: Array[MeshInstance3D] = []
var beacon: StandardMaterial3D
var t := 0.0
## 쥐가 지나는 길: 테이블 모서리 → 복권 더미 → 널빤지 다리 → 판매기. 끝점은 main이 판매기 자리에 맞춘다
var path: Array[Vector3] = [Vector3(0.9, 0.76, -0.42), Vector3(0.62, 0.765, -0.2), Vector3(0.66, 0.765, 0.02), Vector3(0.9, 0.765, -0.36), Vector3(1.14, 0.78, -0.12)]
var plank := Node3D.new()


func _ready() -> void:
	add_child(rat)
	var body := Deco.dress(preload("res://art/models/rat.glb").instantiate())
	rat.add_child(body)
	for i in 4:
		legs.append(body.find_child("leg%d" % i, true, false))
	for i in 9: # 꼬리 마디는 앞 마디에 매달려 있다
		tail.append(body.find_child("tail%d" % i, true, false))
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://art/ticket_cash.png")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	card = K.plane(rat, Vector2(0.24, 0.15), m, Vector3(0, 0.05, -0.15), Vector3(-70, 0, 0))
	rat.visible = false
	add_child(plank) # 쥐가 건너는 널빤지
	plank.position = (path[3] + path[4]) / 2.0 + Vector3(0, -0.012, 0)
	plank.look_at_from_position(plank.position, path[4] + Vector3(0, -0.012, 0))
	K.box(plank, Vector3(0.1, 0.015, path[3].distance_to(path[4]) + 0.12), K.tex("wood", 2.0, 0.0, 0.8), Vector3.ZERO)

	add_child(crane)
	crane.rotation_degrees.y = 180 # 왼쪽 구석으로 민다
	var y := K.tex("amber", 2.0, 0.4, 0.6)
	var dk := K.tex("dark", 2.0, 0.5)
	K.box(crane, Vector3(0.3, 0.09, 0.3), y, Vector3(-0.05, 0.13, 0))
	K.box(crane, Vector3(0.16, 0.15, 0.18), y, Vector3(-0.1, 0.25, 0))
	K.box(crane, Vector3(0.02, 0.08, 0.13), K.glow(Color(0.5, 0.9, 1.0), 0.7), Vector3(-0.015, 0.27, 0))
	for x in [-0.15, 0.05]:
		for z in [-0.15, 0.15]:
			wheels.append(K.cyl(crane, 0.06, 0.05, dk, Vector3(x, 0.06, z), Vector3(90, 0, 0), -1, 8))
	arm = Node3D.new()
	arm.position = Vector3(0.08, 0.15, 0)
	crane.add_child(arm)
	for z in [-0.12, 0.12]:
		K.box(arm, Vector3(0.18, 0.03, 0.03), dk, Vector3(0.08, -0.03, z))
	K.box(arm, Vector3(0.03, 0.17, 1.2), K.tex("red", 1.5, 0.5), Vector3(0.18, -0.055, 0), Vector3(0, 0, 8))
	beacon = K.glow(Color(1.0, 0.5, 0.1), 2.0)
	K.cyl(crane, 0.022, 0.04, beacon, Vector3(-0.1, 0.345, 0))
	crane.visible = false


func _process(dt: float) -> void:
	t += dt
	_draw_rat()
	_draw_crane()


func _draw_rat() -> void:
	var r: Dictionary = game.rat
	rat.visible = not r.is_empty()
	plank.visible = game.s.lv.rat > 0
	if r.is_empty():
		return
	var u: float = clampf(r.t, 0.0, 1.0)
	var f := clampf(u / 0.45, 0, 1) * 2.0 if u < 0.45 else 2.0 + clampf((u - 0.5) / 0.45, 0, 1) * 2.0
	var i := mini(int(f), path.size() - 2)
	var at := path[i].lerp(path[i + 1], f - i)
	var to := path[i + 1] - path[i]
	var busy := u < 0.44 or u > 0.5
	rat.position = at + Vector3(0, absf(sin(t * 22.0)) * 0.008 if busy else 0.0, 0)
	rat.rotation.y = lerp_angle(rat.rotation.y, atan2(-to.x, -to.z), 0.25)
	rat.rotation.x = lerpf(rat.rotation.x, atan2(to.y, Vector2(to.x, to.z).length()), 0.25)
	rat.scale = Vector3.ONE * 1.35
	for k in legs.size():
		var a := t * 26.0 + (0.0 if k in [0, 3] else PI) # 대각선 다리끼리 함께 뛴다
		legs[k].position.y = 0.012 * maxf(0.0, sin(a)) if busy else 0.0
		legs[k].rotation.x = cos(a) * 0.55 if busy else 0.0
	for k in tail.size():
		tail[k].rotation = Vector3((0.2 if k < 2 else -0.13) + 0.03 * sin(t * 5.0), sin(t * 9.0 - k * 0.7) * 0.2, 0)
	card.visible = r.has("card") and not r.card.is_empty()


func _draw_crane() -> void:
	crane.visible = game.s.lv.crane > 0
	if not crane.visible:
		return
	var x := lerpf(2.45, -2.25, game.crane.x)
	var old := crane.position.x
	crane.position = Vector3(x, 0.002 * sin(t * 40.0), -1.9)
	var push: bool = game.crane.dir > 0
	arm.rotation.z = lerpf(arm.rotation.z, 0.0 if push else 0.75, 0.12) # 돌아갈 때는 삽을 든다
	for w in wheels:
		w.rotation.y = x / 0.06
	beacon.emission_energy_multiplier = 1.0 + 3.0 * maxf(0.0, sin(t * 7.0))
	var v := (x - old) / maxf(0.001, get_process_delta_time())
	if push and v < 0 and v > -20:
		for b in money.bodies:
			if b.visible and b.position.y < 0.3 and b.position.x < x + 0.5 and b.position.x > x - 0.34 and absf(b.position.z + 1.9) < 0.75:
				b.sleeping = false
				b.linear_velocity = Vector3(minf(b.linear_velocity.x, v * 1.12 - 0.12), minf(b.linear_velocity.y, 0.2), b.linear_velocity.z * 0.8 - (b.position.z + 1.9) * 0.3)
