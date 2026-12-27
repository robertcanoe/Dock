"""iPhone 16 Pro, de espaldas y de frente. Medidas reales en centímetros.
Uso: iphone.py <alto> <muestras> <salida> [acabado]"""

import sys
from studio import *

px = int(sys.argv[1]) if len(sys.argv) > 1 else 460
samples = int(sys.argv[2]) if len(sys.argv) > 2 else 48
out = sys.argv[3] if len(sys.argv) > 3 else f"{ROOT}/final/iphone_test.png"
# Colores de cada acabado: marco, líneas de antena, trasera, isla de cámaras y aros de las lentes.
FINISHES = {
    "azul": ("#4A628F", "#1F2E4E", "#1E345F", "#1A2D54", "#5C75A4"),
    "natural": ("#BDB7AD", "#7E786F", "#A7A198", "#A19B92", "#C2BCB2"),
}
FRAME, ANTENNA, BACK, PLATE, RING = FINISHES[sys.argv[4] if len(sys.argv) > 4 else "azul"]
reset()
W, H, D = 7.15, 14.96, 0.825
R = 1.30
titan = grain(material("titanio", FRAME, metallic=1, rough=0.28, aniso=0.4))
titan_dark = material("antena", ANTENNA, metallic=0.3, rough=0.5)
black = material("cristal negro", "#030304", rough=0.06, spec=0.6)


def body():
    o = [slab(outline(W, H, R), -D / 2, D / 2, titan, bevel=0.20, seg=8)]
    # Botones laterales
    for x, z, h in ((-W / 2, 4.05, 0.95), (-W / 2, 2.55, 1.35), (-W / 2, 0.85, 1.35), (W / 2, 2.15, 2.2)):
        b = slab(outline(0.09, h, 0.04, n=2, seg=6), -0.13, 0.13, titan, bevel=0.02, seg=3)
        b.location.x = x
        b.location.z = z
        o.append(b)
    for x in (-W / 2, W / 2):  # líneas de antena
        for z in (5.9, -5.9):
            b = slab(outline(0.012, 0.075, 0.005, seg=2), -D / 2 + 0.05, D / 2 - 0.05, titan_dark)
            b.location.x = x
            b.location.z = z
            o.append(b)
    return o


def front():
    o = body()
    f = -D / 2
    o.append(slab(outline(W - 0.21, H - 0.21, R - 0.10), f - 0.018, f + 0.05, black, bevel=0.016, seg=3))
    o.append(panel(outline(6.659, 14.478, 1.06, n=2.5), f - 0.0195, screen("screen_iphone", 1.0)))
    return group(o)


def back():
    o = body()
    f = -D / 2
    glass = grain(material("trasera", BACK, rough=0.42, spec=0.45, coat=0.15, coat_rough=0.35), 1400, 0.03)
    o.append(slab(outline(W - 0.21, H - 0.21, R - 0.10), f - 0.018, f + 0.05, glass, bevel=0.016, seg=3))
    # Isla de cámaras (vista desde atrás: arriba a la izquierda)
    plate = material("isla", PLATE, rough=0.16, spec=0.6, coat=0.8, coat_rough=0.06)
    cx, cz, s = -W / 2 + 2.28, H / 2 - 2.30, 3.86
    p = slab(outline(s, s, 1.12), f - 0.20, f, plate, bevel=0.13, seg=8)
    p.location.x = cx
    p.location.z = cz
    o.append(p)
    ring = material("aro", RING, metallic=1, rough=0.20)
    lens = material("lente", "#020306", rough=0.03, spec=1, coat=1, coat_rough=0.02)
    inner = material("interior", "#0B0E16", metallic=0.4, rough=0.22)
    iris = material("iris", "#06070C", rough=0.04, spec=1, coat=1)
    glint = material("reflejo", "#0A1230", metallic=0.6, rough=0.1)

    def cam(dx, dz):
        q = [
            lathe(
                [
                    (0.0, -0.06),
                    (0.80, -0.06),
                    (0.80, -0.20),
                    (0.775, -0.235),
                    (0.72, -0.235),
                    (0.70, -0.215),
                    (0.70, -0.10),
                ],
                ring,
            ),
            lathe([(0, -0.205), (0.70, -0.205)], lens),
            lathe([(0.40, -0.2065), (0.44, -0.2085), (0.48, -0.2065)], inner),
            lathe([(0, -0.212), (0.10, -0.2118), (0.20, -0.2105), (0.275, -0.2075), (0.29, -0.206)], iris),
            lathe([(0.30, -0.2062), (0.325, -0.2072), (0.35, -0.2062)], glint),
        ]
        for u in q:
            u.location = (cx + dx, f - 0.12, cz + dz)
        return q

    for dx, dz in ((-0.88, 0.90), (-0.88, -0.90), (0.92, 0)):
        o += cam(dx, dz)
    flash = material("flash", "#F4EBDD", rough=0.35, emit="#FFF3E0", strength=0.12)
    lidar = material("lidar", "#08080B", rough=0.08, spec=0.8)
    for m, dz in ((flash, 1.28), (lidar, -1.28)):
        r = lathe([(0, 0), (0.285, 0), (0.30, -0.012), (0.315, 0)], ring)
        r.location = (cx + 0.94, f - 0.202, cz + dz)
        d = lathe([(0, -0.008), (0.28, -0.008)], m)
        d.location = r.location
        o += [r, d]
    mic = lathe([(0, 0), (0.045, 0)], lidar)
    mic.location = (cx + 0.05, f - 0.2005, cz - 1.45)
    o.append(mic)
    return group(o)


back().location = (-2.25, 1.35, 0)
front().location = (2.25, 0, 0)
world(0.07, 0.38, 0.95)
area((-26, -46, 30), 34, 9500)
area((34, -38, 8), 26, 3600)
area((0, -10, 40), 30, 3200)
area((-24, 14, 2), 10, 3800, size_y=44)
area((24, 14, 2), 10, 3800, size_y=44)
shoot(out, 12.4, 15.6, px, samples, lens=220)
