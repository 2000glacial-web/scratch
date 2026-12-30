extends Node3D
## 왼쪽 뽑기 앞 바닥의 땅굴: 흔들리는 타일, 장판, 구멍, 흙더미, 파는 도구

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const Deco := preload("res://scripts/deco.gd")
const AT := Vector3(-1.92, 0, 1.28)

var game: RefCounted
var loose := Node3D.new() ## 아직 안 들춰 본 타일
var rat: Node3D
var mat_flat := Node3D.new() ## 덮은 장판
var pit := Node3D.new() ## 열린 구멍과 그 둘레
var hole: ShaderMaterial
var dirt := Node3D.new()
var tools := {}
var moon := OmniLight3D.new()
var spot: StaticBody3D
var roll_spot: StaticBody3D
var digging := 0.0 ## 방금 팠으면 0보다 크다
var t := 0.0


func _ready() -> void:
	position = AT
	add_child(loose)
	K.box(loose, Vector3(0.46, 0.03, 0.46), K.tex("floor", 1.2, 0.0, 0.7, Color(1.15, 1.1, 1.0)), Vector3(0, 0.03, 0), Vector3(3, 9, -4))
	K.box(loose, Vector3(0.52, 0.012, 0.52), K.flat(Color(0.03, 0.02, 0.02)), Vector3(0, 0.004, 0))
	rat = Deco.dress(preload("res://art/models/rat.glb").instantiate())
	rat.scale = Vector3.ONE * 1.5
	rat.position = Vector3(-0.02, 0.0, -0.4)
	rat.rotation_degrees.y = 180
	loose.add_child(rat)

	# 노란 비닐 장판. 방의 물건이라 덮여 있으면 수상하지 않다
	add_child(mat_flat)
	var vinyl := K.flat(Color(0.62, 0.44, 0.2), 0.0, 0.45)
	var line := K.flat(Color(0.42, 0.27, 0.11), 0.0, 0.5)
	K.box(mat_flat, Vector3(0.66, 0.014, 0.8), vinyl, Vector3(0, 0.012, 0), Vector3(0, 4, 0))
	for i in 5:
		K.box(mat_flat, Vector3(0.62, 0.003, 0.012), line, Vector3(0, 0.02, (i - 2) * 0.15), Vector3(0, 4, 0))
	for i in 4:
		K.box(mat_flat, Vector3(0.012, 0.003, 0.76), line, Vector3((i - 1.5) * 0.16, 0.02, 0), Vector3(0, 4, 0))
	K.bake(mat_flat)

	add_child(pit)
	var p := PlaneMesh.new()
	p.size = Vector2(0.56, 0.56)
	hole = ShaderMaterial.new()
	hole.shader = preload("res://shaders/hole.gdshader")
	K.mesh(pit, p, hole, Vector3(0, 0.008, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var roll := Node3D.new() # 말아 둔 장판
	pit.add_child(roll)
	roll.position = Vector3(0.02, 0.055, -0.52)
	K.cyl(roll, 0.055, 0.6, vinyl, Vector3.ZERO, Vector3(0, 0, 90), -1, 12)
	K.cyl(roll, 0.03, 0.604, line, Vector3.ZERO, Vector3(0, 0, 90), -1, 10)
	K.bake(roll)
	pit.add_child(dirt)
	seed(5)
	var soil := [K.flat(Color(0.3, 0.19, 0.1), 0.0, 1.0), K.flat(Color(0.22, 0.13, 0.07), 0.0, 1.0), K.flat(Color(0.36, 0.25, 0.15), 0.0, 1.0)]
	for i in 26:
		var a := i * 2.4
		var r := 0.13 * sqrt(i / 26.0)
		K.ball(dirt, randf_range(0.035, 0.06), soil[i % 3], Vector3(cos(a) * r, 0.02 + 0.07 * (1.0 - r / 0.13), sin(a) * r), Vector3(1, 0.7, 1), 6)
	randomize()
	K.bake(dirt)
	dirt.position = Vector3(0.0, 0, 0.46)
	moon.light_color = Color(0.5, 0.75, 1.0)
	moon.omni_range = 1.6
	moon.position = Vector3(0, 0.25, 0)
	pit.add_child(moon)
	for k in D.TOOL:
		var n := Node3D.new()
		add_child(n)
		make(n, k)
		n.scale = Vector3.ONE * 1.5
		tools[k] = n
	spot = K.spot(self, "tile", Vector3(0.62, 0.05, 0.66), Vector3(0, 0.02, 0))
	roll_spot = K.spot(self, "mat", Vector3(0.62, 0.14, 0.16), roll.position)


## 도구 모형: 머리가 아래로 간 채 서 있다
static func make(n: Node3D, k: String) -> void:
	var wood := K.tex("wood", 5.0, 0.0, 0.8)
	var iron := K.tex("rust", 6.0, 0.6, 0.5)
	var steel := K.flat(Color(0.72, 0.74, 0.76), 0.85, 0.28)
	match k:
		"spoon":
			K.box(n, Vector3(0.014, 0.16, 0.007), steel, Vector3(0, 0.15, 0))
			K.box(n, Vector3(0.024, 0.04, 0.007), steel, Vector3(0, 0.235, 0))
			K.ball(n, 0.03, steel, Vector3(0, 0.045, 0), Vector3(0.85, 1.25, 0.28), 10)
		"hoe":
			K.cyl(n, 0.014, 0.17, wood, Vector3(0, 0.21, 0), Vector3.ZERO, -1, 8)
			K.box(n, Vector3(0.012, 0.07, 0.012), iron, Vector3(0, 0.1, 0.0))
			K.box(n, Vector3(0.012, 0.012, 0.06), iron, Vector3(0, 0.07, 0.025))
			var m := PrismMesh.new()
			m.size = Vector3(0.1, 0.1, 0.012)
			K.mesh(n, m, iron, Vector3(0, 0.035, 0.055), Vector3(155, 0, 0))
		"pick":
			K.cyl(n, 0.013, 0.32, wood, Vector3(0, 0.16, 0), Vector3.ZERO, -1, 8)
			K.box(n, Vector3(0.05, 0.035, 0.035), iron, Vector3(0, 0.3, 0))
			for x in [-1, 1]:
				var m := PrismMesh.new()
				m.size = Vector3(0.034, 0.13, 0.028)
				K.mesh(n, m, iron, Vector3(x * 0.082, 0.288, 0), Vector3(0, 0, -x * 100))
	K.bake(n)


func _process(dt: float) -> void:
	t += dt
	var u: Dictionary = game.s.tun
	visible = u.found
	digging = maxf(0.0, digging - dt)
	loose.visible = u.found and not u.seen
	mat_flat.visible = u.seen and not u.open
	pit.visible = u.open
	spot.process_mode = PROCESS_MODE_INHERIT if u.found else PROCESS_MODE_DISABLED
	roll_spot.process_mode = PROCESS_MODE_INHERIT if u.open else PROCESS_MODE_DISABLED
	if loose.visible: # 생쥐가 타일을 긁는다
		var k := maxf(0.0, sin(t * 1.3)) * sin(t * 30.0)
		rat.rotation_degrees = Vector3(-8 + 6 * k, 180, 3 * k)
		rat.position.z = -0.4 + 0.012 * k
	var done: bool = u.d >= D.DEPTH
	hole.set_shader_parameter("deep", 0.05 + 1.1 * u.d / D.DEPTH)
	hole.set_shader_parameter("moon", (0.85 + 0.15 * sin(t * 1.5)) if done else 0.0)
	moon.light_energy = 0.5 if done else 0.0
	dirt.scale = Vector3.ONE * lerpf(0.5, 1.45, 1.0 - u.room / D.SOIL_MAX)
	var now: String = game.tool()
	for k in tools:
		var n: Node3D = tools[k]
		n.visible = u.open and not done and k == now
		if n.visible:
			if digging > 0:
				var a := absf(sin(t * (5.0 if k == "pick" else 8.0)))
				n.position = Vector3(0.05, 0.02 + 0.16 * a, 0.03)
				n.rotation_degrees = Vector3(-25 + 40 * a, 90, 0) if k != "pick" else Vector3(180 - 50 * a, 90, 0)
				if k == "pick":
					n.position.y += 0.3
			else:
				n.position = Vector3(0.06, 0.03, 0.36)
				n.rotation_degrees = Vector3(78, 60, 0)
