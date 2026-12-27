# Dock

App nativa para iPhone, hecha en SwiftUI, que reúne en un solo panel la batería y las actualizaciones de tus dispositivos: iPhone, iPad, reloj COROS y, si quieres, tus ordenadores. También controla las luces, los aires y demás aparatos de **Smart Life**.

[![CI](https://github.com/robertcanoe/Dock/actions/workflows/ci.yml/badge.svg)](https://github.com/robertcanoe/Dock/actions/workflows/ci.yml)
![iOS 17+](https://img.shields.io/badge/iOS-17%2B-2A6BE5)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138)
![Sin dependencias](https://img.shields.io/badge/dependencias-0-38B28A)

## Capturas

Datos del modo demo, en un iPhone 17 Pro.

| Library | Casa, en oscuro | Ficha de una luz |
| --- | --- | --- |
| ![Cuadrícula de dispositivos](docs/capturas/library-light.jpg) | ![Aparatos de Smart Life en modo oscuro](docs/capturas/home-dark.jpg) | ![Ficha de una luz con brillo y color](docs/capturas/detail.light-light.jpg) |
| **Ficha de un aire, en oscuro** | **Ficha del reloj** | **Nearby** |
| ![Ficha de un aire acondicionado con temperatura y modo](docs/capturas/detail.airConditioner-dark.jpg) | ![Ficha de un reloj COROS](docs/capturas/detail.corosWatch-light.jpg) | ![Escáner de relojes y equipos](docs/capturas/nearby-light.jpg) |

## Qué controla

| Dispositivo | Batería | Actualizaciones | Extras |
| --- | --- | --- | --- |
| **iPhone** (el propio) | En directo, desde el sistema | iOS instalado frente al último firmado por Apple | Modelo exacto por identificador de hardware |
| **iPad** | — | iPadOS que indiques frente al último firmado para ese modelo | Sin instalar nada en el iPad |
| **Reloj COROS** | Por Bluetooth, con la última lectura y su hora | Firmware que indiques frente a las *Release Notes* oficiales | Vinculación desde `Nearby` |
| **Mac, PC, Linux, Raspberry Pi** | — | — | Estado, latencia, `ssh://`, `vnc://`, web y prioridad Tailscale o red local |
| **Smart Life (Tuya)** | — | Dice si hay un firmware nuevo | Luces: encendido, brillo y color. Aires: encendido, temperatura y modo. Timbre: si está conectado. Desde casa o con datos móviles |

La app tiene tres secciones en una barra flotante, más la búsqueda:

- **Library**: tus dispositivos en cuadrícula o lista, todos juntos o separados en **Personal** y **Casa**. El punto de cada tarjeta es verde si el dispositivo está conectado y gris si no; el iPad no lo lleva porque Dock no puede saberlo. Al tocar una tarjeta se abre su ficha.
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
- **iPad**: abre su ficha, pulsa **Configurar** y elige el modelo y la versión de iPadOS. La imagen cambia según sea un iPad mini u otro modelo. Cuando lo actualices, pulsa **Ya tengo la…** en su ficha o en los tres puntos de su tarjeta.
- **COROS**: en `Nearby`, pulsa **Buscar relojes** y **Vincular**. Si el reloj publica su firmware por Bluetooth, Dock lo lee cada vez que se conecta. Si no, indícalo en su ficha (está en la app de COROS, en Perfil → tu reloj) y, cuando lo actualices, pulsa **Ya tengo la…**.
- **Ordenadores**: pulsa **+** o añádelos desde `Nearby`. Para los accesos rápidos necesitas una app que abra enlaces `ssh://` o `vnc://`.
- **Luces, aires y timbre**: conecta tu cuenta de Smart Life como se explica a continuación.

### Smart Life

Dock usa una clave personal de Tuya, la empresa que hay detrás de Smart Life. Es gratuita y basta con una: no hace falta crear un proyecto de desarrollador ni tener nada encendido en casa.

1. En el ordenador, abre [tuya.ai/developer](https://tuya.ai/developer) y pulsa **Get API Key**.
2. Inicia sesión escaneando el código QR con la app de Smart Life. El escáner está en el **+** de su pantalla principal o arriba a la derecha en **Yo**.
3. Copia la clave, que empieza por `sk-`, y pásala al iPhone.
4. En Dock, abre **Ajustes → Smart Life**, pégala y pulsa **Conectar**.

Tus aparatos aparecen en **Library → Casa**. Las luces y los aires se encienden desde su ficha o con los tres puntos de su tarjeta. Si más adelante añades otro en Smart Life, pulsa **Sincronizar dispositivos**. Trata la clave como una contraseña: con ella se pueden manejar tus aparatos.

Si uno sale con los controles equivocados, cambia **Qué es** en **Editar**. Y si falta algo, **Copiar diagnóstico** dice qué admite cada aparato, sin incluir la clave.

### Avisos

En **Updates**, pulsa **Activar avisos**. Llega una notificación, aunque Dock esté cerrada, en dos casos:

- Cuando sale una versión nueva de iOS, de iPadOS o del firmware del reloj.
- Cuando un aparato de Smart Life deja de comunicar con el wifi. Si caen varios a la vez, llega una sola. Se puede quitar para un aparato concreto en **Editar → Avisar si se desconecta**.

Son notificaciones locales, sin servidor: iOS despierta la app de vez en cuando para que lo mire, y decide él cuándo según la batería y lo que la uses. Por eso un aviso puede tardar unas horas. Si la cierras deslizándola hacia arriba, deja de hacerlo hasta que vuelvas a abrirla.

Para enterarte cuanto antes de una actualización, en **Atajos → Automatización** crea una de **Hora del día** a las 19:05, con **Ejecutar inmediatamente** y la acción **Comprobar dispositivos** de Dock. Apple suele publicar a las 19:00, hora peninsular española.

Para enterarte antes de una desconexión, activa además en la app de Smart Life la opción de avisar sin conexión (*Offline Notification*), en los ajustes de cada aparato que la tenga: ese aviso lo manda Tuya desde sus servidores.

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
| `CorosBLEService` | Batería (`180F` / `2A19`) y firmware (`180A` / `2A26`, `2A28`) con CoreBluetooth |
| `CorosFirmwareService` | Lee las *Release Notes* oficiales y extrae versión, fecha y cambios |
| `DeviceAlertService` | Notificaciones locales y comprobaciones en segundo plano |
| `NetworkCheckService` | Conectividad por `NWConnection`, con respaldo entre rutas |
| `BonjourBrowser` | Equipos con acceso remoto en la red local |
| `TuyaCloudService` | Aparatos de Smart Life con la [API para usuarios de Tuya](https://tuya.ai/developer/docs) |
| `KeychainService` | Guarda la clave de Tuya en el llavero |

`DockServices` los agrupa. Las vistas y el view model solo conocen los protocolos, y por eso el modo demo y los tests pueden sustituirlos.

Las imágenes de los dispositivos y el fondo son renders propios, no fotos de los fabricantes: un iPhone 16 Pro, un iPad mini, un iPad, un COROS PACE 3 con correa de nylon, varios ordenadores, una bombilla, un aire acondicionado y un timbre. En [`Art`](Art/README.md) está cómo se generan y cómo cambiar, por ejemplo, el color del iPhone.

El proyecto usa carpetas sincronizadas de Xcode: un fichero nuevo dentro de `Dock/` o `DockTests/` entra en su target sin tocar `project.pbxproj`.

## Tests

En Xcode, **⌘U**. Desde la terminal:

```sh
xcodebuild test -project Dock.xcodeproj -scheme Dock \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

Cada *push* ejecuta los tests en GitHub Actions con Xcode 26 y Xcode 27, y comprueba la compilación Release para iPhone. En `main`, además, publica el `.ipa`.

## Datos y privacidad

La biblioteca se guarda en un JSON dentro de la app. No hay cuentas, analíticas ni iCloud. Dock solo se conecta a:

- `api.ipsw.me`, con el identificador del modelo de iPhone o iPad.
- `support.coros.com`, para leer el artículo de tu reloj.
- Los ordenadores que añadas.
- La nube de Tuya, si conectas Smart Life: en España, `openapi.tuyaeu.com` u `openapi-weaz.tuyaeu.com`.

La clave de Tuya se guarda en el llavero del iPhone. No sale de él salvo para identificarte ante Tuya, ni entra en las copias de seguridad. Se conserva al actualizar Dock mientras lo firmes con el mismo Apple ID.

## Límites conocidos

- La batería del iPhone puede salir aproximada, como «≈25 %»: desde iOS 17, el sistema se la da a las apps redondeada de 5 en 5. Dock intenta leer la exacta de un dato interno que Apple no documenta y que podría dejar de funcionar.
- Con la app cerrada, iOS decide cuándo puede comprobar los dispositivos: un aviso puede llegar unas horas después, y una desconexión breve puede pasar desapercibida.
- El servicio de batería Bluetooth da el porcentaje, pero no indica si el reloj está cargando.
- El firmware de COROS sale del artículo oficial de cada reloj, que se lee con la API pública de su centro de ayuda porque la web rechaza a las apps. Si COROS la cierra o cambia el formato de las notas, la ficha lo indica y enlaza el artículo para verlo a mano.
- Tuya no avisa a Dock de lo que se hace con el mando o desde otra app. El estado se lee al abrir Dock, al abrir una ficha, al deslizar hacia abajo y después de cada orden.
- Tuya tampoco dice cuándo sonó el timbre ni su última actividad: la ficha enseña cuándo lo vio Dock conectado por última vez.
- La API para usuarios de Tuya está en fase de prueba y limita cuántas consultas se pueden hacer.
- El VERTIX 4 necesita que pegues la dirección de su artículo; el formulario enlaza el índice de COROS para encontrarla.

## Flujo de trabajo

Cada fase se ha desarrollado en su rama y ha llegado a `main` tras compilar y pasar los tests:

- [x] `setup/repo-init`: proyecto, modelos y datos de demostración
- [x] `feature/ui-liquid-glass`: tema y pantallas
- [x] `feature/apple-devices`: iPhone e iPad
- [x] `feature/coros-ble-firmware`: batería y firmware COROS
- [x] `feature/remote-hosts`: ordenadores
- [x] `feature/tests-polish`: errores, tests y documentación final
- [x] `feature/smartlife-tuya`: luces, aires y timbre de Smart Life
