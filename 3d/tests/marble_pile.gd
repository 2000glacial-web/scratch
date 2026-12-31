extends SceneTree
## 코인푸셔를 한참 돌려 자리 잡은 더미를 골라 marble/pile.gd 로 굽는다. 처음부터 평소처럼 떨어지게 하려는 것
## godot --headless --fixed-fps 60 --path 3d -s res://tests/marble_pile.gd -- <make|try> <씨앗> <파일>

const R := preload("res://marble/rules.gd")
var g
var p


func _init() -> void:
	run.call_deferred()


func _new(st := {}) -> void:
	if p:
		p.queue_free()
	g = R.new()
	p = load("res://chain/deck.gd").new()
	p.game = g
	p.sound = false
	p.rng_token = 0.0
	p.coin_won.connect(g.coins_fell)
	g.pour.connect(p.pour)
	root.add_child(p)
	if not st.is_empty():
		p.load_state(st)
	g.cash = 1 << 40


func _play(n: int) -> float:
	var to: int = g.log.drops + n
	var was: int = g.log.push
	while g.log.drops < to or not g.ready_():
		await physics_frame
		if g.log.drops < to and randf() < 0.05:
			g.drop()
		g.step(1 / 60.0)
	return 100.0 * (g.log.push - was) / (n * R.BET)


func run() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[1]))
	if a[0] == "make":
		_new()
		await _play(250)
		for k in 6:
			await _play(12)
			while p.save_state().is_empty():
				await _play(1)
			var st: Dictionary = p.save_state()
			var f := FileAccess.open("%s%s_%d.b64" % [a[2], a[1], k], FileAccess.WRITE)
			f.store_string(Marshalls.variant_to_base64(st))
			f.close()
	else:
		var st = Marshalls.base64_to_variant(FileAccess.get_file_as_string(a[2]) if a[2] != "now" else load("res://marble/pile.gd").S)
		var out := []
		for k in 6:
			_new(st)
			out.append(roundi(await _play(30)))
		var sum := 0
		for v in out:
			sum += v
		print("%s: 처음 30개 평균 %d%% %s 탑 %d 물체 %d" % [a[2], sum / 6, out, st.towers.size(), st.discs.size()])
	quit()
