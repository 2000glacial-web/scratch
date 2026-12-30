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
var hat := Node3D.new() ## 동물 세트
var flowers := Node3D.new() ## 식물 세트
## 쥐가 지나는 길: 테이블 모서리 → 복권 더미 → 널빤지 다리 → 판매기. 끝점은 main이 판매기 자리에 맞춘다
var path: Array[Vector3] = [Vector3(0.9, 0.76, -0.42), Vector3(0.62, 0.765, -0.2), Vector3(0.66, 0.765, 0.02), Vector3(0.9, 0.765, -0.36), Vector3(1.14, 0.78, -0.12)]
var plank := Node3D.new()
var belt := Node3D.new() ## 복권 자동 판매: 테이블에서 판매기로 가는 작은 벨트
var ribs: Array[MeshInstance3D] = []
var slide := 0.0
var moving := 0.0 ## 벨트가 더 도는 시간


func _ready() -> void:
	add_child(rat)
	var body := Deco.dress(preload("res://art/models/rat.glb").instantiate())
	rat.add_child(body)
	rat.add_child(hat)
	hat.add_child(Deco.model("hat"))
	hat.position = Vector3(0, 0.083, -0.062)
	hat.rotation_degrees = Vector3(14, 0, 9)
	hat.scale = Vector3.ONE * 1.35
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

	add_child(belt)
	var from := path[3] + Vector3(-0.06, 0, 0)
	belt.look_at_from_position((from + path[4]) / 2.0, path[4])
	var len_ := from.distance_to(path[4])
	var rubber := K.flat(Color(0.035, 0.035, 0.04), 0.0, 0.8)
	K.box(belt, Vector3(0.2, 0.012, len_), rubber, Vector3.ZERO)
	for x in [-1, 1]:
		K.box(belt, Vector3(0.018, 0.04, len_ + 0.03), K.tex("amber", 2.0, 0.4, 0.6), Vector3(x * 0.108, 0.0, 0))
	for z in [-1, 1]:
		K.cyl(belt, 0.018, 0.2, K.flat(Color(0.7, 0.72, 0.75), 0.7, 0.3), Vector3(0, -0.006, z * len_ / 2), Vector3(0, 0, 90), -1, 8)
	for i in 6:
		ribs.append(K.box(belt, Vector3(0.19, 0.005, 0.012), K.flat(Color(0.3, 0.3, 0.32), 0.2, 0.6), Vector3(0, 0.008, 0)))
	belt.set_meta("len", len_)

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
	crane.add_child(flowers)
	for i in 13: # 지붕과 옆구리의 꽃
		var a := Vector3(-0.1 + cos(i * 2.4) * 0.09, 0.33, sin(i * 2.4) * 0.1) if i < 7 else Vector3(-0.05 + (i - 9.5) * 0.055, 0.185, -0.155)
		K.ball(flowers, 0.017, K.flat(Color(0.95, 0.75, 0.2)), a + Vector3(0, 0.012, 0), Vector3.ONE, 6)
		for k in 5:
			K.ball(flowers, 0.02, K.flat([Color(0.9, 0.3, 0.45), Color(0.95, 0.9, 0.85), Color(0.55, 0.4, 0.85)][i % 3], 0.0, 0.7), a + Vector3(cos(k * TAU / 5) * 0.028, 0.004, sin(k * TAU / 5) * 0.028), Vector3(1, 0.5, 1), 6)
	K.bake(flowers)
	crane.visible = false


func _process(dt: float) -> void:
	t += dt
	belt.visible = game.s.lv.auto > 0
	if belt.visible:
		moving = maxf(0.0, moving - dt)
		slide = fmod(slide + dt * (0.5 if moving > 0 else 0.0), 1.0)
		var l: float = belt.get_meta("len")
		for i in ribs.size():
			ribs[i].position.z = l * (0.5 - fmod(slide + i / 6.0, 1.0))
	hat.visible = game.has_set("animal")
	flowers.visible = game.has_set("plant")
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
