extends RefCounted
## 기계 쌓기 시험판의 규칙: 슬롯 -> 구슬 -> 동전 -> 토큰 -> 공짜 슬롯.
## 본 게임(scripts/game.gd)의 돈, 저장과는 이어지지 않는다. 그림과 확률만 같은 것을 쓴다.

const D := preload("res://scripts/data.gd")
const G := preload("res://scripts/game.gd")

signal sfx(id: String)
signal pour(x: float, free: bool) ## 구슬 칸에서 동전 하나가 떨어진다
signal landed(cell: int, n: int)

const BET := 10
const START := 1000
## 그림 셋이 맞으면 나오는 구슬 수: 별, 7, 돼지, 클로버, 종, 체리
const BALLS: Array[int] = [5, 5, 2, 1, 1, 0]
const CHERRY_BALL := 1
## 구슬 값어치만큼 줄인 상금 (건 돈의 몇 배). 체리는 구슬을 주면 0배
const PAY: Array[float] = [144.0, 44.0, 17.5, 3.7, 0.7, 1.0]
const CELLS: Array[int] = [7, 2, 1, 0, 1, 2, 7]
const ROWS := 6
const CELL_W := 0.32 ## 칸 너비. 양 끝 칸도 동전 밀기 판 안에 들어온다
const T_IN := 0.45
const T_ROW := 0.27
const T_ALL := T_IN + T_ROW * ROWS + 0.12
const TOKEN := 1.0 / 20.0 ## 동전 하나에 토큰이 섞일 확률
const PRIZE := 30 ## 동전이 이만큼 떨어질 때마다 탑, 캡슐, 보석 (본 게임과 같다)
const LIFT := 2.6 ## 승강기가 올라가는 시간

var cash := START
var cherry := true
var auto := false
var strips: Array = D.strips(0, 0)
var spin := {}
var at: Array = [0, 0, 0]
var won_lines: Array = []
var free_q := 0
var miss := 0.0
var balls: Array = [] ## 떨어지는 구슬 {path, t, free}. t가 0보다 작으면 줄 서는 중
var coins: Array = [] ## 칸에서 나올 동전 {t, x, free}
var lifts: Array = [] ## 올라가는 토큰 {t, x}
var fed := 0
var pusher := {q = 0, live = false, full = false, prize = 0} ## 동전 밀기가 읽는 상태
var last := 0 ## 전광판: 방금 딴 돈
var last_t := 0.0
var log := {}


func _init() -> void:
	clear_log()


func clear_log() -> void:
	log = {spins = 0, free = 0, paid = 0, slot = 0, push = 0, balls = 0, coins = 0, tokens = 0, test = 0, given = 0, lost = 0, lost_token = 0}


func pace() -> float:
	return 1.0


func pull() -> bool:
	if not spin.is_empty() or free_q > 0 or cash < BET:
		return false
	cash -= BET
	log.paid += BET
	log.spins += 1
	_start(false)
	return true


func _start(free: bool) -> void:
	at = range(3).map(func(_i): return randi() % D.REEL_LEN)
	if not free and miss >= D.GAUGE.slot: # 꽝 게이지: 본 게임처럼 돼지 한 줄
		miss = 0.0
		at = G.slot_line(strips, D.PIG)
	won_lines = []
	spin = {st = strips, at = at, t = 0.0, stop = 0, ends = [0.8, 1.2, 1.7], end = 1.85, free = free}
	sfx.emit("spin")


## 맞은 줄마다 [상금 배수, 구슬 수]를 더한다
func prize_of(a: Array) -> Dictionary:
	var r: Dictionary = G.slot_eval(strips, a)
	var m := 0.0
	var n := 0
	for i in r.hit:
		var q: int = strips[0][posmod(a[0] + D.LINES[i][0] - 1, D.REEL_LEN)]
		if q == 5 and cherry:
			n += CHERRY_BALL
		else:
			m += PAY[q]
			n += BALLS[q]
	return {m = m, n = n, hit = r.hit}


func drop_balls(n: int, free := false) -> void:
	var wait := 0.0
	for b in balls: # 앞에 줄 선 구슬 뒤에 선다
		wait = maxf(wait, -b.t + 0.22)
	for i in n:
		balls.append({path = range(ROWS).map(func(_k): return randi() % 2), t = -wait - i * 0.22, free = free, hit = 0})
	log.balls += n


func test_balls(n: int) -> void:
	log.test += n
	drop_balls(n)


func busy() -> bool:
	return not (balls.is_empty() and coins.is_empty() and lifts.is_empty() and spin.is_empty() and free_q == 0)


func gain(n: int, from: String) -> void:
	if n <= 0:
		return
	cash += n
	log[from] += n
	last = n + (last if last_t > 0 else 0)
	last_t = 2.5


func step(dt: float) -> void:
	last_t = maxf(0.0, last_t - dt)
	_slot(dt)
	for i in range(balls.size() - 1, -1, -1):
		var b: Dictionary = balls[i]
		b.t += dt
		var row := int(floorf((b.t - T_IN) / T_ROW)) + 1
		if b.t > T_IN and row > b.hit and b.hit < ROWS:
			b.hit += 1
			sfx.emit("peg")
		if b.t >= T_ALL:
			balls.remove_at(i)
			_land(b)
	for i in range(coins.size() - 1, -1, -1):
		var c: Dictionary = coins[i]
		c.t -= dt
		if c.t <= 0.0 and not pusher.full: # 판이 꽉 차면 칸에서 기다린다
			coins.remove_at(i)
			fed += 1
			log.coins += 1
			if fed >= PRIZE:
				fed = 0
				pusher.prize += 1
			pour.emit(c.x, c.free)
	for i in range(lifts.size() - 1, -1, -1):
		lifts[i].t += dt
		if lifts[i].t >= LIFT:
			lifts.remove_at(i)
			free_q += 1
			sfx.emit("up")


func _land(b: Dictionary) -> void:
	var k: int = b.path.count(1)
	var n := CELLS[k]
	var x := (k - ROWS / 2.0) * CELL_W
	for i in n:
		coins.append({t = 0.05 + i * 0.11, x = x + randf_range(-0.04, 0.04), free = b.free})
	landed.emit(k, n)
	sfx.emit("big" if n >= 7 else "coin" if n else "blank")


func _slot(dt: float) -> void:
	if spin.is_empty():
		if free_q > 0:
			free_q -= 1
			log.free += 1
			_start(true)
		elif auto:
			pull()
		return
	spin.t += dt
	var stop: int = spin.ends.filter(func(e): return spin.t >= e).size()
	if stop > spin.stop:
		spin.stop = stop
		sfx.emit("stop")
	if spin.t < spin.end:
		return
	var free: bool = spin.free
	spin = {}
	var r := prize_of(at)
	won_lines = r.hit
	if r.hit.is_empty():
		if not free:
			miss += 1.0
		return
	sfx.emit("jack" if r.m >= 10 else "hit")
	gain(roundi(r.m * BET), "slot")
	if r.n:
		drop_balls(r.n, free)


## 동전 밀기에서 앞으로 떨어진 것 (동전 몇 개어치)
func coins_fell(n: int) -> void:
	gain(n * BET, "push")


func token_won(x: float) -> void:
	log.tokens += 1
	lifts.append({t = 0.0, x = x})
	sfx.emit("up")
