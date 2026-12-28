"""Antenas de Starlink: la Estándar y la Mini, sobre su pata plegable; la Mini con un router mesh al lado, y la
rectangular con motor, sobre un mástil. Medidas en centímetros.
Uso: starlink.py <standard|mini|mini-mesh|motorized> <alto> <muestras> <salida>"""

import sys
from studio import *

kind, px, samples, out = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
reset()
face = grain(material("cara", "#FBFCFE", rough=0.46, spec=0.4), 500, 0.03)
shell = grain(material("carcasa", "#EEF1F5", rough=0.42, spec=0.45), 500, 0.03)
seam = material("junta", "#9AA1AD", rough=0.7)
metal = grain(material("pata", "#DDE1E8", rough=0.38, spec=0.5), 500, 0.02)


def corner(cx, cz, r, a0, a1, n=14):
    return [
        (cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cz + r * math.sin(math.radians(a0 + (a1 - a0) * i / n)))
        for i in range(n + 1)
    ]


def dish(width, length, edge, depth, radius, tilt):
    """Panel inclinado con la cara hacia la cámara y el borde de abajo en el suelo. El canto es fino: la electrónica va
    en una caja más gruesa y pequeña, por detrás."""
    inset = width * 0.09
    parts = [
        slab(outline(width, length, radius, n=2.4), 0, edge * 0.62, face, bevel=edge * 0.2, back_bevel=0),
        slab(outline(width - 0.16, length - 0.16, radius - 0.08, n=2.4), edge * 0.55, edge * 0.7, seam),
        slab(outline(width, length, radius, n=2.4), edge * 0.66, edge, shell, bevel=0, back_bevel=edge * 0.16),
        slab(outline(width - 2 * inset, length - 2 * inset, radius + 0.6, n=2.4), edge * 0.9, depth, shell, bevel=0, back_bevel=0.7),
    ]
    rise = math.radians(tilt)
    g = group(parts, rot=(tilt - 90, 0, 0))
    g.location = (0, 0, length / 2 * math.sin(rise) + edge * math.cos(rise))
    return g, rise


def kickstand(width, bar, reach, thick, hinge, foot):
    """Pata en forma de U: va de la bisagra, en la parte de atrás del panel, al suelo. Puntos (y, z)."""
    lean = math.atan2(foot[0] - hinge[0], hinge[1] - foot[1])
    h, o, i = reach, 2.6, 1.4
    pts = [(-width / 2, h)] + corner(-width / 2 + o, o, o, 180, 270) + corner(width / 2 - o, o, o, 270, 360)
    pts += [(width / 2, h), (width / 2 - bar, h)]
    pts += corner(width / 2 - bar - i, bar + i, i, 0, -90) + corner(-width / 2 + bar + i, bar + i, i, 270, 180)
    pts += [(-width / 2 + bar, h)]
    leg = slab(pts, -thick / 2, thick / 2, metal, bevel=0.22, seg=4)
    g = group([leg], loc=(0, foot[0], foot[1]), rot=(math.degrees(lean), 0, 0))
    return g


def router(at, scale):
    """Router pequeño de Starlink: una placa de pie, algo echada hacia atrás, con un aro en el centro y un pie doblado."""
    plate = [
        slab(outline(7.85, 11.85, 0.75, n=2.4), 0, 0.8, face, bevel=0.16, back_bevel=0),
        slab(outline(7.7, 11.7, 0.7, n=2.4), 0.75, 0.9, seam),
        slab(outline(7.85, 11.85, 0.75, n=2.4), 0.86, 1.35, shell, bevel=0, back_bevel=0.2),
    ]
    mark = material("aro", "#B4BAC5", rough=0.6)
    for outer, inner in ((1.08, 1.0), (0.62, 0.55), (0.12, 0)):
        ring = lathe([(outer, -0.012), (inner, -0.012)], mark, seg=80)
        plate.append(ring)
    body = group(plate, loc=(0, 0, 6.15), rot=(-11, 0, 0))
    bend = [(0.9, 4.6), (4.75, 0.55), (4.65, 0.12), (4.3, 0), (0.1, 0), (0.1, 0.24), (4.0, 0.26), (0.9, 4.1)]
    foot = slab(bend, -2.7, 2.7, metal, bevel=0.05, seg=2)
    foot.rotation_euler = (0, 0, math.radians(90))
    stand = group([foot])
    e = group([body, stand], loc=(at[0], at[1], 0), scale=scale)
    return e


if kind != "motorized":
    big = kind == "standard"
    width, length, edge, depth, radius = (38.3, 59.4, 1.7, 3.97, 2.4) if big else (25.9, 29.85, 1.25, 3.85, 1.35)
    tilt = 30 if big else 26
    g, rise = dish(width, length, edge, depth, radius, tilt)
    # Bisagra en la parte de arriba de la caja, por detrás. El origen está en el centro de la cara.
    along, back = length * 0.24, depth - 0.3
    hinge = (along * math.cos(rise) + back * math.sin(rise), g.location.z + along * math.sin(rise) - back * math.cos(rise))
    foot = (hinge[0] + hinge[1] * 0.30, 0.05)
    reach = math.hypot(foot[0] - hinge[0], hinge[1] - foot[1])
    span = width * (0.44 if big else 0.5)
    kickstand(span, 2.4 if big else 2.0, reach, 1.0, hinge, foot)
    # Resalte de la bisagra.
    block = slab(outline(span + 2.2, 3.6, 0.9, n=2.4, seg=10), depth - 0.05, depth + 0.7, shell, bevel=0, back_bevel=0.3)
    block.location = (0, 0, along)
    block.parent = g
    size = (74, 50, 14.6) if big else (44, 29, 6.4)
    scale = 1.0 if big else 0.6
    middle = (0, 0)
    if kind == "mini-mesh":
        router((-31.5, 14.5), 1.5)
        size, middle = (76, 40, 6.4), (-14, 9)
else:
    width, length, tilt, top = 30.3, 51.3, 27, 34.0
    steel = grain(material("mástil", "#C9CED7", rough=0.36, spec=0.5), 500, 0.02)
    front = slab(outline(width, length, 3.4, n=2.6), -1.0, 0.6, face, bevel=0.55, back_bevel=0)
    rim = slab(outline(width - 0.3, length - 0.3, 3.3, n=2.6), 0.5, 0.75, seam)
    # Espalda abombada: el contorno del panel, que se va cerrando hacia el mástil.
    rings, verts, faces = 14, [], []
    for i in range(rings + 1):
        t = i / rings
        k = math.cos(t * math.pi / 2) ** 0.8 * 0.86 + 0.14
        verts += [(x * k, 0.7 + 5.4 * math.sin(t * math.pi / 2), z * k) for x, z in outline(width, length, 3.4, n=2.6)]
    n = len(verts) // (rings + 1)
    for i in range(rings):
        faces += [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for j in range(n)]
    me = bpy.data.meshes.new("espalda")
    me.from_pydata(verts, [], faces + [tuple(range(rings * n, (rings + 1) * n))])
    back = bpy.data.objects.new("espalda", me)
    bpy.context.collection.objects.link(back)
    finish(back, shell, 40, weighted=False)
    head = group([front, rim, back], loc=(0, 0, top), rot=(tilt - 90, 0, 0))

    # Mástil, con el cabezal donde está el motor, y base de cuatro patas.
    for profile in ([(0, 1.5), (1.75, 1.5), (1.75, top - 1)], [(0, top - 9), (2.5, top - 9), (2.7, top - 8.6), (2.7, top - 1)]):
        tube = lathe(profile, steel, seg=90)
        tube.rotation_euler = (math.radians(90), 0, 0)
    hub = lathe([(0, 0.6), (3.0, 0.6), (3.0, 3.2), (2.2, 5.6), (1.75, 6.4)], steel, seg=90, angle=50)
    hub.rotation_euler = (math.radians(90), 0, 0)
    for turn in (38, 142, 218, 322):
        leg = slab([(1.5, 0.9), (1.5, 3.6), (8, 2.5), (25, 0.7), (25, 0), (24, 0)], -1.5, 1.5, steel, bevel=0.4, seg=4)
        leg.rotation_euler = (0, 0, math.radians(turn))
    size, scale, middle = (70, 66, 20.5), 1.0, (0, 0)

world(0.10, 0.34, 0.62)
s2 = scale**2
# La principal cae desde arriba a la izquierda y se va apagando por la cara: así no queda blanca del todo.
area((-46 * scale, -20 * scale, 78 * scale), 34 * scale, 26000 * s2, target=(0, 10 * scale, 18 * scale))
area((-80 * scale, -50 * scale, 14 * scale), 40 * scale, (20000 if kind == "mini-mesh" else 9000) * s2)
area((70 * scale, -60 * scale, 40 * scale), 40 * scale, 8000 * s2)
shoot(out, size[0], size[1], px, samples, center=(*middle, size[2]), yaw=-48, pitch=17, lens=130)

# Dónde caen, de 0 a 1 en la imagen, los puntos de los que salen los haces de luz que dibuja la app.
from bpy_extras.object_utils import world_to_camera_view

scene = bpy.context.scene
points = {"cara": g.matrix_world @ Vector((0, 0, 0))} if kind != "motorized" else {"cara": head.matrix_world @ Vector((0, -1, 0))}
if kind == "mini-mesh":
    points["conector"] = g.matrix_world @ Vector((-width / 2, edge, -length * 0.12))
    points["router"] = Vector((-31.5 + 3.9 * 1.5, 14.5 + 1.0, 3.4))
for name, point in points.items():
    x, y, _ = world_to_camera_view(scene, scene.camera, point)
    print(f"ancla {name} {x:.4f} {1 - y:.4f}")
