extends Control
## 화면 위 글씨와 창

const D := preload("res://scripts/data.gd")
const Deco := preload("res://scripts/deco.gd")
const Chart := preload("res://scripts/chart.gd")
const Table := preload("res://scripts/table.gd")
const Ticket := preload("res://scripts/ticket.gd")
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
var poor := false
var toast_clock := 0.0
var tip := Label.new()
var goal := VBoxContainer.new() ## 위쪽의 다음 자물쇠까지 남은 돈
var goal_bar := ColorRect.new()
var test_strip: PanelContainer ## 시험 모드의 배속 단추
var speeds: Array[Button] = []
var hand_btn: Button
var goal_text := Label.new()
var belly := ColorRect.new()
var belly_text := Label.new()
var slots: Array[Button] = []
var fx_text := Label.new()
var night := Label.new() ## 기절했을 때의 글씨
var shade := ColorRect.new()
var panel := PanelContainer.new()
var body := VBoxContainer.new()
var open := "" ## 지금 열린 창
var open_arg := ""
var mid := CenterContainer.new()
var live: Array[Callable] = [] ## 창이 열려 있는 동안 계속 고쳐 쓰는 글씨
var bar := VBoxContainer.new()
var turns: Array[Button] = []
var hud: PanelContainer ## 왼쪽 아래의 돈과 배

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
	hud = back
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

	# 배와 음식 칸
	var hb := HBoxContainer.new()
	hb.mouse_filter = MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 8)
	belly_text.add_theme_font_size_override("font_size", 17)
	belly_text.custom_minimum_size.x = 70
	hb.add_child(belly_text)
	var bg := ColorRect.new()
	bg.color = Color("2a1d16")
	bg.custom_minimum_size = Vector2(118, 14)
	bg.size_flags_vertical = SIZE_SHRINK_CENTER
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	hb.add_child(bg)
	belly.mouse_filter = MOUSE_FILTER_IGNORE
	belly.position = Vector2(2, 2)
	bg.add_child(belly)
	hb.visible = D.EXTRA
	top.add_child(hb)
	fx_text.add_theme_font_size_override("font_size", 16)
	fx_text.add_theme_color_override("font_color", AMBER)
	fx_text.mouse_filter = MOUSE_FILTER_IGNORE
	top.add_child(fx_text)
	var sb := HBoxContainer.new()
	sb.mouse_filter = MOUSE_FILTER_IGNORE
	sb.add_theme_constant_override("separation", 6)
	for i in D.BAG:
		var b := button("", func(): if open == "" and game.dark <= 0: game.eat_bag(i))
		b.custom_minimum_size = Vector2(54, 54)
		b.expand_icon = true
		b.texture_filter = TEXTURE_FILTER_NEAREST
		var n := label(str(i + 1), 14, DIM)
		n.position = Vector2(5, 2)
		n.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(n)
		sb.add_child(b)
		slots.append(b)
	sb.visible = D.EXTRA
	top.add_child(sb)

	bar.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT) # 기계와 전광판을 가리지 않는 오른쪽 아래
	bar.grow_horizontal = GROW_DIRECTION_BEGIN
	bar.grow_vertical = GROW_DIRECTION_BEGIN
	bar.offset_right = -12
	bar.offset_bottom = -12
	bar.add_theme_constant_override("separation", 5)
	add_child(bar)
	for b in [["돈 바꾸기", "change"], ["자동화", "ratio"], ["대출", "loan"], ["자물쇠", "door"], ["장신구", "shelf"], ["시험 모드", "test"], ["명령어", "cmd"], ["메뉴", "menu"]]:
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
		q.offset_top = -120
		q.offset_bottom = -120 # 복권 단추를 가리지 않게
		add_child(q)
		turns.append(q)

	goal.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	goal.grow_horizontal = GROW_DIRECTION_BOTH
	goal.offset_top = 6
	goal.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(goal)
	goal.add_theme_constant_override("separation", 3)
	goal_text.add_theme_font_size_override("font_size", 17)
	goal_text.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.03))
	goal_text.add_theme_constant_override("outline_size", 8)
	goal_text.mouse_filter = MOUSE_FILTER_IGNORE
	goal_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	goal.add_child(goal_text)
	var gb := ColorRect.new()
	gb.color = Color("2a1d16")
	gb.custom_minimum_size = Vector2(300, 10)
	gb.mouse_filter = MOUSE_FILTER_IGNORE
	gb.size_flags_horizontal = SIZE_SHRINK_CENTER
	goal.add_child(gb)
	goal_bar.position = Vector2(2, 2)
	goal_bar.mouse_filter = MOUSE_FILTER_IGNORE
	gb.add_child(goal_bar)
	_make_strip()

	for l in [toast, tip]:
		l.add_theme_font_size_override("font_size", 22 if l == toast else 18)
		l.add_theme_stylebox_override("normal", box(Color(0.07, 0.05, 0.04, 0.94), AMBER if l == toast else Color("7a5a38"), 2, 10))
		l.mouse_filter = MOUSE_FILTER_IGNORE
		l.visible = false
		add_child(l)

	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.visible = false
	shade.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and open not in ["item", "intro", "win", "over"]: close())
	add_child(shade)
	mid.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mid.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(mid)
	panel.add_theme_stylebox_override("panel", box(Color(0.085, 0.065, 0.055, 0.97), AMBER, 3, 22))
	panel.visible = false
	mid.add_child(panel)
	night.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	night.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	night.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	night.add_theme_font_override("font", f2)
	night.add_theme_font_size_override("font_size", 28)
	night.mouse_filter = MOUSE_FILTER_IGNORE
	night.visible = false
	add_child(night)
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
	dt /= main.speed_k # 글씨가 떠 있는 시간은 배속을 따라가지 않는다
	cash.text = D.won(main.shown_cash)
	sub.text = "%s까지 걸 수 있어요" % D.MONEY_NAME[game.top_kind()] + ("   바닥에 %s" % D.won(s.floor) if s.floor >= 1 else "") + ("\n관에 든 돈 %s" % D.won(game.pots()) if game.pots() >= 1 else "") + ("\n빚 %s / 한도 %s" % [D.won(s.debt), D.won(game.debt_max())] if s.debt > 0 else "")
	bar.get_node("ratio").visible = s.lv.feed > 0 or s.lv.bot > 0 or s.lv.scratch > 0
	bar.get_node("loan").visible = s.debt > 0 or game.is_broke()
	for q in [hud, bar, goal, tip, test_strip]:
		q.modulate.a = 0.0 if main.scene_on() else 1.0
	# 돈이 모자라도 바닥에 모을 돈이 있으면 알려 준다
	if s.cash < D.SIZE[0] and s.cash + s.floor >= D.SIZE[0] and s.cur.is_empty() and main.idle > 3.0:
		if not poor and open == "":
			poor = true
			say("돈이 모자라면 바닥의 돈을 왼쪽 구석으로 쓸어 모아요", 6)
	elif s.cash >= D.SIZE[0]:
		poor = false
	bar.get_node("shelf").visible = D.EXTRA
	turns[0].visible = not main.scene_on() and main.view > (-1 if D.EXTRA else 0)
	turns[0].text = "◀ 뽑기" if main.view == 0 else "◀ 정면"
	turns[1].visible = not main.scene_on() and main.view < 1
	turns[1].text = "상점 ▶" if main.view == 0 else "정면 ▶"
	if D.EXTRA:
		_draw_belly()
	fx_text.visible = D.EXTRA and fx_text.text != ""
	var c: int = game.lock_cost()
	var ready_: bool = c > 0 and s.cash >= c and s.debt == 0
	goal_text.text = "자물쇠를 모두 풀었어요. 언제든 나갈 수 있어요" if c < 0 else "%d번 자물쇠를 풀 수 있어요! 오른쪽 탈출문으로 ▶" % (s.locks + 1) if ready_ else "빌린 돈을 다 갚으면 %d번 자물쇠를 풀 수 있어요" % (s.locks + 1) if c > 0 and s.cash >= c else "%d번 자물쇠까지 %s 남았어요" % [s.locks + 1, D.won(ceilf(c - s.cash))]
	goal_text.add_theme_color_override("font_color", Color("8fe0a4") if ready_ or c < 0 else Color("e8d9b0"))
	goal_bar.size = Vector2(296.0 * (1.0 if c < 0 else clampf(s.cash / c, 0.0, 1.0)), 6)
	goal_bar.color = Color("6fd08a") if ready_ or c < 0 else AMBER
	toast_clock += dt
	turns[1].modulate = Color(0.6, 1.0, 0.7) if ready_ and main.view == 0 and fmod(toast_clock, 1.4) < 0.7 else Color.WHITE
	test_strip.visible = main.testing and not main.scene_on()
	bar.get_node("test").visible = not main.testing
	if main.testing:
		for i in speeds.size():
			var on: bool = main.SPEEDS[i] == main.speed_k
			speeds[i].modulate = Color.WHITE if on else Color(0.62, 0.62, 0.62)
		hand_btn.text = "손 대신 하기: " + ("켬" if main.hands else "끔")
	# 더 큰 돈을 걸 수 있게 되면 한 번 알려 준다
	var top_: int = game.top_kind()
	if top_ > s.seen:
		s.seen = top_
		if open == "":
			say("이제 %s(%s)까지 기계에 걸 수 있어요" % [D.MONEY_NAME[top_], D.won(D.MONEY[top_])], 6)
	night.visible = game.dark > 0.4 and game.dark < 3.4
	toast_t -= dt
	toast.visible = toast_t > 0 and not main.scene_on()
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
func fainted(why: String, lost: float) -> void:
	night.text = "%s 기절했어요...\n\n%d분이 지났어요" % [why, int(D.FAINT_SKIP / 60)] + ("\n바닥의 돈 %s이 없어졌어요" % D.won(lost) if lost >= 1 else "")


func food_pic(id: String) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = preload("res://art/food.png")
	for i in D.FOOD.size():
		if D.FOOD[i].id == id:
			a.region = Rect2(i * 64, 0, 64, 64)
	return a


func food_note(id: String) -> String:
	var f := D.food(id)
	return "배를 %d 채워요" % f.full + (". %s (%d초)" % [D.FX[f.fx].good, int(D.FX[f.fx].t)] if f.fx != "" else "")


func _draw_belly() -> void:
	var s: Dictionary = game.s
	belly_text.text = "배고픔!" if game.hungry() else "배"
	belly_text.add_theme_color_override("font_color", Color("ff7a5a") if game.hungry() else CREAM)
	belly.size = Vector2(114.0 * s.full / D.FULL, 10)
	belly.color = Color("e0452c") if game.hungry() else Color("7fbf4d") if s.full > 50 else Color("e8b03a")
	for i in slots.size():
		var id: String = s.bag[i] if i < s.bag.size() else ""
		if slots[i].get_meta("id", "-") != id:
			slots[i].set_meta("id", id)
			slots[i].icon = food_pic(id) if id != "" else null
			slots[i].tooltip_text = "%s: 눌러서 먹기 (%d번 키)\n%s" % [D.food(id).n, i + 1, food_note(id)] if id != "" else ""
			slots[i].disabled = id == ""
	var l := []
	for k in s.fx:
		l.append("%s %d초" % [{coffee = "커피" if game.fx("coffee") < 2 else "손 떨림", soju = "소주" if game.fx("soju") < 2 else "취함", ramen = "컵라면" if game.fx("ramen") < 2 else "졸림", energy = "기운 펄펄", tired = "축 처짐"}[k], ceili(s.fx[k].t)])
	fx_text.text = "\n".join(l)
	fx_text.visible = not l.is_empty()


func close() -> void:
	if open == "over" and game.s.dead: # 다시 시작하기 전에는 닫을 수 없다
		return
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
	shade.color.a = 0.0 if id in ["cmd", "machine", "win"] else 0.55 # 명령어 창은 화면을 비교할 수 있게 왼쪽에 붙인다
	shade.mouse_filter = MOUSE_FILTER_IGNORE if id == "machine" else MOUSE_FILTER_STOP
	mid.offset_right = -560.0 if id == "cmd" else 0.0
	mid.offset_left = 0.0
	mid.offset_top = 0.0
	call("_p_" + id)
	panel.reset_size()
	if id == "machine":
		mid.offset_left = 102.0
		live.append(func():
			panel.reset_size()
			mid.offset_top = size.y - panel.size.y - 14.0)


func again() -> void:
	show_panel(open, open_arg)


func head(t: String, note := "") -> void:
	var r := HBoxContainer.new()
	var a := label(t, 30, AMBER)
	a.size_flags_horizontal = SIZE_EXPAND_FILL
	r.add_child(a)
	if open not in ["item", "intro", "win", "over"]:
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


## 자동화: 긁는 기계를 켜고 끄기, 관으로 보낼 비율. 복권을 사는 것과 어디에 걸지는 늘 사람이 정한다
func _p_ratio() -> void:
	head("자동화", "복권은 직접 사고, 돈을 나누는 비율도 직접 정해요.")
	var s: Dictionary = game.s
	if s.lv.scratch:
		_pick("긁는 기계", [[true, "일하기"], [false, "쉬기"]], s.mech_on, func(k): s.mech_on = k, func(_k): return true)
	if not s.lv.feed and not s.lv.bot:
		return
	body.add_child(label("바닥에서 모은 돈이 갈 곳", 22, AMBER))
	for k in s.share:
		if not game.sharing(k):
			continue
		var r := HBoxContainer.new()
		var a := label(D.M[k].n if k != "stock" else "주식 (자동 매매기)", 21, CREAM)
		a.custom_minimum_size.x = 210
		r.add_child(a)
		r.add_child(button(" -5 ", func(): game.change_share(k, -5); again()))
		var v := label("%d%%" % s.share[k], 24, AMBER)
		v.custom_minimum_size.x = 72
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r.add_child(v)
		r.add_child(button(" +5 ", func(): game.change_share(k, 5); again()))
		var p := label("", 17, DIM)
		p.custom_minimum_size.x = 190
		r.add_child(p)
		if k != "stock":
			r.add_child(button("%s 보내기" % D.MONEY_NAME[s.send[k]], func(): game.set_send(k, (s.send[k] + 1) % D.MONEY.size()); again()))
		live.append(func(): p.text = "  든 돈 %s" % D.won(s.pot[k]) + (" (가득)" if s.pot[k] >= game.pot_max(k) else "") + ("\n  지금은 %s씩" % D.won(game.send_value(k)) if k != "stock" and game.send_value(k) < D.MONEY[s.send[k]] else ""))
		body.add_child(r)
	body.add_child(label("나머지 %d%%와 넘친 돈은 내 돈더미로 가요." % game.share_rest(), 20))
	body.add_child(button("든 돈 모두 꺼내기", func(): game.take_pot()))


## 대출: 기한은 없다. 번 돈에서 조금씩 갚고, 다 갚아야 자물쇠를 풀 수 있다
func _p_loan() -> void:
	var s: Dictionary = game.s
	if game.is_broke():
		var l: Array = game.loan()
		if game.loan_kills():
			head("더 빌리면 게임 오버예요", "바닥의 돈도, 팔 복권도, 주식도 남지 않았어요.")
			body.add_child(label("빚이 %s에서 %s으로 늘어요. (한도 %s)" % [D.won(s.debt), D.won(s.debt + l[1]), D.won(game.debt_max())], 24, Color("ff8a70"), 600))
			body.add_child(label("한도를 넘으면 모두 사라지고 처음부터 다시 시작해요.", 19, CREAM, 600))
			body.add_child(button("그래도 빌리기", func(): game.borrow()))
			return
		head("돈이 떨어졌어요", "가진 돈 %s으로는 가장 싼 복권도 살 수 없어요." % D.won(s.cash))
		body.add_child(label("%s을 빌리면 %s을 갚아야 해요." % [D.won(l[0]), D.won(l[1])], 24, AMBER))
		body.add_child(label("빌린 뒤의 빚 %s / 한도 %s" % [D.won(s.debt + l[1]), D.won(game.debt_max())], 21, CREAM))
		if game.loan_kills(true):
			body.add_child(label("조심하세요! 갚지 않고 한 번 더 빌리면 한도를 넘어 게임 오버예요.", 20, Color("ff8a70"), 600))
		if s.debt > 0:
			body.add_child(label("아직 %s을 다 못 갚아서 이번에는 더 많이 갚아야 해요." % D.won(s.debt), 20, Color("ff8a70"), 600))
		body.add_child(label("기한은 없어요. 바닥의 돈을 모을 때마다 %d%%씩 저절로 갚고, 다 갚을 때까지 자물쇠를 풀 수 없어요. 빚이 한도를 넘으면 게임 오버예요." % int(D.LOAN_CUT * 100), 19, CREAM, 600))
		body.add_child(button("%s 빌리기" % D.won(l[0]), func():
			if game.borrow(): close()))
		return
	head("대출", "번 돈의 %d%%씩 저절로 갚아요. 다 갚아야 자물쇠를 풀 수 있어요." % int(D.LOAN_CUT * 100))
	var a := label("", 26, AMBER)
	body.add_child(a)
	live.append(func(): a.text = "남은 빚 %s / 한도 %s" % [D.won(s.debt), D.won(game.debt_max())] if s.debt > 0 else "다 갚았어요!")
	var b := button("지금 갚기", func(): game.repay_now())
	body.add_child(b)
	live.append(func(): b.disabled = s.debt <= 0 or s.cash <= D.SIZE[0])


const ODDS := {
	push = "앞으로 떨어진 동전은 내 돈, 앞쪽 양옆 틈에 빠진 동전은 기계 몫이에요.",
	plinko = "구슬이 못마다 왼쪽과 오른쪽으로 반반씩 튕겨요. 양 끝 칸일수록 드물고 크게 따요.",
	wheel = "숫자 사이의 선을 누르면 여러 숫자에 함께 걸려요. 0이면 1대 1 내기는 절반을 돌려받아요.",
	slot = "가로 3줄과 대각선 2줄, 모두 5줄이 당첨 줄이에요. 한 줄에 같은 그림 셋이면 당첨이고, 여러 줄이 맞으면 모두 더해요.",
}


func _p_machine() -> void:
	var m := open_arg
	# 창은 테이블 위에 낮고 넓게 뜬다: 왼쪽은 상금 강화, 오른쪽은 족보. 기계와 돈더미를 가리지 않는다
	head(D.M[m].n)
	var top := body.get_child(0)
	top.get_child(0).size_flags_horizontal = SIZE_FILL
	var how := label("    왼쪽 돈더미에서 고른 돈 하나가 거는 돈이에요. 끌어다 기계에 놓아요", 18, Color("8fe0a4"))
	how.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(how)
	top.move_child(how, 1)
	var all := body
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 20)
	all.add_child(both)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 5)
	both.add_child(body)
	var bo := label("", 18, AMBER, 200)
	body.add_child(bo)
	live.append(func():
		var n: int = game.s.boost[m]
		bo.text = "상금 +%d%%" % (n * 10) + ("  (끝까지 키웠어요)" if n >= D.BOOST_MAX else "\n일반 복권의 강화 칸에서 +10%"))
	var cap := label("", 18, CREAM, 200)
	body.add_child(cap)
	live.append(func(): cap.text = "지금 걸 수 있는 돈:\n" + ", ".join(range(game.top_kind() + 1).map(func(k): return D.MONEY_NAME[k])))
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	both.add_child(body)
	body.add_child(label(ODDS[m], 18, DIM, 700 if m == "wheel" else 640))
	var g := label("", 20)
	body.add_child(g)
	live.append(func(): g.text = "%s 게이지 %d%%  (가득 차면 다음 판은 큰 당첨%s)" % ["도깨비" if m == "slot" else "꽝", int(100.0 * game.s.gauge[m] / D.GAUGE[m]), ", 그 뒤 %d판은 2배" % D.DEVIL[game.s.lv.s_devil] if m == "slot" and game.s.lv.s_devil else ""])
	if m == "push":
		g.visible = false
		var pg := label("", 20)
		body.add_child(pg)
		live.append(func(): pg.text = "다음 보상까지 동전 %d개" % ceili(D.GAUGE.push - game.s.gauge.push))
		body.add_child(label("동전 탑, 동전 캡슐(3~6개), 보석(10개어치)이 차례로 내려와요. 빨간 단추를 눌러도 동전이 떨어져요.", 18, DIM, 640))
	if m == "plinko":
		var bins: Array = game.way().b.map(func(v): return D.short(v * game.bonus("plinko")))
		body.add_child(label("지금 칸:  " + "   ".join(bins), 20, AMBER))
		if game.s.lv.pins < 4:
			body.add_child(label("구슬 복권을 긁으면 배수가 올라가고, 오른쪽 상점에서 칸을 늘려요.", 18, DIM))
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
		if game.s.lv.s_wild: body.add_child(w)
		else: w.free()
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
	body = all


func _p_stock() -> void:
	head("방구석전자", "점선은 내가 산 값이에요. ▲가 뜨면 한동안 오르고, ▼가 뜨면 내려요. 가진 돈의 절반까지 살 수 있어요.")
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
			l.text = "가진 주식이 없어요. 지금은 %s까지 살 수 있어요" % D.won(game.stock_max())
			l.add_theme_color_override("font_color", CREAM))
	var r := HBoxContainer.new()
	for q in [["조금", 0.25], ["절반", 0.5], ["살 수 있는 만큼", 1.0]]:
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
	var r := HBoxContainer.new()
	if it.has("f"):
		var f := D.food(it.f)
		head(f.n, "효과가 있는 음식!" if f.fx != "" else "평범한 한 끼")
		body.add_child(_turntable(it.f))
		body.add_child(label(food_note(it.f), 22, AMBER))
		if f.fx != "":
			body.add_child(label("끝나기 전에 또 먹으면: " + D.FX[f.fx].bad, 18, DIM))
		var full: bool = game.eaten() >= D.GORGE - 1
		r.add_child(button("지금 먹기" if not full else "먹으면 기절해요", func(): close(); game.eat_item()))
		var k := button("챙기기 (%d/%d)" % [game.s.bag.size(), D.BAG], func():
			if game.keep_food(): close())
		k.disabled = game.s.bag.size() >= D.BAG
		r.add_child(k)
		r.add_child(button("버리기", func(): game.s.item = {}; close()))
		body.add_child(r)
		return
	var d: Dictionary = D.DECO[it.i]
	head(d.n, ["흔한 장신구", "좋은 장신구", "희귀한 장신구!"][d.g])
	body.add_child(_turntable(it.i))
	body.add_child(label(d.d, 22, AMBER))
	var keep := button("선반에 놓기 (%d/%d)" % [game.s.deco.size(), D.SHELF], func():
		if game.keep_item(): close())
	keep.disabled = game.s.deco.size() >= D.SHELF
	r.add_child(keep)
	r.add_child(button("%s에 팔기" % D.won(it.v), func(): game.sell_item(); close()))
	body.add_child(r)
	if keep.disabled:
		body.add_child(label("선반이 가득 찼어요. 하나를 팔면 놓을 수 있어요.", 18, DIM))
		_shelf_rows()


## 뽑은 것을 크게, 천천히 돌려 보여 준다
func _turntable(i: Variant) -> Control:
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
		row(d.n, D.RARE_NAME[d.g], D.won(it.v) + "에 팔기", func(): game.sell_shelf(i); again(), func(): return true)


## 상점의 저울: 급할 때 장신구를 판다
func _p_pawn() -> void:
	head("장신구 삽니다", "급할 때 비상금이 돼요. 희귀할수록 비싸요." if not game.s.deco.is_empty() else "선반이 비어 있어요. 왼쪽 뽑기의 아랫줄에서 뽑아요.")
	_shelf_rows()


func _p_shelf() -> void:
	head("장신구 선반", "%d/%d칸. 왼쪽 벽 선반에 놓여요. 눌러 보면 저마다 반응해요. 팔 때는 상점의 저울로 가요." % [game.s.deco.size(), D.SHELF])
	for i in D.DECO.size():
		var n: int = game.s.deco.filter(func(q): return q.i == i).size()
		if n:
			row(D.DECO[i].n + ("  x%d" % n if n > 1 else ""), D.DECO[i].d, "", Callable(), Callable(), 560)
	body.add_child(label("세트", 22, AMBER))
	for k in D.SETS:
		var q: Dictionary = D.SETS[k]
		var names: Array = q.has.map(func(i): return ("●" if game.s.deco.any(func(d): return d.i == i) else "○") + " " + D.DECO[i].n)
		row(q.n + ("  완성!" if game.has_set(k) else ""), "   ".join(names) + "\n" + q.d, "", Callable(), Callable(), 560)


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
	head("메뉴", "메뉴를 보는 동안은 시간이 멈춰요.")
	body.add_child(button("소리 크기", func(): show_panel("sound")))
	body.add_child(button("휘둘러 긁기: " + ("켬 (누르지 않아도 긁혀요)" if main.swipe else "끔 (누른 채 문질러요)"), func(): main.swipe = not main.swipe; again()))
	body.add_child(button("전체 화면 (F11)", func(): main.toggle_fullscreen()))
	body.add_child(button("당첨 효과: " + ("차분하게" if main.party.soft else "화려하게"), func(): main.party.soft = not main.party.soft; again()))
	body.add_child(button("화면 품질: " + ["가볍게", "보통", "높게"][main.quality], func(): main.set_quality((main.quality + 1) % 3); again()))
	body.add_child(button("돈의 양: " + ["적게 (느린 컴퓨터용)", "보통", "많이"][main.amount], func(): main.set_amount((main.amount + 1) % 3); again()))
	body.add_child(button("처음부터 다시 하기", func(): show_panel("reset")))
	body.add_child(button("저장하고 끝내기", func(): main.quit()))
	body.add_child(label("놀이 시간 %d시간 %d분, 판 복권 %s장, 기계 %s판" % [int(game.s.t / 3600), int(game.s.t / 60) % 60, D.comma(game.s.sold), D.comma(game.s.plays)], 18, DIM))


func _p_sound() -> void:
	head("소리 크기", "종류마다 따로 바꿀 수 있어요. 0이면 꺼져요.")
	for q in [["all", "전체"]] + main.sound.KIND.keys().map(func(k): return [k, main.sound.KIND[k]]):
		var r := HBoxContainer.new()
		var a := label(q[1], 21)
		a.custom_minimum_size.x = 190
		r.add_child(a)
		var h := HSlider.new()
		h.max_value = 100
		h.step = 5
		h.value = main.sound.vol[q[0]] * 100
		h.custom_minimum_size = Vector2(330, 30)
		h.focus_mode = FOCUS_NONE
		h.name = "vol_" + q[0]
		var v := label("%d" % h.value, 21, AMBER)
		v.custom_minimum_size.x = 60
		h.value_changed.connect(func(x):
			main.sound.vol[q[0]] = x / 100.0
			v.text = "%d" % x
			if q[0] == "scratch": main.speed = 1.0 # 들어 볼 수 있게 한 번 긁는 소리
			else: main.sound.play({machine = "stop", money = "cash", win = "hit"}.get(q[0], "buy")))
		r.add_child(h)
		r.add_child(v)
		body.add_child(r)
	body.add_child(button("메뉴로 돌아가기", func(): show_panel("menu")))


## 엔딩 뒤의 글
func _p_win() -> void:
	var s: Dictionary = game.s
	head("탈출했어요!", "자물쇠 다섯 개를 모두 풀고 새벽 골목으로 나왔어요.")
	body.add_child(label("걸린 시간  %d시간 %d분\n판 복권  %s장\n돌린 기계  %s판\n가장 크게 딴 돈  %s\n대출  %d번" % [int(s.t / 3600), int(s.t / 60) % 60, D.comma(s.sold), D.comma(s.plays), D.won(s.best), s.loans], 21, CREAM))
	var r := HBoxContainer.new()
	r.add_child(button("방에 남아 계속하기", func(): main.stay()))
	if main.testing:
		r.add_child(button("시험 끝내고 원래 게임으로", func(): main.ending.stop(); main.test_end()))
	else:
		r.add_child(button("처음부터 다시", func(): show_panel("reset")))
	body.add_child(r)


func _p_over() -> void:
	var s: Dictionary = game.s
	head("게임 오버", "빚 %s이 한도 %s을 넘었어요." % [D.won(s.debt), D.won(game.debt_max())])
	body.add_child(label("버틴 시간  %d시간 %d분\n푼 자물쇠  %d개\n판 복권  %s장\n가장 크게 딴 돈  %s" % [int(s.t / 3600), int(s.t / 60) % 60, s.locks, D.comma(s.sold), D.won(s.best)], 21, CREAM))
	var r := HBoxContainer.new()
	r.add_child(button("처음부터 다시", func(): main.restart()))
	if main.testing:
		r.add_child(button("시험 끝내고 원래 게임으로", func(): main.lost.stop(); main.test_end()))
	body.add_child(r)


func _p_reset() -> void:
	head("처음부터 다시 할까요?", "지금까지 모은 것이 모두 사라져요.")
	var r := HBoxContainer.new()
	r.add_child(button("그만두기", func(): show_panel("win") if main.ending.on else close()))
	r.add_child(button("다시 시작", func(): main.restart()))
	body.add_child(r)


func _p_door() -> void:
	var s: Dictionary = game.s
	if s.out:
		head("탈출문", "문이 열려 있어요. 언제든 나갈 수 있어요.")
		body.add_child(button("문 밖으로 나가기", func(): main._escaped()))
		return
	head("탈출문", "자물쇠 5개를 모두 풀면 나갈 수 있어요. 기한은 없으니 준비되면 풀어요.")
	for i in D.LOCKS.size():
		var gift := "문이 열려요. 탈출!"
		for m in D.OPEN_AT:
			if D.OPEN_AT[m] == i + 1:
				gift = D.M[m].n + " 열림"
		if i < s.locks:
			row("%d번 자물쇠  풀었어요" % (i + 1), gift, "", Callable(), Callable(), 420)
		elif i == s.locks:
			row("%d번 자물쇠  %s" % [i + 1, D.won(D.LOCKS[i])], gift, "돈 내고 풀기", func():
				if game.unlock(): close(), func(): return s.cash >= D.LOCKS[i] and s.debt == 0, 420)
			var l := label("", 18, AMBER)
			body.add_child(l)
			live.append(func(): l.text = "%s 더 모으면 풀 수 있어요" % D.won(ceilf(D.LOCKS[i] - s.cash)) if s.cash < D.LOCKS[i] else "빌린 돈 %s을 먼저 갚아야 해요" % D.won(s.debt) if s.debt > 0 else "지금 풀 수 있어요!")
		else:
			row("%d번 자물쇠  %s" % [i + 1, D.won(D.LOCKS[i])], gift, "", Callable(), Callable(), 420)


## 돈 바꾸기: 작은 돈 열 개와 큰돈 하나를 맞바꾼다
func _p_change() -> void:
	var s: Dictionary = game.s
	head("돈 바꾸기", "작은 돈 열 개는 큰돈 하나와 같아요. " + ("분류 기계가 저절로 바꿔 줘서 손으로 바꿀 일이 거의 없어요." if s.lv.sorter else "상점의 분류 기계를 사면 저절로 바뀌어요."))
	for k in range(D.MONEY.size() - 1, -1, -1):
		var r := HBoxContainer.new()
		r.name = "kind%d" % k
		var a := label("%s  %s" % [D.MONEY_NAME[k], D.won(D.MONEY[k])], 21, CREAM)
		a.custom_minimum_size.x = 210
		r.add_child(a)
		var n := label("", 21, AMBER)
		n.custom_minimum_size.x = 90
		r.add_child(n)
		live.append(func(): n.text = "%s개" % D.comma(s.heap[k]))
		for up in [false, true]:
			var to: int = k + (1 if up else -1)
			var b := button("", func(): game.change(k, up))
			var c := button("모두", func(): game.change(k, up, true))
			for q in [b, c]:
				q.visible = to >= 0 and to < D.MONEY.size()
				live.append(func(): q.disabled = s.heap[k] < (10 if up else 1))
				r.add_child(q)
			if b.visible:
				b.text = "10개를 %s로" % D.MONEY_NAME[to] if up else "1개를 %s으로" % D.MONEY_NAME[to] if to == 0 else "1개를 %s로" % D.MONEY_NAME[to]
			b.custom_minimum_size.x = 190
			if not b.visible: # 줄을 맞춘다
				var gap := Control.new()
				gap.custom_minimum_size.x = 252
				r.add_child(gap)
		body.add_child(r)


# ───────── 시험 모드 ─────────
func _make_strip() -> void:
	test_strip = PanelContainer.new()
	test_strip.add_theme_stylebox_override("panel", box(Color(0.03, 0.09, 0.1, 0.9), Color("4fb8c0"), 2, 7))
	test_strip.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	test_strip.offset_left = 12
	test_strip.offset_top = 8
	add_child(test_strip)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	test_strip.add_child(v)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 5)
	v.add_child(r)
	r.add_child(label("시험", 17, Color("7fe0e8")))
	for k in main.SPEEDS:
		var b := button("x%d" % k, func(): main.set_speed(k))
		b.add_theme_font_size_override("font_size", 17)
		speeds.append(b)
		r.add_child(b)
	hand_btn = button("", func(): main.hands = not main.hands)
	hand_btn.add_theme_font_size_override("font_size", 17)
	v.add_child(hand_btn)
	var m := button("시험 메뉴", func(): show_panel("test") if open != "test" else close())
	m.add_theme_font_size_override("font_size", 17)
	v.add_child(m)


const JUMP: Array[String] = ["처음", "1번 자물쇠 앞", "2번 자물쇠 앞", "3번 자물쇠 앞", "4번 자물쇠 앞", "5번 자물쇠 앞", "엔딩 직전"]


func _p_test() -> void:
	if not main.testing:
		head("시험 모드", "빨리 해 보고 의견을 주기 위한 모드예요. 하던 게임은 따로 저장돼서 바뀌지 않아요.")
		body.add_child(button("지금 하던 데서 이어서 시험하기", func(): main.test_start(); close()))
		body.add_child(button("처음부터 시험하기", func(): main.test_start(); main.test_jump(0)))
		for i in range(1, 7):
			body.add_child(button(JUMP[i] + "부터", func(): main.test_start(); main.test_jump(i)))
		return
	head("시험 메뉴", "배속은 숫자 1, 2, 3, 4 키로도 바꿔요. 배속을 바꿔도 확률과 동전의 움직임은 똑같아요.")
	body.add_child(label("손 대신 하기: 사람 손과 비슷한 빠르기로 대신 긁고, 팔고, 돈을 넣어요", 20, AMBER, 620))
	_pick("살 복권", [["auto", "알아서"]] + D.TICKET.keys().map(func(k): return [k, D.TICKET[k].n.trim_suffix(" 복권")]), main.tester.kind, func(k): main.tester.kind = k, func(k): return k != "stock" or game.opened("stock"))
	_pick("돈 넣을 기계", [["", "안 넣기"], ["all", "돌아가며"], ["slot", "슬롯"], ["push", "동전 밀기"], ["wheel", "룰렛"], ["plinko", "구슬"]], main.tester.into, func(k): main.tester.into = k, func(k): return k in ["", "all"] or game.opened(k))
	_pick("주식", [[false, "안 하기"], [true, "사고팔기"]], main.tester.trade, func(k): main.tester.trade = k, func(k): return not k or game.opened("stock"))
	_pick("남겨 둘 돈", [[100.0, "100원"], [500.0, "500원"], [2000.0, "2,000원"]], main.tester.keep, func(k): main.tester.keep = k, func(_k): return true)
	var b := button("손 대신 하기: " + ("켬" if main.hands else "끔"), func(): main.hands = not main.hands; again())
	body.add_child(b)
	body.add_child(label("상점에서 사기와 자물쇠 풀기는 직접 해요.", 17, DIM))
	body.add_child(label("건너뛰기 (시험하던 내용은 지워져요)", 20, AMBER))
	var r := HFlowContainer.new()
	r.custom_minimum_size.x = 700
	for i in 7:
		r.add_child(button(JUMP[i], func(): main.test_jump(i)))
	var gift: int = maxi(1000, game.lock_cost() / 10)
	r.add_child(button("돈 %s 받기" % D.won(gift), func(): game.s.cash += gift))
	body.add_child(r)
	body.add_child(label("놀이 시간 %d분 (배속으로 지난 시간 포함)" % int(game.s.t / 60), 17, DIM))
	body.add_child(button("시험 끝내고 원래 게임으로", func(): main.test_end()))


func _pick(name_: String, list: Array, now: Variant, f: Callable, ok: Callable) -> void:
	var r := HBoxContainer.new()
	var l := label(name_, 20)
	l.custom_minimum_size.x = 140
	r.add_child(l)
	for q in list:
		var b := button(q[1], func(): f.call(q[0]); again())
		b.disabled = not ok.call(q[0])
		if q[0] == now:
			b.add_theme_stylebox_override("normal", box(Color("7a4a12"), AMBER, 3, 9))
		r.add_child(b)
	body.add_child(r)


## 복권 고르기: 가격마다 복권 모습을 보고 고르고, 장수를 정하고, 산다
func _p_tickets() -> void:
	head("복권 고르기", "가격과 장수는 다시 바꿀 때까지 그대로예요.")
	var s: Dictionary = game.s
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	body.add_child(r)
	for i in D.SIZE.size():
		var have: bool = i <= s.lv.size
		var b := button("", func(): game.set_size(i); again())
		b.name = "price%d" % i
		b.disabled = not have
		b.custom_minimum_size = Vector2(158, 152)
		if i == mini(s.sz, s.lv.size):
			for st in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, box(Color("7a4a12"), AMBER, 3, 9))
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
		v.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(v)
		var pic := TextureRect.new()
		pic.texture = load("res://art/ticket_cash.png")
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.custom_minimum_size = Vector2(142, 89)
		pic.mouse_filter = MOUSE_FILTER_IGNORE
		var foil := TextureRect.new()
		foil.texture = load("res://art/foil.png")
		foil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		foil.position = Vector2(4, 35.5)
		foil.size = Vector2(134, 50)
		foil.mouse_filter = MOUSE_FILTER_IGNORE
		pic.add_child(foil)
		var band := ColorRect.new()
		band.color = Ticket.TINT[i]
		band.position = Vector2(2, 2)
		band.size = Vector2(98, 22)
		band.mouse_filter = MOUSE_FILTER_IGNORE
		pic.add_child(band)
		var pl := label(Ticket.short(D.SIZE[i]), 18)
		pl.position = Vector2(7, 1)
		pic.add_child(pl)
		pic.modulate = Color.WHITE if have else Color(0.35, 0.35, 0.35)
		v.add_child(pic)
		var l := label("최고 " + Ticket.short(D.SIZE[i] * D.TICKET.cash.prize[-1][0]) if have else "상점에서 들여와요", 17 if have else 15, CREAM if have else DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		r.add_child(b)
	var q := HBoxContainer.new()
	q.add_theme_constant_override("separation", 8)
	body.add_child(q)
	q.add_child(label("몇 장 살까요", 21))
	var add := func(n: int): return button(("+%d" if n > 0 else "%d") % n, func(): s.many = maxi(1, game.many() + n); again())
	for n in [-10, -1]:
		q.add_child(add.call(n))
	var now := label("", 26, AMBER)
	now.custom_minimum_size.x = 130
	now.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.add_child(now)
	for n in [1, 10, 100]:
		q.add_child(add.call(n))
	q.add_child(button("1장만", func(): s.many = 1; again()))
	var all := button("살 수 있는 만큼 모두", func(): s.many = 0; again())
	if s.many == 0:
		all.add_theme_stylebox_override("normal", box(Color("7a4a12"), AMBER, 3, 9))
	q.add_child(all)
	var sum := label("", 22)
	body.add_child(sum)
	var go := HBoxContainer.new()
	go.add_theme_constant_override("separation", 12)
	body.add_child(go)
	for k in D.TICKET:
		if k == "stock" and not game.opened("stock"):
			continue
		var b := button("%s 사기" % D.TICKET[k].n, func(): if game.buy(k): close())
		b.add_theme_font_size_override("font_size", 24)
		go.add_child(b)
		live.append(func(): b.disabled = s.cash < game.size() * game.many())
	live.append(func():
		var n: int = game.many()
		var all_: float = game.size() * n
		now.text = D.comma(n) + "장"
		sum.text = "모두 %s   (가진 돈 %s)" % [D.won(all_), D.won(s.cash)] + ("  돈이 모자라요" if all_ > s.cash else "")
		sum.add_theme_color_override("font_color", CREAM if all_ <= s.cash else Color("ff8a70")))
	var pr := D.TICKET.cash.prize.map(func(z): return "%s %s%%" % ["본전" if z[0] == 1 else "%d배" % z[0], D.short(z[1] * 100.0)])
	body.add_child(label("돈: %s\n강화: 돈과 따로 %d%%, 나온 기계의 상금 +%d%% (기계마다 %d번까지)" % ["  ".join(pr), roundi(D.UP_CHANCE * 100), roundi(D.BOOST * 100), D.BOOST_MAX], 17, DIM, 760))


func _p_intro() -> void:
	head("이 방에서 나가려면")
	body.add_child(label("탈출문에 자물쇠가 5개 걸려 있어요.\n돈을 벌어서 하나씩 풀면 나갈 수 있어요. 기한은 없어요.", 22, CREAM, 600))
	body.add_child(label("복권은 조금씩 꾸준히 벌고, 슬롯머신은 크게 따거나 잃어요.\n번 돈은 바닥에 쏟아져요. 빗자루로 왼쪽 구석까지 쓸어 모아야 내 돈이 돼요.\n1번 자물쇠는 %s이고, 풀 때마다 새 기계가 열려요.\n돈더미에서 고른 돈이 거는 돈이에요. 동전은 10원, 지폐는 100원이에요." % D.won(D.LOCKS[0]), 20, AMBER, 600))
	body.add_child(button("시작하기", func():
		close()
		if game.s.made == 0: say("오른쪽 초록 기계에서 '일반' 단추를 눌러 복권을 사요", 14)))


