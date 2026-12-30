extends RefCounted
## 게임의 숫자와 이름을 모아 둔 곳. 가격이나 확률을 바꾸고 싶으면 여기부터 보세요.

const GOAL := 5000000.0 ## 탈출에 필요한 저금
const PRICE: Array[int] = [100, 500, 2500, 12500, 60000] ## 고액 복권 단계별 한 장 값

## 색 팔레트. 화면에는 이 색만 쓴다.
const P := {
	k = Color("1c1418"), k2 = Color("33202a"), b1 = Color("5a2d34"), b2 = Color("6f3a3c"), b3 = Color("84494a"),
	w1 = Color("8a4f33"), w2 = Color("b0693f"), w3 = Color("cf8a52"), w4 = Color("e6ab6c"),
	cr = Color("fff1d0"), cr2 = Color("e2cba0"), cr3 = Color("b89c78"),
	g1 = Color("a8641c"), g2 = Color("e39b22"), g3 = Color("ffd23f"), g4 = Color("fff3a0"),
	r1 = Color("8f1f33"), r2 = Color("d8413f"), r3 = Color("ff7a5c"),
	s1 = Color("17405c"), s2 = Color("2b7fb0"), s3 = Color("62c4ea"),
	n1 = Color("1f5a3c"), n2 = Color("3f9a55"), n3 = Color("8fd66a"),
	m1 = Color("4b4650"), m2 = Color("77727c"), m3 = Color("a9a5ac"), m4 = Color("d6d3d4"), wh = Color("ffffff"),
}
## [어두운 색, 중간 색, 밝은 색]
const COL := {
	cash = [P.g1, P.g2, P.g3], stock = [P.s1, P.s2, P.s3], mach = [P.r1, P.r2, P.r3],
	green = [P.n1, P.n2, P.n3], gray = [P.m1, P.m2, P.m3], menu = [P.w1, P.b3, P.w3],
}

## 장비 강화. cost는 단계별 가격.
const UP := [
	{id = "brush", n = "긁개", d = "한 번에 더 넓게", cost = [400, 5000, 60000]},
	{id = "sell", n = "자동 교환", d = "다 긁으면 저절로 교환", cost = [1500]},
	{id = "coin", n = "동전 투입기", d = "기계 자동 + 돈 분배", cost = [6000]},
	{id = "tier", n = "고액 복권", d = "판돈과 상금 5배", cost = [2000, 14000, 70000, 300000]},
	{id = "bot", n = "자동 매매기", d = "주식을 알아서 거래", cost = [25000]},
	{id = "fast", n = "투입기 모터", d = "동전을 더 빨리 넣음", cost = [12000, 150000]},
]
const BRUSH: Array[int] = [7, 12, 18, 26] ## 긁개 단계별 반지름
const FEED_TIME: Array[float] = [1.1, 0.6, 0.3] ## 투입기 모터 단계별 간격(초)

## 기계: 이름, 여는 값, 화면 위치
const M := {
	push = {n = "동전 밀기", c = 600, r = Rect2(4, 4, 152, 132)},
	plinko = {n = "구슬 배수", c = 9000, r = Rect2(160, 4, 122, 132)},
	wheel = {n = "룰렛", c = 35000, r = Rect2(286, 4, 116, 132)},
	slot = {n = "슬롯머신", c = 2500, r = Rect2(406, 4, 230, 132)},
	gacha = {n = "뽑기", c = 4500, r = Rect2(4, 142, 130, 166)},
	stock = {n = "주식", c = 15000, r = Rect2(188, 140, 232, 84)},
}
const PLAY: Array[String] = ["push", "plinko", "wheel", "slot"] ## 동전을 넣는 기계

const BINS: Array[float] = [7.0, 2.0, 0.6, 0.3, 0.6, 2.0, 7.0] ## 구슬 배수판
const WH := [{n = "빨강", m = 1.9}, {n = "파랑", m = 2.8}, {n = "황금", m = 5.6}] ## 룰렛 배수
const RING: Array[int] = [0, 1, 0, 2, 0, 1, 0, 1, 0, 2, 0, 1] ## 룰렛 칸 색 순서
const PUSH_FRONT := 105.0 ## 동전이 떨어지는 앞 끝

## 장신구: m은 효과를 받는 곳, b는 효과 크기, g는 희귀도(0 흔함, 1 좋음, 2 희귀)
const DECO := [
	{n = "돌멩이", m = "", b = 0.0, g = 0}, {n = "선인장", m = "stock", b = 0.08, g = 0},
	{n = "오리 인형", m = "plinko", b = 0.08, g = 0}, {n = "버섯 램프", m = "push", b = 0.08, g = 0},
	{n = "고양이상", m = "ticket", b = 0.12, g = 1}, {n = "네잎 화분", m = "slot", b = 0.15, g = 1},
	{n = "지구본", m = "wheel", b = 0.15, g = 1}, {n = "황금 돼지", m = "all", b = 0.15, g = 2},
]
const DECO_VALUE: Array[float] = [1.0, 2.8, 9.0] ## 희귀도별 판매가 (복권 값의 몇 배)
const SHELF := 6 ## 선반 칸 수
const DECO_TARGET := {ticket = "복권", stock = "주식", plinko = "구슬", push = "동전 밀기", slot = "슬롯", wheel = "룰렛", all = "모든 수입"}
const TICKET_NAME := {cash = "현금 복권", stock = "주식 복권", mach = "기계 복권"}


## 돈을 읽기 쉽게: 9,500원 / 3.5만원 / 1.2억원
static func won(v: float) -> String:
	var n := int(floorf(v))
	if n < 10000:
		return comma(n) + "원"
	if n < 100000000:
		if n < 1000000:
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
