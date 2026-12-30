extends Node3D
## 테이블 위 복권 한 장: 인쇄면, 은박, 긁기

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const SIZE := Vector2(0.84, 0.525)
const PX := Vector2(512, 320) ## 복권 그림의 점 수
const FOIL := Rect2(14, 128, 380, 180) ## 은박 자리
const NEED := 0.52 ## 이만큼 벗기면 저절로 다 열린다

var game: RefCounted
var paper := SubViewport.new()
var face := Control.new()
var mat := ShaderMaterial.new()
var mask := Image.create_empty(190, 90, false, Image.FORMAT_L8) ## 은박 2점에 하나
var mask_tex: ImageTexture
var cover := PackedByteArray()
var left: Array[int] = [0, 0, 0, 0, 0, 0]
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
	mat.set_shader_parameter("foil", load("res://art/foil.png"))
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
	cover.resize(190 * 90)
	cover.fill(0)
	if visible:
		drop = 1.0
		for i in 6:
			left[i] = 0
			if t.open[i]:
				continue
			var r := Rect2i((i / 3) * 95, (i % 3) * 30, 95, 30)
			mask.fill_rect(r, Color.WHITE)
			left[i] = r.size.x * r.size.y
			for y in r.size.y:
				for x in r.size.x:
					cover[(r.position.y + y) * 190 + r.position.x + x] = i + 1
		mat.set_shader_parameter("gold", 1.0 if t.gold else 0.0)
	mask_tex.update(mask)
	repaint()


func repaint() -> void:
	wet = 3


func _text(f: Font, p: Vector2, s: String, size: int, c: Color, w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT, out := 0) -> void:
	if out:
		face.draw_string_outline(f, p, s, al, w, size, out, Color("2a1216"))
	else: # 굵게
		face.draw_string_outline(f, p, s, al, w, size, 3, c)
	face.draw_string(f, p, s, al, w, size, c)


static func short(v: float) -> String:
	var n := int(v)
	return D.comma(n) + "원" if n < 10000 else D.tenth(n / 1000) + "만원"


func _paint() -> void:
	var t: Dictionary = game.s.cur
	if t.is_empty():
		return
	face.draw_texture(load("res://art/ticket_%s.png" % t.k), Vector2.ZERO)
	var ink := Color("231519")
	_text(big, Vector2(18, 34), D.TICKET_NAME[t.k] + ("  황금" if t.gold else ""), 30, ink)
	var top := short(t.p * 1000.0) if t.k == "cash" else "주가를 올려라" if t.k == "stock" else "기계를 키워라"
	_text(big, Vector2(16, 90), top, 56 if t.k == "cash" else 48, Color("ffe04a") if t.k == "cash" else Color("fff6dc"), -1, HORIZONTAL_ALIGNMENT_LEFT, 14)
	_text(small, Vector2(18, 116), "게임마다 그림 2개가 같으면 당첨", 20, ink)
	_text(small, Vector2(406, 154), "한 장", 20, ink, 96, HORIZONTAL_ALIGNMENT_CENTER)
	_text(big, Vector2(406, 184), short(t.p), 22, ink, 96, HORIZONTAL_ALIGNMENT_CENTER)
	_text(small, Vector2(406, 226), "%06d" % (game.s.made * 37 % 1000000), 18, ink, 96, HORIZONTAL_ALIGNMENT_CENTER)
	for i in 6:
		var o := FOIL.position + Vector2((i / 3) * 190, (i % 3) * 60)
		var g: Dictionary = t.games[i]
		var won: bool = g.a == g.b
		if won and t.open[i]:
			face.draw_rect(Rect2(o + Vector2(3, 3), Vector2(184, 54)), Color("ffd84a") if g.t != "down" else Color("ff9c8a"))
		for k in 2:
			var pic: int = g.a if k == 0 else g.b
			face.draw_texture_rect_region(icons, Rect2(o + Vector2(4 + k * 46, 8), Vector2(44, 44)), Rect2((pic % 8) * 64, (pic / 8) * 64, 64, 64))
		var look: String = g.t if g.t != "x" else g.look
		var line := ""
		match look:
			"won": line = short(g.v if g.t == "won" else g.lv)
			"up": line = "주가 ▲"
			"down": line = "폭락 ▼"
			"buff": line = {push = "밀기", plinko = "구슬", wheel = "룰렛", slot = "슬롯"}[g.m] + " +30%"
		_text(big, o + Vector2(96, 39), line, 25 if line.length() < 7 else 20, ink, 92, HORIZONTAL_ALIGNMENT_CENTER)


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
	var r := int(r_px / 2.0 + 0.5)
	var n := maxi(1, ceili(p0.distance_to(p1) / (r * 0.6)))
	var gone := 0
	for i in n + 1:
		var c := Vector2i(p0.lerp(p1, float(i) / n).round())
		for j in range(maxi(-r, -c.y), mini(r, 89 - c.y) + 1):
			var half := int(sqrt(float(r * r - j * j)) + 0.5 + randf() * 1.2)
			var x0 := maxi(0, c.x - half)
			var x1 := mini(190, c.x + half + 1)
			if x1 <= x0:
				continue
			mask.fill_rect(Rect2i(x0, c.y + j, x1 - x0, 1), Color.BLACK)
			for q in range((c.y + j) * 190 + x0, (c.y + j) * 190 + x1):
				if cover[q]:
					left[cover[q] - 1] -= 1
					cover[q] = 0
					gone += 1
	if gone:
		mask_tex.update(mask)
		dust.global_position = b
		dust.emitting = true
		dusty = 0.12
	for i in 6:
		if not t.open[i] and left[i] < 95 * 30 * (1.0 - NEED):
			mask.fill_rect(Rect2i((i / 3) * 95, (i % 3) * 30, 95, 30), Color.BLACK)
			for y in 30:
				for x in 95:
					cover[((i % 3) * 30 + y) * 190 + (i / 3) * 95 + x] = 0
			mask_tex.update(mask)
			game.open_game(i)
			repaint()
	return gone


func _process(dt: float) -> void:
	dusty -= dt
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
