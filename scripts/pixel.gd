extends Node2D
## 도트 그리기 도구와 작은 그림들(동전, 지폐, 장신구 등). main.gd가 이어받아 쓴다.

const D := preload("res://scripts/data.gd")
const P := D.P
const COL := D.COL
const FONT := {11: preload("res://fonts/Galmuri11.ttf"), 14: preload("res://fonts/Galmuri14.ttf"), 9: preload("res://fonts/Galmuri9.ttf")}
const FONT_PX := {11: 12, 14: 15, 9: 10} ## 갈무리는 이 크기에서만 도트가 딱 맞는다
const FONT_BASE := {11: 10, 14: 12, 9: 8} ## 글자 윗선에서 밑선까지

var _discs := {}
var _coin: ImageTexture


func _ready() -> void:
	var im := Image.create_empty(8, 5, false, Image.FORMAT_RGBA8)
	for q in [[1, 0, 6, 5, P.g1], [0, 1, 8, 3, P.g1], [1, 0, 6, 3, P.g3], [0, 1, 8, 1, P.g3], [2, 0, 3, 1, P.g4], [3, 1, 3, 1, P.g2]]:
		im.fill_rect(Rect2i(q[0], q[1], q[2], q[3]), q[4])
	_coin = ImageTexture.create_from_image(im)


# ───────── 기본 도형 ─────────
static func rnd(v: float) -> int:
	return floori(v + 0.5)


func rect(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(rnd(x), rnd(y), rnd(w), rnd(h)), c)


## 가운데 (x, y), 가로 반지름 r, 세로 반지름 ry인 원
func disc(x: float, y: float, r: int, c: Color, ry := -1) -> void:
	if ry < 0:
		ry = r
	var key := r * 100 + ry
	if not _discs.has(key):
		var im := Image.create_empty(r * 2 + 1, ry * 2 + 1, false, Image.FORMAT_RGBA8)
		for i in range(-ry, ry + 1):
			var w := rnd(r * sqrt(1.0 - pow(i / (ry + 0.5), 2)))
			im.fill_rect(Rect2i(r - w, i + ry, w * 2 + 1, 1), Color.WHITE)
		_discs[key] = ImageTexture.create_from_image(im)
	draw_texture(_discs[key], Vector2(rnd(x) - r, rnd(y) - ry), c)


func tri(x: float, y: float, n: int, c: Color, up := true) -> void:
	for i in n:
		rect(x - i, y + i if up else y - i, i * 2 + 1, 1, c)


## 볼록한 상자. col은 [어두운 색, 중간 색, 밝은 색]
func box(x: float, y: float, w: float, h: float, col: Array) -> void:
	rect(x, y, w, h, P.k)
	rect(x + 1, y + 1, w - 2, h - 2, col[1])
	rect(x + 1, y + 1, w - 2, 2, col[2])
	rect(x + 1, y + 1, 2, h - 2, col[2])
	rect(x + 1, y + h - 3, w - 2, 2, col[0])
	rect(x + w - 3, y + 1, 2, h - 2, col[0])


func paper(x: float, y: float, w: float, h: float) -> void:
	box(x, y, w, h, [P.cr2, P.cr, P.wh])


func text_w(s: String, f := 11) -> int:
	return ceili(FONT[f].get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX[f]).x)


## y는 글자 윗선. al은 l/c/r 정렬, sh는 그림자 색
func text(s: String, x: float, y: float, c: Color = P.cr, f := 11, al := "l", sh := Color.TRANSPARENT) -> void:
	var w := text_w(s, f)
	var ox := 0
	if al == "c":
		ox = -(w + 2) / 2 + 1
	elif al == "r":
		ox = -w
	var p := Vector2(rnd(x + ox), rnd(y) + FONT_BASE[f])
	if sh.a > 0:
		draw_string(FONT[f], p + Vector2.ONE, s, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX[f], sh)
	draw_string(FONT[f], p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX[f], c)


# ───────── 돈 ─────────
func coin(x: float, y: float) -> void:
	draw_texture(_coin, Vector2(rnd(x), rnd(y)))


func bundle(x: float, y: float) -> void:
	rect(x, y, 20, 9, P.n1)
	rect(x, y, 20, 6, P.n2)
	rect(x + 1, y, 18, 1, P.n3)
	rect(x + 8, y, 4, 9, P.cr2)
	rect(x + 8, y, 4, 1, P.cr)


func gold_bar(x: float, y: float) -> void:
	rect(x, y, 24, 10, P.g1)
	rect(x + 2, y, 20, 4, P.g4)
	rect(x + 1, y + 4, 22, 5, P.g2)
	rect(x + 1, y + 4, 22, 1, P.g3)


## n개를 피라미드로 쌓는다
func _pyramid(n: int, cx: float, by: float, w: int, h: int, base: int, fn: Callable) -> void:
	var i := 0
	var r := 0
	while i < n:
		var c := maxi(1, base - r)
		for k in c:
			if i >= n:
				break
			var o := ceili(k / 2.0) * (1 if k % 2 else -1)
			fn.call(rnd(cx + (o + (0.0 if c % 2 else 0.5)) * w - w / 2.0), by - (r + 1) * h)
			i += 1
		if c == 1 and r >= base - 1:
			break
		r += 1


## 가진 돈만큼 쌓인 더미: 동전, 지폐, 금괴
func money(v: float, x: float, y: float) -> void:
	var bars := 0 if v < 4e5 else mini(10, 1 + int(v / 4e5))
	var bills := 0 if v < 1e4 else mini(20, 1 + int(log(v / 1e4) / log(2.0) * 3))
	var coins := 0 if v < 50 else mini(98, ceili(sqrt(v / 100.0) * (3.5 if v < 1e4 else 2.0)))
	_pyramid(bars, x + 66, y - 22, 25, 10, 4, gold_bar)
	_pyramid(bills, x + 118, y - 10, 21, 9, 4, bundle)
	_pyramid(coins, x + 74, y, 9, 4, 14, coin)


# ───────── 그림 ─────────
func seven(x: float, y: float) -> void:
	for q in [[1, P.r1], [0, P.r2]]:
		var o: int = q[0]
		rect(x - 12 + o, y - 16 + o, 25, 8, q[1])
		for i in 24:
			rect(x + 4 - int(i * 0.55) + o, y - 8 + i + o, 9, 1, q[1])
	rect(x - 11, y - 15, 22, 2, P.r3)


## 슬롯 그림: 0 세븐, 1 종, 2 체리, 3 막대
func symbol(k: int, x: float, y: float) -> void:
	match k:
		0:
			seven(x, y + 1)
		1:
			disc(x, y - 2, 10, P.g1)
			rect(x - 10, y - 2, 21, 10, P.g1)
			disc(x, y - 3, 8, P.g3)
			rect(x - 8, y - 3, 17, 10, P.g2)
			rect(x - 7, y - 4, 3, 9, P.g4)
			rect(x - 13, y + 8, 27, 4, P.g1)
			disc(x, y + 14, 3, P.g2)
		2:
			for i in 14:
				rect(x - 6 + int(i * 0.6), y + 4 - i, 2, 1, P.n1)
				rect(x + 8 - int(i * 0.4), y + 4 - i, 2, 1, P.n1)
			rect(x + 2, y - 13, 10, 4, P.n2)
			disc(x - 7, y + 7, 7, P.r1)
			disc(x - 8, y + 6, 6, P.r2)
			rect(x - 11, y + 2, 3, 2, P.r3)
			disc(x + 8, y + 9, 7, P.r1)
			disc(x + 7, y + 8, 6, P.r2)
			rect(x + 4, y + 4, 3, 2, P.r3)
		3:
			for o in [-9, 3]:
				rect(x - 13, y + o, 27, 7, P.m1)
				rect(x - 12, y + o + 1, 25, 3, P.m2)


## 복권 칸 속 그림
func icon(c: Dictionary, x: float, y: float, p: int) -> void:
	match c.k:
		"x":
			for i in range(-12, 13):
				rect(x + i - 2, y + i - 1, 5, 3, P.cr3)
				rect(x - i - 2, y + i - 1, 5, 3, P.cr3)
			text("꽝", x, y + 20, P.w1, 11, "c")
		"won":
			var r := 18 if c.v >= p * 3 else 15 if c.v >= p else 11
			disc(x, y + 2, r, P.g1)
			disc(x, y, r, P.g2)
			disc(x - 1, y - 1, r - 3, P.g3)
			rect(x - 2, y - r + 5, 3, r * 2 - 11, P.g1)
			rect(x - r + 6, y - r + 5, 4, 2, P.g4)
			text(D.won(c.v), x, y + 22, P.r1 if c.v >= p * 3 else P.k2, 11, "c")
		"up":
			tri(x, y - 18, 16, P.n1)
			tri(x, y - 16, 13, P.n2)
			rect(x - 6, y - 2, 13, 18, P.n1)
			rect(x - 4, y - 3, 9, 17, P.n2)
			rect(x - 4, y - 3, 2, 17, P.n3)
			text("주가 상승", x, y + 22, P.n1, 11, "c")
		"down":
			tri(x, y + 18, 16, P.r1, false)
			tri(x, y + 16, 13, P.r2, false)
			rect(x - 6, y - 16, 13, 18, P.r1)
			rect(x - 4, y - 14, 9, 17, P.r2)
			rect(x - 4, y - 14, 2, 17, P.r3)
			text("폭락", x, y + 22, P.r1, 11, "c")
		"buff":
			match c.m:
				"slot":
					seven(x, y)
				"push":
					for i in 5:
						coin(x - 9 + (i % 2) * 10, y + 8 - i * 5)
				"plinko":
					disc(x, y, 13, P.s1)
					disc(x - 1, y - 1, 11, P.s2)
					disc(x - 4, y - 5, 3, P.s3)
				"wheel":
					disc(x, y, 15, P.g1)
					disc(x, y, 12, P.r2)
					rect(x - 12, y - 1, 25, 2, P.cr)
					rect(x - 1, y - 12, 2, 25, P.cr)
					disc(x, y, 3, P.g3)
			text(D.M[c.m].n, x, y + 22, P.r1, 9, "c")


## 장신구. x는 가운데, y는 바닥
func deco(i: int, x: float, y: float) -> void:
	match i:
		0: # 돌멩이
			disc(x, y - 6, 8, P.m1, 5)
			disc(x - 1, y - 7, 6, P.m3, 3)
		1: # 선인장
			rect(x - 6, y - 6, 13, 6, P.w1)
			rect(x - 6, y - 6, 13, 2, P.w3)
			rect(x - 3, y - 19, 7, 13, P.n1)
			rect(x - 2, y - 19, 4, 13, P.n2)
			rect(x - 7, y - 15, 4, 3, P.n2)
			rect(x - 7, y - 18, 2, 4, P.n2)
			rect(x + 4, y - 12, 4, 3, P.n1)
			rect(x + 6, y - 16, 2, 5, P.n1)
			rect(x - 1, y - 21, 3, 2, P.r3)
		2: # 오리 인형
			disc(x + 1, y - 5, 8, P.g2, 5)
			disc(x + 1, y - 6, 7, P.g3, 4)
			disc(x - 3, y - 13, 5, P.g2)
			disc(x - 3, y - 14, 4, P.g3)
			rect(x - 11, y - 13, 5, 3, P.r3)
			rect(x - 5, y - 16, 2, 2, P.k)
		3: # 버섯 램프
			rect(x - 3, y - 8, 7, 8, P.cr2)
			rect(x - 3, y - 8, 2, 8, P.cr)
			disc(x, y - 11, 9, P.r1, 6)
			disc(x, y - 12, 8, P.r2, 5)
			rect(x - 5, y - 15, 3, 2, P.cr)
			rect(x + 2, y - 13, 3, 2, P.cr)
			rect(x - 9, y - 9, 19, 2, P.g4)
		4: # 고양이상
			disc(x, y - 6, 8, P.cr3, 6)
			disc(x, y - 7, 7, P.cr, 6)
			disc(x, y - 15, 7, P.cr, 5)
			tri(x - 5, y - 23, 4, P.r3)
			tri(x + 5, y - 23, 4, P.r3)
			rect(x - 4, y - 16, 2, 2, P.k)
			rect(x + 3, y - 16, 2, 2, P.k)
			rect(x - 4, y - 9, 9, 2, P.r2)
			rect(x - 1, y - 8, 3, 3, P.g3)
			rect(x + 6, y - 16, 3, 7, P.cr)
		5: # 네잎 화분
			rect(x - 6, y - 6, 13, 6, P.s2)
			rect(x - 6, y - 6, 13, 2, P.s3)
			rect(x, y - 12, 2, 6, P.n1)
			for q in [[-4, -17], [4, -17], [-4, -11], [4, -11]]:
				disc(x + q[0], y + q[1] - 1, 3, P.n2)
				rect(x + q[0] - 1, y + q[1] - 2, 2, 1, P.n3)
		6: # 지구본
			rect(x - 6, y - 3, 13, 3, P.w1)
			rect(x - 1, y - 6, 3, 4, P.g2)
			disc(x, y - 13, 8, P.s1)
			disc(x - 1, y - 14, 7, P.s3)
			rect(x - 5, y - 18, 5, 4, P.n2)
			rect(x, y - 14, 5, 5, P.n2)
			rect(x - 4, y - 11, 3, 2, P.n2)
		7: # 황금 돼지
			disc(x, y - 9, 9, P.g1, 7)
			disc(x - 1, y - 10, 8, P.g3, 6)
			rect(x - 7, y - 3, 3, 3, P.g1)
			rect(x + 4, y - 3, 3, 3, P.g1)
			tri(x - 5, y - 19, 3, P.g2)
			rect(x - 11, y - 11, 4, 5, P.g2)
			rect(x - 10, y - 9, 1, 2, P.g1)
			rect(x - 5, y - 12, 2, 2, P.k)
			rect(x - 1, y - 16, 5, 1, P.g4)
