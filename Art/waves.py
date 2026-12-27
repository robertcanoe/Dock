"""Fondo de Dock: cintas de luz que cruzan la pantalla. Claro: cielo, hielo y lavanda. Oscuro: azul noche y marino."""

import sys, numpy as np
from PIL import Image

W, H = (int(sys.argv[2]), int(int(sys.argv[2]) * 2.174)) if len(sys.argv) > 2 else (603, 1311)
hexc = lambda h: np.array([int(h[i : i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)
X, Y = np.meshgrid((np.arange(W, dtype=np.float32) + 0.5) / W, (np.arange(H, dtype=np.float32) + 0.5) / W)
T = Y / (H / W)
sm = lambda t: (lambda u: u * u * (3 - 2 * u))(np.clip(t, 0, 1))


def ramp(t, stops):
    out = np.zeros(t.shape + (3,), np.float32) + hexc(stops[0][1])
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        k = sm((t - a) / (b - a))[..., None]
        out = out * (1 - k) + hexc(cb) * k
    return out


def over(img, col, a):
    a = np.clip(a, 0, 1)[..., None]
    return img * (1 - a) + col * a


def ribbon(img, y0, y1, p, w0, w1, body, edge, alpha, glow, shade=0.20, dark=None, peak=0.62, bend=0.0):
    """Cinta que nace a la izquierda y se abre hacia la derecha: canto brillante, cuerpo con volumen y sombra detrás."""
    x = X
    f = y0 - (y0 - y1) * x**p + bend * np.sin(x * np.pi)
    df = -(y0 - y1) * p * np.maximum(x, 1e-3) ** (p - 1) + bend * np.pi * np.cos(x * np.pi)
    d = (Y - f) / np.sqrt(1 + df * df)
    w = w0 + (w1 - w0) * sm(x)
    u = d / w
    px = 1 / W
    shine = np.exp(-(((x - peak) / 0.34) ** 2))  # por dónde pega la luz
    img = over(img, hexc(dark or body[-1][1]) * 0.7, np.exp(np.minimum(d, 0) / 0.075) * (d < 0) * shade)
    inside = np.clip(d / px + 0.5, 0, 1)
    col = ramp(np.clip(u, 0, 1), body)
    fold = 0.5 + 0.5 * np.cos(np.clip(u, 0, 1) * np.pi * 1.15)
    col = col * (0.90 + 0.16 * fold)[..., None]
    img = over(img, col, inside * (1 - sm((u - 0.25) / 0.75)) * alpha)
    img = over(img, hexc(edge), np.exp(-np.maximum(d, 0) / (w * 0.13)) * inside * (0.18 + 0.82 * shine) * glow * 0.62)
    return over(img, hexc(edge), np.exp(-(((d - px) / (1.25 * px * W / 603)) ** 2)) * (0.18 + 0.82 * shine) * glow)


def light():
    img = ramp(
        T * 0.86 + X * 0.14,
        [(0, "#AEDCF8"), (0.20, "#C9E8FB"), (0.42, "#E6F4FE"), (0.62, "#E3E3FC"), (0.82, "#B9B4F7"), (1, "#8078EA")],
    )
    img = over(img, hexc("#F6FBFF"), np.exp(-(((X - 0.22) / 0.5) ** 2 + ((Y - 0.88) / 0.40) ** 2)) * 0.8)
    img = over(img, hexc("#EADCFB"), np.exp(-(((X - 1.02) / 0.42) ** 2 + ((Y - 0.42) / 0.40) ** 2)) * 0.45)
    img = ribbon(
        img,
        1.42,
        0.62,
        1.55,
        0.16,
        0.66,
        [(0, "#D5F3FC"), (0.45, "#CBDFFD"), (1, "#E4DCFC")],
        "#FFFFFF",
        0.80,
        0.95,
        0.10,
        "#8FA6E6",
        0.70,
    )
    img = ribbon(
        img,
        1.50,
        1.02,
        1.9,
        0.20,
        0.40,
        [(0, "#A8E0FB"), (0.5, "#A9BEFB"), (1, "#C3B2F9")],
        "#FFFFFF",
        0.86,
        0.95,
        0.16,
        "#6C7BE0",
        0.60,
    )
    img = ribbon(
        img,
        1.46,
        1.34,
        2.6,
        0.30,
        0.34,
        [(0, "#8CC4FB"), (0.45, "#8C9CF8"), (1, "#9A7FF0")],
        "#EAFBFF",
        0.88,
        0.92,
        0.18,
        "#5B5FD8",
        0.42,
        0.05,
    )
    img = ribbon(
        img,
        1.74,
        1.52,
        1.5,
        0.34,
        0.62,
        [(0, "#6F9BF6"), (0.45, "#6C68EC"), (1, "#6A4BD8")],
        "#CFEFFF",
        0.92,
        0.85,
        0.22,
        "#3E3AB8",
        0.55,
        0.03,
    )
    img = ribbon(
        img,
        2.02,
        1.92,
        1.8,
        0.30,
        0.40,
        [(0, "#6A7DF2"), (0.6, "#5A4AD6"), (1, "#5338C2")],
        "#BFE3FF",
        0.85,
        0.55,
        0.20,
        "#3A2FA8",
        0.35,
    )
    return img


def dark():
    img = ramp(
        T * 0.82 + X * 0.18, [(0, "#0E274C"), (0.18, "#0B1E42"), (0.42, "#091435"), (0.68, "#0A0F3A"), (1, "#040620")]
    )
    img = over(img, hexc("#1C3486"), np.exp(-(((X - 1.0) / 0.46) ** 2 + ((Y - 0.52) / 0.42) ** 2)) * 0.42)
    img = over(img, hexc("#321C74"), np.exp(-(((X - 0.20) / 0.40) ** 2 + ((Y - 1.02) / 0.32) ** 2)) * 0.60)
    img = ribbon(
        img,
        1.42,
        0.62,
        1.55,
        0.16,
        0.66,
        [(0, "#1A55B8"), (0.45, "#132C80"), (1, "#0C1548")],
        "#9AD6FF",
        0.66,
        0.70,
        0.45,
        "#030616",
        0.70,
    )
    img = ribbon(
        img,
        1.50,
        1.02,
        1.9,
        0.20,
        0.40,
        [(0, "#1F74EE"), (0.5, "#1A3CB4"), (1, "#1C1B70")],
        "#A9DEFF",
        0.84,
        0.80,
        0.50,
        "#030618",
        0.60,
    )
    img = ribbon(
        img,
        1.46,
        1.34,
        2.6,
        0.30,
        0.34,
        [(0, "#2A7BFF"), (0.45, "#2340D8"), (1, "#2A1C8C")],
        "#B6E4FF",
        0.88,
        0.80,
        0.50,
        "#04071C",
        0.42,
        0.05,
    )
    img = ribbon(
        img,
        1.74,
        1.52,
        1.5,
        0.34,
        0.62,
        [(0, "#1D58E6"), (0.45, "#1626A0"), (1, "#0D0F52")],
        "#86C6FF",
        0.92,
        0.72,
        0.55,
        "#02040F",
        0.55,
        0.03,
    )
    img = ribbon(
        img,
        2.02,
        1.92,
        1.8,
        0.30,
        0.40,
        [(0, "#1838B8"), (0.6, "#0E1566"), (1, "#080A34")],
        "#6FAEFF",
        0.88,
        0.45,
        0.50,
        "#02030C",
        0.35,
    )
    return img


a = {"light": light, "dark": dark}[sys.argv[1]]()
rng = np.random.default_rng(3)
a = np.clip(a + (rng.random((H, W))[..., None] - 0.5) * 1.6 / 255, 0, 1)
Image.fromarray((a * 255 + 0.5).astype(np.uint8)).save(f"build/waves_{sys.argv[1]}.png")
print(sys.argv[1], W, H)
