extends RefCounted
## 게임 규칙. 그림과 소리는 모르고, 일어난 일을 signal로 알려 준다.

const D := preload("res://scripts/data.gd")
const Cards := preload("res://scripts/cards.gd")

signal sfx(name: String)
signal said(text: String, seconds: float)
signal popped(text: String, where: String, good: bool)
signal spilled(m: String, v: float, ratio: float) ## 기계에서 돈이 바닥으로 쏟아짐. ratio는 건 돈의 몇 배인지
signal linked(n: int) ## 슬롯 당첨의 보너스 동전 n개가 동전 밀기로 떠남
signal pulled ## 슬롯이 한 판 돌기 시작함
signal earned(where: String, v: float) ## 돈더미로 바로 들어온 돈
signal boomed(flash: float, shake: float)
signal ticket_changed ## 테이블 위 복권이 바뀜
signal pile_changed
signal sold(list: Array, v: float) ## 복권을 판매기에 넣음 (여러 장이면 묶음)
signal cur_sold ## 테이블 위의 복권을 그대로 팖. 바로 뒤에 sold가 온다
signal game_opened(i: int)
signal item_ready
signal shelf_changed
signal bought(id: String)
signal unlocked(i: int) ## 탈출문의 자물쇠 하나를 풂
signal piped(m: String, t: float) ## 동전이 관을 타고 기계로 떠남. t초 뒤에 들어간다
signal died ## 빚이 한도를 넘음
signal broke ## 돈이 다 떨어져 대출이 필요함
signal escaped ## 마지막 자물쇠를 풂
signal grown(m: String, n: int) ## 복권의 강화 칸에서 나와 그 기계의 상금이 커짐
signal ate(id: String)
signal fainted(why: String, lost: float)

var s := {} ## 저장되는 상태

## 저장되지 않는 진행 중 상태
var feed_t := 0.0
var turn := 0
var reel: Array = [4, 0, 18] ## 릴마다 가운데 줄에 멈춘 칸
var won_lines: Array = [] ## 방금 맞은 줄 (D.LINES의 번호)
var spin := {}
var slot_q := []
var balls: Array[Dictionary] = []
var lit := {k = 0, t = 0.0}
var wheel := {}
var wheel_q := []
var wheel_a := 0.0 ## 룰렛 판의 각도
var ball_a := 0.0 ## 구슬의 각도
var last_num := -1
## 동전 밀기: 떨어뜨릴 동전, 내려올 보상, 도는 중인지, 꽉 찼는지, 방금 떨어진 동전 수. 물리는 pusher.gd가 맡는다
var link: Array[Dictionary] = [] ## 슬롯에서 동전 밀기로 굴러가는 보너스 동전 묶음: {n 개수, i 닿은 수, p 건 돈, t 지난 시간, gap 사이}
var rig := -1 ## 시험 모드: 다음 슬롯 판에 나올 그림
var pusher := {q = 0, rain = 0, prize = 0, live = false, full = false, won = 0, t = 0.0}
var push_wait := 0.0
var cap := {}
var hold_pile := false ## 더미의 복권을 손으로 끄는 동안 자동 판매를 멈춘다
var grip := false ## 마우스를 누른 채 복권을 긁거나 끄는 중
var my_hand := false ## 사람이 복권을 긁거나 옮기는 중. 쥐가 비켜 준다
var scratcher: Callable ## 긁는 기계가 한 칸을 긁는 방법. 화면이 있으면 은박도 함께 벗긴다
var hand := [] ## 더미에서 집어 손에 들고 있는 복권
var mech := {i = -1, t = 0.0} ## 긁는 기계: i번 칸을 긁는 중. -1이면 쉰다
var rat := {} ## 복권을 나르는 쥐 {t 0~1, cards}. 비었으면 쉰다
var tidy := 0.0
var slot_rest := 0.0 ## 슬롯이 멈춘 뒤 다음 판까지 남은 시간
var cranes: Array[Dictionary] = [{x = 0.0, dir = 1.0}, {x = 0.35, dir = 1.0}, {x = 0.7, dir = 1.0}] ## 줄마다 크레인의 위치 0~1
var quick := false ## 시험용: 동전 밀기를 평균값으로 빠르게 계산
var quick_rtp := 1.19
var quick_rain := 0.85 ## 보너스 동전 하나의 평균 (진짜 물리, 게이지 보상이 없어서 직접 넣을 때보다 낮다)
var quick_t := 0.0
var pipe: Array[Dictionary] = [] ## 관 속을 굴러가는 돈: {m, p, t}
var stuck_t := 0.0
var lack := 0.0 ## 돈이 떨어진 채로 지난 시간
var dark := 0.0 ## 기절해 있는 남은 시간. 그동안 게임이 멈춘다
var was_hungry := false
var quiet := {} ## 자동으로 넣은 판은 소리를 줄인다


func _init() -> void:
	scratcher = open_game
	reset()


static func fresh() -> Dictionary:
	return {
		v = 4, cash = D.START, floor = 0.0, t = 0.0, locks = 0, lock_t = [],
		lv = {brush = 0, size = 0, band = 0, broom = 0, rat = 0, scratch = 0, crane = 0, sorter = 0, feed = 0, pins = 0, s_swap = 0, s_wild = 0, s_hold = 0, s_combo = 0, s_devil = 0},
		boost = {push = 0, plinko = 0, wheel = 0, slot = 0}, sz = 0, many = 1, seen = 0, send = {push = 0, plinko = 0, wheel = 0, slot = 0}, owe = {}, rem = 0.0,
		coin_v = 10.0, gift = 0, stored = false, push_in = 0.0, debt = 0, dead = false, loans = 0, loan_n = 0, borrowed = 0, out = false, loose = [],
		n = {push = 0, plinko = 0, wheel = 0, slot = 0}, first = {push = 0.0, plinko = 0.0, wheel = 0.0, slot = 0.0},
		gauge = {push = 0.0, plinko = 0.0, wheel = 0.0, slot = 0.0},
		share = {push = 10, plinko = 0, wheel = 0, slot = 20}, pot = {push = 0.0, plinko = 0.0, wheel = 0.0, slot = 0.0}, heap = [int(D.START) / D.MONEY[0], 0, 0, 0, 0], mech_on = true,
		q = [], cur = {}, pile = [], made = 0,
		plays = 0, sold = 0, best = 0.0, deco = [], deck = {}, hold_n = 0, devil = 0, wager = Array(D.RED), risk = 1, item = {},
		full = 80.0, bag = [], fx = {}, ate = [], meals = 0, faints = 0,
	}


func reset() -> void:
	s = fresh()
	feed_t = 0.0
	spin = {}
	slot_q = []
	wheel_q = []
	won_lines = []
	wheel = {}
	cap = {}
	mech = {i = -1, t = 0.0}
	rat = {}
	slot_rest = 0.0
	pipe = []
	lack = 0.0
	stuck_t = 0.0
	my_hand = false
	grip = false
	balls = []
	link = []
	rig = -1
	pusher = {q = 0, rain = 0, prize = 0, live = false, full = false, won = 0, t = 0.0}
	hold_pile = false
	hand = []
	push_wait = 0.0
	dark = 0.0
	was_hungry = false
	ticket_changed.emit()
	pile_changed.emit()
	shelf_changed.emit()


# ───────── 계산 ─────────
## k 모양을 지금 걸 수 있는지. 전 재산은 못 걸게 가진 돈의 20분의 1까지만 된다. 동전은 언제나 된다
func can_bet(k: int) -> bool:
	return k == 0 or D.MONEY[k] <= s.cash * D.BET_CAP


## 지금 걸 수 있는 가장 큰 모양
func top_kind() -> int:
	var k := D.MONEY.size() - 1
	while not can_bet(k):
		k -= 1
	return k


func price() -> int:
	return D.MONEY[top_kind()]


# ───────── 돈더미 ─────────
static func total(have: Array) -> int:
	var n := 0
	for k in have.size():
		n += have[k] * D.MONEY[k]
	return n


## 돈더미의 합을 n원에 맞춘다. 가진 모양은 되도록 그대로 두고, 모자란 만큼만 얹거나 덜어 낸다
static func fit(have: Array, n: int) -> void:
	var d := n - total(have)
	for k in range(D.MONEY.size() - 1, -1, -1):
		if d >= D.MONEY[k] and (k == 0 or D.MONEY[k] * 10 < n): # 가진 돈에 비해 너무 큰 모양으로는 받지 않는다
			have[k] += d / D.MONEY[k]
			d %= D.MONEY[k]
	while d <= -D.MONEY[0]:
		var k := D.MONEY.size() - 1
		while k >= 0 and (have[k] == 0 or D.MONEY[k] > -d):
			k -= 1
		if k >= 0:
			var c := mini(have[k], -d / D.MONEY[k])
			have[k] -= c
			d += c * D.MONEY[k]
		else: # 거스름돈: 가장 작은 큰돈 하나를 헐어 작은 돈 열 개로
			k = 1
			while have[k] == 0:
				k += 1
			have[k] -= 1
			have[k - 1] += 10


## 돈더미를 가진 돈에 맞춘다. 분류 기계가 있으면 넘치는 작은 돈은 큰돈으로, 모자란 작은 돈은 큰돈을 헐어 채운다
func even_heap() -> void:
	var n := int(s.cash)
	if total(s.heap) != n:
		fit(s.heap, n)
	elif not s.lv.sorter:
		return
	if s.lv.sorter:
		var last: int = s.heap.size() - 1
		for k in last:
			if s.heap[k] >= D.KEEP + 10:
				var c: int = (s.heap[k] - D.KEEP) / 10
				s.heap[k] -= c * 10
				s.heap[k + 1] += c
		for k in range(last, 0, -1):
			if s.heap[k - 1] < 10 and s.heap[k] > 1:
				s.heap[k] -= 1
				s.heap[k - 1] += 10


## 손으로 돈 바꾸기. up이면 k 모양 열 개를 큰돈 하나로, 아니면 하나를 작은 돈 열 개로. all이면 되는 만큼 모두
func change(k: int, up: bool, all := false) -> bool:
	even_heap()
	var c: int = s.heap[k] / 10 if up else s.heap[k]
	var to := k + 1 if up else k - 1
	if c < 1 or to < 0 or to >= s.heap.size():
		sfx.emit("no")
		return false
	if not all:
		c = 1
	s.heap[k] -= c * (10 if up else 1)
	s.heap[to] += c * (1 if up else 10)
	sfx.emit("coin")
	return true


## k 모양이 적어도 하나는 있게 다른 돈을 바꾼다 (손 대신 하기와 시험용)
func make(k: int) -> void:
	even_heap()
	var c := mini(10, int(s.cash) / D.MONEY[k])
	if s.heap[k] == 0 and c > 0:
		fit(s.heap, int(s.cash) - c * D.MONEY[k])
		s.heap[k] += c


## 가장 작은 돈으로 나누어떨어지지 않는 끝전은 다음에 받을 돈에 보탠다
func whole(v: float) -> float:
	v += s.rem
	s.rem = fposmod(v, D.MONEY[0])
	return v - s.rem


## 몫을 떼되 끝전은 이름마다 모아 두었다가 다음에 뗀다
func part(k: String, v: float, most: float) -> float:
	var a: float = s.owe.get(k, 0.0) + v
	var b := floorf(minf(a, most) / D.MONEY[0] + 0.0001) * D.MONEY[0]
	s.owe[k] = minf(a - b, D.MONEY[0] * 2.0)
	return b


## 고른 복권 한 장 값. 사람이 바꿀 때까지 그대로다
func size() -> int:
	return D.SIZE[mini(s.sz, s.lv.size)]


## 한 번에 살 장수. s.many가 0이면 살 수 있는 만큼 모두
func many() -> int:
	return s.many if s.many > 0 else maxi(1, int(s.cash / size()))


## 산 뒤에 아직 테이블에 놓지 않은 복권 수
func waiting() -> int:
	return s.q.reduce(func(a, b): return a + b.c, 0)


func set_size(i: int) -> void:
	s.sz = clampi(i, 0, s.lv.size)
	sfx.emit("buy")


## 탈출문의 자물쇠를 풀어서 열린 기계인지
func opened(m: String) -> bool:
	return s.locks >= D.OPEN_AT[m]


func open_machines() -> Array:
	return D.PLAY.filter(opened)


## 다음 자물쇠 값. 다 풀었으면 -1
func lock_cost() -> int:
	return D.LOCKS[s.locks] if s.locks < D.LOCKS.size() else -1


func unlock() -> bool:
	var c := lock_cost()
	if s.debt > 0:
		_say("빌린 돈 %s을 다 갚아야 자물쇠를 풀 수 있어요" % D.won(s.debt))
		sfx.emit("no")
		return false
	if c < 0 or s.cash < c:
		if c > 0:
			_say("아직 %s이 모자라요" % D.won(c - s.cash))
		sfx.emit("no")
		return false
	s.cash -= c
	s.locks += 1
	s.lock_t.append(s.t)
	sfx.emit("jack")
	boomed.emit(1.0, 0.4)
	if s.locks == D.LOCKS.size():
		s.out = true
		escaped.emit()
	else:
		if s.locks == 1:
			s.gift = D.GIFT
		unlocked.emit(s.locks)
	return true


func cost(u: Dictionary) -> int:
	return u.cost[s.lv[u.id]] if s.lv[u.id] < u.cost.size() else -1


## 구슬 판의 지금 배수
func way() -> Dictionary:
	return D.PIN[s.lv.pins] if s.lv.pins < 3 else D.RISK[s.risk if s.lv.pins > 3 else 1]


func strips() -> Array:
	return D.strips(s.lv.s_swap, s.lv.s_wild)


## 강화 칸으로 키운 상금: 1.0에서 시작. s.boost는 더해진 퍼센트
func bonus(m: String) -> float:
	return 1.0 + s.boost.get(m, 0) / 100.0


func ticket_done(t: Dictionary = s.cur) -> bool:
	return not t.is_empty() and not t.open.has(false) and t.upo


## 긁는 기계가 다음에 긁을 칸. 돈이 정해졌으면 강화 칸만 보고, 더 긁을 것이 없으면 -1
func next_cell() -> int:
	if s.cur.is_empty():
		return -1
	if not ended() and not (s.cur.k == "dodge" and Cards.safe(s.cur) >= D.DODGE_STOP): # 꽝 피하기는 정해 둔 데서 멈춘다
		return s.cur.open.find(false)
	return -1 if s.cur.upo else Cards.UP


## 더 긁어도 돈이 달라지지 않는지 (당첨이 나왔거나, 꽝이거나, 다 긁었거나)
func ended(t: Dictionary = s.cur) -> bool:
	return not t.is_empty() and Cards.ended(t)


## 팔 수 있는지. 꽝 피하기는 한 칸이라도 피했으면 언제든 멈추고 팔 수 있다
func sellable(t: Dictionary = s.cur) -> bool:
	return ended(t) or (not t.is_empty() and t.k == "dodge" and Cards.safe(t) > 0)


func ticket_value(t: Dictionary) -> float:
	return Cards.value(t)


func _say(text: String, seconds := 3.5) -> void:
	said.emit(text, seconds)


# ───────── 복권 (종류마다 다른 규칙은 cards.gd) ─────────
## 강화 칸: 돈 당첨과 상관없이 따로 뽑는다. 열린 기계 가운데 하나가 나온다
func _roll_up(k: String) -> String:
	return open_machines().pick_random() if randf() < D.UP_CHANCE[k] else ""


## 강화가 나왔을 때 몇 퍼센트 커지는지. have는 그 기계에 이미 쌓인 강화
static func roll_size(k: String, have := 0) -> int:
	var w: Array = D.UP_SIZE[k]
	for q in D.UP_LATER:
		if have >= q[0]:
			w = q[1]
			break
	var x := randi() % int(w.reduce(func(a, b): return a + b))
	for i in w.size():
		x -= w[i]
		if x < 0:
			return i + 1
	return 1


## 복권 사기. n장을 한 번에, i는 종류의 번호. 돈이 모자라면 하나도 사지 않는다
func buy(n := many(), i: int = mini(s.sz, s.lv.size)) -> bool:
	var k := D.KINDS[i]
	var p := D.SIZE[i]
	if s.cash < p * n:
		_say("돈이 모자라요. %s은 %s이에요%s" % ["한 장" if n == 1 else D.comma(n) + "장", D.won(p * n), "\n초록 기계의 화면을 누르면 더 싼 복권을 고를 수 있어요" if i > 0 or n > 1 else ""])
	else:
		s.cash -= p * n
		s.made += n
		if not s.q.is_empty() and s.q[-1].k == k and s.q[-1].p == p: # 같은 복권은 한 묶음으로 세어 둔다
			s.q[-1].c += n
		else:
			s.q.append({k = k, p = p, c = n})
		next_ticket()
		sfx.emit("buy")
		return true
	sfx.emit("no")
	return false


## 사 둔 묶음에서 한 장을 꺼내 테이블에 놓는다. 결과는 이때 뽑는다
func _deal() -> void:
	var b: Dictionary = s.q[0]
	b.c -= 1
	if b.c <= 0:
		s.q.pop_front()
	if b.has("t"): # 옛 저장본에서 온 복권
		s.cur = b.t
		return
	var open := []
	open.resize(Cards.cells(b.k))
	open.fill(false)
	var up := _roll_up(b.k)
	s.cur = {k = b.k, p = b.p, no = s.made - waiting(), open = open, games = Cards.make(b.k, b.p), up = up, upn = roll_size(b.k, s.boost.get(up, 0)), upo = false}


## 팔 수 있는 복권은 옆에 쌓고 다음 복권을 놓는다
func next_ticket() -> void:
	if ended() and s.cur.upo and not s.q.is_empty():
		stack_ticket()
		return
	if s.cur.is_empty() and not s.q.is_empty():
		_deal()
	ticket_changed.emit()


func stack_ticket() -> void:
	if not sellable():
		return
	_grow(s.cur)
	s.pile.append(s.cur)
	s.cur = {}
	sfx.emit("paper")
	pile_changed.emit()
	next_ticket()


func open_game(i: int) -> void:
	var t: Dictionary = s.cur
	if t.is_empty() or (t.upo if i == Cards.UP else t.open[i]):
		return
	if i == Cards.UP:
		t.upo = true
		if t.up == "":
			sfx.emit("blank")
		_grow(t)
		return
	var was := Cards.ended(t)
	var had := Cards.value(t)
	t.open[i] = true
	if t.k == "dodge" and not was: # 끝난 뒤에 열리는 칸은 보여 주기만 한다
		if t.games[i].bad:
			t.bust = true
		else:
			t.safe = t.get("safe", 0) + 1
	game_opened.emit(i)
	var v := Cards.value(t)
	if v > had:
		var m: float = v / t.p
		sfx.emit("jack" if m >= 50 else "big" if m >= 5 else "hit")
		popped.emit("+" + D.won(v), "ticket", true)
		if m >= 50:
			boomed.emit(1.0, 0.5)
	else:
		sfx.emit("no" if t.get("bust", false) and not was else "blank")


## 강화 칸에서 나온 기계를 키운다. 안 긁고 팔거나 쌓아도 잃지 않는다
func _grow(t: Dictionary) -> void:
	if t.get("got", false):
		return
	t.got = true
	var m: String = t.up
	if not s.boost.has(m):
		return
	var n := int(t.get("upn", 5)) # 0.14판까지 산 복권은 5%
	s.boost[m] += n
	sfx.emit("up")
	if n >= 5:
		sfx.emit("big")
		boomed.emit(0.35, 0.12)
	_say("강화 +%d%%! %s 상금이 모두 +%d%%가 됐어요" % [n, D.M[m].n, s.boost[m]], 5)
	grown.emit(m, n)


## 긁은 복권을 판매기에 넣는다. 여러 장이면 한 묶음으로 판다
func sell(list: Array) -> void:
	if list.is_empty():
		return
	var v := 0.0
	for t in list:
		v += ticket_value(t)
	s.sold += list.size()
	s.floor += v # 돈은 바닥에 쏟아진다. 구석으로 쓸어 모아야 내 돈이 된다
	sold.emit(list, v)
	pile_changed.emit()


## 더미에서 복권을 집는다. 고무줄이 있으면 더미를 통째로 집는다
func grab() -> void:
	if not hand.is_empty() or s.pile.is_empty():
		return
	if s.lv.band:
		hand = s.pile
		s.pile = []
	else:
		hand = [s.pile.pop_back()]
	hold_pile = true
	pile_changed.emit()


## 손에 든 복권을 판매기에 넣거나(sell_it) 더미에 되돌린다
func let_go(sell_it: bool) -> void:
	var list := hand
	hand = []
	hold_pile = false
	if sell_it:
		sell(list)
	else:
		s.pile.append_array(list)
		pile_changed.emit()


func sell_current() -> void:
	if not sellable():
		return
	_grow(s.cur)
	var t: Dictionary = s.cur
	s.cur = {}
	cur_sold.emit()
	sell([t])
	next_ticket()


func sell_top() -> void:
	grab()
	let_go(true)


# ───────── 돈 ─────────
## 바닥에서 모은 돈을 받는다. k는 그 돈의 모양. 빚이 있으면 조금 떼어 갚고, 분배기가 있으면 비율대로 나눈다
func collect(v: float, k := -1) -> void:
	v = minf(v, s.floor)
	if v <= 0:
		return
	s.floor -= v
	v = _repay(v)
	var w := v
	for m in s.share:
		if sharing(m):
			var a := part(m, v * s.share[m] / 100.0, minf(w, maxf(0.0, pot_max(m) - s.pot[m]))) # 칸이 차면 나머지는 내 돈으로
			s.pot[m] += a
			w -= a
	even_heap()
	s.cash += w
	if k >= 0 and w >= D.MONEY[k]: # 온 모양 그대로 쌓인다
		s.heap[k] += 1
	even_heap()


## 번 돈에서 빚을 조금 갚고 남은 돈을 돌려준다
func _repay(v: float) -> float:
	if s.debt <= 0:
		return v
	var a := mini(s.debt, int(part("debt", v * D.LOAN_CUT, v)))
	pay_debt(a)
	return v - a


func pay_debt(a: int) -> void:
	s.debt -= a
	if s.debt <= 0:
		s.debt = 0
		s.loan_n = 0
		sfx.emit("up")
		_say("빌린 돈을 다 갚았어요! 이제 자물쇠를 풀 수 있어요", 5)


## 가진 돈으로 한꺼번에 갚는다. 다음 복권을 살 10원은 남긴다
func repay_now() -> void:
	var a := mini(s.debt, int(s.cash) - D.SIZE[0])
	if a <= 0:
		sfx.emit("no")
		return
	s.cash -= a
	sfx.emit("cash")
	pay_debt(a)


## 지금 빌리면 [받을 돈, 더해질 갚을 돈]
func loan() -> Array:
	var v: int = D.LOAN[s.locks]
	return [v, roundi(v * D.LOAN_RATE[mini(s.loan_n, D.LOAN_RATE.size() - 1)])]


func is_broke() -> bool:
	return lack > 1.0


func borrow() -> bool:
	if not is_broke():
		return false
	var l := loan()
	lack = 0.0
	s.cash += l[0]
	s.debt += l[1]
	s.loans += 1
	s.loan_n += 1
	s.borrowed += l[0]
	if s.debt > debt_max():
		s.dead = true
		died.emit()
		return true
	sfx.emit("cash")
	return true


func debt_max() -> int:
	return D.LOAN_MAX[s.locks]


## 지금 빌리면 한도를 넘어 게임 오버인지. next면 한 번 더 빌렸을 때를 본다
func loan_kills(next := false) -> bool:
	var sum: int = s.debt + loan()[1]
	if next:
		sum += roundi(D.LOAN[s.locks] * D.LOAN_RATE[mini(s.loan_n + 1, D.LOAN_RATE.size() - 1)])
	return sum > debt_max()


## 이 기계로 돈을 나눠 보낼 수 있는지
func sharing(k: String) -> bool:
	return opened(k) and has_pipe(k)


## 이 기계까지 동전 관이 이어졌는지
func has_pipe(m: String) -> bool:
	return s.lv.feed > D.FEED_ORDER.find(m)


func share_rest() -> int:
	return s.share.keys().reduce(func(a, k): return a - (s.share[k] if sharing(k) else 0), 100)


func change_share(k: String, d: int) -> void:
	if d > 0 and share_rest() < d:
		return
	s.share[k] = clampi(s.share[k] + d, 0, 100)
	sfx.emit("buy")


## 분배기의 칸마다 담을 수 있는 돈: 서른 판쯤
func pot_max(k: String) -> float:
	return send_value(k) * 30.0


## 관으로 한 번에 보내는 돈. 고른 돈이 지금 걸기에 너무 크면 걸 수 있는 것으로 낮춘다
func send_value(m: String) -> int:
	return D.MONEY[mini(s.send[m], top_kind())]


func set_send(m: String, k: int) -> void:
	s.send[m] = clampi(k, 0, D.MONEY.size() - 1)
	sfx.emit("buy")


func pots() -> float:
	return s.pot.values().reduce(func(a, b): return a + b, 0.0)


func take_pot() -> void:
	s.cash += pots()
	for k in s.pot:
		s.pot[k] = 0.0
	sfx.emit("cash")


## 아직 안 열린 기계의 물건을 샀을 때 덧붙이는 말. 산 것은 그대로 두고, 기계가 열리면 그때부터 쓰인다
func _later(id: String) -> String:
	var m := ""
	match id:
		"feed": m = D.FEED_ORDER[mini(s.lv.feed, D.FEED_ORDER.size()) - 1]
		"pins": m = "plinko"
	return "" if m == "" or opened(m) else "\n%s 기계가 아직 잠겨 있어서, 열리면 그때부터 움직여요" % D.M[m].n


func upgrade(u: Dictionary) -> bool:
	var c := cost(u)
	if c < 0:
		return false
	if s.cash < c:
		_say("돈이 모자라요")
		sfx.emit("no")
		return false
	s.cash -= c
	s.lv[u.id] += 1
	sfx.emit("big")
	_say({brush = D.BRUSH_NAME[s.lv.brush] + "로 바꿨어요. " + D.BRUSH_NOTE[s.lv.brush], size = "이제 %s 복권도 팔아요. 초록 기계의 화면을 눌러 골라요" % D.TICKET[D.KINDS[s.lv.size]].n, band = "이제 쌓아 둔 복권을 한꺼번에 집어서 팔아요", broom = "이제 한 번에 더 넓게 쓸어요", crane = ["", "크레인이 초록 기계 앞과 앞줄을 맡아요. 나머지는 빗자루로 쓸어 주세요", "이제 가운데 줄도 맡아요. 뒷줄만 남았어요", "세 대가 바닥을 모두 맡아요. 이제 쓸지 않아도 돼요"][s.lv.crane], sorter = "이제 돈통의 돈이 종류별로 나뉘고, 넘치는 작은 돈은 큰돈으로 바뀌어요", rat = "생쥐가 긁은 복권을 물어 가서 팔아요", scratch = "긁는 기계가 사 둔 복권을 대신 긁어요. 복권은 직접 사 두세요", feed = "동전 관을 이었어요. 보낼 비율은 '자동화'에서 정해요" if s.lv.feed <= D.FEED_ORDER.size() else "관을 지나는 동전이 더 빨라졌어요"}.get(u.id, u.n + " 설치!") + _later(u.id), 6)
	bought.emit(u.id)
	return true


# ───────── 기계 공통 ─────────
func has_room(m: String, more := 0) -> bool:
	match m:
		"push": return pusher.q + more < 5 and not pusher.full
		"plinko": return balls.size() + more < 6
		"wheel": return wheel_q.size() + more < 4
	return slot_q.size() + more < 6


## 분배기: 칸에 든 돈에서 한 판 값을 관으로 굴려 보낸다. 기계에 닿으면 그때 돌아간다
func send(m: String) -> bool:
	var p := send_value(m)
	if not opened(m) or s.pot[m] < p or not has_room(m, pipe.filter(func(q): return q.m == m).size()):
		return false
	s.pot[m] -= p
	var far: float = D.PIPE_T[m]
	pipe.append({m = m, p = p, t = far})
	piped.emit(m, far)
	return true


func _step_pipe(dt: float) -> void:
	for i in range(pipe.size() - 1, -1, -1):
		var q := pipe[i]
		q.t -= dt
		if q.t <= 0:
			pipe.remove_at(i)
			_play(q.m, q.p, true)


## 돈더미의 k 모양 하나를 기계에 넣는다
func feed(m: String, k: int) -> bool:
	even_heap()
	if not opened(m) or not has_room(m) or s.heap[k] < 1 or not can_bet(k):
		return false
	var p := D.MONEY[k]
	s.cash -= p
	s.heap[k] -= 1
	_play(m, p, false)
	return true


func _play(m: String, p: int, auto: bool) -> void:
	s.plays += 1
	s.n[m] += 1
	if not auto or randf() < 0.3:
		sfx.emit("coin")
	var b := {p = p}
	match m:
		"push":
			pusher.q += 1
			s.coin_v = lerpf(s.coin_v, p, 0.05) # 판 위의 동전 값은 넣은 돈을 천천히 따라간다. 싸게 넣고 비싸게 받지 못하게
			if s.n.push <= D.FIRST:
				s.push_in += p
			s.gauge.push += fill()
			if s.gauge.push >= D.GAUGE.push:
				s.gauge.push = 0.0
				if not quick:
					pusher.prize += 1
					popped.emit("보상!", "push", true)
			if s.n.push == D.FIRST:
				push_wait = 7.0
		"plinko":
			var k := 0
			var path := []
			var w := way()
			var rows: int = w.b.size() - 1
			for i in rows:
				path.append(randi() % 2)
				k += path[i]
			var m_: float = w.b[k]
			if _full("plinko"):
				path.fill(randi() % 2) # 양 끝 칸으로
				k = path[0] * rows
				m_ = w.b[k]
			elif m_ < 1.0:
				s.gauge.plinko += w.g * fill()
			_note("plinko", m_)
			b.merge({path = path, t = 0.0, row = 0, k = k, m = m_, lack = maxf(0.0, D.FIRST_SUM - s.first.plinko) if s.n.plinko == D.FIRST else 0.0})
			balls.append(b)
		"wheel":
			b.bet = s.wager.duplicate()
			wheel_q.append(b)
		"slot":
			b.auto = auto
			b.no = s.n.slot
			slot_q.append(b)


## 게이지가 가득 찰 때까지 남은 횟수. 한 번에 차는 양이 늘 같은 기계만 알 수 있고, 아니면 -1
func gauge_left(m: String) -> int:
	return ceili((D.GAUGE[m] - s.gauge[m]) / fill()) if m in ["slot", "push"] else -1


## 게이지가 가득 찼으면 비우고 큰 당첨을 준다
func _full(m: String) -> bool:
	if s.gauge[m] < D.GAUGE[m]:
		if not fx("soju") or randf() >= D.LUCKY:
			return false
	else:
		s.gauge[m] = 0.0
	_big(m)
	return true


## 꽝 한 번에 차는 게이지. 컵라면을 먹으면 두 배
func fill() -> float:
	return 2.0 if fx("ramen") else 1.0


func _big(m: String) -> void:
	boomed.emit(0.5, 0.2)
	sfx.emit("up")
	popped.emit("게이지 폭발!", m, true)


## 새 기계의 첫 10번이 합쳐서 이득이 되도록, 모자라면 이번 판을 당첨으로 바꾼다
func _owed(m: String, mult: float, n: int = s.n[m]) -> bool:
	if n > D.FIRST or mult >= 3.0:
		return false
	var sum: float = s.first[m] + mult
	return (n == 3 and sum < 4.0) or (n == D.FIRST and sum < D.FIRST_SUM)


func _note(m: String, mult: float, n: int = s.n[m]) -> void:
	if n <= D.FIRST:
		s.first[m] += mult


## 기계가 돈을 바닥에 쏟는다. bet은 이번에 건 돈
func pay(m: String, v: float, bet: float) -> void:
	v = whole(v * bonus(m))
	if v <= 0:
		return
	s.floor += v
	s.best = maxf(s.best, v)
	popped.emit("+" + D.won(v), m, true)
	spilled.emit(m, v, v / bet)


# ───────── 동전 밀기 ─────────
## 앞으로 떨어진 동전 n개. 값은 떨어질 때의 판돈으로 계산한다
func coins_fell(n: int) -> void:
	pusher.won += n


## 처음부터 판에 쌓여 있던 동전은 한 개에 GIFT_V원씩 더 준다
func _gift(n: int) -> float:
	var g := mini(n, s.gift)
	s.gift -= g
	if g > 0 and s.gift == 0:
		_say("처음 쌓여 있던 동전이 다 떨어졌어요. 이제 넣은 돈만큼 나와요", 6)
	return g * D.GIFT_V / bonus("push")


## 슬롯에서 m배를 따면 넘어가는 동전 수
static func link_n(m: float) -> int:
	for q in D.LINK:
		if m >= q[0]:
			return q[1]
	return 0


## 슬롯 당첨의 보너스: 동전이 슬롯 위로 솟아 동전 밀기로 굴러간다
func _link(m: float, p: float) -> void:
	if not opened("push"):
		return
	var n := link_n(m)
	link.append({n = n, i = 0, p = p, t = 0.0, gap = 0.036 if n >= 20 else 0.13})
	linked.emit(n)


func _step_link(dt: float) -> void:
	for e in link:
		e.t += dt
		while e.i < e.n and e.t >= D.LINK_T + e.i * e.gap:
			e.i += 1
			pusher.rain += 1
			# 판 위의 동전 값은 건 돈을 따라간다. 싼 판에서 크게 땄다고 비싼 동전이 한꺼번에 싸지지는 않게
			s.coin_v = lerpf(s.coin_v, e.p, 0.05 if e.p >= s.coin_v else 0.05 * minf(1.0, 5.0 / e.n))
	link = link.filter(func(e): return e.i < e.n)


func _step_push(dt: float) -> void:
	if push_wait > 0 and pusher.q == 0:
		push_wait -= dt
		if push_wait <= 0 and s.first.push < D.FIRST_SUM: # 첫 10번 보장
			var owe: float = D.FIRST_SUM - s.first.push
			s.first.push = D.FIRST_SUM
			sfx.emit("big")
			popped.emit("첫 손님 보너스!", "push", true)
			pay("push", owe * s.push_in / D.FIRST, s.push_in / D.FIRST)
	if quick and pusher.rain > 0:
		var n: int = pusher.rain
		pusher.rain = 0
		pay("push", n * s.coin_v * quick_rain + _gift(n), s.coin_v)
	if quick: # 진짜 물리에서 잰 평균과 빠르기로 대신한다
		quick_t -= dt
		if pusher.q > 0 and quick_t <= 0:
			quick_t = 0.45
			pusher.q -= 1
			_note("push", quick_rtp)
			pay("push", s.coin_v * quick_rtp + _gift(1), s.coin_v)
		return
	pusher.t -= dt
	if pusher.won > 0 and pusher.t <= 0: # 잇달아 떨어진 동전은 모아서 쏟는다
		pusher.t = 0.25
		var v := float(pusher.won)
		pusher.won = 0
		if s.n.push > 0: # 직접 넣기 전에 보너스로 떨어진 것은 첫 10번에 세지 않는다
			_note("push", v)
		sfx.emit("big" if v >= 5 else "clink")
		pay("push", v * s.coin_v + _gift(int(v)), s.coin_v)


# ───────── 구슬 배수 ─────────
func _step_balls(dt: float) -> void:
	lit.t -= dt
	for i in range(balls.size() - 1, -1, -1):
		var b := balls[i]
		b.t += dt
		var rows: int = b.path.size()
		var hop: float = D.HOP[rows]
		var r := int(b.t / hop)
		if r > b.row and r <= rows:
			b.row = r
			sfx.emit("peg")
		if b.t < hop * (rows + 1):
			continue
		balls.remove_at(i)
		var m: float = b.m
		lit = {k = b.k, t = 0.6}
		sfx.emit("jack" if m >= 5 else "hit" if m >= 1.3 else "blank")
		pay("plinko", b.p * m, b.p)
		if b.lack > 0:
			sfx.emit("big")
			popped.emit("첫 손님 보너스!", "plinko", true)
			pay("plinko", b.p * b.lack, b.p)


# ───────── 룰렛 ─────────
func _step_wheel(dt: float) -> void:
	if wheel.is_empty():
		wheel_a = fmod(wheel_a + dt * 0.5, TAU)
		if wheel_q.is_empty():
			if last_num >= 0:
				ball_a += dt * 0.5
			return
		var b: Dictionary = wheel_q.pop_front()
		var num := randi() % 37
		var bm := D.bet_mult(b.bet)
		var hit: bool = num in b.bet
		var m := bm if hit else 0.5 if num == 0 and b.bet.size() == 18 else 0.0 # 0이 나오면 1대 1 내기는 절반을 돌려준다
		b.big = _full("wheel")
		if b.big or _owed("wheel", m):
			num = b.bet.pick_random()
			m = maxf(bm, 10.0) if b.big else maxf(bm, D.FIRST_SUM - s.first.wheel if s.n.wheel == D.FIRST else 5.0)
		elif m < 1.0: # 어디에 걸어도 게이지의 값어치가 비슷하게
			s.gauge.wheel += fill() * 4.6 / (maxf(bm, 10.0) * (1.0 - b.bet.size() / 37.0))
		_note("wheel", m)
		b.merge({num = num, m = m, t = 0.0, from = ball_a})
		wheel = b
		return
	wheel.t += dt
	wheel_a = fmod(wheel_a + dt * 1.2, TAU)
	var u := minf(1.0, wheel.t / D.WHEEL_T)
	var goal: float = wheel_a + D.RING.find(wheel.num) * TAU / 37.0
	var back := pow(1.0 - u, 2.2) * TAU * 5.0
	var old := ball_a
	ball_a = goal + back # 공은 판과 반대로 돈다
	if u > 0.55 and floori(old * 3) != floori(ball_a * 3):
		sfx.emit("peg")
	if wheel.t >= D.WHEEL_T + 0.4:
		var w := wheel
		wheel = {}
		last_num = w.num
		if w.m > 0:
			sfx.emit("jack" if w.m >= 10 else "hit")
			pay("wheel", w.p * w.m, w.p)
		else:
			sfx.emit("blank")


# ───────── 슬롯머신 ─────────
## 멈춘 자리에서 맞은 줄과 배수. 만능 그림은 어떤 그림과도 맞는다
static func slot_eval(st: Array, at: Array) -> Dictionary:
	var m := 0.0
	var hit := []
	var near := false
	for i in D.LINES.size():
		var q := D.WILD
		var odd := 0 # 첫 그림과 다른 그림의 수
		var c := []
		for r in 3:
			c.append(st[r][posmod(at[r] + D.LINES[i][r] - 1, D.REEL_LEN)])
			if c[r] != D.WILD:
				if q == D.WILD:
					q = c[r]
				elif c[r] != q:
					odd += 1
		if odd == 0:
			hit.append(i)
			m += D.SLOT_PAY[q]
		elif c[0] == c[1] or c[1] == c[2] or c[0] == c[2] or D.WILD in c:
			near = true
	return {m = m, hit = hit, near = near}


## 고른 그림이 한 줄에 셋 나오는 자리
static func slot_line(st: Array, q: int) -> Array:
	var ln: Array = D.LINES.pick_random()
	return range(3).map(func(r):
		var on := range(D.REEL_LEN).filter(func(i): return st[r][i] == q)
		return posmod(on.pick_random() - ln[r] + 1, D.REEL_LEN))


## 릴 하나만 다시 돌릴 때 평균이 가장 좋은 릴
static func best_reel(st: Array, at: Array) -> int:
	var best := 0
	var top := -1.0
	for r in 3:
		var sum := 0.0
		var a := at.duplicate()
		for i in D.REEL_LEN:
			a[r] = i
			sum += slot_eval(st, a).m
		if sum > top:
			top = sum
			best = r
	return best


## 붙잡기: i번 릴만 다시 돌린다
func hold_pick(i: int) -> void:
	if spin.is_empty() or not spin.has("wait"):
		return
	spin.erase("wait")
	spin.at[i] = randi() % D.REEL_LEN
	spin.ends[i] = spin.t + 1.1
	spin.end = spin.t + 1.3
	spin.stop = 2
	spin.held = i
	s.hold_n = D.HOLD[s.lv.s_hold]
	sfx.emit("spin")


func _step_slot(dt: float) -> void:
	if not spin.is_empty():
		spin.t += dt
		if spin.has("wait"): # 붙잡을지 기다린다. 자동이거나 오래 두면 알아서 고른다
			spin.wait -= dt
			if spin.wait <= 0:
				hold_pick(best_reel(spin.st, spin.at))
			return
		var stop: int = spin.ends.filter(func(e): return spin.t >= e).size()
		if stop > spin.stop:
			spin.stop = stop
			sfx.emit("stop")
		if spin.t < spin.end:
			return
		var w := spin
		var r := slot_eval(w.st, w.at)
		if r.m == 0 and r.near and not w.has("held") and s.lv.s_hold and s.hold_n <= 0:
			w.wait = 0.6 if w.auto else 6.0
			sfx.emit("up")
			return
		spin = {}
		reel = w.at
		slot_rest = D.SLOT_REST
		won_lines = r.hit
		var m: float = r.m * clampi(r.hit.size(), 1, D.COMBO[s.lv.s_combo])
		_note("slot", m, w.no)
		if w.no == D.FIRST and s.first.slot < D.FIRST_SUM:
			sfx.emit("big")
			popped.emit("첫 손님 보너스!", "slot", true)
			pay("slot", w.p * (D.FIRST_SUM - s.first.slot), w.p)
		if m == 0:
			s.gauge.slot += fill()
			return
		if r.hit.size() > 1 and s.lv.s_combo:
			popped.emit("%d줄! %d배" % [r.hit.size(), mini(r.hit.size(), D.COMBO[s.lv.s_combo])], "slot", true)
		if w.twice:
			m *= 2.0
		if m >= 50:
			_say("대박! %s배 당첨!" % D.comma(int(m)), 6)
		sfx.emit("jack" if m >= 10 else "hit" if m > 1 else "clink")
		pay("slot", w.p * m, w.p)
		_link(m, w.p)
	elif slot_rest > 0:
		slot_rest -= dt
	elif not slot_q.is_empty():
		var b: Dictionary = slot_q.pop_front()
		var st := strips()
		var at := [randi() % D.REEL_LEN, randi() % D.REEL_LEN, randi() % D.REEL_LEN]
		var m: float = slot_eval(st, at).m
		b.twice = s.devil > 0
		if s.devil > 0:
			s.devil -= 1
		s.hold_n = maxi(0, s.hold_n - 1)
		if _full("slot"):
			at = slot_line(st, D.PIG)
			s.devil = D.DEVIL[s.lv.s_devil]
		elif _owed("slot", m, b.no):
			at = slot_line(st, D.PIG if b.no >= D.FIRST else D.CLOVER)
		if rig >= 0:
			at = slot_line(st, rig)
			rig = -1
		won_lines = []
		b.merge({st = st, at = at, t = 0.0, stop = 0, ends = [1.0, 1.5, 2.1], end = 2.3})
		spin = b
		sfx.emit("spin")
		pulled.emit()


# ───────── 뽑기 ─────────
func gacha_cost(at := 0) -> int:
	return price() * D.CAP_COST[at % 3]


func draw_capsule(at := 0) -> void:
	if not cap.is_empty() or not s.item.is_empty():
		return
	var c := gacha_cost(at)
	if s.cash < c:
		_say("이 뽑기는 한 번에 %s이에요" % D.won(c))
		sfx.emit("no")
		return
	s.cash -= c
	cap = {t = 0.0, at = at, it = _capsule(D.ROW[at / 3], at % 3)}
	sfx.emit("coin")
	sfx.emit("stop")


func _capsule(row: String, col: int) -> Dictionary:
	if row == "deco":
		var r := randf()
		var g := 0
		while g < 2 and r >= D.CAP_RARE[col][g]:
			r -= D.CAP_RARE[col][g]
			g += 1
		var pool := range(D.DECO.size()).filter(func(i): return D.DECO[i].g == g)
		return {i = pool.pick_random(), v = roundf(price() * D.DECO_VALUE[g])}
	var good := randf() < D.CAP_FX[col]
	return {f = D.FOOD.filter(func(q): return q.k == row and (q.fx != "") == good).pick_random().id}


# ───────── 음식과 배고픔 ─────────
func food_price(id: String) -> int:
	return price() * D.SHOP_FOOD[id]


## 상점의 빵과 생수: 산 것은 음식 칸으로 간다
func buy_food(id: String) -> bool:
	if s.bag.size() >= D.BAG:
		_say("음식 칸이 가득 찼어요. 하나 먹고 사요")
	elif s.cash < food_price(id):
		_say("돈이 모자라요")
	else:
		s.cash -= food_price(id)
		s.bag.append(id)
		bought.emit(id)
		return true
	sfx.emit("no")
	return false


func keep_food() -> bool:
	if s.bag.size() >= D.BAG:
		_say("음식 칸이 가득 찼어요")
		return false
	s.bag.append(s.item.f)
	s.item = {}
	sfx.emit("buy")
	return true


func eat_item() -> void:
	var id: String = s.item.f
	s.item = {}
	eat(id)


func eat_bag(i: int) -> void:
	if i < s.bag.size() and dark <= 0:
		eat(s.bag.pop_at(i))


## 최근에 먹은 개수. 하나 더 먹으면 기절하는지 알려 줄 때도 쓴다
func eaten() -> int:
	s.ate = s.ate.filter(func(a): return s.t - a < D.GORGE_T)
	return s.ate.size()


func eat(id: String) -> void:
	var f := D.food(id)
	s.full = minf(D.FULL, s.full + f.full)
	s.meals += 1
	s.ate.append(s.t)
	sfx.emit("gulp" if f.k == "drink" or id == "water" else "bite")
	ate.emit(id)
	if eaten() >= D.GORGE:
		faint("너무 많이 먹어서")
		return
	if f.fx == "":
		_say("%s, 배가 찼어요" % f.n if eaten() < D.GORGE - 1 else "배가 빵빵해요! 1분 안에 하나 더 먹으면 기절해요", 4)
		return
	var x: Dictionary = D.FX[f.fx]
	if f.fx == "energy":
		s.fx.erase("tired")
	var n: int = s.fx[f.fx].n + 1 if s.fx.has(f.fx) else 1
	s.fx[f.fx] = {t = x.t, n = n}
	_say("%s! %s" % [f.n, x.good if n == 1 else x.bad] + ("" if eaten() < D.GORGE - 1 else "\n1분 안에 하나 더 먹으면 기절해요"), 5)


## 효과가 있으면 1, 겹쳐 먹어서 부작용까지 있으면 2
func fx(id: String) -> int:
	return mini(2, s.fx[id].n) if s.fx.has(id) else 0


func hungry() -> bool:
	return s.full < D.HUNGRY


## 긁는 너비: 배고프면 좁아지고 커피를 마시면 넓어진다
func reach() -> float:
	return (0.6 if hungry() else 1.0) * (1.5 if fx("coffee") else 1.0)


## 기계가 도는 빠르기
func pace() -> float:
	return 1.6 if fx("energy") else 0.6 if s.fx.has("tired") else 1.0


## 기절: 시간이 훌쩍 지나고 바닥 돈이 조금 없어진다
func faint(why: String) -> void:
	if dark > 0:
		return
	dark = 4.0
	s.faints += 1
	s.t += D.FAINT_SKIP
	s.fx = {}
	s.ate = []
	s.full = 45.0
	var lost := floorf(s.floor * D.FAINT_LOSS)
	s.floor -= lost
	sfx.emit("down")
	fainted.emit(why, lost)


func _step_food(dt: float) -> void:
	s.full -= D.HUNGER * dt
	if s.full <= 0:
		faint("너무 배가 고파서")
		return
	var h := hungry()
	if h and not was_hungry:
		_say("배가 고파서 손에 힘이 없어요. 무엇이든 먹어야 해요", 6)
		sfx.emit("growl")
	was_hungry = h
	for k in s.fx.keys():
		s.fx[k].t -= dt
		if s.fx[k].t <= 0:
			s.fx.erase(k)
			if k == "energy":
				s.fx.tired = {t = D.TIRED, n = 1}
				_say("약발이 떨어졌어요. 한동안 기계가 느려요", 4)


# ───────── 장신구 ─────────
func keep_item() -> bool:
	if s.item.is_empty():
		return true
	if s.deco.size() >= D.SHELF:
		_say("선반이 가득 찼어요. 하나 팔고 놓아요")
		return false
	var had := D.SETS.keys().filter(has_set)
	s.deco.append(s.item)
	s.item = {}
	sfx.emit("up")
	shelf_changed.emit()
	for k in D.SETS:
		if has_set(k) and k not in had:
			sfx.emit("jack")
			_say("%s 완성! %s" % [D.SETS[k].n, D.SETS[k].d], 7)
	return true


## 세트에 드는 장신구가 모두 선반에 있는지
func has_set(k: String) -> bool:
	return D.SETS[k].has.all(func(i): return s.deco.any(func(d): return d.i == i))


func _sell_deco(it: Dictionary) -> void:
	sfx.emit("cash")
	s.cash += it.v
	earned.emit("gacha", it.v)


func sell_item() -> void:
	if not s.item.is_empty():
		_sell_deco(s.item)
		s.item = {}


func sell_shelf(i: int) -> void:
	if i < s.deco.size():
		_sell_deco(s.deco.pop_at(i))
		shelf_changed.emit()


# ───────── 시간 흐름 ─────────
func step(dt: float) -> void:
	if s.dead:
		return
	if dark > 0:
		dark -= dt
		return
	s.t += dt
	if D.EXTRA:
		_step_food(dt)
		if dark > 0:
			return
	var fast := dt * pace()
	if s.lv.feed:
		feed_t -= fast
		if feed_t <= 0:
			feed_t = D.FEED_TIME[s.lv.feed]
			var o := open_machines().filter(has_pipe)
			for i in o.size():
				turn += 1
				if send(o[turn % o.size()]):
					break
	_step_pipe(fast)
	_step_link(fast)
	_step_push(dt)
	_step_balls(fast)
	_step_wheel(fast)
	_step_slot(fast)
	_step_mech(dt)
	_step_rat(dt)
	for i in s.lv.crane:
		var q := cranes[i]
		q.x += (1.0 if q.dir > 0 else -2.2) * dt / D.CRANE_TIME # 돌아올 때는 빠르게
		if q.x > 1.0 or q.x < 0.0:
			q.x = clampf(q.x, 0.0, 1.0)
			q.dir = -q.dir
	if not cap.is_empty():
		cap.t += dt
		if cap.t > 1.3:
			s.item = cap.it
			cap = {}
			sfx.emit(("jack" if D.DECO[s.item.i].g == 2 else "big") if not s.item.has("f") else "big" if D.food(s.item.f).fx != "" else "hit")
			item_ready.emit()
	even_heap()
	_step_broke(dt)


## 긁는 기계: 사람이 사 둔 복권을 한 칸씩 긁는다. 복권은 저절로 사지 않는다. 사람이 긁거나 옮기는 동안은 비켜 준다
func _step_mech(dt: float) -> void:
	if not s.lv.scratch or not s.mech_on or my_hand:
		mech.i = -1
		return
	var i := next_cell()
	if i < 0: # 사 둔 복권이 없으면 기다린다
		mech.i = -1
		return
	if mech.i != i:
		mech.i = i
		mech.t = 0.0
	mech.t += dt / D.MECH_TIME[s.lv.scratch]
	if mech.t >= 1.0:
		scratcher.call(mech.i)
		mech.i = -1


## 테이블에서 치워도 되는 복권인지. 사람이 긁는 중에는 다 긁을 때까지 둔다 (당첨만 먼저 사라지면 꽝만 나오는 것처럼 보인다)
func _tidy_ok() -> bool:
	return not my_hand and (ticket_done() or (not s.cur.is_empty() and next_cell() < 0 and s.lv.scratch > 0 and s.mech_on))


## 다 열렸는데 당첨이 없는 복권. 손에 긁개를 쥐고 있어도 저절로 옆에 쌓인다
func dud() -> bool:
	return ticket_done() and ticket_value(s.cur) == 0


## 생쥐: 다 긁은 복권은 더미에 쌓이고, 쥐가 더미에서 물어 판매기에 넣는다
func _step_rat(dt: float) -> void:
	if (dud() and not grip) or (s.lv.rat and s.pile.size() < 10 and _tidy_ok()):
		tidy += dt
		if tidy >= D.TIDY_TIME:
			tidy = 0.0
			stack_ticket()
	else:
		tidy = 0.0
	if not s.lv.rat:
		return
	if rat.is_empty():
		if s.pile.is_empty() or hold_pile:
			return
		rat = {t = 0.0, cards = []}
	rat.t += dt / D.RAT_TIME[s.lv.rat]
	if rat.cards.is_empty() and rat.t >= D.RAT_GRAB:
		if s.pile.is_empty() or hold_pile: # 그사이 사람이 집어 갔다
			rat = {}
			return
		while rat.cards.size() < D.RAT_CARRY[s.lv.rat] and not s.pile.is_empty():
			rat.cards.append(s.pile.pop_back())
		pile_changed.emit()
		sfx.emit("paper")
	if rat.t >= 1.0:
		sell(rat.cards)
		rat = {}


## 가진 것을 모두 합쳐도 가장 싼 복권 한 장을 못 사면 대출을 권한다. 바닥에 모을 돈이 남았으면 아직 아니다
func _step_broke(dt: float) -> void:
	var busy: bool = not s.q.is_empty() or (not s.cur.is_empty() and not sellable()) \
		or not spin.is_empty() or not slot_q.is_empty() or not wheel.is_empty() or not wheel_q.is_empty() or not balls.is_empty() \
		or pusher.live or pusher.q > 0 or pusher.won > 0 or push_wait > 0
	if busy or worth() >= D.SIZE[0]:
		lack = 0.0
		stuck_t = stuck_t + dt if not busy and s.cash < D.SIZE[0] else 0.0
		if stuck_t > 5.0: # 아직 쓸 수 있는 것이 남았으면 어디 있는지 알려 준다
			stuck_t = -40.0
			var left := []
			if s.floor >= 1: left.append("바닥의 돈 %s" % D.won(s.floor))
			var n: int = (s.pile + hand).filter(func(t): return ticket_value(t) > 0).size() + (1 if sellable() and ticket_value(s.cur) > 0 else 0)
			if n: left.append("안 판 당첨 복권 %d장" % n)
			if pots() >= 1: left.append("관에 든 돈 ('자동화'에서 꺼내기)")
			if not left.is_empty():
				_say("손에 든 돈이 없어요. 아직 남은 것: " + ", ".join(left), 6)
		return
	var was := lack
	lack += dt
	if was <= 1.0 and lack > 1.0:
		broke.emit()


## 지금 쓸 수 있거나 곧 쓸 수 있는 돈
func worth() -> float:
	var v: float = s.cash + s.floor + pots()
	for t in s.pile + hand + rat.get("cards", []) + ([s.cur] if sellable() else []):
		v += ticket_value(t)
	return v


# ───────── 저장 ─────────
## 저장할 내용. 돌아가던 기계에 든 돈은 지갑으로, 나오던 캡슐은 돌려준다
func snapshot() -> Dictionary:
	var c := s.duplicate(true)
	var back := 0.0
	for b in balls + slot_q + wheel_q + pipe:
		back += b.p
	if not spin.is_empty():
		back += spin.p
	if not wheel.is_empty():
		back += wheel.p
	c.cash += back + snappedf(pusher.q * s.coin_v, D.MONEY[0])
	for e in link:
		c.floor += (e.n - e.i) * e.p
	c.floor += snappedf(pusher.rain * s.coin_v, D.MONEY[0])
	c.floor += snappedf(pusher.won * s.coin_v * bonus("push"), D.MONEY[0])
	fit(c.heap, int(c.cash))
	if not cap.is_empty():
		c.item = cap.it
	c.pile.append_array(hand.duplicate(true))
	c.pile.append_array(rat.get("cards", []).duplicate(true))
	return c


## 저장본을 불러온다. 모양이 다르면 false를 돌려주고 새 게임을 유지한다
func restore(d: Variant) -> bool:
	if not d is Dictionary or not d.get("lv") is Dictionary or int(d.get("v", 0)) not in [2, 3, 4]:
		return false
	var f := fresh()
	if d.lv.has("auto"): # 0.11.0판: 쥐가 긁고 자동 판매기가 팔았다
		d = d.duplicate(true)
		d.lv.scratch = d.lv.rat
		d.lv.rat = d.lv.auto
		d.lv.erase("auto")
		d.mech_on = d.get("rat_on", true)
		d.lv.feed = [0, 3, 4, 5][clampi(int(d.lv.get("feed", 0)), 0, 3)] # 그때는 한 번에 모두 이어졌다
	if d.get("v", 0) == 2: # 0.12판까지는 주식이 있었고 자물쇠가 5개였다. 주식에 쓴 돈은 돌려준다
		d = d.duplicate(true)
		d.v = 3
		var back: float = d.get("sh", 0.0) * 100.0 * exp(d.get("lp", 0.0)) + d.get("pot", {}).get("stock", 0.0) + (400000.0 if d.lv.get("bot", 0) else 0.0)
		if d.get("locks", 0) >= 2: # 주식을 열던 2번 자물쇠
			d.locks -= 1
			back += 100000.0
			if d.get("lock_t", []).size() > 1:
				d.lock_t.remove_at(1)
		d.cash += back
		d.lv.erase("bot")
		for k in ["boost", "share", "pot", "stamp"]:
			if d.has(k):
				d[k].erase("stock")
	for k in f:
		if d.has(k):
			if typeof(d[k]) != typeof(f[k]):
				return false
			f[k] = d[k]
	for k in ["lv", "boost", "n", "first", "gauge", "share", "pot", "send"]:
		f[k].merge(fresh()[k])
	for u in D.UP: # 단계는 지금 있는 데까지만
		f.lv[u.id] = clampi(int(f.lv[u.id]), 0, u.cost.size())
	if d.get("big") == true: # 0.10판의 큰 복권
		f.sz = 1
	if f.heap.size() != D.MONEY.size() or not f.heap.all(func(q): return q is int and q >= 0):
		f.heap = [0, 0, 0, 0, 0] # 0.11판까지는 동전이 1원이었다. 끝전은 올려 준다
		f.debt = snappedi(f.debt, D.MONEY[0])
		f.floor = ceilf(f.floor / D.MONEY[0]) * D.MONEY[0]
		f.loose = []
		for m in f.pot:
			f.cash += f.pot[m]
			f.pot[m] = 0.0
	f.cash = ceilf(f.cash / D.MONEY[0]) * D.MONEY[0]
	fit(f.heap, int(f.cash))
	f.sz = clampi(f.sz, 0, f.lv.size)
	f.many = maxi(0, f.many)
	f.locks = clampi(f.locks, 0, D.LOCKS.size())
	reset()
	s = f
	if d.get("v", 0) < 4: # 0.14판까지는 횟수로 셌다. 한 번을 5%로 옮긴다
		for m in s.boost:
			s.boost[m] *= 5
	s.v = 4
	for m in d.get("stamp", {}): # 0.12판까지의 도장: 모으던 것은 강화 한 번으로 바꿔 준다
		if int(d.stamp[m]) > 0 and s.boost.has(m):
			s.boost[m] += 5
	for i in s.q.size():
		if s.q[i].has("games"):
			s.q[i] = {k = _old_ticket(s.q[i]).k, p = s.q[i].p, c = 1, t = s.q[i]}
	for t in s.pile + ([] if s.cur.is_empty() else [s.cur]):
		_old_ticket(t)
	ticket_changed.emit()
	pile_changed.emit()
	shelf_changed.emit()
	next_ticket()
	return true


## 0.12판까지의 여섯 가지 복권을 지금 모양으로. 기계 복권이었으면 강화 칸에 그 기계를 넣어 준다
func _old_ticket(t: Dictionary) -> Dictionary:
	if t.has("up"):
		if t.up == "max": # 0.14판까지는 다 키우면 강화 칸이 비었다
			t.up = ""
		return t
	var m: String = t.k if t.k != "cash" else ""
	t.up = "" if t.get("st", false) or not t.open.has(false) else m if m != "" else _roll_up("cash")
	t.upo = not t.open.has(false)
	t.k = "cash" # 그때는 모두 짝 맞추기였다
	return t
