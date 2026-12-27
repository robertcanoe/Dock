"""Fondos de pantalla originales para las pantallas de los renders."""

import sys, numpy as np
from PIL import Image

rng = np.random.default_rng(11)
hexc = lambda h: np.array([int(h[i : i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)


def noise(w, h, fx, fy, seed):
    r = np.random.default_rng(seed)
    gx, gy = int(fx) + 2, int(fy) + 2
    g = r.random((gy, gx), dtype=np.float32)
    x = np.linspace(0, fx, w, dtype=np.float32)
    y = np.linspace(0, fy, h, dtype=np.float32)
    xi = x.astype(int)
    yi = y.astype(int)
    xf = x - xi
    yf = y - yi
    xf = xf * xf * xf * (xf * (xf * 6 - 15) + 10)
    yf = yf * yf * yf * (yf * (yf * 6 - 15) + 10)
    a = g[yi][:, xi]
    b = g[yi][:, xi + 1]
    c = g[yi + 1][:, xi]
    d = g[yi + 1][:, xi + 1]
    return (a * (1 - xf) + b * xf) * (1 - yf[:, None]) + (c * (1 - xf) + d * xf) * yf[:, None]


def ramp(t, stops):
    t = np.clip(t, 0, 1)
    out = np.zeros(t.shape + (3,), np.float32) + hexc(stops[0][1])
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        k = np.clip((t - a) / (b - a), 0, 1)
        k = k * k * (3 - 2 * k)
        out = out * (1 - k[..., None]) + hexc(cb) * k[..., None]
    return out


def silk(w, h, stops, seed, twist=1.0, edges=5.2, freq=2.1):
    """Telas de luz: líneas de nivel de un campo deformado, con pliegues brillantes."""
    X, Y = np.meshgrid(np.linspace(0, 1, w, dtype=np.float32), np.linspace(0, h / w, h, dtype=np.float32))
    n = noise(w, h, freq, freq * h / w, seed) * 0.62 + noise(
        w, h, freq * 2.05, freq * 2.05 * h / w, seed + 1
    ) * 0.18 * (freq / 2.1)
    f = X * 0.55 + Y * 0.62 * twist + n * 1.35
    s = np.sin(f * edges)
    fold = (1 - np.abs(s)) ** 5
    img = ramp((s * 0.5 + 0.5) * 0.62 + Y / (h / w) * 0.38, stops)
    img = img * (0.80 + 0.34 * (np.cos(f * edges) * 0.5 + 0.5))[..., None] + fold[..., None] * np.array(
        [0.34, 0.30, 0.36], np.float32
    )
    return img


def mountains(w, h):
    Y = np.linspace(0, 1, h, dtype=np.float32)[:, None] * np.ones((1, w), np.float32)
    X = np.linspace(0, 1, w, dtype=np.float32)[None, :]
    img = ramp(Y * 1.45, [(0, "#3B3A73"), (0.35, "#8E5A93"), (0.62, "#F08A6B"), (0.85, "#FFC98A"), (1, "#FFE0AE")])
    d = np.hypot((X - 0.64) * w / h, Y - 0.44)
    img = img + np.exp(-((d / 0.16) ** 2))[..., None] * hexc("#FFD9A0") * 0.55
    img = np.where((d < 0.045)[..., None], hexc("#FFF3D6"), img)
    for i, (base, amp, col) in enumerate(
        [
            (0.50, 0.15, "#B06A8C"),
            (0.58, 0.17, "#85527F"),
            (0.67, 0.17, "#5C3E70"),
            (0.77, 0.17, "#3A2C5A"),
            (0.88, 0.15, "#1F1A3D"),
        ]
    ):
        x = np.linspace(0, 1, w)
        r = np.zeros(w)
        for o in range(7):
            k = 3 * 2**o
            g = np.random.default_rng(40 + i * 9 + o).random(k + 2)
            p = x * k
            j = p.astype(int)
            fr = p - j
            r += (g[j] * (1 - fr) + g[j + 1] * fr) * 0.5**o
        ridge = base - (r / 2 - 0.38) * amp * 1.9
        m = np.clip((Y - ridge[None, :]) * h / 1.6, 0, 1)[..., None]
        shade = np.clip((Y - ridge[None, :]) / 0.22, 0, 1)[..., None]
        c = hexc(col) * (1 - shade * 0.25) + hexc("#F2A07E") * 0.18 * (1 - shade)
        img = img * (1 - m) + c * m
    return img


def save(a, name):
    a = np.clip(a + (rng.random(a.shape[:2])[..., None] - 0.5) / 255, 0, 1)
    Image.fromarray((a * 255 + 0.5).astype(np.uint8)).save(f"build/tex/{name}.png")
    print(name, a.shape)


J = {
    "iphone_wall": lambda: silk(
        804,
        1748,
        [(0, "#0B1038"), (0.30, "#2A3FC9"), (0.55, "#7A5CF0"), (0.78, "#F2799B"), (1, "#FFC27A")],
        8,
        twist=0.75,
        edges=4.6,
        freq=1.05,
    ),
    "ipad_wall": lambda: silk(
        1116,
        1700,
        [(0, "#1B1464"), (0.28, "#5B3FE0"), (0.52, "#B06BF2"), (0.76, "#5AC8FA"), (1, "#D8F4FF")],
        21,
        twist=0.8,
        edges=4.6,
    ),
    "laptop_wall": lambda: mountains(1600, 1040),
    "pc_wall": lambda: silk(
        1600, 900, [(0, "#031B4E"), (0.35, "#0B5FD6"), (0.65, "#38B6FF"), (1, "#C9F1FF")], 33, twist=0.7, edges=5
    ),
    "linux_wall": lambda: silk(
        1600, 900, [(0, "#2C0A26"), (0.35, "#7A1E55"), (0.66, "#E5522B"), (1, "#FFB26B")], 47, twist=0.6, edges=4.4
    ),
}
for k in sys.argv[1:] or J:
    save(J[k](), k)
