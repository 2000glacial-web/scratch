extends RefCounted
## 게임의 숫자와 이름을 모아 둔 곳. 돈의 단위는 원이고, 동전 하나가 1원이다.
## 숫자를 바꾸면 tests/bot.gd로 클리어 시간을 다시 재 보세요.

## 탈출문의 자물쇠 5개. 기한도 벌칙도 없다. 뒤의 가격은 방향만 잡아 둔 값이다
const LOCKS: Array[int] = [3000, 30000, 200000, 1000000, 4000000]
const STAGE := 1 ## 지금 풀 수 있는 자물쇠 수. 나머지는 아직 만드는 중
const OPEN_AT := {slot = 0, push = 1, stock = 2, wheel = 3, plinko = 4} ## 자물쇠를 몇 개 풀면 열리는지
const EXTRA := false ## 음식, 배고픔, 뽑기, 장신구. 첫 단계에서는 숨겨 둔다

const START := 100.0 ## 처음 가진 돈
const SIZE: Array[int] = [10, 30] ## 복권 한 장 값: 보통, 큰 복권
const BET: Array[int] = [10, 20, 50, 100] ## 기계에 한 번 거는 돈
const BET_CAP := 0.05 ## 가진 돈의 이만큼까지만 걸 수 있다. 가장 싼 것은 언제나 된다

## 강화. cost는 단계별 가격
const UP := [
	{id = "brush", n = "긁개", d = "더 넓게 긁어요", cost = [80]},
	{id = "size", n = "큰 복권", d = "한 장에 30원짜리 복권을 살 수 있어요", cost = [200]},
	{id = "auto", n = "복권 자동 판매", d = "다 긁은 복권이 저절로 팔려요", cost = [350]},
	# 여기부터는 다음 단계에서 상점에 놓는다
	{id = "band", n = "고무줄", d = "쌓아 둔 복권을 한 묶음으로 팔아요", cost = [250]},
	{id = "rat", n = "생쥐", d = "긁은 복권을 물어 가서 팔아요", cost = [700, 6000, 50000]},
	{id = "crane", n = "꼬마 크레인", d = "바닥에 떨어진 돈을 쓸어 와요", cost = [1800, 12000, 90000]},
	{id = "feed", n = "동전 투입기", d = "기계에 저절로 돈을 넣어요", cost = [4500, 40000, 450000, 2500000]},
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
const AUTO_TIME := 0.7 ## 자동 판매기가 한 장 넣는 데 걸리는 시간
const RAT_TIME: Array[float] = [0.0, 7.0, 4.0, 2.2] ## 쥐가 한 장 파는 데 걸리는 시간
const CRANE_TIME: Array[float] = [0.0, 9.0, 6.0, 3.6] ## 크레인이 복도를 한 번 지나는 시간
const FEED_TIME: Array[float] = [0.0, 1.6, 1.0, 0.6, 0.38] ## 투입기가 한 번 넣는 간격

## 기계 이름
const M := {
	push = {n = "동전 밀기"},
	slot = {n = "슬롯머신"},
	plinko = {n = "구슬 배수"},
	wheel = {n = "룰렛"},
	gacha = {n = "뽑기"},
	stock = {n = "주식"},
}
const PLAY: Array[String] = ["push", "plinko", "wheel", "slot"] ## 돈을 넣는 기계 (왼쪽부터)

## 기계 강화: 그 기계의 복권을 STAMP장 긁을 때마다 상금이 BOOST만큼, BOOST_MAX번까지 커진다
const STAMP := 3
const BOOST := 0.1
const BOOST_MAX := 10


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



## 복권: m은 키워 주는 기계, prize는 [산 값의 몇 배, 확률]이고 나머지는 꽝
const TICKET := {
	cash = {n = "행운 복권", m = "", prize = [[1, 0.32], [2, 0.22], [5, 0.09], [10, 0.018], [50, 0.002]]},
	slot = {n = "슬롯 복권", m = "slot", prize = [[1, 0.35], [2, 0.22], [5, 0.07], [10, 0.01]]},
	push = {n = "푸셔 복권", m = "push", prize = [[1, 0.35], [2, 0.22], [5, 0.07], [10, 0.01]]},
}
const FREE_LEAST := 2 ## 공짜 복권은 적어도 산 값의 두 배(20원)가 나온다
## 복권 종류마다 다른 그림 (art/icons.png의 칸 번호)
const PICS := {
	cash = [0, 1, 2, 3, 4, 5, 6, 7],
	slot = [8, 9, 10, 11, 12, 13, 14, 15],
	push = [16, 17, 18, 19, 20, 21, 22, 23],
}

## 음식: k는 나오는 곳(food 음식 뽑기, drink 음료 뽑기, shop 상점), full은 배를 채우는 양, fx는 효과
const FOOD := [
	{id = "rice", n = "주먹밥", k = "food", full = 45, fx = ""},
	{id = "egg", n = "삶은 달걀", k = "food", full = 40, fx = ""},
	{id = "bun", n = "단팥빵", k = "food", full = 45, fx = ""},
	{id = "ramen", n = "컵라면", k = "food", full = 55, fx = "ramen"},
	{id = "tea", n = "보리차", k = "drink", full = 25, fx = ""},
	{id = "milk", n = "흰 우유", k = "drink", full = 30, fx = ""},
	{id = "coffee", n = "캔커피", k = "drink", full = 20, fx = "coffee"},
	{id = "soju", n = "소주", k = "drink", full = 20, fx = "soju"},
	{id = "energy", n = "에너지 음료", k = "drink", full = 20, fx = "energy"},
	{id = "bread", n = "식빵", k = "shop", full = 40, fx = ""},
	{id = "water", n = "생수", k = "shop", full = 20, fx = ""},
]
const FX := { ## 효과: 몇 초 동안, 무엇이 좋은지, 끝나기 전에 또 먹으면 어떻게 되는지
	coffee = {t = 120.0, good = "긁개가 1.5배 넓게 긁어요", bad = "손이 떨려요"},
	soju = {t = 120.0, good = "큰 당첨이 더 잘 나와요", bad = "눈앞이 흔들려요"},
	ramen = {t = 120.0, good = "꽝 게이지가 2배로 차요", bad = "졸려서 눈이 감겨요"},
	energy = {t = 60.0, good = "모든 기계가 빨라져요", bad = "약발이 떨어지면 한동안 느려져요"},
}
const TIRED := 40.0 ## 에너지 음료가 끝난 뒤 느려지는 시간
const LUCKY := 0.012 ## 소주: 기계 한 판이 큰 당첨이 될 확률
const FULL := 100.0
const HUNGER := 4.5 / 60.0 ## 1초에 줄어드는 배. 한 끼로 10분쯤 버틴다
const HUNGRY := 25.0 ## 이보다 배가 고프면 긁는 손이 느려진다
const BAG := 3 ## 음식을 넣어 둘 칸
const GORGE := 3 ## GORGE_T초 안에 이만큼 먹으면 기절한다
const GORGE_T := 60.0
const FAINT_SKIP := 180.0 ## 기절하면 훌쩍 지나가는 시간(초)
const FAINT_LOSS := 0.2 ## 기절하는 동안 없어지는 바닥 돈
const SHOP_FOOD := {bread = 2, water = 1} ## 상점 음식 값 (판돈의 몇 배)

## 뽑기 9대: 윗줄 음식, 가운데 줄 음료, 아랫줄 장신구. 오른쪽일수록 비싸고 좋은 것이 잘 나온다
const GACHAS := 9
const ROW: Array[String] = ["food", "drink", "deco"]
const ROW_NAME: Array[String] = ["음식", "음료", "장신구"]
const CAP_COST: Array[int] = [2, 4, 8] ## 한 번 값 (판돈의 몇 배)
const CAP_FX: Array[float] = [0.25, 0.5, 0.8] ## 효과 있는 음식이 나올 확률
const CAP_RARE := [[0.75, 0.22, 0.03], [0.5, 0.42, 0.08], [0.2, 0.6, 0.2]] ## 장신구 희귀도별 확률

## 장신구: 돈을 더 벌어 주지는 않는다. g는 희귀도(0 흔함, 1 좋음, 2 희귀), d는 방에 놓았을 때
const DECO := [
	{n = "돌멩이", g = 0, d = "아무 일도 하지 않아요. 그래도 듬직해요"}, {n = "선인장", g = 0, d = "누르면 부르르 떨어요"},
	{n = "오리 인형", g = 0, d = "누르면 꽥 하고 울어요"}, {n = "버섯 램프", g = 0, d = "놓은 자리가 밝아져요. 누르면 끄고 켜요"},
	{n = "고양이상", g = 1, d = "누르면 야옹 하고 인사해요"}, {n = "네잎 화분", g = 1, d = "누르면 잎이 살랑거려요"},
	{n = "지구본", g = 1, d = "천천히 돌아요. 누르면 쌩쌩 돌아요"}, {n = "황금 돼지", g = 2, d = "혼자 반짝여요. 누르면 꿀꿀거려요"},
]
const RARE_NAME: Array[String] = ["흔함", "좋음", "희귀"]
const DECO_VALUE: Array[float] = [0.6, 3.0, 15.0] ## 희귀도별 판매가 (뽑을 때 판돈의 몇 배)
const SHELF := 8
## 세트: 선반에 함께 있으면 겉모습이 바뀐다
const SETS := {
	animal = {n = "동물 세트", has = [2, 4, 7], d = "생쥐가 모자를 써요"},
	plant = {n = "식물 세트", has = [1, 3, 5], d = "꼬마 크레인에 꽃이 피어요"},
	trip = {n = "여행 세트", has = [0, 6], d = "뽑기 벽에 깃발 장식이 걸려요"},
}


static func food(id: String) -> Dictionary:
	for f in FOOD:
		if f.id == id:
			return f
	return {}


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
