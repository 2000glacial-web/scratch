extends Node3D
## 테이블 위 복권 한 장: 인쇄면, 은박, 긁기

const K := preload("res://scripts/kit.gd")
const Cards := preload("res://scripts/cards.gd")
const ART := {cash = preload("res://art/ticket_cash.png"), count = preload("res://art/ticket_count.png"), lucky = preload("res://art/ticket_lucky.png"), dodge = preload("res://art/ticket_dodge.png"), jack = preload("res://art/ticket_jack.png"),
	slot = preload("res://art/ticket_slot.png"), push = preload("res://art/ticket_push.png"), wheel = preload("res://art/ticket_wheel.png"), plinko = preload("res://art/ticket_plinko.png")} ## 기계 그림은 강화 칸에 쓴다
const TINT: Array[Color] = [Color("d98a4e"), Color("5f9c6a"), Color("4a7fc0"), Color("8d5bbd"), Color("d8a51e")] ## 가격마다 다른 띠의 색
const D := preload("res://scripts/data.gd")
const SIZE := Vector2(0.84, 0.525)
const PX := Vector2(512, 320) ## 복권 그림의 점 수
const FOIL := Rect2(14, 128, 484, 180) ## 은박 자리: 왼쪽은 그림 칸(자리는 cards.gd), 오른쪽은 강화 칸
const W := 242 ## 은박의 가로 점 수 (2점에 하나)
const UP := Rect2i(198, 0, 44, 90) ## 강화 칸
const NEED := 0.52 ## 이만큼 벗기면 저절로 다 열린다
const TOUCH := 0.05 ## 꽝 피하기는 조금만 긁어도 그 칸을 고른 것이다
const FINE := 13.0 ## 그때 긁개의 반지름. 옆 칸까지 긁지 않게
const SEEN := 0.5 ## 그림 하나를 이만큼 벗기면 무슨 그림인지 알아본 것으로 친다
const PEEL := 0.07 ## 꽝이 분명할 때 남은 칸을 벗기는 간격

var game: RefCounted
var paper := SubViewport.new()
var face := Control.new()
var mat := ShaderMaterial.new()
var mask := Image.create_empty(W, 90, false, Image.FORMAT_L8) ## 은박 2점에 하나
var mask_tex: ImageTexture
var cover := PackedByteArray()
var left: Array[int] = [] ## 칸마다 남은 은박. 마지막이 강화 칸
var known := {} ## 그림이나 숫자를 알아볼 수 있는 자리
var peel: Array[int] = [] ## 저절로 벗길 칸
var peel_t := 0.0
var sheet: MeshInstance3D
var dust := CPUParticles3D.new()
var icons: Texture2D = preload("res://art/icons.png")
var big: Font = preload("res://fonts/Galmuri14.ttf")
var small: Font = preload("res://fonts/Galmuri11.ttf")
var drop := 0.0
var dusty := 0.0 ## 가루가 더 날 시간
var wet := 0 ## 인쇄면을 다시 그릴 남은 프레임


func _ready() -> void:
	paper.size = Vector2i(PX)
	paper.render_target_update_mode = SubViewport.UPDATE_ONCE
	paper.disable_3d = true
	add_child(paper)
	face.size = PX
	face.draw.connect(_paint)
	paper.add_child(face)
	mat.shader = load("res://shaders/ticket.gdshader")
	mat.set_shader_parameter("paper", paper.get_texture())
	mat.set_shader_parameter("area", Vector4(FOIL.position.x / PX.x, FOIL.position.y / PX.y, FOIL.size.x / PX.x, FOIL.size.y / PX.y))
	mask_tex = ImageTexture.create_from_image(mask)
	mat.set_shader_parameter("mask", mask_tex)
	sheet = K.plane(self, SIZE, mat, Vector3(0, 0.004, 0), Vector3(-90, 0, 0))
	K.box(sheet, Vector3(SIZE.x, SIZE.y, 0.003), K.flat(Color(0.9, 0.86, 0.76)), Vector3(0, 0, -0.0025))
	K.spot(self, "ticket", Vector3(SIZE.x, 0.03, SIZE.y), Vector3(0, 0.0, 0))
	var q := QuadMesh.new()
	q.size = Vector2(0.011, 0.007)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.72, 0.75, 0.78)
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	dm.roughness = 0.5
	q.material = dm
	dust.mesh = q
	dust.amount = 60
	dust.lifetime = 0.7
	dust.emitting = false
	dust.local_coords = false
	dust.direction = Vector3(0, 1, 0.3)
	dust.spread = 55
	dust.initial_velocity_min = 0.25
	dust.initial_velocity_max = 0.7
	dust.gravity = Vector3(0, -3.2, 0)
	dust.angular_velocity_min = -400
	dust.angular_velocity_max = 400
	add_child(dust)


func refresh() -> void:
	var t: Dictionary = game.s.cur
	visible = not t.is_empty()
	mask.fill(Color.BLACK)
	cover.resize(W * 90)
	cover.fill(0)
	peel = []
	known = {}
	left.resize(Cards.UP + 1)
	left.fill(0)
	if visible:
		drop = 1.0
		mat.set_shader_parameter("foil", load("res://art/foil_%s.png" % t.k))
		for i in each():
			if is_open(i):
				continue
			var r := area(i)
			mask.fill_rect(r, Color.WHITE)
			left[i] = r.size.x * r.size.y
			for y in r.size.y:
				for x in r.size.x:
					cover[(r.position.y + y) * W + r.position.x + x] = i + 1
	mask_tex.update(mask)
	repaint()


## 칸의 은박 자리
func area(i: int) -> Rect2i:
	return UP if i == Cards.UP else Cards.rect(game.s.cur.k, i)


## 이 복권의 칸 번호 모두
func each() -> Array:
	return range(game.s.cur.open.size()) + [Cards.UP]


func is_open(i: int) -> bool:
	return game.s.cur.upo if i == Cards.UP else game.s.cur.open[i]


func repaint() -> void:
	wet = 3


func _text(f: Font, p: Vector2, s: String, size: int, c: Color, w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT, out := 0) -> void:
	if out:
		face.draw_string_outline(f, p, s, al, w, size, out, Color("2a1216"))
	else: # 굵게
		face.draw_string_outline(f, p, s, al, w, size, 3, c)
	face.draw_string(f, p, s, al, w, size, c)


static func short(v: float) -> String:
	var n := roundi(v)
	return D.comma(n) + "원" if n < 10000 else D.tenth(n / 1000) + "만원"


func _paint() -> void:
	var t: Dictionary = game.s.cur
	if t.is_empty():
		return
	face.draw_texture(ART[t.k], Vector2.ZERO)
	var ink := Color("231519")
	face.draw_rect(Rect2(6, 6, 356, 30), TINT[maxi(0, D.SIZE.find(int(t.p)))])
	_text(big, Vector2(18, 30), D.TICKET[t.k].n, 23, Color("fff6dc"))
	_text(big, Vector2(180, 30), "한 장 " + short(t.p), 21, Color("fff6dc"), 176, HORIZONTAL_ALIGNMENT_RIGHT)
	var safe := Cards.safe(t)
	var line := "최고 %s" % short(t.p * Cards.top(t.k))
	var rule := Cards.rule(t.k, t.p)
	if t.k == "dodge" and safe:
		line = "지금 %s" % short(Cards.value(t)) if safe > 0 else "꽝!"
		rule = "꽝을 만났어요" if safe < 0 else "모두 피했어요!" if safe == D.DODGE.size() else "다음 칸 %s, 그만하려면 끌어서 팔기" % short(D.DODGE[safe] * t.p)
	_text(big, Vector2(16, 89), line, 48, Color("ffe04a"), -1, HORIZONTAL_ALIGNMENT_LEFT, 10)
	_text(small, Vector2(18, 116), rule, 19 if rule.length() < 25 else 17, ink)
	# 강화 칸
	if t.up == "":
		_text(big, Vector2(406, 205), "강화", 24, Color("8a7f74"), 96, HORIZONTAL_ALIGNMENT_CENTER)
		_text(big, Vector2(406, 235), "없음", 24, Color("8a7f74"), 96, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		if t.upo:
			face.draw_rect(Rect2(410, 128, 88, 180), Color("ffd84a"))
		var top: bool = t.get("upn", 5) >= 5
		if top and t.upo: # 가장 큰 강화는 붉은 바탕에 빛살
			face.draw_rect(Rect2(410, 128, 88, 180), Color("d5281c"))
			for i in 12:
				var a := i * TAU / 12
				face.draw_colored_polygon(PackedVector2Array([Vector2(454, 176), Vector2(454, 176) + Vector2.from_angle(a - 0.12) * 43, Vector2(454, 176) + Vector2.from_angle(a + 0.12) * 43]), Color("ffd84a"))
			ink = Color("fff6dc")
		face.draw_texture_rect_region(ART[t.up], Rect2(412, 136, 84, 76), Rect2(372, 6, 126, 114))
		_text(big, Vector2(406, 240), {slot = "슬롯", push = "푸셔", wheel = "룰렛", plinko = "구슬"}[t.up], 24, ink, 96, HORIZONTAL_ALIGNMENT_CENTER)
		_text(big, Vector2(406, 266), "상금", 20, ink, 96, HORIZONTAL_ALIGNMENT_CENTER)
		_text(big, Vector2(406, 298), "+%d%%" % t.get("upn", 5), 32 if top else 26, Color("ffe04a") if top and t.upo else Color("c3261c"), 96, HORIZONTAL_ALIGNMENT_CENTER)
		ink = Color("231519")
	for i in t.games.size():
		var r := Rect2(FOIL.position + Vector2(area(i).position) * 2.0, Vector2(area(i).size) * 2.0)
		face.draw_rect(r, Color("7c5a48", 0.35), false, 1.5)
		_cell(t, i, r, ink)


func _icon(i: int, at: Vector2, size: float) -> void:
	face.draw_texture_rect_region(icons, Rect2(at, Vector2(size, size)), Rect2((i % 8) * 64, (i / 8) * 64, 64, 64))


func _cell(t: Dictionary, i: int, r: Rect2, ink: Color) -> void:
	var g: Dictionary = t.games[i]
	var o := r.position
	if t.open[i] and (g.v > 0 if t.k != "jack" else Cards.value(t) > 0) and (t.k != "lucky" or Cards.ended(t)):
		face.draw_rect(r.grow(-3), Color("ffd84a"))
	match t.k:
		"cash":
			_icon(g.a, o + Vector2(4, 8), 44)
			_icon(g.b, o + Vector2(50, 8), 44)
			var line := short(g.v if g.v > 0 else g.lv)
			_text(big, o + Vector2(96, 39), line, 25 if line.length() < 7 else 20, ink, 92, HORIZONTAL_ALIGNMENT_CENTER)
		"count":
			_icon(g.a, o + Vector2((r.size.x - 48) / 2.0, 6), 48)
		"lucky":
			if i < 2:
				face.draw_circle(r.get_center(), 24, Color("ffd84a"))
				face.draw_arc(r.get_center(), 24, 0, TAU, 28, ink, 2.5)
				_text(big, Vector2(o.x, o.y + 40), str(int(g.a)), 28, ink, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
			else:
				_text(big, o + Vector2(4, 40), str(int(g.a)), 28, ink, 44, HORIZONTAL_ALIGNMENT_CENTER)
				var line := short(g.v if g.v > 0 else g.lv)
				_text(small, o + Vector2(48, 37), line, 17 if line.length() < 7 else 15, ink, r.size.x - 50, HORIZONTAL_ALIGNMENT_CENTER)
		"dodge":
			var c := r.get_center()
			if g.bad:
				face.draw_rect(r, Color("e8695a"))
				_text(big, Vector2(o.x, o.y + 35), "꽝", 30, Color("3a0d0a"), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
			else:
				face.draw_rect(r, Color("cfe8b8"))
				face.draw_arc(c, 15, 0, TAU, 28, Color("2f7a3a"), 5.0)
		"jack":
			_icon(g.a, r.get_center() - Vector2(52, 62), 104)
			var z: int = D.TICKET.jack.pics.find(int(g.a))
			_text(big, Vector2(o.x, r.end.y - 20), short(D.TICKET.jack.prize[z][0] * t.p) if z < D.TICKET.jack.prize.size() else "꽝", 22, ink, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)


## 테이블 위 점(전역 좌표)을 은박 좌표로
func to_foil(p: Vector3) -> Vector2:
	var q := to_local(p)
	return ((Vector2(q.x, q.z) / SIZE + Vector2(0.5, 0.5)) * PX - FOIL.position) / 2.0


## a에서 b까지 긁는다. 벗겨진 점 수를 돌려준다
func scratch(a: Vector3, b: Vector3, r_px: float) -> int:
	var t: Dictionary = game.s.cur
	if t.is_empty():
		return 0
	var p0 := to_foil(a)
	var p1 := to_foil(b)
	var fine: bool = t.k == "dodge"
	var up := fine and p1.x > UP.position.x - 3 # 강화 칸은 조심할 것이 없다
	var r := int((minf(r_px, FINE) if fine and not up else r_px) / 2.0 + 0.5)
	var n := maxi(1, ceili(p0.distance_to(p1) / (r * 0.6)))
	var gone := 0
	for i in n + 1:
		var c := Vector2i(p0.lerp(p1, float(i) / n).round())
		for j in range(maxi(-r, -c.y), mini(r, 89 - c.y) + 1):
			var half := int(sqrt(float(r * r - j * j)) + 0.5 + randf() * 1.2)
			var x0 := maxi(0, c.x - half)
			var x1 := mini(W if up or not fine else UP.position.x, c.x + half + 1)
			if up:
				x0 = maxi(x0, UP.position.x)
			if x1 <= x0:
				continue
			mask.fill_rect(Rect2i(x0, c.y + j, x1 - x0, 1), Color.BLACK)
			for q in range((c.y + j) * W + x0, (c.y + j) * W + x1):
				if cover[q]:
					left[cover[q] - 1] -= 1
					cover[q] = 0
					gone += 1
	if gone:
		mask_tex.update(mask)
		dust.global_position = b
		dust.emitting = true
		dusty = 0.12
	for i in each():
		if not is_open(i) and left[i] < area(i).get_area() * (1.0 - (TOUCH if fine and i != Cards.UP else NEED)):
			reveal(i)
			if fine and Cards.ended(t):
				break
	if gone:
		_finish()
	return gone


## 꽝이 틀림없거나 꽝 피하기가 끝났으면 남은 칸을 마저 벗긴다
func _finish() -> void:
	var t: Dictionary = game.s.cur
	if not peel.is_empty() or t.is_empty() or not t.open.has(false):
		return
	if (t.k == "dodge" and Cards.ended(t)) or Cards.hopeless(t, _seen):
		peel_t = 0.5 if t.k == "dodge" else PEEL
		for i in t.open.size():
			if not t.open[i]:
				peel.append(i)


## 칸의 그림이나 숫자를 모두 알아볼 수 있는지
func _seen(i: int) -> bool:
	if game.s.cur.open[i]:
		return true
	var l := Cards.marks(game.s.cur.k, i)
	for n in l.size():
		if known.has(i * 2 + n):
			continue
		var hid := 0
		for y in range(l[n].position.y, l[n].end.y):
			var x := y * W + l[n].position.x
			hid += l[n].size.x - cover.slice(x, x + l[n].size.x).count(0)
		if hid > l[n].get_area() * (1.0 - SEEN):
			return false
		known[i * 2 + n] = true
	return not l.is_empty()


## 칸 가운데의 자리 (전역)
func cell(i: int) -> Vector3:
	var c := (FOIL.position + (Vector2(area(i).position) + Vector2(area(i).size) / 2.0) * 2.0) / PX - Vector2(0.5, 0.5)
	return to_global(Vector3(c.x * SIZE.x, 0.01, c.y * SIZE.y))


## 한 칸의 은박을 마저 벗기고 결과를 보여 준다
func reveal(i: int) -> void:
	var r := area(i)
	mask.fill_rect(r, Color.BLACK)
	for y in r.size.y:
		for x in r.size.x:
			cover[(r.position.y + y) * W + r.position.x + x] = 0
	left[i] = 0
	mask_tex.update(mask)
	dust.global_position = cell(i)
	dust.emitting = true
	dusty = 0.12
	game.open_game(i)
	repaint()


func _process(dt: float) -> void:
	dusty -= dt
	peel_t -= dt
	if not peel.is_empty() and peel_t <= 0:
		peel_t = PEEL
		if not is_open(peel[0]):
			reveal(peel[0])
		peel.pop_front()
	if dusty <= 0: # 긁는 동안에만 가루가 난다
		dust.emitting = false
	if wet > 0:
		wet -= 1
		face.queue_redraw()
		paper.render_target_update_mode = SubViewport.UPDATE_ONCE
	if drop > 0: # 새 복권이 테이블에 미끄러져 들어온다
		drop = maxf(0.0, drop - dt * 4.0)
		sheet.position = Vector3(-0.5 * drop * drop, 0.004 + 0.06 * drop, 0.1 * drop)
		sheet.rotation_degrees = Vector3(-90, 14 * drop * drop, 0)
