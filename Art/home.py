"""Aparatos de casa: bombilla de color y aire acondicionado, encendidos y apagados, y receptor del timbre, con
conexión y sin ella. Medidas en centímetros.
Uso: home.py <bulb-on|bulb-off|air-on|air-off|chime-on|chime-off> <alto> <muestras> <salida>"""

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
