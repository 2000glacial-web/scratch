extends RefCounted
## 시험 모드의 '손 대신 하기': 사람 손 빠르기로 복권을 사고, 긁고, 팔고, 바닥 돈을 쓸고, 기계에 돈을 넣는다.
## 규칙과 확률은 그대로 두고 손만 대신하므로, 배속으로 돌려도 걸리는 게임 시간은 사람이 할 때와 비슷하다.
## tests/bot.gd도 이것으로 시간을 잰다

const D := preload("res://scripts/data.gd")
const BUY := 2.6 ## 복권 한 장을 사서 자리 잡기까지 (초). 아래 값은 모두 짐작한 손 빠르기다
const SCRATCH: Array[float] = [17.0, 5.2, 4.0] ## 긁개 단계마다 한 장 긁는 데
const SELL := 3.9 ## 끌어다 팔기
const FEED := 0.8 ## 기계에 한 번 넣기
const SWEEP := 1.5 ## 바닥 쓸기

var game: RefCounted
var kind := "cash" ## 살 복권
var into := "" ## 돈을 넣을 기계. ""이면 안 넣는다
var keep := 100.0 ## 이만큼은 남기고 기계에 넣는다
var open_one: Callable ## 칸 하나 긁기
var sweep: Callable ## 바닥의 돈 모으기
var tickets := true ## false면 복권을 사지 않는다 (공짜 복권만 긁는다)
var t := 0.0
var fed := 0


func _init(g: RefCounted) -> void:
	game = g
	open_one = game.open_game
	sweep = func(): game.collect(game.s.floor)


func step(dt: float) -> void:
	t -= dt
	if t > 0:
		return
	var s: Dictionary = game.s
	if not s.cur.is_empty() and not game.ticket_done(): # 긁기
		open_one.call(s.cur.open.find(false))
		t = SCRATCH[s.lv.brush] / 6.0
	elif game.ticket_done() and not s.lv.auto:
		game.sell_current()
		t = SELL
	elif s.floor >= 1 and fed >= 5: # 한 바퀴에 한 번 쓴다
		fed = 0
		sweep.call()
		t = SWEEP
	elif into != "" and fed < 5 and s.cash >= keep and game.has_room(into) and game.feed(into):
		fed += 1
		t = FEED
	elif not tickets and not game.has_room(into):
		t = 0.2
	elif not tickets and fed >= 5 and s.floor < 1:
		fed = 0
	elif tickets and s.cur.is_empty() and s.cash >= D.SIZE[0]:
		fed = 5 if s.floor >= 1 else 0
		if s.q.is_empty():
			game.buy(kind if game.opened(D.TICKET[kind].m if D.TICKET[kind].m != "" else "slot") else "cash")
		t = BUY
	elif s.floor >= 1:
		sweep.call()
		t = SWEEP
