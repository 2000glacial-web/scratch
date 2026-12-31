extends Node3D
## 자동화 친구들: 긁은 복권을 물어 가는 생쥐, 복권을 긁는 기계, 바닥 돈을 미는 꼬마 크레인 세 대

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const Deco := preload("res://scripts/deco.gd")

var game: RefCounted
var money: Node3D
var rat := Node3D.new()
var tail: Array[Node3D] = []
var legs: Array[Node3D] = []
var cranes: Array[Dictionary] = [] ## {n, arm, wheels, beacon}
var t := 0.0
var hat := Node3D.new() ## 동물 세트
var flowers := Node3D.new() ## 식물 세트
const REST := Vector3(0.57, 0.755, -0.16) ## 쥐가 쉬는 자리
var ticket: Node3D
## 쥐가 지나는 길: 쉬는 곳 근처 → 복권 더미 → 널빤지 다리 → 판매기. 끝점은 main이 판매기 자리에 맞춘다
var path: Array[Vector3] = [Vector3(0.6, 0.765, -0.13), Vector3(0.68, 0.765, -0.04), Vector3(0.88, 0.765, -0.17), Vector3(1.14, 0.78, -0.12)]
var card: Node3D ## 쥐가 문 복권
var cards: Array[MeshInstance3D] = []
var plank := Node3D.new()
var mech: Node3D ## 긁는 기계의 팔
const MECH := Vector3(0.14, 0.7525, -0.18)
const RIGHT := 2.0 ## 더 가면 판매기에 가린다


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
	rat.visible = false
	rat.position = REST
	card = Node3D.new()
	card.position = Vector3(0, 0.05, -0.15)
	card.rotation_degrees.x = -70
	rat.add_child(card)
	for i in 3:
		var pm := StandardMaterial3D.new()
		pm.cull_mode = BaseMaterial3D.CULL_DISABLED
		cards.append(K.plane(card, Vector2(0.24, 0.15), pm, Vector3(i * 0.012, i * 0.012, -i * 0.008), Vector3(0, 0, i * 5)))
	add_child(plank) # 쥐가 건너는 널빤지
	var a0 := path[2] + Vector3(0, -0.012, 0)
	var a1 := path[3] + Vector3(0, -0.012, 0)
	plank.look_at_from_position((a0 + a1) / 2.0, a1)
	K.box(plank, Vector3(0.1, 0.015, a0.distance_to(a1) + 0.12), K.tex("wood", 2.0, 0.0, 0.8), Vector3.ZERO)
	mech = make_arm()
	mech.position = MECH
	add_child(mech)

	for i in 3:
		cranes.append(_make_crane())
	var crane: Node3D = cranes[0].n
	crane.add_child(flowers)
	for i in 13: # 지붕과 옆구리의 꽃
		var a := Vector3(-0.1 + cos(i * 2.4) * 0.09, 0.33, sin(i * 2.4) * 0.1) if i < 7 else Vector3(-0.05 + (i - 9.5) * 0.055, 0.185, -0.155)
		K.ball(flowers, 0.017, K.flat(Color(0.95, 0.75, 0.2)), a + Vector3(0, 0.012, 0), Vector3.ONE, 6)
		for k in 5:
			K.ball(flowers, 0.02, K.flat([Color(0.9, 0.3, 0.45), Color(0.95, 0.9, 0.85), Color(0.55, 0.4, 0.85)][i % 3], 0.0, 0.7), a + Vector3(cos(k * TAU / 5) * 0.028, 0.004, sin(k * TAU / 5) * 0.028), Vector3(1, 0.5, 1), 6)
	K.bake(flowers)


func _process(dt: float) -> void:
	t += dt
	hat.visible = game.has_set("animal")
	flowers.visible = game.has_set("plant")
	_draw_rat()
	_draw_mech(dt)
	for i in 3:
		_draw_crane(i)


## 쥐는 더미에서 복권을 물고 널빤지를 건너 판매기로 간다. 할 일이 없으면 테이블 구석에서 기다린다
func _draw_rat() -> void:
	rat.visible = game.s.lv.rat > 0
	plank.visible = rat.visible
	if not rat.visible:
		card.visible = false
		return
	var r: Dictionary = game.rat
	var to := REST
	if not r.is_empty():
		var g := D.RAT_GRAB
		var u: float = clampf(r.t / g, 0, 1) if r.t < g else clampf((r.t - g) / (0.94 - g), 0, 1)
		var way: Array = [path[2], path[0], path[1]] if r.t < g else [path[1], path[2], path[3]]
		var f := u * 2.0
		var i := mini(int(f), 1)
		to = way[i].lerp(way[i + 1], f - i)
	var was := rat.position
	rat.position = rat.position.lerp(to, 1.0 - pow(0.00001, get_process_delta_time()))
	var go := rat.position - was
	var run := Vector2(go.x, go.z).length() > 0.0012
	var face := atan2(-go.x, -go.z) if run else rat.rotation.y if not r.is_empty() else 0.6
	rat.rotation.y = lerp_angle(rat.rotation.y, face, 0.25)
	rat.scale = Vector3.ONE * 1.35
	for k in legs.size():
		var a := t * 26.0 + (0.0 if k in [0, 3] else PI) # 대각선 다리끼리 함께 뛴다
		legs[k].position.y = 0.012 * maxf(0.0, sin(a)) if run else 0.0
		legs[k].rotation.x = cos(a) * 0.55 if run else 0.0
	for k in tail.size():
		tail[k].rotation = Vector3((0.2 if k < 2 else -0.13) + 0.03 * sin(t * 5.0), sin(t * (9.0 if run else 3.0) - k * 0.7) * 0.2, 0)
	var list: Array = r.get("cards", [])
	card.visible = not list.is_empty()
	for i in cards.size():
		cards[i].visible = i < list.size()
		if cards[i].visible:
			cards[i].material_override.albedo_texture = load("res://art/ticket_%s.png" % list[i].k)


## 긁는 기계: 테이블 뒤쪽에 박힌 받침, 두 마디 팔, 끝에 달린 스크래퍼
static func make_arm() -> Node3D:
	var n := Node3D.new()
	var y := K.tex("amber", 2.0, 0.4, 0.6)
	var dk := K.tex("dark", 2.0, 0.5)
	var steel := K.flat(Color(0.7, 0.72, 0.75), 0.7, 0.3)
	K.box(n, Vector3(0.2, 0.035, 0.15), dk, Vector3(0, 0.0175, 0))
	K.box(n, Vector3(0.13, 0.12, 0.11), y, Vector3(0, 0.09, 0))
	K.cyl(n, 0.012, 0.02, K.glow(Color(0.3, 1.0, 0.5), 1.8), Vector3(0.035, 0.1, 0.056), Vector3(90, 0, 0), -1, 8)
	var one := Node3D.new()
	one.name = "one"
	one.position.y = 0.17
	n.add_child(one)
	K.cyl(one, 0.042, 0.05, dk, Vector3.ZERO, Vector3.ZERO, -1, 10)
	K.box(one, Vector3(REACH, 0.03, 0.042), y, Vector3(REACH / 2, 0.02, 0))
	var two := Node3D.new()
	two.name = "two"
	two.position = Vector3(REACH, 0.0, 0)
	one.add_child(two)
	K.cyl(two, 0.034, 0.07, dk, Vector3(0, 0.005, 0), Vector3.ZERO, -1, 10)
	K.box(two, Vector3(REACH, 0.024, 0.034), y, Vector3(REACH / 2, -0.018, 0))
	var head := Node3D.new()
	head.name = "head"
	head.position = Vector3(REACH, -0.02, 0)
	two.add_child(head)
	K.cyl(head, 0.024, 0.05, dk, Vector3.ZERO, Vector3.ZERO, -1, 10)
	K.cyl(head, 0.009, 0.1, steel, Vector3(0, -0.05, 0), Vector3.ZERO, -1, 6)
	K.box(head, Vector3(0.024, 0.03, 0.07), K.tex("red", 1.5, 0.5), Vector3(0, -0.095, 0))
	K.box(head, Vector3(0.006, 0.035, 0.075), steel, Vector3(0, -0.125, 0))
	return n


const REACH := 0.42 ## 팔 한 마디의 길이

## 팔 끝을 받침에서 본 자리 (x, z)로 보낸다. down은 날을 내린 정도
static func bend(n: Node3D, at: Vector2, down: float) -> void:
	var d := clampf(at.length(), 0.08, REACH * 1.98)
	var in_ := acos(d / (2.0 * REACH))
	var one: Node3D = n.get_node("one")
	one.rotation.y = -atan2(at.y, at.x) + in_
	one.get_node("two").rotation.y = -2.0 * in_
	var head: Node3D = one.get_node("two/head")
	head.rotation.y = -one.rotation.y - one.get_node("two").rotation.y
	head.position.y = lerpf(0.02, -0.02, down)


var tip := Vector2(0.3, 0.02)
var press := 0.0

func _draw_mech(dt: float) -> void:
	mech.visible = game.s.lv.scratch > 0
	if not mech.visible:
		return
	var busy: bool = game.mech.i >= 0 and ticket.visible
	var to := Vector2(0.3, 0.02) # 쉴 때는 테이블 뒤로 접는다
	if busy: # 한 칸을 좌우로 오가며 긁는다
		var c: Vector3 = ticket.cell(game.mech.i) - MECH
		to = Vector2(c.x + 0.12 * sin(t * 9.0), c.z)
	tip = tip.lerp(to, 1.0 - pow(0.00001, dt))
	press = move_toward(press, 1.0 if busy and absf(tip.y - to.y) < 0.03 else 0.0, dt * 6.0)
	bend(mech, tip, press)


func _draw_crane(i: int) -> void:
	var c := cranes[i]
	var n: Node3D = c.n
	n.visible = game.s.lv.crane > i
	if not n.visible:
		return
	var now := crane_at(i, game.cranes[i].x)
	var push: bool = game.cranes[i].dir > 0
	var go := (crane_at(i, minf(1.0, game.cranes[i].x + 0.03)) - crane_at(i, maxf(0.0, game.cranes[i].x - 0.03))).normalized()
	var old := n.position
	n.position = now + Vector3(0, 0.002 * sin(t * 40.0 + i * 2.0), 0)
	n.rotation.y = atan2(-go.z, go.x)
	c.arm.rotation.z = lerpf(c.arm.rotation.z, 0.0 if push else 0.75, 0.12) # 돌아갈 때는 삽을 든다
	for w in c.wheels:
		w.rotation.y = -now.x / 0.04
	c.beacon.emission_energy_multiplier = 1.0 + 3.0 * maxf(0.0, sin(t * 7.0 + i))
	var v := Vector2(now.x - old.x, now.z - old.z).length() / maxf(0.001, get_process_delta_time())
	if push and v > 0 and v < 20: # 삽 앞에 있는 돈만 민다
		var side := Vector3(-go.z, 0, go.x)
		for b in money.bodies:
			var q: Vector3 = b.position - now
			var ahead := q.dot(go)
			var off := q.dot(side)
			if b.visible and b.position.y < 0.3 and ahead > -0.3 and ahead < 0.24 and absf(off) < D.CRANE_W / 2:
				b.sleeping = false
				b.set_meta("pushed", true)
				var u: Vector3 = go * maxf(b.linear_velocity.dot(go), v * 1.12 + 0.12) - side * off * 0.8
				b.linear_velocity = Vector3(u.x, minf(b.linear_velocity.y, 0.2), u.z)


## 크레인이 지나는 길. 첫 대는 판매기 앞에서 나와 앞줄로 접어든다
func crane_at(i: int, u: float) -> Vector3:
	var lane := D.CRANE_LANE[i]
	var end := Vector3(money.heap.edge(lane) + 0.1, 0, lane)
	var way := [Vector3(RIGHT, 0, lane), end]
	if i == 0:
		way = [Vector3(2.5, 0, -0.62), Vector3(1.74, 0, -0.74), Vector3(1.68, 0, -1.2), Vector3(1.4, 0, lane), end]
	var len_ := 0.0
	for k in way.size() - 1:
		len_ += way[k].distance_to(way[k + 1])
	var s := u * len_
	for k in way.size() - 1:
		var d: float = way[k].distance_to(way[k + 1])
		if s <= d or k == way.size() - 2:
			return way[k].lerp(way[k + 1], s / maxf(d, 0.01))
		s -= d
	return end


func _make_crane() -> Dictionary:
	var crane := Node3D.new()
	add_child(crane)
	crane.scale = Vector3.ONE * 0.68
	var y := K.tex("amber", 2.0, 0.4, 0.6)
	var dk := K.tex("dark", 2.0, 0.5)
	K.box(crane, Vector3(0.3, 0.09, 0.3), y, Vector3(-0.05, 0.13, 0))
	K.box(crane, Vector3(0.16, 0.15, 0.18), y, Vector3(-0.1, 0.25, 0))
	K.box(crane, Vector3(0.02, 0.08, 0.13), K.glow(Color(0.5, 0.9, 1.0), 0.7), Vector3(-0.015, 0.27, 0))
	var wheels: Array[MeshInstance3D] = []
	for x in [-0.15, 0.05]:
		for z in [-0.15, 0.15]:
			wheels.append(K.cyl(crane, 0.06, 0.05, dk, Vector3(x, 0.06, z), Vector3(90, 0, 0), -1, 8))
	var arm := Node3D.new()
	arm.position = Vector3(0.08, 0.15, 0)
	crane.add_child(arm)
	for z in [-0.12, 0.12]:
		K.box(arm, Vector3(0.18, 0.03, 0.03), dk, Vector3(0.08, -0.03, z))
	K.box(arm, Vector3(0.03, 0.17, 0.86), K.tex("red", 1.5, 0.5), Vector3(0.18, -0.055, 0), Vector3(0, 0, 8))
	var beacon := K.glow(Color(1.0, 0.5, 0.1), 2.0)
	K.cyl(crane, 0.022, 0.04, beacon, Vector3(-0.1, 0.345, 0))
	crane.visible = false
	return {n = crane, arm = arm, wheels = wheels, beacon = beacon}
