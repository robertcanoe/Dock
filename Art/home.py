"""Aparatos de casa: bombilla de color y aire acondicionado, encendidos y apagados, y receptor del timbre y robot
aspirador Dreame D9 Max Gen 2, con conexión y sin ella. Medidas en centímetros.
Uso: home.py <bulb-on|bulb-off|air-on|air-off|chime-on|chime-off|robot-on|robot-off> <alto> <muestras> <salida>"""

import sys
from studio import *

kind, px, samples, out = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
reset()
white = grain(material("plástico blanco", "#F8F9FB", rough=0.36, spec=0.45), 700, 0.02)


def upright(profile, mat, seg=180, angle=30):
    """Pieza torneada con el eje en vertical: el perfil es [(radio, altura)…]."""
    o = lathe(profile, mat, seg=seg, angle=angle)
    o.rotation_euler = (math.radians(90), 0, 0)
    return o


def arc(cx, cz, r, a0, a1, n=24):
    return [
        (cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cz + r * math.sin(math.radians(a0 + (a1 - a0) * i / n)))
        for i in range(n + 1)
    ]


if kind.startswith("bulb"):
    R, CZ, NECK, RN = 3.05, 8.75, 5.70, 2.30
    # Media esfera arriba y, debajo, un estrechamiento suave hasta el cuello.
    taper = [NECK + (CZ - NECK) * i / 30 for i in range(30)]
    globe = [(RN + (R - RN) * math.sin(math.pi / 2 * (z - NECK) / (CZ - NECK)) ** 0.85, z) for z in taper]
    globe += arc(0, CZ, R, 0, 90, 60)
    if kind == "bulb-on":
        # Más blanca en el centro y más cálida hacia el borde, como una bombilla de verdad.
        opal = material("difusor", "#FFF3DC", rough=0.3, spec=0.3)
        t = opal.node_tree
        facing = t.nodes.new("ShaderNodeLayerWeight")
        facing.inputs["Blend"].default_value = 0.42
        ramp = t.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].color = (1, 0.97, 0.90, 1)
        ramp.color_ramp.elements[1].color = (1, 0.70, 0.36, 1)
        t.links.new(facing.outputs["Facing"], ramp.inputs[0])
        t.links.new(ramp.outputs[0], t.nodes["Principled BSDF"].inputs["Emission Color"])
        t.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 1.0
        t.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0, 0, 0, 1)
    else:
        opal = material("difusor", "#FBFBFC", rough=0.30, spec=0.45, coat=0.2, coat_rough=0.14)
    upright(globe, opal, seg=220)
    neck = [(RN - 0.04, NECK), (RN + 0.03, NECK - 0.05), (RN + 0.03, NECK - 0.30)]
    neck += [(1.52 + (RN - 1.50) * (1 - k / 14) ** 1.35, NECK - 0.30 - 2.75 * k / 14) for k in range(1, 15)]
    upright(neck + [(1.46, 2.50), (1.25, 2.42)], white)
    brass = material("casquillo", "#C9CCD2", metallic=1, rough=0.24)
    thread = [(1.25, 2.42)]
    for i in range(6):
        z = 2.30 - i * 0.30
        thread += [(1.21, z + 0.10), (1.31, z), (1.31, z - 0.05), (1.21, z - 0.15)]
    upright(thread + [(1.10, 0.42)], brass, angle=50)
    upright([(1.10, 0.44), (0.62, 0.16), (0.60, 0.14)], material("aislante", "#1B1B1E", rough=0.45))
    upright([(0.60, 0.16), (0.42, 0.02), (0, 0)], brass)
    world(0.10, 0.42, 1.0)
    area((-14, -34, 18), 22, 5200)
    area((20, -28, 6), 16, 2300)
    area((-16, 10, 4), 6, 1000, size_y=22)
    area((16, 10, 4), 6, 1200, size_y=22)
    shoot(out, 7.2, 12.2, px, samples, center=(0, 0, 5.85), pitch=3, lens=140)

elif kind.startswith("air"):
    W, H, D = 80.0, 28.0, 20.0
    # Perfil lateral (fondo, altura): frontal curvo que se mete hacia la salida de aire.
    side = (
        [(0, 0.8), (0.8, 0), (9.0, 0)]
        + [(9.0 + 5.4 * i / 8, 2.6 * (i / 8) ** 1.6) for i in range(1, 9)]
        + arc(9.8, 13.4, 10.2, -62, 0, 14)
        + arc(D - 4.2, H - 4.2, 4.2, 0, 90, 16)
        + [(0.8, H), (0, H - 0.8)]
    )
    body = slab(side, -W / 2, W / 2, white, bevel=1.1, seg=8)
    body.rotation_euler = (0, 0, math.radians(-90))
    if kind == "air-on":
        dark = material("salida de aire", "#1C1E22", rough=0.6)
        outlet = slab(outline(W - 7, 5.0, 1.6, n=2.2, seg=8), -0.2, 0.4, dark, bevel=0.1)
        outlet.location = (0, -15.4, 2.35)
        outlet.rotation_euler = (math.radians(-58), 0, 0)
        flap = slab(outline(W - 7.6, 4.3, 0.8, n=2.2, seg=8), -0.2, 0.2, white, bevel=0.18, seg=4)
        flap.location = (0, -17.35, 1.75)
        flap.rotation_euler = (math.radians(-34), 0, 0)
    else:
        # Cerrada, la lama tapa la salida y sigue la línea del cuerpo.
        flap = slab(outline(W - 5.6, 6.6, 0.8, n=2.2, seg=8), -0.2, 0.8, white, bevel=0.18, seg=4)
        flap.location = (0, -13.35, 2.75)
        flap.rotation_euler = (math.radians(47), 0, 0)
    seam = material("junta", "#A9ADB5", rough=0.6)
    line = slab(outline(W - 2.4, 0.16, 0.06, n=2, seg=4), -0.05, 0.05, seam)
    line.location = (0, -20.02, 9.6)
    if kind == "air-on":
        glow = material("led", "#000000", emit="#7FD4FF", strength=1.2)
        led = slab(outline(3.4, 0.34, 0.16, n=2, seg=6), -0.04, 0.04, glow)
        led.location = (29.5, -20.05, 11.6)
    world(0.10, 0.40, 1.0)
    area((-60, -150, 70), 90, 92000)
    area((95, -100, 10), 60, 20000)
    area((0, -30, 110), 90, 20000)
    area((-75, 30, 10), 26, 16000, size_y=110)
    area((75, 30, 10), 26, 16000, size_y=110)
    shoot(out, 92, 40, px, samples, center=(0, -9, 13.4), yaw=-17, pitch=-9, lens=150)

elif kind.startswith("chime"):
    R, T = 4.0, 2.5
    # Medio perfil de superelipse: canto redondeado de una pieza y frontal casi plano.
    turn = [math.radians(-90 + 180 * k / 90) for k in range(91)]
    shell = [(R * abs(math.cos(t)) ** 0.55, T / 2 * math.copysign(abs(math.sin(t)) ** 0.72, math.sin(t))) for t in turn]
    parts = [lathe(shell, white, seg=220, angle=35)]
    grey = material("serigrafía", "#8D939E", rough=0.5)
    y = -T / 2 - 0.02
    # Símbolo de wifi: un punto y tres arcos.
    parts.append(slab(circle(0.14, 40), y, y + 0.05, grey))
    for r in (0.46, 0.80, 1.14):
        ring = arc(0, 0, r + 0.075, 45, 135) + arc(0, 0, r - 0.075, 135, 45)
        parts.append(slab(ring, y, y + 0.05, grey))
    for p in parts[1:]:
        p.location.z = -0.42
    # Rejilla del altavoz y piloto.
    hole = material("altavoz", "#3A3E46", rough=0.7)
    for i in range(-5, 6):
        for j in range(2):
            h = slab(circle(0.075, 16), y - 0.004, y + 0.05, hole)
            h.location = (i * 0.30 + (0.15 if j else 0), 0, -1.75 - j * 0.27)
            parts.append(h)
    led = slab(circle(0.10, 24), y - 0.01, y + 0.05, material("piloto", "#000000", emit="#41D98B" if kind == "chime-on" else "#FF4A4A", strength=1.3))
    led.location.z = 1.9
    parts.append(led)
    group(parts, rot=(0, 0, 0))
    world(0.10, 0.40, 1.0)
    area((-14, -32, 16), 18, 3300)
    area((20, -24, 2), 14, 1000)
    area((0, -6, 24), 18, 700)
    area((-14, 9, 2), 5, 900, size_y=18)
    area((14, 9, 2), 5, 1100, size_y=18)
    shoot(out, 9.4, 9.4, px, samples, center=(0, 0, 0), yaw=-20, pitch=7, lens=150)

elif kind.startswith("robot"):
    # Dreame D9 Max Gen 2 en negro. El frente es el lado de los botones.
    R, TOP = 17.5, 7.9

    def flat(pts, z0, z1, mat, bevel=0.0, seg=6, at=(0, 0), turn=0):
        """Pieza plana tumbada entre dos alturas, con el canto de arriba redondeado."""
        o = slab(pts, -z1, -z0, mat, bevel=bevel, seg=seg, back_bevel=0)
        o.rotation_euler = (math.radians(-90), 0, math.radians(turn))
        o.location = (at[0], at[1], 0)
        return o

    def mesh(verts, faces, mat, angle=30, at=(0, 0)):
        me = bpy.data.meshes.new("malla")
        me.from_pydata(verts, [], faces)
        o = bpy.data.objects.new("malla", me)
        bpy.context.collection.objects.link(o)
        o.location = (at[0], at[1], 0)
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        return finish(o, mat, angle, weighted=False)

    def sweep(profile, a0, a1, mat, seg=150):
        """Tramo de anillo con el perfil cerrado [(radio, altura)…]. El ángulo cero es el frente."""
        n, verts = len(profile), []
        for i in range(seg + 1):
            a = math.radians(a0 + (a1 - a0) * i / seg)
            verts += [(r * math.sin(a), -r * math.cos(a), z) for r, z in profile]
        faces = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(seg) for j in range(n)]
        return mesh(verts, faces + [tuple(range(n)), tuple(range(seg * n, (seg + 1) * n))], mat)

    def band(r, z0, z1, a0, a1, mat, corner=0.0, seg=96, at=(0, 0)):
        """Franja pegada a una superficie curva, con las esquinas redondeadas."""
        verts, half, mid = [], (z1 - z0) / 2, (z0 + z1) / 2
        for i in range(seg + 1):
            a = a0 + (a1 - a0) * i / seg
            edge = min(a - a0, a1 - a) * math.pi / 180 * r
            h = half if edge >= corner else half - corner + math.sqrt(max(corner**2 - (corner - edge) ** 2, 0))
            x, y = r * math.sin(math.radians(a)), -r * math.cos(math.radians(a))
            verts += [(x, y, mid - h), (x, y, mid + h)]
        return mesh(verts, [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(seg)], mat, at=at)

    def line(points, width, z, mat, closed=False, at=(0, 0)):
        """Trazo fino sobre la tapa que sigue unos puntos."""
        n, verts = len(points), []
        for i, (x, y) in enumerate(points):
            before = points[i - 1] if closed or i else points[i]
            after = points[(i + 1) % n] if closed or i < n - 1 else points[i]
            dx, dy = after[0] - before[0], after[1] - before[1]
            k = width / 2 / math.hypot(dx, dy)
            verts += [(x - dy * k, y + dx * k, z), (x + dy * k, y - dx * k, z)]
        steps = range(n if closed else n - 1)
        return mesh(verts, [(2 * i, 2 * i + 1, 2 * ((i + 1) % n) + 1, 2 * ((i + 1) % n)) for i in steps], mat, at=at)

    shell = grain(material("tapa", "#2B2C2F", rough=0.42, spec=0.5), 420, 0.05, 0.004)
    wall = grain(material("costado", "#2F3033", rough=0.38, spec=0.5), 420, 0.03, 0.004)
    tower = grain(material("torreta", "#37383B", rough=0.40, spec=0.5), 420, 0.03, 0.004)
    black = material("hueco", "#040405", rough=1.0, spec=0.0)
    glass = material("cristal", "#060608", rough=0.10, spec=0.6)

    # Costado: la mitad de delante es más gruesa que la de atrás y se juntan en los lados.
    def ring(outer, lip, inner):
        side = [(inner - 0.8, 1.2), (outer - 0.75, 1.2), (outer - 0.25, 2.3), (outer, 2.55), (outer, TOP - 1.0)]
        return side + arc(outer - 0.5, TOP + lip - 0.5, 0.5, 0, 90, 10) + [(inner, TOP + lip - 0.06), (inner, TOP - 0.7), (inner - 0.8, TOP - 0.7)]

    sweep(ring(R, 0.16, 16.72), -89.6, 89.6, wall)
    sweep(ring(R - 0.12, 0.06, 16.86), 90.4, 269.6, wall)
    band(R + 0.012, 2.47, 2.55, -89, 89, black, seg=180)
    # Tapa, con la raya que la parte en dos y el hueco que la separa del costado.
    upright([(16.9, TOP - 0.5), (16.2, TOP - 0.5)], black, seg=260)
    upright([(16.34, TOP - 0.5), (16.34, TOP - 0.1), (16.24, TOP), (0, TOP)], shell, seg=260)
    curve = [(-11.5 - 2.1 * i / 16, -3.9 + 1.2 * (0.5 - 0.5 * math.cos(math.pi * i / 16))) for i in range(17)]
    left = [(-4.6, -3.9)] + curve + [(-16.2, -2.7)]
    glint = material("canto", "#5C5E63", rough=0.5)
    for side in (left, [(-x, y) for x, y in left]):
        line([(x, y - 0.07) for x, y in side], 0.05, TOP + 0.005, glint)
        line(side, 0.11, TOP + 0.007, black)

    # Torreta del láser: pie, hueco con el tambor dentro y tapa de esquinas redondeadas.
    y = -4.1
    for radius, z, mat in ((4.84, 0.005, glint), (4.74, 0.008, black)):
        recess = upright([(radius, TOP + z), (0, TOP + z)], mat, seg=160)
        recess.location = (0, y, 0)
    flat(outline(8.4, 8.1, 3.6, n=2.3), TOP, TOP + 0.3, tower, bevel=0.14, at=(0, y))
    drum = upright([(3.62, TOP + 0.2), (3.62, TOP + 1.6)], material("tambor", "#B9BCC2", metallic=1, rough=0.34), seg=120)
    drum.location = (0, y, 0)
    band(3.65, TOP + 0.5, TOP + 0.92, 0, 21, black, corner=0.15, at=(0, y))
    for x in (-1, 1):
        for d in (-1, 1):
            flat(outline(0.9, 0.55, 0.25, n=2.2, seg=8), TOP + 0.25, TOP + 1.6, tower, at=(x * 3.2, y + d * 3.0), turn=x * d * -42)
    flat(outline(8.1, 7.8, 3.5, n=2.4), TOP + 1.3, TOP + 2.05, tower, bevel=0.24, seg=8, at=(0, y))

    # Botones de volver a la base y de encendido, del revés, como el nombre: se leen desde el otro lado.
    on = kind == "robot-on"
    icon = material("icono", "#000000", emit="#CFEBFF", strength=1.6) if on else material("icono apagado", "#6E7278", rough=0.5)
    y = -12.0
    flat(outline(5.2, 2.0, 1.0, n=2, seg=16), TOP - 0.01, TOP + 0.006, black, at=(0, y))
    flat(outline(5.06, 1.86, 0.93, n=2, seg=16), TOP - 0.01, TOP + 0.014, shell, at=(0, y))
    house = [(-0.26, 0.24), (0.26, 0.24), (0.26, -0.1), (0.42, -0.1), (0, -0.4), (-0.42, -0.1), (-0.26, -0.1)]
    line(house, 0.075, TOP + 0.022, icon, closed=True, at=(-1.3, y))
    line([(x, z) for x, z in arc(0, 0, 0.34, -55, 235, 30)], 0.08, TOP + 0.022, icon, at=(1.33, y))
    line([(0, 0.02), (0, -0.42)], 0.08, TOP + 0.022, icon, at=(1.33, y))
    name = lettering("DREAME", 3.6, material("nombre", "#A9ACB2", rough=0.5))
    name.location = (0, 11.6, TOP + 0.01)
    name.rotation_euler = (0, 0, math.radians(180))

    # Ventana del sensor de delante, con su marco.
    band(R + 0.012, 3.62, 5.78, -10.3, 10.3, material("marco", "#46484C", rough=0.4), corner=1.08)
    band(R + 0.03, 3.76, 5.64, -9.8, 9.8, glass, corner=0.94)

    # Cepillo lateral: tres brazos con sus cerdas.
    rubber = material("goma", "#3C3D40", rough=0.6)
    bristle = material("cerdas", "#8B8D92", rough=0.6)
    for k in range(3):
        a = math.radians(170 + 120 * k)
        for i in range(-3, 4):
            b = a + math.radians(i * 2.1)
            line([(r * math.cos(b), r * math.sin(b)) for r in (3.6, 6.9 - abs(i) * 0.12)], 0.09, 0.35 + 0.02 * i, bristle, at=(-11, -9.5))
        arm = flat(outline(3.6, 0.62, 0.28, n=2, seg=8), 0.35, 0.85, rubber, bevel=0.12, seg=3, at=(-11 + 2.6 * math.cos(a), -9.5 + 2.6 * math.sin(a)))
        arm.rotation_euler.z = a
    world(0.12, 0.42, 0.80)
    # La principal se refleja en la tapa, arriba a la izquierda, y se va apagando hacia la derecha.
    area((2, 96, 66), 36, 36000)
    area((-95, -30, 45), 34, 46000, size_y=70)
    area((95, 0, 34), 30, 42000, size_y=70)
    area((-20, -100, 58), 34, 40000)
    shoot(out, 40, 28, px, samples, center=(0, 0, 3.1), yaw=-15, pitch=32, lens=150)
