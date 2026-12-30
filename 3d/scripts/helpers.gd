extends Node3D
## 자동화 친구들: 복권을 물어 가는 생쥐와 바닥 돈을 미는 꼬마 크레인

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")

var game: RefCounted
var money: Node3D
var rat := Node3D.new()
var tail: Array[MeshInstance3D] = []
var legs: Array[MeshInstance3D] = []
var card: MeshInstance3D
var crane := Node3D.new()
var arm: Node3D
var wheels: Array[MeshInstance3D] = []
var beacon: StandardMaterial3D
var t := 0.0
## 쥐가 지나는 길: 쥐구멍 → 복권 더미 → 판매기 → 쥐구멍
var path: Array[Vector3] = [Vector3(0.9, 0.76, -0.42), Vector3(0.62, 0.765, -0.2), Vector3(0.66, 0.765, 0.02), Vector3(0.9, 0.765, -0.12), Vector3(1.14, 0.78, -0.12)]


func _ready() -> void:
	add_child(rat)
	var fur := K.flat(Color(0.42, 0.38, 0.36), 0.0, 0.95)
	var pink := K.flat(Color(0.9, 0.55, 0.52), 0.0, 0.8)
	K.ball(rat, 0.045, fur, Vector3(0, 0.045, 0.01), Vector3(0.85, 0.85, 1.45), 8)
	K.ball(rat, 0.032, fur, Vector3(0, 0.058, -0.068), Vector3(0.9, 0.9, 1.25), 8)
	K.ball(rat, 0.008, pink, Vector3(0, 0.055, -0.108))
	for x in [-1, 1]:
		K.cyl(rat, 0.018, 0.006, pink, Vector3(x * 0.024, 0.09, -0.052), Vector3(70, x * 20, 0), -1, 8)
		K.ball(rat, 0.0055, K.flat(Color(0.02, 0.02, 0.02), 0.0, 0.1), Vector3(x * 0.017, 0.07, -0.095))
		for z in [-0.03, 0.045]:
			legs.append(K.box(rat, Vector3(0.012, 0.02, 0.016), pink, Vector3(x * 0.026, 0.01, z)))
	for i in 6:
		tail.append(K.ball(rat, 0.009 - i * 0.001, pink, Vector3(0, 0.03, 0.07 + i * 0.022)))
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://art/ticket_cash.png")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	card = K.plane(rat, Vector2(0.24, 0.15), m, Vector3(0, 0.05, -0.15), Vector3(-70, 0, 0))
	rat.visible = false

	add_child(crane)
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
	rat.scale = Vector3.ONE * 1.35
	for k in legs.size():
		legs[k].position.y = 0.01 + (0.01 * maxf(0.0, sin(t * 30.0 + k * PI)) if busy else 0.0)
	for k in tail.size():
		tail[k].position.x = sin(t * 9.0 - k * 0.7) * 0.006 * k
	card.visible = r.has("card") and not r.card.is_empty()


func _draw_crane() -> void:
	crane.visible = game.s.lv.crane > 0
	if not crane.visible:
		return
	var x := lerpf(-3.3, 2.1, game.crane.x)
	var old := crane.position.x
	crane.position = Vector3(x, 0.002 * sin(t * 40.0), -1.92)
	var push: bool = game.crane.dir > 0
	arm.rotation.z = lerpf(arm.rotation.z, 0.0 if push else 0.75, 0.12) # 돌아갈 때는 삽을 든다
	for w in wheels:
		w.rotation.y = -x / 0.06
	beacon.emission_energy_multiplier = 1.0 + 3.0 * maxf(0.0, sin(t * 7.0))
	var v := (x - old) / maxf(0.001, get_process_delta_time())
	if push and v > 0 and v < 20:
		for b in money.bodies:
			if b.visible and b.position.y < 0.3 and b.position.x > x - 0.5 and b.position.x < x + 0.34 and absf(b.position.z + 1.92) < 0.75:
				b.sleeping = false
				b.linear_velocity = Vector3(maxf(b.linear_velocity.x, v * 1.12 + 0.12), minf(b.linear_velocity.y, 0.2), b.linear_velocity.z * 0.8 - (b.position.z + 1.92) * 0.3)
