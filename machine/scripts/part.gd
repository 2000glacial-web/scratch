extends Node3D
## 벽에 붙이는 부품 하나. 모양, 부딪히는 면, 하는 일을 함께 갖는다

const D := preload("res://scripts/data.gd")
const K := preload("res://scripts/kit.gd")
const Coin := preload("res://scripts/coin.gd")
const Z := 0.17 ## 부품이 튀어나온 두께의 절반

var rig: Node3D ## null이면 단추의 그림이나 들고 있는 모습
var kind := ""
var dir := 1 ## -1이면 좌우를 뒤집은 것
var body: StaticBody3D
var base: Node3D ## 모양이 모두 달린 곳. 아래로 동전이 나오는 부품은 나올 틈만큼 위에 있다
var t := 0.0
var busy := false
var out: Array = [] ## 나올 차례를 기다리는 동전 [종류, 10배였는지]
var out_t := 0.0
var mouth: Area3D ## 동전이 들어가는 곳
var lamp: StandardMaterial3D
var lamp_e := 0.4
# 슬롯
var reels: Array[ShaderMaterial] = []
var from: Array[float] = [0, 0, 0]
var stop: Array[float] = [0, 0, 0]
var face: Array[int] = [0, 0, 0]
var held := 0
var held_hot := false
# 코인푸셔
var plate: Node3D
var gate: Node3D
var bonus := 0
# 룰렛
var disc: MeshInstance3D
var fed := 0 ## 이번 판에 먹은 동전
var dots: Array[StandardMaterial3D] = []
var spin_a := 0.0
var spin_b := 0.0
var note: Label3D
const REEL := [1, 0, 3, 4, 5] ## 릴에 있는 그림: 7, 별, 클로버, 종, 체리. 모두 똑같이 나온다


func setup(k: String, d := 1, r: Node3D = null) -> void:
	kind = k
	dir = d
	rig = r
	build()


func half() -> Vector2:
	return D.SIZE[kind] / 2.0


func rect() -> Rect2:
	return Rect2(Vector2(position.x, position.y) - half(), half() * 2.0)


func build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	reels.clear()
	mouth = null
	plate = null
	gate = null
	busy = false
	t = 0.0
	base = Node3D.new()
	base.position.y = 0.11 if kind in ["fork", "slot", "wheel"] else 0.0
	add_child(base)
	body = StaticBody3D.new()
	var pm := PhysicsMaterial.new()
	pm.friction = 0.15
	pm.bounce = 0.55 if kind == "peg" else 0.25
	body.physics_material_override = pm
	base.add_child(body)
	call("_" + kind)
	if not rig:
		body.collision_layer = 0


# ───────── 만들 때 쓰는 조각 ─────────
func _solid(b: CollisionObject3D, size: Vector2, at: Vector2, a := 0.0) -> void:
	var s := CollisionShape3D.new()
	var x := BoxShape3D.new()
	x.size = Vector3(size.x, size.y, 0.6)
	s.shape = x
	s.position = Vector3(at.x * dir, at.y, 0)
	s.rotation.z = a * dir
	b.add_child(s)


## 두 점을 잇는 막대
func _bar(a: Vector2, b: Vector2, mat: Material, w := 0.08) -> void:
	var v := b - a
	_solid(body, Vector2(v.length(), w), (a + b) / 2.0, v.angle())
	var m := K.box(base, Vector3(v.length() + w * 0.5, w, Z * 2), mat, Vector3((a.x + b.x) / 2 * dir, (a.y + b.y) / 2, 0))
	m.rotation.z = v.angle() * dir


func _pin(at: Vector2, r: float, mat: Material) -> void:
	var s := CollisionShape3D.new()
	var x := SphereShape3D.new()
	x.radius = r
	s.shape = x
	s.position = Vector3(at.x * dir, at.y, 0)
	body.add_child(s)
	K.cyl(base, r, Z * 2, mat, s.position, Vector3(90, 0, 0), -1, 12)
	K.cyl(base, r * 0.55, 0.03, K.flat(Color(1, 0.95, 0.8), 0.3, 0.4), s.position + Vector3(0, 0, Z), Vector3(90, 0, 0), -1, 10)


func _area(size: Vector2, at: Vector2) -> Area3D:
	var a := Area3D.new()
	a.collision_layer = 0
	a.collision_mask = 1 if rig else 0
	a.monitorable = false
	base.add_child(a)
	_solid(a, size, at)
	return a


func _plate(size: Vector2, mat: Material, at: Vector2, z := 0.0, deep := 0.3) -> MeshInstance3D:
	return K.box(base, Vector3(size.x, size.y, deep), mat, Vector3(at.x * dir, at.y, z))


func _text(s: String, px: float, c: Color, at: Vector2, z := 0.22) -> Label3D:
	var l := K.label(base, s, px, c, Vector3(at.x * dir, at.y, z))
	l.outline_size = 14
	l.outline_modulate = Color(0.05, 0.03, 0.02)
	l.add_to_group("crisp")
	return l


# ───────── 부품 다섯 가지 ─────────
func _peg() -> void:
	_pin(Vector2.ZERO, 0.075, K.tex("amber", 3.0, 0.6, 0.4))


func _fork() -> void:
	var skin := K.tex("amber", 1.2, 0.3, 0.6)
	var steel := K.tex("gray", 1.5, 0.5, 0.6)
	_plate(Vector2(1.5, 1.05), K.tex("dark", 1.0, 0.0, 0.9, Color(0.7, 0.55, 0.45)), Vector2(0, -0.05), -0.12, 0.04)
	for x in [-1, 1]:
		_bar(Vector2(0.71 * x, 0.66), Vector2(0.24 * x, 0.36), skin)
		_bar(Vector2(0.71 * x, 0.62), Vector2(0.71 * x, -0.62), skin)
	_pin(Vector2(0, 0.12), 0.055, steel)
	_pin(Vector2(-0.27, -0.13), 0.055, steel)
	_pin(Vector2(0.255, -0.13), 0.055, steel)
	_bar(Vector2(0.255, -0.22), Vector2(0.255, -0.6), steel, 0.06) # 꽝과 5배를 가르는 벽
	_bar(Vector2(-0.71, -0.62), Vector2(0.71, -0.62), skin)
	_plate(Vector2(0.92, 0.2), K.flat(Color(0.015, 0.012, 0.015)), Vector2(-0.22, -0.48), 0.1, 0.1)
	lamp = K.glow(Color(1.0, 0.62, 0.08), 0.5)
	_plate(Vector2(0.36, 0.2), lamp, Vector2(0.49, -0.48), 0.1, 0.1)
	_plate(Vector2(0.4, 0.1), steel, Vector2(0, -0.68))
	_text("꽝", 0.17, Color(0.75, 0.7, 0.68), Vector2(-0.22, -0.48))
	_text("%d개" % D.FORK_X, 0.17, Color.WHITE, Vector2(0.49, -0.48))
	if rig:
		_area(Vector2(0.88, 0.12), Vector2(-0.22, -0.5)).body_entered.connect(func(c): _fell(c, false))
		_area(Vector2(0.34, 0.12), Vector2(0.49, -0.5)).body_entered.connect(func(c): _fell(c, true))


func _funnel(skin: Material, top: float, neck: float, shut: float) -> void:
	for x in [-1, 1]:
		_bar(Vector2((half().x - 0.04) * x, top), Vector2(0.17 * x, neck), skin)
	_bar(Vector2(-0.2, shut), Vector2(0.2, shut), skin) # 앞 동전이 도는 동안 닫혀 있는 바닥
	mouth = _area(Vector2(0.26, 0.2), Vector2(0, shut + 0.14))


func _slot() -> void:
	var skin := K.tex("red", 1.2, 0.3, 0.6)
	_plate(Vector2(1.44, 0.44), K.tex("dark", 1.0, 0.0, 0.9, Color(0.8, 0.5, 0.5)), Vector2(0, 0.55), -0.12, 0.04)
	_funnel(skin, 0.76, 0.42, 0.28)
	_solid(body, Vector2(1.5, 0.98), Vector2(0, -0.26))
	_plate(Vector2(1.5, 0.98), skin, Vector2(0, -0.26), 0.0, 0.36)
	_plate(Vector2(1.34, 0.66), K.flat(Color(0.05, 0.03, 0.03)), Vector2(0, -0.2), 0.16, 0.06)
	for i in 3:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/reel.gdshader")
		m.set_shader_parameter("pics", preload("res://art/symbols.png"))
		var c := PackedInt32Array()
		for j in 36:
			c.append(REEL[(j * (i + 1) + i) % 5])
		m.set_shader_parameter("cells", c)
		m.set_shader_parameter("pos", stop[i])
		m.set_shader_parameter("power", 0.8)
		K.plane(base, Vector2(0.4, 0.58), m, Vector3((i - 1) * 0.43, -0.2, 0.2))
		reels.append(m)
	lamp = K.glow(Color(1.0, 0.25, 0.1), 0.4)
	for y in [0.16, -0.56]:
		_plate(Vector2(1.4, 0.05), lamp, Vector2(0, y), 0.18, 0.05)
	_plate(Vector2(0.5, 0.1), K.tex("gray", 1.5, 0.5, 0.6), Vector2(0, -0.76))
	_text("같은 그림 셋 %d개" % D.SLOT_X, 0.12, Color(1.0, 0.85, 0.6), Vector2(0, -0.66))


func _pusher() -> void:
	var skin := K.tex("blue", 1.0, 0.3, 0.6)
	var steel := K.tex("gray", 1.5, 0.5, 0.6)
	_plate(Vector2(2.2, 1.0), K.tex("dark", 1.0, 0.0, 0.9, Color(0.5, 0.6, 0.9)), Vector2(-0.2, 0.0), -0.12, 0.04)
	_bar(Vector2(-1.26, 0.5), Vector2(-0.2, 0.2), skin) # 지붕: 동전이 선반 쪽으로 굴러 내린다
	_bar(Vector2(-1.26, 0.5), Vector2(-1.26, -0.5), skin)
	_bar(Vector2(-1.26, -0.45), Vector2(0.9, -0.45), skin, 0.1)
	lamp = K.glow(Color(0.2, 0.55, 1.0), 0.6)
	_plate(Vector2(2.1, 0.05), lamp, Vector2(-0.2, -0.45), Z + 0.01, 0.03)
	plate = _mover(Vector2(1.0, 0.44), K.tex("red", 1.2, 0.3, 0.5), Vector2(-0.72, -0.17))
	gate = _mover(Vector2(0.07, 0.5), steel, Vector2(0.88, -0.16))
	_solid(body, Vector2(0.02, 0.5), Vector2(-1.18, -0.1))
	note = _text("", 0.24, Color(0.7, 0.88, 1.0), Vector2(-0.75, -0.17), 0.24)
	if rig:
		_area(Vector2(0.36, 0.5), Vector2(1.15, -0.4)).body_entered.connect(_left)


func _mover(size: Vector2, mat: Material, at: Vector2) -> Node3D:
	var b: Node3D = AnimatableBody3D.new() if rig else Node3D.new() # 들고 있는 모습은 부딪히지 않는다
	b.position = Vector3(at.x * dir, at.y, 0)
	b.set_meta("home", b.position)
	base.add_child(b)
	if rig:
		var s := CollisionShape3D.new()
		var x := BoxShape3D.new()
		x.size = Vector3(size.x, size.y, 0.6)
		s.shape = x
		b.add_child(s)
	K.box(b, Vector3(size.x, size.y, Z * 1.8), mat, Vector3.ZERO)
	return b


func _wheel() -> void:
	var skin := K.tex("green", 1.2, 0.3, 0.6)
	_plate(Vector2(1.5, 0.44), K.tex("dark", 1.0, 0.0, 0.9, Color(0.5, 0.8, 0.6)), Vector2(0, 0.76), -0.12, 0.04)
	_funnel(skin, 0.95, 0.66, 0.54)
	_solid(body, Vector2(1.6, 1.5), Vector2(0, -0.25))
	_plate(Vector2(1.6, 1.5), skin, Vector2(0, -0.25), 0.0, 0.3)
	var m := StandardMaterial3D.new()
	m.albedo_texture = preload("res://art/wheel.png")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.roughness = 0.5
	m.emission_enabled = true
	m.emission_texture = m.albedo_texture
	m.emission_energy_multiplier = 0.25
	K.cyl(base, 0.71, 0.08, K.tex("amber", 1.5, 0.6, 0.4), Vector3(0, -0.25, 0.13), Vector3(90, 0, 0), -1, 24)
	disc = K.plane(base, Vector2(1.36, 1.36), m, Vector3(0, -0.25, 0.18))
	disc.rotation.z = spin_b
	lamp = K.glow(Color(1.0, 0.75, 0.15), 0.8)
	K.mesh(base, PrismMesh.new(), lamp, Vector3(0, 0.44, 0.24), Vector3(0, 0, 180)).scale = Vector3(0.2, 0.2, 0.06) # 바늘
	dots.clear()
	for i in D.WHEEL_EAT: # 동전을 먹을 때마다 하나씩 켜지는 불
		dots.append(K.glow(Color(1.0, 0.8, 0.25), 0.05))
		K.ball(base, 0.045, dots[i], Vector3(-0.72 if i < D.WHEEL_EAT / 2 else 0.72, -0.88 + (i % (D.WHEEL_EAT / 2)) * 0.13, 0.17))
	_text("금색이면 모두 10배", 0.13, Color(1.0, 0.9, 0.5), Vector2(0, -0.93))


# ───────── 하는 일 ─────────
func _fell(c: Node, win: bool) -> void:
	if not c is Coin or c.is_queued_for_deletion() or c.landed:
		return
	rig.take(c)
	if win:
		pay(D.FORK_X, c.lv, c.hot)
		lamp_e = 4.0
		rig.event.emit("fork", self, D.FORK_X)
	else:
		rig.event.emit("blank", self, 0)


func _left(c: Node) -> void:
	if not c is Coin or c.landed or c.get_meta("by", 0) == get_instance_id():
		return
	c.set_meta("by", get_instance_id()) # 튀어서 다시 들어온 동전을 두 번 세지 않는다
	bonus += 1
	if bonus >= D.PUSH_EACH:
		bonus = 0
		pay(1, c.lv, c.hot)
		lamp_e = 3.0


func pay(n: int, lv: int, hot: bool) -> void:
	for i in n:
		out.append([lv, hot])


func outlet() -> Vector3:
	var at := Vector2(0, -half().y + D.R + 0.01)
	if kind == "pusher":
		at = Vector2(1.12 * dir, -0.1)
	return position + Vector3(at.x, at.y, 0)


## 입구에 와 있는 동전 하나를 삼킨다
func _swallow() -> Coin:
	for c in mouth.get_overlapping_bodies():
		if c is Coin and not c.is_queued_for_deletion():
			rig.take(c)
			return c
	return null


func tick(dt: float) -> void:
	out_t -= dt
	if out and out_t <= 0.0 and rig.room_for():
		out_t = 0.045
		var o: Array = out.pop_front()
		var v := Vector3(randf_range(-1.5, 1.5), -1.2, 0) if kind != "pusher" else Vector3(0.3 * dir, 0, 0)
		var c: Coin = rig.spawn(o[0], outlet() + Vector3(randf_range(-0.12, 0.12) if kind != "pusher" else 0.0, 0, 0), v, o[1])
		c.set_meta("by", get_instance_id())
	match kind:
		"slot": _tick_slot(dt)
		"pusher": _tick_pusher(dt)
		"wheel": _tick_wheel(dt)


func _tick_slot(dt: float) -> void:
	if not busy:
		if out.size() > 40: # 앞의 대박이 다 나올 때까지 기다린다
			return
		var c := _swallow()
		if c:
			busy = true
			t = 0.0
			held = c.lv
			held_hot = c.hot
			for i in 3:
				face[i] = randi() % 5
				from[i] = fposmod(stop[i], 36.0)
				stop[i] = from[i] + 10.0 + i * 5.0
				while REEL[(int(fposmod(roundf(stop[i]), 36.0)) * (i + 1) + i) % 5] != REEL[face[i]]:
					stop[i] += 1.0
				stop[i] = roundf(stop[i])
			rig.event.emit("spin", self, 0)
		return
	t += dt
	if t >= D.SLOT_T:
		busy = false
		if face[0] == face[1] and face[1] == face[2]:
			var n := D.SLOT_7 if face[0] == 0 else D.SLOT_X
			pay(n, held, held_hot)
			lamp_e = 8.0
			rig.event.emit("seven" if n == D.SLOT_7 else "slot", self, n)


func _tick_pusher(dt: float) -> void:
	t += dt
	var go := t - D.PUSH_T
	var x := 0.0
	var open := 0.0
	if go > 0.0:
		open = clampf(go / 0.25, 0.0, 1.0) * clampf((2.6 - go) / 0.25, 0.0, 1.0)
		x = smoothstep(0.2, 1.3, go) * (1.0 - smoothstep(1.4, 2.2, go))
		if go > 2.6:
			t = 0.0
	else:
		x = 0.06 * (0.5 - 0.5 * cos(t * 5.0)) # 모으는 동안에는 살살 흔든다
	plate.position.x = plate.get_meta("home").x + x * 1.06 * dir
	gate.position.y = gate.get_meta("home").y - open * 0.5


func _tick_wheel(dt: float) -> void:
	if not busy:
		t += dt
		if t < 0.12:
			return
		if _swallow():
			t = 0.0
			fed += 1
			rig.event.emit("feed", self, fed)
			if fed < D.WHEEL_EAT:
				return
			fed = 0
			busy = true
			face[0] = randi() % D.POCKETS
			spin_a = fposmod(spin_b, TAU)
			spin_b = TAU * 4.0 + face[0] * TAU / D.POCKETS
			rig.event.emit("spin", self, 0)
		return
	t += dt
	if t >= D.WHEEL_T:
		busy = false
		if face[0] == 0:
			lamp_e = 9.0
			rig.boost(self)


## 보이는 것만
func look(dt: float) -> void:
	if lamp:
		lamp_e = maxf(0.5, lamp_e - dt * lamp_e * 1.6)
		lamp.emission_energy_multiplier = lamp_e
	if kind == "slot":
		for i in 3:
			var u := clampf(t / (D.SLOT_T * (0.6 + 0.2 * i)), 0.0, 1.0) if busy else 1.0
			u = 1.0 - pow(1.0 - u, 2.0)
			reels[i].set_shader_parameter("pos", lerpf(from[i], stop[i], u))
			reels[i].set_shader_parameter("blur", (1.0 - u) * 0.8)
			reels[i].set_shader_parameter("power", 0.8 + maxf(0.0, lamp_e - 1.0) * 0.12)
	elif kind == "wheel":
		var u := clampf(t / (D.WHEEL_T * 0.92), 0.0, 1.0) if busy else 1.0
		disc.rotation.z = lerpf(spin_a, spin_b, 1.0 - pow(1.0 - u, 3.0))
	if kind == "wheel":
		for i in dots.size():
			dots[i].emission_energy_multiplier = 3.0 if busy or i < fed else 0.05
	elif kind == "pusher" and rig:
		note.text = str(ceili(maxf(0.0, D.PUSH_T - t))) if t < D.PUSH_T else ""
