# Imágenes de Dock

Las imágenes de los dispositivos y el fondo son propios: no hay fotos de Apple, de COROS, de Tuya, de Dreame ni de Starlink. Los dispositivos se modelan con sus medidas reales y se renderizan con Blender; el fondo y las pantallas se generan con código.

```sh
./render.sh
```

Necesita [uv](https://docs.astral.sh/uv/) y Node con Playwright, y tarda unos cinco minutos. Blender se instala solo, dentro de `build/`, que no se sube al repositorio.

| Fichero | Qué contiene |
| --- | --- |
| `studio.py` | Geometría, materiales, luces y cámara comunes |
| `iphone.py`, `ipad.py`, `watch.py`, `computers.py`, `home.py`, `starlink.py` | Un modelo por dispositivo |
| `weave.py`, `dial.js` | Trama de la correa de nylon y cristal del reloj |
| `wallpapers.py`, `screens.js` | Fondos y contenido de las pantallas |
| `waves.py` | Fondo de la app, en claro y en oscuro |
| `assets.py` | Recorte y catálogo de recursos |
| `screenshots.py` | Marco de iPhone para las capturas y portada de la [documentación](../docs/desarrollo.md#capturas-de-la-documentación) |

Los colores del iPhone están en `FINISHES`, dentro de `iphone.py`: hay uno azul, que es el que usa la app, y otro de titanio natural. En los demás dispositivos basta con editar su `material(…)`; el nylon de la correa, por ejemplo, está en `watch.py`.

Las pantallas usan las fuentes Inter, Outfit y Michroma, las tres con licencia SIL Open Font License. Los nombres y logotipos de los productos son de sus fabricantes.
