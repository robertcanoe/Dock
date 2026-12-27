"""COROS PACE 3 «Ink», con la correa de nylon negra y su ribete rojo. Medidas en centímetros, sobre foto."""

import sys
from studio import *

px = int(sys.argv[1]) if len(sys.argv) > 1 else 460
samples = int(sys.argv[2]) if len(sys.argv) > 2 else 48
out = sys.argv[3] if len(sys.argv) > 3 else f"{ROOT}/final/watch_test.png"
yaw = float(sys.argv[4]) if len(sys.argv) > 4 else 0
pitch = float(sys.argv[5]) if len(sys.argv) > 5 else 0
reset()
poly = grain(material("carcasa", "#202022", rough=0.48, spec=0.45), 260, 0.60, 0.008)
shoulder = grain(material("hombros", "#3A3A3D", rough=0.55, spec=0.38), 420, 0.14, 0.004)
edge = material("canto pulido", "#7C7D82", rough=0.34, spec=0.5)
knob = grain(material("corona", "#232427", rough=0.36, spec=0.55), 600, 0.06, 0.003)
slot = material("ranura", "#08080A", rough=0.6)


def cloth(name, tex, tint, size_u, size_v, bump, dark=0.10, light=1.0, sheen=0.35):
    m = material(name, tint, rough=0.74, spec=0.30, sheen=sheen)
    t = m.node_tree
    b = t.nodes["Principled BSDF"]
    c = t.nodes.new("ShaderNodeTexCoord")
    mp = t.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1 / size_u, 1 / size_v, 1)
    t.links.new(c.outputs["UV"], mp.inputs[0])

    def image(s):
        n = t.nodes.new("ShaderNodeTexImage")
        n.image = bpy.data.images.load(f"{ROOT}/tex/{tex}_{s}.png")
        n.image.colorspace_settings.name = "Non-Color"
        t.links.new(mp.outputs[0], n.inputs[0])
        return n

    mix = t.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    t.links.new(image("c").outputs[0], mix.inputs["Factor"])
    c0 = srgb(tint)[:3]
    mix.inputs[6].default_value = tuple(x * dark for x in c0) + (1,)
    mix.inputs[7].default_value = tuple(min(1, x * light) for x in c0) + (1,)
    t.links.new(mix.outputs[2], b.inputs["Base Color"])
    bp = t.nodes.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = bump
    bp.inputs["Distance"].default_value = 0.02
    t.links.new(image("h").outputs[0], bp.inputs["Height"])
    t.links.new(bp.outputs[0], b.inputs["Normal"])
    return m


stitch = cloth("puntada", "stitch", "#808082", 0.46, 0.56, 1.0, dark=0.004, sheen=0.08)
loop = cloth("velcro", "loop", "#8A8A8D", 0.62, 1.02, 1.0, dark=0.012, sheen=0.08)
red = cloth("ribete rojo", "rib", "#F22C36", 0.62, 0.2, 0.6, dark=0.72, sheen=0.12)
grey = cloth("ribete gris", "rib", "#3E3F43", 0.62, 0.2, 0.7, dark=0.5, sheen=0.15)
label = cloth("costura", "rib", "#3C3C40", 0.9, 0.2, 0.8, dark=0.35, sheen=0.1)

A, B, CY, E = 3.42, 2.6, 2.36, 2.6  # lazo de la correa: superelipse en el plano YZ


def curve(a):
    c, s = math.cos(a), math.sin(a)
    return Vector((0, CY - B * math.copysign(abs(c) ** (2 / E), c), A * math.copysign(abs(s) ** (2 / E), s)))


def path(a):
    p = curve(a)
    t = (curve(a + 1e-3) - curve(a - 1e-3)).normalized()
    n = Vector((0, -t.z, t.y))
    return p, (n if n.dot(p - Vector((0, CY, 0))) > 0 else -n)


def angle_at(z):  # ángulo del lazo a la altura z de la cara delantera
    lo, hi = 0.0, math.pi / 2
    for _ in range(40):
        m = (lo + hi) / 2
        if curve(m).z < abs(z):
            lo = m
        else:
            hi = m
    return math.copysign(lo, z)


def sweep(section, a0, a1, steps, mat, off=0.0):
    v, f, uvs, k = [], [], [], len(section)
    L, last, ls = 0.0, None, []
    for i in range(steps + 1):
        p, n = path(a0 + (a1 - a0) * i / steps)
        L += (p - last).length if last else 0
        last = p
        ls.append(L)
        for x, h in section:
            v.append(p + Vector((x, 0, 0)) + n * (h + off))
    me = bpy.data.meshes.new("correa")
    for i in range(steps):
        for j in range(k):
            q = (j + 1) % k
            f.append((i * k + j, i * k + q, (i + 1) * k + q, (i + 1) * k + j))
            uvs.append(
                ((ls[i], section[j][0]), (ls[i], section[q][0]), (ls[i + 1], section[q][0]), (ls[i + 1], section[j][0]))
            )
    f += [tuple(range(k)), tuple(range(steps * k, steps * k + k))[::-1]]
    uvs += [tuple((0, s[0]) for s in section)] * 2
    me.from_pydata(v, [], f)
    uv = me.uv_layers.new(name="UV")
    for p_, q in zip(me.polygons, uvs):
        for l, c in zip(p_.loop_indices, q):
            uv.data[l].uv = c
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("correa", me)
    bpy.context.collection.objects.link(o)
    return finish(o, mat, 50, weighted=False)


W, T = 2.0, 0.20
sec = outline(W, T, 0.07, n=2, seg=5)
tube = lambda x0, rx, rn: [
    (x0 + rx * math.cos(2 * math.pi * i / 14), rn * math.sin(2 * math.pi * i / 14)) for i in range(14)
]
top, seam, bottom = angle_at(1.6), angle_at(-2.83), angle_at(-1.6)
sweep(sec, top, 2 * math.pi + seam, 300, stitch)
sweep(outline(W - 0.02, T - 0.03, 0.06, n=2, seg=5), 2 * math.pi + seam - 0.004, 2 * math.pi + bottom, 70, loop)
for x, m in ((-1, red), (1, grey)):
    sweep(tube(x * (W / 2 + 0.005), 0.052, 0.125), top, 2 * math.pi + bottom, 340, m)
p, n = path(angle_at(-2.50))
tag = slab(
    outline(1.46, 0.175, 0.02, n=2, seg=4), -0.02, 0.03, label, bevel=0.012, seg=2
)  # costura horizontal sobre el velcro
uv = tag.data.uv_layers.new(name="UV")
for l in tag.data.loops:
    c = tag.data.vertices[l.vertex_index].co
    uv.data[l.index].uv = (c.x, c.z)
tag.location = p + n * (T / 2 + 0.004)
tag.rotation_euler = (math.atan2(n.z, -n.y), 0, 0)

# Caja: labio que rodea el cristal, faldón inclinado y canto
lathe(
    [
        (0, 0.60),
        (1.45, 0.60),
        (1.70, 0.55),
        (1.96, 0.42),
        (2.075, 0.24),
        (2.095, 0.08),
        (2.095, -0.27),
        (2.084, -0.335),
        (2.066, -0.362),
        (2.040, -0.374),
        (1.915, -0.452),
        (1.896, -0.470),
    ],
    poly,
    seg=220,
    angle=24,
)
lathe([(2.068, -0.360), (2.058, -0.373), (2.044, -0.3765), (2.036, -0.374)], edge, seg=220)
lathe(
    [(1.900, -0.464), (1.890, -0.484), (1.872, -0.490), (1.850, -0.485), (1.842, -0.462), (1.842, -0.40)], edge, seg=220
)
glass = screen("dial", 1.0, rough=0.07, spec=0.22)
panel(circle(1.842, 200), -0.463, glass)
# Hombros: abrazan la correa y bajan hacia el brazo
side = [
    (1.073, 1.35),
    (1.073, 2.262),
    (1.345, 2.138),
    (1.40, 1.93),
    (1.445, 1.69),
    (1.56, 1.40),
    (1.72, 1.05),
    (1.30, 1.05),
]
for sx in (-1, 1):
    for sz in (-1, 1):
        o = slab(
            [(sx * x, sz * z) for x, z in (side if sx * sz > 0 else side[::-1])],
            -0.17,
            0.42,
            shoulder,
            bevel=0.035,
            seg=3,
        )
        for v in o.data.vertices:
            v.co.y += (abs(v.co.z) - 1.05) * 0.24  # inclinación uniforme: la cara sigue siendo plana


# Corona con ranuras (2 h) y botón inferior pegado al canto (4 h)
def radial(o, deg, r, y=0.0):
    a = math.radians(deg)
    d = Vector((math.cos(a), 0, math.sin(a)))
    t = Vector((-math.sin(a), 0, math.cos(a)))
    m = Matrix.Identity(4)
    for i in range(3):
        m[i][0] = (0, 1, 0)[i]
        m[i][1] = d[i]
        m[i][2] = t[i]
    m.translation = d * r + Vector((0, y, 0))
    o.matrix_world = m
    return o


def crown(teeth=14):
    prof = [
        (0, 0.262),
        (0.20, 0.262),
        (0.275, 0.250),
        (0.325, 0.220),
        (0.352, 0.180),
        (0.360, 0.172),
        (0.360, 0.168),
        (0.362, 0.06),
        (0.360, 0.052),
        (0.358, 0.046),
        (0.350, 0.01),
        (0.325, -0.02),
        (0.30, -0.03),
        (0.30, -0.25),
    ]
    seg = teeth * 16
    v, f, k = [], [], len(prof)
    for i in range(seg):
        a = 2 * math.pi * i / seg
        u = abs(((i / 16) % 1) - 0.5)
        groove = min(1, max(0, (0.17 - u) / 0.05))
        for j, (r, y) in enumerate(prof):
            rr = r - (0.045 * groove if j in (6, 7) else 0)
            v.append((rr * math.cos(a), y, rr * math.sin(a)))
    for i in range(seg):
        for j in range(k - 1):
            f.append((i * k + j, i * k + j + 1, ((i + 1) % seg) * k + j + 1, ((i + 1) % seg) * k + j))
    me = bpy.data.meshes.new("corona")
    me.from_pydata(v, [], f)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("corona", me)
    bpy.context.collection.objects.link(o)
    return finish(o, knob, 28, weighted=False)


radial(crown(), 28, 2.10, 0.03)
radial(slab(outline(0.62, 0.80, 0.16, n=2.4, seg=10), -0.25, 0.03, poly, bevel=0.03, seg=3), 28, 2.06, 0.03)


def sector(r0, r1, a0, a1, n=26):
    return [
        (r1 * math.cos(math.radians(a0 + (a1 - a0) * i / n)), r1 * math.sin(math.radians(a0 + (a1 - a0) * i / n)))
        for i in range(n + 1)
    ] + [
        (r0 * math.cos(math.radians(a1 - (a1 - a0) * i / n)), r0 * math.sin(math.radians(a1 - (a1 - a0) * i / n)))
        for i in range(n + 1)
    ]


slab(sector(2.02, 2.130, -42.5, -18.8), -0.15, 0.20, poly, bevel=0.03, seg=3)
slab(sector(2.05, 2.172, -40.3, -21), -0.11, 0.16, knob, bevel=0.035, seg=4)

world(0.05, 0.16, 0.62)
area((-10, -18, 14), 14, 1500)
area((14, -16, 5), 12, 640)
area((0, -5, 18), 14, 420)
area((-13, 6, 2), 6, 700, size_y=20)
area((13, 6, 2), 6, 800, size_y=20)
for z, power in ((0, 200), (-15, 330)):
    area((0, -20, z), 7, power).visible_glossy = False  # rellenos que no se reflejan en el cristal
shoot(out, 4.85, 7.15, px, samples, center=(0.10, 0.6, 0), yaw=yaw, pitch=pitch, lens=110)
