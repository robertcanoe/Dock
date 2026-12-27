"""Texturas de la correa de nylon del PACE 3: puntadas entrelazadas, rizo del velcro y cordoncillo del ribete.
Cada textura trae altura (relieve) y color; x es el largo de la correa e y, el ancho."""

import numpy as np
from PIL import Image

S = 1024
rng = np.random.default_rng(4)
x, y = np.meshgrid((np.arange(S) + 0.5) / S, (np.arange(S) + 0.5) / S)


def save(name, height, color):
    for suffix, a in (("h", height), ("c", color)):
        Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(f"build/tex/{name}_{suffix}.png")


# Puntadas cortas de puntas redondas, media columna desplazadas en cada fila y con hueco entre ellas.
rows, cols = 4, 8
tones = rng.uniform(0.84, 1, (rows, cols))
height, color = np.zeros((S, S)), np.zeros((S, S))
for k in (-1, 0, 1):
    row = np.floor(x * rows).astype(int) + k
    along = x * rows - row - 0.5
    v = y * cols + (row % 2) * 0.5
    col = np.floor(v).astype(int)
    across = v - col - 0.5 + along * 0.07
    half = 0.37 * np.sqrt(np.clip(1 - (np.maximum(np.abs(along) - 0.22, 0) / 0.46) ** 2, 0, 1))
    drop = np.sqrt(np.clip(1 - (across / np.maximum(half, 1e-3)) ** 2, 0, 1)) * np.clip(1 - 0.75 * along**2, 0, 1)
    ply = 0.5 + 0.5 * np.sin((across * 1.6 + along * 2.4) * 2 * np.pi)
    shade = drop**1.2 * (0.84 + 0.16 * ply) * tones[row % rows, col % cols]
    top = drop > height
    height, color = np.where(top, drop, height), np.where(top, shade, color)
save("stitch", height, color)

# Velcro: rizo negro con hilos grises en zigzag a lo largo.
wave = np.sin(x * 18 * np.pi)
w = y * 7 + 0.21 * np.sign(wave) * np.abs(wave) ** 0.7
thread = np.exp(-(((np.abs(w - np.floor(w) - 0.5)) / 0.12) ** 2))
fuzz = rng.random((S // 8, S // 8)).repeat(8, 0).repeat(8, 1)
save("loop", 0.30 * fuzz + 0.75 * thread, 0.06 + 0.10 * fuzz + 0.55 * thread)

# Ribete: cordoncillo fino.
rib = np.sqrt(np.clip(1 - (2 * ((x * 24) % 1) - 1) ** 2, 0, 1))
save("rib", rib, 0.55 + 0.45 * rib)
