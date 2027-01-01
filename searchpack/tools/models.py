"""벽걸이 고리, 걸이 종이, 걸린 팩, 상자를 블렌더로 만들어 art/models/*.glb 로 내보낸다.

python -m venv v && v/bin/pip install bpy   (파이썬 3.13)
v/bin/python tools/models.py
길이 단위는 게임과 같은 1m. 블렌더의 앞 -Y가 게임의 앞 +Z가 된다.
"""
import math, os
import bpy
from mathutils import Vector, noise

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "models")
W, H = 0.26, 0.40          # 팩 크기 (scripts/pack.gd와 같다)
HEAD = 0.085               # 걸이 종이 높이


def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()


def make(name, vs, fs, uvs=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in vs], [], fs)
    if uvs:
        l = me.uv_layers.new(name="UV")
        for p in me.polygons:
            for k in p.loop_indices:
                l.data[k].uv = uvs[me.loops[k].vertex_index]
    me.update()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return o


def wire(name, pts, r, res=6):
    """굽은 쇠줄"""
    c = bpy.data.curves.new(name, "CURVE")
    c.dimensions = "3D"
    c.bevel_depth = r
    c.bevel_resolution = 2
    c.use_fill_caps = True
    s = c.splines.new("BEZIER")
    s.bezier_points.add(len(pts) - 1)
    for b, p in zip(s.bezier_points, pts):
        b.co = p
        b.handle_left_type = b.handle_right_type = "AUTO"
    s.resolution_u = res
    o = bpy.data.objects.new(name, c)
    bpy.context.collection.objects.link(o)
    return o


def solid(o, thick=0.0, bevel=0.0, seg=2):
    pick([o])
    if thick:
        m = o.modifiers.new("s", "SOLIDIFY"); m.thickness = thick; m.offset = 0
    if bevel:
        m = o.modifiers.new("b", "BEVEL"); m.width = bevel; m.segments = seg; m.limit_method = "ANGLE"
    for m in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    return o


def pick(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def save(name, objs, smooth=True):
    for o in objs:
        pick([o])
        if o.type == "CURVE":
            bpy.ops.object.convert(target="MESH")
    pick(objs)
    if len(objs) > 1:
        bpy.ops.object.join()
    o = bpy.context.object
    if smooth:
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    o.name = name
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True, export_animations=False, export_materials="NONE")
    print(name, sum(len(p.vertices) - 2 for p in o.data.polygons), "tris")
    clear()


def hook():
    """타공판에 거는 고리. 원점은 벽면, 앞으로 0.5m 나온다"""
    a = wire("rod", [(0, 0, 0), (0, -0.2, 0.004), (0, -0.44, 0.012), (0, -0.485, 0.022), (0, -0.5, 0.05)], 0.0052)
    b = wire("top", [(0, 0.03, 0.05), (0, -0.004, 0.05), (0, -0.01, 0.03), (0, -0.008, 0.0)], 0.0052)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -0.004, 0.02), scale=(0.05, 0.008, 0.09))
    c = solid(bpy.context.object, 0, 0.004)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.0095, location=(0, -0.5, 0.052))
    save("hook", [a, b, c, bpy.context.object])


def header():
    """접어서 봉투 위에 끼운 걸이 종이. 가운데에 고리 구멍이 뚫려 있다. 원점은 구멍 가운데"""
    n, hw, hh = 28, 0.042, 0.010      # 구멍은 납작한 알약 모양
    ring = []
    for i in range(n):
        t = math.tau * i / n
        ring.append((math.copysign(abs(math.cos(t)) ** 0.7, math.cos(t)) * hw, math.sin(t) * hh + (0.011 * max(0, math.sin(t)) * (abs(math.cos(t)) < 0.35))))
    top, bot = 0.030, 0.030 - HEAD
    edge = []
    for x, z in ring:                 # 같은 방향의 바깥 테두리 점
        t = math.atan2(z / hh, x / hw)
        dx, dz = math.cos(t), math.sin(t)
        k = min((W / 2) / max(1e-6, abs(dx)), (top if dz > 0 else -bot) / max(1e-6, abs(dz)))
        edge.append([dx * k, dz * k])
    for cx, cz in [(W / 2, top), (-W / 2, top), (-W / 2, bot), (W / 2, bot)]:
        j = min(range(n), key=lambda q: (edge[q][0] - cx) ** 2 + (edge[q][1] - cz) ** 2)
        edge[j] = [cx, cz]
    vs, fs, uv = [], [], []
    rows = 5
    for side in (-1, 1):
        base = len(vs)
        for r in range(rows + 1):
            f = r / rows
            for i in range(n):
                x = ring[i][0] * (1 - f) + edge[i][0] * f
                z = ring[i][1] * (1 - f) + edge[i][1] * f
                d = 0.0015 + 0.010 * max(0.0, (top - z) / HEAD) ** 0.8 + 0.0016 * noise.noise(Vector((x * 22, z * 30, side)))
                vs.append((x, side * d, z))
                uv.append(((x / W + 0.5) if side < 0 else (0.5 - x / W), (z - bot) / HEAD))
        for r in range(rows):
            for i in range(n):
                j = (i + 1) % n
                q = [base + r * n + i, base + (r + 1) * n + i, base + (r + 1) * n + j, base + r * n + j]
                fs.append(q if side < 0 else q[::-1])
    save("header", [make("header", vs, fs, uv)])


def pack():
    """뒤에 줄줄이 걸린 팩. 카드가 든 네모가 비치고 은박이 구겨져 있다. 원점은 팩 가운데"""
    cols, rows = 18, 26
    vs, fs, uv = [], [], []
    for side in (-1, 1):
        base = len(vs)
        for j in range(rows + 1):
            for i in range(cols + 1):
                u, v = i / cols, j / rows
                a = max(0.0, 1 - abs(2 * u - 1) ** 5) ** 0.5
                k = min(max((v - 0.08) / 0.84, 0), 1)
                b = max(0.0, math.sin(k * math.pi)) ** 0.35
                wr = noise.noise(Vector((u * 5, v * 8, side * 3.0))) * 0.005 + noise.noise(Vector((u * 14, v * 11, side * 7.0))) * 0.0025
                d = 0.0015 + a * b * (0.017 + wr)
                x = (u - 0.5) * W * (1 - 0.025 * b)
                z = H / 2 - v * H
                if (j == 0 or j == rows) and i % 2:
                    z += -0.006 if j == 0 else 0.006
                vs.append((x, side * d, z))
                uv.append((u if side < 0 else 1 - u, 1 - v))
        for j in range(rows):
            for i in range(cols):
                p = base + j * (cols + 1) + i
                q = [p, p + cols + 1, p + cols + 2, p + 1]
                fs.append(q if side < 0 else q[::-1])
    save("pack", [make("pack", vs, fs, uv)])


def box():
    """뚜껑을 뒤로 젖힌 진열 상자. 크기 0.5 x 0.24 x 0.26, 원점은 바닥 가운데"""
    w, h, d, t = 0.5, 0.24, 0.26, 0.008
    def slab(loc, size):
        bpy.ops.mesh.primitive_cube_add(size=1, location=loc, scale=size)
        return solid(bpy.context.object, 0, 0.003)
    a = [slab((0, 0, t / 2), (w, d, t)), slab((0, d / 2, h / 2), (w, t, h)), slab((0, -d / 2, h * 0.36), (w, t, h * 0.72))]
    for s in (-1, 1):   # 옆면은 앞이 낮게 비스듬하다
        x = s * w / 2
        vs = [(x + e * t / 2, y, z) for e in (-1, 1) for y, z in [(-d / 2, 0), (d / 2, 0), (d / 2, h), (-d / 2 + 0.05, h * 0.72), (-d / 2, h * 0.72)]]
        fs = [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5)] + [(i, i + 5, (i + 1) % 5 + 5, (i + 1) % 5) for i in range(5)]
        o = make("side", vs, fs)
        pick([o]); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
        a.append(o)
    lid = slab((0, d / 2 + 0.022, h + 0.10), (w, t, 0.2))
    lid.rotation_euler.x = math.radians(-12)
    pick([lid]); bpy.ops.object.transform_apply(rotation=True, location=False, scale=False)
    a.append(lid)
    save("box", a)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    clear()
    hook(); header(); pack(); box()
