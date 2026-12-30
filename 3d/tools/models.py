"""장신구 8개와 쥐를 블렌더로 빚어 art/models/*.glb 로 내보낸다.

pip install bpy   (블렌더 5.3, 파이썬 3.13)
python tools/models.py [이름...]
길이 1 = 게임 속 10cm. 앞은 -Y (게임에서는 +Z).
"""
import math, os, random, sys
import bpy
from mathutils import Vector, Matrix, Euler, noise
from mathutils.bvhtree import BVHTree

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "models")
S = 0.1
MATS = {}


def mat(kind):
    """rough: 털과 도자기, shiny: 눈처럼 반짝임, gold: 금속, glow: 스스로 빛남"""
    if kind not in MATS:
        m = bpy.data.materials.new(kind)
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Roughness"].default_value = {"rough": 0.8, "glaze": 0.35, "shiny": 0.1, "gold": 0.28, "glow": 0.6}[kind]
        b.inputs["Metallic"].default_value = 0.6 if kind == "gold" else 0.0
        v = m.node_tree.nodes.new("ShaderNodeVertexColor")
        v.layer_name = "Col"
        m.node_tree.links.new(v.outputs["Color"], b.inputs["Base Color"])
        MATS[kind] = m
    return MATS[kind]


def new(verts_op, loc=(0, 0, 0), scale=(1, 1, 1), rot=(0, 0, 0), **kw):
    verts_op(**kw)
    o = bpy.context.object
    o.matrix_world = Matrix.LocRotScale(Vector(loc), Euler([math.radians(a) for a in rot]), Vector(scale if hasattr(scale, "__len__") else (scale,) * 3))
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return o


def ell(loc, scale, rot=(0, 0, 0), sub=4):
    return new(bpy.ops.mesh.primitive_ico_sphere_add, loc, scale, rot, subdivisions=sub, radius=1)


def cone(loc, r1, r2, h, rot=(0, 0, 0), seg=24, scale=(1, 1, 1)):
    return new(bpy.ops.mesh.primitive_cone_add, loc, scale, rot, vertices=seg, radius1=r1, radius2=r2, depth=h)


def torus(loc, R, r, rot=(0, 0, 0), seg=32, scale=(1, 1, 1)):
    return new(bpy.ops.mesh.primitive_torus_add, loc, scale, rot, major_radius=R, minor_radius=r, major_segments=seg, minor_segments=8)


def tube(points, r0, r1, seg=8):
    """점들을 잇는 관. 굵기가 r0에서 r1로 변한다"""
    vs, fs = [], []
    n = len(points)
    P = [Vector(p) for p in points]
    up = Vector((0.13, 0.31, 0.94))
    for i, p in enumerate(P):
        d = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized()
        a = d.cross(up).normalized()
        b = d.cross(a)
        r = r0 + (r1 - r0) * i / (n - 1)
        for k in range(seg):
            t = math.tau * k / seg
            vs.append(p + (a * math.cos(t) + b * math.sin(t)) * r)
    for i in range(n - 1):
        for k in range(seg):
            j = (k + 1) % seg
            fs.append((i * seg + k, i * seg + j, (i + 1) * seg + j, (i + 1) * seg + k))
    fs.append(tuple(range(seg)))
    fs.append(tuple(reversed(range((n - 1) * seg, n * seg))))
    return raw(vs, fs)


def raw(vs, fs):
    me = bpy.data.meshes.new("m")
    me.from_pydata([tuple(v) for v in vs], [], fs)
    me.update()
    o = bpy.data.objects.new("m", me)
    bpy.context.collection.objects.link(o)
    pick([o])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return o


def lathe(prof, seg=32, wob=None):
    """옆모습 (반지름, 높이)을 돌려 만든다. wob(각도, 높이)는 반지름에 곱한다"""
    vs, fs = [], []
    for r, z in prof:
        for k in range(seg):
            t = math.tau * k / seg
            q = r * (wob(t, z) if wob else 1)
            vs.append((q * math.cos(t), q * math.sin(t), z))
    for i in range(len(prof) - 1):
        for k in range(seg):
            j = (k + 1) % seg
            fs.append((i * seg + k, i * seg + j, (i + 1) * seg + j, (i + 1) * seg + k))
    fs.append(tuple(range(seg)))
    fs.append(tuple(range((len(prof) - 1) * seg, len(prof) * seg)))
    return raw(vs, fs)


def pick(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def join(objs):
    pick(objs)
    if len(objs) > 1:
        bpy.ops.object.join()
    return bpy.context.object


def clay(objs, voxel=0.035, smooth=8, faces=2200):
    """덩어리들을 점토처럼 하나로 붙이고 이음매를 문지른다"""
    o = join(objs)
    for name, kw in [("REMESH", dict(mode="VOXEL", voxel_size=voxel)), ("SMOOTH", dict(factor=0.5, iterations=smooth))]:
        m = o.modifiers.new(name, name)
        for k, v in kw.items():
            setattr(m, k, v)
        bpy.ops.object.modifier_apply(modifier=name)
    if len(o.data.polygons) * 2 > faces:
        m = o.modifiers.new("D", "DECIMATE")
        m.ratio = faces / (len(o.data.polygons) * 2)
        bpy.ops.object.modifier_apply(modifier="D")
    return o


def paint(o, color, kind="rough", grain=0.06):
    """색 칠하기. color는 색 하나이거나 f(자리, 법선) -> 색"""
    me = o.data
    a = me.color_attributes.get("Col") or me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for v in me.vertices:
        c = color(v.co, v.normal) if callable(color) else color
        g = 1 + grain * noise.noise(v.co * 9) * 2
        a.data[v.index].color = (c[0] * g, c[1] * g, c[2] * g, 1)
    me.materials.clear()
    me.materials.append(mat(kind))
    pick([o])
    bpy.ops.object.shade_auto_smooth(angle=math.radians(50)) if False else bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
    return o


def shade(objs, strength=0.75, reach=0.6):
    """맞닿은 구석을 어둡게 (구석 그늘을 색에 구워 넣는다)"""
    vs, fs = [], []
    for o in objs:
        n = len(vs)
        vs += [o.matrix_world @ v.co for v in o.data.vertices]
        fs += [[i + n for i in p.vertices] for p in o.data.polygons]
    tree = BVHTree.FromPolygons(vs, fs)
    rnd = random.Random(3)
    dirs = []
    while len(dirs) < 28:
        d = Vector([rnd.uniform(-1, 1) for _ in range(3)])
        if 0.1 < d.length < 1:
            dirs.append(d.normalized())
    for o in objs:
        if o.data.materials[0].name == "glow":
            continue
        a = o.data.color_attributes["Col"]
        for v in o.data.vertices:
            p = o.matrix_world @ v.co + v.normal * 0.02
            hit = tot = 0.0
            for d in dirs:
                w = d.dot(v.normal)
                if w < 0:
                    d, w = -d, -w
                h = tree.ray_cast(p, d, reach)
                tot += w
                if h[0] is not None:
                    hit += w * (1 - h[3] / reach)
            k = 1 - strength * hit / tot
            c = a.data[v.index].color
            a.data[v.index].color = (c[0] * k, c[1] * k * 0.98, c[2] * k * 0.97, 1)


def eyes(x, y, z, r, tilt=0.0):
    out = []
    for s in (-1, 1):
        out.append(paint(ell((s * x, y, z), (r, r * 0.8, r * 1.1), sub=2), (0.012, 0.01, 0.012), "shiny", 0))
        out.append(paint(ell((s * x - r * 0.3, y - r * 0.72, z + r * 0.42), r * 0.3, sub=1), (1, 1, 1), "shiny", 0))
    return out


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(p + (q - p) * t for p, q in zip(a, b))


POT = [(0.30, 0), (0.33, 0.02), (0.40, 0.36), (0.40, 0.37), (0.46, 0.37), (0.47, 0.40), (0.47, 0.49), (0.45, 0.51), (0.40, 0.51), (0.38, 0.44), (0.02, 0.45)]


def pot():
    base, dark = (0.50, 0.17, 0.07), (0.33, 0.10, 0.04)
    p = paint(lathe(POT, 24), lambda c, n: (0.06, 0.035, 0.02) if c.z > 0.42 and c.x ** 2 + c.y ** 2 < 0.15 else mix(dark, base, c.z * 2 + 0.2))
    rnd = random.Random(1)
    out = [p]
    for i in range(9):
        t, r = rnd.random() * math.tau, rnd.uniform(0.2, 0.34)
        out.append(paint(ell((r * math.cos(t), r * math.sin(t), 0.46), (0.05, 0.04, 0.035), sub=1), (0.35, 0.32, 0.28)))
    return out


def stone():
    o = ell((0, 0, 0.42), (0.74, 0.55, 0.46), sub=5)
    for v in o.data.vertices:
        d = v.co.normalized()
        v.co += d * (noise.noise(v.co * 1.7) * 0.13 + noise.noise(v.co * 5) * 0.03)
        v.co.z = max(v.co.z, 0.03)
    def col(c, n):
        g = mix((0.22, 0.21, 0.20), (0.42, 0.40, 0.37), 0.5 + noise.noise(c * 3))
        return mix(g, (0.10, 0.22, 0.05), (n.z - 0.55) * 4 + noise.noise(c * 4) * 2.2)
    m = o.modifiers.new("D", "DECIMATE"); m.ratio = 0.12
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier="D")
    paint(o, col)
    out = [o]
    for s in (-1, 1): # 붙인 인형 눈
        out.append(paint(ell((s * 0.17, -0.55, 0.55), (0.13, 0.05, 0.13), sub=3), (0.9, 0.9, 0.86), "glaze", 0))
        out.append(paint(ell((s * 0.17 + 0.025, -0.595, 0.52), (0.07, 0.025, 0.07), sub=2), (0.01, 0.01, 0.01), "shiny", 0))
    out.append(paint(tube([(-0.09, -0.57, 0.36), (-0.04, -0.585, 0.33), (0.04, -0.585, 0.33), (0.09, -0.57, 0.36)], 0.014, 0.014, 5), (0.05, 0.04, 0.04)))
    return out


def cactus():
    G, L = (0.05, 0.22, 0.07), (0.16, 0.42, 0.13)
    rib = lambda t, z: 1 + 0.10 * math.cos(9 * t)
    def ribbed(prof, mv):
        o = lathe(prof, 54, rib)
        o.data.transform(mv)
        def col(c, n):
            q = mv.inverted() @ c
            return mix(G, L, 0.5 + 0.5 * math.cos(9 * math.atan2(q.y, q.x)))
        return paint(o, col)
    dome = lambda r, h, k=10: [(r * 0.8, 0), (r, h * 0.25), (r * 1.03, h * 0.5)] + [(r * math.cos(a), h - r + r * math.sin(a)) for a in [i / k * math.pi / 2 for i in range(k)]] + [(0.01, h)]
    body = ribbed(dome(0.27, 1.05), Matrix.Translation((0, 0, 0.42)))
    out = pot() + [body]
    for s, z, h, r in ((1, 0.85, 0.42, 0.115), (-1, 0.68, 0.36, 0.10)):
        out.append(paint(tube([(s * 0.2, 0, z), (s * 0.34, 0, z), (s * 0.41, 0, z + 0.03), (s * 0.45, 0, z + 0.1)], r * 0.8, r * 0.95, 14), G))
        out.append(ribbed(dome(r, h, 7), Matrix.Translation((s * 0.45, 0, z + 0.04))))
    for i in range(9): # 가시
        for j in range(5):
            t, z = math.tau * i / 9, 0.6 + j * 0.15
            d = Vector((math.cos(t), math.sin(t), 0.25)).normalized()
            p = Vector((math.cos(t) * 0.29, math.sin(t) * 0.29, z))
            out.append(paint(tube([p, p + d * 0.09], 0.011, 0.002, 4), (0.85, 0.8, 0.6), "rough", 0))
    for i in range(7): # 꽃
        t = math.tau * i / 7
        out.append(paint(ell((0.1 * math.cos(t), 0.1 * math.sin(t) - 0.02, 1.52), (0.1, 0.05, 0.025), (0, -35, math.degrees(t)), 2), (0.85, 0.12, 0.32), "rough", 0.03))
    out.append(paint(ell((0, -0.02, 1.52), 0.045, sub=2), (1.0, 0.62, 0.08)))
    return out


def turn(objs, deg):
    for o in objs:
        o.data.transform(Matrix.Rotation(math.radians(deg), 4, "Z"))
        o.data.update()
    return objs


def duck():
    Y, O = (0.95, 0.56, 0.03), (0.92, 0.22, 0.02)
    body = clay([ell((0, 0.05, 0.4), (0.5, 0.62, 0.4)), ell((0, 0.6, 0.6), (0.2, 0.24, 0.15), (35, 0, 0)), ell((0, -0.25, 0.7), (0.27, 0.27, 0.3)), ell((0, -0.32, 1.02), (0.36, 0.36, 0.35))], 0.035, 10, 2600)
    paint(body, lambda c, n: mix((0.82, 0.40, 0.02), Y, c.z * 1.6 + 0.1), "glaze", 0.03)
    out = [body]
    for s in (-1, 1):
        w = clay([ell((s * 0.47, 0.1, 0.5), (0.11, 0.32, 0.2), (15, 0, s * -8)), ell((s * 0.5, 0.34, 0.57), (0.07, 0.16, 0.09), (25, 0, 0))], 0.025, 4, 400)
        out.append(paint(w, (0.88, 0.47, 0.02), "glaze", 0.03))
        out.append(paint(ell((s * 0.24, -0.6, 0.93), (0.07, 0.03, 0.05), (0, 0, s * 35), 2), (0.98, 0.36, 0.10), "glaze", 0))
    out.append(paint(clay([ell((0, -0.68, 0.99), (0.19, 0.17, 0.05), (-8, 0, 0)), ell((0, -0.7, 0.93), (0.15, 0.13, 0.04), (8, 0, 0))], 0.018, 2, 500), O, "glaze", 0.02))
    out.append(paint(tube([(-0.17, -0.73, 0.965), (0, -0.862, 0.96), (0.17, -0.73, 0.965)], 0.008, 0.008, 4), (0.3, 0.05, 0.0), "rough", 0))
    for i, dx in enumerate((-0.04, 0.03)): # 머리 깃털
        out.append(paint(tube([(dx, -0.3, 1.33), (dx * 1.6, -0.27, 1.43), (dx * 3, -0.2, 1.48)], 0.035, 0.008, 6), Y, "glaze", 0))
    return turn(out + eyes(0.17, -0.625, 1.1, 0.055), 35)


def mushroom():
    out = [paint(lathe([(0.42, 0), (0.45, 0.03), (0.45, 0.1), (0.41, 0.13), (0.01, 0.13)], 28), lambda c, n: mix((0.16, 0.07, 0.03), (0.32, 0.16, 0.07), 0.5 + 0.5 * math.sin(math.hypot(c.x, c.y) * 60)))]
    stem = lathe([(0.24, 0.1), (0.21, 0.2), (0.15, 0.42), (0.14, 0.62), (0.17, 0.78), (0.02, 0.8)], 22, lambda t, z: 1 + 0.03 * math.cos(7 * t))
    out.append(paint(stem, lambda c, n: mix((0.55, 0.42, 0.28), (0.85, 0.76, 0.6), c.z)))
    out.append(paint(lathe([(0.15, 0.60), (0.27, 0.53), (0.28, 0.55), (0.16, 0.65)], 26, lambda t, z: 1 + 0.06 * math.cos(9 * t) if z < 0.57 else 1), (0.85, 0.76, 0.6)))
    gill = lathe([(0.12, 0.8), (0.58, 0.72), (0.6, 0.74), (0.1, 0.86)], 72, None)
    out.append(paint(gill, lambda c, n: mix((0.6, 0.3, 0.16), (1.0, 0.62, 0.35), 0.5 + 0.5 * math.cos(36 * math.atan2(c.y, c.x))), "glow", 0))
    cap = lathe([(0.56, 0.72), (0.63, 0.70), (0.67, 0.74), (0.66, 0.84), (0.59, 0.98), (0.46, 1.11), (0.28, 1.21), (0.1, 1.25), (0.01, 1.255)], 36)
    out.append(paint(cap, lambda c, n: mix((0.95, 0.16, 0.05), (0.75, 0.04, 0.03), (c.z - 0.75) * 2), "glow", 0.03))
    prof = lambda a: (0.67 * math.cos(a) ** 0.85, 0.76 + 0.5 * math.sin(a))
    for t, a, r in [(-95, 0.75, 0.12), (-50, 0.4, 0.085), (-140, 0.35, 0.09), (-10, 0.85, 0.1), (35, 0.4, 0.1), (85, 0.7, 0.12), (150, 0.8, 0.09), (180, 0.35, 0.08), (120, 0.3, 0.07), (0, 1.4, 0.09)]:
        q, z = prof(a)
        th = math.radians(t)
        p = Vector((q * math.cos(th), q * math.sin(th), z))
        nrm = Vector((math.cos(th) * math.cos(a), math.sin(th) * math.cos(a), math.sin(a) * 1.3)).normalized()
        d = ell((0, 0, 0), (r, r, 0.03), sub=2)
        d.data.transform(Matrix.Translation(p) @ nrm.to_track_quat("Z", "Y").to_matrix().to_4x4())
        out.append(paint(d, (1.0, 0.82, 0.62), "glow", 0))
    return out


def cat():
    W = (0.86, 0.82, 0.74)
    def fur(c, n):
        if (c - Vector((0.3, -0.05, 1.62))).length < 0.3: return (0.75, 0.30, 0.06)
        if (c - Vector((-0.42, 0.2, 0.55))).length < 0.28: return (0.07, 0.05, 0.05)
        return W
    body = clay([ell((0, 0.05, 0.42), (0.5, 0.42, 0.44)), ell((0, 0.02, 0.8), (0.37, 0.32, 0.36)), ell((-0.27, -0.3, 0.12), (0.17, 0.22, 0.12)), ell((0.27, -0.3, 0.12), (0.17, 0.22, 0.12)),
                 ell((0.4, -0.12, 0.95), (0.13, 0.13, 0.22), (0, 20, 0)), ell((0.5, -0.17, 1.24), (0.13, 0.13, 0.24)), ell((0.49, -0.21, 1.46), (0.16, 0.14, 0.14)),
                 ell((-0.27, -0.33, 0.68), (0.12, 0.2, 0.12), (0, 0, -25)), ell((0.42, 0.42, 0.25), (0.1, 0.24, 0.1), (30, 0, -40))], 0.034, 8, 3000)
    ears = [cone((s * 0.27, 0, 1.8), 0.16, 0.02, 0.3, (0, s * 14, 0), 12, (1, 0.6, 1)) for s in (-1, 1)]
    head = clay([ell((0, -0.02, 1.42), (0.47, 0.39, 0.38)), ell((0, -0.33, 1.32), (0.17, 0.11, 0.1))] + ears, 0.032, 5, 2200)
    out = [paint(body, fur, "glaze", 0.02), paint(head, fur, "glaze", 0.02)]
    P = (0.85, 0.30, 0.32)
    K_ = (0.03, 0.02, 0.02)
    for s in (-1, 1):
        out.append(paint(cone((s * 0.275, -0.085, 1.78), 0.085, 0.01, 0.17, (0, s * 14, 0), 8, (1, 0.3, 1)), P, "glaze", 0))
        out.append(paint(tube([(s * 0.18 + 0.085 * math.cos(a), -0.40 - 0.01 * math.sin(a) + 0.02 * abs(math.cos(a)), 1.45 + 0.06 * math.sin(a)) for a in [i * math.pi / 8 for i in range(9)]], 0.017, 0.017, 6), K_, "rough", 0))
        out.append(paint(ell((s * 0.29, -0.345, 1.32), (0.07, 0.02, 0.045), (0, 0, s * 32), 2), (0.92, 0.42, 0.38), "glaze", 0))
        for k in (-1, 0, 1):
            out.append(paint(tube([(s * 0.18, -0.4, 1.31 + k * 0.03), (s * 0.5, -0.36, 1.31 + k * 0.09)], 0.008, 0.003, 4), K_, "rough", 0))
        out.append(paint(tube([(0, -0.445, 1.32), (s * 0.04, -0.445, 1.275), (s * 0.095, -0.425, 1.285)], 0.011, 0.009, 5), K_, "rough", 0))
    out.append(paint(ell((0, -0.445, 1.355), (0.04, 0.025, 0.028), sub=2), P, "glaze", 0))
    out.append(paint(torus((0, 0, 1.07), 0.335, 0.045, scale=(1, 0.93, 1)), (0.70, 0.03, 0.03), "glaze", 0.02))
    out.append(paint(ell((0, -0.35, 1.0), 0.085, sub=3), (1.0, 0.62, 0.12), "gold", 0))
    out.append(paint(ell((0, -0.43, 0.985), (0.012, 0.012, 0.03), sub=1), K_, "rough", 0))
    # 배 앞에 안은 금화
    out.append(paint(lathe([(0.01, -0.03), (0.24, -0.03), (0.26, 0), (0.24, 0.03), (0.2, 0.03), (0.19, 0.015), (0.01, 0.015)], 28), (1.0, 0.60, 0.10), "gold", 0))
    out[-1].data.transform(Matrix.Translation((-0.08, -0.46, 0.5)) @ Matrix.Rotation(math.radians(80), 4, "X") @ Matrix.Scale(1.2, 4, (0, 1, 0)))
    for x0, x1 in ((-0.1, -0.05), (-0.05, 0.0), (0.0, 0.05), (0.05, 0.1)): # 원화 표시
        up0 = (x0 in (-0.1, 0.0))
        out.append(paint(tube([(-0.08 + x0, -0.50, 0.58 if up0 else 0.43), (-0.08 + x1, -0.50, 0.43 if up0 else 0.58)], 0.013, 0.013, 5), (0.5, 0.2, 0.02), "rough", 0))
    out.append(paint(tube([(-0.2, -0.50, 0.52), (0.04, -0.50, 0.52)], 0.012, 0.012, 5), (0.5, 0.2, 0.02), "rough", 0))
    return out


def clover():
    G, L = (0.03, 0.20, 0.05), (0.16, 0.50, 0.12)
    out = pot()
    def leaf4(at, size, look, lean, n=4):
        rot = Vector(look).normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
        for i in range(n):
            vs, fs = [(0, 0, 0)], []
            K = 20
            for ring in (0.35, 0.7, 0.88, 1.0):
                for k in range(K):
                    t = math.tau * k / K
                    x = 16 * math.sin(t) ** 3 / 17 * 0.48
                    y = (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t) + 17) / 29
                    vs.append((x * ring, 0.05 + 0.45 + (y - 0.5) * ring, 0.10 * ring * ring - 0.10 * abs(x) * ring))
            for k in range(K):
                fs.append((0, 1 + k, 1 + (k + 1) % K))
                for r in range(3):
                    fs.append((1 + r * K + k, 1 + (r + 1) * K + k, 1 + (r + 1) * K + (k + 1) % K, 1 + r * K + (k + 1) % K))
            vs[0] = (0, 0.5, 0.0)
            o = raw(vs, fs)
            pick([o])
            m = o.modifiers.new("S", "SOLIDIFY"); m.thickness = 0.05
            bpy.ops.object.modifier_apply(modifier="S")
            paint(o, lambda c, n: mix(L, (0.55, 0.78, 0.40), 1 - abs(abs(c.x) * 1.1 + (c.y - 0.55) * 0.7) * 12) if abs(c.x) > 0.03 else G, "rough", 0.05)
            o.data.transform(Matrix.Translation(at) @ rot @ Matrix.Rotation(math.tau * i / n + lean, 4, "Z") @ Matrix.Scale(size, 4))
            o.data.update()
            out.append(o)
    for at, size, look, lean, n in [((0.02, -0.1, 1.2), 0.42, (0.05, -1, 0.75), 0.78, 4), ((-0.4, 0.05, 0.9), 0.27, (-0.4, -0.7, 0.9), 0.3, 3), ((0.42, 0.0, 0.86), 0.26, (0.5, -0.7, 0.9), 1.0, 3), ((0.12, 0.35, 0.95), 0.25, (0.1, 0.4, 1), 0.2, 3)]:
        a = Vector(at)
        out.append(paint(tube([(a.x * 0.3, a.y * 0.3, 0.42), (a.x * 0.5, a.y * 0.3 + 0.05, 0.42 + (a.z - 0.42) * 0.55), a], 0.03, 0.02, 7), (0.12, 0.34, 0.08)))
        leaf4(at, size, look, lean, n)
    return out


LAND = [(-100, 50, 32, 18), (-95, 65, 40, 10), (-105, 32, 13, 12), (-88, 17, 8, 6), (-60, -8, 17, 15), (-65, -32, 8, 20), (-42, 74, 14, 10), (18, 20, 28, 13), (22, -8, 14, 26), (15, 50, 20, 9), (15, 63, 8, 8), (60, 58, 50, 14), (100, 60, 50, 12), (95, 38, 36, 14), (45, 26, 12, 10), (78, 20, 8, 12), (104, 16, 7, 9), (127, 37, 3, 5), (138, 37, 3, 7), (113, 0, 9, 6), (134, -25, 19, 11), (47, -19, 3, 7)]


def globe():
    out = [paint(lathe([(0.42, 0), (0.44, 0.03), (0.42, 0.07), (0.28, 0.1), (0.12, 0.14), (0.06, 0.2), (0.05, 0.3), (0.01, 0.31)], 28), (0.20, 0.08, 0.03), "glaze")]
    C = Vector((0, 0, 0.98))
    s = ell((0, 0, 0), 0.56, sub=6)
    def col(c, n):
        lat = math.degrees(math.asin(max(-1, min(1, c.z / 0.56))))
        lon = math.degrees(math.atan2(c.y, c.x)) + 90 + 100 # 앞에 우리나라 쪽이 온다
        lon = (lon + 180) % 360 - 180
        w = noise.noise(c * 9) * 0.25
        if abs(lat) > 78 or (lat < -68): return (0.85, 0.88, 0.88)
        for a, b, ra, rb in LAND:
            d = (lon - a + 180) % 360 - 180
            if (d / ra) ** 2 + ((lat - b) / rb) ** 2 < 1 + w * 2:
                if b in (20, 26) and lat > 14: return (0.70, 0.50, 0.20)
                return mix((0.10, 0.34, 0.08), (0.45, 0.42, 0.14), 0.4 + noise.noise(c * 5) * 1.2)
        return mix((0.02, 0.13, 0.36), (0.04, 0.24, 0.50), 0.5 + noise.noise(c * 4))
    paint(s, col, "glaze", 0)
    tilt = Matrix.Translation(C) @ Matrix.Rotation(math.radians(23), 4, "Y")
    s.data.transform(tilt); s.data.update()
    out.append(s)
    gold = (0.95, 0.55, 0.12)
    ring = tube([(0.64 * math.cos(a), 0, 0.64 * math.sin(a)) for a in [math.radians(-96 + i * 192 / 24) for i in range(25)]], 0.032, 0.032, 8)
    ring.data.transform(Matrix.Translation(C) @ Matrix.Rotation(math.radians(23), 4, "Y")); ring.data.update()
    out.append(paint(ring, gold, "gold", 0))
    for sg in (-1, 1):
        k = ell((0, 0, sg * 0.63), 0.06, sub=2)
        k.data.transform(tilt); k.data.update()
        out.append(paint(k, gold, "gold", 0))
    out.append(paint(tube([(0, 0, 0.26), (0.02, 0, 0.34), (0.1, 0, 0.38)], 0.05, 0.04, 8), gold, "gold", 0))
    return out


def pig():
    G = (1.0, 0.60, 0.13)
    parts = [ell((0, 0.08, 0.58), (0.56, 0.66, 0.48)), ell((0, -0.48, 0.68), (0.40, 0.32, 0.37))]
    for x in (-0.29, 0.29):
        for y in (-0.28, 0.42):
            parts.append(cone((x, y, 0.13), 0.14, 0.17, 0.26, seg=16))
    parts.append(cone((0, -0.82, 0.62), 0.215, 0.19, 0.3, (90, 0, 0), 24, (1.12, 1, 0.9)))
    gold = lambda c, n: mix((0.85, 0.38, 0.05), G, c.z * 1.6)
    out = [paint(clay(parts, 0.032, 5, 3400), gold, "gold", 0.02)]
    D_ = (0.12, 0.04, 0.01)
    snout = cone((0, -0.975, 0.62), 0.205, 0.225, 0.05, (90, 0, 0), 28, (1.12, 1, 0.92))
    out.append(paint(snout, (1.0, 0.68, 0.22), "gold", 0))
    for s in (-1, 1):
        out.append(paint(ell((s * 0.085, -1.0, 0.625), (0.04, 0.012, 0.065), sub=2), D_, "rough", 0))
        # 앞으로 접힌 세모 귀
        ear = clay([cone((0, 0, 0.12), 0.2, 0.05, 0.3, seg=20, scale=(1, 0.42, 1)), ell((0, -0.08, 0.27), (0.085, 0.12, 0.04), (35, 0, 0))], 0.022, 4, 360)
        ear.data.transform(Matrix.Translation((s * 0.27, -0.45, 0.93)) @ Euler((math.radians(28), math.radians(s * 30), math.radians(s * 12))).to_matrix().to_4x4()); ear.data.update()
        out.append(paint(ear, gold, "gold", 0.02))
    curl = [(0.10 * math.sin(i * 0.62), 0.70 + 0.016 * i, 0.72 - 0.10 * math.cos(i * 0.62)) for i in range(15)]
    out.append(paint(tube(curl, 0.04, 0.018, 8), G, "gold", 0))
    out.append(paint(new(bpy.ops.mesh.primitive_cube_add, (0, 0.1, 1.058), (0.18, 0.03, 0.012), size=2), D_, "rough", 0)) # 저금통 구멍
    return turn(out + eyes(0.19, -0.785, 0.86, 0.055), 42)


# ---------- 쥐: 앞은 +Y (게임에서는 -Z). 다리와 꼬리 마디는 따로 움직인다
def rat():
    F, B, P = (0.17, 0.125, 0.10), (0.50, 0.43, 0.36), (0.78, 0.33, 0.30)
    parts = [ell((0, -0.22, 0.46), (0.40, 0.50, 0.38)), ell((0, 0.2, 0.42), (0.31, 0.38, 0.30)), ell((0, 0.6, 0.55), (0.265, 0.30, 0.25)), ell((0, 0.87, 0.48), (0.14, 0.2, 0.125), (-14, 0, 0))]
    for s in (-1, 1):
        parts += [ell((s * 0.31, -0.32, 0.3), (0.14, 0.24, 0.23)), ell((s * 0.13, 0.75, 0.5), (0.11, 0.12, 0.09))]
    o = clay(parts, 0.032, 5, 3600)
    def fur(c, n):
        k = mix(F, B, -n.z * 1.3 - 0.1 + noise.noise(c * 3) * 0.3)
        k = mix(k, (0.30, 0.22, 0.17), noise.noise(Vector((c.x * 14, c.y * 4, c.z * 14))) * 0.9)
        return mix(k, P, (c.y - 0.98) * 12)
    body = [paint(o, fur, "rough", 0.12), paint(ell((0, 1.075, 0.45), (0.055, 0.045, 0.045), sub=2), (0.9, 0.25, 0.27), "glaze", 0)]
    for s in (-1, 1):
        ear = Matrix.Translation((s * 0.21, 0.5, 0.82)) @ Euler((math.radians(-68), 0, math.radians(s * -28))).to_matrix().to_4x4()
        a = lathe([(0.01, -0.01), (0.15, -0.02), (0.205, 0.03), (0.2, 0.05), (0.14, 0.02), (0.01, 0.02)], 20)
        def ec(c, n): return mix(P, F, (math.hypot(c.x, c.y) - 0.15) * 22) if n.z > 0 else F
        for q in (a,):
            paint(q, (lambda c, n: mix(P, F, (math.hypot(c.x, c.y) - 0.155) * 20) if c.z < 0.045 and abs(n.z) > 0.2 else F), "rough", 0.05)
            q.data.transform(ear); q.data.update()
            body.append(q)
        body.append(paint(ell((s * 0.165, 0.78, 0.625), (0.055, 0.05, 0.058), sub=3), (0.01, 0.008, 0.01), "shiny", 0))
        body.append(paint(ell((s * 0.185, 0.805, 0.655), 0.017, sub=1), (1, 1, 1), "shiny", 0))
        for k in range(3): # 수염
            body.append(paint(tube([(s * 0.1, 0.93, 0.45), (s * 0.28, 0.93 - 0.02 * k, 0.47 + (k - 1) * 0.06), (s * 0.44, 0.86, 0.45 + (k - 1) * 0.13)], 0.008, 0.003, 4), (0.8, 0.76, 0.7), "rough", 0))
        body.append(paint(new(bpy.ops.mesh.primitive_cube_add, (s * 0.022, 1.0, 0.36), (0.019, 0.01, 0.035), size=2), (0.92, 0.85, 0.62), "glaze", 0)) # 앞니
    out = {"body": body}
    i = 0
    for s in (-1, 1):
        for y, big in ((0.33, 0), (-0.35, 1)):
            leg = [paint(clay([ell((0, 0, 0.12), (0.06, 0.07, 0.14)), ell((0, 0.07, 0.035), (0.07, 0.13 + 0.06 * big, 0.035))], 0.02, 3, 260), P, "rough", 0.04)]
            for k in (-1, 0, 1):
                leg.append(paint(ell((k * 0.04, 0.19 + 0.06 * big, 0.022), (0.018, 0.05, 0.018), (0, 0, -k * 14), 1), P, "rough", 0))
            out["leg%d" % i] = (leg, (s * 0.22, y, 0.0))
            i += 1
    for k in range(9):
        r0, r1 = 0.075 * (1 - k / 10.5), 0.075 * (1 - (k + 1) / 10.5)
        seg = clay([ell((0, 0, 0), r0, sub=2), cone((0, -0.075, 0), r0, r1, 0.15, (90, 0, 0), 12), ell((0, -0.15, 0), r1, sub=2)], 0.016, 1, 170)
        out["tail%d" % k] = ([paint(seg, lambda c, n: mix(P, (0.55, 0.20, 0.19), 0.5 + 0.5 * math.sin(c.y * 120)), "rough", 0)], (0, -0.68, 0.36) if k == 0 else (0, -0.15, 0))
    return out


def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()


def small(o):
    o.data.transform(Matrix.Scale(S, 4))
    o.data.update()


def save(name, objs):
    pick(objs)
    n = sum(len(p.vertices) - 2 for o in objs if o.type == "MESH" for p in o.data.polygons)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True, export_vertex_color="MATERIAL", export_animations=False, export_texcoords=False)
    print(name, n, "tris")


ALL = [("stone", stone), ("cactus", cactus), ("duck", duck), ("mushroom", mushroom), ("cat", cat), ("clover", clover), ("globe", globe), ("pig", pig), ("rat", rat)]

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    want = sys.argv[1:]
    for name, fn in ALL:
        if want and name not in want:
            continue
        clear()
        r = fn()
        if isinstance(r, list):
            shade(r)
            o = join(r); o.name = name
            small(o)
            save(name, [o])
        else: # 쥐
            objs, last = [], None
            for k, v in r.items():
                parts, at = (v, (0, 0, 0)) if k == "body" else v
                if k == "body":
                    shade(parts)
                o = join(parts); o.name = k
                small(o)
                o.location = Vector(at) * S
                if k.startswith("tail") and last:
                    o.parent = last
                if k.startswith("tail"):
                    last = o
                objs.append(o)
            save(name, objs)
