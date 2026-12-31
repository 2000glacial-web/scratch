extends Node3D
## 게임 오버: 앉은 자리에서 방이 꺼진다. 기계마다 셔터가 차례로 떨어지고 붉은 불만 남는다

const D := preload("res://scripts/data.gd")
const END := 6.0

var main: Node3D
var on := false
var t := 0.0
var told := false
var seen := {}
var red := OmniLight3D.new()


func _ready() -> void:
	red.position = Vector3(0, 2.3, -1.2)
	red.light_color = Color(1.0, 0.08, 0.04)
	red.omni_range = 6.0
	red.light_energy = 0.0
	add_child(red)


func start() -> void:
	on = true
	t = 0.0
	told = false
	seen.clear()
	main.view = 0


func stop() -> void:
	on = false
	red.light_energy = 0.0
	main.machines.shut = 0


func skip() -> void:
	if t > 1.0:
		t = maxf(t, END)


## 화면을 어둡게 하는 정도
func dark() -> float:
	return clampf((t - 0.4) / 0.25, 0.0, 1.0) * 0.38 + clampf((t - 3.6) / 1.6, 0.0, 1.0) * 0.17


func step(dt: float) -> void:
	t += dt
	for i in 5: # 불이 나가고, 셔터가 왼쪽부터 떨어진다
		var at := 0.4 if i == 0 else 0.9 + i * 0.6
		if t >= at and not seen.has(i):
			seen[i] = true
			main.sound.play("no" if i == 0 else "shutter", 0.0)
			main.shake = 0.5
			main.machines.shut = i
	red.light_energy = clampf((t - 3.4) / 0.8, 0.0, 1.0) * (2.2 + 0.5 * sin(t * 2.2))
	if t > END and not told:
		told = true
		main.ui.show_panel("over")
