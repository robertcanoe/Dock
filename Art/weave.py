"""Trama de nylon: mapa de alturas y de color que se repite sin costuras. u = largo de la correa, v = ancho."""

import numpy as np
from PIL import Image

S = 1024
N = 16  # hilos por repetición
u, v = np.meshgrid((np.arange(S) + 0.5) / S * N, (np.arange(S) + 0.5) / S * N)
iu, iv = np.floor(u).astype(int), np.floor(v).astype(int)
fu, fv = u - iu, v - iv
# Sarga 2/2 en espiga: la diagonal cambia de sentido cada 8 hilos
d = np.where((iv // 8) % 2 == 0, (iu + iv) % 4, (iu - iv) % 4)
warp = d < 2
prof = lambda t: np.sqrt(np.clip(1 - (2 * t - 1) ** 2, 0, 1))


def run(f, k):
    return np.sin(np.pi * np.clip((f + k) / 2, 0, 1))  # cada hilo pasa sobre dos


h = np.where(warp, prof(fv) * (0.55 + 0.45 * run(fu, d % 2)), prof(fu) * (0.50 + 0.45 * run(fv, (d - 2) % 2)) * 0.94)
fib = np.where(warp, np.sin((fv * 9 + u * 0.9) * 2 * np.pi), np.sin((fu * 9 + v * 0.9) * 2 * np.pi)) * 0.05
h = np.clip(h + fib * h, 0, 1)
rng = np.random.default_rng(5)
tone = rng.random((N, N))
col = 0.45 + 0.55 * h
col *= np.where(warp, 0.92 + 0.16 * tone[iv % N, 0], 0.80 + 0.16 * tone[0, iu % N])
Image.fromarray((h * 255).astype(np.uint8)).save("build/tex/weave_h.png")
Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)).save("build/tex/weave_c.png")
print("trama ok")
