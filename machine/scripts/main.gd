extends Node3D
## 화면: 방, 벽, 빛, 동전 그리기, 마우스로 부품 붙이기, 터질 때의 효과

const D := preload("res://scripts/data.gd")
const K := preload("res://scripts/kit.gd")
const Rig := preload("res://scripts/rig.gd")
const Part := preload("res://scripts/part.gd")
const Coin := preload("res://scripts/coin.gd")
const Panel_ := preload("res://scripts/panel.gd")
const Crisp := preload("res://scripts/crisp.gd")
const Sound := preload("res://scripts/sound.gd")

var rig := Rig.new()
var panel := Panel_.new()
var crisp := Crisp.new()
var sound := Sound.new()
var cam := Camera3D.new()
var post := ColorRect.new()
var mm := MultiMesh.new()
var frame: Node3D
var bulbs := MultiMesh.new()
var bulb_n := 0
var key := SpotLight3D.new()
var burst := OmniLight3D.new()
var paper: CPUParticles3D
var board: Label3D
var speed := 1
var t := 0.0
var view_h := 0.0 ## 카메라가 보고 있는 높이 (천천히 따라간다)
var shake := 0.0
var glow := 0.0 ## 큰 당첨의 빛
var hue := 0.0 ## 룰렛이 터졌을 때의 무지개
var recent: Array = [] ## 최근 3초에 돈통으로 떨어진 [언제, 얼마]
var last_party := -99.0
var clink := 0.0
# 끌기
var drag: Part ## 들고 있는 부품
var drag_new := false
var home := Vector2.ZERO
var home_dir := 1
var grip := Vector2.ZERO
var mark: MeshInstance3D
var over: Part


func _ready() -> void:
	randomize()
	add_child(sound)
	add_child(rig)
	_light()
	_coins()
	_room()
	_frame()
	rig.event.connect(_on_event)
	rig.got.connect(_on_got)
	rig.grown.connect(func():
		_frame()
		sound.play("shutter", -4.0)
		shake = 0.05)
	add_child(cam)
	cam.fov = 26.0
	cam.make_current()
	view_h = _want()
	_aim()
	var c1 := CanvasLayer.new()
	c1.layer = 0
	add_child(c1)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/screen.gdshader")
	post.material = sm
	for c in [post, crisp]:
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c1.add_child(c)
	crisp.cam = cam
	var c2 := CanvasLayer.new()
	c2.layer = 1
	add_child(c2)
	panel.main = self
	panel.rig = rig
	c2.add_child(panel)
	var m := K.glow(Color(0.2, 1.0, 0.4), 1.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = 0.25
	mark = K.box(self, Vector3.ONE, m, Vector3.ZERO)
	mark.visible = false
	get_window().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var real := Vector2(get_window().size)
	var k := clampf(720.0 / real.y, 0.25, 1.0)
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
	get_viewport().scaling_3d_scale = k
	post.material.set_shader_parameter("grid", (real * k).round())


func set_speed(k: int) -> void:
	speed = k
	Engine.time_scale = k
	Engine.physics_ticks_per_second = 60 * k
	Engine.max_physics_steps_per_frame = 8 * k


# ───────── 방과 벽 ─────────
func _light() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.01, 0.012, 0.014)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.72, 0.7)
	e.ambient_light_energy = 0.34
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.15
	e.tonemap_white = 6.0
	e.glow_enabled = true
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	e.glow_intensity = 0.55
	e.glow_hdr_threshold = 1.15
	e.ssao_enabled = true
	e.ssao_radius = 0.4
	e.ssao_intensity = 2.0
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	key.light_color = Color(1.0, 0.84, 0.6)
	key.spot_angle = 40.0
	key.spot_attenuation = 0.4
	key.shadow_enabled = true
	key.shadow_blur = 1.5
	key.shadow_bias = 0.04
	add_child(key)
	burst.omni_attenuation = 0.8
	burst.light_energy = 0.0
	add_child(burst)


func _room() -> void:
	# 방은 처음부터 크다. 벽이 커질수록 방을 채운다
	var m := StandardMaterial3D.new()
	m.albedo_texture = preload("res://art/wall.png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.9
	m.uv1_scale = Vector3(3.6, 1, 1)
	m.albedo_color = Color(0.62, 0.64, 0.64)
	K.plane(self, Vector2(54, 15), m, Vector3(0, 6.5, -1.6))
	K.box(self, Vector3(54, 0.2, 16), K.tex("floor", 0.25, 0.0, 0.55), Vector3(0, -1.0, 5.0))
	for x in [-10.5, 10.5, -7.2, 7.2]:
		K.cyl(self, 0.13, 15, K.tex("rust", 0.8, 0.6, 0.7), Vector3(x, 6.5, -1.3))
	paper = CPUParticles3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.09, 0.09, 0.01)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.vertex_color_use_as_albedo = true
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	b.material = pm
	paper.mesh = b
	paper.emitting = false
	paper.one_shot = true
	paper.amount = 220
	paper.lifetime = 4.0
	paper.explosiveness = 0.35
	paper.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	paper.direction = Vector3.DOWN
	paper.spread = 50.0
	paper.gravity = Vector3(0, -1.4, 0)
	paper.initial_velocity_min = 0.5
	paper.initial_velocity_max = 2.0
	paper.particle_flag_rotate_y = true
	paper.angular_velocity_min = -300.0
	paper.angular_velocity_max = 300.0
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0, 0.2, 0.4, 0.6, 0.8])
	g.colors = PackedColorArray([Color(0.9, 0.05, 0.03), Color(0.95, 0.6, 0.03), Color(0.05, 0.6, 0.12), Color(0.05, 0.25, 0.9), Color(0.85, 0.08, 0.5)])
	paper.color_initial_ramp = g
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(paper)


## 벽 단계에 맞춰 뒤판, 테두리, 돈통, 전구를 다시 만든다
func _frame() -> void:
	if frame:
		frame.queue_free()
	frame = Node3D.new()
	add_child(frame)
	var w := rig.w()
	var top := rig.top()
	var iron := K.tex("rust", 0.9, 0.4, 0.8)
	var wood := K.tex("wood", 0.45, 0.0, 0.75, Color(0.34, 0.3, 0.3))
	K.box(frame, Vector3(w + 0.3, top - D.BIN + 0.25, 0.12), wood, Vector3(0, (top + D.BIN) / 2 + 0.05, -0.26))
	K.box(frame, Vector3(w + 0.3, D.BIN, 0.12), K.tex("dark", 0.7, 0.0, 0.9), Vector3(0, D.BIN / 2, -0.26))
	for x in [-1, 1]:
		K.box(frame, Vector3(0.24, top + 0.6, 0.62), iron, Vector3(x * (w / 2 + 0.12), top / 2 - 0.12, 0))
	K.box(frame, Vector3(w + 0.48, 0.42, 0.7), iron, Vector3(0, -0.21, 0))
	for x in [-1, 1]: # 위 테두리는 동전 구멍만큼 비어 있다
		K.box(frame, Vector3(w / 2 - 0.1, 0.24, 0.62), iron, Vector3(x * (w / 4 + 0.2), top + 0.14, 0))
	for x in [-1, 1]:
		K.box(frame, Vector3(0.08, 0.5, 0.5), K.tex("amber", 1.5, 0.5, 0.5), Vector3(x * 0.27, top + 0.42, 0), Vector3(0, 0, -x * 18))
	# 돈통: 앞이 유리라서 쌓인 동전이 보인다
	var gold := K.tex("amber", 1.0, 0.4, 0.6)
	K.box(frame, Vector3(w, 0.07, 0.1), gold, Vector3(0, D.BIN - 0.02, 0.3))
	K.plane(frame, Vector2(w, D.BIN), K.glass(Color(0.6, 0.85, 0.85, 0.07)), Vector3(0, D.BIN / 2, 0.3))
	K.box(frame, Vector3(minf(3.2, w * 0.7), 0.44, 0.06), K.flat(Color(0.03, 0.03, 0.03)), Vector3(0, -0.2, 0.37))
	board = K.label(frame, "", 0.34, Color(1.0, 0.72, 0.25), Vector3(0, -0.21, 0.42))
	board.add_to_group("crisp")
	# 테두리 전구
	var at: Array[Vector3] = []
	var n := int(top / 0.42)
	for i in n:
		at.append(Vector3(-w / 2 - 0.12, 0.2 + i * 0.42, 0.33))
	var k := int(w / 0.42)
	for i in k:
		var x := -w / 2 + (i + 0.5) * w / k
		if absf(x) > 0.4:
			at.append(Vector3(x, top + 0.14, 0.33))
	for i in n:
		at.append(Vector3(w / 2 + 0.12, 0.2 + (n - 1 - i) * 0.42, 0.33))
	var ball := SphereMesh.new()
	ball.radius = 0.055
	ball.height = 0.11
	ball.radial_segments = 8
	ball.rings = 4
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.vertex_color_use_as_albedo = true
	ball.material = pm
	bulbs = MultiMesh.new()
	bulbs.transform_format = MultiMesh.TRANSFORM_3D
	bulbs.use_colors = true
	bulbs.mesh = ball
	bulbs.instance_count = at.size()
	for i in at.size():
		bulbs.set_instance_transform(i, Transform3D(Basis(), at[i]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = bulbs
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	frame.add_child(mi)
	paper.position = Vector3(0, top + 0.6, 0.8)
	paper.emission_box_extents = Vector3(w / 2, 0.1, 0.3)


func _coins() -> void:
	var c := CylinderMesh.new()
	c.top_radius = D.R
	c.bottom_radius = D.R
	c.height = 0.06
	c.radial_segments = 14
	c.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_texture = preload("res://art/coin_gray.png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.metallic = 0.1
	m.roughness = 0.45
	c.material = m
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = c
	mm.instance_count = 1200
	mm.visible_instance_count = 0
	var i := MultiMeshInstance3D.new()
	i.multimesh = mm
	i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	i.custom_aabb = AABB(Vector3(-20, -5, -5), Vector3(40, 40, 10))
	add_child(i)


func _draw_coins() -> void:
	var turn := Basis(Vector3.RIGHT, PI / 2)
	var n := 0
	var pulse := 1.3 + 0.25 * sin(t * 9.0)
	for l: Array in [rig.coins, rig.bin]:
		for c: Coin in l:
			var x := c.get_global_transform_interpolated()
			x.basis = x.basis * turn
			mm.set_instance_transform(n, x)
			var k: Color = D.COLOR[c.lv]
			if c.hot and not c.landed:
				k = Color(k.r * pulse, k.g * pulse, k.b * pulse)
			mm.set_instance_color(n, k)
			n += 1
			if n >= mm.instance_count:
				break
	mm.visible_instance_count = n


# ───────── 카메라 ─────────
func _want() -> float:
	return maxf(rig.top() + 1.9, (rig.w() + 0.9) * 1.06)


func _aim() -> void:
	var v := get_viewport().get_visible_rect().size
	var h := view_h * maxf(1.0, 1.65 / (v.x / v.y))
	var far := h / 2.0 / tan(deg_to_rad(cam.fov / 2.0))
	var mid := view_h / 2.0 - 0.65
	cam.look_at_from_position(Vector3(sin(t * 33.0) * shake, mid + view_h * 0.13 + cos(t * 27.0) * shake, far), Vector3(0, mid, 0))
	key.position = Vector3(-view_h * 0.25, view_h * 1.05, view_h * 0.8)
	key.look_at(Vector3(0, view_h * 0.4, 0))
	key.spot_range = view_h * 2.4
	burst.position = Vector3(0, view_h * 0.35, 2.2)
	burst.omni_range = view_h * 1.1


# ───────── 마우스 ─────────
func _point(at: Vector2) -> Vector2:
	var o := cam.project_ray_origin(at)
	var d := cam.project_ray_normal(at)
	var p := o - d * (o.z / d.z)
	return Vector2(p.x, p.y)


func _part_at(p: Vector2) -> Part:
	for q in rig.parts:
		if q.rect().grow(0.06 if q.kind == "peg" else 0.0).has_point(p):
			return q
	return null


## 상점 단추를 누르면 새 부품을 손에 든다
func grab_new(kind: String) -> void:
	if drag or rig.money < rig.price(kind):
		sound.play("no")
		return
	drag = Part.new()
	add_child(drag)
	drag.setup(kind)
	drag_new = true
	grip = Vector2.ZERO
	sound.play("buy")
	_move_drag(get_viewport().get_mouse_position())


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and not drag:
		var p := _part_at(_point(e.position))
		if p and e.button_index == MOUSE_BUTTON_LEFT:
			home = Vector2(p.position.x, p.position.y)
			home_dir = p.dir
			grip = home - _point(e.position)
			drag = Part.new() # 놓을 때까지 원래 부품은 그 자리에서 계속 움직인다
			add_child(drag)
			drag.setup(p.kind, p.dir)
			over = p
			drag_new = false
			_move_drag(e.position)
		elif p and e.button_index == MOUSE_BUTTON_RIGHT:
			_flip(p)


func _input(e: InputEvent) -> void:
	if e is InputEventKey and not e.echo:
		if e.keycode == KEY_SPACE:
			rig.holding = e.pressed
			get_viewport().set_input_as_handled()
		elif e.pressed and e.keycode == KEY_R:
			if drag:
				_flip(drag)
			else:
				var p := _part_at(_point(get_viewport().get_mouse_position()))
				if p:
					_flip(p)
		elif e.pressed and e.keycode == KEY_F11:
			get_window().mode = Window.MODE_WINDOWED if get_window().mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		elif e.pressed and e.keycode == KEY_ESCAPE and drag:
			_drop_drag()
	if not drag:
		return
	if e is InputEventMouseMotion:
		_move_drag(e.position)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		_flip(drag)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		_release(e.position) # 단추도 이 떼기를 받아야 다음에 다시 눌린다


func _flip(p: Part) -> void:
	if not p.kind in ["fork", "pusher"]:
		return
	p.dir = -p.dir
	if p.rig:
		rig.put(p, Vector2(p.position.x, p.position.y))
	else:
		p.build()
	sound.play("stop")


func _move_drag(at: Vector2) -> void:
	var p := (_point(at) + grip).snapped(Vector2(0.05, 0.05))
	var h := drag.half()
	if absf(p.x) < rig.w() / 2 + h.x: # 벽 가까이에서는 벽 안으로 붙는다
		p.x = clampf(p.x, -rig.w() / 2 + h.x, rig.w() / 2 - h.x)
	drag.position = Vector3(p.x, p.y, 0.45)
	drag.reset_physics_interpolation()


func _ok() -> bool:
	return rig.fits(drag.kind, Vector2(drag.position.x, drag.position.y), over)


func _release(at: Vector2) -> void:
	var p := Vector2(drag.position.x, drag.position.y)
	if panel.covers(at):
		if not drag_new: # 상점 쪽에 놓으면 떼어 보관한다
			rig.remove_part(over)
			sound.play("down", -6.0)
	elif not _ok():
		sound.play("no")
	elif drag_new:
		if rig.add_part(drag.kind, p, drag.dir):
			sound.play("latch", -2.0)
			shake = 0.02
	elif not p.is_equal_approx(home) or drag.dir != over.dir:
		over.dir = drag.dir
		rig.put(over, p)
		sound.play("latch", -2.0)
	_drop_drag()


func _drop_drag() -> void:
	drag.queue_free()
	drag = null
	over = null
	mark.visible = false


# ───────── 터질 때 ─────────
func _on_event(what: String, p: Node3D, n: int) -> void:
	match what:
		"insert": sound.play("peg", 6.0)
		"feed": sound.play("coin", -8.0, 0.8 + n * 0.06)
		"blank": sound.play("blank", -6.0)
		"fork": sound.play("hit", -5.0)
		"spin": sound.play("spin", -8.0)
		"slot":
			sound.play("big")
			sound.play("pour1", 3.0)
			_flash(p, Color(1.0, 0.6, 0.2), 3.0)
			shake = maxf(shake, 0.03)
		"seven":
			sound.play("jack", 3.0)
			sound.play("pour2", 6.0)
			_flash(p, Color(1.0, 0.3, 0.2), 7.0)
			shake = maxf(shake, 0.08)
			_party()
			panel.shout("7이 셋! 동전 %d개" % n)
		"boost":
			sound.play("fan4", 2.0)
			_flash(p, Color(1.0, 0.8, 0.3), 9.0)
			shake = maxf(shake, 0.09)
			hue = 5.0
			_party()
			panel.shout("룰렛 금색! 동전 %d개가 모두 10배" % n)
		"broke":
			sound.play("cash")
			panel.shout("바닥에서 10원짜리 %d개를 주웠어요" % n)


func _flash(p: Node3D, c: Color, e: float) -> void:
	burst.light_color = c
	burst.light_energy = e
	burst.position = Vector3(p.position.x, p.position.y, 2.0)
	glow = maxf(glow, e / 4.0)


func _party() -> void:
	last_party = t
	paper.restart()


func _on_got(v: int) -> void:
	recent.append([t, v])
	if t - clink > 0.05:
		clink = t
		sound.play("clink", minf(4.0 + recent.size() * 0.08, 11.0))


func _process(dt: float) -> void:
	t += dt
	while recent and recent[0][0] < t - 3.0:
		recent.pop_front()
	var sum := rig.minute(recent)
	board.text = "+" + D.won(sum) if sum > 0 else ""
	# 돈통에 한꺼번에 많이 쏟아질 때
	if recent.size() >= 60 and t - last_party > 8.0:
		_party()
		sound.play("fan3")
		shake = maxf(shake, 0.05)
		glow = maxf(glow, 1.6)
	view_h = lerpf(view_h, _want(), 1.0 - exp(-dt * 2.5))
	_aim()
	shake = maxf(0.0, shake - dt * 0.09)
	glow = maxf(0.0, glow - dt * 0.5)
	hue = maxf(0.0, hue - dt)
	burst.light_energy = maxf(0.0, burst.light_energy - dt * burst.light_energy * 1.4)
	var busy := clampf(rig.coins.size() / 60.0, 0.0, 1.0)
	for i in bulbs.instance_count:
		var tail := clampf(1.0 - fposmod(t * (3.0 + 8.0 * minf(1.0, glow)) - i, 6.0) / 3.0, 0.0, 1.0)
		var e := 0.08 + (0.35 + busy * 0.5) * tail + glow * (0.4 + 0.6 * tail)
		var c := Color.from_hsv(fposmod(t * 0.5 + i * 0.03, 1.0), 0.9, 1.0) if hue > 0.0 else Color(1.0, 0.68, 0.28)
		bulbs.set_instance_color(i, Color(c.r * e, c.g * e, c.b * e))
	key.light_energy = 8.0 * (1.0 - 0.35 * minf(1.0, hue))
	for p in rig.parts:
		p.look(dt)
		p.visible = p != over
	_draw_coins()
	if drag:
		mark.visible = not panel.covers(get_viewport().get_mouse_position())
		mark.position = drag.position - Vector3(0, 0, 0.1)
		mark.scale = Vector3(drag.half().x * 2 + 0.06, drag.half().y * 2 + 0.06, 0.3)
		var c := Color(0.2, 1.0, 0.4) if _ok() else Color(1.0, 0.15, 0.1)
		mark.material_override.emission = c
		mark.material_override.emission_energy_multiplier = 0.3
		mark.material_override.albedo_color = Color(c.r, c.g, c.b, 0.22)
