# Arquitectura

Cómo está hecha Dock por dentro y por qué. Para compilarla, probarla y publicarla, mira [Desarrollo](desarrollo.md).

- [De un vistazo](#de-un-vistazo)
- [Carpetas](#carpetas)
- [Modelo de datos](#modelo-de-datos)
- [Servicios](#servicios)
- [DevicesViewModel](#devicesviewmodel)
- [Versiones y avisos](#versiones-y-avisos)
- [Reloj COROS](#reloj-coros)
- [Ordenadores](#ordenadores)
- [Smart Life](#smart-life)
- [Dreamehome](#dreamehome)
- [Interfaz](#interfaz)
- [Errores](#errores)
- [Decisiones que conviene conocer](#decisiones-que-conviene-conocer)

## De un vistazo

Swift 6 con comprobación estricta de concurrencia, SwiftUI, `@Observable` y `async/await`. iOS 17 o posterior, sin dependencias externas.

```mermaid
flowchart TB
    subgraph Interfaz
        V[Vistas de SwiftUI]
        N[Navigator<br/>pestaña, hoja y filtro]
    end
    M[DevicesViewModel<br/>biblioteca y comprobaciones]
    S[DockServices<br/>un protocolo por fuente]
    subgraph Reales
        L[Batería, Bluetooth,<br/>red, llavero, avisos]
        W[ipsw.me, COROS,<br/>Tuya, Dreame]
    end
    D[Demostración]
    T[Dobles de los tests]
    B[Segundo plano y Atajos] --> M
    V --> M
    V --> N
    M --> S
    S --> L
    S --> W
    S -.-> D
    S -.-> T
```

Las vistas solo conocen el view model, y este solo conoce protocolos. Por eso el modo demo y los tests cambian los servicios sin tocar nada más.

## Carpetas

```text
Dock/
├── App/          Punto de entrada, segundo plano, acción de Atajos y modo demo
├── Models/       Tipos por valor, sin dependencias de iOS
├── Services/     Un protocolo por fuente de datos, con versión real y de demostración
├── ViewModels/   DevicesViewModel y Navigator
├── Views/        Pantallas, fichas (Detail), componentes y tema
└── Resources/    Icono, imágenes de los dispositivos y fondo
DockTests/        Tests con Swift Testing
Art/              Escenas 3D y programas que generan las imágenes
docs/             Esta documentación
.github/          Integración continua y publicación
```

El proyecto usa carpetas sincronizadas de Xcode: un fichero nuevo dentro de `Dock/` o `DockTests/` entra en su target sin tocar `project.pbxproj`.

## Modelo de datos

Todo cuelga de `Device`, un tipo por valor que se guarda tal cual en JSON. Lo que es propio de cada familia va en un campo opcional.

| Tipo | Qué representa |
| --- | --- |
| `Device` | Un dispositivo de la biblioteca: nombre, modelo, versión, batería y última versión conocida |
| `DeviceType` | `iPhone`, `iPad`, `corosWatch`, `computer`, `smartHome` y `vacuum` |
| `DeviceConnection` | Lo que dice el punto: `online`, `offline` o `connecting` |
| `BatteryInfo` | Nivel, estado de carga, cuándo se leyó y si está redondeado |
| `UpdateInfo`, `UpdateStatus` | Última versión publicada y cómo está la instalada frente a ella |
| `SemanticVersion` | Versiones comparables número a número: `18.6.2`, `V3.1908.0` o `26.3 (a)` |
| `CorosConfiguration` | Modelo, reloj vinculado, artículo de notas y firmware que dice llevar |
| `RemoteHost` | Direcciones, prioridad, servicios y resultado de la última comprobación |
| `SmartHomeState` | Qué es un aparato de Tuya, qué admite y el valor de cada propiedad |
| `VacuumState` | Cuál es un robot, su actividad y el valor de cada propiedad. `VacuumProblem` explica sus errores |
| `JSONValue` | Un dato cualquiera de un JSON, para las nubes que no tienen un formato fijo |

`FileDeviceStore` escribe la biblioteca en `Application Support/Dock/devices.json`, de forma atómica. Si no se puede leer, aparta una copia con extensión `.bak` antes de empezar una nueva.

## Servicios

`DockServices` los agrupa. `live()` monta los de verdad y `demo()`, los simulados.

| Protocolo | Implementación | Qué hace |
| --- | --- | --- |
| `DeviceStoring` | `FileDeviceStore` | Guarda la biblioteca |
| `LocalDeviceProviding` | `LocalDeviceService` | Batería, versión de iOS y `hw.machine` del propio iPhone |
| `AppleUpdateChecking` | `AppleUpdateService` | Último firmware que Apple firma para un modelo, según ipsw.me |
| `CorosFirmwareChecking` | `CorosFirmwareService` | Última versión en las *Release Notes* oficiales |
| `WatchBluetoothService` | `CorosBLEService` | Busca relojes y lee su batería y su firmware |
| `HostChecking` | `NetworkCheckService` | Si un ordenador responde y por qué ruta |
| `LocalNetworkBrowsing` | `BonjourBrowser` | Equipos que se anuncian en la red local |
| `UpdateAlerting` | `UpdateAlertService` | Notificaciones y comprobaciones con la app cerrada |
| `SmartHomeServing` | `TuyaCloudService` | Aparatos de Smart Life y sus órdenes |
| `VacuumServing` | `DreameCloudService` | Robots de Dreamehome y sus órdenes |
| `SecretStoring` | `KeychainService` | La clave de Tuya y la sesión de Dreamehome, en el llavero |
| `HTTPClient` | `URLSessionHTTPClient` | Peticiones HTTPS sin caché |

## DevicesViewModel

Vive en el actor principal y es el único que cambia la biblioteca. Hay una sola instancia, `shared`, que usan la interfaz, las comprobaciones en segundo plano y la acción de Atajos.

- **Comprobaciones en paralelo.** Cada dispositivo se comprueba en su propia tarea, salvo los de casa, que se leen juntos los de cada cuenta.
- **Respuestas que llegan tarde.** Si mientras tanto alguien cambia el modelo o la dirección, la respuesta era del anterior: se descarta y se repite.
- **Edición sin pisar datos.** Al guardar un formulario solo se toma lo que edita el usuario. Las lecturas pueden haber cambiado mientras estaba abierto.
- **Cuándo se comprueba.** Al pasar a primer plano, las baterías, los ordenadores y la casa siempre; las versiones, si han pasado 15 minutos.

## Versiones y avisos

- **iPhone y iPad.** Se pide a ipsw.me la lista de firmwares del modelo y se toma el más reciente que Apple **firma**. Uno sin firmar ya no se puede instalar, así que no cuenta.
- **COROS.** La web de soporte rechaza a lo que no sea un navegador, pero es un centro de ayuda de Zendesk con una API pública que devuelve el mismo artículo. `CorosReleaseNotesParser` busca la versión en los encabezados con fecha, para no confundirla con la de la app de COROS, y descarta las betas.
- **Avisos.** `BackgroundCheck` registra una `BGAppRefreshTask`. La siguiente se pide para cuatro horas después o, si llega antes, para las 10:05 de California, porque Apple suele publicar a las 10:00. iOS decide cuándo la ejecuta de verdad. Se avisa solo si la versión es más nueva que la última que se conocía.

## Reloj COROS

`CorosBLEService` usa CoreBluetooth y solo servicios estándar:

| Servicio | Característica | Para qué |
| --- | --- | --- |
| Batería `180F` | Nivel `2A19` | Porcentaje, con aviso de cada cambio |
| Información `180A` | Firmware `2A26` y software `2A28` | Versión instalada, si el reloj la publica |

- El gestor de Bluetooth no se crea hasta que hace falta, porque crearlo es lo que hace que iOS pida permiso.
- Un reloj ya conectado al iPhone por la app de COROS deja de anunciarse, así que también se pregunta al sistema por los conectados.
- La petición de conexión no caduca: si el reloj se aleja, se conecta solo cuando vuelve.
- La versión solo se acepta si tiene el formato de COROS, como `3.2208.0`. Otras pueden ser del chip de Bluetooth.

## Ordenadores

`NetworkCheckService` abre una conexión TCP con `NWConnection` a cada puerto configurado, por orden de prioridad de las rutas, y se queda con la primera que responde. Que un puerto rechace la conexión también cuenta: el equipo está encendido.

## Smart Life

`TuyaCloudService` usa la [API para usuarios de Tuya](https://tuya.ai/developer/docs) con una sola clave (`Authorization: Bearer sk-…`). Las dos letras que siguen a `sk-` dicen en qué centro de datos está la cuenta.

| Petición | Para qué |
| --- | --- |
| `GET /v1.0/end-user/devices/all` | Qué aparatos hay y si están conectados |
| `GET /v1.0/end-user/devices/{id}/detail` | El valor de cada propiedad |
| `GET /v1.0/end-user/devices/{id}/model` | Qué admite: límites, escala y opciones. Se pide una vez por aparato |
| `POST /v1.0/end-user/devices/{id}/shadow/properties/issue` | Mandar una orden |

Cada orden se ve hecha al momento y se confirma después:

```mermaid
sequenceDiagram
    actor U as Usuario
    participant V as Ficha
    participant M as DevicesViewModel
    participant T as Tuya
    U->>V: sube 3 grados
    V->>M: control(…) por cada toque
    M-->>V: se ve ya la temperatura nueva
    Note over M: espera 0,7 s por si hay más
    M->>T: una sola orden
    alt Tuya la acepta
        Note over M: espera 3 s
        M->>T: vuelve a leer el aparato
        T-->>M: estado de verdad
    else falla
        M-->>V: vuelve lo que había y sale el motivo
    end
```

- Mientras una orden está en camino, ninguna lectura puede pisarla.
- Los aparatos no usan los mismos nombres ni las mismas escalas. `SmartHomeControls` reconoce las variantes conocidas y aplica los límites del modelo: el brillo puede ir de 25 a 255 o de 10 a 1000, y 22 grados pueden llegar como `22` o como `220`.
- El color llega como objeto, como texto o en hexadecimal (`LightColor.Format`), y se manda en el mismo formato en que llega.
- Tuya contesta 200 también cuando algo falla: el error va dentro, en `code`.

## Dreamehome

`DreameCloudService` usa la nube de la app de Dreamehome, que Dreame no publica. Las direcciones y los números salen de [dreame-vacuum](https://github.com/Tasshack/dreame-vacuum) y están contrastados con otros clientes abiertos; el código es propio. Todo va por `POST` a `https://<región>.iot.dreame.tech:13267`:

| Petición | Para qué |
| --- | --- |
| `/dreame-auth/oauth/token` | Entrar con el email y la contraseña, o renovar la sesión |
| `/dreame-user-iot/iotuserbind/device/listV2` | Qué robots hay, si están conectados y su batería |
| `/dreame-user-iot/iotstatus/props` | Lo último que el robot le ha contado a la nube. No lo despierta |
| `/dreame-iot-com-<ruta>/device/sendCommand` | Mandar una orden. La ruta sale del campo `bindDomain` de cada robot |

Las propiedades y las órdenes son del protocolo MIoT, con un número de servicio y otro de propiedad o de acción:

| Propiedad | Qué es | Orden | Qué hace |
| --- | --- | --- | --- |
| `2.1` y `4.1` | Qué está haciendo | `2.1` | Limpiar o reanudar |
| `2.2` | Error o aviso | `2.2` | Pausar |
| `3.1` y `3.2` | Batería y si carga | `3.1` | Volver a la base |
| `4.2` y `4.3` | Minutos y metros cuadrados | `7.1` | Localizar |

- **Dock no finge ser la app oficial.** No copia su nombre, ni su huella TLS, ni las huellas de navegador que inventan otros clientes. Solo manda el identificador OAuth que la nube exige a cualquiera, que es público e igual para todas las cuentas.
- **La contraseña no se guarda.** Se manda su MD5, que es lo que espera la nube, y se guarda la sesión que devuelve. `DreameCloudService` es un actor para que dos peticiones a la vez compartan una sola renovación.
- **El código 80001 no significa que el robot esté desconectado.** La nube deja de esperarlo antes de que conteste, pero la orden le suele llegar. Por eso, antes de avisar, se vuelve a leer a los 3 segundos y, si sigue igual, 9 segundos después.
- **Una respuesta sin lista no es una cuenta vacía.** Si cambia el formato, se avisa y los robots se quedan como estaban.

## Interfaz

- **Tema.** `DockTheme` tiene los colores y las medidas, y `glassCard` y `glassControl`, las superficies. Los controles flotantes usan el Liquid Glass del sistema desde iOS 26 y material translúcido en los anteriores.
- **Navegación.** `Navigator` guarda la pestaña, la hoja abierta, el filtro y la búsqueda, para que cualquier pantalla pueda cambiarlas.
- **Imágenes.** `DeviceArtwork` elige la de cada dispositivo según su modelo y su estado: la bombilla se enciende, el aire abre la lama y el timbre y el robot cambian el piloto. Son renders propios, hechos con lo que hay en [`Art`](../Art/README.md).
- **Letra grande.** Las filas usan `AdaptiveRow`, que baja el texto a su propia línea con los tamaños de accesibilidad.

## Errores

Cada fallo tiene un mensaje listo para enseñar, en `ServiceError`, `SmartHomeError` y `DreameError`. El view model guarda el último de cada dispositivo hasta que una comprobación sale bien, y la ficha lo muestra. Si falla una fuente, las demás siguen.

## Decisiones que conviene conocer

- **Los campos nuevos de los tipos que se guardan son opcionales.** Si no, quien actualice perdería su biblioteca. Hay tests con ficheros de versiones anteriores que lo comprueban.
- **La tarea en segundo plano se registra a mano.** Con el modificador `.backgroundTask` de SwiftUI, la app pierde su color de acento en iOS 26.
- **La batería exacta sale de un dato que Apple no documenta.** Desde iOS 17, `UIDevice` la da redondeada de 5 en 5. `SystemBatteryLevel` lee la que publica el sistema y solo la acepta si cuadra con la redondeada. Si un día falla, vuelve la redondeada, con «≈».
- **Ni la clave de Tuya ni la sesión de Dreamehome entran en las copias de seguridad** (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`). Al restaurar en otro iPhone hay que volver a entrar.
- **El punto de estado no desaparece.** `connection(of:)` solo devuelve `nil` si no hay ninguna conexión que comprobar. Un reloj fuera de alcance sigue estándolo mientras se reintenta, y un aparato de casa al que no se ha podido llegar sale en rojo aunque la última vez estuviera bien.
