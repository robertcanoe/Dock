# Dock

App nativa para iPhone, hecha en SwiftUI, que reúne en un solo panel la batería y las actualizaciones de tus dispositivos: iPhone, iPad, reloj COROS y, si quieres, tus ordenadores.

[![CI](https://github.com/robertcanoe/Dock/actions/workflows/ci.yml/badge.svg)](https://github.com/robertcanoe/Dock/actions/workflows/ci.yml)
![iOS 17+](https://img.shields.io/badge/iOS-17%2B-2A6BE5)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138)
![Sin dependencias](https://img.shields.io/badge/dependencias-0-38B28A)

## Qué controla

| Dispositivo | Batería | Actualizaciones | Extras |
| --- | --- | --- | --- |
| **iPhone** (el propio) | En directo, desde el sistema | iOS instalado frente al último firmado por Apple | Modelo exacto por identificador de hardware |
| **iPad** | — | iPadOS que indiques frente al último firmado para ese modelo | Sin instalar nada en el iPad |
| **Reloj COROS** | Por Bluetooth, con la última lectura guardada | Firmware que indiques frente a las *Release Notes* oficiales | Vinculación desde `Nearby` |
| **Mac, PC, Linux, Raspberry** | — | — | Estado en línea, `ssh://`, `vnc://` y prioridad Tailscale o red local |

## Interfaz

Diseño *Liquid Glass* en azules: degradado de cielo, hielo y lavanda en modo claro; azul noche y marino en modo oscuro. Tres secciones en una barra flotante:

- **Library**: tus dispositivos en cuadrícula o lista. Al tocar uno se abre su ficha.
- **Nearby**: relojes por Bluetooth y equipos en la red local.
- **Updates**: qué tienes pendiente de actualizar.

## Requisitos

- Un Mac con **Xcode 26** o posterior.
- Un iPhone con **iOS 17** o posterior.
- Un Apple ID. El gratuito sirve, aunque la firma caduca a los 7 días y hay que volver a instalar.

| Permiso | Cuándo se pide | Para qué |
| --- | --- | --- |
| Bluetooth | Al abrir `Nearby` o reconectar el reloj | Leer la batería del COROS (servicio `180F`) |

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

## Arquitectura

Swift 6 con comprobación estricta de concurrencia, SwiftUI, `@Observable` y `async/await`. Sin dependencias externas ni iCloud: todo se guarda en el iPhone.

```text
Dock/
├── App/          Punto de entrada
├── Models/       Device, DeviceType, BatteryInfo, UpdateInfo, SemanticVersion
├── Services/     Acceso a UIDevice, CoreBluetooth, Network y las webs oficiales
├── ViewModels/   DevicesViewModel
├── Views/        Pantallas y componentes
└── Resources/    Icono y colores
DockTests/        Tests unitarios (Swift Testing)
```

El proyecto usa carpetas sincronizadas de Xcode: un fichero nuevo dentro de `Dock/` o `DockTests/` entra en su target sin tocar `project.pbxproj`.

## Tests

En Xcode, **⌘U**. Desde la terminal:

```sh
xcodebuild test -project Dock.xcodeproj -scheme Dock \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

Cada *push* compila la app y ejecuta los tests en GitHub Actions con Xcode 26 y Xcode 27.

## Flujo de trabajo

Cada fase se desarrolla en su rama y solo llega a `main` cuando compila y pasa los tests.

- [x] `setup/repo-init`: proyecto, modelos y datos de demostración
- [x] `feature/ui-liquid-glass`: tema y pantallas
- [x] `feature/apple-devices`: iPhone e iPad
- [x] `feature/coros-ble-firmware`: batería y firmware COROS
- [ ] `feature/remote-hosts`: ordenadores
- [ ] `feature/tests-polish`: errores, tests y documentación final
