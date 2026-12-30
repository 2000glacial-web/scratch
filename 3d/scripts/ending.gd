extends Node3D
## 결말 네 장면. 게임과 같은 방, 부품, 빛으로 만들고 같은 눈(카메라)으로 이어서 보여 준다.
## 문 밖 계단과 땅굴 속만 방 아래(y -20, -40)에 따로 짓는다

const K := preload("res://scripts/kit.gd")
const Deco := preload("res://scripts/deco.gd")
const SEAT := Vector3(0, 1.86, 1.28)
const SHOW := {pay = 8.2, tunnel = 8.6, boss = 7.0, bet = 5.6} ## 글이 나오는 때 (초)

var main: Node3D
var how := "" ## 지금 보여 주는 결말
var t := 0.0
var black := 0.0
var told := false
var sets := {}
var rat: Node3D
var mask: Node3D
var fires: Array[Node3D] = []
var paper_fire := Node3D.new()
var me: MeshInstance3D
var me_mat := StandardMaterial3D.new()
var blue := OmniLight3D.new()
var seen_sfx := {}


func start(id: String) -> void:
	stop()
	how = id
	t = 0.0
	told = false
	seen_sfx.clear()
	if not sets.has(id):
		sets[id] = Node3D.new()
		add_child(sets[id])
		call("_build_" + id)
	sets[id].visible = true
	main.tool_.visible = false
	main.ticket.visible = false
	if id == "bet":
		main.machines.mask.visible = false
	elif id == "pay":
		main.room.door_leaf.rotation.y = 0.0


func stop() -> void:
	how = ""
	black = 0.0
	for k in sets:
		sets[k].visible = false
	main.tool_.visible = true
	main.ticket.visible = true
	main.machines.mask.visible = true


func skip() -> void:
	if how != "" and not told:
		t = maxf(t, SHOW[how])


func _once(id: String, at: float, k := 0.0) -> void:
	if t >= at and not seen_sfx.has(id + str(at)):
		seen_sfx[id + str(at)] = true
		main.sound.play(id)
		if k > 0:
			main.bump(0.0, k)


static func _u(x: float, a: float, b: float) -> float:
	return smoothstep(0.0, 1.0, clampf((x - a) / (b - a), 0.0, 1.0))


## 화면을 까맣게 덮었다가 연다. at에 가장 어둡다
func _cut(at: float) -> void:
	black = clampf(1.35 - absf(t - at) * 3.0, 0.0, 1.0)


func _eye(at: Vector3, yaw: float, pitch: float) -> void:
	main.cam.position = at
	main.cam.rotation_degrees = Vector3(pitch, yaw, 0)


func step(dt: float) -> void:
	t += dt
	call("_step_" + how)
	if t >= SHOW[how] and not told:
		told = true
		main.ui.show_panel("win")


## 벽 한 장: 방의 벽과 같은 무늬
func _wall(p: Node3D, size: Vector2, at: Vector3, rot: Vector3) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://art/wall.png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.9
	m.uv1_scale = Vector3(size.x / 2.75, size.y / 2.75, 1)
	K.plane(p, size, m, at, rot)


func _sky(p: Node3D, colors: Array, at: Vector3, size: Vector2) -> void:
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_LINEAR
	g.offsets = PackedFloat32Array(range(colors.size()).map(func(i): return i / float(colors.size() - 1)))
	g.colors = PackedColorArray(colors)
	var x := GradientTexture2D.new()
	x.gradient = g
	x.width = 4
	x.height = 128
	x.fill_from = Vector2(0, 1)
	x.fill_to = Vector2(0, 0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = x
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	K.plane(p, size, m, at).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _spot(p: Node3D, at: Vector3, to: Vector3, c: Color, e: float, far: float, angle: float, fog: float) -> SpotLight3D:
	var l := SpotLight3D.new()
	p.add_child(l)
	l.position = at
	l.basis = Basis.looking_at(to - at, Vector3.UP if absf((to - at).normalized().y) < 0.98 else Vector3.RIGHT)
	l.light_color = c
	l.light_energy = e
	l.spot_range = far
	l.spot_angle = angle
	l.shadow_enabled = true
	l.shadow_blur = 1.4
	l.light_volumetric_fog_energy = fog
	return l


func _omni(p: Node3D, at: Vector3, c: Color, e: float, far: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = c
	l.light_energy = e
	l.omni_range = far
	p.add_child(l)
	return l


## 차용증 한 장
func _iou(p: Node3D, at: Vector3, rot := Vector3.ZERO, s := 1.0) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation_degrees = rot
	n.scale = Vector3.ONE * s
	p.add_child(n)
	K.box(n, Vector3(0.22, 0.004, 0.3), K.flat(Color(0.82, 0.76, 0.6), 0.0, 0.95), Vector3.ZERO)
	K.label(n, "차용증", 0.05, Color(0.12, 0.08, 0.06), Vector3(0, 0.004, -0.1), Vector3(-90, 0, 0))
	for i in 4:
		K.box(n, Vector3(0.16, 0.001, 0.005), K.flat(Color(0.3, 0.24, 0.2)), Vector3(0, 0.003, -0.04 + i * 0.03))
	K.cyl(n, 0.022, 0.002, K.flat(Color(0.7, 0.08, 0.05)), Vector3(0.065, 0.003, 0.11), Vector3.ZERO, -1, 10)
	return n


# ───────── 빚 갚기: 문을 열고 계단을 올라 아침으로 ─────────
func _build_pay() -> void:
	var p: Node3D = sets.pay
	p.position = Vector3(0, -20, 0)
	var stone := K.tex("gray", 0.8, 0.0, 0.9, Color(0.75, 0.74, 0.7))
	var rust := K.tex("rust", 1.2, 0.5, 0.75)
	K.box(p, Vector3(2.0, 0.2, 2.4), K.tex("floor", 0.42, 0.0, 0.55), Vector3(0, -0.1, 1.2))
	for i in 13:
		K.box(p, Vector3(2.0, 0.17 * (i + 1), 0.3), stone, Vector3(0, 0.085 * (i + 1), -0.15 - i * 0.29))
		K.box(p, Vector3(2.0, 0.025, 0.04), K.tex("amber", 1.5, 0.1, 0.8, Color(0.7, 0.7, 0.7)), Vector3(0, 0.17 * (i + 1) - 0.008, -0.02 - i * 0.29))
	for x in [-1, 1]:
		_wall(p, Vector2(7.4, 5.5), Vector3(x * 1.0, 2.2, -0.9), Vector3(0, -90 * x, 0))
		K.cyl(p, 0.022, 4.4, rust, Vector3(x * 0.92, 2.0, -1.85), Vector3(-60, 0, 0), -1, 8)
		for i in 4:
			K.box(p, Vector3(0.08, 0.03, 0.03), rust, Vector3(x * 0.96, 1.15 + i * 0.58, -0.4 - i * 1.0))
	K.box(p, Vector3(2.1, 0.12, 5.4), K.tex("rust", 0.5, 0.0, 0.95, Color(0.5, 0.5, 0.5)), Vector3(0, 3.95, -1.6), Vector3(26, 0, 0))
	for y in [0.0, 0.11]:
		K.cyl(p, 0.035, 5.2, rust, Vector3(-0.8 + y, 3.72, -1.6), Vector3(-64, 0, 0), -1, 8)
	# 꼭대기의 열린 문
	var top := Vector3(0, 2.21, -3.8)
	for x in [-1, 1]:
		_wall(p, Vector2(0.45, 3.4), top + Vector3(x * 0.8, 1.6, 0.0), Vector3.ZERO)
		K.box(p, Vector3(0.12, 2.15, 0.18), rust, top + Vector3(x * 0.62, 1.07, 0.02))
	K.box(p, Vector3(1.36, 0.12, 0.18), rust, top + Vector3(0, 2.18, 0.02))
	_wall(p, Vector2(2.0, 1.2), top + Vector3(0, 2.84, 0.0), Vector3.ZERO)
	K.box(p, Vector3(0.55, 0.18, 0.07), K.flat(Color(0.03, 0.08, 0.05)), top + Vector3(0, 2.38, 0.1))
	K.label(p, "비상구", 0.13, Color(0.3, 1.0, 0.55), top + Vector3(0, 2.375, 0.14), Vector3.ZERO, 2.2)
	var leaf: Node3D = main.room.door_leaf.duplicate()
	p.add_child(leaf)
	leaf.position = top + Vector3(-0.55, 0, 0.06)
	leaf.rotation_degrees.y = -104
	for c in leaf.find_children("*", "Label3D", true, false):
		c.queue_free()
	# 바깥: 골목과 해 뜨는 동네
	K.box(p, Vector3(14, 0.1, 9), K.tex("floor", 0.3, 0.0, 0.8, Color(0.8, 0.7, 0.6)), top + Vector3(0, -0.06, -4.5))
	_sky(p, [Color(1.0, 0.62, 0.28), Color(1.0, 0.5, 0.26), Color(0.75, 0.38, 0.34), Color(0.3, 0.26, 0.4), Color(0.12, 0.16, 0.3)], top + Vector3(0, 4.0, -14), Vector2(34, 9))
	K.ball(p, 0.75, K.glow(Color(1.0, 0.72, 0.36), 5.0), top + Vector3(0.25, 1.05, -13.5), Vector3.ONE, 20)
	var town := K.tex("rust", 0.5, 0.0, 0.95, Color(0.42, 0.34, 0.36))
	var win := K.glow(Color(1.0, 0.75, 0.4), 0.9)
	for q in [[-2.6, 2.6, 1.3], [-1.35, 1.5, 0.9], [-0.55, 0.75, 0.7], [1.15, 0.95, 0.8], [1.95, 2.1, 0.8], [3.0, 3.0, 1.2]]:
		K.box(p, Vector3(q[2], q[1], 0.8), town, top + Vector3(q[0], q[1] / 2, -9.0))
		for i in int(q[1] / 0.36):
			if (i * 7 + int(q[0] * 10)) % 3:
				K.box(p, Vector3(0.1, 0.13, 0.02), win, top + Vector3(q[0] - 0.15 + 0.3 * (i % 2), 0.25 + i * 0.36, -8.59))
	for x in [-0.95, 0.98]: # 골목의 전봇대
		K.cyl(p, 0.035, 3.0, K.tex("dark", 1.0), top + Vector3(x, 1.5, -5.0), Vector3.ZERO, -1, 7)
		K.box(p, Vector3(0.5, 0.04, 0.04), K.tex("dark", 1.0), top + Vector3(x, 2.5, -5.0))
	for y in [2.52, 2.4]:
		K.cyl(p, 0.008, 2.0, K.flat(Color(0.03, 0.03, 0.03)), top + Vector3(0, y, -5.0), Vector3(0, 0, 90), -1, 4)
	for i in 9: # 찢어 버린 차용증
		var a := fmod(i * 0.618, 1.0)
		var k := i % 5
		K.box(p, Vector3(0.09, 0.004, 0.07), K.flat(Color(0.85, 0.78, 0.62), 0.0, 0.95), Vector3(-0.65 + a * 1.3, 0.17 * (k + 1) + 0.006, -0.13 - k * 0.29), Vector3(0, i * 47, 0))
	_spot(p, top + Vector3(0.35, 3.2, -4.4), Vector3(-0.05, 0.4, -0.2), Color(1.0, 0.68, 0.36), 9.0, 11.0, 24, 2.2)
	_omni(p, top + Vector3(0, 1.3, -0.7), Color(1.0, 0.62, 0.32), 1.3, 3.4)
	_omni(p, Vector3(0, 1.8, 1.2), Color(0.4, 0.8, 0.65), 0.35, 3.0)


func _step_pay() -> void:
	if t < 5.0:
		var a := _u(t, 0.2, 2.6)
		var b := _u(t, 3.0, 5.0)
		_eye(SEAT.lerp(Vector3(1.55, 1.72, 4.3), a).lerp(Vector3(3.3, 1.72, 4.3), b), lerpf(0.0, -90.0, _u(t, 0.0, 1.8)), lerpf(-22.0, -5.0, a))
		main.room.door_leaf.rotation.y = -1.7 * _u(t, 2.2, 4.2)
	else:
		var c := _u(t, 5.0, 11.0)
		_eye(Vector3(0, -20, 0) + Vector3(0, 1.62, 1.7).lerp(Vector3(0, 1.95, 0.75), c) + Vector3(0, 0.02 * absf(sin(t * 3.0)) * (1.0 - c), 0), 0, 17)
	_cut(5.0)
	_once("cash", 2.2)


# ───────── 땅굴: 생쥐를 따라 달빛으로 ─────────
func _tube(z: float) -> Vector3:
	return Vector3(0.28 * sin(z * 0.55), 0.1 * sin(z * 0.8), z)


func _build_tunnel() -> void:
	var p: Node3D = sets.tunnel
	p.position = Vector3(0, -40, 0)
	var dirt := K.tex("dirt", 1.3, 0.0, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var rings := []
	for i in 25: # 손으로 판 울퉁불퉁한 굴
		var c := _tube(1.2 - i * 0.4)
		var ring := []
		for k in 14:
			var a := TAU * k / 14
			var r := 0.72 + rng.randf_range(-0.09, 0.09)
			ring.append(c + Vector3(cos(a) * r * 1.08, maxf(sin(a) * r, -0.5 + rng.randf_range(-0.02, 0.03)), rng.randf_range(-0.08, 0.08)))
		rings.append(ring)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in 24:
		for k in 14:
			var q: Array = [rings[i][k], rings[i][(k + 1) % 14], rings[i + 1][(k + 1) % 14], rings[i + 1][k]]
			for j in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(q[j])
	st.generate_normals()
	var two: StandardMaterial3D = dirt.duplicate()
	two.cull_mode = BaseMaterial3D.CULL_DISABLED
	K.mesh(p, st.commit(), two, Vector3.ZERO)
	K.box(p, Vector3(3, 3, 0.1), dirt, Vector3(0, 0, 1.3))
	var pebble := K.tex("gray", 2.0, 0.0, 0.9, Color(0.6, 0.55, 0.5))
	for i in 34:
		var z := 0.4 - rng.randf() * 8.4
		var x := rng.randf_range(0.25, 0.62) * (1 if i % 2 else -1)
		K.ball(p, rng.randf_range(0.02, 0.07), pebble if i % 3 else dirt, _tube(z) + Vector3(x, -0.47, 0), Vector3(1, 0.7, 1), 6)
	var wood := K.tex("wood", 1.6, 0.0, 0.85)
	for z in [-1.3, -3.7, -6.2]: # 무너지지 않게 받친 널빤지
		var c := _tube(z)
		for x in [-1, 1]:
			K.box(p, Vector3(0.1, 1.15, 0.1), wood, c + Vector3(x * 0.6, 0.03, 0), Vector3(0, 0, x * 4))
		K.box(p, Vector3(1.36, 0.09, 0.13), wood, c + Vector3(0, 0.59, 0), Vector3(0, 0, 2))
	var cap := K.glow(Color(1.0, 0.75, 0.42), 5.0) # 방에서 끌어온 알전구
	K.ball(p, 0.035, cap, _tube(-1.3) + Vector3(0.22, 0.43, 0.05))
	K.cyl(p, 0.006, 0.12, K.flat(Color(0.04, 0.04, 0.04)), _tube(-1.3) + Vector3(0.22, 0.5, 0.05), Vector3.ZERO, -1, 5)
	_omni(p, _tube(-1.3) + Vector3(0.2, 0.36, 0.12), Color(1.0, 0.66, 0.36), 0.9, 2.6).shadow_enabled = true
	for q in [["pick", Vector3(-0.42, -0.45, -2.5), Vector3(-6, 20, 14)], ["spoon", Vector3(0.4, -0.45, -3.1), Vector3(84, 50, 0)]]:
		var n := Node3D.new()
		p.add_child(n)
		main.Tunnel.make(n, q[0])
		n.scale = Vector3.ONE * 2.0
		n.position = _tube(q[1].z) + Vector3(q[1].x, q[1].y, 0)
		n.rotation_degrees = q[2]
	# 바깥: 달, 풀, 두고 온 동네
	var out := _tube(-8.4)
	K.box(p, Vector3(30, 0.1, 18), K.tex("dirt", 0.6, 0.0, 1.0, Color(0.35, 0.5, 0.4)), out + Vector3(0, -0.52, -9.1))
	_sky(p, [Color(0.09, 0.2, 0.36), Color(0.05, 0.12, 0.26), Color(0.02, 0.05, 0.13), Color(0.008, 0.02, 0.06)], out + Vector3(0, 6, -20), Vector2(50, 15))
	K.ball(p, 1.15, K.glow(Color(0.85, 0.93, 1.0), 2.6), out + Vector3(0.7, 3.3, -19), Vector3(1, 1, 0.2), 24)
	for q in [[0.35, 3.6, 0.2], [1.05, 3.1, 0.28], [0.75, 2.75, 0.14]]:
		K.ball(p, q[2], K.glow(Color(0.6, 0.72, 0.85), 1.0), out + Vector3(q[0], q[1], -18.72), Vector3(1, 1, 0.1), 12)
	var star := K.glow(Color(0.8, 0.9, 1.0), 2.0)
	for i in 60:
		K.box(p, Vector3.ONE * 0.05, star, out + Vector3(rng.randf_range(-9, 9), rng.randf_range(1.5, 9), -19.5))
	var town := K.tex("rust", 0.5, 0.0, 0.95, Color(0.14, 0.17, 0.22))
	for q in [[-4.2, 2.0, 1.6], [-2.6, 1.3, 1.2], [-1.4, 1.75, 0.9], [2.6, 1.2, 1.4], [4.1, 1.8, 1.3]]:
		K.box(p, Vector3(q[2], q[1], 1), town, out + Vector3(q[0], q[1] / 2 - 0.5, -14))
	K.box(p, Vector3(0.16, 0.16, 0.02), K.glow(Color(1.0, 0.7, 0.3), 2.4), out + Vector3(-1.5, 0.55, -13.48)) # 아직 불 켜진 그 방
	var grass := K.tex("green", 2.0, 0.0, 0.9, Color(0.6, 0.8, 0.6))
	for i in 70:
		var h := rng.randf_range(0.1, 0.32)
		K.box(p, Vector3(0.012, h, 0.012), grass, out + Vector3(rng.randf_range(-1.5, 1.5), h / 2 - 0.5, rng.randf_range(-2.6, 0.05)), Vector3(rng.randf_range(-14, 14), 0, rng.randf_range(-20, 20)))
	_spot(p, out + Vector3(0.7, 2.7, -6.0), _tube(-4.8) + Vector3(0, -0.5, 0), Color(0.55, 0.78, 1.0), 9.0, 12.0, 20, 2.6)
	_omni(p, out + Vector3(0, 0.4, 0.4), Color(0.45, 0.7, 1.0), 1.2, 3.0)
	rat = Deco.dress(preload("res://art/models/rat.glb").instantiate())
	rat.scale = Vector3.ONE * 1.7
	p.add_child(rat)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://art/ticket_cash.png")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	K.plane(rat, Vector2(0.24, 0.15), m, Vector3(0, 0.05, -0.15), Vector3(-70, 0, 0))


func _step_tunnel() -> void:
	if t < 1.5:
		var a := _u(t, 0.0, 1.5)
		_eye(SEAT.lerp(Vector3(-1.86, 0.35, 1.28), a), 90, lerpf(-29.0, -84.0, _u(t, 0.0, 1.1)))
	else:
		var z := lerpf(0.4, -4.3, _u(t, 1.5, 9.0))
		var at := _tube(z)
		var to := _tube(z - 2.0)
		var walk := 1.0 - _u(t, 7.5, 9.0)
		_eye(Vector3(0, -40, 0) + at + Vector3(0, 0.06 + 0.025 * absf(sin(t * 4.0)) * walk, 0), rad_to_deg(atan2(at.x - to.x, 2.0)) + sin(t * 4.0) * walk, lerpf(-9.0, 3.0, _u(t, 4.0, 8.5)))
		var rz := lerpf(-1.0, -6.6, _u(t, 1.7, 7.2))
		var go := 1.0 - _u(t, 6.6, 7.2)
		rat.position = _tube(rz) + Vector3(0.12, -0.49 + 0.012 * absf(sin(t * 20.0)) * go, 0)
		rat.rotation_degrees.y = lerpf(0.0, 152.0, _u(t, 7.3, 7.9)) # 밖에 다 와서 돌아보며 기다린다
		for i in 4:
			var leg: Node3D = rat.find_child("leg%d" % i, true, false)
			leg.rotation.x = cos(t * 24.0 + (0.0 if i in [0, 3] else PI)) * 0.55 * go
	_cut(1.5)


# ───────── 빚쟁이 되기: 이제 내가 카운터 안쪽에 있다 ─────────
func _build_boss() -> void:
	var p: Node3D = sets.boss
	# 비어 있는 의자와 새 차용증: 다음 사람을 기다린다
	var wood := K.tex("wood", 1.4, 0.0, 0.8)
	var rust := K.tex("rust", 2.0, 0.5, 0.7)
	var chair := Node3D.new()
	chair.position = Vector3(0.05, 0, 1.02)
	chair.rotation_degrees.y = 14
	p.add_child(chair)
	K.box(chair, Vector3(0.44, 0.045, 0.44), wood, Vector3(0, 0.47, 0))
	K.box(chair, Vector3(0.44, 0.2, 0.03), wood, Vector3(0, 0.86, 0.21))
	for x in [-1, 1]:
		K.box(chair, Vector3(0.035, 1.0, 0.035), rust, Vector3(x * 0.2, 0.5, 0.21))
		K.box(chair, Vector3(0.035, 0.46, 0.035), rust, Vector3(x * 0.2, 0.23, -0.2))
	_iou(p, Vector3(0.3, 0.756, 0.15), Vector3(0, 68, 0), 1.5)
	var pen := K.flat(Color(0.05, 0.07, 0.2), 0.2, 0.3)
	K.cyl(p, 0.008, 0.16, pen, Vector3(0.56, 0.765, 0.0), Vector3(90, 30, 0), -1, 6)
	# 카운터 안쪽에 놓인 장부와 돈다발
	var c := Node3D.new()
	c.position = Vector3(2.5, 0, 1.28)
	c.rotation_degrees.y = -90
	p.add_child(c)
	K.box(c, Vector3(0.3, 0.035, 0.22), K.tex("dark", 2.0, 0.1), Vector3(-0.42, 0.94, -0.5), Vector3(0, 186, 0))
	K.box(c, Vector3(0.27, 0.012, 0.2), K.flat(Color(0.8, 0.74, 0.6), 0.0, 0.95), Vector3(-0.42, 0.962, -0.5), Vector3(0, 186, 0))
	K.label(c, "빚 장부", 0.045, Color(0.5, 0.05, 0.03), Vector3(-0.42, 0.97, -0.5), Vector3(-90, 186, 0))
	for i in 3:
		K.box(c, Vector3(0.17, 0.03, 0.08), K.tex("green", 3.0, 0.0, 0.9), Vector3(0.42, 0.936 + i * 0.031, -0.48), Vector3(0, 170 + i * 9, 0))
	# 유리에 비친 내 모습: 게임 속 빚쟁이 그림 그대로
	me_mat.albedo_texture = load("res://art/guest.png")
	me_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	me_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	me_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	me_mat.no_depth_test = true
	me_mat.uv1_scale = Vector3(1.0 / main.shop.MAN_FRAMES, 1, 1)
	me = K.plane(p, main.shop.MAN_PX, me_mat, Vector3.ZERO)
	me.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _step_boss() -> void:
	if t < 1.6:
		_eye(SEAT.lerp(SEAT + Vector3(0.7, -0.1, 0), _u(t, 0.0, 1.6)), -90, -14)
		me.visible = false
	else:
		main.game.guest = {}
		_eye(Vector3(3.52, 1.72, 1.28).lerp(Vector3(3.36, 1.7, 1.28), _u(t, 1.6, 8.0)), 90, -13)
		me.visible = true
		me_mat.albedo_color = Color(1.5, 1.5, 1.45, 0.42 * _u(t, 2.4, 4.4))
		me_mat.uv1_offset.x = (int(t * 1.6) % 2 if t < 5.2 or t > 6.6 else 8 + int(t * 2.5) % 2) / float(main.shop.MAN_FRAMES)
		main.shop.pixel_fit(me, Vector3(1.75, 2.2, 1.86), 0.030)
	_cut(1.6)
	_once("knock", 0.3)


# ───────── 도깨비 내기: 슬롯 위의 가면이 테이블 앞으로 내려온다 ─────────
func _build_bet() -> void:
	var p: Node3D = sets.bet
	mask = Node3D.new()
	p.add_child(mask)
	mask.add_child(Deco.model("dokkaebi"))
	var eye := K.glow(Color(0.25, 0.75, 1.0), 3.0)
	for x in [-1, 1]:
		K.ball(mask, 0.0125, eye, Vector3(x * 0.028, 0.1375, 0.036), Vector3(1.25, 0.62, 0.6), 10).rotation_degrees.z = x * 16
	for i in 7:
		var n := Node3D.new()
		p.add_child(n)
		_flame(n, 0.035)
		fires.append(n)
	blue.light_color = Color(0.35, 0.75, 1.0)
	blue.omni_range = 2.2
	p.add_child(blue)
	# 테이블 위의 술상
	var brass := K.flat(Color(0.72, 0.52, 0.22), 0.75, 0.35)
	var milk := K.flat(Color(0.86, 0.83, 0.74), 0.0, 0.5)
	for q in [Vector3(-0.26, 0.752, 0.24), Vector3(0.24, 0.752, -0.1)]:
		K.cyl(p, 0.06, 0.055, brass, q + Vector3(0, 0.028, 0), Vector3.ZERO, 0.085, 16)
		K.cyl(p, 0.078, 0.004, milk, q + Vector3(0, 0.055, 0), Vector3.ZERO, -1, 16)
	var k := Vector3(0.5, 0.752, 0.02) # 주전자
	K.cyl(p, 0.1, 0.13, brass, k + Vector3(0, 0.065, 0), Vector3.ZERO, 0.075, 16)
	K.cyl(p, 0.07, 0.015, brass, k + Vector3(0, 0.137, 0), Vector3.ZERO, -1, 14)
	K.ball(p, 0.014, brass, k + Vector3(0, 0.155, 0))
	K.cyl(p, 0.014, 0.12, brass, k + Vector3(-0.12, 0.1, 0.0), Vector3(0, 0, 50), -1, 8)
	for i in 9:
		var a := PI * i / 8
		K.box(p, Vector3(0.012, 0.035, 0.012), brass, k + Vector3(cos(a) * 0.085, 0.13 + sin(a) * 0.1, 0), Vector3(0, 0, rad_to_deg(a)))
	var gold := K.tex("coin", 1.0, 0.7, 0.4) if false else K.flat(Color(0.8, 0.52, 0.16), 0.8, 0.35)
	for i in 34: # 내기에 쓴 엽전
		var a := i * 2.4
		var r := 0.028 * sqrt(i)
		K.cyl(p, 0.024, 0.006, gold, Vector3(-0.5 + cos(a) * r, 0.756 + 0.007 * maxi(0, 5 - i / 5), -0.02 + sin(a) * r), Vector3((i % 5 - 2) * 5, 0, (i % 3 - 1) * 6), -1, 12)
	# 푸른 불에 타는 차용증
	_iou(p, Vector3(0.0, 0.757, 0.12), Vector3(0, 8, 0), 1.15)
	p.add_child(paper_fire)
	paper_fire.position = Vector3(0.05, 0.765, 0.05)
	for q in [[0.0, 0.0, 0.045], [0.07, -0.04, 0.032], [-0.06, -0.06, 0.036], [0.05, 0.06, 0.026]]:
		var n := Node3D.new()
		n.position = Vector3(q[0], 0, q[1])
		paper_fire.add_child(n)
		_flame(n, q[2])
	K.box(p, Vector3(0.15, 0.002, 0.13), K.flat(Color(0.03, 0.025, 0.025), 0.0, 1.0), Vector3(0.04, 0.761, 0.03), Vector3(0, 20, 0))


func _flame(n: Node3D, r: float) -> void:
	K.ball(n, r, K.glow(Color(0.08, 0.4, 1.0), 1.5), Vector3(0, r, 0), Vector3(1, 1.1, 1), 8)
	K.cyl(n, r * 0.92, r * 2.6, K.glow(Color(0.08, 0.4, 1.0), 1.5), Vector3(0, r * 2.4, 0), Vector3.ZERO, 0.0, 8)
	K.ball(n, r * 0.55, K.glow(Color(0.6, 0.9, 1.0), 2.4), Vector3(0, r * 0.9, r * 0.6), Vector3(1, 1.5, 0.8), 8)


func _step_bet() -> void:
	var a := _u(t, 0.4, 3.2)
	var from: Transform3D = main.machines.mask.global_transform
	var at := Vector3(0.0, 0.84, -0.5)
	mask.position = from.origin.lerp(at, a) + Vector3(0, sin(a * PI) * 0.25 + 0.012 * sin(t * 1.8), 0)
	mask.scale = Vector3.ONE * lerpf(1.2, 3.1, a)
	mask.rotation_degrees = Vector3(lerpf(4.0, -8.0, a), lerpf(-22.0, 0.0, a), 3.0 * sin(t * 1.3) * a + (5.0 * sin(t * 14.0) if t > 3.6 and t < 4.7 else 0.0)) # 껄껄 웃는다
	for i in fires.size():
		var w := t * 0.5 + i * TAU / fires.size()
		fires[i].position = mask.position + Vector3(cos(w) * 0.72 * mask.scale.x / 3.1, 0.42 + 0.2 * sin(w * 2.0 + i), sin(w) * 0.25 - 0.1) * Vector3(1, a, 1)
		fires[i].scale = Vector3(1, 1.0 + 0.2 * sin(t * 13.0 + i * 2.0), 1)
	for i in paper_fire.get_child_count():
		paper_fire.get_child(i).scale = Vector3(1, 1.0 + 0.35 * sin(t * 12.0 + i * 1.9), 1)
	blue.position = mask.position + Vector3(0.0, 0.35, 0.65)
	blue.light_energy = 0.55 + 0.12 * sin(t * 9.0)
	_eye(SEAT.lerp(Vector3(0, 1.5, 1.2), a), 0, lerpf(-22.0, -20.0, a))
	_once("growl", 0.2)
	_once("big", 3.6, 0.6)
