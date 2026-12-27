"""iPad mini, o un iPad de 11" si el fichero de salida se llama ipad.png. Medidas reales en centímetros."""

import sys
from studio import *

px = int(sys.argv[1]) if len(sys.argv) > 1 else 460
samples = int(sys.argv[2]) if len(sys.argv) > 2 else 48
out = sys.argv[3] if len(sys.argv) > 3 else f"{ROOT}/final/ipad_test.png"
big = "ipad.png" in out
reset()
W, H, D, R = (
    (17.85, 24.86, 0.61, 1.85) if big else (13.48, 19.54, 0.63, 1.32)
)  # iPad mini: 134,8 x 195,4 x 6,3 mm; pantalla de 8,3"
alu = grain(material("aluminio", "#8E9096", metallic=1, rough=0.33), 1100, 0.05)
black = material("cristal negro", "#040406", rough=0.06, spec=0.6)


def body():
    o = [slab(outline(W, H, R), -D / 2, D / 2, alu, bevel=0.13, seg=7)]
    b = slab(outline(1.75, 0.10, 0.045, n=2, seg=6), -0.15, 0.15, alu, bevel=0.02, seg=3)
    b.location = (W / 2 - 2.1, 0, H / 2 + 0.015)
    o.append(b)  # botón superior
    for x in (-W / 2 + 1.95, -W / 2 + 3.45):
        b = slab(outline(1.15, 0.09, 0.04, n=2, seg=6), -0.13, 0.13, alu, bevel=0.02, seg=3)
        b.location = (x, 0, H / 2 + 0.01)
        o.append(b)
    return o


def front():
    o = body()
    f = -D / 2
    o.append(slab(outline(W - 0.17, H - 0.17, R - 0.08), f - 0.015, f + 0.05, black, bevel=0.013, seg=3))
    o.append(
        panel(
            outline(15.78, 22.71, 0.62, n=2.4) if big else outline(11.593, 17.655, 0.34, n=2.3),
            f - 0.0162,
            screen("screen_ipad", 1.0),
        )
    )
    cam = lathe([(0, 0), (0.13, 0)], material("camara", "#0A0E1C", rough=0.05, spec=1, coat=1))
    cam.location = (0, f - 0.0163, H / 2 - 0.48)
    o.append(cam)
    return group(o)


def back():
    o = body()
    f = -D / 2
    ring = material("aro", "#A7A9AF", metallic=1, rough=0.2)
    lens = material("lente", "#030407", rough=0.03, spec=1, coat=1)
    iris = material("iris", "#0C1430", metallic=0.5, rough=0.12)
    c = (-W / 2 + 1.55, f, H / 2 - 1.55)
    for q in (
        lathe([(0, 0), (0.66, 0), (0.66, -0.09), (0.63, -0.12), (0.585, -0.12), (0.57, -0.10), (0.57, -0.02)], ring),
        lathe([(0, -0.095), (0.57, -0.095)], lens),
        lathe([(0.2, -0.0955), (0.24, -0.097), (0.28, -0.0955)], iris),
    ):
        q.location = c
        o.append(q)
    fl = lathe([(0, -0.004), (0.14, -0.004)], material("flash", "#F3EBDD", rough=0.4))
    fl.location = (c[0] + 1.0, f, c[2])
    o.append(fl)
    return group(o)


dx = 2.4 if big else 1.95
back().location = (-dx, 1.3, 0)
front().location = (dx, 0, 0)
world(0.07, 0.38, 0.95)
area((-34, -60, 40), 44, 16500)
area((44, -50, 10), 34, 6400)
area((0, -12, 52), 40, 5600)
area((-32, 18, 2), 12, 6400, size_y=58)
area((32, 18, 2), 12, 6400, size_y=58)
shoot(out, 23.2, 25.7, px, samples, lens=220) if big else shoot(out, 18.2, 20.3, px, samples, lens=220)
