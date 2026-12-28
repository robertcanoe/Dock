#!/usr/bin/env python3
"""Versión de Dock y su historial.

Uso: version.py          imprime la versión del proyecto
     version.py check    comprueba que el proyecto, CHANGELOG.md y README.md dicen lo mismo
     version.py notes    imprime los cambios de esa versión, para publicarlos
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
NUMBER = r"\d+\.\d+\.\d+"


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def project_version():
    versions = set(re.findall(r"MARKETING_VERSION = ([^;]+);", read("Dock.xcodeproj/project.pbxproj")))
    if len(versions) != 1:
        sys.exit(f"::error::MARKETING_VERSION tiene que ser la misma en todas las configuraciones: {sorted(versions)}")
    version = versions.pop()
    if not re.fullmatch(NUMBER, version):
        sys.exit(f"::error::La versión tiene que ser del tipo 1.2.3 y es {version}")
    return version


def history():
    """Lo que trajo cada versión, en el orden en que aparece en el historial."""
    parts = re.split(rf"^## ({NUMBER}) · \d.*$", read("CHANGELOG.md"), flags=re.MULTILINE)
    return list(zip(parts[1::2], (part.strip() for part in parts[2::2])))


def check(version):
    versions = [number for number, _ in history()]
    if not versions or versions[0] != version:
        sys.exit(f"::error::Falta la {version} al principio de CHANGELOG.md, con su fecha")
    order = [tuple(map(int, number.split("."))) for number in versions]
    if order != sorted(set(order), reverse=True):
        sys.exit("::error::CHANGELOG.md tiene versiones repetidas o desordenadas")
    if f"**{version}**" not in read("README.md"):
        sys.exit(f"::error::README.md no dice que la versión actual es la **{version}**")
    print(f"Dock {version}: el proyecto, el historial y el README coinciden")


version = project_version()
command = sys.argv[1] if len(sys.argv) > 1 else "print"
if command == "check":
    check(version)
elif command == "notes":
    print(dict(history())[version])
elif command == "print":
    print(version)
else:
    sys.exit(__doc__)
