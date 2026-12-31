extends Node3D
## 방: 벽, 바닥, 테이블, 탈출문, 그리고 빛. 기계는 machines.gd에 있다.

const K := preload("res://scripts/kit.gd")
const BACK := -3.5 ## 뒷벽 앞쪽 (기계가 서는 줄)
const HALF := 3.75 ## 방 절반 너비
const Machines := preload("res://scripts/machines.gd")
const D := preload("res://scripts/data.gd")
const TOP := 2.75 ## 천장 높이

var env := Environment.new()
var lamp := Node3D.new() ## 천장에 매달린 전등
var lamp_light := SpotLight3D.new()
var lamp_glow := OmniLight3D.new()
var bulb: MeshInstance3D
var dim := 0.0 ## 큰 당첨 때 전등이 잠깐 어두워진다
var fills: Array[Light3D] = []
var door_bar: MeshInstance3D
var door_text: Label3D
var door_leaf: Node3D
var locks: Array[Node3D] = [] ## 자물쇠 5개. 풀면 떨어진다
var exit_light := OmniLight3D.new()
var swing := 0.0
var kick := 0.0
var t := 0.0
var on := {} ## 빛 명령어 켜고 끄기


func _ready() -> void:
	_shell()
	_table()
	_door()
	_lights()


func _shell() -> void:
	var wall := K.tex("wall", 1.0 / TOP, 0.0, 0.92)
	K.box(self, Vector3(HALF * 2 + 1, 0.2, 14), K.tex("floor", 0.42, 0.0, 0.55), Vector3(0, -0.1, 1.9))
	# 벽은 무늬 위아래가 맞아야 해서 따로 펴 바른다
	for w in [[Vector2(HALF * 2, TOP), Vector3(0, TOP / 2, BACK - 0.75), 0.0], [Vector2(4.0, TOP), Vector3(-HALF, TOP / 2, -2.6), 90.0], [Vector2(5.0, TOP), Vector3(-HALF, TOP / 2, 5.5), 90.0], [Vector2(12.6, TOP), Vector3(HALF, TOP / 2, 1.7), -90.0], [Vector2(HALF * 2, TOP), Vector3(0, TOP / 2, 8), 180.0]]:
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://art/wall.png")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.roughness = 0.9
		m.uv1_scale = Vector3(w[0].x / TOP, 1, 1)
		K.plane(self, w[0], m, w[1], Vector3(0, w[2], 0))
	K.box(self, Vector3(HALF * 2, 0.1, 14), K.tex("rust", 0.5, 0.0, 0.95, Color(0.5, 0.5, 0.5)), Vector3(0, TOP + 0.05, 1.9))
	# 왼쪽 벽은 돈 창고로 트여 있다
	K.box(self, Vector3(0.12, 0.35, 3.8), K.tex("amber", 1.0, 0.3, 0.8), Vector3(-HALF, TOP - 0.17, 1.2))
	for z in [-0.62, 3.02]:
		K.box(self, Vector3(0.14, TOP, 0.14), K.tex("amber", 1.0, 0.3, 0.8), Vector3(-HALF, TOP / 2, z))
	var pipe := K.tex("rust", 1.5, 0.6, 0.7)
	for y in [2.62, 2.5]:
		K.cyl(self, 0.05 if y > 2.6 else 0.035, HALF * 2, pipe, Vector3(0, y, BACK - 0.55), Vector3(0, 0, 90))
	for x in [-3.62, 3.62]:
		K.cyl(self, 0.06, TOP, pipe, Vector3(x, TOP / 2, BACK - 0.6))
		for y in [0.4, 1.4, 2.3]:
			K.cyl(self, 0.085, 0.07, pipe, Vector3(x, y, BACK - 0.6))
	for x in [-1.9, 1.9]: # 천장 들보
		K.box(self, Vector3(0.16, 0.14, 6), K.tex("rust", 0.8, 0.4, 0.8), Vector3(x, TOP - 0.07, -1))
	# 돈이 부딪히는 벽: 바닥, 테이블 뒤, 기계 앞, 양옆, 뚜껑
	K.wall(self, Vector3(9, 1, 5), Vector3(0, -0.5, -2.2))
	K.wall(self, Vector3(6.05, 3, 1.0), Vector3(-1.475, 1.5, -0.8))
	# 판매기 앞 바닥: 테이블에 가리지 않는 곳까지만 막고, 뒤쪽으로 쓸어 낼 길을 열어 둔다
	K.wall(self, Vector3(2.4, 3, 1), Vector3(2.75, 1.5, 0.12))
	K.wall(self, Vector3(1.4, 3, 0.6), Vector3(3.2, 1.5, -0.85))
	var box := Node3D.new()
	box.position = Vector3(2.42, 0, -1.36)
	box.rotation_degrees.y = -38
	add_child(box)
	K.wall(box, Vector3(0.83, 3, 0.56), Vector3(0, 1.5, 0))
	K.wall(self, Vector3(9, 3, 1), Vector3(0, 1.5, BACK - 0.12))
	for x in [-1, 1]: # 비스듬히 선 양 끝 기계의 앞면
		var c := Node3D.new()
		c.position = Vector3(x * 2.55, 1.5, -3.245)
		c.rotation_degrees.y = x * -22
		add_child(c)
		K.wall(c, Vector3(1.8, 3, 0.8), Vector3.ZERO)
	K.wall(self, Vector3(1, 3, 5), Vector3(-HALF - 0.35, 1.5, -2.2))
	K.wall(self, Vector3(1, 3, 5), Vector3(HALF + 0.35, 1.5, -2.2))


func _table() -> void:
	var wood := K.tex("wood", 1.0, 0.0, 0.62)
	var top := StandardMaterial3D.new()
	top.albedo_texture = load("res://art/wood.png")
	top.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	top.roughness = 0.6
	top.uv1_scale = Vector3(1, 0.81, 1)
	top.roughness_texture = load("res://art/rough.png")
	var p := K.plane(self, Vector2(1.9, 0.81), top, Vector3(0, 0.7505, 0.145), Vector3(-90, 0, 0))
	p.name = "TableTop"
	K.box(self, Vector3(1.9, 0.06, 0.81), wood, Vector3(0, 0.72, 0.145))
	K.box(self, Vector3(1.92, 0.05, 0.025), K.tex("rust", 2.0, 0.7, 0.6), Vector3(0, 0.725, -0.27))
	for x in [-0.88, 0.88]:
		K.box(self, Vector3(0.07, 0.7, 0.07), wood, Vector3(x, 0.35, -0.2))
	K.spot(self, "table", Vector3(1.9, 0.02, 0.81), Vector3(0, 0.74, 0.145))


func _door() -> void:
	var d := Node3D.new()
	d.position = Vector3(HALF - 0.04, 0, 4.3) # 오른쪽 벽, 상점 옆
	d.rotation_degrees.y = -90
	add_child(d)
	var steel := K.tex("gray", 0.9, 0.5, 0.75, Color(1.3, 1.35, 1.3))
	var frame := K.tex("rust", 1.0, 0.5, 0.8)
	K.box(d, Vector3(0.14, 2.2, 0.16), frame, Vector3(-0.62, 1.1, 0.04))
	K.box(d, Vector3(0.14, 2.2, 0.16), frame, Vector3(0.62, 1.1, 0.04))
	K.box(d, Vector3(1.38, 0.14, 0.16), frame, Vector3(0, 2.15, 0.04))
	K.plane(d, Vector2(1.1, 2.08), K.glow(Color(1.0, 0.95, 0.8), 3.0), Vector3(0, 1.04, 0.012)) # 문 뒤의 바깥 빛
	door_leaf = Node3D.new()
	door_leaf.position = Vector3(-0.55, 0, 0.07)
	d.add_child(door_leaf)
	K.box(door_leaf, Vector3(1.1, 2.08, 0.07), steel, Vector3(0.55, 1.04, 0))
	for y in [0.35, 1.0, 1.72]:
		K.box(door_leaf, Vector3(1.1, 0.09, 0.03), frame, Vector3(0.55, y, 0.045))
		for x in [0.06, 0.3, 0.55, 0.8, 1.04]:
			K.cyl(door_leaf, 0.016, 0.02, steel, Vector3(x, y, 0.065), Vector3(90, 0, 0), -1, 6)
	# 남은 돈을 보여 주는 막대
	K.box(door_leaf, Vector3(0.8, 0.26, 0.05), K.flat(Color(0.04, 0.05, 0.05)), Vector3(0.55, 0.88, 0.06))
	door_bar = K.box(door_leaf, Vector3(0.74, 0.05, 0.02), K.glow(Color(0.25, 1.0, 0.5), 2.0), Vector3(0.55, 0.8, 0.09))
	door_text = K.label(door_leaf, "", 0.13, Color(0.4, 1.0, 0.6), Vector3(0.55, 0.925, 0.092), Vector3.ZERO, 1.3)
	# 자물쇠 5개: 문을 가로지르는 쇠막대마다 하나씩 달려 있다
	for i in D.LOCKS.size():
		var n := Node3D.new()
		n.position = Vector3(0, bar_y(i), 0.16)
		d.add_child(n)
		K.box(n, Vector3(1.3, 0.05, 0.025), steel, Vector3.ZERO)
		for x in [-0.56, 0.56]:
			K.box(n, Vector3(0.07, 0.09, 0.04), frame, Vector3(x, 0, 0.003))
		Machines.padlock(n, i + 1, 0.24, Vector3(0, -0.03, 0.035))
		locks.append(n)
	K.box(d, Vector3(0.62, 0.2, 0.08), K.flat(Color(0.03, 0.08, 0.05)), Vector3(0, 2.36, 0.12))
	K.label(d, "비상구", 0.15, Color(0.3, 1.0, 0.55), Vector3(0, 2.355, 0.165), Vector3.ZERO, 2.2)
	K.spot(d, "door", Vector3(1.3, 2.4, 0.2), Vector3(0, 1.2, 0.1))


func _lights() -> void:
	# 빛 1. 주인공 빛: 테이블 위 전등. 빛 4. 부드러운 그림자
	lamp.position = Vector3(0, TOP, -0.05)
	add_child(lamp)
	K.cyl(lamp, 0.012, 0.42, K.flat(Color(0.05, 0.05, 0.05)), Vector3(0, -0.21, 0), Vector3.ZERO, -1, 5)
	K.cyl(lamp, 0.27, 0.17, K.tex("green", 2.0, 0.4, 0.6), Vector3(0, -0.44, 0), Vector3.ZERO, 0.06, 14)
	bulb = K.ball(lamp, 0.06, K.glow(Color(1.0, 0.82, 0.5), 9.0), Vector3(0, -0.52, 0))
	lamp_light.position = Vector3(0, -0.5, 0)
	lamp_light.rotation_degrees = Vector3(-90, 0, 0)
	lamp_light.spot_range = 5.0
	lamp_light.spot_angle = 58
	lamp_light.spot_angle_attenuation = 0.7
	lamp_light.spot_attenuation = 1.0
	lamp_light.shadow_enabled = true
	lamp_light.shadow_bias = 0.03
	lamp_light.shadow_normal_bias = 1.0
	lamp_light.light_volumetric_fog_energy = 1.5
	lamp.add_child(lamp_light)
	lamp_glow.position = Vector3(0, -0.85, 0)
	lamp_glow.omni_range = 3.2
	lamp.add_child(lamp_glow)

	# 빛 1. 다른 빛은 모두 화면 안의 물건에서 나온다: 비상구 등, 벽의 갓등
	exit_light.position = Vector3(HALF - 0.6, 2.0, 4.3)
	exit_light.light_color = Color(0.3, 1.0, 0.55)
	exit_light.light_energy = 0.9
	exit_light.omni_range = 2.6
	add_child(exit_light)
	for x in [-1.95, 1.95]: # 복도 천장등 두 개 (그림자 있음)
		K.box(self, Vector3(0.5, 0.05, 0.14), K.tex("gray", 2, 0.5), Vector3(x, TOP - 0.17, -2.3))
		K.box(self, Vector3(0.44, 0.025, 0.09), K.glow(Color(0.75, 0.95, 0.85), 3.0), Vector3(x, TOP - 0.2, -2.3))
		var l := SpotLight3D.new()
		l.position = Vector3(x, TOP - 0.24, -2.25)
		l.rotation_degrees = Vector3(-90, 0, 0)
		l.light_color = Color(1.0, 0.96, 0.78)
		l.light_energy = 2.4
		l.spot_range = 3.6
		l.spot_angle = 62
		l.shadow_enabled = true
		l.shadow_blur = 1.6
		l.light_volumetric_fog_energy = 0.8
		add_child(l)

	# 빛 7. 튕긴 빛 흉내: 그림자 없는 약한 조명
	for f in [[Vector3(0, 1.0, 0.3), Color(1.0, 0.6, 0.3), 0.55, 2.2], [Vector3(-2.0, 0.5, -2.3), Color(0.5, 0.75, 0.6), 0.5, 2.4], [Vector3(2.0, 0.5, -2.3), Color(0.5, 0.75, 0.6), 0.5, 2.4]]:
		var o := OmniLight3D.new()
		o.position = f[0]
		o.light_color = f[1]
		o.light_energy = f[2]
		o.omni_range = f[3]
		o.light_specular = 0.0
		o.light_volumetric_fog_energy = 0.0
		add_child(o)
		fills.append(o)

	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.012, 0.014)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ssao_radius = 0.45
	env.ssao_intensity = 2.6
	env.ssao_power = 1.6
	env.volumetric_fog_length = 7.0
	env.volumetric_fog_detail_spread = 1.4
	env.volumetric_fog_albedo = Color(0.85, 0.9, 0.85)
	env.volumetric_fog_ambient_inject = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.15
	env.glow_intensity = 0.55
	env.glow_bloom = 0.0
	env.tonemap_white = 6.0
	var w := WorldEnvironment.new()
	w.environment = env
	add_child(w)
	for i in range(1, 9):
		apply("L%d" % i, true)
	apply("G6", true)


## 명령어 하나를 켜거나 끈다. 게임 안 '명령어' 창에서 부른다
func apply(id: String, yes: bool) -> void:
	on[id] = yes
	var lit: bool = on.get("L1", true)
	var contrast: bool = on.get("L2", true)
	var warm: bool = on.get("L3", true)
	var soft: bool = on.get("L4", true)
	lamp_light.visible = lit
	bulb.visible = lit
	lamp_glow.visible = lit
	lamp_light.light_energy = 3.2 if contrast else 2.2
	lamp_glow.light_energy = 0.22 if contrast else 0.8
	lamp_light.light_color = Color(1.0, 0.8, 0.52) if warm else Color.WHITE
	lamp_glow.light_color = lamp_light.light_color
	lamp_light.light_size = 0.09 if soft else 0.0
	lamp_light.shadow_blur = 1.5 if soft else 0.0
	env.ambient_light_color = Color(0.42, 0.68, 0.66) if warm else Color(0.7, 0.7, 0.7)
	env.ambient_light_energy = 0.22 if contrast else 1.1
	env.volumetric_fog_enabled = on.get("L5", true)
	env.volumetric_fog_density = 0.03
	env.glow_enabled = on.get("L6", true)
	for f in fills:
		f.visible = on.get("L7", true)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES if on.get("L8", true) else Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.15 if on.get("L8", true) else 0.8
	env.ssao_enabled = on.get("G6", true)


func bump(k: float) -> void:
	kick = maxf(kick, k)


func _process(dt: float) -> void:
	t += dt
	kick = maxf(0.0, kick - dt * 0.6)
	swing = sin(t * 1.1) * 0.012 + sin(t * 5.0) * 0.14 * kick
	lamp.rotation = Vector3(swing * 0.5, 0, swing)
	# 전등이 가끔 아주 살짝 깜박인다
	var f := 1.0 if fmod(t, 23.0) > 0.25 else 0.55 + 0.45 * absf(sin(t * 40.0))
	lamp_light.light_energy = (3.2 if on.get("L2", true) else 2.2) * f * (1.0 + kick * 0.5) * (1.0 - dim)


func bar_y(i: int) -> float:
	return 2.0 - i * 0.205


## 앞에서 n개를 풀었다. now면 떨어지는 움직임 없이
func set_locks(n: int, now := false) -> void:
	for i in locks.size():
		var k := locks[i]
		if i >= n:
			k.visible = true
			k.position = Vector3(0, bar_y(i), 0.16)
			k.rotation = Vector3.ZERO
		elif now:
			k.visible = false
		elif k.visible:
			var w := create_tween()
			w.tween_property(k, "rotation:z", -0.5, 0.18).set_trans(Tween.TRANS_BACK)
			w.tween_property(k, "position:y", 0.05, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			w.parallel().tween_property(k, "position:z", 0.34, 0.42)
			w.parallel().tween_property(k, "rotation:x", -1.45, 0.42)
			w.tween_interval(2.5)
			w.tween_callback(func(): k.visible = false)


func set_goal(ratio: float, text: String) -> void:
	ratio = clampf(ratio, 0.002, 1.0)
	door_bar.scale.x = ratio
	door_bar.position.x = 0.55 - 0.37 * (1.0 - ratio)
	door_text.text = text
