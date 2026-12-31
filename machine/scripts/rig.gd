extends Node3D
## 기계 전체의 규칙: 벽, 동전, 부품, 돈. 그림이 없어도 돌아가서 시험에서도 그대로 쓴다
## 몰래 당첨을 만들어 주거나 막는 규칙은 없다

const D := preload("res://scripts/data.gd")
const Coin := preload("res://scripts/coin.gd")
const Part := preload("res://scripts/part.gd")

signal event(what: String, at: Node3D, n: int)
signal got(value: int)
signal grown

var money := D.START
var bet := 0
var hole := 0 ## 넣을 수 있는 가장 큰 동전
var size := 0 ## 벽 단계
var parts: Array[Part] = []
var bought := {peg = 0, fork = 0, slot = 0, pusher = 0, wheel = 0}
var stored := {peg = 0, fork = 0, slot = 0, pusher = 0, wheel = 0}
var coins: Array[Coin] = [] ## 아직 돈통에 닿지 않은 동전
var bin: Array[Coin] = [] ## 돈통에 쌓인 동전. 이미 내 돈에 더했다
var holding := false
var queue := 0 ## 한 줌으로 넣을 동전
var wait := 0.0
var time := 0.0
var paid_in: Array = [] ## 최근 1분에 넣은 돈 [언제, 얼마]
var paid_out: Array = []
var total_in := 0
var total_out := 0
var inserted := 0
var lost := 0
var poor := 0.0 ## 10원도 없이 지난 시간
var shell: StaticBody3D


func _ready() -> void:
	wall()


func w() -> float:
	return D.WALLS[size][0]


func top() -> float:
	return D.BIN + D.WALLS[size][1]


func wall() -> void:
	if shell:
		remove_child(shell)
		shell.queue_free()
	shell = StaticBody3D.new()
	add_child(shell)
	for b in [[Vector2(w() + 2, 1), Vector2(0, -0.5)], [Vector2(1, top() + 4), Vector2(-w() / 2 - 0.5, top() / 2)], [Vector2(1, top() + 4), Vector2(w() / 2 + 0.5, top() / 2)]]:
		var s := CollisionShape3D.new()
		var x := BoxShape3D.new()
		x.size = Vector3(b[0].x, b[0].y, 0.8)
		s.shape = x
		s.position = Vector3(b[1].x, b[1].y, 0)
		shell.add_child(s)


# ───────── 동전 ─────────
func spawn(lv: int, at: Vector3, v: Vector3, hot := false) -> Coin:
	var c := Coin.new()
	c.lv = lv
	c.hot = hot
	c.position = at
	c.rotation.z = randf() * TAU
	c.linear_velocity = v
	add_child(c)
	c.reset_physics_interpolation()
	coins.append(c)
	return c


func take(c: Coin) -> void:
	coins.erase(c)
	c.collision_layer = 0
	c.collision_mask = 0
	c.queue_free()


func room_for() -> bool:
	return coins.size() < D.MOST


func insert() -> bool:
	var v: int = D.VALUE[bet]
	if money < v or not room_for():
		return false
	money -= v
	total_in += v
	inserted += 1
	paid_in.append([time, v])
	spawn(bet, Vector3(randf_range(-0.05, 0.05), top() + 0.15, 0), Vector3(randf_range(-0.15, 0.15), -1.0, 0))
	event.emit("insert", null, 1)
	return true


## 룰렛: 지금 기계 안에 있는 동전이 모두 한 단계 큰 동전으로 바뀐다. 한 동전은 한 번만
func boost(p: Part) -> void:
	var n := 0
	for c in coins:
		if not c.hot:
			c.hot = true
			c.lv += 1
			n += 1
	for q in parts:
		for o in q.out:
			if not o[1]:
				o[0] += 1
				o[1] = true
				n += 1
		if q.kind == "slot" and q.busy and not q.held_hot:
			q.held += 1
			q.held_hot = true
	event.emit("boost", p, n)


func _physics_process(dt: float) -> void:
	time += dt
	wait -= dt
	if wait <= 0.0 and (holding or queue > 0):
		if insert():
			wait = 1.0 / D.RATE
			queue = maxi(0, queue - 1)
		else:
			queue = 0
	for p in parts:
		p.tick(dt)
	for i in range(coins.size() - 1, -1, -1):
		var c := coins[i]
		if c.position.y < D.BIN - 0.35 or (c.position.y < D.BIN and c.linear_velocity.length_squared() < 0.2):
			coins.remove_at(i)
			c.landed = true
			bin.append(c)
			money += c.value()
			total_out += c.value()
			paid_out.append([time, c.value()])
			got.emit(c.value())
			continue
		c.stay += dt
		if c.position.distance_squared_to(c.spot) > 0.1:
			c.spot = c.position
			c.stay = 0.0
		elif c.stay > D.STUCK:
			money += c.value()
			take(c)
			continue
		if c.linear_velocity.length_squared() < 0.01:
			c.still += dt
			if c.still > 1.2 and not _kept(c): # 어디에 걸린 동전은 툭 쳐 준다
				c.still = 0.6
				c.apply_central_impulse(Vector3(randf_range(-0.2, 0.2), randf_range(0.05, 0.3), 0))
				c.sleeping = false
		else:
			c.still = 0.0
	_drain()
	for l in [paid_in, paid_out]:
		while l and l[0][0] < time - 60.0:
			l.pop_front()
	poor = poor + dt if money < D.VALUE[0] else 0.0
	if poor > 12.0 or poor > 0.5 and coins.is_empty() and parts.all(func(p): return p.out.is_empty() and not p.busy):
		money += D.PICKUP * D.VALUE[0]
		bet = 0
		event.emit("broke", null, D.PICKUP)


## 기계가 일부러 모아 둔 동전인지
func _kept(c: Coin) -> bool:
	for p in parts:
		if p.kind in ["slot", "wheel", "pusher"] and p.rect().has_point(Vector2(c.position.x, c.position.y)):
			return c.still < 14.0
	return false


## 돈통이 차면 맨 아래 동전부터 바닥으로 빠진다. 돈은 들어올 때 이미 셌다
func _drain() -> void:
	var most := int(w() * D.BIN * 13.0)
	var n := ceili((bin.size() - most) / 30.0)
	for k in n:
		var low := 0
		for i in bin.size():
			if bin[i].position.y < bin[low].position.y:
				low = i
		bin[low].queue_free()
		bin.remove_at(low)


# ───────── 부품과 상점 ─────────
func price(kind: String) -> int:
	return 0 if stored[kind] > 0 else D.price(kind, bought[kind])


func fits(kind: String, at: Vector2, but: Part = null) -> bool:
	var h: Vector2 = D.SIZE[kind] / 2.0
	if absf(at.x) + h.x > w() / 2 + 0.001 or at.y - h.y < D.BIN + 0.05 or at.y + h.y > top() - 0.249:
		return false
	var r := Rect2(at - h, h * 2.0).grow(-0.005)
	for p in parts:
		if p != but and p.rect().intersects(r):
			return false
	return true


func add_part(kind: String, at: Vector2, dir := 1) -> Part:
	if not fits(kind, at) or money < price(kind):
		return null
	if stored[kind] > 0:
		stored[kind] -= 1
	else:
		money -= price(kind)
		bought[kind] += 1
	var p := Part.new()
	add_child(p)
	p.setup(kind, dir, self)
	put(p, at)
	parts.append(p)
	return p


## 부품을 이 자리에 놓는다. 그 자리에 있던 동전은 내 돈으로 돌려준다
func put(p: Part, at: Vector2) -> void:
	p.position = Vector3(at.x, at.y, 0)
	p.build()
	p.reset_physics_interpolation()
	for c in coins.duplicate():
		if p.rect().grow(0.05).has_point(Vector2(c.position.x, c.position.y)):
			take(c)
			money += c.value()


func remove_part(p: Part) -> void:
	for o in p.out: # 아직 못 나온 동전도 돌려준다
		money += D.VALUE[o[0]]
	parts.erase(p)
	stored[p.kind] += 1
	p.queue_free()


func buy_wall() -> bool:
	if size + 1 >= D.WALLS.size() or money < D.WALLS[size + 1][2]:
		return false
	size += 1
	money -= D.WALLS[size][2]
	wall()
	grown.emit()
	return true


func buy_hole() -> bool:
	if hole + 1 >= D.HOLE.size() or money < D.HOLE[hole + 1]:
		return false
	hole += 1
	money -= D.HOLE[hole]
	bet = hole
	return true


func minute(l: Array) -> int:
	return l.reduce(func(a, x): return a + x[1], 0)
