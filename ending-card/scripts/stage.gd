extends Node3D
## 카메라 앞 무대: 손에 든 팩, 던지기, 카드 넘기기, 대박, 엔딩. 카메라에 붙어 있다

const K := preload("res://scripts/kit.gd")
const S := preload("res://scripts/settings.gd")
const Game := preload("res://scripts/game.gd")
const Packs := preload("res://scripts/packs.gd")
const INK: Array[Color] = [Color("4a4c55"), Color("0a4f3c"), Color.WHITE, Color("ffe48a"), Color.WHITE]
const MAIN := Vector3(0, 0.085, -1.2)
signal turned(value: int) ## 카드 한 장의 값이 돈이 됨
signal burst(grade: int) ## 좋은 카드가 나옴
signal finished ## 팩 하나를 다 봄
signal ending ## 엔딩 카드가 나옴

var sound: Node
var skin := Packs.new()
var held: Array[Dictionary] = []
var flip := 0.0
var flip_to := 0.0
var drag := Vector2.ZERO ## 끌고 있는 만큼 (무대 좌표)
var dragging := false
var flying: Array[Dictionary] = [] ## 던져서 날아가는 팩
var queue: Array[Dictionary] = []
var now := {} ## 지금 까는 팩
var cards: Array[Node3D] = []
var age := 0.0
var step := -1
var fast := false
var shade: MeshInstance3D
var rays: MeshInstance3D
var coins := CPUParticles3D.new()
var sparks := CPUParticles3D.new()
var lit := 0.0
var flash := 0.0
var final: Node3D
var final_t := -1.0
var t := 0.0
var lamps: Array[Node3D] = [] ## 탐지기에 울렸던 팩이라는 표시
static var _sheet: ArrayMesh


func _ready() -> void:
	skin.setup(30, 26, 14, false)
	add_child(skin)
	for i in 12:
		lamps.append(K.ball(self, 0.011, K.glow(Color(1, 0.12, 0.06), 3.0), Vector3.ZERO, Vector3.ONE, 14))
		lamps[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.01, 0.015, 0.05, 0.0)
	m.disable_fog = true
	shade = K.plane(self, Vector2(8, 5), m, Vector3(0, 0, -1.75))
	var s := ShaderMaterial.new()
	s.shader = preload("res://shaders/party.gdshader")
	s.set_shader_parameter("hole", 0.05)
	rays = K.plane(self, Vector2(3.4, 3.4), s, Vector3(0, 0.07, -1.45))
	for x in [shade, rays]:
		x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		x.visible = false
	# 쏟아지는 동전
	var c := CylinderMesh.new()
	c.top_radius = 0.026
	c.bottom_radius = 0.026
	c.height = 0.006
	c.radial_segments = 16
	c.rings = 1
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.7, 0.14)
	gold.metallic = 0.6
	gold.roughness = 0.28
	gold.emission_enabled = true
	gold.emission = Color(0.9, 0.5, 0.05)
	gold.emission_energy_multiplier = 0.35
	c.material = gold
	_burst(coins, c, 420, 2.6)
	coins.position = Vector3(0, 1.05, -1.25)
	coins.emission_box_extents = Vector3(1.25, 0.25, 0.16)
	coins.explosiveness = 0.25
	coins.direction = Vector3.DOWN
	coins.spread = 20.0
	coins.initial_velocity_min = 0.2
	coins.initial_velocity_max = 0.9
	coins.gravity = Vector3(0, -2.4, 0)
	var b := BoxMesh.new()
	b.size = Vector3(0.016, 0.016, 0.004)
	var p := StandardMaterial3D.new()
	p.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.vertex_color_use_as_albedo = true
	b.material = p
	_burst(sparks, b, 60, 1.2)
	sparks.position = MAIN + Vector3(0, 0, -0.05)
	sparks.emission_box_extents = Vector3(0.16, 0.22, 0.01)
	sparks.explosiveness = 0.9
	sparks.spread = 180.0
	sparks.initial_velocity_min = 0.3
	sparks.initial_velocity_max = 1.1
	sparks.gravity = Vector3(0, -0.9, 0)


func _burst(c: CPUParticles3D, m: Mesh, n: int, long: float) -> void:
	c.mesh = m
	c.amount = n
	c.lifetime = long
	c.one_shot = true
	c.emitting = false
	c.local_coords = true
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.particle_flag_rotate_y = false
	c.angle_min = -180.0
	c.angle_max = 180.0
	c.angular_velocity_min = -500.0
	c.angular_velocity_max = 500.0
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(c)


func busy() -> bool: return not now.is_empty() or not queue.is_empty() or final_t >= 0.0


## 아직 보여 주지 않은 카드의 값. 화면의 돈에서는 빼 둔다
func unseen() -> int:
	var v := 0
	for q in queue: v += Game.value(q.p.cards)
	for f in flying: v += Game.value(f.p.cards) if f.open else S.whole("안 까고 팔기")
	if now: v += Game.value(now.p.cards.slice(maxi(0, now.seen)))
	return v


func clear() -> void:
	held.clear()
	flying.clear()
	queue.clear()
	_end_pack()
	if final: final.queue_free()
	final = null
	final_t = -1.0
	drag = Vector2.ZERO
	dragging = false
	lit = 0.0
	flash = 0.0
	coins.emitting = false
	sparks.emitting = false


func hold(list: Array) -> void:
	held.clear()
	for h in list: held.append({p = h.p, x = h.x, fold = h.fold})
	flip = 0.0
	flip_to = 0.0
	drag = Vector2.ZERO


func turn() -> void: flip_to += PI


## 손에 든 팩의 자리 (무대 좌표)
func place(i: int) -> Transform3D:
	var n := held.size()
	var z := 0.92 if n == 1 else 1.12
	var x := (i - (n - 1) / 2.0) * 0.285
	var b := Basis(Vector3.BACK, -drag.x * 0.5) * Basis(Vector3.UP, flip + sin(t * 0.9) * 0.05) * Basis(Vector3.RIGHT, sin(t * 0.7) * 0.03 - 0.04)
	return Transform3D(b, Vector3(x * (0.75 if dragging and n > 1 else 1.0) + drag.x, 0.06 + drag.y, -z - 0.004 * i))


func throw(to: Vector3, open: bool) -> Array:
	var out := []
	for i in held.size():
		var h := held[i]
		flying.append({p = h.p, fold = h.fold, a = h.x, to = to, open = open, t = -0.07 * i, s = randf_range(-5, 5)})
		out.append(h.p)
	held.clear()
	sound.play("swish")
	return out


static func sheet() -> ArrayMesh:
	if _sheet: return _sheet
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 41: for i in 31:
		st.set_uv(Vector2(i / 30.0, j / 40.0))
		st.set_normal(Vector3.BACK)
		st.add_vertex(Vector3((i / 30.0 - 0.5) * 0.25, (0.5 - j / 40.0) * 0.35, 0))
	for j in 40: for i in 30:
		var a := j * 31 + i
		for q in [a, a + 1, a + 31, a + 1, a + 32, a + 31]: st.add_index(q)
	_sheet = st.commit()
	_sheet.custom_aabb = AABB(Vector3(-0.3, -0.3, -0.1), Vector3(0.6, 0.6, 0.2))
	return _sheet


## 카드. 처음에는 뒷면이 앞을 본다. y축으로 반 바퀴 돌리면 그림이 보인다
func make(c: int) -> Node3D:
	var n := Node3D.new()
	var g := Game.grade(c)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/card.gdshader")
	m.set_shader_parameter("face", load("res://art/card_%d.png" % c))
	m.set_shader_parameter("back", preload("res://art/card_back.png"))
	m.set_shader_parameter("grade", g)
	var q := K.mesh(n, sheet(), m, Vector3.ZERO)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := K.label(n, "딱 한 장" if g == 4 else S.won(S.worth(g)), 0.024, INK[g], Vector3(0, -0.138, -0.0012), Vector3(0, 180, 0))
	l.double_sided = false
	l.no_depth_test = false
	n.set_meta("mat", m)
	n.set_meta("label", l)
	add_child(n)
	return n


const FACE := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))


func _begin_pack() -> void:
	var f: Dictionary = queue.pop_front()
	now = {p = f.p, fold = f.fold, x = f.x, seen = 0, tear = 0.0, gone = 0.0}
	for i in 5:
		var c := make(f.p.cards[i])
		c.visible = false
		cards.append(c)
	step = -1
	age = 0.0


func _end_pack() -> void:
	for c in cards: c.queue_free()
	cards.clear()
	now = {}
	step = -1
	rays.visible = false


func _big(k: float) -> Basis: return Basis.from_scale(Vector3.ONE * k)


func _ease(x: float) -> float: return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


func _show(dt: float) -> void:
	var one := S.num("카드 한 장 넘기는 시간")
	var slow := maxf(0.05, S.num("다섯 번째 카드가 드러나는 시간"))
	age += dt * (maxf(1.0, S.num("누르고 있을 때 빠르기(배)")) if fast else 1.0)
	if step == -1: # 팩이 무대로 와서 뜯어진다
		var k := _ease(age / 0.25)
		now.x = now.x.interpolate_with(Transform3D(_big(1.35), MAIN + Vector3(0, 0, 0.03)), clampf(k, 0.05, 1))
		if age > 0.25 and now.tear == 0.0: sound.play("tear")
		now.tear = clampf((age - 0.25) / 0.22, 0, 1)
		if age > 0.55:
			step = 0
			age = 0.0
			sound.play("paper")
		skin.put(now.x, now.p.look, now.fold, 0.0, now.tear)
		return
	if now.gone < 1.0: # 빈 봉투가 떨어진다
		now.gone += dt * 3.0
		skin.put(Transform3D(now.x.basis.rotated(Vector3.BACK, now.gone * 0.8), now.x.origin + Vector3(0.1, -0.9, 0.05) * now.gone * now.gone), now.p.look, now.fold, 0.0, 1.0)
	if step < 4 and age >= one:
		age -= one
		now.seen = step + 1
		turned.emit(S.worth(Game.grade(now.p.cards[step])))
		step += 1
		sound.play("paper", 4.0, 1.0 + step * 0.06)
	for i in 5:
		var c := cards[i]
		c.visible = true
		if i == 4: continue
		if i >= step: c.transform = Transform3D(FACE * _big(1.75), MAIN + Vector3((i - step) * 0.004, (i - step) * 0.004, -0.006 * (i - step)))
		else:
			var seat := Transform3D(FACE * _big(0.42), Vector3((i - 2) * 0.13, -0.335, -1.16))
			c.transform = c.transform.interpolate_with(seat, 1.0 - exp(-dt * (40.0 if fast else 16.0)))
	var last := cards[4]
	var g := Game.grade(now.p.cards[4])
	if step < 4:
		last.transform = Transform3D(_big(1.75), MAIN + Vector3((4 - step) * 0.004, (4 - step) * 0.004, -0.006 * (4 - step)))
		return
	var m: ShaderMaterial = last.get_meta("mat")
	if step == 4: # 모서리부터 천천히
		var k := clampf(age / slow, 0, 1)
		m.set_shader_parameter("curl", 0.02 + 0.62 * k * k * (3 - 2 * k))
		last.get_meta("label").visible = false
		last.transform = Transform3D(Basis(Vector3.BACK, sin(age * 30.0) * 0.006 * k) * _big(1.75), MAIN)
		if k >= 1.0:
			step = 5
			age = 0.0
			sound.play("swish")
	elif step == 5: # 휙 뒤집힌다
		var k := clampf(age / 0.22, 0, 1)
		m.set_shader_parameter("curl", 0.64 * (1.0 - k))
		last.transform = Transform3D(Basis(Vector3.UP, PI * _ease(k)) * _big(1.75 + 0.35 * sin(k * PI)), MAIN + Vector3(0, 0, 0.1 * sin(k * PI)))
		if k >= 1.0:
			step = 6
			age = 0.0
			last.get_meta("label").visible = true
			if g == 4:
				ending.emit()
				return
			now.seen = 5
			turned.emit(S.worth(g))
			if g >= 2:
				celebrate(g)
				burst.emit(g)
	elif step == 6:
		last.transform = Transform3D(FACE * _big(1.75 + [0.0, 0.0, 0.06, 0.16][g] * _ease(age * 3.0) + 0.02 * sin(t * 3.0) * float(g > 1)), MAIN + Vector3(0, 0, 0.02))
		if age > [0.0, 0.55, 1.3, 3.2][g] * (2.0 if fast and g == 3 else 1.0):
			_end_pack()
			finished.emit()


## 반짝과 대박의 효과
func celebrate(g: int) -> void:
	lit = 1.0 if g == 2 else 1.6
	var s: ShaderMaterial = rays.material_override
	s.set_shader_parameter("tint", Color(0.85, 0.4, 1.0) if g == 2 else Color(1.0, 0.66, 0.15))
	s.set_shader_parameter("rainbow", 0.0)
	sparks.amount = 50 if g == 2 else 160
	var ramp := Gradient.new()
	ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	ramp.offsets = [0.0, 0.33, 0.66]
	ramp.colors = [Color.WHITE, Color(1.0, 0.5, 0.95), Color(0.4, 0.8, 1.0)] if g == 2 else [Color.WHITE, Color(1.0, 0.8, 0.2), Color(1.0, 0.25, 0.1)]
	sparks.color_initial_ramp = ramp
	sparks.restart()
	if g == 2: sound.play("shiny", 4.0)
	else:
		flash = 1.0
		coins.restart()
		for k in ["jack", "quake", "pour2"]: sound.play(k, 3.0)


## 엔딩 카드만 남기고 모두 멈춘다
func finale() -> void:
	held.clear()
	flying.clear()
	queue.clear()
	_end_pack()
	final = make(Game.ENDING)
	final.transform = Transform3D(FACE * _big(1.75), MAIN)
	final_t = 0.0


func _process(dt: float) -> void:
	t += dt
	skin.begin()
	if absf(flip - flip_to) > 0.001: flip = lerpf(flip, flip_to, 1.0 - exp(-dt * 13.0))
	if not dragging: drag = drag.lerp(Vector2.ZERO, 1.0 - exp(-dt * 12.0))
	for i in held.size():
		held[i].x = held[i].x.interpolate_with(place(i), 1.0 - exp(-dt * (30.0 if dragging else 13.0)))
		skin.put(held[i].x, held[i].p.look, held[i].fold)
	for i in lamps.size():
		lamps[i].visible = i < held.size() and held[i].p.get("lit", false)
		if lamps[i].visible: lamps[i].position = held[i].x.origin + Vector3(0, 0.225, 0.02)
	var inv := global_transform.affine_inverse()
	for f in flying:
		f.t += dt / 0.42
		var k := clampf(f.t, 0, 1)
		var at: Vector3 = f.a.origin.lerp(inv * f.to, k) + inv.basis * Vector3.UP * sin(k * PI) * 0.28
		f.x = Transform3D(f.a.basis.rotated(Vector3.BACK, f.s * k), at)
		skin.put(f.x, f.p.look, f.fold)
		if f.t >= 1.0:
			sound.play("thunk" if not f.open else "paper", -2.0)
			if f.open: queue.append(f)
			else: turned.emit(S.whole("안 까고 팔기"))
	flying = flying.filter(func(f): return f.t < 1.0)
	if final_t < 0.0:
		if now.is_empty() and not queue.is_empty(): _begin_pack()
		if now: _show(dt)
	else:
		final_t += dt
		var s: ShaderMaterial = rays.material_override
		s.set_shader_parameter("rainbow", clampf((final_t - 1.8) / 2.0, 0, 1))
		s.set_shader_parameter("tint", Color.WHITE)
		lit = clampf((final_t - 1.2) / 1.5, 0, 1) * 1.5
		var k := smoothstep(1.2, 4.0, final_t)
		final.transform = Transform3D(Basis(Vector3.UP, TAU * 2.0 * smoothstep(1.2, 3.8, final_t) + sin(t * 0.8) * 0.18 * k) * FACE * _big(1.75), MAIN + Vector3(-0.34 * smoothstep(4.2, 5.2, final_t), 0.02 + 0.012 * sin(t * 1.3), 0))
		rays.position.x = final.position.x
	skin.done()
	# 뒤를 어둡게, 빛살
	var m: StandardMaterial3D = shade.material_override
	var want := 0.4 if final_t >= 0.0 else 0.66 if now else 0.28 if held.size() > 0 else 0.0
	m.albedo_color.a = move_toward(m.albedo_color.a, want, dt * 3.0)
	shade.visible = m.albedo_color.a > 0.005
	if final_t < 0.0:
		rays.position.x = 0.0
		lit = move_toward(lit, 0.0, dt * 0.55)
	rays.visible = lit > 0.01 and (not now.is_empty() or final_t >= 0.0)
	var s: ShaderMaterial = rays.material_override
	s.set_shader_parameter("power", clampf(lit, 0, 1) * 0.5)
	s.set_shader_parameter("spin", t * 1.5)
	s.set_shader_parameter("hue", fposmod(t * 0.12, 1.0))
	flash = move_toward(flash, 0.0, dt * 2.2)
