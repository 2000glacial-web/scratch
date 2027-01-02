extends RefCounted
## 게임 규칙. 화면과는 따로 움직인다
## 팩 하나 = {look 겉모습, cards 카드 번호 5개, beep 탐지기가 울리는지, end 엔딩 팩인지}

const S := preload("res://scripts/settings.gd")
## 카드 번호: 등급마다 몇 번부터인지. 마지막 30번이 엔딩 카드
const FIRST: Array[int] = [0, 12, 20, 26, 30, 31]
const ENDING := 30

var total := 0
var hidden := 0 ## 아직 화면에 나오지 않은 더미 속 팩
var until_end := 0 ## 더미에서 몇 번째로 나올 팩이 엔딩 팩인지. 0이면 이미 나왔다
var out: Array[Dictionary] = [] ## 화면에 나와 있는 팩 (손에 든 것도)
var money := 0
var opened := 0
var sold := 0
var tools := 0
var off: Array[bool] = [false, false, false, false] ## 꺼 둔 도구
var time := 0.0
var over := "" ## "found" 찾음 / "lost" 모르고 팔았음
var rng := RandomNumberGenerator.new()


static func grade(c: int) -> int:
	for g in 5: if c < FIRST[g + 1]: return g
	return 4


static func value(cards: Array) -> int:
	var v := 0
	for c in cards: v += S.worth(grade(c))
	return v


func _init() -> void: rng.randomize()


func start(n: int) -> void:
	total = n
	hidden = n
	until_end = rng.randi_range(1, n)
	out.clear()
	money = 0
	opened = 0
	sold = 0
	tools = 0
	off = [false, false, false, false]
	time = 0.0
	over = ""


func left() -> int: return hidden + out.size()
func has(tool: int) -> bool: return tools > tool and not off[tool]


func _card(g: int) -> int: return rng.randi_range(FIRST[g], FIRST[g + 1] - 1)
func _hit(percent: float) -> bool: return rng.randf() * 100.0 < percent


func _make(end: bool) -> Dictionary:
	var sum := 0.0
	for l in S.LOOKS: sum += S.all(l)[0]
	var r := rng.randf() * sum
	var look := 0
	while look < 4 and r >= S.all(S.LOOKS[look])[0]:
		r -= S.all(S.LOOKS[look])[0]
		look += 1
	var cards: Array[int] = []
	for i in 4: cards.append(_card(1 if _hit(S.num("고급 확률")) else 0))
	var q := rng.randf() * 100.0
	var shiny: float = S.all(S.LOOKS[look])[1]
	var jack: float = S.all(S.LOOKS[look])[2]
	var g := 3 if q < jack else 2 if q < jack + shiny else 1
	cards.append(ENDING if end else _card(g))
	var beep := end or _hit(S.num("탐지기가 맞힐 확률") if g >= 2 else S.num("탐지기 헛울림 확률"))
	return {look = look, cards = cards, beep = beep, end = end}


## 더미에서 팩 하나를 꺼내 화면에 내놓는다
func draw() -> Dictionary:
	if hidden <= 0: return {}
	hidden -= 1
	until_end -= 1
	var p := _make(until_end == 0)
	out.append(p)
	return p


func _gone(p: Dictionary) -> bool:
	for i in out.size():
		if is_same(out[i], p):
			out.remove_at(i)
			return true
	return false


## 깐다. 카드 값은 바로 돈이 된다
func open(p: Dictionary) -> int:
	if over or not _gone(p): return 0
	opened += 1
	var v := value(p.cards)
	money += v
	if p.end: over = "found"
	return v


## 안 까고 판다
func sell(p: Dictionary) -> int:
	if over or not _gone(p): return 0
	sold += 1
	var v := S.whole("안 까고 팔기")
	money += v
	if p.end: over = "lost"
	return v


func buy(t: int, can_spend: int) -> bool:
	if over or t != tools or t >= S.MADE or can_spend < S.price(t): return false
	money -= S.price(t)
	tools += 1
	return true


func dump() -> Dictionary:
	return {v = 1, total = total, hidden = hidden, until_end = until_end, out = out, money = money, opened = opened, sold = sold, tools = tools, off = off, time = time, over = over}


## 저장을 읽는다. 숫자가 맞지 않는 저장은 버린다
func restore(d: Variant) -> bool:
	if not d is Dictionary or d.get("v") != 1 or not d.get("out") is Array: return false
	if int(d.hidden) + d.out.size() + int(d.opened) + int(d.sold) != int(d.total): return false
	total = int(d.total)
	hidden = int(d.hidden)
	until_end = int(d.until_end)
	out.clear()
	for p in d.out:
		var c: Array[int] = []
		for x in p.cards: c.append(int(x))
		if c.size() != 5: return false
		out.append({look = int(p.look), cards = c, beep = bool(p.beep), end = bool(p.end)})
	money = int(d.money)
	opened = int(d.opened)
	sold = int(d.sold)
	tools = clampi(int(d.tools), 0, S.MADE)
	for i in 4: off[i] = bool(d.off[i])
	time = float(d.time)
	over = d.over
	return true
