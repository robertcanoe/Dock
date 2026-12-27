# Imágenes de Dock

Las imágenes de los dispositivos y el fondo son propios: no hay fotos de Apple ni de COROS. Los dispositivos se modelan con sus medidas reales y se renderizan con Blender; el fondo y las pantallas se generan con código.

```sh
./render.sh
```

| Fichero | Qué contiene |
| --- | --- |
| `studio.py` | Geometría, materiales, luces y cámara comunes |
| `iphone.py`, `ipad.py`, `watch.py`, `computers.py` | Un modelo por dispositivo |
| `weave.py` | Trama de la correa de nylon |
| `wallpapers.py`, `screens.js` | Fondos y contenido de las pantallas |
| `waves.py` | Fondo de la app, en claro y en oscuro |
| `assets.py` | Recorte y catálogo de recursos |

Para cambiar un color basta con editar su `material(…)`. Por ejemplo, el titanio del iPhone está en `iphone.py` y el nylon de la correa, en `watch.py`.

El texto de las pantallas usa la fuente [Inter](https://rsms.me/inter/), con licencia SIL Open Font License.
