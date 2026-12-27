#!/usr/bin/env python3
"""Imprime el UDID de un simulador de iPhone con el iOS más reciente instalado.

Uso: pick-simulator.py [nombre preferido ...]
"""
import json
import re
import subprocess
import sys


def simctl(*arguments):
    return subprocess.run(["xcrun", "simctl", *arguments], check=True, capture_output=True, text=True).stdout


listing = json.loads(simctl("list", "devices", "available", "--json"))["devices"]
runtimes = {key: devices for key, devices in listing.items() if "iOS-" in key}


def version(key):
    return [int(number) for number in re.findall(r"\d+", key.rsplit("iOS-", 1)[1])]


for key in sorted(runtimes, key=version, reverse=True):
    phones = [device for device in runtimes[key] if device["name"].startswith("iPhone")]
    if not phones:
        continue
    chosen = next((d for name in sys.argv[1:] for d in phones if d["name"] == name), None)
    if chosen is None:
        if sys.argv[1:]:
            print("Disponibles:", ", ".join(d["name"] for d in phones), file=sys.stderr)
        # El iPhone plegable tiene dos pantallas y complica las pruebas: solo si se pide. Con algunos Xcode
        # es el único que viene creado.
        chosen = next((d for d in phones if "Duo" not in d["name"]), None)
    if chosen is None:
        name = "iPhone 16 Pro"
        model = f"com.apple.CoreSimulator.SimDeviceType.{name.replace(' ', '-')}"
        chosen = {"name": name, "udid": simctl("create", name, model, key).strip()}
    print(chosen["udid"])
    print(f"::notice::Simulador: {chosen['name']}, iOS {'.'.join(map(str, version(key)))}", file=sys.stderr)
    break
else:
    sys.exit("No hay ningún simulador de iPhone disponible")
