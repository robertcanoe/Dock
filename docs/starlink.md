# Starlink

Dock enseña si tu antena tiene internet, cómo va la conexión y qué hay conectado a tu wifi. En casa pregunta directamente a la antena y, desde fuera, a través de tu cuenta de Starlink. Él solo sabe por dónde ir.

| Conexión | Cielo y wifi | Antena y plan |
| :---: | :---: | :---: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.starlink-dark.webp"><img src="capturas/detail.starlink-light.webp" width="230" alt="Ficha de la antena con la velocidad, la latencia y una gráfica de los últimos 15 minutos"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.starlink.42-dark.webp"><img src="capturas/detail.starlink.42-light.webp" width="230" alt="Mapa del cielo, redes wifi, routers y aparatos conectados"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.starlink.99-dark.webp"><img src="capturas/detail.starlink.99-light.webp" width="230" alt="Cortes, datos de la antena y plan contratado"></picture> |

- [Añadir tu antena](#añadir-tu-antena)
- [Automático, local y externo](#automático-local-y-externo)
- [Qué enseña](#qué-enseña)
- [Qué dice la tarjeta](#qué-dice-la-tarjeta)
- [Si algo falla](#si-algo-falla)
- [Qué debes saber](#qué-debes-saber)

## Añadir tu antena

| Antes | Después |
| :---: | :---: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/first-run-settings.starlink-dark.webp"><img src="capturas/first-run-settings.starlink-light.webp" width="230" alt="Sección de Starlink en Ajustes, con los botones para buscar la antena y para iniciar sesión"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/settings.starlink-dark.webp"><img src="capturas/settings.starlink-light.webp" width="230" alt="Sección de Starlink en Ajustes con la antena añadida y la cuenta conectada"></picture> |

**Para verla en casa** no hace falta cuenta:

1. Conecta el iPhone al wifi de Starlink.
2. En Dock, abre **Ajustes → Starlink** y pulsa **Buscar la antena en casa**.
3. La antena aparece en **Library → Casa**. La primera vez que abras su ficha, iOS te pedirá permiso para usar la red local: hace falta para saber qué hay conectado al wifi.

**Para verla también desde fuera**, entra en tu cuenta:

1. En **Ajustes → Starlink**, pulsa **Iniciar sesión en Starlink**.
2. Se abre la web de Starlink. Entra como siempre.
3. Al terminar, la página se cierra sola. Si no habías buscado la antena, se añade ahora.

La contraseña se escribe en la web de Starlink, no en Dock. Lo que se guarda es la sesión, en el llavero del iPhone, y se conserva al [actualizar Dock](instalacion.md#actualizar). Se renueva sola mientras uses Dock de vez en cuando; si pasas varias semanas sin abrirlo, puede que tengas que volver a entrar.

## Automático, local y externo

En la ficha eliges cómo conecta Dock. También está en los tres puntos de la tarjeta.

| Modo | Qué hace | Cuándo elegirlo |
| --- | --- | --- |
| **Automático** | Pregunta primero en casa y, si la antena no contesta, desde fuera con tu cuenta | Siempre: es el que viene puesto |
| **Local** | Solo pregunta en casa | Si no quieres usar tu cuenta |
| **Externo** | Solo pregunta por internet | Para comprobar cómo se ve desde fuera |

No tienes que avisar de que has llegado a casa. Cuando el iPhone cambia de red, Dock vuelve a mirar por dónde contesta la antena. Con datos móviles ni lo intenta en local.

La etiqueta de arriba dice por dónde está contestando ahora: **Local** o **Externo**.

## Qué enseña

| Apartado | Qué hay |
| --- | --- |
| Conexión | Lo que se está bajando y subiendo ahora, la latencia y la **actividad**, que es la parte del último cuarto de hora con internet. Debajo, una gráfica de velocidad, latencia o consumo: pasa el dedo para ver un momento concreto |
| Cielo | Un mapa de lo que ve la antena, con el norte arriba. En rojo, lo que le tapa el cielo. Al lado, la señal, si está bien orientada y cuántos satélites GPS ve |
| Wifi | Tus redes, cada una con su banda; los routers, también los mesh, con los aparatos que tiene cada uno; y la lista de aparatos, con lo que está gastando cada cual |
| Cortes | Cuándo se ha ido internet, cuánto ha durado y por qué |
| Antena | Su software y si se está actualizando, cuánto lleva encendida, lo que consume, el cable y el deshielo |
| Plan | El que tienes contratado y los datos gastados este mes. Solo si has entrado en tu cuenta |

Con la ficha abierta, los números cambian solos: en casa, cada 2 segundos; desde fuera, cada 15. Al cerrarla, Dock deja de preguntar.

La imagen es la de tu modelo: la Mini, la Estándar o la de mástil con motor. Si tienes una Mini con un router mesh, en la ficha salen los dos.

## Qué dice la tarjeta

<picture><source media="(prefers-color-scheme: dark)" srcset="capturas/home.99-dark.webp"><img src="capturas/home.99-light.webp" width="230" alt="Los aparatos de casa, con la tarjeta de Starlink"></picture>

| Estado | Qué pasa | Punto |
| --- | --- | :---: |
| `Conectada` | Hay internet. Al lado, la latencia | Verde |
| `Buscando satélites`, `Arrancando` | Se está encendiendo o la han movido | Rojo |
| `Tapada`, `Sin señal`, `Sin satélites` | Algo le tapa el cielo o no recibe nada | Rojo |
| `Sin internet` | Tiene señal, pero los datos no llegan | Rojo |
| `Sin servicio` | Starlink le ha cortado el servicio. La ficha dice por qué | Rojo |
| `Offline` | Starlink no la encuentra: está apagada o sin cobertura | Rojo |
| `Sin acceso` | No es que esté mal, es que desde donde estás no se le puede preguntar | Rojo |

El haz de luz que sale de la antena se apaga cuando pierde la conexión.

## Si algo falla

Pulsa **Ajustes → Starlink → Probar conexión**. Prueba las dos vías por separado y dice qué pasa con cada una.

| Qué dice | Qué hacer |
| --- | --- |
| «La antena no contesta en esta red» | Comprueba que el iPhone está en el wifi de Starlink y que la **red local** está activada en **Ajustes → Apps → Dock**. Si usas un router que no es de Starlink, puede que no deje llegar a la dirección `192.168.100.1` |
| «Para verla desde fuera de casa, entra en tu cuenta» | Estás fuera y Dock no tiene con qué preguntar. Pulsa **Iniciar sesión en Starlink** |
| «El router no contesta» | Lo de la antena se sigue viendo, pero no lo que hay conectado al wifi. Mira en **Ajustes → Apps → Dock** que la **red local** esté activada. Con un router de otra marca, o con el de Starlink en modo puente, Dock no puede saberlo |
| «La sesión de Starlink ha caducado» | Vuelve a entrar. En casa se sigue viendo todo |
| «Dock no ha podido usar tu cuenta» | Sale en la misma ventana en la que entras, con el motivo. Ciérrala y prueba otra vez pasado un rato: si se repite, es que Starlink ha cambiado algo en su servicio |
| «Starlink no consigue hablar con la antena» | Está apagada, sin cobertura o recién encendida |

Si lo que ves no cuadra, **Copiar diagnóstico** copia lo que dice la antena, sin sus identificadores ni tu cuenta.

## Qué debes saber

- **No es un acceso oficial.** Starlink solo ofrece uno a las empresas. Dock usa el mismo que su app, gracias a lo que han averiguado proyectos abiertos como [starlink-grpc-tools](https://github.com/sparky8512/starlink-grpc-tools), [starlink-client](https://github.com/Eitol/starlink-client) y [Dishylink](https://github.com/DaveyHert/Dishylink). Si Starlink cambia algo, puede dejar de funcionar hasta que salga una versión nueva de Dock.
- **Dock solo mira.** No reinicia la antena ni cambia ningún ajuste. Para eso, pulsa **Abrir Starlink**.
- **La velocidad es la que se está usando**, no la máxima. Si nadie está descargando nada, sale casi cero. Para medir la máxima está la app de Starlink.
- **No hay notificaciones** cuando se va internet: verás el punto en rojo al abrir Dock.
- **La ubicación no sale.** Starlink dejó de darla en 2026 a la mayoría de los planes.
