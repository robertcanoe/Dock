"""COROS PACE 3 con la correa de nylon negra. Medidas reales en centímetros."""

import sys
from studio import *

px = int(sys.argv[1]) if len(sys.argv) > 1 else 460
samples = int(sys.argv[2]) if len(sys.argv) > 2 else 48
out = sys.argv[3] if len(sys.argv) > 3 else f"{ROOT}/final/watch_test.png"
yaw = float(sys.argv[4]) if len(sys.argv) > 4 else -27
pitch = float(sys.argv[5]) if len(sys.argv) > 5 else 13
reset()  # PACE 3: caja de 41,9 x 11,7 mm, pantalla de 1,2", correa de 22 mm
poly = grain(material("polimero", "#161719", rough=0.46, spec=0.45), 700, 0.07, 0.003)
gloss = material("cristal", "#030405", rough=0.05, spec=0.6)
metal = material("corona", "#3A3C40", metallic=1, rough=0.30)
pin = material("pasador", "#8A8D92", metallic=1, rough=0.25)


def nylon(name, tint, su=1.0, sv=1.0, bump=0.9):
    m = material(name, tint, rough=0.82, spec=0.28, sheen=0.55)
    t = m.node_tree
    b = t.nodes["Principled BSDF"]
    c = t.nodes.new("ShaderNodeTexCoord")
    mp = t.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (su, sv, 1)
    t.links.new(c.outputs["UV"], mp.inputs[0])

    def tex(f):
        n = t.nodes.new("ShaderNodeTexImage")
        n.image = bpy.data.images.load(f"{ROOT}/tex/{f}.png")
        n.image.colorspace_settings.name = "Non-Color"
        t.links.new(mp.outputs[0], n.inputs[0])
        return n

    h, k = tex("weave_h"), tex("weave_c")
    mix = t.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    r = t.nodes.new("ShaderNodeMapRange")
    r.inputs["From Min"].default_value = 0.35
    r.inputs["From Max"].default_value = 1
    t.links.new(k.outputs[0], r.inputs[0])
    t.links.new(r.outputs[0], mix.inputs["Factor"])
    c0 = srgb(tint)
    mix.inputs[6].default_value = tuple(x * 0.22 for x in c0[:3]) + (1,)
    mix.inputs[7].default_value = tuple(min(1, x * 1.55) for x in c0[:3]) + (1,)
    t.links.new(mix.outputs[2], b.inputs["Base Color"])
    bp = t.nodes.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = bump
    bp.inputs["Distance"].default_value = 0.022
    t.links.new(h.outputs[0], bp.inputs["Height"])
    t.links.new(bp.outputs[0], b.inputs["Normal"])
    return m


band = nylon("nylon", "#242529")
edge = nylon("ribete", "#1D1E22", su=1.6, sv=0.5, bump=1.0)

A, B, CY, E = 2.86, 2.55, 2.30, 2.45  # lazo de la correa: superelipse en el plano YZ


def path(a, off=0.0):
    c, s = math.cos(a), math.sin(a)
    p = Vector((0, CY - B * math.copysign(abs(c) ** (2 / E), c), A * math.copysign(abs(s) ** (2 / E), s)))
    e = 1e-3
    q = lambda x: Vector(
        (
            0,
            CY - B * math.copysign(abs(math.cos(x)) ** (2 / E), math.cos(x)),
            A * math.copysign(abs(math.sin(x)) ** (2 / E), math.sin(x)),
        )
    )
    t = (q(a + e) - q(a - e)).normalized()
    n = Vector((0, -t.z, t.y))
    n = n if n.dot(p - Vector((0, CY, 0))) > 0 else -n
    return p + n * off, t, n


def sweep(section, a0, a1, steps, mat, uvw, name, off=0.0, taper=None):
    """Barre una sección [(x, n)…] a lo largo del lazo, con UV en centímetros."""
    v, f, uvs = [], [], []
    k = len(section)
    L = 0.0
    last = None
    ls = []
    per = [0.0]
    for i in range(1, k + 1):
        per.append(per[-1] + math.dist(section[i % k], section[i - 1]))
    for i in range(steps + 1):
        a = a0 + (a1 - a0) * i / steps
        p, t, n = path(a, off)
        L += (p - last).length if last else 0
        last = p
        ls.append(L)
        w = taper(i / steps) if taper else 1.0
        for x, h in section:
            v.append(p + Vector((x * w, 0, 0)) + n * h)
    me = bpy.data.meshes.new(name)
    for i in range(steps):
        for j in range(k):
            f.append((i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j))
            uvs.append([(ls[i], per[j]), (ls[i], per[j + 1]), (ls[i + 1], per[j + 1]), (ls[i + 1], per[j])])
    me.from_pydata(v, [], f)
    uv = me.uv_layers.new(name="UV")
    for p_, q in zip(me.polygons, uvs):
        for l, c in zip(p_.loop_indices, q):
            uv.data[l].uv = (c[0] / uvw, c[1] / uvw)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return finish(o, mat, 50, weighted=False)


W, T = 2.14, 0.17
sec = [(x, z) for x, z in outline(W, T, 0.06, n=2, seg=5)]
tube = lambda x0, rx, rn: [
    (x0 + rx * math.cos(2 * math.pi * i / 14), rn * math.sin(2 * math.pi * i / 14)) for i in range(14)
]
g0 = math.radians(49)  # donde la correa sale de las asas
sweep(sec, g0, 2 * math.pi - g0, 320, band, 0.95, "correa")
for sx in (-1, 1):
    sweep(tube(sx * (W / 2 - 0.035), 0.075, 0.118), g0, 2 * math.pi - g0, 320, edge, 0.55, "ribete")


# Vuelta de la correa sobre el pasador y costura
def knuckle(sign):
    p, t, n = path(sign * g0)
    c = p + t * (-sign) * 0.02
    r = 0.215
    seg = 40
    v, f = [], []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        for x in [-W / 2 - 0.03 + (W + 0.06) * j / 24 for j in range(25)]:
            e = min(1.0, (W / 2 + 0.03 - abs(x)) / 0.09)
            v.append(
                (
                    x,
                    c.y + (r * (0.72 + 0.28 * math.sqrt(max(0, 1 - (1 - e) ** 2)))) * math.cos(a),
                    c.z + (r * (0.72 + 0.28 * math.sqrt(max(0, 1 - (1 - e) ** 2)))) * math.sin(a),
                )
            )
    me = bpy.data.meshes.new("vuelta")
    k = 25
    for i in range(seg):
        for j in range(k - 1):
            f.append((i * k + j, i * k + j + 1, ((i + 1) % seg) * k + j + 1, ((i + 1) % seg) * k + j))
    me.from_pydata(v, [], f)
    uv = me.uv_layers.new(name="UV")
    for q in me.polygons:
        for l in q.loop_indices:
            vi = me.loops[l].vertex_index
            i, j = divmod(vi, k)
            i = seg if (i == 0 and q.index >= (seg - 1) * (k - 1)) else i
            uv.data[l].uv = (i / seg * 2 * math.pi * r / 0.95, j / 24 * W / 0.95)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("vuelta", me)
    bpy.context.collection.objects.link(o)
    finish(o, band, 50, weighted=False)


knuckle(1)
knuckle(-1)

# Caja, cristal y pantalla
lathe(
    [
        (0, 0.60),
        (1.45, 0.60),
        (1.60, 0.575),
        (1.76, 0.50),
        (1.94, 0.41),
        (2.055, 0.28),
        (2.095, 0.12),
        (2.095, -0.13),
        (2.08, -0.235),
        (2.035, -0.335),
        (1.965, -0.40),
        (1.90, -0.425),
        (1.835, -0.428),
        (1.805, -0.41),
        (1.80, -0.36),
    ],
    poly,
)
lathe([(0, -0.424), (1.70, -0.424), (1.765, -0.418), (1.80, -0.40), (1.80, -0.36)], gloss)
panel(circle(1.525), -0.4250, screen("screen_watch", 0.95, rough=0.10, spec=0.35))


# Asas
def spline(p, k=8):
    n = len(p)
    out = []
    for i in range(n):
        a, b, c, d = (p[(i + j - 1) % n] for j in range(4))
        for u in (j / k for j in range(k)):
            out.append(
                tuple(
                    0.5
                    * (
                        (2 * b[m])
                        + (-a[m] + c[m]) * u
                        + (2 * a[m] - 5 * b[m] + 4 * c[m] - d[m]) * u * u
                        + (-a[m] + 3 * b[m] - 3 * c[m] + d[m]) * u**3
                    )
                    for m in (0, 1)
                )
            )
    return out


for sx in (-1, 1):
    for sz in (-1, 1):
        pts = spline(
            [
                (1.40, -0.10),
                (1.72, -0.20),
                (1.98, -0.13),
                (2.20, 0.06),
                (2.37, 0.30),
                (2.45, 0.50),
                (2.40, 0.66),
                (2.26, 0.70),
                (2.08, 0.62),
                (1.80, 0.50),
                (1.45, 0.44),
            ]
        )
        o = slab([(y, z) for z, y in pts][::1], -0.17, 0.17, poly, bevel=0.055, seg=4)  # perfil (y, z) extruido
        o.matrix_world = Matrix(((0, 1, 0, sx * 1.27), (1, 0, 0, 0), (0, 0, sz, 0), (0, 0, 0, 1)))
        s = lathe([(0, 0), (0.07, 0), (0.078, 0.01)], pin, seg=24)
        s.matrix_world = (
            Matrix.Translation((sx * 1.445, 0.46, sz * 2.20)) @ Euler((0, 0, math.radians(90))).to_matrix().to_4x4()
        )


# Dial digital (2 h) y botón de volver (4 h)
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


def dial(teeth=44):
    prof = [(0, 0.30), (0.20, 0.30), (0.255, 0.285), (0.275, 0.255), (0.275, 0.07), (0.25, 0.045), (0.25, -0.15)]
    seg = teeth * 6
    v, f = [], []
    k = len(prof)
    for i in range(seg):
        a = 2 * math.pi * i / seg
        w = 0.5 + 0.5 * math.cos(a * teeth)
        for j, (r, y) in enumerate(prof):
            rr = r - (0.016 * (1 - w) if j in (3, 4) else 0.006 * (1 - w) if j == 2 else 0)
            v.append((rr * math.cos(a), y, rr * math.sin(a)))
    for i in range(seg):
        for j in range(k - 1):
            f.append((i * k + j, i * k + j + 1, ((i + 1) % seg) * k + j + 1, ((i + 1) % seg) * k + j))
    me = bpy.data.meshes.new("dial")
    me.from_pydata(v, [], f)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("dial", me)
    bpy.context.collection.objects.link(o)
    return finish(o, metal, 40, weighted=False)


radial(dial(), 27, 2.00)
radial(slab(outline(0.30, 0.86, 0.14, n=2.2, seg=12), -0.05, 0.085, metal, bevel=0.03, seg=4), -27, 2.07)
radial(slab(outline(0.58, 0.72, 0.16, n=2.4, seg=10), -0.2, 0.015, poly, bevel=0.03, seg=3), 27, 2.045)

world(0.09, 0.40, 0.95)
area((-9, -17, 13), 13, 1500)
area((15, -13, 3), 11, 620)
area((0, -3, 18), 14, 900)
area((-12, 9, 3), 6, 900, size_y=18)
area((13, 8, 2), 6, 900, size_y=18)
area((0, -16, -10), 12, 260)
shoot(out, 6.9, 6.6, px, samples, center=(-0.02, 1.35, 0.02), yaw=yaw, pitch=pitch, lens=150)
