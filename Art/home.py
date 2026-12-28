"""Aparatos de casa: bombilla de color y aire acondicionado, encendidos y apagados, y receptor del timbre y robot
aspirador, con conexión y sin ella. Medidas en centímetros.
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
    R, TOP = 17.5, 9.7

    def disc(x, y, profile, mat, seg=120, angle=30):
        """Pieza torneada con el eje en vertical, en un punto de la tapa."""
        o = upright(profile, mat, seg=seg, angle=angle)
        o.location = (x, y, 0)
        return o

    def band(r, z0, z1, a0, a1, mat, corner=0.0, seg=96):
        """Franja pegada al costado entre dos ángulos, con las esquinas redondeadas. El cero es el frente."""
        verts, half, mid = [], (z1 - z0) / 2, (z0 + z1) / 2
        for i in range(seg + 1):
            a = a0 + (a1 - a0) * i / seg
            edge = min(a - a0, a1 - a) * math.pi / 180 * r
            h = half if edge >= corner else half - corner + math.sqrt(corner**2 - (corner - edge) ** 2)
            x, y = r * math.sin(math.radians(a)), -r * math.cos(math.radians(a))
            verts += [(x, y, mid - h), (x, y, mid + h)]
        me = bpy.data.meshes.new("franja")
        me.from_pydata(verts, [], [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(seg)])
        o = bpy.data.objects.new("franja", me)
        bpy.context.collection.objects.link(o)
        return finish(o, mat, weighted=False)

    shell = grain(material("carcasa", "#F6F7F9", rough=0.30, spec=0.5, coat=0.25, coat_rough=0.12), 500, 0.012)
    seam = material("junta", "#9AA0AA", rough=0.6)
    black = material("cristal", "#0B0D12", rough=0.08, spec=0.6, coat=0.6)
    silver = material("aro", "#D3D7DE", metallic=1, rough=0.22)
    # Faldón, costado y tapa, con la ranura que la separa del borde.
    upright([(14.6, 0.9), (16.3, 1.0), (17.0, 1.5), (17.3, 2.35)], material("faldón", "#3B3F47", rough=0.5), seg=260)
    side = [(17.25, 2.3), (17.46, 2.5), (R, 3.1), (R, 8.1)] + arc(R - 1.55, TOP - 1.55, 1.55, 6, 88, 14)
    upright(side + [(15.66, TOP), (15.62, TOP - 0.22)], shell, seg=260, angle=24)
    upright([(15.64, TOP - 0.16), (15.40, TOP - 0.16)], seam, seg=260)
    upright([(15.42, TOP - 0.18), (15.36, TOP), (15.2, TOP + 0.04), (9.5, TOP + 0.1), (0, TOP + 0.1)], shell, seg=260)
    # Parachoques: media vuelta por delante. Y la ventana de la cámara.
    band(R + 0.015, 7.72, 7.82, -96, 96, seam, seg=180)
    for a in (-96, 96):
        band(R + 0.015, 2.5, 7.82, a - 0.18, a + 0.18, seam, seg=2)
    band(R + 0.03, 3.5, 6.7, -27, 27, black, corner=1.3)
    lens = material("lente", "#16264A", rough=0.05, spec=0.9, coat=1.0)
    for a, r in ((0, 0.82), (-14, 0.5), (14, 0.5)):
        for radius, depth, mat in ((r + 0.16, 0.06, silver if a == 0 else seam), (r, 0.10, lens)):
            o = slab(circle(radius, 48), -depth, 0, mat, bevel=0.03, seg=2)
            o.location = (R * math.sin(math.radians(a)), -R * math.cos(math.radians(a)), 5.1)
            o.rotation_euler = (0, 0, math.radians(a))
    # Torreta del láser, hacia atrás.
    y = 4.6
    disc(0, y, [(5.25, TOP), (5.2, TOP + 0.35), (5.05, TOP + 0.5), (4.5, TOP + 0.52)], shell)
    disc(0, y, [(4.46, TOP + 0.4), (4.46, TOP + 1.75)], black)
    for i in range(12):
        a = 2 * math.pi * i / 12
        rib = slab(outline(0.34, 1.3, 0.1, n=2, seg=4), -0.05, 0.05, shell)
        rib.location = (4.5 * math.sin(a), y - 4.5 * math.cos(a), TOP + 1.1)
        rib.rotation_euler = (0, 0, a)
    disc(0, y, [(4.4, TOP + 1.72), (4.86, TOP + 1.74), (4.86, TOP + 1.98), (4.6, TOP + 2.0)], silver)
    disc(0, y, [(4.6, TOP + 1.98), (4.74, TOP + 2.04)] + arc(4.24, TOP + 2.14, 0.5, 0, 88, 10) + [(0, TOP + 2.74)], shell)
    # Botones: el del centro lleva un aro de luz.
    on = kind == "robot-on"
    ring = material("piloto", "#000000", emit="#58B7FF", strength=1.5) if on else material("piloto apagado", "#B4B9C2", rough=0.5)
    y, z = -7.0, TOP + 0.1
    disc(0, y, [(1.62, z), (1.62, z + 0.07), (1.26, z + 0.07), (1.26, z)], ring, seg=80)
    disc(0, y, [(1.2, z), (1.16, z + 0.1), (0, z + 0.13)], shell, seg=80)
    for x in (-3.9, 3.9):
        disc(x, y, [(1.08, z), (1.08, z + 0.05), (0.92, z + 0.05), (0.92, z)], seam, seg=64)
        disc(x, y, [(0.93, z), (0.88, z + 0.08), (0, z + 0.1)], shell, seg=64)
    world(0.10, 0.36, 0.62)
    area((-75, -70, 80), 55, 21000)
    area((75, -80, 25), 45, 8000)
    area((-20, 70, 70), 50, 9000)
    area((-60, 30, 10), 18, 6000, size_y=70)
    area((60, 30, 10), 18, 7000, size_y=70)
    shoot(out, 39.5, 32, px, samples, center=(0, 0, 5.4), yaw=-22, pitch=37, lens=150, exposure=0.3)
