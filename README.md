<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/capturas/portada-dark.webp">
    <img src="docs/capturas/portada-light.webp" alt="Dock: tus dispositivos y tu casa, en una sola app. Tres iPhone con la biblioteca, los aparatos de casa y la ficha de una antena de Starlink">
  </picture>
</p>

# Dock

Una app para iPhone que reúne en un solo sitio la batería y las actualizaciones de tus dispositivos, el control de las luces, los aires, el timbre y el robot aspirador de casa, y cómo va tu Starlink. Está hecha en SwiftUI, sin cuentas, sin anuncios y sin dependencias.

[![CI](https://github.com/robertcanoe/Dock/actions/workflows/ci.yml/badge.svg)](https://github.com/robertcanoe/Dock/actions/workflows/ci.yml)
[![Versión](https://img.shields.io/github/v/release/robertcanoe/Dock?label=versi%C3%B3n&color=2A6BE5)](https://github.com/robertcanoe/Dock/releases/latest)
![iOS 17+](https://img.shields.io/badge/iOS-17%2B-2A6BE5)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138)
![Sin dependencias](https://img.shields.io/badge/dependencias-0-38B28A)

Versión actual: **1.7.0** · [Descargar](https://github.com/robertcanoe/Dock/releases/latest/download/Dock.ipa) · [Novedades](CHANGELOG.md) · [Documentación](docs/README.md)

## Qué hace

| Dispositivo | Qué ves | Qué puedes hacer |
| --- | --- | --- |
| **iPhone** | Batería exacta, versión de iOS y si hay una nueva | Nada: se pone al día solo |
| **iPad** | Si hay una versión nueva de iPadOS para tu modelo | Darla por instalada de un toque |
| **Reloj COROS** | Batería por Bluetooth y firmware nuevo, según las notas oficiales | Vincularlo, y darlo por actualizado si no lo dice él |
| **Mac, PC, Linux y Raspberry Pi** | Si responden, por qué ruta y con qué latencia | Abrir SSH, VNC, RDP o web, por Tailscale o la red local |
| **Luces** | Encendidas o apagadas, con su color | Encender, brillo y color |
| **Aires acondicionados** | Temperatura y modo | Encender, temperatura y modo |
| **Timbre y otros de Smart Life** | Si comunican con el wifi | Encender los que tengan interruptor |
| **Robot aspirador Dreame** | El mapa de tu casa, por dónde va, batería, área y tiempo | Limpiar todo o solo unas habitaciones, pausar, volver a la base y localizarlo |
| **Antena de Starlink** | Si da internet, velocidad, latencia, cortes, mapa del cielo y qué hay en el wifi | Elegir si se le pregunta en casa, desde fuera o en automático |

Además, te avisa cuando sale una versión nueva, marca en rojo lo que pierde la conexión y te deja ordenarlo todo a tu gusto.

## Empezar

<!-- Las versiones anteriores a la 1.4.0 enlazan aquí: #instalación-sin-mac -->

1. <a name="instalación-sin-mac"></a>**Instálala.** Necesitas un iPhone con iOS 17, un Apple ID gratuito y un ordenador con Linux, Windows o macOS. La [guía de instalación](docs/instalacion.md) va paso a paso.
2. **Ábrela.** El iPhone sale solo. En el iPad, pulsa **Configurar**; el reloj se vincula en **Nearby**.
3. **Conecta la casa**, si usas [Smart Life](docs/smart-life.md) o tienes un [robot Dreame](docs/dreame.md) o una antena de [Starlink](docs/starlink.md).

## Smart Life

Para controlar las luces, los aires y el timbre hace falta una clave personal de Tuya, que es gratuita. En [Smart Life](docs/smart-life.md) está cómo conseguirla y conectarla.

## Robot aspirador

Se conecta con tu cuenta de Dreamehome. Dreame no ofrece un acceso oficial para otras apps, así que un cambio suyo puede dejarlo sin funcionar. En [Robot aspirador Dreame](docs/dreame.md) está todo explicado.

## Starlink

En casa, la antena contesta sin cuenta ni contraseña. Para verla desde fuera hay que entrar en tu cuenta, y Dock elige solo por dónde preguntar. Tampoco es un acceso oficial. En [Starlink](docs/starlink.md) está cómo añadirla.

## Documentación

| Para usarla | Por dentro |
| --- | --- |
| [Guía de uso](docs/guia.md), con todas las pantallas | [Arquitectura](docs/arquitectura.md) |
| [Instalación y actualización](docs/instalacion.md) | [Desarrollo, tests y publicación](docs/desarrollo.md) |
| [Smart Life](docs/smart-life.md) | [Imágenes 3D](Art/README.md) |
| [Robot aspirador Dreame](docs/dreame.md) | [Historial de versiones](CHANGELOG.md) |
| [Starlink](docs/starlink.md) | [Índice completo](docs/README.md) |
| [Datos y privacidad](docs/privacidad.md) | |

Los nombres y las marcas de los productos son de sus fabricantes. Dock no tiene relación con Apple, COROS, Tuya, Dreame ni Starlink, y las imágenes de los dispositivos son modelos 3D propios.

**Sin licencia:** todos los derechos reservados. Puedes instalar Dock y leer su código, pero no reutilizarlo.
