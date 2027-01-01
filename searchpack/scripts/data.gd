extends RefCounted
## 게임 규칙과 숫자. 웹판 써치팩의 logic.js를 그대로 옮겼다. 숫자를 바꾸려면 여기

const GR: Array[String] = ["일반", "고급", "반짝", "대박"]
const SU: Array[String] = ["종이", "양철", "털실", "유리"]
const LN: Array[String] = ["가", "나", "다"]
const NAMES := [["딱지벌레", "종이배오리", "가오리연", "천장학"], ["병뚜껑게", "태엽쥐", "깡통로봇", "태엽고래"], ["단추무당", "실뭉치냥이", "누비부엉이", "봉제사자"], ["구슬달팽이", "병속개구리", "스노볼곰", "만화경나비"]]
const SC: Array[Color] = [Color("f7b267"), Color("9fb6c9"), Color("f3a6c4"), Color("7fd6d8")]
const PC: Array[Color] = [Color("e5382b"), Color("0f8f8c"), Color("7a3db8")]
const VAL: Array[int] = [50, 200, 1500, 8000]
## 카드 번호 = 재질*4 + 등급
const PACK := 1000
const BOX := 20000
const BOX_N := 20
const SHELF_N := 9
const BUS := 300
const START := 12000
const LOAN := 10000
const REPAY := 13000
const HOT := 1.5
const W: Array[float] = [16.50, 16.62, 16.67] ## 꽝, 반짝, 대박 팩의 평균 무게
const WSD := 0.08
const BEEP: Array[float] = [0.1, 0.85, 0.93]
const PRIOR: Array[float] = [0.75, 0.2, 0.05]
const LOOSE: Array[float] = [0.73, 0.23, 0.04]
const QUIRK_HIT := 0.8
const QUIRK_DUD := 0.38
const EV: Array[int] = [270, 1645, 8145]
const MAX_PACKS := 60
const TOOLS := [
	{id = "loupe", n = "돋보기", cost = 2000, d = "인쇄가 어긋난 곳을 글자로 알려 줘요"},
	{id = "scale", n = "정밀 저울", cost = 14000, d = "0.01g까지 재요. 반짝이는 카드는 조금 무거워요"},
	{id = "metal", n = "금속 탐지기", cost = 25000, d = "은박에 울려요. 가끔 헛울림도 있어요"},
	{id = "light", n = "LED 손전등", cost = 40000, d = "마지막 카드의 재질이 비쳐 보여요"},
]
const HANDS := [
	{n = "일반 세쌍둥이", d = "같은 일반 카드 3장", pay = 300, same = 0},
	{n = "고급 세쌍둥이", d = "같은 고급 카드 3장", pay = 1200, same = 1},
	{n = "반짝 세쌍둥이", d = "같은 반짝 카드 3장", pay = 8000, same = 2},
	{n = "일반 사총사", d = "일반 카드를 네 재질 모두", pay = 400, cards = [0, 4, 8, 12]},
	{n = "고급 사총사", d = "고급 카드를 네 재질 모두", pay = 1600, cards = [1, 5, 9, 13]},
	{n = "반짝 사총사", d = "반짝 카드를 네 재질 모두", pay = 12000, cards = [2, 6, 10, 14]},
	{n = "종이 한 가족", d = "종이 카드를 일반부터 대박까지", pay = 18000, cards = [0, 1, 2, 3]},
	{n = "양철 한 가족", d = "양철 카드를 일반부터 대박까지", pay = 18000, cards = [4, 5, 6, 7]},
	{n = "털실 한 가족", d = "털실 카드를 일반부터 대박까지", pay = 18000, cards = [8, 9, 10, 11]},
	{n = "유리 한 가족", d = "유리 카드를 일반부터 대박까지", pay = 18000, cards = [12, 13, 14, 15]},
]


static func suit(c: int) -> int: return c >> 2
static func gr(c: int) -> int: return c & 3
static func nm(c: int) -> String: return NAMES[c >> 2][c & 3]


static func comma(v: float) -> String:
	var s := str(absi(int(v)))
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return ("-" if v < 0 else "") + s


static func won(v: float) -> String: return comma(v) + "원"


static func tool(id: String) -> Dictionary:
	for t in TOOLS:
		if t.id == id: return t
	return {}


static func mk_pack(line: int, kind: int, quirk: Array) -> Dictionary:
	var cards: Array[int] = [randi_range(0, 3) * 4, randi_range(0, 3) * 4 + (1 if randf() < 0.3 else 0)]
	cards.append(randi_range(0, 3) * 4 + ((0 if randf() < 0.5 else 1) if kind == 0 else kind + 1))
	var good := randf() < (QUIRK_HIT if kind else QUIRK_DUD)
	var f: Array[int] = [randi_range(0, 1), randi_range(0, 1)]
	f[quirk[line][0]] = quirk[line][1] if good else 1 - quirk[line][1]
	return {id = randi() * 1000 + randi_range(0, 999), line = line, kind = kind, cards = cards, f = f,
		w = snappedf(randfn(W[kind], WSD), 0.01), b = randf() < BEEP[kind], seen = {}}


static func draw(p: Array) -> int:
	var r := randf()
	for i in p.size() - 1:
		r -= p[i]
		if r <= 0: return i
	return p.size() - 1


static func mk_shelf(q: Array) -> Array:
	var l := randi_range(0, 2)
	return range(SHELF_N).map(func(_i): return mk_pack(l, draw(LOOSE), q))


static func mk_box(q: Array, l: int) -> Array:
	var k := [2, 1, 1, 1, 1]
	while k.size() < BOX_N: k.append(0)
	k.shuffle()
	return k.map(func(x): return mk_pack(l, x, q))


## 검사한 것으로 셈한 꽝, 반짝, 대박 확률
static func post(p: Dictionary, pr := PRIOR) -> Array:
	var a := [pr[0], pr[1], pr[2]]
	for i in 3:
		if p.seen.has("scale"): a[i] *= exp(-pow(p.w - W[i], 2) / (2 * WSD * WSD))
		if p.seen.has("metal"): a[i] *= BEEP[i] if p.b else 1 - BEEP[i]
	var t: float = a[0] + a[1] + a[2]
	return a.map(func(x): return x / t)


## 안 뜯고 팔 때 받는 값
static func sealed(p: Dictionary) -> int:
	var a := post(p)
	return maxi(100, roundi((a[0] * EV[0] + a[1] * EV[1] + a[2] * EV[2]) * 0.9 / 50.0) * 50)


## 족보에 낼 카드. spare면 한 장씩은 남기고 겹친 카드만으로 되는지 본다. 안 되면 빈 목록
static func hand_cards(h: Dictionary, inv: Array, spare := false) -> Array:
	var m := 1 if spare else 0
	if h.has("cards"):
		return h.cards if h.cards.all(func(c): return inv[c] > m) else []
	var best := -1
	for s in 4:
		var c: int = s * 4 + h.same
		if inv[c] >= 3 + m and (best < 0 or inv[c] > inv[best]): best = c
	return [] if best < 0 else [best, best, best]


## 라인마다 좋은 팩에 잘 나타나는 인쇄 버릇 [띠(0)/별(1), 어느 쪽]
static func mk_quirk() -> Array:
	var o := [[0, 0], [0, 1], [1, 0], [1, 1]]
	o.shuffle()
	return o.slice(0, 3)
