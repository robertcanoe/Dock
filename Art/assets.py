"""Recorta los renders y los guarda en el catálogo de recursos de la app."""

import json, os, sys
from PIL import Image

SRC, CAT = sys.argv[1], sys.argv[2]
INFO = {"author": "xcode", "version": 1}


def write(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    json.dump(data, open(path, "w"), indent=2, separators=(",", " : "))
    open(path, "a").write("\n")


write(f"{CAT}/Artwork/Contents.json", {"info": INFO, "properties": {"provides-namespace": True}})
for src, name in (
    ("iphone", "iPhone"),
    ("ipad-mini", "iPadMini"),
    ("ipad", "iPad"),
    ("coros", "CorosWatch"),
    ("laptop", "Laptop"),
    ("pc", "WindowsPC"),
    ("linux", "LinuxPC"),
    ("raspberry", "RaspberryPi"),
    ("bulb-on", "BulbOn"),
    ("bulb-off", "BulbOff"),
    ("air-on", "AirConditionerOn"),
    ("air-off", "AirConditionerOff"),
    ("chime-on", "ChimeOn"),
    ("chime-off", "ChimeOff"),
    ("robot-on", "RobotOn"),
    ("robot-off", "RobotOff"),
    ("starlink-standard", "Starlink"),
    ("starlink-mini", "StarlinkMini"),
    ("starlink-mini-mesh", "StarlinkMesh"),
    ("starlink-motorized", "StarlinkMotorized"),
):
    im = Image.open(f"{SRC}/final/{src}.png").convert("RGBA")
    im = im.crop(im.getchannel("A").point(lambda a: 255 if a > 6 else 0).getbbox())
    folder = f"{CAT}/Artwork/{name}.imageset"
    os.makedirs(folder, exist_ok=True)
    im.save(f"{folder}/{name}.png", optimize=True)
    write(f"{folder}/Contents.json", {"images": [{"filename": f"{name}.png", "idiom": "universal"}], "info": INFO})
    print(name, im.size, os.path.getsize(f"{folder}/{name}.png") // 1024, "KB")
folder = f"{CAT}/Waves.imageset"
os.makedirs(folder, exist_ok=True)
for k, n in (("light", "Light"), ("dark", "Dark")):
    Image.open(f"{SRC}/waves_{k}.png").convert("RGB").save(
        f"{folder}/Waves{n}.jpg", quality=90, subsampling=0, optimize=True
    )
    print("Waves" + n, os.path.getsize(f"{folder}/Waves{n}.jpg") // 1024, "KB")
write(
    f"{folder}/Contents.json",
    {
        "images": [
            {"filename": "WavesLight.jpg", "idiom": "universal"},
            {
                "appearances": [{"appearance": "luminosity", "value": "dark"}],
                "filename": "WavesDark.jpg",
                "idiom": "universal",
            },
        ],
        "info": INFO,
    },
)
