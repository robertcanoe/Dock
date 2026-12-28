#!/usr/bin/env python3
"""Comprueba que en la documentación no hay enlaces ni imágenes rotos dentro del repositorio, ni capturas que
no use nadie, y que al índice de cada página no le falta ningún apartado. No sale a internet: de las direcciones
externas solo mira las que apuntan a este repositorio.
"""
import re
import sys
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REPOSITORY = "https://github.com/robertcanoe/Dock/blob/main/"
IMAGES = ROOT / "docs/capturas"


def anchor(heading):
    """Ancla que GitHub le pone a un título: minúsculas, sin puntuación y con guiones."""
    text = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", heading).strip().lower()
    kept = [c for c in text if c in "-_ " or unicodedata.category(c)[0] in "LN" or unicodedata.category(c) == "Mn"]
    return "".join(kept).replace(" ", "-")


def without_code(text):
    return re.sub(r"```.*?```|`[^`\n]*`", "", text, flags=re.DOTALL)


pages = sorted(path for path in ROOT.rglob("*.md") if not {"build", "node_modules"} & set(path.parts))
anchors = {
    page: {anchor(h) for h in re.findall(r"^#{1,6} (.+)$", re.sub(r"```.*?```", "", page.read_text(encoding="utf-8"), flags=re.DOTALL), re.MULTILINE)}
    for page in pages
}
problems, used = [], set()

for page in pages:
    text = without_code(page.read_text(encoding="utf-8"))
    targets = re.findall(r"\]\(([^)\s]+)\)", text) + re.findall(r'(?:src|srcset)="([^"]+)"', text)
    for target in targets:
        base = page.parent
        if target.startswith(REPOSITORY):
            base, target = ROOT, target.removeprefix(REPOSITORY)
        elif re.match(r"[a-z]+:", target):
            continue
        name, _, fragment = target.partition("#")
        file = (base / name).resolve() if name else page
        if not file.exists():
            problems.append(f"{page.relative_to(ROOT)}: no existe {target}")
        elif fragment and fragment not in anchors.get(file, {fragment}):
            problems.append(f"{page.relative_to(ROOT)}: no hay ningún apartado #{fragment} en {file.name}")
        used.add(file)

for page in pages:
    text = re.sub(r"```.*?```", "", page.read_text(encoding="utf-8"), flags=re.DOTALL)
    before, _, _ = text.partition("\n## ")
    index = re.findall(r"^- \[[^\]]+\]\(#([^)]+)\)", before, re.MULTILINE)
    if index:
        problems += [f"{page.relative_to(ROOT)}: al índice le falta «{heading}»"
                     for heading in re.findall(r"^## (.+)$", text, re.MULTILINE) if anchor(heading) not in index]

problems += [f"{image.relative_to(ROOT)}: no la usa ninguna página" for image in sorted(IMAGES.iterdir()) if image not in used]
for problem in problems:
    print(f"::error::{problem}")
if problems:
    sys.exit(1)
print(f"{len(pages)} páginas, {len(used)} destinos: ningún enlace ni imagen rotos")
