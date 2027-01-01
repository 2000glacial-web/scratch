extends Node3D
## 당첨 효과 네 단계. 1 전구 / 2 불꽃과 빛살 / 3 무지개 전구와 방 조명 / 4 방 전체 조명 쇼와 색종이
## 눈이 아프지 않게 밝기는 1초에 두 번 넘게 깜박이지 않고, 잇달아 터지면 한 단계 낮춘다

const K := preload("res://scripts/kit.gd")
const LONG: Array[float] = [0.0, 1.2, 2.2, 3.6, 6.0]
const REST := 4.0
const GOLD := Color(1.0, 0.74, 0.28)
var room: Node3D
var cam: Camera3D
var soft := false
var lv := 0
var age := 99.0
var last := [0, -99.0]
var bulbs: Array[MultiMesh] = []
var fan: MeshInstance3D
var sparks: CPUParticles3D
var paper: CPUParticles3D
var spots: Array[SpotLight3D] = []
var t := 0.0
var chase := 0.0
var tint := GOLD ## 지금 효과의 색 (등급 색)
var fever := false


func _ready() -> void:
	var at: Array[Vector3] = [] # 진열대 둘레
	for i in 12: at.append(Vector3(-1.53, 0.52 + i * 0.13, -1.49))
	for i in 31: at.append(Vector3(-1.53 + i * 0.106, 2.095, -1.18))
	for i in 12: at.append(Vector3(1.65, 0.68 + (11 - i) * 0.115, -1.49))
	_bulbs(at)
	at = []
	for i in 18: at.append(Vector3(-2.63, 0.4 + i * 0.12, 1.45 + 0.05))
	for i in 18: at.append(Vector3(-2.63, 2.5, 3.3 - i * 0.1))
	_bulbs(at)
	var s := ShaderMaterial.new()
	s.shader = preload("res://shaders/party.gdshader")
	s.set_shader_parameter("hole", 0.1)
	fan = K.plane(self, Vector2(2.6, 2.6), s, Vector3.ZERO)
	fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fan.visible = false
	sparks = _burst(0.022)
	paper = _burst(0.03)
	paper.emission_box_extents = Vector3(2.4, 0.02, 1.0)
	paper.position = Vector3(0, 2.6, -0.5)
	paper.amount = 170
	paper.lifetime = 4.5
	paper.explosiveness = 0.25
	paper.direction = Vector3.DOWN
	paper.spread = 40.0
	paper.gravity = Vector3(0, -0.55, 0)
	paper.initial_velocity_min = 0.1
	paper.initial_velocity_max = 0.5
	paper.color_initial_ramp = _ramp([Color(0.9, 0.05, 0.03), Color(0.95, 0.5, 0.03), Color(0.05, 0.6, 0.12), Color(0.05, 0.25, 0.9), Color(0.85, 0.08, 0.5)])
	paper.scale_amount_curve = null
	for x in [-1, 1]:
		var l := SpotLight3D.new()
		l.position = Vector3(x * 1.7, 2.6, -0.3)
		l.spot_range = 5.0
		l.spot_angle = 16.0
		l.light_volumetric_fog_energy = 5.0
		l.visible = false
		add_child(l)
		spots.append(l)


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


func _bulbs(at: Array[Vector3]) -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.02
	ball.height = 0.04
	ball.radial_segments = 8
	ball.rings = 4
	ball.material = _paint()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = ball
	mm.instance_count = at.size()
	for i in at.size(): mm.set_instance_transform(i, Transform3D(Basis(), at[i]))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	bulbs.append(mm)


func _burst(size: float) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(size, size, 0.005)
	b.material = _paint()
	c.mesh = b
	c.emitting = false
	c.one_shot = true
	c.explosiveness = 0.85
	c.lifetime = 1.3
	c.amount = 24
	c.local_coords = false
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(0.1, 0.14, 0.01)
	c.direction = Vector3(0, 1, 0.3)
	c.spread = 75.0
	c.gravity = Vector3(0, -2.2, 0)
	c.initial_velocity_min = 0.5
	c.initial_velocity_max = 1.6
	c.particle_flag_rotate_y = true
	c.angular_velocity_min = -400.0
	c.angular_velocity_max = 400.0
	var cv := Curve.new()
	cv.add_point(Vector2(0, 1))
	cv.add_point(Vector2(0.6, 0.9))
	cv.add_point(Vector2(1, 0))
	c.scale_amount_curve = cv
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(c)
	return c


## k단계 효과. at은 터지는 자리 (세계 좌표)
func win(k: int, at: Vector3, color := GOLD) -> int:
	tint = color
	if soft: k = mini(k, 1)
	if k >= 2 and t - last[1] < REST and k <= last[0]: k -= 1
	elif k >= 1: last = [k, t]
	if k < 1 or (k < lv and age < LONG[lv] * 0.6): return 0
	lv = k
	age = 0.0
	fan.global_transform = Transform3D(cam.global_basis, at - cam.global_basis.z * 0.16)
	if k >= 2:
		sparks.global_position = at
		sparks.amount = [0, 0, 26, 60, 110][k]
		sparks.color_initial_ramp = _ramp([tint, tint.lightened(0.5), Color.WHITE] if k == 2 else [tint, tint, tint.lightened(0.5), Color.WHITE, GOLD] if k == 3 else [GOLD, Color(1, 0.08, 0.05), Color(0.08, 0.8, 0.2), Color(0.08, 0.35, 1), Color(1, 0.9, 0.5)])
		sparks.restart()
	if k >= 3: room.kick = maxf(room.kick, [0.0, 0.0, 0.0, 0.3, 0.7][k])
	if k == 4: paper.restart()
	return k


func stop() -> void:
	age = maxf(age, LONG[lv] - 0.35)


func calm() -> void:
	age = 99.0
	last = [0, -99.0]
	paper.emitting = false


func _process(dt: float) -> void:
	t += dt
	age += dt
	var long := LONG[lv]
	if age >= long: lv = 0
	var amp := clampf(age / 0.12, 0, 1) * clampf((long - age) / 0.9, 0, 1) if lv else 0.0
	var hue := fposmod(t * 0.35, 1.0)
	var pulse := 0.5 + 0.5 * sin(t * 10.0)
	chase += dt * (1.2 + lv * 4.0 + (5.0 if fever else 0.0))
	for mm in bulbs:
		for i in mm.instance_count:
			var tail := clampf(1.0 - fposmod(chase - i, 5.0) / 2.5, 0, 1)
			var e := (0.7 if fever else 0.3) + 0.25 * tail + amp * (0.6 + 0.3 * lv) * lerpf(tail, 1.0, 0.2 + 0.3 * pulse)
			var c := Color.from_hsv(fposmod(hue * 1.5 + i * 2.0 / mm.instance_count, 1), 0.95, 1) if lv == 4 or fever else tint if lv else Color(1.0, 0.66, 0.34)
			mm.set_instance_color(i, Color(c.r * e, c.g * e, c.b * e))
	fan.visible = lv >= 2
	if fan.visible:
		var s: ShaderMaterial = fan.material_override
		s.set_shader_parameter("power", amp * [0, 0, 0.3, 0.42, 0.55][lv])
		s.set_shader_parameter("spin", t * 1.6)
		s.set_shader_parameter("tint", tint)
		s.set_shader_parameter("rainbow", 1.0 if lv == 4 else 0.0)
		s.set_shader_parameter("hue", hue)
	for i in 2:
		var l := spots[i]
		l.visible = lv >= 3 and amp > 0.01
		if l.visible:
			var q := -1.0 if i == 0 else 1.0
			l.rotation = Vector3(-1.0 + 0.35 * sin(t * 1.7 + i), q * 0.6 * sin(t * 1.3), 0)
			l.light_color = Color.from_hsv(fposmod(hue + i * 0.5, 1), 0.8, 1) if lv == 4 else tint
			l.light_energy = amp * (10.0 if lv == 4 else 5.0)
