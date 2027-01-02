# Desarrollo

Cómo compilar, probar, documentar y publicar Dock. El diseño del código está en [Arquitectura](arquitectura.md).

- [Compilar](#compilar)
- [Tests](#tests)
- [Integración continua](#integración-continua)
- [Versiones](#versiones)
- [Capturas de la documentación](#capturas-de-la-documentación)
- [Imágenes de los dispositivos](#imágenes-de-los-dispositivos)
- [Añadir cosas](#añadir-cosas)
- [Normas](#normas)

## Compilar

Con un Mac y **Xcode 26** o posterior, abre `Dock.xcodeproj` y pulsa **⌘R**. En el simulador, el modo demo viene activado porque no hay batería ni Bluetooth.

| Argumento de lanzamiento | Qué hace |
| --- | --- |
| `-demoMode YES` o `NO` | Fuerza o quita el modo demo |
| `-screen <pantalla>` | Abre una pantalla concreta, solo en *Debug*: `home`, `nearby`, `updates`, `search`, `settings`, `add` o `detail.<tipo>` |
| `-scroll <0 a 1>`, `-row starlink` | Abre la biblioteca o una ficha por esa altura, o Ajustes por esa sección, solo en *Debug*. Lo usan las capturas de lo que no cabe entero |
| `-libraryLayout list` | Abre la biblioteca en lista |
| `-rooms <números>` | En el modo demo, deja al robot en su base con esas habitaciones del mapa elegidas, solo en *Debug* |
| `-signInAddress <dirección>` | Cambia la página en la que se entra en Starlink, solo en *Debug*, para que los tests no salgan a internet |

## Tests

En Xcode, **⌘U**. Desde la terminal:

```sh
xcodebuild test -project Dock.xcodeproj -scheme Dock \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

Ninguno sale a internet. Los de `DockTests` usan Swift Testing y los de `DockUITests`, que tocan la app en el simulador como lo haría una persona, XCTest.

| Grupo | Qué comprueba |
| --- | --- |
| Servicios y *parsers* | Respuestas de ipsw.me, de COROS, de Tuya y de Dreame, y sus errores |
| Biblioteca | Comprobaciones, edición, órdenes que fallan y respuestas que llegan tarde |
| Datos guardados | Que las bibliotecas de versiones anteriores se siguen abriendo |
| Pantallas | Cada una con los datos de ejemplo, en claro y en oscuro, y con letra grande |
| Plataforma | Que existen todos los símbolos, imágenes y páginas enlazadas, los permisos y el llavero |
| Toques (`DockUITests`) | Que las tarjetas se cambian de sitio, se abren y enseñan su menú, que se limpia solo la habitación elegida y que las ventanas no se cierran solas |

## Integración continua

| Trabajo | Cuándo | Qué hace |
| --- | --- | --- |
| Tests | En cada *push* | Ejecuta `DockTests` con Xcode 26 y con Xcode 27 |
| Tests con toques | En cada *push* | Ejecuta `DockUITests` en el iOS más reciente |
| Release para iPhone | En cada *push* | Comprueba la versión y los enlaces de la documentación, compila sin firmar y empaqueta `Dock.ipa` |
| Publicar Dock.ipa | En `main`, si lo anterior pasa | Publica la versión, si su número es nuevo |
| Capturas | En `feature/**` y `claude/**`, si cambia la app | Captura cada pantalla en claro, en oscuro y con letra grande |

## Versiones

Dock usa tres números, como **1.5.0**: principal, novedades y arreglos. El [historial](../CHANGELOG.md) explica cuándo sube cada uno. El número de compilación, entre paréntesis en Ajustes, es el de la ejecución de GitHub Actions.

Para publicar una:

1. Sube `MARKETING_VERSION` en el proyecto. Está en todas las configuraciones y tiene que ser la misma.
2. Añade la versión al principio de `CHANGELOG.md`, con su fecha. Escríbelo para quien usa la app: es lo que saldrá como novedades.
3. Cambia **Versión actual** en el `README.md`.
4. Comprueba que todo coincide:

   ```sh
   .github/scripts/version.py check
   ```

5. Fusiona a `main`. Si pasan los tests, se crea la versión `v1.5.0` con su `Dock.ipa` y sus novedades.

Cada número se publica una sola vez. Un cambio que solo toca la documentación no crea una versión. Si cambia la app y te olvidas de subir el número, GitHub Actions deja un aviso.

## Capturas de la documentación

Se hacen solas en el simulador, con el modo demo. Para renovarlas después de cambiar la interfaz:

1. Sube la rama y espera al trabajo **Capturas**.
2. Descarga sus artefactos `capturas-…` y junta las imágenes en una carpeta.
3. Ponles el marco y regenera la portada. Usa el entorno de Python y la tipografía que prepara `Art/render.sh`:

   ```sh
   Art/build/venv/bin/python Art/screenshots.py <carpeta>
   ```

El programa solo prepara las que usa alguna página, y `.github/scripts/check-docs.py` avisa de enlaces rotos y de imágenes que sobran.

Las páginas usan `<picture>` para enseñar la versión clara u oscura según el tema de GitHub. Los nombres son `<pantalla>-light.webp` y `<pantalla>-dark.webp`.

## Imágenes de los dispositivos

Son modelos 3D propios hechos con Blender. En [`Art`](../Art/README.md) está cómo se generan y cómo cambiar, por ejemplo, el color del iPhone.

## Añadir cosas

**Un tipo de dispositivo**

1. Añade el caso a `DeviceType`; el compilador señala lo que falta.
2. Guarda sus datos propios en un campo **opcional** de `Device`.
3. Dale una imagen en `DeviceArtwork`, un ejemplo en `DemoData` y sus campos en `DeviceFormFields`.
4. Decide en `DevicesViewModel` cómo se comprueba y cuándo está conectado.

**Una fuente de datos**

1. Escribe el protocolo y su implementación en `Services/`.
2. Añádela a `DockServices`, con su versión de demostración y su doble en `TestDoubles.swift`.
3. Prueba el *parser* con respuestas reales guardadas en el test.

**Una clase de aparato de Smart Life**

1. Conéctalo y usa **Copiar diagnóstico** para ver su categoría y sus propiedades.
2. Añade la categoría a `SmartHomeState.Kind` y, si hace falta, sus nombres de propiedades en `SmartHomeControls`.

**Un estado o un error del robot**

1. Usa **Copiar diagnóstico**: los números están en `2.1` (estado) y `2.2` (error).
2. Añade el estado a `VacuumState` o el mensaje a `VacuumProblem`, con su caso en `VacuumStateTests`.

## Normas

- Una rama por cada cambio, con commits pequeños y descriptivos. Se fusiona a `main` cuando compila y pasan los tests.
- El código y sus comentarios explican el porqué, no el qué. Los textos de la app y de la documentación van en español.
- Sin dependencias externas.
- El repositorio es público: nada de claves ni de datos personales, tampoco en los tests.
- Las imágenes son propias. No se usan fotos ni recursos de los fabricantes.
