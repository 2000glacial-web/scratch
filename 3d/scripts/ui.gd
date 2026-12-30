extends Control
## 화면 위 글씨와 창

const D := preload("res://scripts/data.gd")
const Deco := preload("res://scripts/deco.gd")
const Chart := preload("res://scripts/chart.gd")
const Table := preload("res://scripts/table.gd")
const INK := Color("17120f")
const AMBER := Color("ffb84a")
const CREAM := Color("f3e6c8")
const DIM := Color("a8997c")

var main: Node3D
var game: RefCounted
var f1: Font = preload("res://fonts/Galmuri11.ttf")
var f2: Font = preload("res://fonts/Galmuri14.ttf")
var cash := Label.new()
var sub := Label.new()
var toast := Label.new()
var toast_t := 0.0
var tip := Label.new()
var goal := Label.new() ## 정면 위쪽의 작은 목표 금액
var shade := ColorRect.new()
var panel := PanelContainer.new()
var body := VBoxContainer.new()
var open := "" ## 지금 열린 창
var open_arg := ""
var mid := CenterContainer.new()
var live: Array[Callable] = [] ## 창이 열려 있는 동안 계속 고쳐 쓰는 글씨
var bar := VBoxContainer.new()
var turns: Array[Button] = []

## 창에 보여 주는 명령어: [번호, 이름, 켜고 끌 수 있는지, 하는 일]
const CMD := [
	["L1", "주인공 빛 하나", true, "천장 전등 하나로 복권을 가장 밝게"],
	["L2", "밝고 어두운 차이", true, "밝은 곳과 어두운 곳을 크게 벌리기"],
	["L3", "따뜻한 빛, 차가운 그림자", true, "빛은 노랗게, 그늘은 푸르게"],
	["L4", "부드러운 그림자", true, "멀어질수록 흐려지는 그림자"],
	["L5", "먼지 안개", true, "전등 아래 빛줄기가 보이게"],
	["L6", "빛 번짐", true, "전광판과 전구만 은은하게 번지기"],
	["L7", "튕긴 빛", true, "테이블과 바닥에서 되비친 약한 빛"],
	["L8", "필름 밝기", true, "밝은 곳이 하얗게 날아가지 않게"],
	["G1", "그림 방향", false, "낡은 복권방, 정해 둔 색만 쓰기"],
	["G2", "굵은 픽셀", true, "낮은 해상도로 그려 크게 보이기"],
	["G3", "적은 색과 점무늬", true, "옛날 게임기처럼 색 줄이기"],
	["G4", "각진 부품 세트", false, "면이 적은 모양을 돌려 쓰기"],
	["G5", "낡은 표면", false, "벗겨진 칠, 녹물, 손때"],
	["G6", "구석 어둡게", true, "틈과 물건 밑에 그늘"],
	["G7", "손맛", true, "당첨되면 전등과 화면이 흔들리기"],
	["G8", "찍어 보고 고치기", false, "화면을 찍어 비교하며 다듬기"],
]


func box(c: Color, edge: Color, w := 2, pad := 14) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.border_color = edge
	b.set_border_width_all(w)
	b.set_content_margin_all(pad)
	b.anti_aliasing = false
	return b


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = f1
	th.default_font_size = 20
	th.set_color("font_color", "Label", CREAM)
	th.set_color("font_color", "Button", CREAM)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_pressed_color", "Button", AMBER)
	th.set_color("font_disabled_color", "Button", Color("6f6452"))
	th.set_stylebox("normal", "Button", box(Color("3a2a20"), Color("7a5a38"), 2, 9))
	th.set_stylebox("hover", "Button", box(Color("543a26"), AMBER, 2, 9))
	th.set_stylebox("pressed", "Button", box(Color("251a14"), AMBER, 2, 9))
	th.set_stylebox("disabled", "Button", box(Color("241d19"), Color("3d342b"), 2, 9))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_constant("separation", "VBoxContainer", 10)
	th.set_constant("separation", "HBoxContainer", 10)
	theme = th

	var top := VBoxContainer.new()
	top.mouse_filter = MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 0)
	var back := PanelContainer.new()
	back.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT) # 기계를 가리지 않는 왼쪽 아래
	back.grow_vertical = GROW_DIRECTION_BEGIN
	back.offset_left = 14
	back.offset_bottom = -12
	back.offset_top = -12
	back.mouse_filter = MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", box(Color(0.05, 0.035, 0.03, 0.82), Color("7a5a38"), 2, 10))
	add_child(back)
	back.add_child(top)
	for l in [cash, sub]:
		l.add_theme_font_override("font", f2)
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02))
		l.mouse_filter = MOUSE_FILTER_IGNORE
		top.add_child(l)
	cash.add_theme_font_size_override("font_size", 38)
	cash.add_theme_constant_override("outline_size", 10)
	cash.add_theme_color_override("font_color", Color("ffd35a"))
	sub.add_theme_font_size_override("font_size", 17)
	sub.add_theme_constant_override("outline_size", 8)

	bar.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT) # 기계와 전광판을 가리지 않는 오른쪽 아래
	bar.grow_horizontal = GROW_DIRECTION_BEGIN
	bar.grow_vertical = GROW_DIRECTION_BEGIN
	bar.offset_right = -12
	bar.offset_bottom = -12
	bar.add_theme_constant_override("separation", 5)
	add_child(bar)
	for b in [["판돈", "tier"], ["돈 나누기", "ratio"], ["장신구", "shelf"], ["명령어", "cmd"], ["메뉴", "menu"]]:
		var q := button(b[0], func(): show_panel(b[1]) if open != b[1] else close())
		q.name = b[1]
		q.add_theme_font_size_override("font_size", 17)
		bar.add_child(q)

	for v in [-1, 1]: # 화면 양 끝의 고개 돌리기 단추
		var q := button("", func(): main.look(main.view + v))
		q.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT if v < 0 else PRESET_CENTER_RIGHT)
		q.grow_horizontal = GROW_DIRECTION_END if v < 0 else GROW_DIRECTION_BEGIN
		q.offset_left = 12 if v < 0 else -12
		q.offset_right = 12 if v < 0 else -12
		add_child(q)
		turns.append(q)

	goal.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	goal.grow_horizontal = GROW_DIRECTION_BOTH
	goal.offset_top = 6
	goal.add_theme_font_size_override("font_size", 16)
	goal.add_theme_color_override("font_color", Color("8fe0a4"))
	goal.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.03))
	goal.add_theme_constant_override("outline_size", 8)
	goal.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(goal)

	for l in [toast, tip]:
		l.add_theme_font_size_override("font_size", 22 if l == toast else 18)
		l.add_theme_stylebox_override("normal", box(Color(0.07, 0.05, 0.04, 0.94), AMBER if l == toast else Color("7a5a38"), 2, 10))
		l.mouse_filter = MOUSE_FILTER_IGNORE
		l.visible = false
		add_child(l)

	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.visible = false
	shade.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and open != "item" and open != "win": close())
	add_child(shade)
	mid.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mid.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(mid)
	panel.add_theme_stylebox_override("panel", box(Color(0.085, 0.065, 0.055, 0.97), AMBER, 3, 22))
	panel.visible = false
	mid.add_child(panel)
	panel.add_child(body)


func button(text: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(f)
	b.focus_mode = FOCUS_NONE
	return b


func label(text: String, size_ := 20, c := CREAM, w := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", c)
	if size_ >= 24:
		l.add_theme_font_override("font", f2)
	if w > 0:
		l.custom_minimum_size.x = w
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func say(t: String, sec := 3.5) -> void:
	toast.text = t
	toast_t = sec


func _process(dt: float) -> void:
	var s: Dictionary = game.s
	cash.text = D.won(main.shown_cash)
	var pot: float = s.pot.mach + s.pot.stock
	sub.text = "판돈 %s" % D.won(game.price()) + ("   바닥에 %s" % D.won(s.floor) if s.floor >= 1 else "") + ("\n투입기 %s" % D.won(s.pot.mach) if s.lv.feed else "")
	bar.get_node("ratio").visible = s.lv.feed > 0 or s.lv.bot > 0
	bar.get_node("tier").visible = s.lv.tier > 0
	turns[0].visible = main.view > -1 and not s.won
	turns[0].text = "◀ 뽑기" if main.view == 0 else "◀ 정면"
	turns[1].visible = main.view < 1 and not s.won
	turns[1].text = "상점 ▶" if main.view == 0 else "정면 ▶"
	bar.get_node("shelf").visible = s.on.has("gacha")
	goal.visible = main.view == 0 and not s.won
	goal.text = "돈을 다 모았어요! 오른쪽 탈출문으로 ▶" if s.cash >= D.GOAL else "탈출까지 " + D.won(ceilf(D.GOAL - s.cash))
	toast_t -= dt
	toast.visible = toast_t > 0
	if toast.visible:
		toast.reset_size()
		toast.position = Vector2((size.x - toast.size.x) / 2, 34)
	var h: String = main.hint() if open == "" else ""
	tip.visible = h != ""
	if h != "":
		tip.text = h
		tip.reset_size()
		var m := get_local_mouse_position() + Vector2(20, 18)
		tip.position = m.min(size - tip.size - Vector2(8, 8)).max(Vector2.ZERO)
	for f in live:
		f.call()


# ───────── 창 ─────────
func close() -> void:
	open = ""
	panel.visible = false
	shade.visible = false
	live.clear()


func show_panel(id: String, arg := "") -> void:
	open = id
	open_arg = arg
	live.clear()
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	panel.visible = true
	shade.visible = true
	shade.color.a = 0.0 if id == "cmd" else 0.55 # 명령어 창은 화면을 비교할 수 있게 왼쪽에 붙인다
	mid.offset_right = -560.0 if id == "cmd" else 0.0
	call("_p_" + id)
	panel.reset_size()


func again() -> void:
	show_panel(open, open_arg)


func head(t: String, note := "") -> void:
	var r := HBoxContainer.new()
	var a := label(t, 30, AMBER)
	a.size_flags_horizontal = SIZE_EXPAND_FILL
	r.add_child(a)
	if open != "item" and open != "win":
		r.add_child(button(" X ", close))
	body.add_child(r)
	if note != "":
		body.add_child(label(note, 18, DIM, 500 if open == "cmd" else 620))


func row(name_: String, desc: String, btn: String, f: Callable, ok: Callable, w := 400.0) -> void:
	var r := HBoxContainer.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.custom_minimum_size.x = w
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_child(label(name_, 21))
	if desc != "":
		v.add_child(label(desc, 17, DIM))
	r.add_child(v)
	if btn != "":
		var b := button(btn, f)
		b.custom_minimum_size.x = 170
		r.add_child(b)
		live.append(func(): b.disabled = not ok.call())
	body.add_child(r)


func _p_tier() -> void:
	head("판돈", "복권 한 장 값이자 기계에 한 번 넣는 돈이에요. 더 큰 판돈은 상점에서 살 수 있어요.")
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(button("  -  ", func(): game.set_tier(-1); again()))
	r.add_child(label(D.won(game.price()), 30, AMBER))
	r.add_child(button("  +  ", func(): game.set_tier(1); again()))
	body.add_child(r)


func pic(q: int) -> TextureRect:
	var a := AtlasTexture.new()
	a.atlas = preload("res://art/symbols.png")
	a.region = Rect2(q * 40, 0, 40, 40)
	var r := TextureRect.new()
	r.texture = a
	r.texture_filter = TEXTURE_FILTER_NEAREST
	r.custom_minimum_size = Vector2(40, 40)
	return r


func _p_reel() -> void:
	head("슬롯 부품", "하나씩 사서 슬롯머신을 키워요.")
	for id in ["s_swap", "s_devil", "s_wild", "s_hold", "s_combo"]:
		var u: Dictionary = D.UP.filter(func(q): return q.id == id)[0]
		var lv: int = game.s.lv[id]
		var c: int = game.cost(u)
		var i: Array = main.Shop.step(id, lv)
		row("%s  %d/%d" % [i[0], lv, u.cost.size()], i[1], D.won(c) if c > 0 else "끝", func():
			if game.upgrade(u): again(), func(): return c > 0 and game.s.cash >= c, 520)


func _p_mups() -> void:
	head("기계 강화", "한 단계마다 상금이 1.1배, 5단계마다 1.25배 커져요.")
	for m in D.PLAY:
		if not game.s.on.has(m):
			row(D.M[m].n, "아직 닫혀 있어요", "잠김", func(): pass, func(): return false)
			continue
		var lv: int = game.s.mlv[m]
		var c: int = game.up_cost(m)
		row("%s  %d단계" % [D.M[m].n, lv], "지금 상금 x%.2f" % D.level_mult(lv), D.won(c) if c > 0 else "끝", func():
			if game.upgrade_machine(m): again(), func(): return c > 0 and game.s.cash >= c)


func _p_ratio() -> void:
	head("돈 나누기", "바닥에서 모은 돈을 어디에 쓸지 정해요. 투입기는 이 돈으로 기계를 돌려요.")
	for k in [["mach", "투입기로"], ["stock", "자동 매매기로"]]:
		if (k[0] == "mach" and not game.s.lv.feed) or (k[0] == "stock" and not game.s.lv.bot):
			continue
		var r := HBoxContainer.new()
		var a := label(k[1], 22, CREAM)
		a.custom_minimum_size.x = 240
		r.add_child(a)
		r.add_child(button(" -10 ", func(): game.change_ratio(k[0], -10); again()))
		var v := label("%d%%" % game.s.ratio[k[0]], 26, AMBER)
		v.custom_minimum_size.x = 80
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r.add_child(v)
		r.add_child(button(" +10 ", func(): game.change_ratio(k[0], 10); again()))
		body.add_child(r)
	body.add_child(label("나머지 %d%%는 내 돈더미로 가요." % game.ratio_rest(), 20))
	if game.s.lv.feed:
		var r := HBoxContainer.new()
		for m in game.open_machines():
			r.add_child(button(D.M[m].n + (": 끔" if game.s.off.has(m) else ": 켬"), func():
				if game.s.off.has(m): game.s.off.erase(m)
				else: game.s.off[m] = true
				again()))
		body.add_child(r)
	var p := label("", 20, DIM)
	body.add_child(p)
	live.append(func(): p.text = "투입기에 든 돈 %s, 매매기에 든 돈 %s" % [D.won(game.s.pot.mach), D.won(game.s.pot.stock)])
	body.add_child(button("모두 꺼내기", func(): game.take_pot()))


const ODDS := {
	push = "앞으로 떨어진 동전은 내 돈, 앞쪽 양옆 틈에 빠진 동전은 기계 몫이에요.",
	plinko = "구슬이 못마다 왼쪽과 오른쪽으로 반반씩 튕겨요. 양 끝 칸일수록 드물고 크게 따요.",
	wheel = "0부터 36까지 37칸이에요. 숫자 사이의 선을 누르면 여러 숫자에 함께 걸려요. 0이 나오면 1대 1 내기는 절반을 돌려줘요.",
	slot = "가로 3줄과 대각선 2줄, 모두 5줄이 당첨 줄이에요. 한 줄에 같은 그림 셋이면 당첨이고, 여러 줄이 맞으면 모두 더해요.",
}


func _p_machine() -> void:
	var m := open_arg
	head(D.M[m].n, ODDS[m])
	var lv: int = game.s.mlv[m]
	var c: int = game.up_cost(m)
	var big := (lv + 1) % 5 == 0
	row("%d단계  상금 x%.2f" % [lv, D.level_mult(lv)], "" if c < 0 else "다음 단계: 상금이 %s배 더 커져요" % ("1.25" if big else "1.1"), D.won(c) if c > 0 else "끝", func():
		if game.upgrade_machine(m): again(), func(): return c > 0 and game.s.cash >= c, 420)
	var g := label("", 20)
	body.add_child(g)
	live.append(func(): g.text = "%s 게이지 %d%%  (가득 차면 다음 판은 큰 당첨%s)" % ["도깨비" if m == "slot" else "꽝", int(100.0 * game.s.gauge[m] / D.GAUGE[m]), ", 그 뒤 %d판은 상금 2배" % D.DEVIL[game.s.lv.s_devil] if m == "slot" and game.s.lv.s_devil else ""])
	if m == "push":
		g.visible = false
		var pg := label("", 20)
		body.add_child(pg)
		live.append(func(): pg.text = "다음 보상까지 동전 %d개" % ceili(D.GAUGE.push - game.s.gauge.push))
		body.add_child(label("동전 탑, 동전 캡슐(3~6개), 보석(10개어치)이 차례로 내려와요. 그림을 눌러도 동전이 떨어져요.", 18, DIM, 480))
		var pic := TextureRect.new() # 가까이 보기
		pic.texture = main.machines.pane.get_texture()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.texture_filter = TEXTURE_FILTER_NEAREST
		pic.custom_minimum_size = Vector2(0, 390)
		pic.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: main.insert(m))
		body.add_child(pic)
	if m == "plinko":
		var bins: Array = game.way().b.map(func(v): return D.short(v * game.bonus("plinko")))
		body.add_child(label("지금 칸:  " + "   ".join(bins), 20, AMBER))
		if game.s.lv.pins < 4:
			body.add_child(label("강화하면 칸의 배수가 올라가고, 오른쪽 상점에서 칸을 늘려요.", 18, DIM))
		else:
			body.add_child(label("위험도: 평균은 비슷하고, 높을수록 드물지만 크게 따요", 18, DIM))
			var gr := HBoxContainer.new()
			for i in D.RISK.size():
				var b := button("%s  끝 칸 x%s" % [D.RISK[i].n, D.short(D.RISK[i].b[0] * game.bonus("plinko"))], func(): game.s.risk = i; again())
				b.custom_minimum_size.x = 170
				if game.s.risk == i:
					b.add_theme_stylebox_override("normal", box(Color("7a4a12"), AMBER, 3, 9))
				gr.add_child(b)
			body.add_child(gr)
	if m == "wheel":
		var tb := Table.new()
		tb.game = game
		body.add_child(tb)
		var bl := label("", 20, AMBER)
		body.add_child(bl)
		live.append(func():
			var w: Array = tb.over if not tb.over.is_empty() else game.s.wager
			bl.text = "%s: 맞으면 %d배를 돌려받아요 (37번에 %d번)" % [D.bet_name(w), int(D.bet_mult(w)), w.size()])
	if m == "slot":
		var gr := GridContainer.new()
		gr.columns = 3
		gr.add_theme_constant_override("h_separation", 26)
		for q in 6:
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 0)
			for k in 3:
				h.add_child(pic(q))
			h.add_child(label("  %d배" % D.SLOT_PAY[q], 20, CREAM))
			gr.add_child(h)
		body.add_child(gr)
		var w := HBoxContainer.new()
		w.add_child(pic(D.WILD))
		w.add_child(label(" 만능 그림: 어떤 그림과도 맞아요. 상점의 슬롯 부품에서 넣어요" if game.s.lv.s_wild == 0 else " 만능 그림: 어떤 그림과도 맞아요. 셋이면 %d배" % D.SLOT_PAY[D.WILD], 18, DIM))
		body.add_child(w)
		if game.s.lv.s_hold:
			var hl := label("", 18, AMBER)
			body.add_child(hl)
			var hb := HBoxContainer.new()
			for i in 3:
				var r := button("%d번 릴 다시" % (i + 1), func(): game.hold_pick(i))
				r.custom_minimum_size.x = 170
				hb.add_child(r)
				live.append(func(): r.disabled = not game.spin.has("wait"))
			body.add_child(hb)
			live.append(func(): hl.text = "다시 돌릴 릴을 골라요!" if game.spin.has("wait") else "릴 붙잡기: 준비됐어요" if game.s.hold_n <= 0 else "릴 붙잡기: %d판 뒤에 다시 쓸 수 있어요" % game.s.hold_n)
	var b := button("돈 넣기 (%s)" % D.won(game.price()), func(): main.insert(m))
	body.add_child(b)
	live.append(func(): b.disabled = game.s.cash < game.price() or not game.has_room(m))


func _p_unlock() -> void:
	var m := open_arg
	head(D.M[m].n)
	body.add_child(label({push = "동전을 넣으면 앞쪽 동전이 밀려 떨어져요. 조금씩 꾸준히 벌어요.", slot = "자주 잃지만 한 번에 크게 딸 수 있어요.", plinko = "구슬이 못에 튕기며 떨어져요. 끝으로 갈수록 크게 벌어요.", wheel = "어디에 걸지 내가 골라요.", gacha = "장신구를 뽑아요. 진열하면 수입이 늘고, 팔 수도 있어요.", stock = "주가가 쌀 때 사서 비쌀 때 팔아요."}[m], 20, CREAM, 480))
	if m in D.PLAY:
		body.add_child(label("처음 10번은 합쳐서 꼭 이득이에요!", 20, AMBER))
	var b := button("%s 내고 열기" % D.won(D.M[m].c), func():
		if game.unlock(m): close())
	body.add_child(b)
	live.append(func(): b.disabled = game.s.cash < D.M[m].c)


func _p_stock() -> void:
	head("방구석전자", "점선은 내가 산 값이에요. 주식 복권이 당첨되면 주가가 올라요.")
	var c := Chart.new()
	c.game = game
	c.custom_minimum_size = Vector2(680, 330)
	body.add_child(c)
	var l := label("", 21)
	body.add_child(l)
	live.append(func():
		var s: Dictionary = game.s
		if s.sh > 0:
			var v: float = s.sh * game.stock()
			l.text = "가진 주식 %s   %s%s" % [D.won(v), "이익 +" if v >= s.inv else "손해 -", D.won(absf(v - s.inv))]
			l.add_theme_color_override("font_color", Color("8fd66a") if v >= s.inv else Color("ff8a70"))
		else:
			l.text = "가진 주식이 없어요. 지금 판돈으로는 %s까지 살 수 있어요" % D.won(game.p_stock())
			l.add_theme_color_override("font_color", CREAM))
	var r := HBoxContainer.new()
	for q in [["가진 돈의 25%", 0.25], ["절반", 0.5], ["살 수 있는 만큼", 1.0]]:
		r.add_child(button(q[0] + " 사기", func(): game.buy_stock(q[1])))
	var b := button("모두 팔기", func(): game.sell_stock())
	r.add_child(b)
	live.append(func(): b.disabled = game.s.sh <= 0)
	body.add_child(r)


func _p_item() -> void:
	var it: Dictionary = game.s.item
	if it.is_empty():
		close()
		return
	var d: Dictionary = D.DECO[it.i]
	head(d.n, ["흔한 장신구", "좋은 장신구", "희귀한 장신구!"][d.g])
	body.add_child(_turntable(it.i))
	body.add_child(label("진열하면 %s +%d%%" % [D.DECO_TARGET[d.m], int(d.b * 100)] if d.m != "" else "아무 효과도 없지만 귀여워요", 22, AMBER))
	var r := HBoxContainer.new()
	var keep := button("선반에 놓기 (%d/%d)" % [game.s.deco.size(), D.SHELF], func():
		if game.keep_item(): close())
	keep.disabled = game.s.deco.size() >= D.SHELF
	r.add_child(keep)
	r.add_child(button("%s에 팔기" % D.won(it.v), func(): game.sell_item(); close()))
	body.add_child(r)
	if keep.disabled:
		body.add_child(label("선반이 가득 찼어요. 하나를 팔면 놓을 수 있어요.", 18, DIM))
		_shelf_rows()


## 뽑은 장신구를 크게, 천천히 돌려 보여 준다
func _turntable(i: int) -> Control:
	var c := SubViewportContainer.new()
	c.stretch = true
	c.stretch_shrink = 2
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.custom_minimum_size = Vector2(420, 280)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := SubViewport.new()
	v.own_world_3d = true
	v.transparent_bg = true
	c.add_child(v)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.45, 0.6, 0.62)
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	v.add_child(env)
	for l in [[Vector3(-40, -35, 0), Color(1.0, 0.85, 0.65), 1.7], [Vector3(-15, 150, 0), Color(0.4, 0.9, 0.8), 0.9]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_color = l[1]
		d.light_energy = l[2]
		d.shadow_enabled = l[2] > 1.0
		v.add_child(d)
	var n := Node3D.new()
	v.add_child(n)
	Deco.make(n, i)
	var b := AABB()
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		b = b.merge(m.get_aabb())
	var cam := Camera3D.new()
	cam.fov = 28
	cam.near = 0.01
	cam.rotation_degrees.x = -14
	cam.position = Vector3(0, b.size.y * 0.5, 0) + Basis.from_euler(cam.rotation) * Vector3(0, 0, maxf(b.size.y, b.size.x) * 2.15)
	v.add_child(cam)
	n.rotation.y = -0.5
	n.create_tween().set_loops().tween_property(n, "rotation:y", TAU, 7.0).as_relative()
	return c


func _shelf_rows() -> void:
	for i in game.s.deco.size():
		var it: Dictionary = game.s.deco[i]
		var d: Dictionary = D.DECO[it.i]
		row(d.n, "%s +%d%%" % [D.DECO_TARGET[d.m], int(d.b * 100)] if d.m != "" else "효과 없음", D.won(it.v) + "에 팔기", func(): game.sell_shelf(i); again(), func(): return true)


func _p_shelf() -> void:
	head("장신구 선반", "%d/%d칸을 쓰고 있어요. 왼쪽 벽 선반에 놓여요." % [game.s.deco.size(), D.SHELF])
	_shelf_rows()


func _p_cmd() -> void:
	head("명령어 16개", "누르면 꺼지고 켜져요. 흐린 것은 늘 켜져 있어요.")
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 6)
	for i in 8:
		for k in [i, i + 8]:
			var c: Array = CMD[k]
			var on: bool = main.fx.get(c[0], true)
			var b := button("%s %d. %s%s" % ["빛" if k < 8 else "그림", i + 1, c[1], "" if on else " (꺼짐)"], func(): main.set_fx(c[0], not main.fx.get(c[0], true)); again())
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.custom_minimum_size.x = 258
			b.add_theme_font_size_override("font_size", 17)
			b.tooltip_text = c[3]
			b.disabled = not c[2]
			if c[2] and on:
				b.add_theme_stylebox_override("normal", box(Color("5a3c16"), AMBER, 2, 9))
			g.add_child(b)
	body.add_child(g)
	body.add_child(button("모두 켜기", func():
		for c in CMD:
			main.set_fx(c[0], true)
		again()))


func _p_menu() -> void:
	head("메뉴")
	body.add_child(button("소리: " + ("켬" if main.sound.on else "끔"), func(): main.sound.on = not main.sound.on; again()))
	body.add_child(button("전체 화면 (F11)", func(): main.toggle_fullscreen()))
	body.add_child(button("화면 품질: " + ["가볍게", "보통", "높게"][main.quality], func(): main.set_quality((main.quality + 1) % 3); again()))
	body.add_child(button("처음부터 다시 하기", func(): show_panel("reset")))
	body.add_child(button("저장하고 끝내기", func(): main.quit()))
	body.add_child(label("놀이 시간 %d시간 %d분, 판 복권 %s장, 기계 %s판" % [int(game.s.t / 3600), int(game.s.t / 60) % 60, D.comma(game.s.sold), D.comma(game.s.plays)], 18, DIM))


func _p_reset() -> void:
	head("처음부터 다시 할까요?", "지금까지 모은 것이 모두 사라져요.")
	var r := HBoxContainer.new()
	r.add_child(button("그만두기", close))
	r.add_child(button("다시 시작", func(): main.restart(); close()))
	body.add_child(r)


func _p_door() -> void:
	head("탈출문", "이 문을 열려면 돈이 많이 필요해요.")
	var l := label("", 24)
	body.add_child(l)
	live.append(func(): l.text = "%s / %s" % [D.won(game.s.cash), D.won(D.GOAL)])
	var b := button("%s 내고 탈출하기" % D.won(D.GOAL), func():
		if game.escape(): close())
	body.add_child(b)
	live.append(func(): b.disabled = game.s.cash < D.GOAL)


func _p_win() -> void:
	head("탈출 성공!")
	body.add_child(label("%d시간 %d분 만에 복권방을 나왔어요.\n복권 %s장을 팔고, 기계를 %s판 돌렸어요.\n한 번에 가장 크게 딴 돈은 %s이에요." % [int(game.s.t / 3600), int(game.s.t / 60) % 60, D.comma(game.s.sold), D.comma(game.s.plays), D.won(game.s.best)], 22))
	body.add_child(button("처음부터 다시 하기", func(): main.restart(); close()))
	body.add_child(button("끝내기", func(): main.quit()))
