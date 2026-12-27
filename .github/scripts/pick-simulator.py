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


def version(key):
    return [int(number) for number in re.findall(r"\d+", key.rsplit("iOS-", 1)[1])]


def is_foldable(name):
    """El iPhone plegable tiene dos pantallas y complica las pruebas: solo si se pide o no hay otro."""
    return "Duo" in name


def create(runtime):
    """Crea un iPhone normal, si ese iOS lo admite: hay versiones que solo sirven para el plegable."""
    runtimes = json.loads(simctl("list", "runtimes", "available", "--json"))["runtimes"]
    models = next((r.get("supportedDeviceTypes", []) for r in runtimes if r["identifier"] == runtime), [])
    model = next((m for m in models if m["name"] == "iPhone 16 Pro"), None)
    if model is None:
        return None
    return {"name": model["name"], "udid": simctl("create", model["name"], model["identifier"], runtime).strip()}


listing = json.loads(simctl("list", "devices", "available", "--json"))["devices"]
runtimes = {key: devices for key, devices in listing.items() if "iOS-" in key}

for key in sorted(runtimes, key=version, reverse=True):
    phones = [device for device in runtimes[key] if device["name"].startswith("iPhone")]
    if not phones:
        continue
    chosen = next((d for name in sys.argv[1:] for d in phones if d["name"] == name), None)
    if chosen is None:
        if sys.argv[1:]:
            print("Disponibles:", ", ".join(d["name"] for d in phones), file=sys.stderr)
        chosen = next((d for d in phones if not is_foldable(d["name"])), None) or create(key) or phones[0]
    print(chosen["udid"])
    print(f"::notice::Simulador: {chosen['name']}, iOS {'.'.join(map(str, version(key)))}", file=sys.stderr)
    break
else:
    sys.exit("No hay ningún simulador de iPhone disponible")
