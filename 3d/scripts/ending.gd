extends Node3D
## 탈출 엔딩: 마지막 자물쇠가 떨어지고, 게임과 같은 방의 문이 열려 계단을 올라 새벽 골목으로 나간다.
## 문 밖의 계단과 골목만 방 아래(y -20)에 따로 짓는다

const K := preload("res://scripts/kit.gd")
const DOOR := Vector3(3.71, 0, 4.3)
const END := 12.5 ## 글이 나오는 때 (초)
const CUT := 5.2 ## 문을 지나 계단으로 넘어가는 때
const O := Vector3(0, -20, 0)

var main: Node3D
var on := false
var t := 0.0
var black := 0.0
var white := 0.0
var told := false
var set_: Node3D
var seen := {}


func start() -> void:
	on = true
	t = 0.0
	told = false
	seen.clear()
	if set_ == null:
		_build()
	set_.visible = true
	main.room.door_leaf.rotation.y = 0.0


func stop() -> void:
	on = false
	black = 0.0
	if set_:
		set_.visible = false
	main.room.door_leaf.rotation.y = 0.0
	main.cam.position = main.CAM
	main.cam.fov = 65.0
	main._fit()


func skip() -> void:
	if not told and t > 1.0:
		t = maxf(t, END)


static func _u(x: float, a: float, b: float) -> float:
	return smoothstep(0.0, 1.0, clampf((x - a) / (b - a), 0.0, 1.0))


func _once(id: String, at: float, db := 0.0) -> void:
	if t >= at and not seen.has(id + str(at)):
		seen[id + str(at)] = true
		main.sound.play(id, db)


func _wall(size: Vector2, at: Vector3, rot: Vector3) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://art/wall.png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.9
	m.uv1_scale = Vector3(size.x / 2.75, size.y / 2.75, 1)
	K.plane(set_, size, m, at, rot)


func _light(at: Vector3, c: Color, e: float, far: float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = c
	l.light_energy = e
	l.omni_range = far
	l.shadow_enabled = far > 4.0
	set_.add_child(l)


## 계단은 -z 쪽으로 올라가고, 위에는 새벽 골목이 있다
func _build() -> void:
	set_ = Node3D.new()
	set_.position = O
	add_child(set_)
	var stone := K.tex("floor", 0.6, 0.0, 0.8)
	var rust := K.tex("rust", 1.4, 0.5, 0.75)
	K.box(set_, Vector3(2.0, 0.1, 2.4), stone, Vector3(0, -0.05, 1.0))
	for i in 14:
		K.box(set_, Vector3(2.0, 0.2, 0.34), stone, Vector3(0, i * 0.2 + 0.1, -0.3 - i * 0.32))
		K.box(set_, Vector3(2.0, 0.025, 0.04), rust, Vector3(0, i * 0.2 + 0.195, -0.14 - i * 0.32))
	_wall(Vector2(9.0, 5.5), Vector3(-1.0, 2.6, -2.2), Vector3(0, 90, 0))
	_wall(Vector2(9.0, 5.5), Vector3(1.0, 2.6, -2.2), Vector3(0, -90, 0))
	K.box(set_, Vector3(2.0, 0.1, 3.2), K.tex("rust", 0.5, 0.0, 0.95, Color(0.5, 0.5, 0.5)), Vector3(0, 2.8, 0.7))
	for x in [-0.93, 0.93]: # 난간
		var h := K.cyl(set_, 0.03, 5.3, rust, Vector3(x, 2.35, -2.4), Vector3.ZERO, -1, 8)
		h.rotation.x = -(PI / 2 - atan2(2.8, 4.48))
	# 골목: 바닥, 양쪽 건물, 전봇대, 하늘
	K.box(set_, Vector3(14, 0.1, 22), stone, Vector3(0, 2.75, -15.6))
	var brick := K.tex("rust", 0.35, 0.0, 0.95, Color(0.55, 0.5, 0.5))
	for q in [[-3.4, 5.2, -9.0, 5.0], [3.6, 6.2, -8.0, 5.0], [-3.8, 7.2, -15.0, 6.0], [4.0, 5.0, -14.5, 6.0], [-4.2, 4.6, -21.5, 6.0], [4.4, 6.8, -21.0, 6.0]]:
		K.box(set_, Vector3(3.6, q[1], q[3]), brick, Vector3(q[0], 2.8 + q[1] / 2, q[2]))
		K.box(set_, Vector3(3.8, 0.14, q[3] + 0.2), K.tex("dark", 1.0, 0.2), Vector3(q[0], 2.8 + q[1], q[2]))
		var s := -signf(q[0])
		for k in 5: # 창문. 한두 곳만 불이 켜져 있다
			var lit: bool = (k + int(q[1])) % 4 == 0
			K.box(set_, Vector3(0.04, 0.8, 0.7), K.glow(Color(1.0, 0.75, 0.4), 1.2) if lit else K.flat(Color(0.05, 0.07, 0.1), 0.2, 0.25), Vector3(q[0] + s * 1.81, 4.3 + (k / 3) * 1.5, q[2] - 1.6 + (k % 3) * 1.6))
	for q in [[-1.45, -11.0], [1.6, -18.0]]:
		K.cyl(set_, 0.09, 6.0, K.tex("gray", 1.0, 0.1), Vector3(q[0], 5.8, q[1]), Vector3.ZERO, 0.07, 8)
		K.box(set_, Vector3(1.4, 0.08, 0.08), K.tex("dark", 1.0, 0.3), Vector3(q[0], 8.2, q[1]))
	for x in [-0.6, 0.0, 0.55]: # 전깃줄
		var a := Vector3(-1.45 + x, 8.25, -11.0)
		var b := Vector3(1.6 + x, 8.25, -18.0)
		for k in 6:
			var p0 := a.lerp(b, k / 6.0) - Vector3(0, sin(k / 6.0 * PI) * 0.5, 0)
			var p1 := a.lerp(b, (k + 1) / 6.0) - Vector3(0, sin((k + 1) / 6.0 * PI) * 0.5, 0)
			var c := K.cyl(set_, 0.012, p0.distance_to(p1), K.flat(Color(0.02, 0.02, 0.02)), (p0 + p1) / 2, Vector3.ZERO, -1, 4)
			c.quaternion = Quaternion(Vector3.UP, (p1 - p0).normalized())
	var g := Gradient.new() # 새벽 하늘
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.62, 0.3), Color(0.95, 0.5, 0.42), Color(0.42, 0.42, 0.6), Color(0.1, 0.16, 0.3)])
	var x := GradientTexture2D.new()
	x.gradient = g
	x.width = 4
	x.height = 64
	x.fill_from = Vector2(0, 1)
	x.fill_to = Vector2(0, 0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = x
	m.disable_fog = true
	K.plane(set_, Vector2(70, 24), m, Vector3(0, 13.5, -34)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	K.ball(set_, 1.5, K.glow(Color(1.0, 0.7, 0.35), 2.4), Vector3(0.3, 4.3, -32), Vector3.ONE, 18)
	# 버려진 꽝 복권
	for i in 7:
		var tm := StandardMaterial3D.new()
		tm.albedo_texture = load("res://art/ticket_%s.png" % ["cash", "count", "lucky", "jack"][i % 4])
		tm.albedo_color = Color(0.7, 0.65, 0.6)
		var st: int = [1, 3, 4, 7, 9, 10, 12][i]
		K.plane(set_, Vector2(0.24, 0.15), tm, Vector3([0.5, -0.6, 0.1, 0.7, -0.4, 0.3, -0.7][i], st * 0.2 + 0.207, -0.28 - st * 0.32), Vector3(-90, i * 47, 0))
	_light(Vector3(0, 2.3, 0.9), Color(0.4, 1.0, 0.6), 0.8, 3.0)
	_light(Vector3(0.2, 5.2, -6.2), Color(1.0, 0.62, 0.35), 3.2, 8.0)
	_light(Vector3(0, 7.0, -15.0), Color(1.0, 0.6, 0.4), 3.0, 12.0)


func step(dt: float) -> void:
	t += dt
	var cam: Camera3D = main.cam
	_once("latch", 0.15)
	_once("latch", 1.6)
	_once("shutter", 1.7, -4.0)
	main.room.door_leaf.rotation.y = -1.75 * _u(t, 1.8, 3.8)
	main.room.exit_light.light_energy = 0.9 + 3.0 * _u(t, 1.8, 3.6)
	if t < CUT: # 의자에서 일어나 문으로 걸어간다
		var u := _u(t, 2.4, CUT)
		var from: Vector3 = main.CAM
		var at := from.lerp(Vector3(3.3, 1.62, 4.3), u)
		at.x = lerpf(from.x, 3.3, u * u)
		at.y += sin(t * 9.0) * 0.018 * u * (1.0 - u) * 4.0
		cam.position = at
		var look := (DOOR + Vector3(0, 1.25, 0) - at).normalized()
		var want := Basis.looking_at(look, Vector3.UP).get_rotation_quaternion()
		var was := Quaternion.from_euler(Vector3(deg_to_rad(-14), deg_to_rad(-90), 0))
		cam.quaternion = was.slerp(want, _u(t, 0.0, 1.4))
		if u > 0.9: # 문 앞에서는 바깥을 똑바로 본다
			cam.quaternion = cam.quaternion.slerp(Quaternion.from_euler(Vector3(-0.05, -PI / 2, 0)), (u - 0.9) * 10)
		white = _u(t, CUT - 1.0, CUT)
	else: # 계단을 올라 골목으로
		var v := t - CUT
		var u := clampf(v / 6.4, 0.0, 1.0)
		var z := lerpf(0.9, -7.6, 1.0 - pow(1.0 - u, 1.6))
		var y := 1.62 + clampf((-0.1 - z) / 4.48, 0.0, 1.0) * 2.8
		cam.position = O + Vector3(sin(v * 3.2) * 0.03 * (1.0 - u), y + absf(sin(v * 4.6)) * 0.035 * (1.0 - u), z)
		cam.rotation = Vector3(lerpf(0.5, 0.06, _u(v, 1.0, 5.6)), 0, 0)
		white = 1.0 - _u(v, 0.0, 1.3)
		for i in 9:
			_once("knock", CUT + 0.5 + i * 0.62, -16.0)
		_once("fan4", CUT + 4.4, -3.0)
	if t >= END and not told:
		told = true
		main.ui.show_panel("win")
