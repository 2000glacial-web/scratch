extends Control
## 화면 위 글씨와 창

const D := preload("res://scripts/data.gd")
const INK := Color("15204a")
const PAPER := Color("fffdf4")
const YEL := Color("ffc928")
const RED := Color("d3281c")
var main: Node3D
var font: Font = preload("res://fonts/Jua-Regular.ttf")
var cash := Label.new()
var goal := Label.new()
var hud := PanelContainer.new()
var bar := ColorRect.new()
var hot := Label.new() ## 위쪽의 큰 배수
var hot_sub := Label.new()
var toast := Label.new()
var toast_t := 0.0
var title := Label.new()
var note := Label.new()
var acts := HBoxContainer.new()
var low := VBoxContainer.new()
var turns: Array[Button] = []
var right := HBoxContainer.new()
var strip := HBoxContainer.new()
var speeds: Array[Button] = []
var shade := ColorRect.new()
var panel := PanelContainer.new()
var body := VBoxContainer.new()
var open := ""


func box(c: Color, edge: Color, w := 2, pad := 12, r := 10) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.border_color = edge
	b.set_border_width_all(w)
	b.set_content_margin_all(pad)
	b.set_corner_radius_all(r)
	return b


func label(text: String, px := 20, c := PAPER, wrap := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	if wrap > 0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wrap
	return l


func button(text: String, f: Callable, kind := "", px := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", px)
	b.pressed.connect(func():
		main.sound.play("click")
		f.call())
	var c: Array = {red = [RED, PAPER], yellow = [YEL, INK], white = [PAPER, INK]}.get(kind, [Color("1d3c9e"), PAPER])
	for q in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(q, box(c[0].lightened(0.12 if q == "hover" else 0.0).darkened(0.15 if q == "pressed" else 0.0), INK if kind != "" else Color("6f8fe0"), 2, 9))
	b.add_theme_stylebox_override("disabled", box(Color("4a4f63"), Color("2a2f45"), 2, 9))
	for q in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(q, c[1])
	b.add_theme_color_override("font_disabled_color", Color("9a9db0"))
	return b


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 20
	theme = th
	# 왼쪽 위: 내 돈과 목표. 옆을 볼 때는 카드첩을 가리지 않게 왼쪽 아래로
	hud.position = Vector2(14, 12)
	hud.mouse_filter = MOUSE_FILTER_IGNORE
	hud.add_theme_stylebox_override("panel", box(Color(0.05, 0.08, 0.2, 0.86), YEL, 2, 10))
	add_child(hud)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	hud.add_child(v)
	cash = label("", 36, Color("ffe08a"))
	goal = label("", 17)
	v.add_child(cash)
	v.add_child(goal)
	var g := ColorRect.new()
	g.color = Color("0a1130")
	g.custom_minimum_size = Vector2(190, 9)
	g.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(g)
	bar.color = YEL
	bar.position = Vector2(2, 2)
	bar.size = Vector2(0, 5)
	g.add_child(bar)
	# 오른쪽 위: 메뉴
	right.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	right.grow_horizontal = GROW_DIRECTION_BEGIN
	right.offset_right = -14
	right.offset_top = 12
	add_child(right)
	right.add_child(button("시험 모드", func(): show_panel("test"), "", 17))
	right.add_child(button("메뉴", func(): show_panel("menu"), "", 17))
	strip.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	strip.grow_horizontal = GROW_DIRECTION_BEGIN
	strip.offset_right = -14
	strip.offset_top = 62
	strip.visible = false
	add_child(strip)
	for k in [1, 2, 4, 8]:
		var b := button("%d배속" % k, func(): main.set_speed(k), "", 15)
		strip.add_child(b)
		speeds.append(b)
	strip.add_child(button("손 대신 하기", func(): main.auto_on(not main.auto), "", 15))
	strip.add_child(button("끝내기", func(): main.end_test(), "red", 15))
	for d in [-1, 1]:
		var b := button("", func(): main.look_to(main.view + d), "yellow", 20)
		b.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT if d < 0 else PRESET_CENTER_RIGHT)
		b.grow_horizontal = GROW_DIRECTION_END if d < 0 else GROW_DIRECTION_BEGIN
		b.offset_left = 12 if d < 0 else -12
		b.offset_right = 12 if d < 0 else -12
		b.offset_top = 60
		b.offset_bottom = 60
		add_child(b)
		turns.append(b)
	# 아래: 지금 할 수 있는 일
	low.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	low.grow_vertical = GROW_DIRECTION_BEGIN
	low.offset_bottom = -3
	low.mouse_filter = MOUSE_FILTER_IGNORE
	low.add_theme_constant_override("separation", 5)
	add_child(low)
	for l in [title, note]:
		l.add_theme_font_size_override("font_size", 46 if l == title else 19)
		l.add_theme_color_override("font_outline_color", Color("0a1130"))
		l.add_theme_constant_override("outline_size", 16 if l == title else 10)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = MOUSE_FILTER_IGNORE
		low.add_child(l)
	note.size_flags_horizontal = SIZE_SHRINK_CENTER
	note.add_theme_stylebox_override("normal", box(Color(0.04, 0.07, 0.19, 0.8), Color(0, 0, 0, 0), 0, 6, 8))
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	acts.mouse_filter = MOUSE_FILTER_IGNORE
	acts.add_theme_constant_override("separation", 10)
	low.add_child(acts)
	for l in [hot, hot_sub]:
		l.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
		l.grow_horizontal = GROW_DIRECTION_BOTH
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.offset_top = 2 if l == hot else 66
		l.add_theme_font_size_override("font_size", 62 if l == hot else 22)
		l.add_theme_color_override("font_outline_color", Color("0a1130"))
		l.add_theme_constant_override("outline_size", 18 if l == hot else 10)
		l.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(l)
	toast.add_theme_stylebox_override("normal", box(Color(0.05, 0.08, 0.2, 0.95), YEL, 2, 10))
	toast.add_theme_font_size_override("font_size", 22)
	toast.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	toast.grow_horizontal = GROW_DIRECTION_BOTH
	toast.offset_top = 104
	toast.mouse_filter = MOUSE_FILTER_IGNORE
	toast.visible = false
	add_child(toast)
	shade.color = Color(0.02, 0.03, 0.08, 0.66)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.visible = false
	shade.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and open not in ["intro", "loan", "over", "win"]: close())
	add_child(shade)
	var mid := CenterContainer.new()
	mid.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mid.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(mid)
	panel.add_theme_stylebox_override("panel", box(Color("fffdf4"), YEL, 5, 22, 16))
	panel.visible = false
	mid.add_child(panel)
	body.add_theme_constant_override("separation", 10)
	panel.add_child(body)


func heat(big: String, small: String, fever: bool) -> void:
	hot.text = big
	hot_sub.text = small
	for l in [hot, hot_sub]: l.add_theme_color_override("font_color", Color("ff6a9a") if fever else Color("ffd34a") if big != "1.0배" else PAPER)


func say(text: String, sec := 2.4) -> void:
	toast.text = text
	toast.visible = true
	toast.reset_size()
	toast_t = sec


## 아래쪽 단추들. [글씨, 할 일, 모양, 누를 수 있는지]
func set_acts(big: String, small: String, list: Array) -> void:
	title.text = big
	title.visible = big != ""
	note.text = small
	note.visible = small != ""
	for c in acts.get_children():
		acts.remove_child(c)
		c.queue_free()
	for a in list:
		var b := button(a[0], a[1], a[2], 21)
		b.disabled = a.size() > 3 and not a[3]
		acts.add_child(b)


func close() -> void:
	open = ""
	shade.visible = false
	panel.visible = false
	main.closed()


func _clear(t: String) -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	var l := label(t, 30, RED)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(l)


func _row(list: Array) -> void:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	for b in list: h.add_child(b)
	body.add_child(h)


func _text(t: String, w := 540.0) -> void: body.add_child(label(t, 20, INK, w))


func show_panel(id: String, arg := 0) -> void:
	open = id
	shade.visible = true
	panel.visible = true
	var s: Dictionary = main.game.s
	match id:
		"intro":
			_clear("써치팩")
			_text("카드팩을 골라 사서, 안 뜯고 팔지 직접 뜯을지 고르는 게임이에요. 카드 %d종을 모두 모으면 끝이에요." % D.N, 620)
			_text("1. 벽에 걸린 팩을 눌러 사고, 윗부분을 옆으로 그어 뜯으세요.\n2. 카드를 누른 채 옆이나 위로 밀면 한 장씩 넘어가요. 좋은 카드는 맨 뒤쪽에 있어요.\n3. 등급은 노말, 레어, 초레어, 대박이에요. 초레어와 대박이 당첨이에요.", 620)
			_text("꽝을 뜯을수록 그 팩의 배수가 올라요. 당첨이 나오면 배수만큼 상금을 더 받고, 다음 3팩 동안 같은 배수를 쓰는 피버가 시작돼요. 배수는 팩 종류마다 따로 올라요.", 620)
			_text("효과가 적힌 카드는 왼쪽 카드첩 옆 주머니에 5장까지 꽂아 쓸 수 있어요.", 620)
			_row([button("시작하기", close, "red", 24)])
		"loan":
			_clear("밑천이 다 떨어졌어요")
			_text("가게에서 %s을 외상으로 빌려준대요. 갚을 돈은 %s이에요. 기한은 없지만, 다 갚아야 게임을 끝낼 수 있어요. 빚이 있는데 또 돈이 떨어지면 파산이에요." % [D.won(D.LOAN), D.won(D.REPAY)])
			_row([button("외상으로 빌리기", func(): main.take_loan(), "red", 22)])
		"over":
			_clear("파산했어요")
			_text("외상을 갚을 길이 없어요. 팩 %d개를 뜯었고 카드 %d종을 모았어요." % [s.op, main.game.have()])
			_row([button("처음부터 다시", func(): main.restart(), "red", 22)])
		"win":
			_clear("카드 120종 완성!")
			_text("팩 %d개를 뜯어 당첨이 %d번 나왔고, 상자 %d개를 샀어요. 남은 돈은 %s이에요." % [s.op, s.hit, s.box, D.won(s.m)])
			_row([button("계속하기", close, "white", 22), button("새로 하기", func(): main.restart(), "red", 22)])
		"card":
			var n: int = s.inv[arg]
			_clear("%s %d장" % [D.nm(arg), n])
			var pic := TextureRect.new()
			pic.texture = load("res://art/card_%d.png" % arg)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.custom_minimum_size = Vector2(380, 260)
			body.add_child(pic)
			if D.FX_OF.has(arg):
				var on: bool = arg in s.pin
				var fx := label("꽂으면: " + D.FX[D.FX_OF[arg]], 20, INK, 420)
				fx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				body.add_child(fx)
				var why := "안 뜯은 팩이 없을 때만 꽂거나 뺄 수 있어요" if s.packs.size() else "주머니가 꽉 찼어요. 먼저 한 장을 빼세요" if not on and s.pin.size() >= D.SLOTS else ""
				if why:
					var w := label(why, 17, Color("8a5a20"), 420)
					w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					body.add_child(w)
				var b := button("주머니에서 빼기" if on else "주머니에 꽂기", func(): main.pin(arg, not on), "white" if on else "red")
				b.disabled = why != ""
				body.add_child(b)
			if main.game.spare(arg) > 0: body.add_child(button("한 장 팔기 %s%s" % [D.won(main.game.val(arg)), " (빈칸이 돼요)" if n == 1 else ""], func(): main.sell_one(arg), "red" if n > 1 else "white"))
			else: body.add_child(label("꽂은 카드는 먼저 빼야 팔 수 있어요", 17, INK))
			if D.gr(arg) < 3 and n > 2 and main.game.missing(D.gr(arg)).size():
				body.add_child(button("2장을 아직 없는 %s 카드 1장으로 바꾸기" % D.GR[D.gr(arg)], func(): main.swap(arg), "yellow"))
			body.add_child(button("닫기", close))
		"menu":
			_clear("메뉴")
			for k in main.sound.vol:
				var h := HBoxContainer.new()
				var l := label("전체 소리" if k == "all" else main.sound.KIND[k] + " 소리", 18, INK)
				l.custom_minimum_size.x = 190
				h.add_child(l)
				var sl := HSlider.new()
				sl.max_value = 1.0
				sl.step = 0.05
				sl.value = main.sound.vol[k]
				sl.custom_minimum_size = Vector2(260, 24)
				sl.size_flags_vertical = SIZE_SHRINK_CENTER
				sl.value_changed.connect(func(x): main.sound.vol[k] = x)
				h.add_child(sl)
				body.add_child(h)
			_row([button("당첨 효과: %s" % ("차분하게" if main.party.soft else "화려하게"), func():
					main.party.soft = not main.party.soft
					show_panel("menu"), "white", 18),
				button("화면: %s" % ["빠르게", "굵은 점", "또렷하게"][main.quality], func():
					main.set_quality((main.quality + 1) % 3)
					show_panel("menu"), "white", 18)])
			_row([button("전체 화면 켜고 끄기 (F11)", func(): main.full(), "white", 18)])
			_row([button("처음부터 다시", func(): show_panel("reset"), "red", 18), button("게임 끄기", func(): main.quit(), "red", 18), button("닫기", close, "", 18)])
		"reset":
			_clear("처음부터 다시 할까요?")
			_text("모은 카드와 돈이 모두 사라져요.", 380)
			_row([button("아니요", close, "white"), button("다시 시작", func(): main.restart(), "red")])
		"test":
			_clear("시험 모드")
			_text("빨리 살펴보기 위한 모드예요. 끝내면 하던 게임으로 그대로 돌아가요.")
			if not main.testing:
				_row([button("시험 모드 켜기", func(): main.begin_test(), "red")])
			else:
				_row([button("돈 10만원", func(): main.cheat("money"), "yellow"), button("도구 모두", func(): main.cheat("tools"), "yellow"), button("새 상자 하나", func(): main.cheat("box"), "yellow")])
				_row([button("꽝 팩", func(): main.cheat("g0"), "white"), button("초레어 팩", func(): main.cheat("g1"), "white"), button("대박 팩", func(): main.cheat("g2"), "white")])
				_row([button("배수 3배", func(): main.cheat("mult"), "white"), button("꽂는 카드 모두", func(): main.cheat("pins"), "white"), button("한 장 빼고 다 모으기", func(): main.cheat("cards"), "white"), button("돈 다 없애기", func(): main.cheat("poor"), "white")])
			_row([button("닫기", close)])


func _process(dt: float) -> void:
	if toast_t > 0:
		toast_t -= dt / maxf(1.0, Engine.time_scale)
		if toast_t <= 0: toast.visible = false
	var h: int = main.game.have()
	goal.text = "카드 %d / 120종%s" % [h, "  외상 " + D.won(main.game.s.owe) if main.game.s.owe else ""]
	bar.size.x = 186.0 * h / D.N
	for i in 2:
		var v: int = main.view + (-1 if i == 0 else 1)
		turns[i].visible = absi(v) <= 1 and main.mode == "" and open == ""
		turns[i].text = [["", ""], ["◀ 카드첩", "도구 가게 ▶"], ["◀ 가게", "가게 ▶"]][1 if main.view == 0 else 2][i]
	strip.visible = main.testing
	hud.position.y = 12.0 if main.view >= 0 else size.y - hud.size.y - 12.0
	for i in 4: speeds[i].modulate = Color(1.3, 1.2, 0.6) if main.speed == [1, 2, 4, 8][i] else Color.WHITE
