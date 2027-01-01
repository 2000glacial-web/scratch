extends RefCounted
## 게임 규칙과 숫자. 배수와 피버, 꽂는 카드는 웹판 써치팩(searchpack-web/logic.js)을 따른다. 숫자를 바꾸려면 여기

## ── 카드 120종. 카드 번호 c는 0부터, 카드에 적힌 숫자는 c + 1 ──
const GR: Array[String] = ["노말", "레어", "초레어", "대박"]
const GC: Array[Color] = [Color("d9d6ca"), Color("4aa8ff"), Color("e04dff"), Color("ffc21f")] ## 등급 색
const FIRST: Array[int] = [0, 60, 90, 110, 120] ## 노말 1~60, 레어 61~90, 초레어 91~110, 대박 111~120
const N := 120
const VAL: Array[int] = [30, 200, 1200, 6000]
const HOT := 1.5

## ── 팩 세 가지. p는 낱팩의 [꽝, 초레어, 대박] 확률, up은 꽝마다 오르는 배수, fill은 앞쪽 카드의 등급 ──
## 꽝: 가장 좋은 카드가 노말이나 레어 / 당첨: 초레어나 대박
const LINES := [
	{n = "5장 팩", cards = 5, cost = 1000, p = [0.70, 0.25, 0.05], up = 0.2, fill = [0, 0, 0], low = 0.5},
	{n = "7장 팩", cards = 7, cost = 3000, p = [0.45, 0.28, 0.27], up = 0.4, fill = [0, 0, 0, 0, 1], low = 0.0},
	{n = "10장 팩", cards = 10, cost = 5000, p = [0.32, 0.20, 0.48], up = 0.8, fill = [0, 0, 0, 0, 0, 1, 1, 1], low = 0.0},
]
const PC: Array[Color] = [Color("e5382b"), Color("0f8f8c"), Color("6a35c9")]
const ROW := 5 ## 한 줄의 고리 수
const DEEP := 6 ## 고리 하나에 걸린 팩 수
const SECOND := 0.35 ## 가장 좋은 카드가 맨 뒤가 아니라 그 앞에서 나올 확률
const BOX := 20000
const BOX_N := 20
const BOX_KIND := [2, 1, 1, 1, 1] ## 상자의 당첨 팩. 나머지 15팩은 꽝
const BOX_PRIOR: Array = [0.75, 0.2, 0.05]
const BUS := 300
const START := 20000
const LOAN := 10000
const REPAY := 13000
const PEEK := 3 ## 가게마다 도구로 볼 수 있는 진열대 팩 수
const MAX_PACKS := 60

## ── 배수와 피버 (팩 종류마다 따로) ──
const MAX_MULT := 4.0
const FEVER := 3
const SLOTS := 5

## ── 도구 ──
const W: Array[float] = [16.50, 16.62, 16.67] ## 꽝, 초레어, 대박 팩의 평균 무게
const WSD := 0.08
const BEEP: Array[float] = [0.1, 0.85, 0.93]
const QUIRK_HIT := 0.8
const QUIRK_DUD := 0.38
const TOOLS := [
	{id = "loupe", n = "돋보기", cost = 2000, d = "인쇄가 어긋난 곳을 글자로 알려 줘요"},
	{id = "scale", n = "정밀 저울", cost = 7000, d = "0.01g까지 재요. 좋은 팩은 조금 무거워요"},
	{id = "metal", n = "금속 탐지기", cost = 12000, d = "초레어와 대박에 울려요. 가끔 헛울림도 있어요"},
	{id = "light", n = "LED 손전등", cost = 40000, d = "맨 뒤 카드의 등급이 색으로 비쳐 보여요"},
]

## ── 족보 ──
const HANDS := [
	{n = "노말 세쌍둥이", d = "같은 숫자의 노말 카드 3장", pay = 200, same = 0},
	{n = "레어 세쌍둥이", d = "같은 숫자의 레어 카드 3장", pay = 700, same = 1},
	{n = "초레어 세쌍둥이", d = "같은 숫자의 초레어 카드 3장", pay = 4000, same = 2},
	{n = "노말 줄줄이", d = "숫자가 이어진 노말 카드 4장", pay = 250, run = 0},
	{n = "레어 줄줄이", d = "숫자가 이어진 레어 카드 4장", pay = 900, run = 1},
	{n = "초레어 줄줄이", d = "숫자가 이어진 초레어 카드 4장", pay = 5500, run = 2},
	{n = "끝자리 맞추기", d = "끝자리가 같은 노말, 레어, 초레어, 대박 한 장씩", pay = 8000, tail = true},
]

## ── 꽂는 카드 16장. 등급마다 앞 번호 4장 ──
enum {UP, FREE, TRIO, TIP, KEEP, FINE, CHEAP, SEAL, LONG, SURE, DUDS, HAND, LEFT, WINS, LION, JACK}
const FX_OF := {0: UP, 1: FREE, 2: TRIO, 3: TIP, 60: KEEP, 61: FINE, 62: CHEAP, 63: SEAL, 90: LONG, 91: SURE, 92: DUDS, 93: HAND, 110: LEFT, 111: WINS, 112: LION, 113: JACK}
const FX: Array[String] = [
	"꽝마다 배수가 0.03 더 올라요", "다른 가게 가기가 공짜예요", "꽝 3번 연속마다 팩 값의 30%를 받아요", "꽝마다 팩 값의 5%를 받아요",
	"가게를 옮겨도 배수를 지켜요. 단, 피버 중인 배수는 잃어요", "저울 오차가 절반으로 줄어요", "상자 값이 1,500원 싸져요", "안 뜯고 파는 값이 20% 올라요",
	"피버가 3팩에서 4팩으로 늘어요", "탐지기가 꽝 팩에는 절대 안 울려요", "새 상자를 사면 꽝 팩 5개에 표시가 있어요", "족보 상금이 10% 올라요",
	"피버가 끝나도 올린 배수의 4분의 1이 남아요", "새 상자를 사면 당첨 팩 2개에 표시가 있어요", "새 상자마다 50%로 초레어 1장이 대박으로 바뀌어요. 대신 탐지기를 못 써요", "대박 카드의 배수 상금이 30% 올라요"]


static func gr(c: int) -> int: return 0 if c < FIRST[1] else 1 if c < FIRST[2] else 2 if c < FIRST[3] else 3
static func tail(c: int) -> int: return (c + 1) % 10
static func nm(c: int) -> String: return "%s %d번" % [GR[gr(c)], c + 1]
static func hot_name(h: int) -> String: return "끝자리 %d, %d" % [h, h + 5]
static func any(g: int) -> int: return randi_range(FIRST[g], FIRST[g + 1] - 1)


static func comma(v: float) -> String:
	var s := str(absi(int(v)))
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return ("-" if v < 0 else "") + s


static func won(v: float) -> String: return comma(v) + "원"
static func times(m: float) -> String: return ("%.1f배" if absf(m * 10 - roundf(m * 10)) < 0.01 else "%.2f배") % m


static func tool(id: String) -> Dictionary:
	for t in TOOLS:
		if t.id == id: return t
	return {}


## kind 0 꽝, 1 초레어, 2 대박. 카드는 넘기는 순서대로 담긴다
static func mk_pack(line: int, kind: int, quirk: Array) -> Dictionary:
	var l: Dictionary = LINES[line]
	var cards: Array[int] = []
	for g in l.fill: cards.append(any(g))
	var two := [1, 1]
	if line == 0: two = [1 if randf() < 0.3 else 0, 0 if randf() < l.low else 1]
	if kind: two[1] = kind + 1
	if two[0] > two[1]: two.reverse()
	if randf() < SECOND: two.reverse()
	for g in two: cards.append(any(g))
	var good := randf() < (QUIRK_HIT if kind else QUIRK_DUD)
	var f: Array[int] = [randi_range(0, 1), randi_range(0, 1)]
	f[quirk[line][0]] = quirk[line][1] if good else 1 - quirk[line][1]
	return {id = randi() * 1000 + randi_range(0, 999), line = line, kind = kind, cards = cards, f = f,
		w = snappedf(randfn(W[kind], WSD), 0.01), b = randf() < BEEP[kind], seen = {}, mark = 0}


## 팩에 든 가장 좋은 카드의 자리
static func best_at(p: Dictionary) -> int:
	var b := 0
	for i in p.cards.size(): if gr(p.cards[i]) >= gr(p.cards[b]): b = i
	return b


static func draw(p: Array) -> int:
	var r := randf()
	for i in p.size() - 1:
		r -= p[i]
		if r <= 0: return i
	return p.size() - 1


static func mk_loose(line: int, q: Array) -> Dictionary: return mk_pack(line, draw(LINES[line].p), q)


## 벽의 고리들. 맨 앞 팩만 진짜로 정해 두고 뒤는 개수만 센다
static func mk_wall(q: Array) -> Array:
	return range(LINES.size() * ROW).map(func(i): return {line = i / ROW, left = randi_range(3, DEEP), p = mk_loose(i / ROW, q)})


static func mk_box(q: Array, up := false) -> Array:
	var k := BOX_KIND.duplicate()
	if up: k[1] = 2
	while k.size() < BOX_N: k.append(0)
	k.shuffle()
	return k.map(func(x): return mk_pack(0, x, q))


## 카드 값의 평균 [꽝, 초레어, 대박]
static func ev(line: int) -> Array:
	var l: Dictionary = LINES[line]
	var a := 0.0
	for g in l.fill: a += VAL[g]
	a += 0.7 * VAL[0] + 0.3 * VAL[1] if line == 0 else float(VAL[1])
	return [a + l.low * VAL[0] + (1 - l.low) * VAL[1], a + VAL[2], a + VAL[3]]


static func prior(line: int) -> Array: return BOX_PRIOR if line == 0 else LINES[line].p


## 도구로 본 값. 잰 순간에 꽂혀 있던 카드의 효과가 그대로 남는다 (seen 값 2)
static func weight(p: Dictionary) -> float:
	return snappedf(W[p.kind] + (p.w - W[p.kind]) / 2, 0.01) if p.seen.get("scale") == 2 else p.w
static func beeps(p: Dictionary) -> bool: return p.b and (p.kind > 0 or p.seen.get("metal") != 2)


## 검사한 것으로 셈한 [꽝, 초레어, 대박] 확률
static func post(p: Dictionary, pr := []) -> Array:
	if pr.is_empty(): pr = prior(p.line)
	var a := [pr[0], pr[1], pr[2]]
	for i in 3:
		if p.mark and (p.mark == 1) != (i > 0): a[i] = 0.0
		if p.seen.has("scale"):
			var sd := WSD / (2 if p.seen.scale == 2 else 1)
			a[i] *= exp(-pow(weight(p) - W[i], 2) / (2 * sd * sd))
		if p.seen.has("metal"):
			var q: float = 0.0 if i == 0 and p.seen.metal == 2 else BEEP[i]
			a[i] *= q if beeps(p) else 1 - q
	var t: float = a[0] + a[1] + a[2]
	return a.map(func(x): return x / t) if t > 0 else pr


## 족보에 낼 카드. inv는 쓸 수 있는 장수, keep이면 한 장씩은 남긴다. 안 되면 빈 목록
static func hand_cards(h: Dictionary, inv: Array, keep := false) -> Array:
	var m := 1 if keep else 0
	var best := []
	var most := 0
	if h.has("same"):
		for c in range(FIRST[h.same], FIRST[h.same + 1]):
			if inv[c] >= 3 + m and inv[c] > most:
				most = inv[c]
				best = [c, c, c]
	elif h.has("run"):
		for c in range(FIRST[h.run], FIRST[h.run + 1] - 3):
			var n: int = mini(mini(inv[c], inv[c + 1]), mini(inv[c + 2], inv[c + 3]))
			if n > m and n > most:
				most = n
				best = [c, c + 1, c + 2, c + 3]
	else:
		for t in 10:
			var s := []
			for g in 4:
				var b := -1
				for c in range(FIRST[g], FIRST[g + 1]): if tail(c) == t and inv[c] > m and (b < 0 or inv[c] > inv[b]): b = c
				if b >= 0: s.append(b)
			if s.size() == 4: return s
	return best


## 족보 판에 보여 줄 카드와 지금 가졌는지 [[카드, 있음], ...]
static func hand_show(h: Dictionary, inv: Array) -> Array:
	var full := hand_cards(h, inv)
	var best := []
	var most := -1
	if h.has("same"):
		for c in range(FIRST[h.same], FIRST[h.same + 1]): if inv[c] > most:
			most = inv[c]
			best = [c, c, c]
		return range(3).map(func(i): return [best[i], most > i])
	if full: return full.map(func(c): return [c, true])
	if h.has("run"):
		for c in range(FIRST[h.run], FIRST[h.run + 1] - 3):
			var l := range(c, c + 4).map(func(x): return [x, inv[x] > 0])
			var n := l.filter(func(x): return x[1]).size()
			if n > most:
				most = n
				best = l
		return best
	for t in 10:
		var l := []
		for g in 4:
			var o := range(FIRST[g], FIRST[g + 1]).filter(func(c): return tail(c) == t)
			var mine := o.filter(func(c): return inv[c] > 0)
			l.append([mine[0], true] if mine else [o[0], false])
		var n := l.filter(func(x): return x[1]).size()
		if n > most:
			most = n
			best = l
	return best


## 팩 종류마다 좋은 팩에 잘 나타나는 인쇄 버릇 [띠(0)/별(1), 어느 쪽]
static func mk_quirk() -> Array:
	var o := [[0, 0], [0, 1], [1, 0], [1, 1]]
	o.shuffle()
	return o.slice(0, 3)
