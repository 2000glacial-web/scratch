extends Node3D
## 창고: 팩이 산처럼 쌓인 뒤쪽 더미, 앞의 나무 상자, 왼쪽 팔기 상자, 오른쪽 까기 자리, 자동 개봉기, 빛

const K := preload("res://scripts/kit.gd")
const S := preload("res://scripts/settings.gd")
const Packs := preload("res://scripts/packs.gd")
const Pile := preload("res://scripts/pile.gd")
const Models := preload("res://scripts/models.gd")
const SELL := Vector3(-1.84, 0.0, 0.1)
const OPEN := Vector3(1.84, 0.0, 0.1)
const AUTO := Vector3(2.72, -0.05, -1.25)
const HILL := 2900
const MOST := 620 ## 흘러내리는 팩의 최대 수

var env := Environment.new()
var lamp := SpotLight3D.new()
var rim := OmniLight3D.new()
var flash := OmniLight3D.new()
var hill := Packs.new()
var hill_core: MeshInstance3D
var _seat: Array[Dictionary] = []
var _full := -1.0 ## 지금 그려 둔 더미의 높이 (0~1)
var falls := Packs.new()
var _fall: Array[Dictionary] = [] ## 더미에서 흘러내리는 팩
var _carry := 0.0
var burst := 0.0 ## 도구를 샀을 때 쏟아질 팩
var rate := 0.0
var auto: Node3D
var auto_on := false
var auto_speed := 0.0
var bits := MultiMeshInstance3D.new() ## 기계에서 나오는 카드와 동전
var _bit: Array[Dictionary] = []
var coins: CPUParticles3D ## 대박 때 쏟아지는 동전
var kick := 0.0
var dark := 0.0 ## 엔딩에서 어두워지는 정도
var sell_box := Node3D.new()
var tray := Node3D.new()
var hot := ""
var sell_n := 0
var t := 0.0


func _ready() -> void:
	_shell()
	_bin()
	_hill()
	_spots()
	_machine()
	_lights()


func _shell() -> void:
	K.box(self, Vector3(16, 0.2, 14), K.tex("floor", 0.5, 0.0, 0.8, Color(0.55, 0.62, 0.8)), Vector3(0, -0.24, -2))
	var wall := K.tex("wall", 0.4, 0.0, 0.9, Color(0.4, 0.46, 0.66))
	K.box(self, Vector3(16, 8, 0.2), wall, Vector3(0, 3.8, -6.4))
	for x in [-5.4, 5.4]: K.box(self, Vector3(0.2, 8, 14), wall, Vector3(x, 3.8, -1))
	for x in [-3.8, 3.8]: K.box(self, Vector3(0.28, 8, 0.28), K.tex("gray", 0.8, 0.4, 0.6, Color(0.5, 0.5, 0.6)), Vector3(x, 3.8, -6.1))


func _bin() -> void:
	var w := K.tex("wood", 0.9, 0.0, 0.75)
	K.box(self, Vector3(Pile.WIDE * 2 + 0.16, 0.14, 1.46), w, Vector3(0, -0.07, 0.0))
	K.box(self, Vector3(Pile.WIDE * 2 + 0.16, 0.24, 0.05), w, Vector3(0, 0.0, Pile.NEAR + 0.045))
	for x in [-1, 1]: K.box(self, Vector3(0.05, 0.28, 1.44), w, Vector3(x * (Pile.WIDE + 0.045), 0.02, 0.0))
	var wide := Pile.WIDE
	K.wall(self, Vector3(6, 1, 6), Vector3(0, -0.5, 0))
	K.wall(self, Vector3(6, 4, 0.5), Vector3(0, 1.5, Pile.NEAR + 0.27))
	K.wall(self, Vector3(6, 4, 0.5), Vector3(0, 1.5, Pile.FAR - 0.25))
	for x in [-1, 1]: K.wall(self, Vector3(0.5, 4, 4), Vector3(x * (wide + 0.27), 1.5, 0))


## 뒤쪽 더미의 높이. full은 남은 팩의 비율
static func height(x: float, z: float, full: float) -> float:
	var s := pow(full, 0.45)
	var d := -0.66 - z
	var side := smoothstep(4.6 * lerpf(0.5, 1.0, s), 1.0, absf(x + 0.25 * sin(z * 1.3)))
	var h := 2.9 * smoothstep(-0.25, 4.2, d) * side + 0.16 * sin(x * 2.1 + z) * side * smoothstep(0.2, 1.5, d)
	return h * s - 0.13


func _hill() -> void:
	hill.setup(HILL, 4, 4)
	add_child(hill)
	falls.setup(MOST, 6, 6, false)
	add_child(falls)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for i in HILL:
		_seat.append({x = r.randf_range(-4.9, 4.9), z = -0.72 - pow(r.randf(), 0.85) * 4.6, up = r.randf() * 0.09, yaw = r.randf_range(-1.1, 1.1), a = r.randf_range(-0.3, 0.3), b = r.randf_range(-0.3, 0.3), look = Packs.any_look(), fold = r.randf(), face = r.randf() > 0.25})
	hill_core = K.mesh(self, ArrayMesh.new(), K.flat(Color(0.03, 0.09, 0.15), 0, 0.9), Vector3.ZERO)
	hill_core.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_full(1.0)


func set_full(f: float) -> void:
	f = clampf(f, 0.0, 1.0)
	if absf(f - _full) < 0.004 and not (f == 0.0 and _full != 0.0): return
	_full = f
	hill.begin()
	for s in _seat:
		var y := height(s.x, s.z, f)
		if y < -0.11: continue
		var nx := height(s.x + 0.1, s.z, f) - height(s.x - 0.1, s.z, f)
		var nz := height(s.x, s.z + 0.1, f) - height(s.x, s.z - 0.1, f)
		var up := Vector3(-nx / 0.2, 1, -nz / 0.2).normalized()
		var side := up.cross(Vector3.BACK).normalized()
		var b := Basis(side, up, side.cross(up)) * Basis.from_euler(Vector3(s.a, s.yaw, s.b)) * Pile.lying(0, s.face)
		hill.put(Transform3D(b, Vector3(s.x, y + s.up * 0.9, s.z)), s.look, s.fold)
	hill.done()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 17: for i in 33:
		var x := -5.0 + i * 0.3125
		var z := -0.72 - j * 0.3
		st.add_vertex(Vector3(x, height(x, z, f) - 0.02, z))
	for j in 16: for i in 32:
		var a := j * 33 + i
		for q in [a, a + 33, a + 1, a + 1, a + 33, a + 34]: st.add_index(q)
	st.generate_normals()
	hill_core.mesh = st.commit()
	(hill_core.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED


func _sign(p: Node3D, title: String, sub: String, c: Color, at: Vector3) -> void:
	K.box(p, Vector3(0.74, 0.34, 0.03), K.flat(Color("12385a")), at, Vector3(-22, 0, 0))
	var f := Node3D.new()
	f.position = at
	f.rotation_degrees.x = -22
	p.add_child(f)
	K.box(f, Vector3(0.7, 0.3, 0.03), K.flat(c, 0, 0.8), Vector3(0, 0, 0.005))
	K.label(f, title, 0.19, Color("fff9e6"), Vector3(0, 0.055 if sub else 0.0, 0.024))
	if sub: K.label(f, sub, 0.095, Color("fff3b0"), Vector3(0, -0.09, 0.024))


func _spots() -> void:
	# 팔기 상자
	sell_box.position = SELL
	add_child(sell_box)
	var c := K.flat(Color(0.42, 0.27, 0.14), 0, 0.95)
	K.box(sell_box, Vector3(0.82, 0.02, 0.9), c, Vector3(0, -0.12, 0))
	for z in [-0.45, 0.45]: K.box(sell_box, Vector3(0.84, 0.4, 0.02), c, Vector3(0, 0.07, z))
	for x in [-0.42, 0.42]:
		K.box(sell_box, Vector3(0.02, 0.4, 0.9), c, Vector3(x, 0.07, 0))
		K.box(sell_box, Vector3(0.22, 0.015, 0.88), c, Vector3(x * 1.24, 0.24, 0), Vector3(0, 0, -28 * signf(x)))
	_sign(sell_box, "팔기", "안 까고 %s" % S.won(S.whole("안 까고 팔기")), Color("b8321f"), Vector3(0, 0.44, -0.5))
	K.spot(self, "sell", Vector3(1.1, 0.8, 1.2), SELL + Vector3(0, 0.15, -0.05))
	var in_box := Packs.new()
	in_box.setup(14, 6, 6, false)
	sell_box.add_child(in_box)
	in_box.begin()
	for i in 14: in_box.put(Transform3D(Pile.lying(randf_range(-1, 1), randf() > 0.3), Vector3(randf_range(-0.22, 0.22), -0.06 + i * 0.008, randf_range(-0.2, 0.2))), 0, randf())
	in_box.done()
	# 까기 자리
	tray.position = OPEN
	add_child(tray)
	K.box(tray, Vector3(0.94, 0.1, 1.0), K.tex("wood", 1.1, 0, 0.6, Color(0.8, 0.7, 0.6)), Vector3(0, -0.08, 0))
	K.box(tray, Vector3(0.84, 0.012, 0.9), K.flat(Color("1c6a52"), 0, 0.95), Vector3(0, -0.026, 0))
	for z in [-0.4, 0.4]: K.box(tray, Vector3(0.74, 0.003, 0.012), K.flat(Color("ffe08a")), Vector3(0, -0.018, z))
	for x in [-0.37, 0.37]: K.box(tray, Vector3(0.012, 0.003, 0.8), K.flat(Color("ffe08a")), Vector3(x, -0.018, 0))
	_sign(tray, "까기", "카드 5장", Color("177a5c"), Vector3(0, 0.44, -0.5))
	for s in [sell_box, tray]: for x in [-0.3, 0.3]: K.box(s, Vector3(0.03, 0.5, 0.03), K.flat(Color("12385a")), Vector3(x, 0.15, -0.53))
	K.spot(self, "open", Vector3(1.1, 0.8, 1.2), OPEN + Vector3(0, 0.15, -0.05))


func _machine() -> void:
	auto = Models.make(3)
	auto.position = AUTO
	auto.rotation_degrees.y = -26
	auto.scale = Vector3.ONE * 0.95
	auto.visible = false
	add_child(auto)
	var q := QuadMesh.new()
	q.size = Vector2(0.11, 0.155)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.5
	q.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = 240
	mm.visible_instance_count = 0
	bits.multimesh = mm
	bits.custom_aabb = hill.custom_aabb
	bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bits)


func _lights() -> void:
	lamp.position = Vector3(-0.5, 3.9, 1.3)
	add_child(lamp)
	lamp.look_at(Vector3(0.05, 0, -0.45))
	lamp.spot_range = 9.0
	lamp.spot_angle = 50
	lamp.spot_angle_attenuation = 0.8
	lamp.light_color = Color(1.0, 0.9, 0.74)
	lamp.light_specular = 0.12
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.02
	lamp.shadow_normal_bias = 0.6
	lamp.shadow_blur = 1.3
	rim.position = Vector3(2.6, 3.3, -3.6)
	rim.omni_range = 6.5
	rim.light_specular = 0.3
	rim.light_color = Color(0.45, 0.66, 1.0)
	add_child(rim)
	flash.position = Vector3(0, 1.9, 0.6)
	flash.omni_range = 7.0
	flash.light_specular = 0.2
	flash.light_color = Color(1.0, 0.8, 0.4)
	flash.light_energy = 0.0
	add_child(flash)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.012, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.76, 1.0)
	env.ssao_enabled = true
	env.ssao_radius = 0.16
	env.ssao_intensity = 2.6
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.1
	env.glow_intensity = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.tonemap_exposure = 1.25
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.08, 0.16)
	env.fog_density = 0.028
	var w := WorldEnvironment.new()
	w.environment = env
	add_child(w)


func spill(fast := false) -> void:
	if _fall.size() >= MOST or _full <= 0.0: return
	var x := randf_range(-1.9, 1.9)
	_fall.append({t = 0.0, long = randf_range(1.1, 1.9) * (0.8 if fast else 1.0), x = x, x2 = clampf(x + randf_range(-0.7, 0.7), -1.5, 1.5), z = randf_range(-4.4, -2.6), to = null, look = Packs.any_look(), fold = randf(), s = Vector3(randf_range(-7, 7), randf_range(-3, 3), randf_range(-5, 5))})


## 팩 하나가 더미에서 기계로 날아간다
func feed(look: int) -> void:
	_fall.append({t = 0.0, long = 0.55, x = randf_range(0.2, 2.6), x2 = 0.0, z = randf_range(-3.0, -1.9), to = AUTO + Vector3(0, 1.1, 0), look = look, fold = randf(), s = Vector3(randf_range(-6, 6), randf_range(-3, 3), randf_range(-4, 4))})


## 기계가 깐 팩의 카드와 동전이 앞으로 튀어나온다
func spit(colors: Array) -> void:
	for c in colors:
		if _bit.size() >= 236: break
		_bit.append({p = auto.to_global(Vector3(randf_range(-0.2, 0.2), 0.32, 0.36)), v = auto.global_basis * Vector3(randf_range(-0.7, 0.7), randf_range(0.8, 1.9), randf_range(0.7, 1.7)), r = Vector3(randf() * 6, randf() * 6, 0), s = Vector3(randf_range(-9, 9), randf_range(-9, 9), 0), c = c, t = 0.0, z = 0.34 if c == COIN else 1.0})


const COIN := Color(1.0, 0.72, 0.16)


func clear() -> void:
	_fall.clear()
	_bit.clear()
	burst = 0.0
	dark = 0.0


func _process(dt: float) -> void:
	t += dt
	lamp.light_energy = 11.0 * (1.0 - dark * 0.86)
	rim.light_energy = 2.2 * (1.0 - dark * 0.6)
	env.ambient_light_energy = 0.42 * (1.0 - dark * 0.7)
	flash.light_energy = move_toward(flash.light_energy, 0.0, dt * (2.0 + flash.light_energy * 1.6))
	kick = maxf(0.0, kick - dt * 1.1)
	for s in [sell_box, tray]: s.scale = s.scale.lerp(Vector3.ONE * (1.08 if hot == ("sell" if s == sell_box else "open") else 1.0), 1.0 - exp(-dt * 14.0))
	# 흘러내리는 팩
	if _full > 0.0:
		_carry += dt * rate
		while _carry >= 1.0:
			_carry -= 1.0
			spill()
	if burst > 0.0:
		var n := ceili(minf(burst, maxf(1.0, dt * 260.0)))
		burst -= n
		for i in n: spill(true)
	falls.begin()
	for f in _fall:
		f.t += dt / f.long
		var at: Vector3
		if f.to != null:
			at = Vector3(f.x, height(f.x, f.z, _full) + 0.1, f.z).lerp(f.to, f.t) + Vector3.UP * sin(f.t * PI) * 0.7
		else:
			var q: float = f.t * f.t * 0.6 + f.t * 0.4
			var x := lerpf(f.x, f.x2, q)
			var z := lerpf(f.z, -0.72, q)
			at = Vector3(x, height(x, z, _full) + 0.13 + 0.09 * absf(sin(f.t * 11.0 + f.fold * 9)) * (1.0 - f.t), z)
		falls.put(Transform3D(Basis.from_euler(f.s * f.t) * Pile.lying(0, true) * (1.0 if f.t < 0.9 or f.to == null else 0.6), at), f.look, f.fold)
	falls.done()
	_fall = _fall.filter(func(f): return f.t < 1.0)
	# 기계
	auto_speed = move_toward(auto_speed, 1.0 if auto_on else 0.0, dt * 0.9)
	auto.get_node("Drum").rotation.z -= dt * 9.0 * auto_speed
	auto.position.y = 0.012 * sin(t * 40.0) * auto_speed
	auto.get_node("Lamp").material_override.emission_energy_multiplier = 1.5 if auto_on else 0.0
	var k := 0
	for b in _bit:
		b.t += dt
		b.v.y -= dt * 4.5
		b.p += b.v * dt
		b.r += b.s * dt
		bits.multimesh.set_instance_transform(k, Transform3D(Basis.from_euler(b.r).scaled(Vector3.ONE * b.z), b.p))
		bits.multimesh.set_instance_color(k, b.c)
		k += 1
	bits.multimesh.visible_instance_count = k
	_bit = _bit.filter(func(b): return b.p.y > -0.2)
