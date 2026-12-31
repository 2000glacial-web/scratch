extends RigidBody3D
## 동전 하나. 벽 앞의 얇은 한 겹에서만 움직여서 늘 앞면이 보인다

const D := preload("res://scripts/data.gd")
static var _shape: SphereShape3D
static var _mat: PhysicsMaterial

var lv := 0 ## 몇 번째 동전인지
var hot := false ## 룰렛으로 이미 10배가 됐는지. 두 번 커지지는 않는다
var landed := false ## 돈통에 들어왔는지
var still := 0.0
var spot := Vector3.ZERO ## 마지막으로 크게 움직인 자리와 그때부터 지난 시간
var stay := 0.0


func _init() -> void:
	if not _shape:
		_shape = SphereShape3D.new() # 한 겹 안에서는 공이 원판과 똑같이 구른다
		_shape.radius = D.R
		_mat = PhysicsMaterial.new()
		_mat.friction = 0.18
		_mat.bounce = 0.32
	var s := CollisionShape3D.new()
	s.shape = _shape
	add_child(s)
	physics_material_override = _mat
	mass = 0.1
	linear_damp = 0.7
	angular_damp = 0.4
	continuous_cd = true
	axis_lock_linear_z = true
	axis_lock_angular_x = true
	axis_lock_angular_y = true
	collision_layer = 1
	collision_mask = 1


func value() -> int:
	return D.VALUE[lv]
