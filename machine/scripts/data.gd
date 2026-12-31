extends RefCounted
## 값, 확률, 크기. 숫자를 바꾸려면 여기만 고친다

const R := 0.11 ## 동전 반지름
const START := 500 ## 시작 돈
const PICKUP := 20 ## 돈이 다 떨어지면 바닥에서 줍는 10원짜리 개수
const STUCK := 30.0 ## 이만큼 한자리에 걸려 있는 동전은 내 돈으로 돌려준다
const RATE := 5.0 ## 누르고 있을 때 1초에 넣는 동전 수
const MOST := 500 ## 기계 안에 한꺼번에 있는 동전. 넘으면 뒤의 동전은 나올 차례를 기다린다

## 동전 종류. 마지막 하나는 룰렛의 10배로만 볼 수 있다
const VALUE: Array[int] = [10, 100, 1000, 10000, 100000, 1000000]
const COLOR: Array[Color] = [Color(0.86, 0.36, 0.14), Color(0.72, 0.8, 0.9), Color(1.0, 0.66, 0.06), Color(0.1, 0.8, 0.34), Color(0.98, 0.08, 0.14), Color(0.5, 0.26, 1.0)]
const HOLE: Array[int] = [0, 800, 10000, 120000, 1500000] ## 그 동전을 넣을 수 있게 구멍을 넓히는 값

## 벽: 너비, 부품을 붙이는 높이, 값
const WALLS := [[3.8, 4.6, 0], [6.0, 6.8, 400], [8.6, 9.0, 5000], [12.0, 11.6, 60000]]
const BIN := 1.5 ## 돈통 높이

const KINDS := ["peg", "fork", "slot", "pusher", "wheel"]
const NAME := {peg = "못", fork = "갈림길", slot = "슬롯", pusher = "코인푸셔", wheel = "룰렛"}
const PRICE := {peg = 10, fork = 80, slot = 150, pusher = 120, wheel = 3000}
const GROW := {peg = 1.15, fork = 1.5, slot = 1.5, pusher = 1.5, wheel = 4.0} ## 하나 살 때마다 값이 이만큼 곱해진다
const SIZE := {peg = Vector2(0.3, 0.3), fork = Vector2(1.5, 1.6), slot = Vector2(1.5, 1.82), pusher = Vector2(2.6, 1.1), wheel = Vector2(1.6, 2.22)}

const FORK_X := 5 ## 금색 구멍에 들어가면 나오는 동전
const SLOT_X := 20 ## 같은 그림 셋
const SLOT_7 := 100 ## 7 셋
const SLOT_T := 0.9 ## 한 번 도는 시간
const PUSH_EACH := 5 ## 이만큼 나갈 때마다 한 개 더
const PUSH_T := 8.0 ## 모으는 시간
const POCKETS := 24 ## 룰렛 칸. 그중 하나만 금색
const WHEEL_EAT := 12 ## 동전을 이만큼 먹어야 한 번 돈다
const WHEEL_T := 4.0


static func price(kind: String, n: int) -> int:
	var p: float = PRICE[kind] * pow(GROW[kind], n)
	var unit := pow(10.0, maxf(1.0, floorf(log(p) / log(10.0)) - 1.0))
	return int(roundf(p / unit) * unit)


static func comma(n: int) -> String:
	var s := str(absi(n))
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return ("-" if n < 0 else "") + s


## 1만부터는 만 단위로 짧게
static func won(n: int) -> String:
	if n >= 100000000:
		return "%s억원" % _cut(n / 100000000.0)
	if n >= 100000:
		return "%s만원" % _cut(n / 10000.0)
	return comma(n) + "원"


static func _cut(x: float) -> String:
	return comma(int(x)) if x >= 100.0 or is_equal_approx(x, roundf(x)) else "%.1f" % (floorf(x * 10.0) / 10.0)
