extends RefCounted
## 시험 모드의 '손 대신 하기': 사람 손 빠르기로 복권을 사고, 긁고, 팔고, 바닥 돈을 줍고, 기계에 돈을 넣는다.
## 규칙과 확률은 그대로 두고 손만 대신하므로, 배속으로 돌려도 걸리는 게임 시간은 사람이 할 때와 비슷하다.
## tests/bot.gd도 이것으로 시간을 잰다

const D := preload("res://scripts/data.gd")
const BUY := 2.6 ## 복권 한 장을 사서 자리 잡기까지 (초). 아래 값은 모두 짐작한 손 빠르기다
const SCRATCH: Array[float] = [19.0, 5.6, 4.2] ## 긁개 단계마다 한 장을 다 긁는 데
const SPARE: Array[int] = [1, 2, 4, 8, 20] ## 복권 종류마다 이만큼 살 돈이 있을 때 산다. 위험할수록 여유가 있어야 한다
const SELL := 3.9 ## 끌어다 팔기
const FEED := 0.8 ## 기계에 한 번 넣기
const PICK: Array[float] = [4.0, 1.8] ## 바닥 돈 쓸기: 빗자루, 큰 빗자루
const CHANGE := 3.0 ## 초록 기계에서 돈 바꾸기

var game: RefCounted
var into := "" ## 돈을 넣을 기계. ""이면 안 넣고, "all"이면 열린 기계에 돌아가며 넣는다
var keep := 100.0 ## 이만큼은 남기고 기계에 넣는다
var open_one: Callable ## 칸 하나 긁기
var sweep: Callable ## 바닥의 돈 모으기
var tickets := true ## false면 복권을 사지 않는다
var t := 0.0
var fed := 0
var turn := 0
var stock_up := false
var most := 9 ## 이보다 큰 모양은 걸지 않는다


func _init(g: RefCounted) -> void:
	game = g
	open_one = func(i): game.open_game(i)
	sweep = func(): sweep_up(game.s.floor)


## 바닥 돈을 모은다. 모양은 큰돈부터 맞춰 쌓인다
func sweep_up(v: float) -> void:
	game.collect(v)


## 살 수 있는 가장 비싼 것으로 한 장. 사람이 골라 둔 가격과 장수는 바꾸지 않는다
func _buy() -> bool:
	var i: int = game.s.lv.size
	while i > 0 and game.s.cash < D.SIZE[i] * SPARE[i]:
		i -= 1
	return game.buy(1, i)


func _target() -> String:
	if into != "all":
		return into if into != "" and game.has_room(into) else ""
	var o: Array = game.open_machines()
	for i in o.size():
		turn += 1
		if game.has_room(o[turn % o.size()]):
			return o[turn % o.size()]
	return ""


## 걸 수 있는 가장 큰 돈을 하나 넣는다. 돈더미에 그 모양이 없으면 먼저 바꾼다
func _put(m: String) -> bool:
	var k := mini(game.top_kind(), most)
	t = FEED
	if game.s.heap[k] == 0:
		game.make(k)
		t += CHANGE
	return game.feed(m, k)


func step(dt: float) -> void:
	var s: Dictionary = game.s
	var busy_mech: bool = s.lv.scratch > 0 and s.mech_on
	t -= dt
	if t > 0:
		return
	if game.is_broke():
		game.borrow()
		t = 2.0
		return
	var m := _target()
	if not busy_mech and not s.cur.is_empty() and game.next_cell() >= 0: # 긁기
		var n: int = game.next_cell()
		open_one.call(n)
		t = SCRATCH[s.lv.brush] / (s.cur.open.size() + 1) if s.cur.k != "dodge" else 1.5 if n < 12 else 0.6
	elif game.sellable() and s.lv.rat and not busy_mech: # 옆에 쌓아 두면 쥐가 판다
		game.stack_ticket()
		t = 0.5
	elif game.sellable() and not s.lv.rat:
		game.sell_current()
		t = SELL
	elif s.floor >= 1 and (fed >= 5 or (m == "" and fed > 0)): # 한 바퀴에 한 번 줍는다
		fed = 0
		sweep.call()
		t = PICK[s.lv.broom]
	elif m != "" and fed < 5 and s.cash >= keep and _put(m):
		fed += 1
	elif tickets and (s.cur.is_empty() or (busy_mech and game.waiting() < (9 if stock_up else 3))) and s.cash >= D.SIZE[0]:
		fed = 5 if s.floor >= 1 else 0
		if busy_mech: # 기계가 긁을 것을 한꺼번에 사 둔다
			stock_up = _buy() and game.waiting() < 8
			t = 0.6
			return
		if s.q.is_empty():
			_buy()
		t = BUY
	elif s.floor >= 1:
		sweep.call()
		fed = 0
		t = PICK[s.lv.broom]
	else:
		fed = 0
