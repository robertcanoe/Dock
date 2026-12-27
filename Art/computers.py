"""Portátil, PC con Linux o Windows y Raspberry Pi. Uso: computers.py <tipo> <alto> <muestras> <salida>"""

import sys
from studio import *

kind = sys.argv[1]
px = int(sys.argv[2])
samples = int(sys.argv[3])
out = sys.argv[4]
reset()
world(0.08, 0.40, 0.95)
black = material("cristal negro", "#050506", rough=0.07, spec=0.55)


def box(w, h, y0, y1, r, mat, loc=(0, 0, 0), bevel=0.05, seg=4, n=2.3):
    o = slab(outline(w, h, r, n=n, seg=10), y0, y1, mat, bevel=bevel, seg=seg)
    o.location = loc
    return o


def lights(k):
    area((-30 * k, -50 * k, 34 * k), 38 * k, 12000 * k * k)
    area((36 * k, -42 * k, 9 * k), 28 * k, 4600 * k * k)
    area((0, -12 * k, 46 * k), 36 * k, 5200 * k * k)
    area((-30 * k, 16 * k, 4 * k), 12 * k, 5200 * k * k, size_y=50 * k)
    area((30 * k, 16 * k, 4 * k), 12 * k, 5200 * k * k, size_y=50 * k)


if kind == "laptop":
    alu = grain(material("aluminio", "#B9BCC2", metallic=1, rough=0.30), 900, 0.05)
    W, H = 31.2, 20.6
    lid = [
        box(W, H, 0, 0.42, 0.95, alu, bevel=0.10, n=2.5),
        box(W - 0.12, H - 0.12, -0.03, 0.1, 0.90, black, bevel=0.02),
        panel(outline(W - 1.0, H - 1.55, 0.45, n=2.4), -0.0315, screen("screen_laptop", 1.0, rough=0.12, spec=0.18)),
    ]
    lid[2].location.z = 0.28
    g = group(lid, loc=(0, 8.6, H / 2 + 0.75), rot=(-9, 0, 0))
    base = slab(outline(W, 22.1, 0.95, n=2.5), -0.72, 0.72, alu, bevel=0.16, seg=6)
    base.rotation_euler = (math.radians(90), 0, 0)
    base.location = (0, -1.9, 0)
    base.scale.y = 1
    deck = slab(outline(W - 2.6, 10.2, 0.5), 0, 0.03, material("teclado", "#0B0B0D", rough=0.6))
    deck.rotation_euler = (math.radians(90), 0, 0)
    deck.location = (0, 1.2, 0.755)
    notch = slab(
        outline(3.6, 0.55, 0.22, n=2, seg=6),
        -0.02,
        0.3,
        material("muesca", "#6E7177", metallic=0.8, rough=0.4),
        bevel=0.02,
    )
    notch.location = (0, -12.97, 0.60)
    pad = slab(
        outline(12.4, 7.2, 0.5), 0, 0.02, grain(material("trackpad", "#A9ACB2", metallic=1, rough=0.38), 900, 0.03)
    )
    pad.rotation_euler = (math.radians(90), 0, 0)
    pad.location = (0, -8.4, 0.735)
    lights(1.05)
    shoot(out, 35.4, 25.4, px, samples, center=(0, 0, 10.3), pitch=3.2, lens=150)
elif kind in ("pc", "linux"):
    dark = grain(material("plastico", "#1D1F23", rough=0.42, spec=0.5), 500, 0.05)
    steel = grain(material("acero", "#4B4F57", metallic=1, rough=0.32), 700, 0.05)
    W, H = 54, 31.6
    box(W, H, 0, 1.5, 0.7, dark, loc=(-7, 0, 27), bevel=0.18)
    panel(outline(W - 1.1, H - 1.7, 0.25), -0.011, screen("screen_" + kind, 1.0, rough=0.12, spec=0.18)).location = (
        -7,
        0,
        27.35,
    )
    box(W - 6, H - 6, 1.4, 4.2, 3, dark, loc=(-7, 0, 27), bevel=1.0)
    box(6.2, 20, 4.0, 5.6, 1.0, steel, loc=(-7, 0, 11), bevel=0.3)
    foot = slab(outline(25, 17, 1.6, n=2.6), -0.5, 0.5, steel, bevel=0.2)
    foot.rotation_euler = (math.radians(90), 0, 0)
    foot.location = (-7, 2.4, 0.5)
    # Torre
    tx, tw, th = 31, 19, 39
    box(tw, th, -4, 30, 0.9, dark, loc=(tx, 4, th / 2), bevel=0.35, seg=6)
    mesh = material("rejilla", "#0B0C0E", rough=0.55, spec=0.35)
    for i in range(23):
        box(tw - 4.6, 0.55, -0.10, 0.3, 0.25, mesh, loc=(tx, -0.02, 5.2 + i * 1.12), bevel=0.05, seg=2, n=2)
    led = material("led", "#FFFFFF", emit="#FF7A3C" if kind == "linux" else "#53B8FF", strength=2.6)
    box(0.32, 27.5, -0.14, 0.2, 0.15, led, loc=(tx - tw / 2 + 1.15, 0, 18), bevel=0.03, seg=2, n=2)
    b = lathe([(0, -0.12), (0.75, -0.12), (0.85, 0)], steel)
    b.location = (tx, 0, 34.2)
    ring = lathe([(0.92, -0.02), (1.0, -0.10), (1.08, -0.02)], led)
    ring.location = (tx, 0, 34.2)
    lights(2.0)
    shoot(out, 80, 47, px, samples, center=(3.2, 0, 21.6), pitch=3.5, lens=150)
elif kind == "raspberry":
    pcb = material("placa", "#0B6B3A", rough=0.34, spec=0.5, coat=0.35, coat_rough=0.2)
    tin = grain(material("estano", "#C9CCD1", metallic=1, rough=0.26), 500, 0.05)
    hole = material("hueco", "#06070A", rough=0.6)
    chip = material("chip", "#121316", rough=0.45)
    gold = material("oro", "#E8B44C", metallic=1, rough=0.25)
    lid = grain(material("tapa", "#9EA3AB", metallic=1, rough=0.3), 500, 0.05)
    white = material("blanco", "#E9ECEF", rough=0.5)
    blue = material("usb3", "#1C6FE0", rough=0.45)
    flat = lambda o, x, y, z: (
        setattr(o, "rotation_euler", (math.radians(90), 0, 0)),
        setattr(o, "location", (x, y, z)),
    )[0]

    def part(w, d, h, mat, x, y, z=0.08, r=0.05, bev=0.03):
        o = slab(outline(w, d, r, n=2, seg=5), 0, h, mat, bevel=bev, seg=3)
        flat(o, x, y, z)
        return o

    o = slab(outline(8.5, 5.6, 0.32, n=2), -0.08, 0.08, pcb, bevel=0.02)
    flat(o, 0, 0, 0)
    for x in (-3.9, 1.9):
        for y in (-2.45, 2.45):
            flat(lathe([(0.14, 0.006), (0.29, 0.006), (0.31, 0)], gold), x, y, 0.081)
            flat(lathe([(0, 0.004), (0.145, 0.004)], hole), x, y, 0.081)
    part(1.7, 1.7, 0.22, lid, -1.35, 0.15, r=0.12)
    part(1.3, 1.45, 0.12, chip, 0.65, 0.25)
    part(1.0, 1.0, 0.10, chip, 2.15, -0.9)
    part(5.1, 0.52, 0.22, chip, -1.05, 2.42, r=0.03)
    for i in range(20):
        for y in (2.29, 2.55):
            p = slab(outline(0.065, 0.065, 0.01, seg=2), 0, 0.58, gold)
            flat(p, -1.05 - 2.42 + i * 0.254, y, 0.28)
    for y, usb in ((1.75, True), (-0.05, True), (-1.85, False)):
        h = 1.62 if usb else 1.36
        part(1.75, 1.32 if usb else 1.58, h, tin, 3.55, y, r=0.06, bev=0.04)
        for z in (0.52, 1.24) if usb else (0.72,):
            q = slab(outline(1.12 if usb else 1.18, 0.50 if usb else 0.92, 0.05, n=2, seg=4), 0, 0.06, hole)
            q.rotation_euler = (0, 0, math.radians(90))
            q.location = (4.485, y, z + 0.08)
            if usb:
                t = slab(outline(0.98, 0.17, 0.02, n=2, seg=3), 0, 0.09, blue if y > 1 else chip)
                t.rotation_euler = (0, 0, math.radians(90))
                t.location = (4.50, y, z + 0.17)
    for x, w in ((-3.15, 0.9), (-1.75, 0.72), (-0.40, 0.72)):
        part(w, 0.72, 0.32, tin, x, -2.55, r=0.06)
        q = slab(outline(w - 0.2, 0.18, 0.07, n=2, seg=4), -0.02, 0.02, hole)
        q.location = (x, -2.915, 0.24)
    for x, y in ((-2.9, -1.2), (-2.6, 1.35), (1.0, -1.5), (0.2, -1.35), (-0.2, 1.5), (2.4, 0.7)):
        part(0.32, 0.18, 0.09, chip if x < 0 else white, x, y, r=0.02, bev=0.01)
    k = 0.24
    area((-9, -14, 14), 12, 820)
    area((13, -10, 6), 9, 560)
    area((0, 6, 14), 12, 430)
    area((12, 8, 5), 6, 420, size_y=12)
    shoot(out, 10.4, 7.6, px, samples, center=(0.15, 0, 0.45), yaw=33, pitch=36, lens=120)
