# Dock

App nativa para iPhone, hecha en SwiftUI, que reúne en un solo panel la batería y las actualizaciones de tus dispositivos: iPhone, iPad, reloj COROS y, si quieres, tus ordenadores.

[![CI](https://github.com/robertcanoe/Dock/actions/workflows/ci.yml/badge.svg)](https://github.com/robertcanoe/Dock/actions/workflows/ci.yml)
![iOS 17+](https://img.shields.io/badge/iOS-17%2B-2A6BE5)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138)
![Sin dependencias](https://img.shields.io/badge/dependencias-0-38B28A)

## Capturas

Datos del modo demo, en un iPhone 17 Pro.

| Library | Ficha del reloj | Nearby | Library, oscuro |
| --- | --- | --- | --- |
| ![Cuadrícula de dispositivos](docs/capturas/library-light.jpg) | ![Ficha de un reloj COROS](docs/capturas/detail.corosWatch-light.jpg) | ![Escáner de relojes y equipos](docs/capturas/nearby-light.jpg) | ![Cuadrícula en modo oscuro](docs/capturas/library-dark.jpg) |

## Qué controla

| Dispositivo | Batería | Actualizaciones | Extras |
| --- | --- | --- | --- |
| **iPhone** (el propio) | En directo, desde el sistema | iOS instalado frente al último firmado por Apple | Modelo exacto por identificador de hardware |
| **iPad** | La que apunta un atajo en iCloud Drive | iPadOS que indiques frente al último firmado para ese modelo | Sin instalar nada en el iPad |
| **Reloj COROS** | Por Bluetooth, con la última lectura y su hora | Firmware que indiques frente a las *Release Notes* oficiales | Vinculación desde `Nearby` |
| **Mac, PC, Linux, Raspberry Pi** | — | — | Estado en línea, latencia, `ssh://`, `vnc://`, web y prioridad Tailscale o red local |

La app tiene tres secciones en una barra flotante, más la búsqueda:

- **Library**: tus dispositivos en cuadrícula o lista. Al tocar uno se abre su ficha.
- **Nearby**: relojes por Bluetooth y equipos que se anuncian en la red local.
- **Updates**: qué tienes pendiente de actualizar.

## Requisitos

- Un Mac con **Xcode 26** o posterior.
- Un iPhone con **iOS 17** o posterior.
- Un Apple ID. El gratuito sirve, aunque la firma caduca a los 7 días y hay que volver a instalar.

iOS pedirá estos permisos cuando hagan falta, nunca al arrancar:

| Permiso | Cuándo | Para qué |
| --- | --- | --- |
| Bluetooth | Al buscar relojes en `Nearby` | Leer la batería del COROS |
| Red local | Al buscar equipos en `Nearby` o comprobar uno por su dirección local | Encontrar tus ordenadores y saber si están encendidos |

## Instalación en el iPhone

1. Clona el repositorio y abre el proyecto:

   ```sh
   git clone https://github.com/robertcanoe/Dock.git
   cd Dock
   open Dock.xcodeproj
   ```

2. En el target **Dock**, pestaña **Signing & Capabilities**, elige tu equipo. Si el *bundle identifier* `com.robertcanoe.Dock` ya está ocupado, cámbialo por uno tuyo.
3. En el iPhone, activa **Ajustes → Privacidad y seguridad → Modo de desarrollador**.
4. Conecta el iPhone, selecciónalo como destino y pulsa **⌘R**.
5. Con un Apple ID gratuito, la primera vez confía en el certificado en **Ajustes → General → VPN y gestión de dispositivos**.

## Instalación sin Mac

Cada versión que llega a `main` se publica como [Dock.ipa](https://github.com/robertcanoe/Dock/releases/latest/download/Dock.ipa), sin firmar. En Linux o Windows, [iloader](https://github.com/nab138/iloader) la firma con tu Apple ID y la instala por cable. En Ubuntu:

1. Instala el servicio que habla con el iPhone:

   ```sh
   sudo apt install usbmuxd
   ```

2. Descarga el `.deb` de iloader desde sus [versiones](https://github.com/nab138/iloader/releases) e instálalo. Usa solo su repositorio o [iloader.app](https://iloader.app): circulan copias en otras webs.
3. Conecta el iPhone desbloqueado y acepta **Confiar en este ordenador**.
4. En iloader, inicia sesión con tu Apple ID, elige el iPhone, importa `Dock.ipa` e instálala.
5. En el iPhone, confía en el certificado en **Ajustes → General → VPN y gestión de dispositivos** y activa **Ajustes → Privacidad y seguridad → Modo de desarrollador**.

Con un Apple ID gratuito la app deja de abrirse a los 7 días: repite el paso 4 y tus dispositivos guardados se conservan. iloader es una herramienta independiente que te pide tu Apple ID; si prefieres no usar el principal, crea otro solo para esto.

## Primeros pasos

- **iPhone**: aparece solo, con su modelo, versión y batería.
- **iPad**: abre su ficha, pulsa **Configurar** y elige el modelo y la versión de iPadOS. La imagen cambia según sea un iPad mini u otro modelo. Cuando lo actualices, pulsa **Ya tengo la…** en la ficha. Para ver su batería, sigue los pasos de [más abajo](#batería-del-ipad).
- **COROS**: en `Nearby`, pulsa **Buscar relojes** y **Vincular**. Después indica en su ficha el firmware instalado, que está en la app de COROS, en Perfil → tu reloj.
- **Ordenadores**: pulsa **+** o añádelos desde `Nearby`. Para los accesos rápidos necesitas una app que abra enlaces `ssh://` o `vnc://`.

### Batería del iPad

iOS no deja que una app lea la batería de otro dispositivo, así que la apunta el propio iPad en un archivo de iCloud Drive. No hay que instalar nada en él ni queda nada en marcha: el atajo dura un instante y Dock solo lee el archivo cuando lo abres.

1. En el iPad, abre **Atajos → Automatización** y pulsa **+**.
2. Elige **App**, selecciona las que más uses y marca **Se abre** y **Ejecutar inmediatamente**.
3. Crea una automatización en blanco con dos acciones: la que obtiene el **nivel de batería** y la que lo **añade a un archivo de texto**. Como nombre del archivo, escribe `dock-ipad.txt`.
4. Abre una de esas apps para que se cree el archivo.
5. En Dock, abre la ficha del iPad y pulsa **Configurar batería → Elegir archivo**. Está en iCloud Drive, en la carpeta **Atajos**.

La lectura no es en directo: la tarjeta indica de cuándo es si tiene más de una hora.

### Avisos de actualizaciones

En **Updates**, pulsa **Activar avisos**. Cuando salga una versión nueva de iOS, de iPadOS o del firmware del reloj, llega una notificación aunque Dock esté cerrada.

Son notificaciones locales, sin servidor: iOS despierta la app unas pocas veces al día para que lo mire, y decide él cuándo según la batería y lo que la uses. Si la cierras deslizándola hacia arriba, deja de hacerlo hasta que vuelvas a abrirla.

Para enterarte cuanto antes, en **Atajos → Automatización** crea una de **Hora del día** a las 19:05, con **Ejecutar inmediatamente** y la acción **Comprobar actualizaciones** de Dock. Apple suele publicar a las 19:00, hora peninsular española.

### Modo demo

Muestra dispositivos ficticios para recorrer toda la interfaz sin red ni Bluetooth. Viene activado en el simulador y se cambia en **Ajustes → Modo demo**. Tu biblioteca real no se toca. También se puede forzar con el argumento de lanzamiento `-demoMode YES`.

## Arquitectura

Swift 6 con comprobación estricta de concurrencia, SwiftUI, `@Observable` y `async/await`. Sin dependencias externas.

```text
Dock/
├── App/          Punto de entrada y modo demo
├── Models/       Device, BatteryInfo, UpdateInfo, SemanticVersion, RemoteHost…
├── Services/     Un protocolo por fuente de datos, con versión real y de demostración
├── ViewModels/   DevicesViewModel (biblioteca) y Navigator (pestaña y hoja abiertas)
├── Views/        Pantallas, componentes y tema
└── Resources/    Icono, imágenes de los dispositivos y fondo
DockTests/        Tests unitarios (Swift Testing)
Art/              Escenas 3D y código que generan las imágenes
```

| Servicio | Qué hace |
| --- | --- |
| `LocalDeviceService` | Batería, versión de iOS y `hw.machine` del propio iPhone |
| `AppleUpdateService` | Último firmware firmado de un modelo, según ipsw.me |
| `CorosBLEService` | Servicio de batería `180F` / `2A19` con CoreBluetooth |
| `CorosFirmwareService` | Lee las *Release Notes* oficiales y extrae versión, fecha y cambios |
| `BatteryFileService` | Lee la batería que el iPad apunta en iCloud Drive |
| `UpdateAlertService` | Notificaciones locales y comprobaciones en segundo plano |
| `NetworkCheckService` | Conectividad por `NWConnection`, con respaldo entre rutas |
| `BonjourBrowser` | Equipos con acceso remoto en la red local |

`DockServices` los agrupa. Las vistas y el view model solo conocen los protocolos, y por eso el modo demo y los tests pueden sustituirlos.

Las imágenes de los dispositivos y el fondo son renders propios, no fotos de los fabricantes: un iPhone 16 Pro, un iPad mini, un iPad, un COROS PACE 3 con correa de nylon y varios ordenadores. En [`Art`](Art/README.md) está cómo se generan y cómo cambiar, por ejemplo, el color del iPhone.

El proyecto usa carpetas sincronizadas de Xcode: un fichero nuevo dentro de `Dock/` o `DockTests/` entra en su target sin tocar `project.pbxproj`.

## Tests

En Xcode, **⌘U**. Desde la terminal:

```sh
xcodebuild test -project Dock.xcodeproj -scheme Dock \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

Cada *push* ejecuta los tests en GitHub Actions con Xcode 26 y Xcode 27, y comprueba la compilación Release para iPhone. En `main`, además, publica el `.ipa`.

## Datos y privacidad

La biblioteca se guarda en un JSON dentro de la app. No hay cuentas ni analíticas, y de iCloud Drive solo se lee el archivo de la batería del iPad, si eliges uno. Dock solo se conecta a:

- `api.ipsw.me`, con el identificador del modelo de iPhone o iPad.
- `support.coros.com`, para leer el artículo de tu reloj.
- Los ordenadores que añadas.

## Límites conocidos

- Con la app cerrada, iOS decide cuándo puede comprobar si hay versiones nuevas: un aviso puede llegar unas horas después.
- Desde iOS 17, el sistema redondea la batería del iPhone a múltiplos de 5 para las apps.
- El servicio de batería Bluetooth da el porcentaje, pero no indica si el reloj está cargando.
- El firmware de COROS sale del artículo oficial de cada reloj, que se lee con la API pública de su centro de ayuda porque la web rechaza a las apps. Si COROS la cierra o cambia el formato de las notas, la ficha lo indica y enlaza el artículo para verlo a mano.
- El VERTIX 4 necesita que pegues la dirección de su artículo; el formulario enlaza el índice de COROS para encontrarla.

## Flujo de trabajo

Cada fase se ha desarrollado en su rama y ha llegado a `main` tras compilar y pasar los tests:

- [x] `setup/repo-init`: proyecto, modelos y datos de demostración
- [x] `feature/ui-liquid-glass`: tema y pantallas
- [x] `feature/apple-devices`: iPhone e iPad
- [x] `feature/coros-ble-firmware`: batería y firmware COROS
- [x] `feature/remote-hosts`: ordenadores
- [x] `feature/tests-polish`: errores, tests y documentación final
