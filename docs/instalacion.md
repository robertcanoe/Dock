# Instalación y actualización

- [Qué necesitas](#qué-necesitas)
- [Instalar desde Linux o Windows](#instalar-desde-linux-o-windows)
- [Instalar desde un Mac con Xcode](#instalar-desde-un-mac-con-xcode)
- [Actualizar](#actualizar)
- [Renovar cada 7 días](#renovar-cada-7-días)
- [Si algo falla](#si-algo-falla)

## Qué necesitas

- Un iPhone con **iOS 17** o posterior.
- Un **Apple ID**. El gratuito sirve, aunque la app caduca a los 7 días y hay que [renovarla](#renovar-cada-7-días).
- Un ordenador y un cable.

Dock no está en la App Store. Se publica como **Dock.ipa**, un fichero sin firmar que se instala firmándolo con tu Apple ID. Tocarlo en el iPhone no lo instala.

## Instalar desde Linux o Windows

[iloader](https://github.com/nab138/iloader) firma el fichero con tu Apple ID y lo instala por cable. Estos son los pasos en Ubuntu; en Windows cambian los dos primeros, que están en su página:

1. Instala el servicio que habla con el iPhone:

   ```sh
   sudo apt install usbmuxd
   ```

2. Descarga el `.deb` de iloader desde sus [versiones](https://github.com/nab138/iloader/releases) e instálalo. Usa solo su repositorio o [iloader.app](https://iloader.app): circulan copias en otras webs.
3. Descarga [Dock.ipa](https://github.com/robertcanoe/Dock/releases/latest/download/Dock.ipa). Si quieres [comprobar la descarga](#comprobar-la-descarga), este es el momento.
4. Conecta el iPhone desbloqueado y acepta **Confiar en este ordenador**.
5. En iloader, inicia sesión con tu Apple ID, elige el iPhone, importa `Dock.ipa` e instálala.
6. En el iPhone, confía en el certificado en **Ajustes → General → VPN y gestión de dispositivos** y activa **Ajustes → Privacidad y seguridad → Modo de desarrollador**. El móvil se reinicia.

iloader es una herramienta independiente que te pide tu Apple ID. Si prefieres no usar el principal, crea otro solo para esto.

### Comprobar la descarga

Cada [versión](https://github.com/robertcanoe/Dock/releases) dice la suma SHA-256 de su `Dock.ipa`. Si la del fichero que has bajado es la misma, es exactamente el que se publicó:

```sh
sha256sum Dock.ipa
```

En Windows, `Get-FileHash Dock.ipa` en PowerShell. Las mayúsculas dan igual.

## Instalar desde un Mac con Xcode

Hace falta **Xcode 26** o posterior.

1. Clona el repositorio y abre el proyecto:

   ```sh
   git clone https://github.com/robertcanoe/Dock.git
   cd Dock
   open Dock.xcodeproj
   ```

2. En el target **Dock**, pestaña **Signing & Capabilities**, elige tu equipo. Si el identificador `com.robertcanoe.Dock` ya está ocupado, cámbialo por uno tuyo.
3. En el iPhone, activa **Ajustes → Privacidad y seguridad → Modo de desarrollador**.
4. Conecta el iPhone, selecciónalo como destino y pulsa **⌘R**.
5. Con un Apple ID gratuito, la primera vez confía en el certificado en **Ajustes → General → VPN y gestión de dispositivos**.

## Actualizar

1. Mira en el [historial](../CHANGELOG.md) si hay una versión nueva y descarga otra vez [Dock.ipa](https://github.com/robertcanoe/Dock/releases/latest/download/Dock.ipa).
2. Instálala **encima**, sin borrar la app.
3. Comprueba el número en **Ajustes → Acerca de → Versión**.

| Qué | ¿Se conserva? |
| --- | --- |
| Tus dispositivos y ajustes | Sí, mientras no borres la app |
| La clave de Tuya y la sesión de Dreamehome | Sí. Están en el llavero del iPhone, ligadas al Apple ID con el que firmas |
| Los permisos y los avisos | Sí |

Si firmas con otro Apple ID, iOS la trata como una app distinta: tendrás que configurarla de nuevo y volver a poner la clave.

## Renovar cada 7 días

Con un Apple ID gratuito, a los 7 días Dock deja de abrirse. No se pierde nada: vuelve a instalar el mismo `Dock.ipa` encima. Con una cuenta de pago del programa de desarrolladores de Apple dura un año.

## Si algo falla

| Qué pasa | Qué hacer |
| --- | --- |
| `apt` responde `Unsupported file` al instalar iloader | El nombre no coincide con el del fichero. Entra en la carpeta de descargas, escribe `sudo apt install ./iloader` y pulsa la tecla Tab para que lo complete |
| iloader dice `Failed to connect to usbmuxd` | Falta el servicio del paso 1. Instálalo, desconecta y conecta el iPhone, y vuelve a abrir iloader |
| El iPhone no aparece en iloader | Desbloquéalo, acepta **Confiar en este ordenador** y prueba con otro cable: algunos solo cargan |
| «Desarrollador no fiable» al abrir Dock | Confía en el certificado en **Ajustes → General → VPN y gestión de dispositivos** |
| Pide el modo de desarrollador | Actívalo en **Ajustes → Privacidad y seguridad**, al final. Solo sale después de instalar una app así |
| Dock ya no se abre | Han pasado los 7 días: [renuévala](#renovar-cada-7-días) |
