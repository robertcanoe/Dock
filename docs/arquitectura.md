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
- [Starlink](#starlink)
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
        W[ipsw.me, COROS,<br/>Tuya, Dreame, Starlink]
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
├── ViewModels/   DevicesViewModel, Navigator y lo de las fichas que van en vivo: Starlink y el mapa del robot
├── Views/        Pantallas, fichas (Detail), componentes y tema
└── Resources/    Icono, imágenes de los dispositivos y fondo
DockTests/        Tests con Swift Testing
DockUITests/      Toques y gestos en el simulador, con XCTest
Art/              Escenas 3D y programas que generan las imágenes
docs/             Esta documentación
.github/          Integración continua y publicación
```

El proyecto usa carpetas sincronizadas de Xcode: un fichero nuevo dentro de `Dock/`, `DockTests/` o `DockUITests/` entra en su target sin tocar `project.pbxproj`.

## Modelo de datos

Todo cuelga de `Device`, un tipo por valor que se guarda tal cual en JSON. Lo que es propio de cada familia va en un campo opcional.

| Tipo | Qué representa |
| --- | --- |
| `Device` | Un dispositivo de la biblioteca: nombre, modelo, versión, batería y última versión conocida |
| `DeviceType` | `iPhone`, `iPad`, `corosWatch`, `computer`, `smartHome`, `vacuum` y `starlink` |
| `DeviceConnection` | Lo que dice el punto: `online`, `offline` o `connecting` |
| `BatteryInfo` | Nivel, estado de carga, cuándo se leyó y si está redondeado |
| `UpdateInfo`, `UpdateStatus` | Última versión publicada y cómo está la instalada frente a ella |
| `SemanticVersion` | Versiones comparables número a número: `18.6.2`, `V3.1908.0` o `26.3 (a)` |
| `CorosConfiguration` | Modelo, reloj vinculado, artículo de notas y firmware que dice llevar |
| `RemoteHost` | Direcciones, prioridad, servicios y resultado de la última comprobación |
| `SmartHomeState` | Qué es un aparato de Tuya, qué admite y el valor de cada propiedad |
| `VacuumState` | Cuál es un robot, su actividad y el valor de cada propiedad. `VacuumProblem` explica sus errores |
| `StarlinkState` | Cuál es una antena, por dónde se le pregunta y lo último que dijo (`StarlinkStatus`) |
| `StarlinkHistory`, `StarlinkSkyMap`, `StarlinkWifi`, `StarlinkPlan` | Lo que enseña su ficha. No se guarda |
| `ProtobufMessage` | Un mensaje de la antena: campos con número y sin nombre |
| `StoredSession` | Sesión de una cuenta que se guarda entera en el llavero |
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
| `StarlinkServing` | `StarlinkService` | La antena y su router, en casa y desde fuera |
| `NetworkMonitoring` | `NetworkMonitor` | Avisa de que el iPhone ha cambiado de red |
| `SecretStoring` | `KeychainService` | La clave de Tuya y las sesiones de Dreamehome y de Starlink, en el llavero |
| `HTTPClient` | `URLSessionHTTPClient` | Peticiones sin caché. Las locales no salen por los datos móviles |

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

`NetworkCheckService` abre una conexión TCP con `NWConnection` a cada puerto configurado, por orden de prioridad de las rutas, y se queda con la primera que responde. Que un puerto rechace la conexión también cuenta: el equipo está encendido. No hay comprobaciones periódicas: se hace al abrir Dock o cuando se pide, así que en el registro de SSH queda una línea cada vez.

Los accesos rápidos son enlaces que abre otra app. `ssh://` y `vnc://` llevan la dirección, pero el de [Windows App](https://learn.microsoft.com/windows-server/remote/remote-desktop-services/remote-desktop-uri) lleva los campos de un fichero `.rdp`: `rdp://full%20address=s%3Aequipo%3A3389`. Los dos puntos van codificados porque el ejemplo de Microsoft, que no lo hace, no es una dirección válida para `URL`.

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
| `/dreame-user-iot/iotfile/getDownloadUrl` | El enlace para bajar un mapa |

Las propiedades y las órdenes son del protocolo MIoT, con un número de servicio y otro de propiedad o de acción:

| Propiedad | Qué es | Orden | Qué hace |
| --- | --- | --- | --- |
| `2.1` y `4.1` | Qué está haciendo | `2.1` | Limpiar o reanudar |
| `2.2` | Error o aviso | `2.2` | Pausar |
| `3.1` y `3.2` | Batería y si carga | `3.1` | Volver a la base |
| `4.2` y `4.3` | Minutos y metros cuadrados | `7.1` | Localizar |
| `4.4`, `4.5` y `4.26` | Potencia, agua y si cada habitación tiene las suyas | `4.1` | Limpiar unas habitaciones |
| `6.1` y `6.3` | El mapa, o el nombre de su fichero | `6.1` | Preparar el mapa |

- **Dock no finge ser la app oficial.** No copia su nombre, ni su huella TLS, ni las huellas de navegador que inventan otros clientes. Solo manda el identificador OAuth que la nube exige a cualquiera, que es público e igual para todas las cuentas.
- **La contraseña no se guarda.** Se manda su MD5, que es lo que espera la nube, y se guarda la sesión que devuelve. `DreameCloudService` es un actor para que dos peticiones a la vez compartan una sola renovación.
- **El código 80001 no significa que el robot esté desconectado.** La nube deja de esperarlo antes de que conteste, pero la orden le suele llegar. Por eso, antes de avisar, se vuelve a leer a los 3 segundos y, si sigue igual, 9 segundos después.
- **El mapa es un fichero dentro de otro.** `VacuumMapDecoder` lo lee: base 64, comprimido con zlib, una cabecera de 27 bytes, un byte por casilla y un JSON. Dentro del JSON, `rism` es otro mapa igual, el guardado, con las habitaciones; el de fuera pone el recorrido, el robot y la base. `VacuumMap` ya viene recortado, girado y en casillas, así que la vista solo dibuja.
- **Casi todos los robots recientes cifran el mapa.** Va en AES-256-CBC. La clave es la huella SHA-256 de un texto que llega con cada mapa, y el vector inicial depende del modelo: `VacuumMapCipher` prueba los trece conocidos y se queda con el que da algo que se puede descomprimir.
- **Cada habitación con sus ajustes.** La orden `4.1` lleva `{"selects":[[habitación, pasadas, potencia, agua, orden]]}`. Los valores salen de `cleanset`, en el propio mapa, donde el agua cuenta uno más.
- **El plano de la casa no se guarda.** Ni en el disco ni en el diagnóstico. El del modo demo es inventado y lo dibuja `Art/demo_map.py`.
- **Una respuesta sin lista no es una cuenta vacía.** Si cambia el formato, se avisa y los robots se quedan como estaban.

## Starlink

La antena y el router tienen una API que usa la propia app de Starlink. Los números de cada campo salen de la descripción que dan los aparatos, recogida en [starlink-grpc-tools](https://github.com/sparky8512/starlink-grpc-tools); el acceso desde fuera, de [starlink-client](https://github.com/Eitol/starlink-client) y [Dishylink](https://github.com/DaveyHert/Dishylink). El código es propio.

```mermaid
flowchart LR
    M[DevicesViewModel] --> S[StarlinkService]
    S -- local --> A["Antena<br/>192.168.100.1:9201"]
    S -- local --> R["Router<br/>192.168.1.1:9001"]
    S -- externo --> C[StarlinkAccountService]
    C -- sesión --> W[starlink.com]
    W -.-> A
    W -.-> R
```

Las dos vías hacen las mismas preguntas y entienden las mismas respuestas. Todo va a `/SpaceX.API.Device.Device/Handle`, y el número del campo dice qué se pide:

| Pregunta | Campo | Respuesta | Para qué |
| --- | --- | --- | --- |
| `status` | 1004 | 2004 | Cómo está la antena |
| `history` | 1007 | 2006 | Los últimos 900 segundos y los cortes |
| `skyMap` | 2008 | 2008 | El mapa del cielo |
| `clients` | 3002 | 3002 | Routers y aparatos conectados |
| `wifi` | 3009 | 3009 | Los nombres de las redes y de los routers |

- **Todo es leer.** `StarlinkQuestion` no tiene ninguna orden, así que Dock no puede reiniciar ni cambiar nada, ni por error.
- **Sin gRPC.** Los puertos 9201 y 9001 hablan gRPC-Web, que es HTTP normal con un envoltorio de cinco bytes (`GRPCWeb`). Con eso y un lector de Protocol Buffers de cien líneas (`ProtobufMessage`) no hace falta ninguna dependencia.
- **Automático.** `reading(of:trying:)` prueba las vías por orden y se queda con la primera que contesta. La local espera como mucho 2,5 segundos y no puede salir por los datos móviles, así que fuera de casa falla al instante. Si contesta otra antena, porque se está en otra casa con Starlink, cuenta como que no está.
- **Cambios de red.** `NetworkMonitor` avisa al llegar a casa o al salir y se vuelve a preguntar. No hace falta saber el nombre del wifi, que obligaría a pedir la ubicación.
- **Ficha abierta.** `StarlinkMonitor` pide cada cosa a su ritmo y sigue por la vía que ya funciona. Esas lecturas no se escriben en el disco. Al cerrar la ficha, para.
- **Sesión.** El usuario entra en starlink.com dentro de un `WKWebView` que no guarda nada. Mientras la ventana está abierta, `StarlinkSignIn` mira cada segundo si ya hay sesión y la prueba. Starlink la completa en varios saltos, así que la primera puede no valer: se vuelve a leer y, tras cinco intentos, se dice qué falla. La sesión dura semanas, pero el pase de cada petición, minutos: `StarlinkAccountService` lo renueva cada cinco. No se hace pasar por un navegador ni por la app oficial.
- **¿Apagada o sin permiso para preguntar?** Si la nube no deja hablar con la antena, se mira su último parte, que manda cada dos minutos. Si tiene menos de cinco, sigue conectada.
- **El historial es una rueda.** Cuando se llena, los segundos nuevos pisan a los más antiguos, y `current` dice por dónde va. Los cortes cuentan el tiempo como el GPS, sin los segundos intercalares.
- **El mapa del cielo no siempre tiene el norte arriba.** Las antenas que se pueden mover, como la Mini, lo dan visto desde ellas. `StarlinkSkyMap` lo gira.
- **HTTP sin cifrar, solo en casa.** La antena no ofrece otra cosa. `Info.plist` lo permite para esas dos direcciones, y un test comprueba que para nada más.

## Interfaz

- **Tema.** `DockTheme` tiene los colores y las medidas, y `glassCard` y `glassControl`, las superficies. Los controles flotantes usan el Liquid Glass del sistema desde iOS 26 y material translúcido en los anteriores.
- **Navegación.** `Navigator` guarda la pestaña, la hoja abierta, el filtro y la búsqueda, para que cualquier pantalla pueda cambiarlas.
- **Orden.** El de la biblioteca es el de la lista que se guarda. El arrastre del sistema no llega a empezar en un botón que también tiene menú, así que `ReorderingArea` pone el suyo: una pulsación larga en la página que se desplaza, que levanta la tarjeta y la hace correr cerca de los bordes. `DeviceReordering` decide qué hueco le toca.
- **Imágenes.** `DeviceArtwork` elige la de cada dispositivo según su modelo y su estado: la bombilla se enciende, el aire abre la lama el timbre y el robot cambian el piloto, y la antena pierde su haz de luz. Son renders propios, hechos con lo que hay en [`Art`](../Art/README.md).
- **Gráficas.** Las hace Swift Charts. Los dos colores de `DockTheme` para las series están comprobados para que se distingan con daltonismo, en claro y en oscuro.
- **Letra grande.** Las filas usan `AdaptiveRow`, que baja el texto a su propia línea con los tamaños de accesibilidad.

## Errores

Cada fallo tiene un mensaje listo para enseñar, en `ServiceError`, `SmartHomeError`, `DreameError` y `StarlinkError`. El view model guarda el último de cada dispositivo hasta que una comprobación sale bien, y la ficha lo muestra. Si falla una fuente, las demás siguen.

## Decisiones que conviene conocer

- **Los campos nuevos de los tipos que se guardan son opcionales.** Si no, quien actualice perdería su biblioteca. Hay tests con ficheros de versiones anteriores que lo comprueban.
- **Una hoja no puede colgar de una `Section`.** SwiftUI repite en cada fila lo que se le pone a una sección, así que la hoja se intenta abrir varias veces y se cierra sola. Va en la pantalla entera, y `DockUITests` comprueba que se queda abierta.
- **La tarea en segundo plano se registra a mano.** Con el modificador `.backgroundTask` de SwiftUI, la app pierde su color de acento en iOS 26.
- **La batería exacta sale de un dato que Apple no documenta.** Desde iOS 17, `UIDevice` la da redondeada de 5 en 5. `SystemBatteryLevel` lee la que publica el sistema y solo la acepta si cuadra con la redondeada. Si un día falla, vuelve la redondeada, con «≈».
- **Ni la clave de Tuya ni las sesiones de Dreamehome y Starlink entran en las copias de seguridad** (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`). Al restaurar en otro iPhone hay que volver a entrar.
- **El punto de estado no desaparece.** `connection(of:)` solo devuelve `nil` si no hay ninguna conexión que comprobar. Un reloj fuera de alcance sigue estándolo mientras se reintenta, y un aparato de casa al que no se ha podido llegar sale en rojo aunque la última vez estuviera bien.
