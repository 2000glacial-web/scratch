extends SceneTree
## 음식 모형을 찍어 art/food.png(64x64 칸, D.FOOD 차례)를 만든다. 다른 이름을 주면 그 모형을 크게 찍어 본다
## godot --path 3d -s res://tools/icons.gd            (food.png 만들기)
## godot --path 3d -s res://tools/icons.gd -- 저장할파일 모형이름...

const D := preload("res://scripts/data.gd")
const Deco := preload("res://scripts/deco.gd")


func _init() -> void:
	run.call_deferred()


func run() -> void:
	var a := Array(OS.get_cmdline_user_args())
	var icon := a.is_empty()
	var names: Array = D.FOOD.map(func(f): return f.id) if icon else a.slice(1)
	var px := 64 if icon else 480
	var v := SubViewport.new()
	v.own_world_3d = true
	v.transparent_bg = true
	v.size = Vector2i(px, px)
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(v)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.6, 0.65, 0.65)
	e.environment.ambient_light_energy = 0.7
	v.add_child(e)
	for l in [[Vector3(-40, -35, 0), Color(1.0, 0.9, 0.75), 1.8], [Vector3(-15, 150, 0), Color(0.4, 0.9, 0.8), 0.8]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_color = l[1]
		d.light_energy = l[2]
		v.add_child(d)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.01
	cam.rotation_degrees.x = -18
	v.add_child(cam)
	var out := Image.create(px * names.size(), px, false, Image.FORMAT_RGBA8)
	for i in names.size():
		var n: Node3D = Deco.dress(load("res://art/models/%s.glb" % names[i]).instantiate())
		v.add_child(n)
		var b := AABB()
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			b = (m.global_transform * m.get_aabb()) if b.size == Vector3.ZERO else b.merge(m.global_transform * m.get_aabb())
		cam.size = maxf(b.size.x, b.size.y) * 1.2
		cam.position = b.get_center() + cam.basis.z * 3.0
		for k in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		out.blit_rect(v.get_texture().get_image(), Rect2i(0, 0, px, px), Vector2i(i * px, 0))
		n.free()
	out.save_png("res://art/food.png" if icon else a[0])
	quit()
