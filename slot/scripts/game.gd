extends RefCounted
## 규칙과 숫자는 모두 여기. 화면과 따로 움직인다.
## 당첨금은 바닥에 쏟아지고, 쓸어 담아야 내 돈이 된다. 청소기 셋이면 바닥 돈이 모두 사라진다.

const START := 10000
const GOAL := 300000
const BETS: Array[int] = [100, 500, 1000, 5000, 10000]
const NAMES: Array[String] = ["체리", "레몬", "종", "다이아", "7", "청소기"]
const PAY: Array[int] = [1, 5, 15, 50, 300, 0] ## 한 줄에 셋이 맞으면 거는 돈의 몇 배
const VACUUM := 5
## 바닥 돈이 거는 돈의 [몇 배] 이상이면 다음 당첨금이 [몇 배]
const STEPS := [[0, 1], [3, 2], [10, 3], [30, 5], [150, 10]]
const LINES := [[1, 1, 1], [0, 0, 0], [2, 2, 2], [0, 1, 2], [2, 1, 0]]
## 릴 세 개의 그림 순서. 24칸 가운데 한 곳에 똑같은 확률로 멈춘다 (c 체리, l 레몬, b 종, d 다이아, s 7, v 청소기)
const STRIPS: Array[String] = ["scclvlclcclbvcbcldbcvlcd", "clccvcsdlcclvlbdcblcvlcb", "lbccvlclclcsvbldldccvcbc"]
const LEN := 24

var purse := START
var ground := 0 ## 바닥에 쏟아져 아직 내 돈이 아닌 돈
var bet := 100
var spins := 0
var best := 0 ## 한 번에 가장 많이 딴 돈
var lost := 0 ## 청소기에 빨려 들어간 돈
var stops: Array[int] = [8, 14, 5]
var over := "" ## "win", "lose"
var record := 0 ## 가장 적은 판 수로 목표를 채운 기록


static func symbol(reel: int, cell: int) -> int: return "clbdsv".find(STRIPS[reel][posmod(cell, LEN)])


static func step_of(floor_money: int, b: int) -> int:
	var k := 0
	for i in STEPS.size():
		if floor_money >= STEPS[i][0] * b: k = i
	return k


func mult() -> int: return STEPS[step_of(ground, bet)][1]


## 멈춘 자리만 보고 결과를 정한다. 지난 판이나 가진 돈은 보지 않는다
static func judge(at: Array[int]) -> Dictionary:
	var pay := 0
	var lines: Array[int] = []
	for i in LINES.size():
		var s := symbol(0, at[0] + LINES[i][0])
		if s != VACUUM and s == symbol(1, at[1] + LINES[i][1]) and s == symbol(2, at[2] + LINES[i][2]):
			pay += PAY[s]
			lines.append(i)
	var vac := 0
	for r in 3: vac += int(has_vacuum(r, at[r]))
	return {pay = pay, lines = lines, drain = vac == 3}


static func has_vacuum(reel: int, at: int) -> bool:
	return range(3).any(func(k): return symbol(reel, at + k) == VACUUM)


func can_spin() -> bool: return over == "" and purse >= bet


## 한 판. 곱하기는 돌리기 전에 바닥에 있던 돈으로 정한다. 청소기가 먼저 빨아들이고 그다음 당첨금이 쏟아진다
func spin() -> Dictionary:
	var m := mult()
	purse -= bet
	spins += 1
	for r in 3: stops[r] = randi() % LEN
	var out := judge(stops)
	out.mult = m
	out.gone = ground if out.drain else 0
	out.win = out.pay * bet * m
	lost += out.gone
	ground += out.win - out.gone
	best = maxi(best, out.win)
	return out


## 쓸어 담은 돈
func take(v: int) -> void:
	ground -= v
	purse += v


## 화면의 일이 다 끝난 뒤에 끝났는지 본다
func check() -> void:
	if over: return
	if purse >= GOAL:
		over = "win"
		record = spins if record == 0 else mini(record, spins)
	elif purse < BETS[0] and ground == 0: over = "lose"


func fit_bet() -> void: ## 가진 돈이 모자라면 걸 수 있는 가장 큰 돈으로
	while bet > purse and bet > BETS[0]: bet = BETS[BETS.find(bet) - 1]


func restart() -> void:
	purse = START
	ground = 0
	bet = BETS[0]
	spins = 0
	best = 0
	lost = 0
	over = ""


func pack() -> Dictionary:
	return {purse = purse, ground = ground, bet = bet, spins = spins, best = best, lost = lost, stops = stops, over = over, record = record}


func unpack(d: Dictionary) -> void:
	record = int(d.get("record", 0))
	if d.get("over", "") != "" or int(d.get("purse", -1)) < 0: return
	purse = int(d.purse)
	ground = maxi(0, int(d.ground))
	bet = int(d.bet) if BETS.has(int(d.bet)) else 100
	spins = int(d.spins)
	best = int(d.best)
	lost = int(d.lost)
	for r in 3: stops[r] = posmod(int(d.stops[r]), LEN)


static func won(v: int) -> String:
	var s := str(absi(v))
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return ("-" if v < 0 else "") + s + "원"
