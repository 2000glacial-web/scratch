extends SceneTree
## 실제 물리로 배치마다 평균과 들쭉날쭉함을 잰다
## godot --headless --fixed-fps 60 -s tests/odds.gd -- <배치> <씨앗> <동전 수> [1초에 넣는 수]

const D := preload("res://scripts/data.gd")
const Rig := preload("res://scripts/rig.gd")
const L := preload("res://tests/layouts.gd")


func _init() -> void:
	run.call_deferred()


func run() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[1]) * 7919 + 13)
	var n := int(a[2])
	var gap := 60.0 / (float(a[3]) if a.size() > 3 else D.RATE)
	var r := Rig.new()
	root.add_child(r)
	L.build(r, a[0])
	var free := 0
	r.money = 1 << 40
	var ev := {}
	r.event.connect(func(w, _p, k): ev[w] = ev.get(w, 0) + 1; if w == "boost": ev["boosted"] = ev.get("boosted", 0) + k)
	var by := {}
	r.event.connect(func(w, p, _k):
		if w in ["fork", "blank"]:
			var q: Array = by.get_or_add(r.parts.find(p), [0, 0])
			q[0 if w == "fork" else 1] += 1)
	# 50개씩 묶어 손해 본 묶음의 비율을 센다. 1분쯤 데운 뒤부터 잰다
	var next := 0.0
	var tick := 0
	var most := 0
	var warm := 240
	var bins: Array = []
	var last := 0
	var t0 := Time.get_ticks_msec()
	while r.inserted < n + warm:
		await physics_frame
		tick += 1
		if tick >= next:
			next += gap
			if r.insert() and r.inserted > warm and (r.inserted - warm) % 50 == 0:
				bins.append(r.total_out - last)
				last = r.total_out
			elif r.inserted == warm:
				last = r.total_out
				free = r.total_out
		most = maxi(most, r.coins.size())
	var mean := (r.total_out - free) / float(n * 10)
	var lose := bins.filter(func(x): return x < 500).size() / float(bins.size())
	var big := bins.filter(func(x): return x >= 2500).size() / float(bins.size())
	bins.sort()
	print("%-10s 평균 %.2f 손해묶음 %d%% 5배넘는묶음 %d%% 중간 %.2f 최고 %.1f 동전최대 %d %s  %.0f배속" % [a[0], mean, lose * 100, big * 100, bins[bins.size() / 2] / 500.0, bins[-1] / 500.0, most, ev, tick / 60.0 / ((Time.get_ticks_msec() - t0) / 1000.0)])
	for k in by:
		print("   평균 갈림길 %d: %d개 중 %.1f%%" % [k, by[k][0] + by[k][1], 100.0 * by[k][0] / (by[k][0] + by[k][1])])
	quit()
