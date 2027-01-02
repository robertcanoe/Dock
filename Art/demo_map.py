#!/usr/bin/env python3
"""Dibuja la casa inventada del modo demo, con el mismo formato que los mapas de los robots de Dreame.

Uso: demo_map.py    escribe Dock/Models/DemoVacuumMap.swift

Ninguna habitación está copiada de una casa de verdad.
"""
import base64
import json
import random
import struct
import zlib
from pathlib import Path

OUTPUT = Path(__file__).resolve().parents[1] / "Dock/Models/DemoVacuumMap.swift"
# El plano está dibujado en casillas y luego se amplía, para que las habitaciones tengan un tamaño creíble.
SCALE = 1.5
WIDTH, HEIGHT, CELL = int(156 * SCALE), int(128 * SCALE), 50
LEFT, BOTTOM = -3900, -2850
WALL = 0x80

# Número: clase, nombre, vecinas y rectángulos (x, y, ancho, alto) con el origen abajo a la izquierda.
ROOMS = {
    1: (1, "", [4, 5], [(3, 3, 66, 50)]),
    2: (4, "", [4], [(73, 3, 38, 36)]),
    3: (6, "", [4], [(115, 3, 36, 36)]),
    4: (8, "", [1, 2, 3, 5, 6, 7], [(73, 43, 78, 14), (69, 46, 4, 8)]),
    5: (2, "", [1, 4], [(3, 57, 58, 62), (61, 86, 8, 33)]),
    6: (0, "Despacho", [4, 7], [(73, 61, 36, 46)]),
    7: (7, "", [4, 6], [(113, 61, 38, 64)]),
}
# Huecos sin pared entre dos habitaciones: (x, y, ancho, alto, habitación).
DOORS = [
    (86, 39, 12, 4, 4), (126, 39, 11, 4, 4), (84, 57, 12, 4, 4), (125, 57, 12, 4, 4), (61, 46, 8, 8, 1),
    (28, 53, 12, 4, 1),
]
# Muebles: el robot no pasa por ahí.
FURNITURE = [
    (3, 20, 9, 22), (30, 24, 15, 8), (52, 3, 17, 6), (98, 3, 13, 9), (73, 3, 6, 20), (143, 20, 8, 19), (115, 3, 11, 8),
    (14, 92, 30, 27), (3, 64, 6, 18), (96, 96, 13, 11), (73, 88, 8, 19), (113, 112, 12, 13),
]


def house():
    random.seed(7)
    cells = [[0] * WIDTH for _ in range(HEIGHT)]

    def fill(x, y, width, height, value, scale=SCALE):
        for row in range(int(y * scale), int((y + height) * scale)):
            for column in range(int(x * scale), int((x + width) * scale)):
                cells[row][column] = value

    for number, (_, _, _, shapes) in ROOMS.items():
        for shape in shapes:
            fill(*shape, number)
    for x, y, width, height, number in DOORS:
        fill(x, y, width, height, number)
    for shape in FURNITURE:
        fill(*shape, 0)
    # Patas de sillas y mesas, y algún rincón mal visto.
    for _ in range(40):
        x, y = random.randrange(5, WIDTH - 6), random.randrange(5, HEIGHT - 6)
        if all(cells[y + dy][x + dx] for dy in range(-1, 3) for dx in range(-1, 3)):
            fill(x, y, 2, 2, 0, scale=1)
    # La pared es el borde de lo que se ha barrido.
    for y in range(1, HEIGHT - 1):
        for x in range(1, WIDTH - 1):
            number = cells[y][x]
            around = [cells[y + dy][x + dx] for dy in (-1, 0, 1) for dx in (-1, 0, 1)]
            if 0 < number < WALL and 0 in around:
                cells[y][x] = WALL | number
    return bytes(value for row in cells for value in row)


def millimeters(x, y):
    return LEFT + int(x * SCALE * CELL), BOTTOM + int(y * SCALE * CELL)


def route():
    """De la base, por el pasillo, a la cocina, que va por la mitad."""
    points = [(66, 50), (78, 50), (92, 49), (92, 41), (92, 35)]
    y, side = 35, 1
    while y > 17:
        points += [(108, y), (108, y - 2)] if side > 0 else [(81, y), (81, y - 2)]
        y, side = y - 2, -side
    points.append((95, y))
    return points


def packed(header, pixels, info):
    data = header + pixels + json.dumps(info, separators=(",", ":"), ensure_ascii=False).encode()
    return base64.urlsafe_b64encode(zlib.compress(data, 9)).decode().rstrip("=")


def main():
    base, points = millimeters(66, 51), [millimeters(*point) for point in route()]
    robot = points[-1]
    steps = [f"S{points[0][0]},{points[0][1]}"]
    steps += [f"L{b[0] - a[0]},{b[1] - a[1]}" for a, b in zip(points, points[1:])]
    described = {
        str(number): {
            "type": kind, "index": 0, "nei_id": neighbors, "roomID": number,
            **({"name": base64.b64encode(name.encode()).decode()} if name else {}),
        }
        for number, (kind, name, neighbors, _) in ROOMS.items()
    }

    def header(frame, width, height):
        return struct.pack("<hhb11h", 1, frame, ord("I"), *robot, 0, *base, 0, CELL, width, height, LEFT, BOTTOM)

    saved = packed(header(0, WIDTH, HEIGHT), house(), {"mra": 0, "seg_inf": described})
    live = packed(header(4, 2, 2), bytes(4), {
        "ris": 2, "mra": 0, "tr": "".join(steps), "sa": [[2, 1, 2, 2, 1]], "rism": saved,
        "cleanset": {str(number): [2, 3, 1, number] for number in ROOMS},
    })
    lines = [live[index:index + 110] for index in range(0, len(live), 110)]
    OUTPUT.write_text(
        "extension DemoData {\n"
        "    /// Mapa de una casa inventada, tal como lo mandaría un robot. Lo dibuja `Art/demo_map.py`.\n"
        '    static let vacuumMap = """\n'
        + "".join(f"        {line}\\\n" for line in lines[:-1]) + f"        {lines[-1]}\n"
        + '        """\n}\n',
        encoding="utf-8",
    )
    print(f"{OUTPUT.name}: {len(live)} caracteres")


if __name__ == "__main__":
    main()
