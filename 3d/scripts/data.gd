extends RefCounted
## 게임의 숫자와 이름을 모아 둔 곳. 돈의 단위는 원이고, 동전 하나가 1원이다.
## 숫자를 바꾸면 tests/bot.gd로 클리어 시간을 다시 재 보세요.

const GOAL := 5000000.0 ## 탈출문을 여는 데 필요한 돈
const START := 60.0 ## 처음 가진 돈
const PRICE: Array[int] = [10, 25, 60, 150, 400, 1000, 2500, 6000] ## 판돈 단계: 복권 한 장 값이자 기계에 한 번 넣는 돈

## 강화. cost는 단계별 가격
const UP := [
	{id = "brush", n = "긁개", d = "더 넓게 긁어요", cost = [120, 9000]},
	{id = "tier", n = "판돈 올리기", d = "복권과 기계의 판돈이 커져요", cost = [450, 3300, 14000, 55000, 200000, 600000, 1500000]},
	{id = "band", n = "고무줄", d = "쌓아 둔 복권을 한 묶음으로 팔아요", cost = [250]},
	{id = "kind", n = "새 복권", d = "살 수 있는 복권 종류가 늘어요", cost = [250, 5000]},
	{id = "rat", n = "생쥐", d = "긁은 복권을 물어 가서 팔아요", cost = [700, 6000, 50000]},
	{id = "crane", n = "꼬마 크레인", d = "바닥에 떨어진 돈을 쓸어 와요", cost = [1800, 12000, 90000]},
	{id = "feed", n = "동전 투입기", d = "기계에 저절로 돈을 넣어요", cost = [4500, 28000, 150000, 600000]},
	{id = "pins", n = "구슬 판", d = "", cost = [2500, 7000, 18000, 30000]},
	{id = "s_swap", n = "그림 바꾸기", d = "", cost = [400, 1500, 6000, 25000, 90000]},
	{id = "s_devil", n = "도깨비 게이지", d = "", cost = [700, 7000, 45000]},
	{id = "s_wild", n = "만능 그림", d = "", cost = [1000, 9000, 60000]},
	{id = "s_hold", n = "릴 붙잡기", d = "", cost = [1500, 13000, 75000]},
	{id = "s_combo", n = "겹줄 보너스", d = "", cost = [2500, 32000]},
	{id = "bot", n = "자동 매매기", d = "주식을 알아서 사고팔아요", cost = [60000]},
]
const BRUSH_NAME: Array[String] = ["동전", "껌 스크래퍼", "대왕 스크래퍼"]
const BRUSH_NOTE: Array[String] = ["", "두 번 밀면 한 장이 다 긁혀요", "한 번만 밀면 한 장이 다 긁혀요"]
const BRUSH: Array[float] = [9.0, 50.0, 100.0] ## 긁개 단계별 반지름 (복권 그림의 점 단위)
const RAT_TIME: Array[float] = [0.0, 7.0, 4.0, 2.2] ## 쥐가 한 장 파는 데 걸리는 시간
const CRANE_TIME: Array[float] = [0.0, 9.0, 6.0, 3.6] ## 크레인이 복도를 한 번 지나는 시간
const FEED_TIME: Array[float] = [0.0, 1.6, 1.0, 0.6, 0.38] ## 투입기가 한 번 넣는 간격

## 기계: 이름, 여는 값, 강화 첫 가격
const M := {
	push = {n = "동전 밀기", c = 100, up = 80},
	slot = {n = "슬롯머신", c = 400, up = 250},
	plinko = {n = "구슬 배수", c = 2000, up = 1200},
	wheel = {n = "룰렛", c = 7500, up = 3500},
	gacha = {n = "뽑기", c = 1000, up = 0},
	stock = {n = "주식", c = 4000, up = 0},
}
const PLAY: Array[String] = ["push", "plinko", "wheel", "slot"] ## 돈을 넣는 기계 (왼쪽부터)

## 기계 강화: 한 단계마다 상금 1.1배, 5단계마다 1.25배
const MAX_LV := 15
const STEP_UP := 1.1
const STEP_BIG := 1.25
const LV_COST := 1.85 ## 다음 단계 가격이 커지는 비율


static func level_mult(lv: int) -> float:
	var big := lv / 5
	return pow(STEP_UP, lv - big) * pow(STEP_BIG, big)


## 칸에 적을 짧은 배수: 0.45, 1.5, 13
static func short(v: float) -> String:
	return str(int(roundf(v))) if v >= 10 else ("%.1f" % v if v >= 1 else "%.2f" % v).trim_suffix("0").trim_suffix(".")


## 처음 10번은 합쳐서 꼭 이득이 되게 한다 (넣은 돈의 몇 배 이상)
const FIRST := 10
const FIRST_SUM := 14.0
## 꽝 게이지: 꽝마다 조금씩 차고, 가득 차면 다음 판은 큰 당첨
const GAUGE := {push = 30.0, plinko = 60.0, wheel = 40.0, slot = 60.0}

## 구슬 배수판: 상점에서 칸을 3, 5, 7, 9개로 늘린다. 못은 칸보다 한 줄 적고, 확률은 진짜 못판처럼 반반씩 떨어지는 이항분포
## 새 칸은 양 끝에 붙고 가장 크다. 평균은 단계마다 커진다. g는 1배 미만일 때 차는 게이지
const PIN := [
	{b = [1.5, 0.7, 1.5], g = 3.0},
	{b = [3.0, 1.1, 0.5, 1.1, 3.0], g = 2.5},
	{b = [7.0, 1.6, 0.9, 0.5, 0.9, 1.6, 7.0], g = 1.18},
]
## 9칸: 위험도 세 가지는 평균이 같고 들쭉날쭉한 정도만 다르다. 위험도 조절기를 사기 전에는 보통이다
const RISK := [
	{n = "낮음", b = [5.6, 2.6, 1.4, 1.0, 0.6, 1.0, 1.4, 2.6, 5.6], g = 5.5},
	{n = "보통", b = [13.0, 3.5, 1.5, 0.8, 0.45, 0.8, 1.5, 3.5, 13.0], g = 0.91},
	{n = "높음", b = [29.0, 5.0, 1.7, 0.35, 0.2, 0.35, 1.7, 5.0, 29.0], g = 0.41},
]
const HOP := {2: 0.42, 4: 0.32, 6: 0.26, 8: 0.23} ## 구슬이 못 한 줄을 지나는 시간 (못 줄 수마다)

## 유럽식 룰렛: 0부터 36까지 37칸
const RING: Array[int] = [0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26]
const RED: Array[int] = [1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36]
const BLACK: Array[int] = [2, 4, 6, 8, 10, 11, 13, 15, 17, 20, 22, 24, 26, 28, 29, 31, 33, 35]
const WHEEL_T := 3.8 ## 공을 던져서 칸에 멈출 때까지


## 건 숫자가 n개면 36/n배를 돌려받는다 (한 숫자 35대 1, 두 숫자 17대 1, ... 빨강 1대 1)
static func bet_mult(w: Array) -> float:
	return 36.0 / w.size()


static func bet_name(w: Array) -> String:
	var a := w.duplicate()
	a.sort()
	if a.size() == 18:
		for q in [[RED, "빨강"], [BLACK, "검정"]]:
			if a == Array(q[0]):
				return q[1]
		return "1~18" if a[-1] == 18 else "19~36" if a[0] == 19 else "홀수" if a[0] == 1 else "짝수"
	if a.size() == 12:
		return "%d~%d" % [a[0], a[-1]] if a[1] == a[0] + 1 else "세로줄 %d" % a[0]
	return ", ".join(a.map(func(n): return str(n)))


## 슬롯머신: 그림이 가로 3칸, 세로 3줄로 보이고 가로 3줄과 대각선 2줄이 모두 당첨 줄이다
enum {STAR, SEVEN, PIG, CLOVER, BELL, CHERRY, WILD}
const REEL_LEN := 36 ## 릴 하나의 칸 수
const REEL: Array[int] = [2, 3, 4, 7, 8, 12, 0] ## 처음에 그림마다 몇 칸인지
const SLOT_PAY: Array[float] = [150.0, 50.0, 20.0, 5.0, 2.0, 1.0, 150.0] ## 한 줄에 셋이 같을 때
const SLOT_NAME: Array[String] = ["별", "7", "돼지", "클로버", "종", "체리", "만능"]
const LINES := [[0, 0, 0], [1, 1, 1], [2, 2, 2], [0, 1, 2], [2, 1, 0]] ## 줄마다 릴 세 개의 높이 (0이 위)
const SWAP: Array[int] = [CLOVER, PIG, CLOVER, SEVEN, PIG] ## 그림 바꾸기: 체리 한 칸이 이 그림으로
const WILD_AT: Array[int] = [1, 0, 2] ## 만능 그림을 넣는 릴의 차례
const HOLD: Array[int] = [0, 20, 12, 7] ## 릴 붙잡기를 다시 쓸 때까지의 판 수
const COMBO: Array[int] = [1, 2, 3] ## 겹줄 보너스: 맞은 줄 수만큼 곱하되 여기까지
const DEVIL: Array[int] = [0, 3, 5, 8] ## 도깨비 게이지: 가득 찬 뒤 당첨금이 2배인 판 수

static var _strips := {}


## 릴 세 개의 그림 차례. 그림을 고르게 흩어 놓고, 가운데 릴은 거꾸로 감는다
static func strips(swap: int, wild: int) -> Array:
	var key := swap * 10 + wild
	if not _strips.has(key):
		var out := []
		for r in 3:
			var c := REEL.duplicate()
			for i in swap:
				c[CHERRY] -= 1
				c[SWAP[i]] += 1
			if WILD_AT.find(r) < wild:
				c[CHERRY] -= 1
				c[WILD] += 1
			var at := []
			for q in c.size():
				for k in c[q]:
					at.append([fposmod((k + 0.5) / c[q] + q * 0.137, 1.0), q])
			at.sort()
			var st := at.map(func(a): return a[1])
			if r == 1:
				st.reverse()
			out.append(st)
		_strips[key] = out
	return _strips[key]



## 복권 상금: [판돈의 몇 배, 확률]. 나머지는 꽝
const PRIZE := [[1, 0.24], [2, 0.14], [5, 0.045], [20, 0.011], [100, 0.0016], [1000, 0.0001]]
const TICKET_NAME := {cash = "행운 복권", stock = "주식 복권", mach = "기계 복권"}
## 복권 종류마다 다른 그림 (art/icons.png의 칸 번호)
const PICS := {
	cash = [0, 1, 2, 3, 4, 5, 6, 7],
	stock = [8, 9, 10, 11, 12, 13, 14, 15],
	mach = [16, 17, 18, 19, 20, 21, 22, 23],
}

## 장신구: m은 효과를 받는 곳, b는 효과 크기, g는 희귀도(0 흔함, 1 좋음, 2 희귀)
const DECO := [
	{n = "돌멩이", m = "", b = 0.0, g = 0}, {n = "선인장", m = "stock", b = 0.08, g = 0},
	{n = "오리 인형", m = "plinko", b = 0.08, g = 0}, {n = "버섯 램프", m = "push", b = 0.08, g = 0},
	{n = "고양이상", m = "ticket", b = 0.12, g = 1}, {n = "네잎 화분", m = "slot", b = 0.15, g = 1},
	{n = "지구본", m = "wheel", b = 0.15, g = 1}, {n = "황금 돼지", m = "all", b = 0.15, g = 2},
]
const DECO_VALUE: Array[float] = [1.0, 2.8, 9.0] ## 희귀도별 판매가 (판돈의 몇 배)
const SHELF := 6
const GACHAS := 9 ## 왼쪽 벽의 뽑기 기계 수
const DECO_TARGET := {ticket = "복권", stock = "주식", plinko = "구슬", push = "동전 밀기", slot = "슬롯", wheel = "룰렛", all = "모든 수입"}

## 바닥에 떨어지는 돈의 모양과 값
const MONEY: Array[int] = [1, 10, 100, 1000, 10000, 100000, 1000000]
const MONEY_NAME: Array[String] = ["동전", "지폐", "지폐 다발", "큰 다발", "금괴", "큰 금괴", "보석"]


## 돈을 읽기 쉽게: 9,500원 / 3.5만원 / 1.2억원
static func won(v: float) -> String:
	var n := int(floorf(v + 0.0001))
	if n < 100000:
		return comma(n) + "원"
	if n < 100000000:
		if n < 10000000:
			return tenth(n / 1000) + "만원"
		return comma(n / 10000) + "만원"
	return tenth(n / 10000000) + "억원"


static func comma(n: int) -> String:
	var s := str(absi(n))
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return ("-" if n < 0 else "") + s


## 35 -> "3.5", 40 -> "4"
static func tenth(n: int) -> String:
	return comma(n / 10) + ("" if n % 10 == 0 else "." + str(n % 10))
