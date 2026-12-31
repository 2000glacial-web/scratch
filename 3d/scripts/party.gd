extends Node3D
## 당첨 효과. 딴 배수가 클수록 단계가 올라가고, 더 넓고 오래 번쩍인다. 돈과 확률은 건드리지 않는다.
## 1 기계 전구 / 2 불꽃과 빛살 / 3 무지개 전구, 방에 색 조명 / 4 방 전체 조명 쇼와 색종이
## 눈이 아프지 않게 밝기는 1초에 두 번 넘게 깜박이지 않고, 잇달아 터지면 한 단계 낮춰 보여 준다.

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
## 단계가 시작되는 배수 (강화로 커진 몫은 빼고 잰다)
const STEP := {push = [3.0, 6.0, 12.0, 25.0], plinko = [1.4, 3.0, 8.0, 20.0], wheel = [1.5, 5.0, 11.0, 30.0], slot = [2.0, 8.0, 20.0, 50.0]}
const LONG: Array[float] = [0.0, 1.0, 2.0, 3.4, 5.5] ## 단계마다 이어지는 시간
const FLOOD: Array[float] = [0.0, 0.0, 0.4, 1.3, 2.4]
const REST := 6.0 ## 이 안에 또 터지면 한 단계 낮춘다
const GOLD := Color(1.0, 0.74, 0.28)

var main: Node3D
var machines: Node3D
var room: Node3D
var soft := false ## 메뉴에서 차분하게를 고르면 1단계까지만
var lv := {} ## 지금 보여 주는 단계
var age := {}
var last := {} ## [단계, 언제]
var pool := {} ## 동전 밀기는 잇달아 떨어진 것을 더해서 잰다
var bulbs := {}
var where := {} ## 전구 자리의 차례
var fans := {}
var pillar: MeshInstance3D
var sparks := {}
var fire: CPUParticles3D
var paper: CPUParticles3D
var spots: Array[SpotLight3D] = []
var show_k := 0
var show_t := 99.0
var show_at := -99.0
var chase := {}
var t := 0.0


func _ready() -> void:
	for m in D.PLAY:
		lv[m] = 0
		age[m] = 99.0
		last[m] = [0, -99.0]
		pool[m] = 0.0
		chase[m] = 0.0
		_bulbs(m)
		sparks[m] = _burst(machines.node[m], Vector3(0, machines.TOP - 0.02, 0.4), Vector3(0.7, 0.02, 0.02))
	_fan("push", Vector3(0, machines.MID, 0.345), 1.46, 0.55)
	_fan("plinko", Vector3(0, 0.75, 0.1), 2.0, 0.08)
	_fan("wheel", Vector3(0, machines.MID, 0.15), 2.1, 0.68)
	_fan("slot", Vector3(0, 1.86, 0.335), 1.5, 0.12)
	pillar = K.plane(machines.node.plinko, Vector2.ONE, _light(1), Vector3(0, 1.3, 0.12))
	_quiet(pillar)
	fire = _burst(machines.node.slot, Vector3(0, 1.98, 0.36), Vector3(0.13, 0.02, 0.02)) # 도깨비 머리 위의 푸른 불
	fire.one_shot = false
	fire.explosiveness = 0.0
	fire.amount = 26
	fire.lifetime = 0.55
	fire.direction = Vector3.UP
	fire.spread = 12.0
	fire.gravity = Vector3(0, 1.2, 0)
	fire.initial_velocity_min = 0.25
	fire.initial_velocity_max = 0.6
	fire.color_initial_ramp = _ramp([Color(0.1, 0.45, 1.0), Color(0.3, 0.9, 1.0)])
	paper = _burst(self, Vector3(0, 2.68, -1.75), Vector3(2.9, 0.02, 0.5)) # 천장에서 내리는 색종이
	paper.amount = 170
	paper.lifetime = 4.2
	paper.explosiveness = 0.25
	paper.direction = Vector3.DOWN
	paper.spread = 40.0
	paper.gravity = Vector3(0, -0.55, 0)
	paper.initial_velocity_min = 0.1
	paper.initial_velocity_max = 0.5
	paper.angular_velocity_min = -260.0
	paper.angular_velocity_max = 260.0
	paper.color_initial_ramp = _ramp([Color(0.9, 0.05, 0.03), Color(0.95, 0.5, 0.03), Color(0.05, 0.6, 0.12), Color(0.05, 0.25, 0.9), Color(0.85, 0.08, 0.5)])
	paper.scale_amount_min = 1.3
	paper.scale_amount_max = 2.2
	paper.scale_amount_curve = null
	for x in [-1, 1]:
		var s := SpotLight3D.new()
		s.position = Vector3(x * 1.7, 2.6, -1.2)
		s.spot_range = 5.0
		s.spot_angle = 15.0
		s.light_volumetric_fog_energy = 5.0
		s.visible = false
		add_child(s)
		spots.append(s)


static func _quiet(i: GeometryInstance3D) -> void:
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.visible = false


static func _light(kind: int) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = preload("res://shaders/party.gdshader")
	s.set_shader_parameter("kind", kind)
	return s


func _fan(m: String, at: Vector3, size: float, hole: float) -> void:
	var s := _light(0)
	s.set_shader_parameter("hole", hole)
	fans[m] = K.plane(machines.node[m], Vector2(size, size), s, at)
	_quiet(fans[m])


## 앞면을 두르는 전구. 한 기계에 한 덩어리로 그린다
func _bulbs(m: String) -> void:
	var at: Array[Vector3] = []
	for i in 12:
		at.append(Vector3(-0.8, 0.72 + i * 0.14, 0.375))
	for i in 11:
		at.append(Vector3(-0.725 + i * 0.145, machines.TOP + 0.02, 0.36))
	for i in 12:
		at.append(Vector3(0.8, 0.72 + (11 - i) * 0.14, 0.375))
	var ball := SphereMesh.new()
	ball.radius = 0.027
	ball.height = 0.054
	ball.radial_segments = 8
	ball.rings = 4
	ball.material = _paint()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = ball
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, Transform3D(Basis(), at[i]))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	machines.node[m].add_child(n)
	bulbs[m] = mm


static func _paint() -> StandardMaterial3D:
	var p := StandardMaterial3D.new()
	p.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.vertex_color_use_as_albedo = true
	p.cull_mode = BaseMaterial3D.CULL_DISABLED
	return p


static func _ramp(c: Array) -> Gradient:
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array(range(c.size()).map(func(i): return float(i) / c.size()))
	g.colors = PackedColorArray(c)
	return g


static func _burst(p: Node3D, at: Vector3, size: Vector3) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.03, 0.03, 0.006)
	b.material = _paint()
	c.mesh = b
	c.emitting = false
	c.one_shot = true
	c.explosiveness = 0.75
	c.lifetime = 1.1
	c.amount = 24
	c.local_coords = false
	c.position = at
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = size
	c.direction = Vector3(0, 1, 0.9)
	c.spread = 38.0
	c.gravity = Vector3(0, -4.2, 0)
	c.initial_velocity_min = 0.7
	c.initial_velocity_max = 1.9
	c.particle_flag_rotate_y = true
	c.angular_velocity_min = -400.0
	c.angular_velocity_max = 400.0
	var cv := Curve.new()
	cv.add_point(Vector2(0, 1))
	cv.add_point(Vector2(0.6, 0.9))
	cv.add_point(Vector2(1, 0))
	c.scale_amount_curve = cv
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(c)
	return c


## 원 단위로 반올림된 돈으로 재므로 조금 너그럽게 본다
static func tier(m: String, x: float) -> int:
	return STEP[m].filter(func(q): return x * 1.02 >= q).size()


## 기계 m이 판돈의 x배(강화 몫은 뺀 값)를 냈다. 보여 준 단계를 돌려준다
func win(m: String, x: float) -> int:
	if m == "push":
		pool.push += x
		x = pool.push
	var k := tier(m, x)
	if soft:
		k = mini(k, 1)
	if k == 0:
		return 0
	var again: bool = t - last[m][1] < REST and k <= last[m][0]
	if not again:
		last[m] = [k, t]
	elif k > 1:
		k -= 1
	if k < lv[m] and age[m] < LONG[lv[m]]: # 더 큰 것을 보여 주는 중이면 그대로 둔다
		return 0
	if k == lv[m] and age[m] < 0.4:
		return 0
	lv[m] = k
	age[m] = 0.0
	machines.blaze(m, FLOOD[k])
	if m == "push":
		machines.pusher.flash = maxf(machines.pusher.flash, LONG[k])
	if m == "plinko":
		var rows: int = main.game.way().b.size() - 1
		var x_: float = (main.game.lit.k - rows / 2.0) * machines.pitch(rows)
		var tall: float = [0, 0.35, 0.7, 1.1, 1.4][k]
		pillar.mesh.size = Vector2(machines.pitch(rows) * 0.9, tall)
		pillar.position = Vector3(x_, 0.68 + tall / 2, 0.12)
		fans.plinko.position.x = x_
	if k >= 2:
		var few: float = 0.5 if main.quality == 0 else 1.0
		var c: CPUParticles3D = sparks[m]
		c.amount = int([0, 0, 26, 52, 90][k] * few)
		c.initial_velocity_max = [0, 0, 1.7, 2.1, 2.6][k]
		c.color_initial_ramp = _ramp([GOLD, Color(1, 0.93, 0.6), machines.COLOR[m]] if k == 2 else [GOLD, Color(1, 0.08, 0.05), Color(0.08, 0.8, 0.2), Color(0.08, 0.35, 1), Color(1, 0.9, 0.5)])
		c.restart()
	if k >= 3 and (t - show_at > REST * 1.5 or k > show_k):
		show_k = k
		show_t = 0.0
		show_at = t
		main.sound.play("fan%d" % k)
		main.bump([0.0, 0.0, 0.0, 0.25, 0.8][k], [0.0, 0.0, 0.0, 0.2, 0.4][k])
		if k == 4:
			paper.amount = 170 if main.quality else 70
			paper.restart()
	return k


func calm() -> void:
	show_t = 99.0
	show_at = -99.0
	paper.emitting = false
	for m in D.PLAY:
		age[m] = 99.0
		pool[m] = 0.0
		last[m] = [0, -99.0]


## 켜졌다가 부드럽게 꺼진다
static func fade(a: float, long: float) -> float:
	return clampf(a / 0.12, 0.0, 1.0) * clampf((long - a) / minf(0.9, long), 0.0, 1.0)


func _process(dt: float) -> void:
	t += dt
	pool.push = maxf(0.0, pool.push - dt * maxf(2.0, pool.push))
	var hue := fposmod(t * 0.35, 1.0)
	for m in D.PLAY:
		age[m] += dt
		if age[m] >= LONG[lv[m]]:
			lv[m] = 0
		_draw(m, lv[m], fade(age[m], LONG[lv[m]]) if lv[m] else 0.0, hue, dt)
	fire.emitting = lv.slot >= 2
	show_t += dt
	var long: float = LONG[show_k]
	var amp := fade(show_t, long) if show_t < long else 0.0
	room.dim = move_toward(room.dim, amp * (0.3 if show_k == 4 else 0.0), dt * 1.5)
	for i in 2: # 방을 쓸고 지나가는 색 조명
		var s := spots[i]
		s.visible = amp > 0.01
		if s.visible:
			var q := -1.0 if i == 0 else 1.0
			s.rotation = Vector3(-1.05 + 0.3 * sin(t * 1.7 + i), q * 0.5 * sin(t * 1.3) + (0.0 if i else 0.2), 0)
			s.light_color = Color.from_hsv(fposmod(hue + i * 0.5, 1.0), 0.8, 1.0) if show_k == 4 else GOLD
			s.light_energy = amp * (9.0 if show_k == 4 else 4.0)


func _draw(m: String, k: int, amp: float, hue: float, dt: float) -> void:
	var mm: MultiMesh = bulbs[m]
	var n := mm.instance_count
	var run: float = machines.run[m]
	chase[m] += dt * (1.5 + run * 4.0 + k * 3.0)
	var base: Color = GOLD if k else Color(1.0, 0.62, 0.3)
	var pulse := 0.5 + 0.5 * sin(t * 10.0) # 1초에 1.6번
	for i in n:
		var tail := clampf(1.0 - fposmod(chase[m] - i, 5.0) / 2.5, 0.0, 1.0) # 불빛이 줄지어 달린다
		var e := 0.05 + run * 0.3 * tail
		var c := base
		if k:
			e += amp * (0.6 + 0.2 * k) * lerpf(tail, 1.0, 0.0 if k < 3 else 0.35 + 0.25 * pulse)
			if k >= 3:
				c = Color.from_hsv(fposmod(hue * 1.5 + i * 2.0 / n, 1.0), 0.95, 1.0)
		mm.set_instance_color(i, Color(c.r * e, c.g * e, c.b * e))
	var fan: MeshInstance3D = fans[m]
	fan.visible = k >= 2
	if fan.visible:
		var s: ShaderMaterial = fan.material_override
		s.set_shader_parameter("power", amp * [0.0, 0.0, 0.3, 0.45, 0.6][k] * (0.55 if m == "slot" else 1.0)) # 슬롯은 그림이 가리지 않게 옅게
		s.set_shader_parameter("spin", t * 1.6)
		s.set_shader_parameter("tint", GOLD.lerp(machines.COLOR[m], 0.35))
		s.set_shader_parameter("rainbow", 1.0 if k == 4 else 0.0)
		s.set_shader_parameter("hue", hue)
	if m == "plinko":
		pillar.visible = k > 0
		if k:
			var s: ShaderMaterial = pillar.material_override
			s.set_shader_parameter("power", amp * 0.85)
			s.set_shader_parameter("rainbow", 1.0 if k >= 3 else 0.0)
			s.set_shader_parameter("hue", hue)
	var show := Color.from_hsv(hue, 0.85, 1.0) if k >= 3 else Color(1.0, 0.72, 0.25)
	machines.board[m].modulate = show * (1.3 if k >= 3 else 1.7)
	machines.floods[m].light_color = Color.from_hsv(hue, 0.75, 1.0) if k == 4 else machines.COLOR[m]
	if m == "push":
		machines.pusher.party = hue if k >= 3 else -1.0
	elif m == "wheel":
		machines.pip.scale = Vector3.ONE * (1.0 + amp * 0.25 * k * (0.6 + 0.4 * pulse))
	elif m == "slot":
		for l in machines.lines:
			l.material_override.emission = Color.from_hsv(hue, 0.85, 1.0) if k >= 3 else Color(1.0, 0.25, 0.12)
