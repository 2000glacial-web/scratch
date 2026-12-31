extends Node3D
## 동전 관: 구석의 돈더미에서 천장을 따라 뻗어 기계마다 내려오는 투명한 관. 관 속으로 동전이 굴러간다.
## 갈라지는 곳의 밸브는 그 기계로 보내는 비율만큼 열려 있다

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const R := 0.062 ## 관 반지름
const Y := 2.56
const Z := -2.5
const X0 := -3.32 ## 돈더미에서 올라가는 자리

var game: RefCounted
var machines: Node3D
var main_ := Node3D.new() ## 돈더미에서 기계 앞까지
var spans: Array[Node3D] = [] ## 기계 사이의 관
var drop := {} ## 기계로 내려가는 관
var wheel := {} ## 밸브 손잡이
var way := {} ## 기계마다 동전이 지나는 길
var tag := {}
var coins := MultiMesh.new()
var run: Array[Dictionary] = [] ## 굴러가는 동전: {m, t, T, a}
var t := 0.0


func _ready() -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.65, 0.92, 0.95, 0.2)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	glass.metallic_specular = 0.9
	glass.emission_enabled = true
	glass.emission = Color(0.35, 0.6, 0.62)
	glass.emission_energy_multiplier = 0.12
	add_child(main_)
	_tube(main_, Vector3(X0, 0.3, Z + 0.06), Vector3(X0, Y, Z), glass)
	K.cyl(main_, 0.1, 0.12, K.tex("amber", 2.0, 0.5, 0.5), Vector3(X0, 0.34, Z + 0.06), Vector3.ZERO, 0.07, 12) # 돈을 빨아들이는 나팔
	var from := Vector3(X0, Y, Z)
	_elbow(main_, from)
	for m in D.PLAY:
		var q := -signf(machines.SEAT[m].x)
		var top: Vector3 = machines.node[m].to_global(Vector3(-q * 0.5, machines.TOP + 0.02, 0.12))
		var at := Vector3(top.x, Y, Z)
		var part := Node3D.new()
		add_child(part)
		spans.append(part)
		_tube(part, from, at, glass)
		_elbow(part, at)
		var d := Node3D.new()
		add_child(d)
		drop[m] = d
		var over := Vector3(top.x, Y, top.z)
		_tube(d, at, over, glass)
		_elbow(d, over)
		_tube(d, over, top, glass)
		K.cyl(d, 0.1, 0.05, K.tex("amber", 2.0, 0.6), top, Vector3.ZERO, 0.075, 12)
		var v := Node3D.new() # 밸브
		v.position = at + Vector3(0, -0.03, 0.09)
		d.add_child(v)
		K.cyl(v, 0.012, 0.1, K.flat(Color(0.7, 0.72, 0.74), 0.7, 0.3), Vector3(0, 0, -0.02), Vector3(90, 0, 0), -1, 6)
		var w := Node3D.new()
		w.position.z = 0.03
		v.add_child(w)
		var red := K.flat(Color(0.8, 0.1, 0.06), 0.1, 0.4)
		for i in 8:
			var a := i * TAU / 8
			K.box(w, Vector3(0.062, 0.02, 0.02), red, Vector3(cos(a), sin(a), 0) * 0.075, Vector3(0, 0, rad_to_deg(a) + 90))
		for a in [0, 90]:
			K.box(w, Vector3(0.15, 0.014, 0.012), red, Vector3.ZERO, Vector3(0, 0, a))
		wheel[m] = w
		tag[m] = K.label(d, "", 0.1, Color(1.0, 0.86, 0.5), v.position + Vector3(0.2, 0.0, 0.03), Vector3.ZERO, 1.3)
		K.spot(d, "valve", Vector3(0.42, 0.26, 0.2), v.position + Vector3(0.08, 0, 0.03))
		way[m] = [Vector3(X0, 0.2, Z), Vector3(X0, Y, Z), at, over, top + Vector3(0, -0.08, 0)]
		from = at
	coins.transform_format = MultiMesh.TRANSFORM_3D
	var c := CylinderMesh.new()
	c.top_radius = 0.048
	c.bottom_radius = 0.048
	c.height = 0.02
	c.radial_segments = 12
	c.rings = 1
	c.material = K.glow(Color(1.0, 0.68, 0.18), 0.55)
	coins.mesh = c
	coins.instance_count = 200
	coins.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = coins
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _tube(p: Node3D, a: Vector3, b: Vector3, mat: Material) -> void:
	var c := K.cyl(p, R, a.distance_to(b), mat, (a + b) / 2, Vector3.ZERO, -1, 12)
	var d := (b - a).normalized()
	c.quaternion = Quaternion(Vector3.UP, d) if absf(d.y) < 0.99 else Quaternion.IDENTITY
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if a.distance_to(b) > 0.9: # 이음매
		for i in range(1, int(a.distance_to(b) / 0.8) + 1):
			var r := K.cyl(p, R + 0.012, 0.035, K.tex("amber", 2.0, 0.6, 0.45), a + d * (i * 0.8 - 0.3), Vector3.ZERO, -1, 12)
			r.quaternion = c.quaternion


func _elbow(p: Node3D, at: Vector3) -> void:
	K.ball(p, R + 0.022, K.tex("amber", 2.0, 0.6, 0.45), at, Vector3.ONE, 10)


## 동전 한 줌이 떠난다. 단계가 높을수록 한 번에 많이 굴러간다
func go(m: String, time: float) -> void:
	for i in 2 + int(game.s.lv.feed):
		if run.size() < 200:
			run.append({m = m, t = -i * 0.07, T = time, a = randf() * TAU})


func clear() -> void:
	run.clear()


func _process(dt: float) -> void:
	visible = game.s.lv.feed > 0
	if not visible:
		run.clear()
		return
	t += dt
	var last := 0
	for i in D.PLAY.size():
		var m: String = D.PLAY[i]
		var on: bool = game.opened(m) and game.has_pipe(m)
		if on:
			last = i
		drop[m].visible = on
		var many: bool = game.s.lv.feed > 1 # 나눌 곳이 생기면 밸브가 달린다
		wheel[m].get_parent().visible = many
		tag[m].visible = many
		wheel[m].rotation.z = lerpf(wheel[m].rotation.z, -TAU * game.s.share[m] / 50.0, minf(1.0, dt * 6))
		tag[m].text = "%d%%" % game.s.share[m]
	for i in spans.size():
		spans[i].visible = i <= last
	for i in range(run.size() - 1, -1, -1):
		run[i].t += dt * game.pace()
		if run[i].t >= run[i].T:
			run.remove_at(i)
	coins.visible_instance_count = run.size()
	for i in run.size():
		var c := run[i]
		var u := clampf(c.t / c.T, 0.0, 1.0)
		var w: Array = way[c.m]
		var len_ := 0.0
		for k in w.size() - 1:
			len_ += w[k].distance_to(w[k + 1])
		var s: float = u * len_
		var k := 0
		while k < w.size() - 2 and s > w[k].distance_to(w[k + 1]):
			s -= w[k].distance_to(w[k + 1])
			k += 1
		var d: Vector3 = (w[k + 1] - w[k]).normalized()
		var at: Vector3 = w[k] + d * s
		# 옆으로 갈 때는 바닥을 굴러가고, 오르내릴 때는 흔들린다
		var spin: float = c.a - s / 0.048 * signf(d.x + d.y * 0.5 - d.z)
		var b := Basis(Vector3(0, 0, 1), spin) * Basis(Vector3.RIGHT, PI / 2) if absf(d.z) < 0.5 else Basis(Vector3.RIGHT, spin) * Basis(Vector3(0, 0, 1), PI / 2)
		coins.set_instance_transform(i, Transform3D(b if c.t >= 0 else b.scaled(Vector3.ONE * 0.001), at - Vector3(0, 0.01 if absf(d.y) < 0.5 else 0.0, 0)))
