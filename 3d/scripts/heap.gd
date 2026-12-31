extends Node3D
## 앞 화면의 돈: 투명한 돈통(moneybox.gd)과, 넘친 돈이 왼쪽 창고(vault.gd)로 흘러가는 벽의 구멍

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const Box := preload("res://scripts/moneybox.gd")
const Vault := preload("res://scripts/vault.gd")
const EDGE := -2.35 ## 빗자루나 크레인이 이 선 너머로 밀면 모은 돈
const HOLE := Vector3(-3.74, 0.4, -2.24)

var box := Box.new()
var vault := Vault.new()
var over: Array[int] = [0, 0, 0, 0, 0] ## 통에서 넘쳐 창고에 있는 돈
var total := 0
var a := 0.0 ## 돈산의 크기 0~1
var owe := 0.0 ## 창고로 흘려보낼 돈
var back := 0.0 ## 창고에서 채워 올 돈
var movers: Array[Dictionary] = [] ## 날아가는 돈: {k, way, t, T}
var moving: Array[MultiMesh] = []
var amount := 1.0 ## 돈의 양 설정


func setup(meshes: Array, looks: Array) -> void:
	add_child(box)
	box.setup(meshes)
	add_child(vault)
	vault.setup(meshes, looks)
	vault.build()
	for k in 5:
		var fly := MultiMesh.new()
		fly.transform_format = MultiMesh.TRANSFORM_3D
		fly.mesh = meshes[k]
		fly.instance_count = 160
		fly.visible_instance_count = 0
		moving.append(fly)
		var fi := MultiMeshInstance3D.new()
		fi.multimesh = fly
		fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fi.custom_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 5, 11))
		add_child(fi)
	# 벽의 구멍과 돈통에서 이어지는 미끄럼판
	var s := Node3D.new()
	add_child(s)
	var amber := K.tex("amber", 2.0, 0.4, 0.6)
	K.box(s, Vector3(0.02, 0.44, 0.62), K.flat(Color(0.01, 0.01, 0.01)), HOLE + Vector3(0.0, 0.05, 0))
	for z in [-0.34, 0.34]:
		K.box(s, Vector3(0.07, 0.56, 0.06), amber, HOLE + Vector3(0.02, 0.05, z))
	for y in [-0.2, 0.3]:
		K.box(s, Vector3(0.07, 0.06, 0.74), amber, HOLE + Vector3(0.02, y, 0))
	K.box(s, Vector3(0.36, 0.015, 0.56), K.tex("gray", 2.0, 0.7, 0.4), Vector3(-3.6, 0.36, HOLE.z), Vector3(0, 0, 28))
	K.bake(s)


func set_amount(q: float) -> void:
	amount = q
	vault.amount = q


## have에 맞춰 돈통과 창고를 바꾼다. now면 바로
func draw(have: Array, sort: bool, dt: float, now := false) -> void:
	over = box.fill(have, sort)
	var n: int = over.reduce(func(q, v): return q + v, 0)
	if now:
		owe = 0.0
		back = 0.0
	elif n > total:
		owe = minf(owe + n - total, 90.0)
	elif n < total:
		back = minf(back + total - n, 6.0)
	total = n
	vault.fill(over, sort, dt, now)
	a = minf(1.0, Vault.size_of(over))
	_flow(dt)
	_step_movers(dt)


func _flow(dt: float) -> void:
	var top := box.landing()
	if owe > 0.0:
		var go := minf(owe, dt * (14.0 + owe * 1.4))
		owe -= go
		for i in int(go) + (1 if randf() < fposmod(go, 1.0) else 0):
			var z := HOLE.z + randf_range(-0.2, 0.2)
			_move(_some(over), [Vector3(top.x + randf_range(-0.3, 0.2), top.y + 0.03, z), Vector3(-3.4, 0.56, z), Vector3(-3.62, 0.42, z), HOLE + Vector3(-0.25, -0.1, z - HOLE.z)], randf_range(0.6, 0.85), 0.0)
	if back >= 1.0 and total > 0:
		back -= 1.0
		_move(_some(over), [HOLE + Vector3(-0.1, 0, 0), Vector3(-3.45, 0.62, HOLE.z), top + Vector3(randf_range(-0.2, 0.2), 0.03, 0)], 0.5, randf() * 0.3)


func _some(have: Array) -> int:
	var w := have.map(func(v): return pow(v, 0.4) if v > 0 else 0.0)
	var u: float = randf() * w.reduce(func(q, v): return q + v, 0.0)
	for k in 5:
		u -= w[k]
		if u < 0.0:
			return k
	return 0


func _move(k: int, way: Array, time: float, wait: float) -> void:
	if movers.size() < 420:
		movers.append({k = k, way = way, t = -wait, T = time, s = randf() * 9.0})


func _step_movers(dt: float) -> void:
	var n: Array[int] = [0, 0, 0, 0, 0]
	for i in range(movers.size() - 1, -1, -1):
		var q := movers[i]
		q.t += dt
		if q.t >= q.T:
			movers.remove_at(i)
			continue
		if q.t < 0 or n[q.k] >= 160:
			continue
		var w: Array = q.way
		var u: float = q.t / q.T * (w.size() - 1)
		var j := mini(int(u), w.size() - 2)
		var p: Vector3 = w[j].cubic_interpolate(w[j + 1], w[maxi(j - 1, 0)], w[mini(j + 2, w.size() - 1)], u - j)
		moving[q.k].set_instance_transform(n[q.k], Transform3D(Basis.from_euler(Vector3(q.t * 9.0 + q.s, q.s, q.t * 7.0)), p))
		n[q.k] += 1
	for k in 5:
		moving[k].visible_instance_count = n[k]


## 크게 터졌을 때: 창고를 보고 있으면 산이 흘러내린다
func slide(p: float) -> void:
	vault.slide(p)


## 자물쇠 값을 낼 때: 창고와 돈통의 돈이 강물처럼 탈출문으로 빨려 들어간다
func river(size: float) -> void:
	for i in int((60 + 340 * size) * maxf(0.35, amount)):
		var from := box.landing() if randf() > size + 0.2 else HOLE + Vector3(0, randf_range(-0.1, 0.2), randf_range(-0.25, 0.25))
		var o := Vector3(randf_range(-0.16, 0.16), randf_range(-0.14, 0.14), randf_range(-0.16, 0.16))
		_move(_some(over) if total > 0 else _some(box.count), [from, Vector3(-2.7, 0.9, -2.1) + o * 1.4, Vector3(-1.1, 1.1, -1.9) + o * 1.6, Vector3(0.9, 1.35, -1.6) + o, Vector3(2.7, 1.5, -0.1) + o, Vector3(2.9, 1.35, 2.4) + o, Vector3(3.62, 1.1, 4.3) + o * 0.7], randf_range(2.3, 2.8), randf() * 1.5)


## 빛줄기(o에서 d로)에 가장 가까운 돈의 모양. far보다 멀면 -1
func kind_at(o: Vector3, d: Vector3, far := 0.09) -> int:
	return box.kind_at(o, d, far)[0]
