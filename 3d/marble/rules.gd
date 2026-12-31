extends RefCounted
## 구슬 배수 -> 코인푸셔 시험판의 규칙. 돈은 코인푸셔 앞으로 떨어진 동전에서만 나온다.
## 본 게임의 돈, 저장과는 이어지지 않는다.

signal sfx(id: String)
signal pour(x: float, free: bool)
signal landed(cell: int, n: int)
signal won(tier: int) ## 이어서 떨어진 동전이 많아져 효과가 한 단계 올랐다

const BET := 20
const COIN := 10
const START := 1000
const CELLS: Array[int] = [4, 2, 2, 2, 1, 1, 1] ## 칸마다 나오는 동전 수. 순서는 구슬마다 섞는다
const ROWS := 10
const CELL_W := 0.32
const TUBE_T := 6.0 ## 관이 한 번 갔다 오는 시간
const T_IN := 0.3
const T_ROW := 0.22
const T_ALL := T_IN + T_ROW * ROWS + 0.12
const T_MIX := 0.45 ## 칸을 섞는 시간
const T_REST := 0.35 ## 동전이 다 나온 뒤 섞기까지
const PRIZE := 30
const TIER: Array[int] = [1, 3, 7, 14] ## 이어서 떨어진 동전 수에 따른 효과 단계
const JOIN := 1.1 ## 이 시간 안에 또 떨어지면 이어진 것으로 친다

var cash := START
var order: Array = CELLS.duplicate()
var tube_t := 0.0
var balls: Array = [] ## {x, c, path, t, hit}
var coins: Array = [] ## 칸에서 나올 동전 {t, x, free}
var pusher := {q = 0, live = false, full = false, prize = 0}
var fed := 0
var waiting := 0 ## 연속으로 떨어뜨릴 구슬
var _gap := 0.0
var rest := 0.0
var mix := 0.0 ## 섞는 중이면 0보다 크다
var run := 0 ## 이어서 떨어진 동전
var run_t := 0.0
var tier := -1
var log := {}


func _init() -> void:
	order.shuffle()
	clear_log()


func clear_log() -> void:
	log = {drops = 0, test = 0, paid = 0, push = 0, coins = 0, lost = 0, fours = 0}


func pace() -> float:
	return 1.0


## 관 끝의 좌우 자리. 같은 빠르기로 오가고 양 끝에서만 부드럽게 돈다
func tube_x() -> float:
	var u := fposmod(tube_t / TUBE_T, 1.0)
	var tri := 1.0 - 4.0 * absf(u - 0.5) # -1에서 1
	return sin(tri * 1.25) / sin(1.25) * CELL_W * 3.0


func ready_() -> bool:
	return balls.is_empty() and coins.is_empty() and waiting == 0 and mix <= 0.0 and rest <= 0.0


func drop() -> bool:
	if not ready_() or cash < BET:
		return false
	cash -= BET
	log.paid += BET
	log.drops += 1
	_ball()
	return true


func test_drop(n: int) -> void:
	if ready_():
		log.test += n
		waiting = n
		_gap = 0.0


func _ball() -> void:
	var x := tube_x()
	balls.append({x = x, c = clampi(roundi(x / CELL_W) + 3, 0, 6), path = _path(clampi(roundi(x / CELL_W) + 3, 0, 6)), t = 0.0, hit = 0})
	sfx.emit("buy")


## 지나갈 자리들 (반 칸 단위, 0은 맨 왼쪽 칸 가운데). 못마다 왼쪽과 오른쪽이 반반이고 벽에서는 안쪽으로 튄다
func _path(c: int) -> Array:
	var at := c * 2
	var out := [at]
	for r in ROWS:
		at += 1 if at == 0 else -1 if at == 12 else [-1, 1].pick_random()
		out.append(at)
	return out


func step(dt: float) -> void:
	tube_t += dt
	if waiting > 0:
		_gap -= dt
		if _gap <= 0.0:
			_gap = 0.34
			waiting -= 1
			_ball()
	for i in range(balls.size() - 1, -1, -1):
		var b: Dictionary = balls[i]
		b.t += dt
		if b.hit < ROWS and b.t >= T_IN + b.hit * T_ROW:
			b.hit += 1
			sfx.emit("peg")
		if b.t >= T_ALL:
			balls.remove_at(i)
			_land(b.path[ROWS] / 2)
	for i in range(coins.size() - 1, -1, -1):
		var c: Dictionary = coins[i]
		c.t -= dt
		if c.t <= 0.0 and not pusher.full:
			coins.remove_at(i)
			fed += 1
			log.coins += 1
			if fed >= PRIZE:
				fed = 0
				pusher.prize += 1
			pour.emit(c.x, false)
	if mix > 0.0:
		mix -= dt
	elif rest > 0.0 and balls.is_empty() and coins.is_empty() and waiting == 0:
		rest -= dt
		if rest <= 0.0: # 다 떨어진 뒤에만 섞는다
			order.shuffle()
			mix = T_MIX
			sfx.emit("spin")
	run_t -= dt
	if run_t <= 0.0:
		run = 0
		tier = -1


func _land(k: int) -> void:
	var n: int = order[k]
	if n >= 4:
		log.fours += 1
	for i in n:
		coins.append({t = 0.05 + i * 0.11, x = (k - 3) * CELL_W + randf_range(-0.04, 0.04), free = false})
	rest = T_REST
	landed.emit(k, n)
	sfx.emit("big" if n >= 4 else "coin")


## 앞으로 떨어진 것 (동전 몇 개어치)
func coins_fell(n: int) -> void:
	cash += n * COIN
	log.push += n * COIN
	run += n
	run_t = JOIN
	var up: int = TIER.filter(func(k): return run >= k).size() - 1
	if up > tier:
		tier = up
		won.emit(up)
