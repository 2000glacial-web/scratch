extends "res://scripts/pixel.gd"
## 화면과 마우스 조작. 규칙은 game.gd, 숫자는 data.gd에 있다.

const Game := preload("res://scripts/game.gd")
var SAVE_PATH := "user://save.dat"
const TK := Rect2(228, 230, 232, 124) ## 복권 자리
const CELL_X: Array[int] = [238, 311, 384] ## 긁는 칸 세 개
const CELL_Y := 260
const CELL_W := 66
const CELL_H := 72
const PILE := Rect2(472, 262, 168, 98) ## 바닥의 돈더미
const EXCHANGE := Rect2(474, 140, 166, 122) ## 교환기

var game := Game.new()
var s: Dictionary:
	get: return game.s

var hits: Array[Dictionary] = [] ## 이번 화면에서 누를 수 있는 곳. 그릴 때마다 새로 모은다
var modal := "" ## 열린 창: up, ratio, menu, reset, shelf, item
var drag := {}
var last := Vector2.ZERO
var toast := ""
var toast_t := 0.0
var flash := 0.0
var shake := 0.0
var speed := 0.0 ## 긁는 속도
var shown_cash := 0.0 ## 숫자가 부드럽게 따라 올라가도록 따로 둔 값
var coins: Array[Dictionary] = []
var dust: Array[Dictionary] = []
var pops: Array[Dictionary] = []
var save_t := 0.0
var saving := true ## 시험할 때 저장을 끄는 스위치

var mask: Image ## 은박
var mask_tex: ImageTexture
var cover := PackedByteArray() ## 은박이 남은 점
var left: Array[int] = [0, 0, 0] ## 칸마다 남은 은박 수
var bg: ImageTexture
var wheel_angle := PackedFloat32Array()
var wheel_tex := {}

@onready var sound: Node = $Sound


func _ready() -> void:
	super()
	get_window().title = "복권방 탈출"
	get_window().min_size = Vector2i(640, 360)
	_paint_background()
	game.sfx.connect(sound.play)
	game.said.connect(say)
	game.popped.connect(func(t, x, y, c): pops.append({s = t, x = x, y = y, c = c, t = 1.3}))
	game.rained.connect(_rain)
	game.boomed.connect(func(f, k):
		flash = maxf(flash, f)
		shake = maxf(shake, k))
	game.ticket_changed.connect(_new_cover)
	game.cell_opened.connect(_clear_cell)
	game.item_ready.connect(func(): modal = "item")
	game.escaped.connect(func():
		modal = ""
		drag = {})
	load_game()


func say(text_: String, seconds := 3.0) -> void:
	toast = text_
	toast_t = seconds


# ───────── 저장 ─────────
func store() -> void:
	if not saving:
		return
	var f := FileAccess.open(SAVE_PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_var(game.snapshot())
	var ok := f.get_error() == OK
	f.close()
	if ok:
		DirAccess.rename_absolute(SAVE_PATH + ".tmp", SAVE_PATH)


func load_game() -> void:
	if saving and FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		var d: Variant = f.get_var() if f else null
		if f:
			f.close()
		if not game.restore(d): # 못 읽는 저장본은 지우지 않고 옆에 남겨 둔다
			DirAccess.copy_absolute(SAVE_PATH, SAVE_PATH + ".bad")
	shown_cash = s.cash
	modal = "" if s.item.is_empty() else "item"
	_new_cover()


func restart() -> void:
	game.reset()
	modal = ""
	flash = 0.0
	toast_t = 0.0
	coins = []
	pops = []
	drag = {}
	store()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if is_node_ready():
			store()


# ───────── 시간 흐름 ─────────
func _physics_process(dt: float) -> void:
	game.hold_ticket = not drag.is_empty()
	game.step(dt)
	var d: float = s.cash - shown_cash
	shown_cash = s.cash if absf(d) < 1 else shown_cash + d * minf(1.0, dt * 5)
	toast_t -= dt
	flash -= dt
	shake -= dt
	speed *= 0.86
	sound.scratch(speed)
	for c in coins:
		c.t += dt
		if c.t < 0:
			continue
		c.x += c.vx * dt
		c.vy += 900 * dt
		c.y += c.vy * dt
		if c.y > c.ty and c.vy > 0:
			c.y = c.ty
			c.vy *= -0.38
			c.vx *= 0.4
			c.b += 1
			if c.b == 1 and randf() < 0.4:
				sound.play("clink")
	coins = coins.filter(func(c): return c.b < 3)
	for q in dust:
		q.t += dt
		q.vy += 400 * dt
		q.x += q.vx * dt
		q.y += q.vy * dt
	dust = dust.filter(func(q): return q.t < 0.42)
	for q in pops:
		q.t -= dt
	pops = pops.filter(func(q): return q.t > 0)
	save_t += dt
	if save_t > 3:
		save_t = 0.0
		store()


func _process(_dt: float) -> void:
	queue_redraw()
	var m := get_local_mouse_position()
	var hand := not drag.is_empty() or hits.any(func(h): return h.press and h.r.has_point(m))
	if not hand and modal == "" and not s.won:
		hand = (not s.cur.is_empty() and TK.has_point(m)) or (PILE.has_point(m) and s.cash >= game.price())
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hand else Input.CURSOR_ARROW)


func _rain(x: float, y: float, tx: float, ty: float, n: int) -> void:
	for i in n:
		if coins.size() >= 90:
			return
		var t := 0.45 + randf() * 0.35
		var ex := tx + (randf() - 0.5) * 90
		coins.append({x = x, y = y, vx = (ex - x) / t, vy = (ty - y - 450 * t * t) / t, ty = ty, t = -i * 0.03, b = 0})


# ───────── 조작 ─────────
func hit(x: float, y: float, w: float, h: float, f: Callable, press := true) -> void:
	hits.append({r = Rect2(x, y, w, h), f = f, press = press})


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press(e.position)
		else:
			_release(e.position)
	elif e is InputEventMouseMotion and not drag.is_empty():
		if drag.k == "scratch":
			scratch(last, e.position)
		drag.p = e.position
		last = e.position
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_F11:
			toggle_fullscreen()
		elif e.keycode == KEY_ESCAPE and not s.won and modal != "item":
			modal = "menu" if modal == "" else ""


func _press(p: Vector2) -> void:
	last = p
	for i in range(hits.size() - 1, -1, -1):
		if hits[i].r.has_point(p):
			var f: Callable = hits[i].f
			hits.clear() # 같은 화면에서 두 번 눌리지 않게
			f.call()
			return
	if modal != "" or s.won:
		return
	if not s.cur.is_empty() and TK.has_point(p):
		if game.ticket_done() or p.y < CELL_Y - 4:
			drag = {k = "ticket", p = p, off = p - TK.position}
		else:
			drag = {k = "scratch", p = p}
			scratch(p, p)
	elif PILE.has_point(p):
		if s.cash >= game.price():
			drag = {k = "coin", p = p}
			sound.play("coin")
		else:
			say("넣을 돈이 모자라요")
	elif game.open_machines().any(func(m): return D.M[m].r.has_point(p)):
		say("바닥의 동전을 끌어다 넣어요")


func _release(p: Vector2) -> void:
	var d := drag
	drag = {}
	if d.is_empty() or modal != "":
		return
	if d.k == "ticket":
		if EXCHANGE.has_point(p):
			game.sell()
		elif not s.cur.is_empty() and not game.ticket_done() and TK.has_point(p):
			say("바꾸려면 오른쪽 교환기로 끌어요")
	elif d.k == "coin":
		for m in D.PLAY:
			if D.M[m].r.has_point(p):
				if not s.on.has(m):
					say(D.M[m].n + ": 아직 잠겨 있어요")
				elif not game.feed(m):
					say("꽉 찼어요. 잠깐 기다려요" if s.cash >= game.price() else "돈이 모자라요")
				return
		if D.M.gacha.r.has_point(p):
			game.draw_capsule()


func toggle_fullscreen() -> void:
	var w := get_window()
	w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


func quit() -> void:
	store()
	get_tree().quit()


# ───────── 은박 긁기 ─────────
func _new_cover() -> void:
	var w := int(TK.size.x)
	var h := int(TK.size.y)
	mask = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	cover.resize(w * h)
	cover.fill(0)
	var t: Dictionary = s.cur
	if not t.is_empty():
		for i in 3:
			left[i] = CELL_W * CELL_H
			if t.open[i]:
				continue
			var x := CELL_X[i] - int(TK.position.x)
			var y := CELL_Y - int(TK.position.y)
			mask.fill_rect(Rect2i(x, y, CELL_W, CELL_H), P.g2 if t.gold else P.m3)
			for a in range(0, CELL_H, 6):
				for b in range(a / 6 % 2 * 6, CELL_W, 12):
					mask.fill_rect(Rect2i(x + b, y + a, mini(6, CELL_W - b), mini(6, CELL_H - a)), P.g3 if t.gold else P.m4)
			for q in [[28, 24, 10, 3], [37, 27, 3, 7], [31, 34, 6, 3], [31, 37, 3, 5], [31, 46, 3, 3]]: # 물음표
				mask.fill_rect(Rect2i(x + q[0], y + q[1], q[2], q[3]), P.m2)
			for a in CELL_H:
				for b in CELL_W:
					cover[(y + a) * w + x + b] = i + 1
	mask_tex = ImageTexture.create_from_image(mask)


func _clear_cell(i: int) -> void:
	var o := Vector2i(CELL_X[i], CELL_Y) - Vector2i(TK.position)
	mask.fill_rect(Rect2i(o, Vector2i(CELL_W, CELL_H)), Color.TRANSPARENT)
	mask_tex.update(mask)


func scratch(a: Vector2, b: Vector2) -> void:
	if s.cur.is_empty():
		return
	var r := D.BRUSH[s.lv.brush]
	var dist := a.distance_to(b)
	var n := maxi(1, ceili(dist / (r * 0.5)))
	var w := int(TK.size.x)
	var before := left.duplicate()
	speed = minf(1.0, speed * 0.5 + dist / 22.0)
	for i in n + 1:
		var p := Vector2i((a.lerp(b, float(i) / n) - TK.position).round())
		for j in range(maxi(-r, -p.y), mini(r, int(TK.size.y) - 1 - p.y) + 1):
			var half := rnd(sqrt(r * r - j * j))
			var x0 := maxi(0, p.x - half)
			var x1 := mini(w, p.x + half + 1)
			if x1 <= x0:
				continue
			mask.fill_rect(Rect2i(x0, p.y + j, x1 - x0, 1), Color.TRANSPARENT)
			for q in range((p.y + j) * w + x0, (p.y + j) * w + x1):
				if cover[q]:
					left[cover[q] - 1] -= 1
					cover[q] = 0
	mask_tex.update(mask)
	for i in 3:
		if s.cur.open[i]:
			continue
		var gone: int = before[i] - left[i]
		for z in mini(5, ceili(gone / 25.0)):
			if dust.size() < 130:
				dust.append({x = b.x + (randf() - 0.5) * r * 2, y = b.y + (randf() - 0.5) * r, vx = (randf() - 0.5) * 70, vy = -30 - randf() * 50, t = 0.0})
		if left[i] < CELL_W * CELL_H * 0.42: # 60%쯤 긁으면 저절로 열린다
			game.open_cell(i)


# ───────── 그리기 ─────────
func _paint_background() -> void:
	var im := Image.create_empty(640, 360, false, Image.FORMAT_RGBA8)
	var q := func(x: int, y: int, w: int, h: int, c: Color): im.fill_rect(Rect2i(x, y, w, h), c)
	# 벽돌 벽
	q.call(0, 0, 640, 300, P.b1)
	for r in 25:
		for c in range(-1, 21):
			var x: int = c * 32 + (r % 2) * 16
			q.call(x + 1, r * 12 + 1, 30, 10, P.b3 if (r * 7 + c * 13) % 9 == 0 else P.b2)
			q.call(x + 1, r * 12 + 1, 30, 1, P.b3)
	# 바닥
	q.call(0, 300, 640, 60, P.m1)
	for y in 4:
		for x in 22:
			q.call(x * 32 - (y % 2) * 16, 300 + y * 16, 31, 15, P.m1 if (x + y) % 2 else P.k2)
	q.call(0, 300, 640, 2, P.k)
	# 기계 받침 선반
	q.call(0, 136, 640, 5, P.k)
	q.call(0, 136, 640, 3, P.w1)
	q.call(0, 136, 640, 1, P.w3)
	# 복권 테이블
	q.call(142, 222, 326, 138, P.k)
	q.call(144, 224, 322, 136, P.w2)
	q.call(144, 224, 322, 3, P.w4)
	q.call(144, 227, 322, 1, P.w3)
	for y in range(262, 360, 34):
		q.call(144, y, 322, 1, P.w1)
		q.call(144, y + 1, 322, 1, P.w3)
	for i in 34:
		q.call(148 + (i * 97) % 280, 232 + (i * 53) % 124, 10 + (i * 7) % 26, 1, P.w3 if i % 3 else P.w1)
	# 장신구 선반
	q.call(138, 146, 46, 76, P.k)
	q.call(140, 148, 42, 72, P.b1)
	for i in 3:
		q.call(138, 168 + i * 25, 46, 4, P.k)
		q.call(139, 168 + i * 25, 44, 2, P.w3)
	bg = ImageTexture.create_from_image(im)


func button(x: float, y: float, w: float, h: float, label: String, col: Array, f: Callable, on := true, sub := "") -> void:
	var q: Array = col if on else COL.gray
	box(x, y, w, h, q)
	text(label, x + w / 2, y + (h / 2 - 13 if sub else h / 2 - 6), P.wh, 11, "c", q[0])
	if sub:
		text(sub, x + w / 2, y + h / 2 + 2, P.cr if on else P.m4, 11, "c", q[0])
	hit(x, y, w, h, f)


func blink(ms: int) -> bool:
	return Time.get_ticks_msec() / ms % 2 == 1


## 잠긴 기계를 덮은 판자
func _tarp(m: String) -> void:
	var b: Rect2 = D.M[m].r
	var c: int = D.M[m].c
	box(b.position.x, b.position.y, b.size.x, b.size.y, [P.b1, P.w1, P.w2])
	for x in range(int(b.position.x) + 12, int(b.end.x) - 6, 22):
		rect(x, b.position.y + 3, 3, b.size.y - 6, P.b1)
		rect(x + 3, b.position.y + 3, 2, b.size.y - 6, P.w2)
	var cx := b.get_center().x
	var cy := b.get_center().y - (4 if m == "stock" else 0)
	if m != "stock": # 자물쇠
		rect(cx - 7, cy - 40, 15, 4, P.m3)
		rect(cx - 7, cy - 40, 3, 14, P.m3)
		rect(cx + 5, cy - 40, 3, 14, P.m3)
		rect(cx - 11, cy - 27, 23, 17, P.g1)
		rect(cx - 10, cy - 27, 21, 15, P.g2)
		rect(cx - 10, cy - 27, 21, 2, P.g4)
		rect(cx - 1, cy - 22, 3, 6, P.k)
	rect(cx - 46, cy - 6, 92, 18, P.k)
	text(D.M[m].n, cx, cy - 2, P.cr, 11, "c")
	var col: Array = COL.gray if s.cash < c else COL.cash if blink(300) else COL.green
	box(cx - 46, cy + 14, 92, 26, col)
	text(D.won(c), cx, cy + 21, P.wh, 11, "c", col[0])
	hit(b.position.x, b.position.y, b.size.x, b.size.y, game.unlock.bind(m))


## 기계 위 강화 표시
func _tag(m: String, x: float, y: float) -> void:
	if s.buff.has(m):
		rect(x - 23, y, 46, 13, P.k)
		text("+%d · %d번" % [s.buff[m].n, s.buff[m].left], x, y + 2, P.g3, 9, "c")
	if game.hot == m:
		box(x - 24, y - 1, 48, 16, [P.g1, P.g3 if blink(250) else P.g2, P.g4])
		text("2배!", x, y + 1, P.r1, 11, "c")


## 룰렛 판은 각도 1도마다 한 번만 그려 두고 다시 쓴다
func _wheel_image() -> ImageTexture:
	var key := posmod(rnd(game.ang), 180) # 색 배치가 반 바퀴마다 같다
	if wheel_tex.has(key):
		return wheel_tex[key]
	if wheel_angle.is_empty():
		wheel_angle.resize(93 * 93)
		for y in 93:
			for x in 93:
				wheel_angle[y * 93 + x] = rad_to_deg(atan2(x - 46, 46 - y)) + 360.0
	var im := Image.create_empty(93, 93, false, Image.FORMAT_RGBA8)
	var wc := [[P.r2, P.r3], [P.s2, P.s3], [P.g2, P.g3]]
	for y in 93:
		for x in 93:
			var r := sqrt((x - 46) * (x - 46) + (y - 46) * (y - 46))
			if r > 46:
				continue
			var c: Color = P.k
			if r <= 44 and r > 40:
				c = P.g1
			elif r < 6:
				c = P.cr
			elif r >= 8 and r <= 40:
				var a := fposmod(wheel_angle[y * 93 + x] - key, 360.0)
				c = P.cr if deg_to_rad(fmod(a, 30.0)) * r < 1.3 else wc[D.RING[int(a / 30.0) % 12]][1 if r > 32 else 0]
			im.set_pixel(x, y, c)
	wheel_tex[key] = ImageTexture.create_from_image(im)
	return wheel_tex[key]


func _draw_push(now: int) -> void:
	box(4, 4, 152, 132, COL.stock)
	rect(9, 9, 142, 107, P.k)
	rect(10, 10, 140, 46, P.k2)
	text("동전 밀기", 80, 14, P.g3, 11, "c")
	var e := rnd(game.push_edge())
	rect(10, 56, 140, 52, P.s1)
	for x in range(14, 150, 17):
		rect(x, 58, 1, 48, P.k2)
	rect(10, 38, 140, e - 40, P.m2)
	rect(10, 38, 140, 2, P.m4)
	rect(10, e - 3, 140, 5, P.m3)
	rect(10, e + 1, 140, 2, P.m1)
	var c: Array = s.pc.duplicate()
	c.sort_custom(func(a, b): return a[1] < b[1])
	for a in c:
		if a[3]:
			gold_bar(a[0] - 12, a[1] - 7)
		else:
			coin(a[0] - 4, a[1] - 4)
	for d in game.drops:
		coin(d.x - 4, 30 + (e - 26) * pow(d.t / 0.4, 2))
	rect(10, 107, 140, 3, P.s3)
	rect(10, 110, 140, 22, P.k)
	rect(10, 112, 140, 6, P.k2)
	for i in 7:
		rect(18 + i * 20, 123, 10, 3, P.g3 if (now / 150 + i) % 7 < 2 else P.m1)
	_tag("push", 80, 26)


func _draw_plinko() -> void:
	box(160, 4, 122, 132, COL.green)
	rect(164, 9, 114, 122, P.k)
	text("구슬 배수", 221, 12, P.n3, 11, "c")
	for r in 6:
		for k in r + 1:
			var x := 221 + (k - r / 2.0) * 16
			rect(x - 1, 38 + r * 12, 3, 3, P.m4)
			rect(x - 1, 40 + r * 12, 3, 1, P.m2)
	for i in 7:
		var m := D.BINS[i]
		var on: bool = game.lit.t > 0 and game.lit.k == i
		var c: Array = COL.cash if m >= 7 else COL.mach if m >= 2 else COL.stock
		rect(165 + i * 16, 112, 15, 18, P.wh if on else c[1])
		rect(165 + i * 16, 112, 15, 2, c[2])
		text(".%d" % rnd(m * 10) if m < 1 else str(int(m)), 173 + i * 16, 117, P.k if on else P.wh, 9, "c")
	for b in game.balls:
		var f: float = b.t / 0.19
		var r := mini(6, int(f))
		var u := f - r
		var k := 0
		for i in r:
			k += b.path[i]
		var x := 221 + (k - r / 2.0) * 16
		if r < 6:
			x += (8 if b.path[r] else -8) * u
		var y := 31 + r * 12 + u * 12 - sin(u * 3.14) * 5
		if f < 1:
			y = 25 + u * u * 18 - (4 if u > 0.5 else 0)
		disc(x, y, 3, P.s1)
		disc(x, y, 2, P.s3)
		rect(x - 1, y - 2, 1, 1, P.wh)
	_tag("plinko", 221, 25)


func _draw_wheel() -> void:
	box(286, 4, 116, 132, [P.b1, P.w1, P.w3])
	draw_texture(_wheel_image(), Vector2(298, 12))
	tri(344, 20, 6, P.k, false)
	tri(344, 18, 5, P.wh, false)
	var c: Array = [COL.mach, COL.stock, COL.cash][s.bet]
	var w: Dictionary = D.WH[s.bet]
	box(292, 109, 104, 24, c)
	text("%s ×%s%s" % [w.n, w.m, " (%d)" % game.wheel_q if game.wheel_q else ""], 344, 115, P.wh, 11, "c", c[0])
	hit(286, 4, 116, 132, func():
		s.bet = (s.bet + 1) % 3
		sound.play("buy")
		say("%s에 걸어요. 맞으면 %s배" % [D.WH[s.bet].n, D.WH[s.bet].m]))
	_tag("wheel", 344, 52)


func _draw_slot(now: int) -> void:
	var pull := rnd(sin(game.lever / 0.35 * PI) * 44) if game.lever > 0 else 0
	rect(610, 66, 12, 14, P.m1)
	rect(616, 34 + pull, 5, maxi(4, 40 - pull), P.m3)
	rect(616, 34 + pull, 2, maxi(4, 40 - pull), P.m4)
	disc(618, 30 + pull, 9, P.r1)
	disc(617, 29 + pull, 7, P.r2)
	rect(612, 25 + pull, 4, 2, P.r3)
	box(406, 4, 204, 132, COL.mach)
	box(413, 9, 190, 20, COL.cash)
	var b := game.buff("slot")
	text("잭팟 %.1f배 · %d번" % [6 * (1 + 0.4 * b), s.buff.slot.left] if b else "행운의 슬롯", 508, 13, P.r1, 11, "c")
	rect(413, 33, 190, 62, P.k)
	var spin := game.spin
	for i in 3:
		var x := 417 + i * 62
		rect(x, 36, 58, 56, P.cr)
		rect(x, 36, 58, 4, P.cr3)
		rect(x, 88, 58, 4, P.cr2)
		if not spin.is_empty() and spin.stop <= i:
			symbol((now / 60 + i * 3) % 4, x + 29, 63 + (-10 if now / 30 % 2 else 10))
		else:
			symbol(game.reel[i] if spin.is_empty() else spin.k[i], x + 29, 62)
	box(413, 100, 70, 30, COL.gray)
	rect(428, 112, 40, 6, P.k)
	text("손잡이를 당기거나", 543, 102, P.cr, 9, "c", P.r1)
	text("대기 %d판" % game.slot_q if game.slot_q else "동전을 넣어요", 543, 116, P.g4, 9, "c", P.r1)
	hit(608, 8, 32, 110, func():
		if not game.feed("slot"):
			say("돈이 모자라요" if s.cash < game.price() else "꽉 찼어요"))
	if game.hot == "slot":
		_tag("slot", 508, 56)


func _capsule(x: float, y: float, r: int, c: Array) -> void:
	disc(x, y, r, c[0])
	disc(x, y, r - 1, P.cr)


func _draw_gacha() -> void:
	box(4, 142, 130, 166, COL.cash)
	rect(12, 150, 114, 72, P.k)
	rect(14, 152, 110, 68, P.s1)
	rect(14, 152, 110, 2, P.s3)
	for i in 22:
		var x := 24 + i % 6 * 16 + i / 6 % 2 * 6
		var y := 214 - i / 6 * 13
		var c: Array = [COL.mach, COL.stock, COL.green, COL.cash][i % 4]
		_capsule(x, y, 7, c)
		rect(x - 6, y - 6, 13, 6, c[1])
		disc(x, y - 1, 5, c[1], 4)
		rect(x - 5, y + 1, 11, 4, P.cr)
		rect(x - 3, y - 4, 3, 1, c[2])
	rect(4, 224, 130, 3, P.g1)
	box(18, 240, 36, 44, [P.k, P.k2, P.m1])
	var cap := game.cap
	disc(96, 258, 20, P.g1)
	disc(96, 258, 18, P.cr)
	if not cap.is_empty() and int(cap.t * 7) % 2:
		rect(82, 254, 29, 8, P.r2)
		rect(82, 254, 29, 2, P.r3)
	else:
		rect(92, 244, 8, 29, P.r2)
		rect(92, 244, 2, 29, P.r3)
	if not cap.is_empty() and cap.t > 0.5:
		var y := minf(275, 244 + pow((cap.t - 0.5) / 0.3, 2) * 31)
		var c: Array = [COL.stock, COL.mach, COL.cash][D.DECO[cap.it.i].g]
		_capsule(36, y, 8, c)
		rect(29, y - 6, 15, 6, c[1])
	rect(10, 288, 118, 15, P.g1)
	text("한 번 " + D.won(game.price() * 3), 69, 290, P.g4, 11, "c")
	hit(4, 142, 130, 166, game.draw_capsule)


func _draw_stock() -> void:
	box(188, 140, 232, 84, [P.cr3, P.cr2, P.cr])
	rect(193, 145, 160, 74, P.k)
	rect(194, 146, 158, 72, P.s1)
	var xs: Array = s.px
	var mn: float = xs.min() * 0.97
	var mx: float = xs.max() * 1.03
	var at := func(v: float) -> int: return 200 - rnd((v - mn) / (mx - mn) * 36)
	for y in range(164, 204, 10):
		rect(194, y, 158, 1, P.k2)
	if s.sh > 0: # 산 가격 점선
		var b: float = s.inv / s.sh
		if b > mn and b < mx:
			for x in range(195, 350, 6):
				rect(x, at.call(b), 3, 1, P.g3)
	var cc: Color = P.n3 if xs[-1] >= xs[0] else P.r3
	for i in range(1, xs.size()):
		var a: int = at.call(xs[i - 1])
		var b: int = at.call(xs[i])
		rect(195 + i * 2.2, mini(a, b), 2, absi(a - b) + 2, cc)
	text("방구석전자", 197, 149, P.s3)
	text(str(rnd(game.stock())), 349, 149, cc, 11, "r")
	if s.sh > 0:
		var v: float = s.sh * game.stock()
		var r := rnd((v / s.inv - 1) * 100)
		text(D.won(v), 197, 205, P.cr)
		text("%+d%%" % r, 349, 205, P.n3 if r >= 0 else P.r3, 11, "r")
		if s.up:
			text("▲".repeat(s.up), 280, 205, P.n3, 11, "c")
	elif s.up:
		text("상승 %s %d초" % ["▲".repeat(s.up), ceili(s.up_t)], 197, 205, P.n3)
	else:
		text("대기 " + D.won(s.pot.stock) if s.pot.stock >= 1 else "가진 주식 없음", 197, 205, P.s3)
	button(356, 145, 59, 36, "사기", COL.stock, game.buy_stock, s.cash >= game.price() * 0.5)
	button(356, 183, 59, 36, "팔기", COL.mach, game.sell_stock, s.sh > 0)
	if game.hot == "stock":
		_tag("stock", 272, 162)


func _draw_door() -> void:
	rect(424, 142, 46, 80, P.k)
	rect(427, 145, 40, 77, P.g4 if s.won else P.m1)
	if s.won:
		return
	var f: float = minf(1.0, s.saved / D.GOAL)
	rect(428, 146, 38, 76, P.m2)
	rect(428, 146, 38, 2, P.m3)
	rect(428, 146, 2, 76, P.m3)
	rect(434, 152, 26, 16, P.k)
	rect(439, 158, 4, 4, P.g3)
	rect(451, 158, 4, 4, P.g3)
	rect(433, 173, 28, 14, P.g2 if s.cash >= 100 else P.m1)
	text("저금", 447, 175, P.wh, 9, "c")
	rect(432, 192, 30, 24, P.k)
	var h := rnd(20 * f)
	rect(434, 214 - h, 26, h, P.g3)
	if h > 1:
		rect(434, 214 - h, 26, 1, P.g4)
	text("%d%%" % int(f * 100), 447, 199, P.k if f > 0.5 else P.cr, 9, "c")
	hit(424, 140, 46, 82, game.save_money)


func _draw_exchange(now: int, lit: bool) -> void:
	box(480, 144, 152, 108, [P.n1, P.n3 if lit else P.n2, P.n3])
	rect(487, 150, 138, 28, P.k)
	text("내 돈", 492, 158, P.cr3, 9)
	text(D.won(s.cash), 621, 157, P.g3, 14, "r")
	rect(500, 186, 112, 12, P.k)
	rect(500, 198, 112, 2, P.n1)
	if s.lv.sell:
		for i in 7:
			rect(502 + (i * 16 + now / 80 % 16) % 108, 187, 2, 10, P.m2)
	text("자동 교환 중" if s.lv.sell else "긁은 복권 넣는 곳", 556, 206, P.wh, 11, "c", P.n1)
	rect(524, 226, 64, 20, P.k)
	rect(528, 240, 56, 6, P.k2)
	tri(556, 242, 5, P.g3, false)


func _draw_ticket(t: Dictionary, x: float, y: float) -> void:
	var c: Array = [P.g1, P.g3, P.g4] if t.gold else COL[t.k]
	var tc: Color = P.r1 if t.gold else P.wh
	var sh: Color = Color.TRANSPARENT if t.gold else c[0]
	var w := TK.size.x
	paper(x, y, w, TK.size.y)
	rect(x + 3, y + 3, w - 6, 22, c[1])
	rect(x + 3, y + 3, w - 6, 2, c[2])
	rect(x + 3, y + 23, w - 6, 2, c[0])
	text(("황금 " if t.gold else "") + D.TICKET_NAME[t.k], x + 10, y + 8, tc, 11, "l", sh)
	text(D.won(t.p), x + w - 34, y + 8, tc, 11, "r", sh)
	for i in 3:
		rect(x + w - 24, y + 9 + i * 4, 14, 2, P.g1 if t.gold else P.wh)
	for i in 3:
		var a := x + CELL_X[i] - TK.position.x
		var b := y + CELL_Y - TK.position.y
		rect(a - 1, b - 1, CELL_W + 2, CELL_H + 2, P.cr3)
		rect(a, b, CELL_W, CELL_H, P.wh if t.open[i] and t.cells[i].k != "x" else P.cr2)
		icon(t.cells[i], a + 33, b + 26, t.p)
	draw_texture(mask_tex, Vector2(rnd(x), rnd(y)))
	text("지금 바꾸면 " + D.won(game.ticket_value()), x + w / 2, y + 107, P.k2, 11, "c")


func _draw_table(ticket_drag: bool) -> void:
	var x := TK.position.x
	var y := TK.position.y
	var w := TK.size.x
	var h := TK.size.y
	rect(x + 3, y + 4, w, h - 2, P.w1)
	if s.cur.is_empty():
		rect(x, y, w, h, P.w3)
		for i in range(0, int(w), 12):
			rect(x + i, y, 6, 2, P.w1)
			rect(x + i, y + h - 2, 6, 2, P.w1)
		text("왼쪽에서 복권을 고르세요", 344, 286, P.k2, 11, "c")
	elif not ticket_drag:
		_draw_ticket(s.cur, x, y)
	var st: bool = s.on.has("stock")
	var mc := not game.open_machines().is_empty()
	var rows := [["cash", D.won(game.price()), true], ["stock", "주가 ▲" if st else "잠김", st], ["mach", "기계 강화" if mc else "잠김", mc]]
	for i in 3:
		var q: Array = rows[i]
		var col: Array = COL.cash if s.shard >= 10 and blink(250) else COL[q[0]]
		button(149, 230 + i * 42, 74, 40, D.TICKET_NAME[q[0]], col, game.buy.bind(q[0]), q[2] and s.cash >= game.price(), q[1])


func open_modal(m: String) -> void:
	modal = m
	sound.play("buy")


func _draw_buttons() -> void:
	var can := D.UP.any(func(u): return game.cost(u) >= 0 and s.cash >= game.cost(u))
	button(4, 312, 42, 44, "강화", COL.cash if can and blink(250) else COL.stock, open_modal.bind("up"))
	button(48, 312, 42, 44, "분배", COL.stock, func():
		if s.lv.coin:
			open_modal("ratio")
		else:
			say("동전 투입기를 사면 열려요"), s.lv.coin > 0)
	button(92, 312, 42, 44, "메뉴", COL.menu, open_modal.bind("menu"))


## 처음 하는 사람을 위한 안내
func _hint() -> String:
	var t: Dictionary = s.cur
	if s.sold == 0:
		if t.is_empty():
			return "동전으로 현금 복권을 사세요"
		return "오른쪽 교환기로 끌어요 →" if game.ticket_done() else "은색 칸을 문질러 긁어요"
	if s.sold < 3 and game.ticket_done() and not s.lv.sell:
		return "교환기로 끌어서 돈으로 바꿔요 →"
	if not s.on.has("push") and s.cash >= 600:
		return "잠긴 기계를 눌러 열어요"
	return ""


func _draw() -> void:
	hits.clear()
	var now := Time.get_ticks_msec()
	if shake > 0:
		draw_set_transform(Vector2(rnd(randf_range(-2, 2)), rnd(randf_range(-2, 2))))
	draw_texture(bg, Vector2.ZERO)
	var ticket_drag: bool = drag.get("k") == "ticket" and not s.cur.is_empty()
	var coin_drag: bool = drag.get("k") == "coin"

	for m in D.M:
		if not s.on.has(m):
			_tarp(m)
	if s.on.has("push"): _draw_push(now)
	if s.on.has("plinko"): _draw_plinko()
	if s.on.has("wheel"): _draw_wheel()
	if s.on.has("slot"): _draw_slot(now)
	if s.on.has("gacha"): _draw_gacha()
	if s.on.has("stock"): _draw_stock()
	if coin_drag and blink(200): # 동전을 넣을 수 있는 기계 테두리
		for m in game.open_machines():
			var b: Rect2 = D.M[m].r
			if m == "slot":
				b.size.x = 204
			draw_rect(b.grow(-1.5), P.g4, false, 3)

	for i in s.deco.size():
		deco(s.deco[i].i, 150 + i % 2 * 21, 168 + i / 2 * 25)
	if s.deco.is_empty():
		text("선반", 161, 152, P.w1, 9, "c")
	else:
		hit(138, 142, 46, 80, open_modal.bind("shelf"))
	_draw_door()
	_draw_exchange(now, ticket_drag and blink(250))
	money(shown_cash, 472, 355)
	if s.cash >= game.price() and s.plays == 0 and blink(250) and not game.open_machines().is_empty():
		paper(484, 262, 144, 18)
		text("▲ 끌어서 기계로", 556, 265, P.r1, 11, "c")
	_draw_table(ticket_drag)
	_draw_buttons()
	var h := toast if toast_t > 0 else _hint()
	if h and not s.won:
		var w := text_w(h) + 16
		paper(344 - w / 2.0, 205, w, 20)
		text(h, 344, 209, P.k, 11, "c")
	if modal != "":
		_draw_modal()
	if ticket_drag:
		_draw_ticket(s.cur, drag.p.x - drag.off.x, drag.p.y - drag.off.y)
	if coin_drag:
		for i in 3:
			coin(drag.p.x - 4 + (i - 1) * 5, drag.p.y - 3 - i % 2 * 4)
	_draw_effects()
	if s.won:
		_draw_escape()


func _draw_effects() -> void:
	for c in coins:
		if c.t >= 0:
			coin(c.x - 4, c.y - 5)
	for q in dust:
		rect(q.x, q.y, 2, 2, P.m4 if q.t < 0.12 else P.m3 if q.t < 0.25 else P.m1)
	for q in pops:
		var y: float = q.y - (1.3 - q.t) * 22
		var w := text_w(q.s) + 8
		var x := clampf(q.x, w / 2.0 + 2, 638 - w / 2.0)
		rect(x - w / 2.0, y - 3, w, 18, P.k)
		rect(x - w / 2.0 + 1, y - 2, w - 2, 16, P.cr if q.c in [P.n1, P.s1, P.r1] else P.k2)
		text(q.s, x, y, q.c, 11, "c")
	if flash > 0 and not s.won: # 대박 테두리 전구
		var c := [P.g3, P.r3, P.cr]
		var b := int(blink(250))
		for x in range(0, 640, 16):
			rect(x, 0, 14, 4, c[(x / 16 + b) % 3])
			rect(x, 356, 14, 4, c[(x / 16 + 1 + b) % 3])
		for y in range(0, 360, 16):
			rect(0, y, 4, 14, c[(y / 16 + b) % 3])
			rect(636, y, 4, 14, c[(y / 16 + 2 + b) % 3])


func _draw_escape() -> void:
	hits.clear()
	paper(180, 150, 280, 150)
	text("탈출 성공!", 320, 172, P.r2, 14, "c")
	text("걸린 시간 %d분 %d초" % [int(s.t) / 60, int(s.t) % 60], 320, 200, P.k, 11, "c")
	text("긁은 복권 %d장 · 기계 %d판" % [s.sold, s.plays], 320, 220, P.k, 11, "c")
	button(260, 244, 120, 44, "다시 하기", COL.mach, restart)


# ───────── 창 ─────────
func _effect_text(i: int) -> String:
	var d: Dictionary = D.DECO[i]
	return "%s +%d%%" % [D.DECO_TARGET[d.m], rnd(d.b * 100)] if d.m else "아무 효과 없음"


func close_modal() -> void:
	modal = ""


func _draw_modal() -> void:
	hits.clear()
	if modal == "item":
		hit(0, 0, 640, 360, func(): pass, false)
		_draw_item()
		return
	hit(0, 0, 640, 360, close_modal, false)
	paper(100, 146, 440, 210)
	hit(100, 146, 440, 210, func(): pass, false)
	button(484, 151, 50, 32, "닫기", COL.mach, close_modal)
	match modal:
		"shelf": _draw_shelf()
		"up": _draw_upgrades()
		"ratio": _draw_ratio()
		"menu": _draw_menu()
		"reset":
			text("처음부터 다시 할까요?", 320, 214, P.k, 14, "c")
			text("지금까지 모은 것이 모두 사라져요", 320, 240, P.k2, 11, "c")
			button(204, 270, 110, 46, "계속하기", COL.stock, close_modal)
			button(326, 270, 110, 46, "처음부터", COL.mach, restart)


func _draw_item() -> void:
	if s.item.is_empty():
		modal = ""
		return
	var i: int = s.item.i
	var g: int = D.DECO[i].g
	paper(200, 142, 240, 204)
	text(["흔한 장신구", "좋은 장신구", "희귀 장신구!"][g], 320, 154, P.r2 if g == 2 else P.w1, 11, "c")
	disc(320, 204, 30, P.g3 if g == 2 else P.cr2)
	deco(i, 320, 216)
	text(D.DECO[i].n, 320, 238, P.k, 14, "c")
	text("선반에 두면 " + _effect_text(i), 320, 260, P.n1, 11, "c")
	var full: bool = s.deco.size() >= D.SHELF
	button(212, 284, 104, 50, "방에 두기", COL.stock, func():
		if game.keep_item():
			modal = "", not full, "선반 가득" if full else "계속 효과")
	button(324, 284, 104, 50, "팔기", COL.mach, func():
		game.sell_item()
		modal = "", true, D.won(s.item.v))


func _draw_shelf() -> void:
	text("내 선반", 112, 160, P.k, 14)
	text("눌러서 팔 수 있어요", 200, 161, P.w1)
	for i in s.deco.size():
		var d: Dictionary = s.deco[i]
		var x: int = 108 + i % 3 * 143
		var y: int = 188 + i / 3 * 82
		box(x, y, 138, 78, [P.cr3, P.cr2, P.cr])
		deco(d.i, x + 22, y + 36)
		text(D.DECO[d.i].n, x + 42, y + 10, P.k)
		text(_effect_text(d.i), x + 42, y + 27, P.n1, 9)
		button(x + 6, y + 44, 126, 29, "팔기 " + D.won(d.v), COL.mach, func():
			game.sell_shelf(i)
			if s.deco.is_empty():
				modal = "")


func _draw_upgrades() -> void:
	text("장비 강화", 112, 160, P.k, 14)
	text("내 돈 " + D.won(s.cash), 472, 161, P.r1, 11, "r")
	for i in D.UP.size():
		var u: Dictionary = D.UP[i]
		var x: int = 108 + i % 3 * 143
		var y: int = 188 + i / 3 * 82
		var c := game.cost(u)
		var ok: bool = c >= 0 and s.cash >= c
		box(x, y, 138, 78, [P.g2, P.g3, P.g4] if ok else [P.cr3, P.cr2, P.cr])
		text(u.n, x + 8, y + 9, P.k)
		if u.cost.size() > 1:
			text("%d/%d" % [s.lv[u.id], u.cost.size()], x + 130, y + 9, P.w1, 11, "r")
		text(u.d, x + 8, y + 28, P.k2, 9)
		box(x + 6, y + 45, 126, 27, COL.green if c < 0 else COL.mach if ok else COL.gray)
		text("완료" if c < 0 else D.won(c), x + 69, y + 53, P.wh, 11, "c")
		hit(x, y, 138, 78, game.upgrade.bind(u))


func _draw_ratio() -> void:
	text("번 돈 나누기", 112, 160, P.k, 14)
	var rest := game.ratio_rest()
	var rows := [["mach", "기계에 자동 투입", COL.mach, true], ["stock", "주식에 자동 투자", COL.stock, s.lv.bot > 0], ["save", "탈출 저금", COL.cash, true]]
	for i in 3:
		var q: Array = rows[i]
		var y := 190 + i * 46
		var c: Array = q[2]
		var v: int = s.ratio[q[0]]
		text(q[1] if q[3] else "자동 매매기 필요", 112, y + 13, P.k if q[3] else P.m1)
		rect(246, y + 9, 150, 20, P.k)
		if q[3]:
			rect(248, y + 11, 146 * v / 100.0, 16, c[1])
			rect(248, y + 11, 146 * v / 100.0, 3, c[2])
			text("%d%%" % v, 321, y + 13, P.wh, 11, "c", P.k)
		button(404, y, 60, 42, "－ 10", c, game.change_ratio.bind(q[0], -10), q[3])
		button(468, y, 60, 42, "＋ 10", c, game.change_ratio.bind(q[0], 10), q[3] and rest > 0)
	text("나머지 %d%%는 내 돈으로 들어와요" % rest, 320, 335, P.w1, 11, "c")


func _draw_menu() -> void:
	text("메뉴", 112, 160, P.k, 14)
	text("탈출까지 " + D.won(maxf(0, D.GOAL - s.saved)), 320, 190, P.k, 11, "c")
	text("꽝 조각 %d/10 (10개면 황금 복권)" % s.shard, 320, 210, P.k, 11, "c")
	if s.lv.coin:
		text("기계 투입 통 " + D.won(s.pot.mach), 320, 230, P.k, 11, "c")
	button(150, 254, 160, 42, "소리 켜짐" if sound.on else "소리 꺼짐", COL.stock, func(): sound.on = not sound.on)
	button(330, 254, 160, 42, "창으로 보기" if get_window().mode == Window.MODE_FULLSCREEN else "전체 화면", COL.stock, toggle_fullscreen)
	button(150, 302, 160, 42, "처음부터 다시", COL.menu, func(): modal = "reset")
	button(330, 302, 160, 42, "저장하고 끝내기", COL.mach, quit)
