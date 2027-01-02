extends SceneTree
## 규칙 검사: godot --headless --path ending-card -s res://tests/rules.gd
const S := preload("res://scripts/settings.gd")
const Game := preload("res://scripts/game.gd")
var bad := 0


func ok(yes: bool, what: String) -> void:
	if not yes: bad += 1
	print("통과 " if yes else "실패 ", what)


func _init() -> void:
	# 1) 100만 팩을 모두 처리하며 장수, 합계, 확률을 센다
	var g := Game.new()
	g.rng.seed = 11
	g.start(S.whole("전체 팩 수"))
	var five := true
	var sum_ok := true
	var ends := 0
	var end_beep := true
	var looks := [0, 0, 0, 0, 0]
	var fifth := [[0, 0, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0]]
	var beeps := [[0, 0], [0, 0]]
	var good := 0
	var paid := 0
	while g.left() > 0:
		while g.hidden > 0 and g.out.size() < 100: g.draw()
		var p: Dictionary = g.out[0]
		if p.cards.size() != 5: five = false
		for i in 4:
			var q := Game.grade(p.cards[i])
			if q > 1: five = false
			good += q
		var f := Game.grade(p.cards[4])
		looks[p.look] += 1
		fifth[p.look][f] += 1
		if p.end:
			ends += 1
			end_beep = end_beep and p.beep and f == 4
		else:
			beeps[int(f >= 2)][int(p.beep)] += 1
			paid += Game.value(p.cards)
		if (g.opened + g.sold) % 2: g.sell(p)
		else: g.open(p)
		g.over = ""
		if g.opened + g.sold + g.left() != g.total: sum_ok = false
	ok(five, "모든 팩이 정확히 5장, 1~4번째는 일반과 고급만")
	ok(sum_ok and g.opened + g.sold == g.total, "깐 팩 %d + 판 팩 %d + 남은 팩 %d = %d 이 매번 맞음" % [g.opened, g.sold, g.left(), g.total])
	ok(ends == 1 and end_beep, "100만 개 중 엔딩 팩 %d개, 탐지기에 울림" % ends)
	var n := float(g.total)
	for l in 5:
		var w: Array = S.all(S.LOOKS[l])
		var c: float = looks[l]
		ok(absf(c / n * 100 - w[0]) < 0.15 and absf(fifth[l][2] / c * 100 - w[1]) < 1.2 and absf(fifth[l][3] / c * 100 - w[2]) < 1.0,
			"%s %.2f%% 반짝 %.1f%% 대박 %.2f%% (표 %s)" % [S.LOOKS[l], c / n * 100, fifth[l][2] / c * 100, fifth[l][3] / c * 100, w])
	ok(absf(good / n / 4 * 100 - 20) < 0.2, "1~4번째 고급 %.2f%%" % (good / n / 4 * 100))
	ok(absf(beeps[1][1] / float(beeps[1][0] + beeps[1][1]) - 0.9) < 0.005, "반짝 이상에서 울림 %.1f%%" % (beeps[1][1] * 100.0 / (beeps[1][0] + beeps[1][1])))
	ok(absf(beeps[0][1] / float(beeps[0][0] + beeps[0][1]) - 0.05) < 0.005, "꽝에서 헛울림 %.1f%%" % (beeps[0][1] * 100.0 / (beeps[0][0] + beeps[0][1])))
	print("까서 나온 돈 평균 %.1f원" % (paid / (n - 1)))
	# 2) 시험용 1,000개를 500판: 엔딩 팩이 꼭 1개, 자리는 고르게
	var one := true
	var where := [0, 0, 0, 0]
	for r in 500:
		g.start(S.whole("시험용 팩 수"))
		var e := 0
		for i in g.total:
			var p := g.draw()
			if p.end:
				e += 1
				where[i * 4 / g.total] += 1
		one = one and e == 1 and g.hidden == 0
	ok(one, "시험용 %d개 500판 모두 엔딩 팩 1개 (앞에서부터 네 토막 %s)" % [g.total, where])
	# 3) 끝나는 조건, 사기, 저장
	g.start(50)
	while g.hidden > 0: g.draw()
	var endp: Dictionary = g.out.filter(func(p): return p.end)[0]
	var saved: Variant = JSON.parse_string(JSON.stringify(g.dump()))
	g.sell(endp)
	ok(g.over == "lost" and g.sell(g.out[0]) == 0 and g.left() == 49, "엔딩 팩을 팔면 게임 오버, 그 뒤에는 처리되지 않음")
	ok(g.restore(saved) and g.over == "" and g.left() == 50, "저장을 읽어 이어 하기")
	g.open(g.out.filter(func(p): return p.end)[0])
	ok(g.over == "found" and g.opened == 1, "까면 찾음")
	saved.hidden = 3
	ok(not g.restore(saved), "숫자가 안 맞는 저장은 버림")
	g.start(1000)
	g.money = 400000
	ok(not g.buy(1, 400000) and g.buy(0, 400000) and g.buy(1, g.money) and g.buy(2, g.money) and not g.buy(3, g.money), "순서대로, 돈이 있을 때만 삼")
	g.money = 99999999
	ok(g.buy(3, g.money) and not g.buy(4, g.money), "5번 도구부터는 잠김")
	# 4) 설정 파일을 밖에서 바꾸기
	var f := FileAccess.open("user://t.txt", FileAccess.WRITE)
	f.store_string("\uFEFF큰 손 가격 = 7,000원\r\n반짝 값 = 엉터리\r\n평범 = 1 / 2\r\n시험용 팩 수 = 0\r\n")
	f.close()
	S.setup("user://t.txt")
	ok(S.price(0) == 7000 and S.worth(2) == 500 and S.all("평범").size() == 3 and S.whole("시험용 팩 수") == 1000, "설정.txt를 바꾸면 적용되고 잘못 적은 줄은 무시")
	print("실패 %d개" % bad)
	quit(bad)
