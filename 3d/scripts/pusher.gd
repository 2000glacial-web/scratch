extends Node3D
## 동전 밀기의 속: 동전 하나하나가 물리 물체라 겹치고, 기대고, 쌓이고, 끝에 걸친다.
## Ty의 코인푸셔 꾸러미에서 물리와 판의 크기를 가져왔다. 색과 무늬는 이 게임 것이다.
##   위층: 앞뒤로 움직이는 밀판. 밀판이 물러날 때 뒤 벽에 걸린 동전이 앞으로 떨어진다.
##   아래판: 밀판 앞면이 더미를 민다. 앞 끝을 넘으면 내 돈, 앞쪽 양옆 틈으로 빠지면 기계 몫이다.
## 아래의 크기, 무게, 마찰은 서로 맞춰 둔 값이라 하나만 바꾸면 안 되고, 이 노드의 scale은 1이어야 한다.

const K := preload("res://scripts/kit.gd")
const Pile := preload("res://scripts/push_pile.gd")

signal coin_won(n: int) ## 앞으로 떨어진 것 (동전 몇 개어치인지)
signal coin_lost(n: int)

var game: RefCounted
var vol := 1.0 ## 소리 크기
var rewards: Array[String] = ["ccap", "tower", "ccap", "gem"] ## 게이지가 찰 때마다 내려오는 차례
const TOWER_MIN := 10 ## 동전 탑 층수 (한 층에 5개)
const TOWER_TOP := 12
const CCAP := [3, 6] ## 캡슐에 든 동전 수
const GEM := 10 ## 보석 하나는 동전 10개어치
const GEMS: Array[Color] = [Color(1.0, 0.18, 0.12), Color(0.15, 0.9, 0.35), Color(1.0, 0.6, 0.1)]

# ---- 모양 (앞 = +z) ----
const FY := 2.0            # 아래판 높이
const FX := 1.3            # 안쪽 반 폭 (옆 벽)
const FI := 1.06           # 앞쪽 양옆 틈을 뺀 판 반 폭
const GUT_Z := 0.76        # 양옆 틈이 시작되는 곳
const EDGE := 1.1         # 판 앞 끝
const PH := 0.3            # 밀판 두께
const PF0 := -0.9         # 밀판 앞면이 다 물러났을 때
const STROKE := 0.54
const PUSH_T := 3.6        # 밀판이 한 번 갔다 오는 시간
const PLEN := 1.08
const SCRAPE := -1.36      # 위층 동전을 막는 뒤 벽
const TRAY := 0.52         # 받는 통 깊이
const FRONT := 1.66        # 앞 유리
const HZ := 1.92            # 기계 몸통 반 깊이
const CTOP := 4.6
const CW := 1.5
const DROP_Y := FY + 1.0
const DROP_Z := SCRAPE + 0.16
# ---- 동전 (진짜 동전 지름 2.4cm 를 약 8배로 키운 것) ----
const R := 0.1
const TH := 0.036
const MASS := 0.08
const G := 2.2             # 8배로 키우면 느리게 떨어져 보여서 중력도 키워요
const FRICTION := 0.22     # 마른 쇠붙이끼리 미끄러질 때
const BED_FRICTION := 0.09 # 아래판은 매끈해요 (거칠면 동전이 두껍게 쌓여 앞으로 안 밀려요)
const BOUNCE := 0.07
const LAYER := 1 << 11
# ---- 조작 ----
const SWING := 1.08        # 나오는 곳이 좌우로 가는 폭
const SWING_T := 4.0       # 한 번 왔다 갔다 하는 시간
const COOL := 0.3          # 연달아 누를 때 사이
# ---- 동전 탑: 한 층에 TOWER_N 개를 둥글게 놓고, 층마다 조금씩 돌려 쌓아요 ----
const TOWER_N := 5
const TOWER_TWIST := 12.0  # 한 층마다 돌리는 각도
const TOWER_MASS := 1.6    # 서 있는 탑의 무게 (무거우면 잘 안 밀려요)
const TOWER_MAX := 3       # 한꺼번에 서 있는 탑
const TOWER_R := 0.174     # 탑 가운데에서 동전 가운데까지 (이웃 동전과 살짝 안 닿게)
const REST := 9.0          # 마지막 동전을 넣고 더 도는 시간
const MAX_BODIES := 330

var pt := 0.0              # 밀판 시간 (박자가 늘 같을 때만)
var steady := false        # 박자를 늘 같게 (옛 시험판과 비교용)
# 한 번 갈 때마다 빠르기와 머무는 시간이 달라지는 움직임. 다음 움직임은 끝에 닿았을 때만 정해요 (누르는 것과 상관없이)
var plate := {a = 0.0, b = 1.0, t = 0.0, T = PUSH_T / 2, rest = 0.0}   # 0 뒤, 1 앞
var spray := {a = 0.0, b = 1.0, t = 0.0, T = SWING_T / 4, rest = 0.0}  # -1 왼쪽 끝, 1 오른쪽 끝
var _beat := RandomNumberGenerator.new()
var retry := 0.0           # 보상 놓을 자리가 없으면 조금 뒤에 다시
var reward_i := 0          # 다음 보상 차례
var running := false
var _since_drop := 99.0
var _sw := 0.0
var _cool := 0.0
var _rain := 0.0           # 보너스 동전 사이
var _rx := 0.0             # 보너스 동전이 떨어질 자리 (0~1, 골고루)
var _fx_t := 0.0
var _lift := {}            # 내려놓는 중인 보상 {ids, off, x, z, y, to}
var _discs: Dictionary = {}
var _towers: Array = []    # 서 있는 탑 {ids, body}. 앞 끝에 닿을 때까지 통째로 움직인다
var _next := 0
var _root: Node3D
var _push: AnimatableBody3D
var _coin_shape: CylinderShape3D
var _pm: PhysicsMaterial
var stat := {won = 0, lost = 0}


func _ready() -> void:
	_root = self
	_push = AnimatableBody3D.new()
	_push.sync_to_physics = false
	add_child(_push)
	_walls()
	_coin_shape = CylinderShape3D.new()
	_coin_shape.radius = R
	_coin_shape.height = TH
	_coin_shape.margin = 0.003
	_pm = PhysicsMaterial.new()
	_pm.friction = FRICTION
	_pm.bounce = BOUNCE
	_look()
	fresh()
	_push.position.z = _face()


## 처음 모양 (구워 둔 더미)
func fresh() -> void:
	clear()
	var k := 0
	for row in Pile.P:
		var pid = row[1]
		_add(_next, str(row[0]), pid, Transform3D(Basis(Quaternion(row[5], row[6], row[7], row[8]).normalized()), Vector3(row[2], row[3], row[4])))
		k += 1
	for t in Pile.T:   # 처음부터 서 있는 탑 [첫 동전, 동전 수, x, y, z, 돌림]
		var ids: Array = _discs.keys().slice(int(t[0]), int(t[0]) + int(t[1]))
		_stand(ids, Transform3D(Basis(Quaternion(t[5], t[6], t[7], t[8]).normalized()), Vector3(t[2], t[3], t[4])))


func clear() -> void:
	for id in _discs:
		(_discs[id]["node"] as Node3D).queue_free()
	_discs.clear()
	for t in _towers:
		(t["body"] as Node3D).queue_free()
	for f in fading:
		f[0].queue_free()
	fading.clear()
	_towers.clear()
	_lift = {}
	_next = 0
	running = false
	_since_drop = 99.0
	retry = 0.0


## 부딪히는 벽들 (동전끼리만 쓰는 층이라 캐릭터와는 상관없어요)
func _walls() -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = LAYER
	sb.collision_mask = 0
	sb.physics_material_override = _phys(BED_FRICTION, 0.0)
	_root.add_child(sb)
	var low := FY - TRAY
	_cs(sb, Vector3(FX * 2, 0.6, GUT_Z + 2.1), Vector3(0, FY - 0.3, (GUT_Z - 2.1) / 2.0))
	_cs(sb, Vector3(FI * 2, 0.6, EDGE - GUT_Z), Vector3(0, FY - 0.3, (GUT_Z + EDGE) / 2.0))
	_cs(sb, Vector3(4.0, 0.4, 3.0), Vector3(0, low - 0.2, 1.0))
	var slick := StaticBody3D.new()   # 유리와 옆 벽은 미끄러워요
	slick.collision_layer = LAYER
	slick.collision_mask = 0
	slick.physics_material_override = _phys(0.08, 0.1)
	_root.add_child(slick)
	for sx in [-1.0, 1.0]:
		_cs(slick, Vector3(0.4, 4.0, 4.0), Vector3(sx * (FX + 0.2), FY + 1.2, 0))
		_cs(slick, Vector3(FX - FI, TRAY, 0.03), Vector3(sx * (FX + FI) / 2.0, FY - TRAY / 2.0, EDGE))
	_cs(slick, Vector3(4.0, 4.0, 0.4), Vector3(0, FY + 1.2, FRONT + 0.2))
	_cs(slick, Vector3(4.0, 3.0, 0.4), Vector3(0, FY + PH + 0.012 + 1.5, SCRAPE - 0.2))
	_push.collision_layer = LAYER
	_push.collision_mask = 0
	_push.physics_material_override = _phys(0.3, 0.0)
	_cs(_push, Vector3(FX * 2 - 0.01, PH - 0.004, PLEN + 0.4), Vector3(0, FY + PH / 2.0 + 0.002, -(PLEN + 0.4) / 2.0))


func _phys(f: float, b: float) -> PhysicsMaterial:
	var p := PhysicsMaterial.new()
	p.friction = f
	p.bounce = b
	return p


func _cs(b: Node3D, size: Vector3, pos: Vector3) -> void:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	c.position = pos
	b.add_child(c)


# ======================= 판 위 물건 =======================
func _add(id: int, kind: String, pid, xf: Transform3D) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	b.freeze = not running
	b.collision_layer = LAYER
	b.collision_mask = LAYER
	b.gravity_scale = G
	b.physics_material_override = _pm
	b.linear_damp = 0.05
	b.angular_damp = 0.3
	var cs := CollisionShape3D.new()
	if kind == "coin":
		b.mass = MASS
		cs.shape = _coin_shape
	elif kind == "ccap":   # 동전 캡슐: 데굴데굴 굴러가지 않게 살짝 납작해요
		b.mass = 0.4
		b.angular_damp = 3.0
		var sh := CylinderShape3D.new()
		sh.radius = 0.18
		sh.height = 0.3
		cs.shape = sh
		b.add_child(_capsule())
	else: # 보석
		b.mass = 0.5
		b.angular_damp = 1.0
		var sh := CylinderShape3D.new()
		sh.radius = 0.18
		sh.height = 0.39
		cs.shape = sh
		b.add_child(_gem(int(pid) if pid != null else 0))
	b.add_child(cs)
	b.transform = xf
	_root.add_child(b)
	_discs[id] = {"kind": kind, "pid": pid, "node": b, "gone": -1.0, "vy": 0.0}
	_next = maxi(_next, id + 1)
	return b


func count(kind := "") -> int:
	if kind == "":
		return _discs.size()
	return _discs.values().filter(func(d): return d["kind"] == kind).size()


## 부드럽게 출발해서 부드럽게 멈춰요
static func along(m: Dictionary) -> float:
	return lerpf(m.a, m.b, 0.5 - 0.5 * cos(PI * clampf(m.t / m.T, 0.0, 1.0)))


## 끝에 닿았으면 다음 움직임을 정해요
func _next_plate() -> void:
	plate.a = plate.b
	plate.b = 0.0 if plate.a > 0.5 else 1.0 if _beat.randf() < 0.8 else _beat.randf_range(0.65, 0.9)
	plate.t = 0.0
	plate.T = PUSH_T / 2 * _beat.randf_range(0.62, 1.4) * maxf(0.75, absf(plate.b - plate.a))
	plate.rest = _beat.randf_range(0.2, 0.8) if _beat.randf() < 0.25 else 0.0


func _next_spray() -> void:
	var way := -signf(spray.b)
	spray.a = spray.b
	spray.b = way * (1.0 if _beat.randf() < 0.7 else _beat.randf_range(0.25, 0.85))
	spray.t = 0.0
	spray.T = SWING_T / 2 * _beat.randf_range(0.65, 1.45) * maxf(0.5, absf(spray.b - spray.a) / 2.0)
	spray.rest = _beat.randf_range(0.15, 0.5) if _beat.randf() < 0.2 else 0.0


## 한 걸음 가고, 끝에 닿았는지 알려 줘요
static func _go(m: Dictionary, dt: float) -> bool:
	if m.rest > 0.0:
		m.rest -= dt
		return false
	m.t += dt
	return m.t >= m.T


func _face() -> float:
	if not steady:
		return PF0 + STROKE * along(plate)
	return PF0 + STROKE * (0.5 - 0.5 * cos(TAU * pt / PUSH_T))


func drop_x() -> float:
	if not steady:
		return SWING * along(spray)
	return SWING * sin(TAU * _sw / SWING_T)


# ======================= 방장: 물리 =======================
func _wake() -> void:
	if running:
		return
	running = true
	for id in _discs:
		var b: RigidBody3D = _discs[id]["node"]
		if b.collision_layer != 0:   # 탑에 든 동전은 기둥을 따라가요
			b.freeze = false
			b.sleeping = false
	for t in _towers:
		(t["body"] as RigidBody3D).freeze = false


func _park() -> void:
	running = false
	while not _lift.is_empty():   # 내려놓던 보상은 끝까지 내려놓고 멈춰요
		_move_lift(0.05)
	for id in _discs.keys():
		var d: Dictionary = _discs[id]
		var b: RigidBody3D = d["node"]
		if float(d["gone"]) >= 0.0:
			_discs.erase(id)
			b.queue_free()
			continue
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
		b.freeze = true
	for t in _towers:
		(t["body"] as RigidBody3D).freeze = true


func _physics_process(dt: float) -> void:
	if game == null:
		return
	var p: Dictionary = game.pusher
	_cool -= dt
	if _go(spray, dt): # 쉬는 동안에도 움직여서, 첫 동전부터 자리를 고를 수 있어요
		_next_spray()
	if p.q > 0 or p.rain > 0 or p.prize > 0 or not _lift.is_empty():
		_since_drop = 0.0
	p.live = _since_drop < REST
	p.full = _discs.size() > MAX_BODIES + TOWER_MAX * TOWER_TOP * TOWER_N
	if not p.live:
		if running:
			_park()
		return
	_wake()
	_sw += dt
	if p.q > 0 and _cool <= 0.0 and not p.full:
		p.q -= 1
		_cool = COOL
		drop(drop_x())
	_rain -= dt
	if p.rain > 0 and _rain <= 0.0 and not p.full: # 슬롯에서 온 보너스 동전은 판 너비 전체에 비처럼 내린다. 자리가 없으면 기다린다
		p.rain -= 1
		_rain = 0.0 if p.rain > 12 else 0.04 if p.rain > 2 else 0.1
		_rx = fposmod(_rx + 0.382, 1.0)
		drop(lerpf(-SWING, SWING, _rx), 0.7)
	step(dt)


## 한 걸음: 밀판을 움직이고(더미는 물리 엔진이 민다), 넘어간 걸 세고, 보상을 내린다
func step(delta: float) -> void:
	var beat := delta * lerpf(1.0, game.pace() if game else 1.0, 0.5)
	pt = fmod(pt + beat, PUSH_T)
	if _go(plate, beat):
		_next_plate()
	_push.position.z = _face()
	_since_drop += delta
	_fx_t -= delta
	_move_towers()
	_watch(delta)
	retry -= delta
	if not _lift.is_empty():
		_move_lift(delta)
	elif game.pusher.prize > 0 and retry <= 0.0:
		_start_reward()


func _watch(delta: float) -> void:
	for id in _discs.keys():
		var d: Dictionary = _discs[id]
		var b: RigidBody3D = d["node"]
		if float(d["gone"]) >= 0.0:   # 이미 넘어간 것: 통에서 잠깐 보이다가 치워요
			d["gone"] = float(d["gone"]) + delta
			if float(d["gone"]) > 1.1:
				_remove(id)
			continue
		if b.sleeping or b.freeze:
			continue
		var p := b.position
		var vy := b.linear_velocity.y
		if float(d["vy"]) < -2.0 and vy > -0.6 and p.y > FY and _fx_t <= 0.0:
			_fx_t = 0.06
			_fx("clack")
		d["vy"] = vy
		if p.y < FY - 0.1:
			_fell(id, p.z > EDGE - 0.03)
		elif absf(p.x) > FX + 0.3 or p.z > FRONT + 0.2 or p.z < -2.4 or p.y > FY + 4.0:   # 이상한 데로 튀면 다시 위에서
			b.position = Vector3(clampf(p.x, -1.0, 1.0), DROP_Y, DROP_Z)
			b.linear_velocity = Vector3.ZERO


func _fell(id: int, won: bool) -> void:
	var d: Dictionary = _discs[id]
	d["gone"] = 0.0
	var n: int = 1 if d["kind"] == "coin" else int(d["pid"]) if d["kind"] == "ccap" else GEM
	stat["won" if won else "lost"] += n
	_fx("win" if won else "lost")
	if not won:
		coin_lost.emit(n)
		return
	if d["kind"] != "coin":
		_fx("jackpot")
	coin_won.emit(n)


func _remove(id: int) -> void:
	(_discs[id]["node"] as Node3D).queue_free()
	_discs.erase(id)


func _spawn(kind: String, pid, xf: Transform3D) -> int:
	var id := _next
	_add(id, kind, pid, xf)
	return id


## 동전 하나를 x 에서 떨어뜨려요
func drop(x: float, up := 0.0) -> void:
	_wake()
	_since_drop = 0.0
	var tilt := Vector3(randf_range(-0.3, 0.3), randf() * TAU, randf_range(-0.3, 0.3))
	var id := _spawn("coin", null, Transform3D(Basis.from_euler(tilt), Vector3(clampf(x, -FX + R + 0.02, FX - R - 0.02), DROP_Y + up, DROP_Z)))
	var b: RigidBody3D = _discs[id]["node"]
	b.freeze = false
	b.linear_velocity = Vector3(randf_range(-0.1, 0.1), -0.8, randf_range(-0.05, 0.1))
	b.angular_velocity = Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))


# ---- 시간마다 내려오는 보상 ----
func next_reward() -> String:
	return rewards[reward_i % rewards.size()]


func _start_reward() -> void:
	if next_reward() == "tower" and _towers.size() >= TOWER_MAX:   # 탑이 이미 많으면 다음 보상으로
		reward_i += 1
	var kind := next_reward()
	if _discs.size() - _in_towers() > MAX_BODIES:
		retry = 5.0   # 판이 너무 꽉 찼어요: 조금 뒤에
		return
	var tower := kind == "tower"
	var wide := TOWER_R + R if tower else 0.2
	# 밀판이 가장 앞으로 와도 안 닿는 앞쪽에서 골라요. 탑은 캡슐·상품이 적은 자리 (있으면 옆으로 비켜서요), 나머지는 가장 낮은 자리
	var best := Vector3.ZERO
	var best_y := 99.0
	for k in 40 if tower else 14:
		var x := randf_range(-0.7, 0.7)
		var z := randf_range(PF0 + STROKE + wide + 0.12, EDGE - wide - 0.12)
		var y := 0.0
		if tower:
			for id in _under(x, z, wide + 0.02):
				y += 100.0 if _tower_of(id) != -1 else (0.1 if _discs[id]["kind"] == "coin" else 5.0)
		else:
			y = _top_at(x, z, wide)
		if y < best_y:
			best_y = y
			best = Vector3(x, FY if tower else y, z)
	if best_y > 90.0:   # 먼저 온 탑이 버티고 있어요: 다음 보상으로
		retry = 1.0
		reward_i += 1
		return
	game.pusher.prize -= 1
	reward_i += 1
	var ids := []
	var off := []
	var from := FY + 1.9 if tower else best.y + 1.5
	if tower:
		for k in randi_range(TOWER_MIN, TOWER_TOP):
			for n in TOWER_N:
				var o := _tower_xf(k * TOWER_N + n)
				off.append(o.origin)
				ids.append(_spawn("coin", null, Transform3D(o.basis, Vector3(best.x, from, best.z) + o.origin)))
	else:
		var pid = null
		if kind == "ccap":
			pid = randi_range(CCAP[0], CCAP[1])
		else:
			pid = randi() % GEMS.size()
		var id := _spawn(kind, pid, Transform3D(Basis(), Vector3(best.x, from, best.z)))
		var sh := ((_discs[id]["node"] as Node3D).get_child(-1) as CollisionShape3D).shape as CylinderShape3D
		off.append(Vector3(0, sh.height / 2.0 + 0.01, 0))
		ids.append(id)
	for id in ids:
		(_discs[id]["node"] as RigidBody3D).freeze = true
		(_discs[id]["node"] as RigidBody3D).collision_layer = 0 if tower else LAYER   # 탑이 내려오며 옆 동전을 튕기지 않게
	_lift = {"ids": ids, "off": off, "x": best.x, "z": best.z, "y": from, "to": best.y, "tower": tower, "yaw": 0.0}
	_fx("reward")


## 그 자리에 놓인 것들 가운데 가장 높은 윗면
func _top_at(x: float, z: float, r: float) -> float:
	var y := FY
	for id in _discs:
		var d: Dictionary = _discs[id]
		var p: Vector3 = (d["node"] as Node3D).position
		var rr := R if d["kind"] == "coin" else 0.18
		if Vector2(p.x - x, p.z - z).length() < rr + r and p.y > FY - 0.02:
			var up: float = absf((d["node"] as Node3D).basis.y.y)
			y = maxf(y, p.y + (TH * 0.5 * up + R * sqrt(maxf(1.0 - up * up, 0.0)) if d["kind"] == "coin" else 0.3))
	return y


func _move_lift(delta: float) -> void:
	var to: float = maxf(float(_lift["to"]), 0.0)
	_lift["y"] = maxf(float(_lift["y"]) - 1.5 * delta * clampf((float(_lift["y"]) - to) * 3.0, 0.25, 1.0), to)
	var tower: bool = _lift["tower"]
	if tower:
		_lift["yaw"] = (float(_lift["y"]) - to) * 1.6   # 천천히 돌면서 내려와 똑바로 멈춰요
		if float(_lift["y"]) < to + 0.75:   # 밑에 있던 동전은 사라지고, 탑이 바닥에 바로 서요
			for id in _under(float(_lift["x"]), float(_lift["z"]), TOWER_R + R):
				if _tower_of(id) != -1:
					_break(_tower_of(id))
				if _discs[id]["kind"] == "coin":
					_vanish(id)
				else:
					_step_aside(id, Vector2(float(_lift["x"]), float(_lift["z"])))
	var at := Vector3(float(_lift["x"]), float(_lift["y"]), float(_lift["z"]))
	var spin := Basis(Vector3.UP, float(_lift["yaw"]))
	for k in (_lift["ids"] as Array).size():
		var id: int = _lift["ids"][k]
		if _discs.has(id):
			var o: Vector3 = _lift["off"][k]
			(_discs[id]["node"] as Node3D).transform = Transform3D(spin * Basis(Vector3.UP, atan2(-o.z, o.x)) if tower else Basis(), at + spin * o)
	if float(_lift["y"]) <= to + 0.001:
		_land_lift()


## 캡슐·상품은 사라지지 않고 탑 옆으로 폴짝 비켜서요
func _step_aside(id: int, c: Vector2) -> void:
	var b: RigidBody3D = _discs[id]["node"]
	var out := Vector2(b.position.x, b.position.z) - c
	out = out.normalized() if out.length() > 0.01 else Vector2(0, -1)
	var far := TOWER_R + R + 0.21
	for k in 12:   # 판 안쪽에서 가장 가까운 쪽으로
		var to := c + out.rotated((1.0 if k % 2 == 0 else -1.0) * ceilf(k / 2.0) * TAU / 12.0) * far
		if absf(to.x) < FI - 0.2 and to.y > PF0 + STROKE + 0.2 and to.y < EDGE - 0.2:
			b.position = Vector3(to.x, maxf(b.position.y, _top_at(to.x, to.y, 0.16) + 0.28), to.y)
			b.linear_velocity = Vector3.ZERO
			b.angular_velocity = Vector3.ZERO
			return


## (x, z) 둘레 r 안에 조금이라도 걸친 것들 (내려오는 중인 보상은 빼고)
func _under(x: float, z: float, r: float) -> Array:
	var out := []
	var mine: Array = _lift.get("ids", [])
	for id in _discs:
		var d: Dictionary = _discs[id]
		var p: Vector3 = (d["node"] as Node3D).position
		if float(d["gone"]) < 0.0 and p.y > FY - 0.05 and Vector2(p.x - x, p.z - z).length() < r + (R if d["kind"] == "coin" else 0.18) and not mine.has(id):
			out.append(id)
	return out


## 반짝 작아지며 사라져요
func _vanish(id: int) -> void:
	if not _discs.has(id):
		return
	var b: RigidBody3D = _discs[id]["node"]
	_discs.erase(id)
	b.freeze = true
	b.collision_layer = 0
	b.collision_mask = 0
	fading.append([b, 1.0])


func _land_lift() -> void:
	if _lift["tower"]:
		_stand(_lift["ids"], Transform3D(Basis(), Vector3(float(_lift["x"]), float(_lift["to"]), float(_lift["z"]))))
	else:
		for id in _lift["ids"]:
			if _discs.has(id):
				_loose(id, Vector3.ZERO)
	_lift = {}


func _loose(id: int, v: Vector3) -> void:
	var b: RigidBody3D = _discs[id]["node"]
	b.collision_layer = LAYER
	b.collision_mask = LAYER
	b.freeze = not running
	b.linear_velocity = v if running else Vector3.ZERO
	b.angular_velocity = Vector3.ZERO


## 탑의 k 번째 동전 자리 (탑 바닥 가운데가 원점). 한 층에 TOWER_N 개, 층마다 조금씩 돌아가며 올라가요
func _tower_xf(k: int) -> Transform3D:
	var layer := k / TOWER_N
	var a := deg_to_rad(layer * TOWER_TWIST) + TAU * (k % TOWER_N) / TOWER_N
	return Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * TOWER_R, TH * 0.5 + 0.002 + layer * (TH + 0.0008), sin(a) * TOWER_R))


## 탑 세우기: 서 있는 동안은 둥근 기둥 하나로 밀려가요 (동전은 모양만 따라가요)
func _stand(ids: Array, at: Transform3D) -> void:
	var h := (ids.size() / TOWER_N) * (TH + 0.0008)
	var b := RigidBody3D.new()
	b.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	b.freeze = not running
	b.collision_layer = LAYER
	b.collision_mask = LAYER
	b.gravity_scale = G
	b.mass = TOWER_MASS
	b.angular_damp = 4.0
	b.physics_material_override = _phys(FRICTION, 0.0)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = TOWER_R + R - 0.005
	sh.height = h
	cs.shape = sh
	cs.position.y = h / 2.0
	b.add_child(cs)
	b.transform = at
	_root.add_child(b)
	for id in ids:
		var c: RigidBody3D = _discs[id]["node"]
		c.freeze = true
		c.collision_layer = 0
		c.collision_mask = 0
	_towers.append({"ids": ids.duplicate(), "body": b})


func _in_towers() -> int:
	var n := 0
	for t in _towers:
		n += (t["ids"] as Array).size()
	return n


func _tower_of(id: int) -> int:
	for k in _towers.size():
		if (_towers[k]["ids"] as Array).has(id):
			return k
	return -1


func _move_towers() -> void:
	for k in range(_towers.size() - 1, -1, -1):
		var b: RigidBody3D = _towers[k]["body"]
		var ids: Array = _towers[k]["ids"]
		for n in ids.size():
			(_discs[ids[n]]["node"] as Node3D).transform = b.transform * _tower_xf(n)
		# 앞 끝을 반쯤 넘거나, 옆 틈에 걸치거나, 기울면 동전으로 와르르
		var p := b.position
		if p.z > EDGE - TOWER_R * 0.5 or (p.z > GUT_Z and absf(p.x) > FI - TOWER_R * 0.5) or b.basis.y.y < 0.985 or p.y < FY - 0.05:
			_break(k)


func _break(k: int) -> void:
	var b: RigidBody3D = _towers[k]["body"]
	for id in _towers[k]["ids"]:
		_loose(id, b.linear_velocity)
	b.queue_free()
	_towers.remove_at(k)


# ======================= 저장 =======================
## 판 위 모양 그대로. 보상이 내려오는 중이면 빈 것을 돌려주니 앞의 저장을 쓴다 (force면 내려놓고 저장)
func save_state(force := false) -> Dictionary:
	if not _lift.is_empty() and not force:
		return {}
	while not _lift.is_empty():   # 내려오던 보상은 내려놓고 저장해요
		_move_lift(0.05)
	var ds := []
	for id in _discs:
		var d: Dictionary = _discs[id]
		if float(d["gone"]) < 0.0:
			ds.append([int(id), str(d["kind"]), d["pid"], (d["node"] as Node3D).transform])
	var tw := []
	for t in _towers:
		tw.append([(t["ids"] as Array).duplicate(), (t["body"] as Node3D).transform])
	return {"discs": ds, "towers": tw, "next": _next, "pt": pt, "plate": plate.duplicate(), "reward_i": reward_i}


func load_state(st: Dictionary) -> bool:
	if typeof(st.get("discs")) != TYPE_ARRAY:
		return false
	clear()
	running = false
	for row in st["discs"]:   # 이상한 자리(고장 난 저장)는 빼요
		if typeof(row) != TYPE_ARRAY or row.size() < 4 or typeof(row[3]) != TYPE_TRANSFORM3D:
			continue
		var t: Transform3D = row[3]
		if t.is_finite() and absf(t.origin.x) < 2.0 and absf(t.origin.z) < 2.2 and t.origin.y > 1.0 and t.origin.y < 6.5:
			_add(int(row[0]), str(row[1]), row[2], t.orthonormalized())
	for t in st.get("towers", []):
		if (t[0] as Array).all(func(id): return _discs.has(id) and _tower_of(id) == -1):
			_stand(t[0], (t[1] as Transform3D).orthonormalized())
	_next = maxi(_next, int(st.get("next", 0)))
	pt = float(st.get("pt", 0.0))
	var pl = st.get("plate")
	if pl is Dictionary and ["a", "b", "t", "T", "rest"].all(func(q): return pl.get(q) is float and is_finite(pl[q])) and pl.T > 0.1:
		plate = {a = clampf(pl.a, 0.0, 1.0), b = clampf(pl.b, 0.0, 1.0), t = clampf(pl.t, 0.0, pl.T), T = minf(pl.T, 9.0), rest = clampf(pl.rest, 0.0, 1.0)}
	else: # 예전 저장: 있던 자리에서 이어서
		var out := pt < PUSH_T / 2
		plate = {a = 0.0 if out else 1.0, b = 1.0 if out else 0.0, t = fmod(pt, PUSH_T / 2), T = PUSH_T / 2, rest = 0.0}
	reward_i = int(st.get("reward_i", 0))
	_push.position.z = _face()
	return true


## 저장된 판을 불러온다. 없거나 고장 났으면 처음 모양으로
func reload() -> void:
	if not load_state(game.s.deck) or _discs.size() < 40:
		pt = 0.0
		fresh()


# ======================= 소리 =======================
var _snd := {}
var pop := 0.0
var flash := 0.0
var party := -1.0 ## 큰 당첨이면 0~1의 색, 아니면 -1


func _fx(what: String) -> void:
	match what:
		"win": pop = 0.7
		"clack": _play("clack", -13.0, 0.25)
		"lost": _play("thud", -12.0, 0.15)
		"reward", "jackpot":
			flash = 2.4
			_play("reward", -5.0, 0.05)


func _play(n: String, db := 0.0, vary := 0.0) -> void:
	if vol <= 0.0:
		return
	if not _snd.has(n):
		var p := AudioStreamPlayer.new()
		p.stream = load("res://sounds/%s.ogg" % n)
		p.max_polyphony = 6
		add_child(p)
		_snd[n] = p
	_snd[n].volume_db = db + linear_to_db(vol)
	_snd[n].pitch_scale = 1.0 + randf_range(-vary, vary)
	_snd[n].play()


# ======================= 생김새 =======================
const CHASE := 4 ## 차례로 켜지는 전구 무리
var fading: Array = [] ## 탑 밑에서 사라지는 동전 [물체, 남은 크기]
var coins := MultiMesh.new()
var falling := MultiMesh.new() ## 공중에서 떨어지는 동전의 빛
var bulbs: Array[StandardMaterial3D] = []
var edge: StandardMaterial3D
var spout := Node3D.new()
var beam := Node3D.new()
var hook := Node3D.new()
var lamp := SpotLight3D.new()
var _chase := 0.0


func _look() -> void:
	var paint := K.tex("blue", 0.45, 0.35, 0.75, Color(1.15, 1.1, 1.05))
	var rust := K.tex("rust", 0.5, 0.5, 0.7)
	var dk := K.tex("dark", 0.6, 0.4, 0.8)
	var steel := K.tex("gray", 0.6, 0.75, 0.4)
	var bed := K.tex("gray", 0.5, 0.5, 0.55, Color(0.5, 0.5, 0.55))
	var brass := K.tex("amber", 0.8, 0.6, 0.45)
	var set_ := Node3D.new()
	add_child(set_)
	var low := FY - TRAY
	var gh := CTOP - FY
	K.box(set_, Vector3(FX * 2, 0.04, FRONT - EDGE), K.tex("wood", 0.7, 0.0, 0.8, Color(0.6, 0.55, 0.5)), Vector3(0, low - 0.02, (FRONT + EDGE) / 2)) # 받는 통
	K.box(set_, Vector3(FX * 2, TRAY, GUT_Z + HZ), bed, Vector3(0, FY - TRAY / 2, (GUT_Z - HZ) / 2))
	K.box(set_, Vector3(FI * 2, TRAY, EDGE - GUT_Z), bed, Vector3(0, FY - TRAY / 2, (GUT_Z + EDGE) / 2))
	for x in [-1, 1]:
		K.box(set_, Vector3(FX - FI, 0.02, EDGE - GUT_Z), K.flat(Color(0.01, 0.01, 0.01)), Vector3(x * (FX + FI) / 2, low, (GUT_Z + EDGE) / 2))
		K.box(set_, Vector3(FX - FI, TRAY, 0.03), brass, Vector3(x * (FX + FI) / 2, FY - TRAY / 2, EDGE)) # 옆 틈과 받는 통 사이
		K.box(set_, Vector3(CW + 0.2 - FX, TRAY + 0.42, HZ * 2), paint, Vector3(x * (FX + CW + 0.2) / 2, FY - TRAY / 2 + 0.17, 0)) # 옆 벽
		K.box(set_, Vector3(0.05, gh, HZ * 2), rust, Vector3(x * (CW + 0.12), FY + gh / 2, 0))
	K.box(set_, Vector3(CW * 2 + 0.4, TRAY + 0.1, HZ - FRONT), paint, Vector3(0, FY - TRAY / 2 - 0.05, (HZ + FRONT) / 2)) # 앞턱
	K.box(set_, Vector3(FX * 2 + 0.6, gh - PH - 0.03, 0.4), rust, Vector3(0, FY + PH + 0.03 + (gh - PH) / 2, SCRAPE - 0.2)) # 뒤 벽: 밀판은 이 밑으로 들어간다
	K.box(set_, Vector3(FX * 2, 0.05, 0.02), brass, Vector3(0, FY + PH + 0.06, SCRAPE + 0.005))
	K.box(set_, Vector3(FX * 2, 0.06, 0.06), steel, Vector3(0, DROP_Y + 0.22, DROP_Z)) # 레일
	for x in [-1, 1]: # 뒤 벽을 두른 철판
		K.box(set_, Vector3(0.1, 1.95, 0.03), dk, Vector3(x * 1.36, FY + PH + 1.1, SCRAPE + 0.005))
	K.bake(set_)
	edge = K.glow(Color(0.2, 0.55, 1.0), 1.2)
	K.box(self, Vector3(FI * 2, 0.035, 0.02), edge, Vector3(0, FY - 0.03, EDGE + 0.006))
	K.box(self, Vector3(FX * 2, 0.03, 0.03), edge, Vector3(0, FY + PH + 0.11, SCRAPE + 0.01))
	# 밀판 (앞면이 원점)
	K.box(_push, Vector3(FX * 2 - 0.02, PH - 0.02, PLEN), steel, Vector3(0, FY + PH / 2, -PLEN / 2))
	K.box(_push, Vector3(FX * 2 - 0.02, 0.05, 0.01), brass, Vector3(0, FY + PH - 0.05, 0.003))
	K.box(_push, Vector3(FX * 2 - 0.02, 0.14, 0.008), K.tex("red", 0.8, 0.5, 0.5), Vector3(0, FY + 0.1, 0.002))
	# 동전 나오는 곳: 레일을 따라 좌우로 움직인다
	add_child(spout)
	K.box(spout, Vector3(0.3, 0.2, 0.24), brass, Vector3(0, 0.2, 0))
	K.box(spout, Vector3(0.24, 0.12, 0.12), dk, Vector3(0, 0.06, 0))
	spout.add_child(beam) # 떨어질 자리
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1.0, 0.85, 0.5, 0.3)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var far := DROP_Y - FY - PH
	for b in [[Vector3(0.018, far, 0.018), -far / 2], [Vector3(0.2, 0.006, 0.2), 0.01 - far]]:
		K.box(beam, b[0], bm, Vector3(0, b[1], 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 보상을 내려놓는 갈고리
	add_child(hook)
	K.box(hook, Vector3(0.03, 2.4, 0.03), steel, Vector3(0, 1.22, 0))
	K.box(hook, Vector3(0.22, 0.04, 0.22), brass, Vector3(0, 0.02, 0))
	# 전구: 옆 벽 위와 뒤 벽 둘레
	for k in CHASE:
		bulbs.append(K.glow(Color(1.0, 0.72, 0.35), 0.4))
	for x in [-1, 1]:
		for k in 13:
			_bulb(Vector3(1.42 * x, FY + 0.4, SCRAPE + 0.14 + k * 0.24), 0.045, k)
		for k in 8:
			_bulb(Vector3(1.36 * x, FY + PH + 0.3 + k * 0.25, SCRAPE + 0.03), 0.05, 7 - k)
	for k in 10:
		_bulb(Vector3(-1.17 + k * 0.26, FY + PH + 0.22, SCRAPE + 0.02), 0.045, absi(k * 2 - 9) / 2)
	# 동전은 한 덩어리로 그린다
	var c := CylinderMesh.new()
	c.top_radius = R
	c.bottom_radius = R
	c.height = TH
	c.radial_segments = 16
	c.rings = 0
	var cm := StandardMaterial3D.new()
	cm.albedo_texture = load("res://art/coin.png")
	cm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cm.metallic = 0.3
	cm.roughness = 0.42
	cm.emission_enabled = true
	cm.emission = Color(1.0, 0.5, 0.1)
	cm.emission_energy_multiplier = 0.05
	c.material = cm
	coins.transform_format = MultiMesh.TRANSFORM_3D
	coins.mesh = c
	coins.instance_count = 640
	coins.visible_instance_count = 0
	falling.transform_format = MultiMesh.TRANSFORM_3D
	var hot := CylinderMesh.new()
	hot.top_radius = R
	hot.bottom_radius = R
	hot.height = TH
	hot.radial_segments = 14
	hot.rings = 1
	hot.material = K.glow(Color(1.0, 0.75, 0.25), 1.6)
	falling.mesh = hot
	falling.instance_count = 80
	falling.visible_instance_count = 0
	falling.custom_aabb = AABB(Vector3(-2, 1, -2.5), Vector3(4, 5, 5))
	var fi := MultiMeshInstance3D.new()
	fi.multimesh = falling
	fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fi)
	coins.custom_aabb = AABB(Vector3(-2, 1, -2.5), Vector3(4, 5, 5))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = coins
	add_child(mi)
	lamp.position = Vector3(-0.5, CTOP + 0.3, 1.5) # 앞에서 비스듬히 비추는 전등
	lamp.look_at_from_position(lamp.position, Vector3(0, FY, -0.1))
	lamp.spot_range = 7.0
	lamp.spot_angle = 48.0
	lamp.light_color = Color(1.0, 0.86, 0.66)
	lamp.light_energy = 5.0
	lamp.shadow_enabled = true
	lamp.shadow_blur = 0.6
	add_child(lamp)


func _bulb(at: Vector3, r: float, k: int) -> void:
	K.ball(self, r, bulbs[posmod(k, CHASE)], at, Vector3.ONE, 8).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _gem(k: int) -> Node3D:
	var g := K.glow(GEMS[k % GEMS.size()], 0.7)
	g.roughness = 0.1
	return K.ball(Node3D.new(), 0.19, g, Vector3.ZERO, Vector3(1, 1.05, 1), 6).get_parent()


## 동전이 든 캡슐: 위는 붉은 뚜껑, 아래는 비쳐 보인다
func _capsule() -> Node3D:
	var n := Node3D.new()
	for k in 2:
		var h := SphereMesh.new()
		h.radius = 0.18
		h.height = 0.17
		h.is_hemisphere = true
		h.radial_segments = 14
		h.rings = 5
		K.mesh(n, h, K.flat(Color(0.75, 0.1, 0.07), 0.1, 0.25) if k == 0 else K.glass(Color(0.8, 0.92, 1.0, 0.3)), Vector3.ZERO, Vector3(180 * k, 0, 0))
	for k in 4:
		var c := K.mesh(n, coins.mesh, null, Vector3(sin(k * 1.9) * 0.06, -0.09 + k * 0.026, cos(k * 1.9) * 0.06), Vector3(28 * sin(k * 2.7), 0, 0))
		c.scale = Vector3.ONE * 0.62
	return n


func _process(dt: float) -> void:
	if game == null:
		return
	spout.position = Vector3(drop_x(), DROP_Y, DROP_Z)
	beam.visible = game.pusher.live
	hook.visible = not _lift.is_empty()
	if hook.visible:
		var id: int = _lift.ids[-1]
		var up: float = _lift.off[-1].y + (TH if _lift.tower else 0.2) if _discs.has(id) else 0.4
		hook.position = Vector3(_lift.x, _lift.y + up, _lift.z)
	var n := 0
	var f_ := 0
	for d in _discs.values():
		if d.kind == "coin" and n < 640:
			coins.set_instance_transform(n, d.node.transform)
			n += 1
			if f_ < 80 and d.node.position.y > FY + 0.6: # 떨어지는 동전은 환하게 빛난다
				falling.set_instance_transform(f_, d.node.transform.scaled_local(Vector3.ONE * 1.25))
				f_ += 1
	falling.visible_instance_count = f_
	for i in range(fading.size() - 1, -1, -1): # 탑이 설 자리의 동전은 작아지며 사라진다
		var f: Array = fading[i]
		f[1] -= dt * 4.5
		if f[1] <= 0.05:
			f[0].queue_free()
			fading.remove_at(i)
		elif n < 640 and f[0].get_child_count() == 1:
			coins.set_instance_transform(n, f[0].transform.scaled_local(Vector3.ONE * f[1]))
			n += 1
	coins.visible_instance_count = n
	flash = maxf(flash - dt, 0.0)
	pop = maxf(pop - dt, 0.0)
	var live: bool = game.pusher.live
	var up := clampf(pop / 0.7, 0.0, 1.0)
	_chase += dt * (9.0 if flash > 0 else 6.0 if live else 1.2)
	for k in CHASE: # 한 무리씩 차례로 켜지고 꼬리가 남는다
		bulbs[k].emission = Color(1.0, 0.72, 0.35) if party < 0 else Color.from_hsv(fposmod(party + float(k) / CHASE, 1.0), 0.8, 1.0)
		var on := clampf(1.0 - fposmod(_chase - k, float(CHASE)) / 2.0, 0.0, 1.0)
		bulbs[k].emission_energy_multiplier = (0.1 + 2.2 * maxf(on, up * 0.7)) * (1.6 if flash > 0 else 1.0 if live else 0.35)
	edge.emission_energy_multiplier = (0.6 if not live else 1.2) + up * 1.2 + (1.5 if flash > 0 else 0.0)
	lamp.light_energy = 5.0 + (2.0 if flash > 0 else up)
