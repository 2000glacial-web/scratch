extends "res://scripts/pusher.gd"
## 시험판의 동전 밀기: 물리는 본 게임 것 그대로. 동전이 구슬 칸 바로 밑에서 떨어지고, 토큰이 섞인다.

signal token_won(x: float)
signal token_lost

var rng_token := 1.0 / 20.0


func _look() -> void:
	super._look()
	spout.visible = false
	steady = true # 이 시험판은 옛 박자로 잰 것
	coins.instance_count = 0 # 공짜 판에서 온 동전은 푸르게 물들인다
	coins.use_colors = true
	coins.instance_count = 640
	coins.visible_instance_count = 0
	(coins.mesh.surface_get_material(0) as StandardMaterial3D).vertex_color_use_as_albedo = true


func pour(x: float, free: bool) -> void:
	drop(x)
	_discs[_next - 1]["free"] = free
	if not free and randf() < rng_token: # 공짜 판의 동전에는 토큰이 섞이지 않는다
		token(x)


func token(x: float) -> void:
	drop(x)
	var d: Dictionary = _discs[_next - 1]
	d["kind"] = "token"
	var b: RigidBody3D = d["node"]
	b.position.y += 0.09
	var g := K.glow(Color(0.1, 0.9, 0.75), 1.3)
	K.cyl(b, R, TH, g, Vector3.ZERO, Vector3.ZERO, -1, 16)
	K.box(b, Vector3(0.09, TH + 0.006, 0.09), K.flat(Color(0.95, 1.0, 0.9)), Vector3.ZERO, Vector3(0, 45, 0))


func _physics_process(dt: float) -> void:
	if game == null:
		return
	var p: Dictionary = game.pusher
	if p.prize > 0 or not _lift.is_empty() or game.balls.size() or game.coins.size():
		_since_drop = 0.0
	p.live = _since_drop < REST
	p.full = _discs.size() - _in_towers() > MAX_BODIES
	if not p.live:
		if running:
			_park()
		return
	_wake()
	step(dt)


func _fell(id: int, won: bool) -> void:
	if _discs[id]["kind"] != "token":
		super._fell(id, won)
		return
	var x: float = (_discs[id]["node"] as Node3D).position.x
	_remove(id)
	if won:
		token_won.emit(x)
	else:
		token_lost.emit()


func _process(dt: float) -> void:
	super._process(dt)
	var n := 0
	for d in _discs.values():
		if d.kind == "coin" and n < 640:
			coins.set_instance_color(n, Color(0.25, 0.8, 7.0) if d.get("free", false) else Color.WHITE)
			n += 1
	for k in range(n, coins.visible_instance_count):
		coins.set_instance_color(k, Color.WHITE)
