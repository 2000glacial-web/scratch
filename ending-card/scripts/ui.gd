extends Control
## 화면 위 글씨, 아래쪽 상점, 메뉴, 뉴스, 마지막 기록

const S := preload("res://scripts/settings.gd")
const Models := preload("res://scripts/models.gd")
const INK := Color("12233f")
const PAPER := Color("fffaf0")
const YEL := Color("ffc928")
const RED := Color("d3281c")
const WHAT := ["한 번에 %d팩씩 집기", "겉모습이 다른 팩에 테두리", "좋은 팩을 훑으면 삑", "1초에 %d팩 까기", "1초에 100팩 처리", "1초에 500팩 처리"]
var main: Node3D
var font: Font = preload("res://fonts/Jua-Regular.ttf")
var left_n: Label
var cash: Label
var hint: Label
var hint_box := PanelContainer.new()
var slots: Array[Dictionary] = []
var shop := HBoxContainer.new()
var top := HBoxContainer.new()
var money := PanelContainer.new()
var menu_b: Button
var shade := ColorRect.new()
var panel := PanelContainer.new()
var body := VBoxContainer.new()
var news := PanelContainer.new()
var white := ColorRect.new()
var open := ""
var _last := -1


func box(c: Color, edge: Color, w := 2, pad := 12, r := 10) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.border_color = edge
	b.set_border_width_all(w)
	b.set_content_margin_all(pad)
	b.set_corner_radius_all(r)
	return b


func label(text: String, px := 20, c := PAPER, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	if outline:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.12))
	l.mouse_filter = MOUSE_FILTER_IGNORE
	return l


func button(text: String, f: Callable, kind := "", px := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", px)
	b.pressed.connect(func():
		main.sound.play("click")
		f.call())
	var c: Array = {red = [RED, PAPER], yellow = [YEL, INK]}.get(kind, [Color("1c4f7c"), PAPER])
	for q in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(q, box(c[0].lightened(0.12 if q == "hover" else 0.0).darkened(0.15 if q == "pressed" else 0.0), INK if kind != "" else Color("7fb4dc"), 2, 9))
	for q in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(q, c[1])
	return b


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 20
	theme = th
	white.color = Color(1, 0.96, 0.85, 0)
	white.mouse_filter = MOUSE_FILTER_IGNORE
	white.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(white)
	# 가운데 위: 남은 팩
	top.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	top.grow_horizontal = GROW_DIRECTION_BOTH
	top.offset_top = 2
	top.add_theme_constant_override("separation", 16)
	top.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(top)
	var a := label("남은 팩", 34, Color("bfe2ff"), 12)
	a.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(a)
	left_n = label("", 70, PAPER, 18)
	left_n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(left_n)
	# 왼쪽 위: 돈
	money.position = Vector2(14, 12)
	money.mouse_filter = MOUSE_FILTER_IGNORE
	money.add_theme_stylebox_override("panel", box(Color(0.04, 0.09, 0.18, 0.88), YEL, 2, 9))
	add_child(money)
	cash = label("", 34, Color("ffe08a"))
	money.add_child(cash)
	menu_b = button("메뉴", func(): show_menu(), "", 18)
	menu_b.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	menu_b.grow_horizontal = GROW_DIRECTION_BEGIN
	menu_b.offset_right = -14
	menu_b.offset_top = 12
	add_child(menu_b)
	# 아래: 상점 여섯 칸
	shop.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	shop.grow_horizontal = GROW_DIRECTION_BOTH
	shop.grow_vertical = GROW_DIRECTION_BEGIN
	shop.offset_bottom = -8
	shop.add_theme_constant_override("separation", 7)
	add_child(shop)
	for i in 6: _slot(i)
	# 안내 한 줄
	hint_box.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	hint_box.grow_horizontal = GROW_DIRECTION_BOTH
	hint_box.offset_top = 88
	hint_box.mouse_filter = MOUSE_FILTER_IGNORE
	hint_box.add_theme_stylebox_override("panel", box(Color(0.04, 0.09, 0.18, 0.85), Color(0, 0, 0, 0), 0, 7))
	hint = label("", 19)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_box.add_child(hint)
	add_child(hint_box)
	# 뉴스
	news.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	news.grow_vertical = GROW_DIRECTION_BEGIN
	news.offset_bottom = -60
	news.add_theme_stylebox_override("panel", box(Color("b3160e"), Color.WHITE, 0, 0, 0))
	news.visible = false
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	news.add_child(h)
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", box(PAPER, PAPER, 0, 20, 0))
	tag.add_child(label("뉴스 속보", 44, Color("b3160e")))
	h.add_child(tag)
	var txt := MarginContainer.new()
	txt.add_theme_constant_override("margin_left", 30)
	txt.add_child(label("누군가 전설의 카드를 발견했다", 50))
	h.add_child(txt)
	add_child(news)
	# 창
	shade.color = Color(0.01, 0.02, 0.05, 0.7)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.visible = false
	add_child(shade)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER)
	panel.grow_horizontal = GROW_DIRECTION_BOTH
	panel.grow_vertical = GROW_DIRECTION_BOTH
	panel.add_theme_stylebox_override("panel", box(Color(0.05, 0.12, 0.22, 0.97), YEL, 3, 26, 16))
	panel.visible = false
	body.add_theme_constant_override("separation", 12)
	panel.add_child(body)
	add_child(panel)


func _slot(i: int) -> void:
	var b := Button.new()
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size = Vector2(200, 88)
	b.pressed.connect(func(): main.press_tool(i))
	var v := Models.icon(self, i)
	var pic := TextureRect.new()
	pic.texture = v.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.position = Vector2(5, 9)
	pic.size = Vector2(66, 66)
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(pic)
	var n := label(S.TOOLS[i] + (" (잠김)" if i >= S.MADE else ""), 20)
	n.position = Vector2(76, 7)
	b.add_child(n)
	var w := label(WHAT[i] % ([S.whole("큰 손이 집는 팩")] if i == 0 else [S.whole("자동 개봉기 1초에 까는 팩")]) if i in [0, 3] else WHAT[i], 12, Color("bcd6ea"))
	w.position = Vector2(76, 34)
	b.add_child(w)
	var p := label("", 18, YEL)
	p.position = Vector2(76, 54)
	b.add_child(p)
	shop.add_child(b)
	slots.append({b = b, pic = pic, p = p, n = n, w = w, state = ""})


func refresh(shown: int) -> void:
	var g = main.game
	left_n.text = S.comma(g.left())
	if _last != g.left():
		if _last > g.left():
			left_n.pivot_offset = left_n.size / 2
			left_n.scale = Vector2.ONE * 1.07
		_last = g.left()
	cash.text = S.won(shown)
	for i in 6:
		var s := slots[i]
		var st := "on" if g.tools > i and not g.off[i] else "off" if g.tools > i else "lock" if i >= S.MADE else "buy" if i == g.tools and shown >= S.price(i) else "next" if i == g.tools else "wait"
		if st == s.state: continue
		s.state = st
		s.p.text = {on = "켜짐", off = "꺼짐"}.get(st, S.won(S.price(i)))
		var c: Array = {on = [Color("14634c"), Color("59e0a8")], off = [Color("3a4250"), Color("7d8794")], buy = [Color("a8480c"), YEL], next = [Color("173a5c"), Color("7fb4dc")]}.get(st, [Color("101c2c"), Color("2c4258")])
		for q in ["normal", "hover", "pressed"]: s.b.add_theme_stylebox_override(q, box(c[0].lightened(0.1 if q == "hover" and st in ["on", "off", "buy"] else 0.0), c[1], 3 if st == "buy" else 2, 4))
		for l in [s.n, s.w, s.p]: l.modulate.a = 0.5 if st in ["wait", "lock"] else 1.0
		s.pic.modulate = Color(0.35, 0.4, 0.5) if st == "lock" else Color(0.6, 0.65, 0.75) if st == "wait" else Color.WHITE


func say(text: String) -> void:
	hint_box.visible = text != "" and open == ""
	if hint.text != text:
		hint.text = text
		hint_box.reset_size()
		hint_box.set_anchors_and_offsets_preset.call_deferred(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE)
		hint_box.set_deferred("offset_top", 88)


func close() -> void:
	open = ""
	panel.visible = false
	shade.visible = false


func _fresh(id: String, title: String, px := 34) -> void:
	open = id
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	var l := label(title, px, YEL)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(l)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER)
	panel.grow_horizontal = GROW_DIRECTION_BOTH
	panel.visible = true
	shade.visible = true
	hint_box.visible = false
	panel.reset_size.call_deferred()


func show_menu() -> void:
	_fresh("menu", "메뉴")
	body.add_child(button("이어 하기", close, "yellow", 22))
	body.add_child(button("소리 켜기" if main.sound.mute else "소리 끄기", func():
		main.set_mute(not main.sound.mute)
		show_menu(), "", 22))
	body.add_child(button("처음부터 다시 하기", func(): ask("처음부터 다시 할까요?", "지금까지 한 것이 지워져요.", main.restart), "", 22))
	var n := S.comma(S.whole("전체 팩 수") if main.trial else S.whole("시험용 팩 수"))
	body.add_child(button("%s%s개로 바꾸기" % ["본 게임 " if main.trial else "시험용 ", n], func():
		close()
		main.switch_mode(), "", 22))
	body.add_child(button("저장하고 끝내기", main.quit, "", 22))


func ask(title: String, sub: String, f: Callable) -> void:
	_fresh("ask", title, 28)
	var l := label(sub, 20)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(l)
	body.add_child(button("네, 다시 할래요", func():
		close()
		f.call(), "red", 22))
	body.add_child(button("아니요", show_menu, "", 22))


static func clock(sec: float) -> String:
	var s := int(sec)
	var r := ""
	if s >= 3600: r += "%d시간 " % (s / 3600)
	if s >= 60: r += "%d분 " % (s / 60 % 60)
	return r + "%d초" % (s % 60)


func show_end(found: bool) -> void:
	_fresh("end", "엔딩 카드를 찾았다!" if found else "게임 오버", 50)
	var g = main.game
	for r in [["깐 팩", S.comma(g.opened) + "개"], ["판 팩", S.comma(g.sold) + "개"], ["걸린 시간", clock(g.time)]]:
		var h := HBoxContainer.new()
		h.custom_minimum_size.x = 380
		var a := label(r[0], 28, Color("bfe2ff"))
		a.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(a)
		h.add_child(label(r[1], 32))
		body.add_child(h)
	body.add_child(button("처음부터 다시 하기", main.restart, "yellow", 24))
	if found: # 카드를 가리지 않게 오른쪽으로
		shade.visible = false
		panel.set_anchors_preset(PRESET_CENTER)
		panel.offset_left = 20
		panel.offset_right = 20
		panel.grow_horizontal = GROW_DIRECTION_END


func _process(dt: float) -> void:
	left_n.scale = left_n.scale.lerp(Vector2.ONE, 1.0 - exp(-dt * 12.0))
