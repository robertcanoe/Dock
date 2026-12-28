"""Prepara las imágenes de la documentación a partir de las capturas de GitHub Actions: les pone el marco de un
iPhone y compone la portada.

Uso: screenshots.py <carpeta con las capturas> [carpeta de salida]

Las capturas se llaman <pantalla>-<light|dark|large-text>, en PNG o JPEG, como las del artefacto «capturas-…».
Solo se preparan las que usa alguna página de la documentación.
"""

import re
import sys
from functools import lru_cache
from io import BytesIO
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "Dock/Resources/Assets.xcassets"
WIDTH = 460  # ancho de la pantalla en las imágenes sueltas
SMOOTH = 4  # los bordes se dibujan más grandes y se reducen


@lru_cache
def rounded(size, radius):
    mask = Image.new("L", (size[0] * SMOOTH, size[1] * SMOOTH), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, mask.width - 1, mask.height - 1), radius * SMOOTH, fill=255)
    return mask.resize(size, Image.LANCZOS)


def phone(path, width):
    """Una captura dentro de un marco fino, con las esquinas de la pantalla de un iPhone."""
    shot = Image.open(path).convert("RGB")
    height = round(shot.height * width / shot.width)
    shot = shot.resize((width, height), Image.LANCZOS)
    radius = round(width * 0.155)
    rim, bezel = max(1, round(width * 0.006)), round(width * 0.024)
    edge = rim + bezel
    size = (width + 2 * edge, height + 2 * edge)

    frame = Image.new("RGBA", size, (0, 0, 0, 0))
    frame.paste((74, 88, 118, 255), (0, 0), rounded(size, radius + edge))
    inner = (size[0] - 2 * rim, size[1] - 2 * rim)
    frame.paste((8, 10, 16, 255), (rim, rim), rounded(inner, radius + bezel))
    frame.paste(shot, (edge, edge), rounded(shot.size, radius))
    return frame


def shadowed(canvas, image, position):
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    shadow.paste((4, 10, 34, 150), (position[0], position[1] + 22), image.getchannel("A"))
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(26)))
    canvas.alpha_composite(image, position)


def cover(source, style, fonts):
    """Portada: el icono, el nombre y tres pantallas sobre el fondo de la app."""
    size = (1600, 900)
    waves = Image.open(CATALOG / f"Waves.imageset/Waves{style.title()}.jpg").convert("RGB")
    scale = max(size[0] / waves.width, size[1] / waves.height)
    waves = waves.resize((round(waves.width * scale), round(waves.height * scale)), Image.LANCZOS)
    top = round((waves.height - size[1]) * 0.45)
    canvas = waves.crop((0, top, size[0], top + size[1])).convert("RGBA")

    left, center, right = (phone(source[name], 300) for name in ("home", "library", "detail.starlink"))
    left, right = (image.resize((round(image.width * 0.88), round(image.height * 0.88)), Image.LANCZOS) for image in (left, right))
    for image, x, y in ((left, 700, 150), (right, 1240, 150), (center, 946, 90)):
        shadowed(canvas, image, (x, y))

    ink = (255, 255, 255) if style == "dark" else (12, 20, 48)
    icon = Image.open(CATALOG / f"AppIcon.appiconset/AppIcon-{style.title()}.png").convert("RGB").resize((132, 132), Image.LANCZOS)
    tile = Image.new("RGBA", icon.size, (0, 0, 0, 0))
    tile.paste(icon, (0, 0), rounded(icon.size, 30))
    shadowed(canvas, tile, (110, 236))
    draw = ImageDraw.Draw(canvas)
    draw.text((104, 392), "Dock", font=fonts["title"], fill=ink)
    for line, text in enumerate(("Tus dispositivos y tu casa,", "en una sola app")):
        draw.text((110, 552 + 50 * line), text, font=fonts["body"], fill=(*ink, 215))
    # Las esquinas redondeadas quedan bien tanto en el tema claro de GitHub como en el oscuro.
    canvas.putalpha(ImageChops.multiply(canvas.getchannel("A"), rounded(size, 36)))
    return canvas


def outfit(size, weight):
    """Tipografía de la portada. `render.sh` la descarga en WOFF2 y Pillow solo entiende TrueType."""
    from fontTools.ttLib import TTFont

    source = TTFont(ROOT / "Art/build/outfit.woff2")
    source.flavor = None
    data = BytesIO()
    source.save(data)
    data.seek(0)
    font = ImageFont.truetype(data, size)
    font.set_variation_by_axes([weight])
    return font


def main():
    source = Path(sys.argv[1])
    output = Path(sys.argv[2]) if len(sys.argv) > 2 else ROOT / "docs/capturas"
    output.mkdir(parents=True, exist_ok=True)
    shots = sorted(path for path in source.iterdir() if path.suffix.lower() in (".png", ".jpg", ".jpeg"))
    pages = "".join(page.read_text(encoding="utf-8") for page in (ROOT / "docs").glob("*.md"))
    needed = set(re.findall(r"capturas/([\w.-]+)\.webp", pages))
    for path in shots:
        if path.stem in needed:
            phone(path, WIDTH).save(output / f"{path.stem}.webp", quality=84, method=4)
    missing = needed - {path.stem for path in shots} - {"portada-light", "portada-dark"}
    print(len(needed) - len(missing), "capturas" + (f"; faltan {sorted(missing)}" if missing else ""))

    if (ROOT / "Art/build/outfit.woff2").exists():
        fonts = {"title": outfit(128, 700), "body": outfit(38, 400)}
        for style in ("light", "dark"):
            named = {path.stem.removesuffix(f"-{style}"): path for path in shots if path.stem.endswith(f"-{style}")}
            if named:
                cover(named, style, fonts).save(output / f"portada-{style}.webp", quality=88, method=4)
                print("portada", style)


if __name__ == "__main__":
    main()
