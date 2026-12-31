extends Node3D
## 투명한 돈통. 든 돈을 종류별 개수 그대로 하나씩 그린다. 가득 차면 나머지는 왼쪽 창고(vault.gd)로 간다. 모양마다 KEEP개는 늘 통에 두어 골라 쓸 수 있게 한다

const K := preload("res://scripts/kit.gd")
const AT := Vector2(-3.02, -2.24) ## 통의 가운데 x, z
const SIZE := Vector3(0.84, 0.38, 0.64)
const FLOOR := 0.05
const CAP := 320 ## 섞어 담을 때의 크기. ROOM을 더한 값이 이만큼이면 가득 찬다
const ROOM: Array[int] = [1, 1, 4, 5, 6]
const KEEP := 10
const BIG: Array[float] = [1.7, 1.3, 1.1, 1.1, 1.25] ## 잘 보이게 키운 배율
const THICK: Array[float] = [0.022, 0.0095, 0.045, 0.061, 0.1]
const FOOT: Array[Vector2] = [Vector2(0.1, 0.1), Vector2(0.19, 0.095), Vector2(0.165, 0.083), Vector2(0.176, 0.083), Vector2(0.11, 0.11)]
const CELL := 0.035
const NX := 23
const NZ := 17
## 분류했을 때의 칸: 왼쪽 끝, 너비, 한 층에 놓는 가로와 세로 수, 층 수
const ZONE := [[-0.41, 0.14, 1, 5, 14], [-0.27, 0.11, 1, 3, 20], [-0.16, 0.19, 2, 3, 7], [0.03, 0.19, 2, 3, 6], [0.22, 0.19, 1, 5, 3]]

var kinds: Array[int] = [] ## 든 차례대로의 모양
var spots: Array[Vector4] = [] ## 놓인 자리: x, z, 돌아간 각도, 기운 정도
var at: Array[Transform3D] = []
var count: Array[int] = [0, 0, 0, 0, 0]
var sorted := false
var layers_: Array[MultiMesh] = []
var walls := Node3D.new()
var level := PackedFloat32Array() ## 칸마다 쌓인 높이
var rng := RandomNumberGenerator.new()


func setup(meshes: Array) -> void:
	rng.seed = 5
	position = Vector3(AT.x, 0, AT.y)
	for k in 5:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[k]
		mm.instance_count = CAP + 10
		mm.visible_instance_count = 0
		layers_.append(mm)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.custom_aabb = AABB(Vector3(-0.6, 0, -0.5), Vector3(1.2, 1.2, 1.0))
		add_child(mi)
	var h := SIZE / 2.0
	var steel := K.tex("gray", 2.0, 0.7, 0.4, Color(1.1, 1.12, 1.12))
	var glass := K.glass(Color(0.7, 0.95, 0.95, 0.09))
	var set_ := Node3D.new()
	add_child(set_)
	K.box(set_, Vector3(SIZE.x + 0.06, FLOOR, SIZE.z + 0.06), K.tex("wood", 1.5, 0.0, 0.85), Vector3(0, FLOOR / 2, 0))
	for x in [-1, 1]:
		for z in [-1, 1]:
			K.box(set_, Vector3(0.022, SIZE.y, 0.022), steel, Vector3(x * h.x, FLOOR + h.y, z * h.z))
		K.box(set_, Vector3(0.022, 0.022, SIZE.z), steel, Vector3(x * h.x, FLOOR + SIZE.y, 0))
		K.box(set_, Vector3(SIZE.x + 0.022, 0.022, 0.022), steel, Vector3(0, FLOOR + SIZE.y, x * h.z))
	K.bake(set_)
	for q in [[Vector2(SIZE.x, SIZE.y), Vector3(0, FLOOR + h.y, h.z), 0.0], [Vector2(SIZE.x, SIZE.y), Vector3(0, FLOOR + h.y, -h.z), 0.0], [Vector2(SIZE.z, SIZE.y), Vector3(h.x, FLOOR + h.y, 0), 90.0], [Vector2(SIZE.z, SIZE.y), Vector3(-h.x, FLOOR + h.y, 0), 90.0]]:
		K.plane(self, q[0], glass, q[1], Vector3(0, q[2], 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(walls) # 분류 기계를 사면 생기는 칸막이
	for k in range(1, 5):
		K.box(walls, Vector3(0.008, SIZE.y * 0.8, SIZE.z - 0.02), glass, Vector3(ZONE[k][0], FLOOR + SIZE.y * 0.4, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	walls.visible = false


static func most(k: int) -> int:
	return ZONE[k][2] * ZONE[k][3] * ZONE[k][4]


func used() -> int:
	var n := 0
	for k in 5:
		n += count[k] * ROOM[k]
	return n


## have에 맞춰 넣고 뺀다. 통에 못 들어간 돈을 종류별로 돌려준다
func fill(have: Array, sort: bool) -> Array[int]:
	var change := sort != sorted
	if change:
		sorted = sort
		walls.visible = sort
		kinds.clear()
		spots.clear()
		count.fill(0)
	var room := CAP # 큰돈이 새로 왔는데 자리가 없으면 많은 돈을 창고로 보낸다
	var most_: Array[int] = [0, 0, 0, 0, 0]
	for k in 5:
		most_[k] = mini(have[k], KEEP)
		room -= most_[k] * ROOM[k]
	for k in 5:
		var more: int = clampi(mini(count[k], have[k]) - most_[k], 0, room / ROOM[k])
		most_[k] += more
		room -= more * ROOM[k]
		if count[k] > (have[k] if sort else most_[k]): # 위에 놓인 것부터 뺀다
			change = true
			_drop(k, count[k] - (have[k] if sort else most_[k]))
	var out: Array[int] = [0, 0, 0, 0, 0]
	if sort:
		for k in 5:
			var n := mini(have[k], most(k))
			if n != count[k]:
				count[k] = n
				change = true
			out[k] = have[k] - n
	else:
		var free := CAP - used()
		var came: Array[int] = []
		var first: Array[int] = [4, 3, 2, 1, 0] # 모양마다 KEEP개를 먼저 채우고, 남는 자리는 큰돈부터
		for i in 10:
			var k: int = first[i % 5]
			var n: int = mini((mini(have[k], KEEP) if i < 5 else have[k]) - count[k], free / ROOM[k])
			if n > 0:
				change = true
				free -= n * ROOM[k]
				count[k] += n
				for q in n:
					came.insert(rng.randi() % (came.size() + 1), k) # 한꺼번에 온 돈은 섞어 담는다
			out[k] = have[k] - count[k]
		for k in came:
			kinds.append(k)
			spots.append(Vector4(rng.randf(), rng.randf(), rng.randf() * TAU, rng.randf()))
	if change:
		_settle()
	return out


func _drop(k: int, n: int) -> void:
	count[k] -= n
	if sorted:
		return
	var list := []
	for i in kinds.size():
		if kinds[i] == k:
			list.append([at[i].origin.y if i < at.size() else 9.0, i])
	list.sort_custom(func(a, b): return a[0] > b[0])
	var gone := list.slice(0, n).map(func(q): return q[1])
	gone.sort()
	gone.reverse()
	for i in gone:
		kinds.remove_at(i)
		spots.remove_at(i)


## 모두 다시 쌓는다. 자리는 그대로이고, 아래가 비면 그만큼 내려앉는다
func _settle() -> void:
	at.clear()
	if sorted:
		_stack()
	else:
		_pile()
		for k in 5: # 다 파묻힌 모양은 하나를 맨 위로 꺼내 놓는다
			if count[k] and not _seen(k):
				var i := kinds.rfind(k)
				kinds.append(kinds.pop_at(i))
				spots.append(spots.pop_at(i))
				at.clear()
				_pile()
	var n: Array[int] = [0, 0, 0, 0, 0]
	for i in kinds.size():
		var k := kinds[i]
		layers_[k].set_instance_transform(n[k], at[i])
		n[k] += 1
	for k in 5:
		layers_[k].visible_instance_count = n[k]


func _pile() -> void:
	level.resize(NX * NZ)
	level.fill(0.0)
	for i in kinds.size():
		var k := kinds[i]
		var s := spots[i]
		var long: bool = absf(sin(s.z)) < 0.7 # 길쭉한 돈이 대체로 어느 쪽으로 누웠는지
		var foot: Vector2 = FOOT[k] if long else Vector2(FOOT[k].y, FOOT[k].x)
		var fx := maxi(1, roundi(foot.x / CELL))
		var fz := maxi(1, roundi(foot.y / CELL))
		var bx := 0
		var bz := 0
		var low := 1e9
		var seed_ := s.x * 97.0 + s.y * 31.0
		for q in 7: # 몇 자리 가운데 가장 낮은 곳으로 굴러간다
			var x := int(fposmod(s.x + q * 0.381966 + seed_, 1.0) * (NX - fx + 1))
			var z := int(fposmod(s.y + q * 0.618034, 1.0) * (NZ - fz + 1))
			var h: float = level[(z + fz / 2) * NX + x + fx / 2] + level[z * NX + x] + level[(z + fz - 1) * NX + x + fx - 1]
			if h < low:
				low = h
				bx = x
				bz = z
		var sum := 0.0
		var top := 0.0
		var l := 0.0
		var f := 0.0
		for z in range(bz, bz + fz):
			for x in range(bx, bx + fx):
				var h := level[z * NX + x]
				sum += h
				top = maxf(top, h)
				l += h * signf(x - bx - (fx - 1) / 2.0)
				f += h * signf(z - bz - (fz - 1) / 2.0)
		var n := fx * fz
		var y := lerpf(sum / n, top, 0.6)
		var up := y + THICK[k]
		for z in range(bz, bz + fz):
			for x in range(bx, bx + fx):
				level[z * NX + x] = maxf(level[z * NX + x], up)
		var tilt := Vector3(-l / n / maxf(foot.x, 0.01) * 2.0, 1.0, -f / n / maxf(foot.y, 0.01) * 2.0).limit_length(1.4).normalized()
		if y < 0.003:
			tilt = Vector3.UP
		var b := Basis(Quaternion(Vector3.UP, tilt)) * Basis(Vector3.UP, s.z if k in [0, 4] else (0.0 if long else PI / 2) + (s.w - 0.5) * 0.35)
		at.append(Transform3D(b.scaled_local(Vector3.ONE * BIG[k]), Vector3((bx + fx / 2.0) * CELL - NX * CELL / 2, FLOOR + y + THICK[k] / 2, (bz + fz / 2.0) * CELL - NZ * CELL / 2)))


func _stack() -> void:
	kinds.clear()
	for k in 5:
		var q: Array = ZONE[k]
		var turn: float = PI / 2 if k in [1, 2, 3] else 0.0
		for i in count[k]:
			var per: int = q[2] * q[3]
			var j := i % per
			var x: float = q[0] + q[1] * (j % q[2] + 0.5) / q[2]
			var z: float = SIZE.z * (0.5 - (j / q[2] + 0.5) / q[3]) # 앞줄부터
			kinds.append(k)
			at.append(Transform3D(Basis(Vector3.UP, turn + sin(i * 5.3) * 0.05).scaled_local(Vector3.ONE * BIG[k]), Vector3(x + sin(i * 3.1) * 0.004, FLOOR + (i / per + 0.5) * THICK[k], z + cos(i * 2.3) * 0.004)))


func _seen(k: int) -> bool:
	for i in range(kinds.size() - 1, -1, -1):
		if kinds[i] == k:
			var p := at[i].origin
			var x := clampi(int((p.x + NX * CELL / 2) / CELL), 0, NX - 1)
			var z := clampi(int((p.z + NZ * CELL / 2) / CELL), 0, NZ - 1)
			if level[z * NX + x] < p.y - FLOOR + THICK[k] * 0.5 + 0.012:
				return true
	return false


## 새로 온 k 모양이 떨어질 만한 자리
func landing() -> Vector3:
	var top := 0.0
	for p in at.slice(-12):
		top = maxf(top, p.origin.y)
	return position + Vector3(randf_range(-0.3, 0.3), maxf(top, FLOOR + 0.02), randf_range(-0.2, 0.2))


func full() -> bool:
	return not sorted and used() >= CAP - 6


## 빛줄기에 닿는 돈의 모양과 빗나간 거리. 여러 개면 가장 앞의 것
func kind_at(o: Vector3, d: Vector3, far: float) -> Array:
	var best := -1
	var near_ := far
	var front := 1e9
	for i in at.size():
		var v := position + at[i].origin - o
		var t := v.dot(d)
		var q := (v - d * t).length()
		if q < 0.055:
			if t < front:
				front = t
				best = kinds[i]
				near_ = 0.0
		elif front == 1e9 and q < near_:
			near_ = q
			best = kinds[i]
	return [best, near_]
